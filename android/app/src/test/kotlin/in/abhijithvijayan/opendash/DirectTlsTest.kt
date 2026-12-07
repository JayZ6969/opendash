package `in`.abhijithvijayan.opendash

import java.io.IOException
import java.net.InetAddress
import java.net.UnknownHostException
import java.net.Socket
import javax.net.ssl.ExtendedSSLSession
import javax.net.ssl.SNIHostName
import javax.net.ssl.SSLException
import javax.net.ssl.SSLSocket
import javax.net.ssl.SSLSocketFactory
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okhttp3.tls.HandshakeCertificates
import okhttp3.tls.HeldCertificate
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

class DirectTlsTest {
    private val root = HeldCertificate.Builder().certificateAuthority(0).build()
    private val trust = HandshakeCertificates.Builder().addTrustedCertificate(root.certificate).build()

    /// Trusts the test root: what the direct path uses.
    private val trusting = OkHttpClient.Builder().sslSocketFactory(trust.sslSocketFactory(), trust.trustManager).build()

    private val logs = mutableListOf<Map<String, Any?>>()
    private var clock = 0L
    private val loopback = listOf(InetAddress.getByName("127.0.0.1"))
    private val servers = mutableListOf<MockWebServer>()

    @After
    fun stop() = servers.forEach { it.shutdown() }

    /// The server names each handshake asked for, as the server saw them.
    private val sni = java.util.Collections.synchronizedList(mutableListOf<List<String>>())

    private fun recording(f: SSLSocketFactory) = object : SSLSocketFactory() {
        override fun getDefaultCipherSuites(): Array<String> = f.defaultCipherSuites
        override fun getSupportedCipherSuites(): Array<String> = f.supportedCipherSuites
        private fun watch(s: Socket): Socket = s.also {
            (it as SSLSocket).addHandshakeCompletedListener { e ->
                sni += (e.session as ExtendedSSLSession).requestedServerNames.map { n -> (n as SNIHostName).asciiName }
            }
        }
        override fun createSocket(s: Socket, host: String?, port: Int, autoClose: Boolean) = watch(f.createSocket(s, host, port, autoClose))
        override fun createSocket(host: String, port: Int) = watch(f.createSocket(host, port))
        override fun createSocket(host: String, port: Int, local: InetAddress, localPort: Int) = watch(f.createSocket(host, port, local, localPort))
        override fun createSocket(host: InetAddress, port: Int) = watch(f.createSocket(host, port))
        override fun createSocket(host: InetAddress, port: Int, local: InetAddress, localPort: Int) = watch(f.createSocket(host, port, local, localPort))
    }

    private fun server(vararg names: String): MockWebServer {
        val cert = HeldCertificate.Builder().signedBy(root).apply { names.forEach { addSubjectAlternativeName(it) } }.build()
        val s = MockWebServer()
        s.useHttps(recording(HandshakeCertificates.Builder().heldCertificate(cert).build().sslSocketFactory()), false)
        s.start()
        servers += s
        return s
    }

    /// The normal path does not trust the test root, so its handshake fails
    /// as the scooter's stalls: an SSLException, which counts as stalled.
    private fun client(resolve: (String) -> List<InetAddress> = { loopback }): OkHttpClient {
        val direct = DirectTls(trusting, resolve, now = { clock }, log = { logs += it })
        return OkHttpClient.Builder().dns(object : okhttp3.Dns { override fun lookup(hostname: String) = resolve(hostname) }).addInterceptor(direct).build()
    }

    private fun get(c: OkHttpClient, url: String) = c.newCall(Request.Builder().url(url).build()).execute()

    @Test
    fun aStalledGithubRequestIsMadeAgainByAddressWithTheNameOnlyInTheHostHeader() {
        val s = server("api.github.com")
        s.enqueue(MockResponse().setBody("{\"tag_name\":\"v0.6.0\"}"))
        val c = client()
        get(c, "https://api.github.com:${s.port}/repos/x/y/releases/latest").use {
            assertEquals(200, it.code)
            assertEquals("{\"tag_name\":\"v0.6.0\"}", it.body!!.string())
        }
        val r = s.takeRequest()
        assertEquals("api.github.com:${s.port}", r.getHeader("Host"))
        assertEquals("/repos/x/y/releases/latest", r.path)
        assertEquals("no SNI was sent", listOf(emptyList<String>()), sni.toList())
        assertEquals(true, logs.single()["ok"])
    }

    @Test
    fun aHostThatAnsweredSoIsAskedThatWayFirstForHalfAnHour() {
        val s = server("api.github.com")
        repeat(3) { s.enqueue(MockResponse().setBody("ok")) }
        val c = client()
        val url = "https://api.github.com:${s.port}/a"
        get(c, url).close()
        assertEquals(1, logs.size)
        get(c, url).close()
        assertEquals("asked directly first: nothing failed, nothing logged", 1, logs.size)
        clock += DirectTls.PREFER_FOR_MS + 1
        get(c, url).close()
        assertEquals("after half an hour the normal path is tried again first", 2, logs.size)
    }

    @Test
    fun aCertificateForAnotherNameIsRefusedAndTheFirstErrorStands() {
        val s = server("evil.example")
        s.enqueue(MockResponse().setBody("x"))
        try {
            get(client(), "https://api.github.com:${s.port}/a").close()
            fail("an impostor's certificate was accepted")
        } catch (e: SSLException) {
        }
        assertEquals(false, logs.single()["ok"])
    }

    @Test
    fun redirectsAreFollowedHereEachHopByAddress() {
        val s = server("github.com", "release-assets.githubusercontent.com")
        s.enqueue(MockResponse().setResponseCode(302).setHeader("Location", "https://release-assets.githubusercontent.com:${s.port}/file?t=1"))
        s.enqueue(MockResponse().setBody("APK"))
        get(client(), "https://github.com:${s.port}/o/r/releases/download/v1/a.apk").use {
            assertEquals("APK", it.body!!.string())
        }
        assertEquals("github.com:${s.port}", s.takeRequest().getHeader("Host"))
        val hop = s.takeRequest()
        assertEquals("release-assets.githubusercontent.com:${s.port}", hop.getHeader("Host"))
        assertEquals("/file?t=1", hop.path)
    }

    @Test
    fun otherHostsAndOtherFailuresAreLeftAlone() {
        val s = server("example.com")
        try {
            get(client(), "https://example.com:${s.port}/").close()
            fail()
        } catch (e: SSLException) {
        }
        try {
            get(client { throw UnknownHostException(it) }, "https://api.github.com/").close()
            fail()
        } catch (e: UnknownHostException) {
        }
        assertTrue(logs.isEmpty())
        assertEquals(0, s.requestCount)
    }

    @Test
    fun eligibleHostsAreGithubsOwn() {
        for (h in listOf("github.com", "api.github.com", "release-assets.githubusercontent.com", "abhijithvijayan.github.io")) assertTrue(h, DirectTls.eligible(h))
        for (h in listOf("opendash-releases.abhijithvijayan.workers.dev", "notgithub.com", "github.com.evil.example", "example.com")) assertFalse(h, DirectTls.eligible(h))
        assertTrue(DirectTls.stalled(java.net.SocketTimeoutException()))
        assertFalse(DirectTls.stalled(IOException("canceled")))
    }

    @Test
    fun onMobileDataGithubGoesByAddressFirstAndByNameIfThatFails() {
        val s = server("api.github.com")
        repeat(3) { s.enqueue(MockResponse().setBody("ok")) }
        val url = "https://api.github.com:${s.port}/a"
        // Asked by address first: nothing failed, nothing logged, and no SNI.
        val first = DirectTls(trusting, { loopback }, directFirst = { true }, now = { clock }, log = { logs += it })
        val c = OkHttpClient.Builder().dns(object : okhttp3.Dns { override fun lookup(hostname: String) = loopback }).addInterceptor(first).build()
        get(c, url).use { assertEquals("ok", it.body!!.string()) }
        assertTrue(logs.isEmpty())
        assertEquals(listOf(emptyList<String>()), sni.toList())

        // By address fails (nothing answers there): by name, and by address
        // is not tried first again for half an hour.
        val nowhere = listOf(InetAddress.getByName("127.0.0.1"))
        var directAddress = listOf(InetAddress.getByName("192.0.2.1"))
        val failing = DirectTls(trusting.newBuilder().connectTimeout(300, java.util.concurrent.TimeUnit.MILLISECONDS).build(), { directAddress }, directFirst = { true }, now = { clock }, log = { logs += it })
        val c2 = trusting.newBuilder().dns(object : okhttp3.Dns { override fun lookup(hostname: String) = nowhere })
            .connectTimeout(300, java.util.concurrent.TimeUnit.MILLISECONDS).addInterceptor(failing).build()
        get(c2, url).use { assertEquals("ok", it.body!!.string()) }
        assertEquals(true, logs.single()["first"])
        assertEquals("the address was found, the request by address failed", "https", logs.single()["stage"])
        assertTrue(logs.single().containsKey("took_ms") && logs.single().containsKey("lookup_ms"))
        get(c2, url).close()
        assertEquals("not tried by address again", 1, logs.size)
    }
}
