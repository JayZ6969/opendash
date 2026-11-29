package `in`.abhijithvijayan.opendash

import org.junit.Assert.assertEquals
import org.junit.Test
import java.net.ConnectException

class LogTextTest {
    @Test
    fun addressesAreMasked() {
        assertEquals(
            "Failed to connect to /<address>:443 from /<address> (port 41234)",
            LogText.addresses("Failed to connect to /192.0.2.10:443 from /198.51.100.7 (port 41234)"),
        )
        assertEquals("connect to <address> port 443", LogText.addresses("connect to fe80::200:ff:fe00:1%wlan0 port 443"))
        assertEquals("from <address> and <address>", LogText.addresses("from 2001:db8::7 and fe80::1"))
        assertEquals("device <mac> gone", LogText.addresses("device 02:00:00:aa:bb:cc gone"))
        assertEquals("timeout after 15000 ms at 12:30:45", LogText.addresses("timeout after 15000 ms at 12:30:45"))
    }

    @Test
    fun errorIsTypeAndMaskedMessage() {
        assertEquals("ConnectException: failed to connect to /<address>", LogText.error(ConnectException("failed to connect to /192.0.2.10")))
        assertEquals("IllegalStateException", LogText.error(IllegalStateException()))
    }
}
