package `in`.abhijithvijayan.opendash

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.wifi.WifiInfo
import android.net.wifi.WifiManager
import android.os.Build

/// The connected Wi-Fi network's name and signal, for Settings →
/// Connectivity (`_wifiSsid`: `{ssid, level, reason}`). Android names the
/// network only to an app holding ACCESS_FINE_LOCATION, and only with
/// location switched on; otherwise it says `<unknown ssid>`. No location is
/// read: whether location is on is all that is asked. The name goes to
/// Dart and never to a log.
internal object WifiName {
    const val REASON_PERMISSION = "permission"
    const val REASON_LOCATION_OFF = "location_off"

    /// Android 12 and later ignore a request for FINE without COARSE.
    fun permissions(): Array<String> =
        if (Build.VERSION.SDK_INT >= 31) {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

    fun granted(context: Context) =
        context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED

    fun locationOn(context: Context): Boolean = Build.VERSION.SDK_INT < 28 || try {
        (context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager)?.isLocationEnabled ?: true
    } catch (_: RuntimeException) {
        true
    }

    /// Why Android would not name the network, or "" when it would.
    fun reason(context: Context): String = when {
        !granted(context) -> REASON_PERMISSION
        !locationOn(context) -> REASON_LOCATION_OFF
        else -> ""
    }

    /// `"Home"` → `Home`; a name that is not UTF-8 comes as hex, unquoted.
    fun clean(raw: String?): String {
        if (raw == null || raw == "<unknown ssid>") return ""
        return if (raw.length >= 2 && raw.startsWith('"') && raw.endsWith('"')) raw.substring(1, raw.length - 1) else raw
    }

    /// 0-4, the status bar's scale; -1 when there is no reading.
    @Suppress("DEPRECATION")
    fun level(rssi: Int): Int = if (rssi <= -127) -1 else WifiManager.calculateSignalLevel(rssi, 5)

    fun report(context: Context, info: WifiInfo?): Map<String, Any?> {
        val reason = reason(context)
        return mapOf(
            "ssid" to if (reason.isEmpty()) clean(info?.ssid) else "",
            "level" to (info?.let { level(it.rssi) } ?: -1),
            "reason" to reason,
        )
    }
}
