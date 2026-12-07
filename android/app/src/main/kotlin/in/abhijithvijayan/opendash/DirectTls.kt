package `in`.abhijithvijayan.opendash

import android.os.SystemClock
import java.io.IOException
import java.io.InterruptedIOException
import java.net.InetAddress
import java.net.SocketException
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit
import javax.net.ssl.SSLException
import okhttp3.Dns
import okhttp3.HttpUrl
import okhttp3.Interceptor
import okhttp3.OkHttpClient
import okhttp3.Protocol
import okhttp3.Request
import okhttp3.Response
import okhttp3.internal.tls.OkHostnameVerifier

/// GitHub without the name in the TLS hello. On the scooter's mobile data a
/// named HTTPS request connects and then stalls (github.com, google.com),
/// while HTTPS to 1.1.1.1 by address answers: the network drops handshakes by
/// their SNI. Connecting to the address itself sends no SNI, and GitHub's
/// servers then present a certificate that still covers the name, so it is
/// checked against the name as before. Only hosts known to do that are tried.
///
/// On mobile data ([directFirst]) such a host is asked this way first and by
/// name only if that fails. Elsewhere, after a stalled request to such a host,
/// the request is made again this way
/// (HTTP/1.1, so the Host header is what the server reads; redirects followed
/// here, each hop by address). A host that answered so is asked this way first
/// for [PREFER_FOR_MS].
// TODO(mobile-data-github): proven from a home connection only (2026-12-07); the scooter's SIM is unproven.
class DirectTls(
    private val base: OkHttpClient,
    private val resolve: (String) -> List<InetAddress>,
    private val directFirst: () -> Boolean = { false },
    private val now: () -> Long = { SystemClock.elapsedRealtime() },
    private val log: (Map<String, Any?>) -> Unit = { Analytics.log("net", "direct", it) },
) : Interceptor {
    private val preferUntil = ConcurrentHashMap<String, Long>()
    private val avoidUntil = ConcurrentHashMap<String, Long>()

    override fun intercept(chain: Interceptor.Chain): Response {
        val request = chain.request()
        val host = request.url.host
        if (!request.url.isHttps || !eligible(host)) return chain.proceed(request)
        val connectMs = chain.connectTimeoutMillis().toLong()
        val readMs = chain.readTimeoutMillis().toLong()
        if ((directFirst() && (avoidUntil[host] ?: 0L) <= now()) || (preferUntil[host] ?: 0L) > now()) {
            val trace = Trace(now())
            try {
                return direct(request, connectMs, readMs, trace)
            } catch (e: IOException) {
                preferUntil.remove(host)
                avoidUntil[host] = now() + PREFER_FOR_MS
                log(mapOf("host" to host, "ok" to false, "first" to true, "error" to LogText.error(e, 80)) + trace.rows(now()))
            }
            return chain.proceed(request)
        }
        try {
            return chain.proceed(request)
        } catch (e: IOException) {
            if (!stalled(e)) throw e
            val trace = Trace(now())
            try {
                return direct(request, connectMs, readMs, trace).also {
                    preferUntil[host] = now() + PREFER_FOR_MS
                    log(mapOf("host" to host, "ok" to true, "status" to it.code, "after" to LogText.error(e, 80)) + trace.rows(now()))
                }
            } catch (d: IOException) {
                log(mapOf("host" to host, "ok" to false, "after" to LogText.error(e, 80), "error" to LogText.error(d, 80)) + trace.rows(now()))
                throw e
            }
        }
    }

    /// Where a request by address spent its time: a failure on the scooter's
    /// mobile data (2026-12-07) said "timeout" and not whether the lookup or
    /// the request itself ran out.
    private class Trace(val started: Long) {
        var lookupMs = 0L
        var stage = "lookup"
        fun rows(now: Long) = mapOf("took_ms" to now - started, "lookup_ms" to lookupMs, "stage" to stage)
    }

    private fun direct(request: Request, connectMs: Long, readMs: Long, trace: Trace): Response {
        var url = request.url
        var current = request
        repeat(MAX_HOPS) {
            val response = if (eligible(url.host)) byAddress(current, url, connectMs, readMs, trace) else plain(current, url, connectMs, readMs)
            if (!response.isRedirect) return response
            val location = response.header("Location")
            response.close()
            url = location?.let { url.resolve(it) } ?: throw IOException("redirect without a location")
            if (!url.isHttps) throw IOException("redirect off https")
            current = current.newBuilder().get().removeHeader("Authorization").build()
        }
        throw IOException("too many redirects")
    }

    private fun byAddress(request: Request, url: HttpUrl, connectMs: Long, readMs: Long, trace: Trace): Response {
        val name = url.host
        trace.stage = "lookup"
        val asked = now()
        val addresses = try {
            resolve(name).sortedBy { if (it is java.net.Inet4Address) 0 else 1 }.take(2)
        } finally {
            trace.lookupMs += now() - asked
        }
        if (addresses.isEmpty()) throw IOException("no address for $name")
        trace.stage = "https"
        val client = clientFor(connectMs, readMs)
            .hostnameVerifier { _, session -> OkHostnameVerifier.verify(name, session) }
            .build()
        var last: IOException? = null
        for (a in addresses) {
            val literal = url.newBuilder().host(a.hostAddress!!).build()
            try {
                return client.newCall(request.newBuilder().url(literal).header("Host", hostHeader(url)).build()).execute()
            } catch (e: IOException) {
                last = e
            }
        }
        throw last!!
    }

    private fun plain(request: Request, url: HttpUrl, connectMs: Long, readMs: Long): Response =
        clientFor(connectMs, readMs).build().newCall(request.newBuilder().url(url).removeHeader("Host").build()).execute()

    private fun clientFor(connectMs: Long, readMs: Long): OkHttpClient.Builder = base.newBuilder()
        .apply { interceptors().removeAll { it is DirectTls } }
        .dns(object : Dns { override fun lookup(hostname: String) = resolve(hostname) })
        .followRedirects(false)
        .followSslRedirects(false)
        .protocols(listOf(Protocol.HTTP_1_1))
        .connectTimeout(connectMs, TimeUnit.MILLISECONDS)
        .readTimeout(readMs, TimeUnit.MILLISECONDS)

    companion object {
        const val PREFER_FOR_MS = 30 * 60_000L
        private const val MAX_HOPS = 5

        /// Hosts whose servers answer a hello without SNI with a certificate
        /// for the name (checked 2026-12-07: `*.github.com`, `github.com`,
        /// `*.githubusercontent.com`, `*.github.io`). Cloudflare's do not.
        private val SUFFIXES = listOf(".github.com", ".githubusercontent.com", ".github.io")

        fun eligible(host: String): Boolean = host == "github.com" || SUFFIXES.any { host.endsWith(it) }

        /// A handshake or read that never came back, not a refusal or a lookup failure.
        fun stalled(e: IOException): Boolean = e is InterruptedIOException || e is SSLException || e is SocketException

        private fun hostHeader(url: HttpUrl): String =
            if (url.port == HttpUrl.defaultPort(url.scheme)) url.host else "${url.host}:${url.port}"
    }
}
