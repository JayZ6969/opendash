package `in`.abhijithvijayan.opendash

/// Error text for the log without the network addresses in it: an
/// exception names the head unit's own address as readily as the
/// server's. The same rule as `LogPrivacy.addresses` in Dart.
object LogText {
    private val mac = Regex("""\b[0-9A-Fa-f]{2}(?:[:-][0-9A-Fa-f]{2}){5}\b""")
    private val ipv4 = Regex("""\b\d{1,3}(?:\.\d{1,3}){3}\b""")
    private val ipv6 = Regex("""[0-9A-Fa-f]{0,4}(?::[0-9A-Fa-f]{0,4}){2,7}(?:%\w+)?""")

    fun addresses(text: String): String = ipv6.replace(ipv4.replace(mac.replace(text, "<mac>"), "<address>")) { m ->
        if (m.value.contains("::") || m.value.count { it == ':' } >= 3) "<address>" else m.value
    }

    /// The exception's type and its message, addresses masked, at most [max] characters of message.
    fun error(e: Throwable, max: Int = 120): String =
        e.javaClass.simpleName + (e.message?.let { ": " + addresses(it).take(max) } ?: "")
}
