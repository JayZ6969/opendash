package `in`.abhijithvijayan.opendash

import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.ResultReceiver
import android.provider.Settings
import java.lang.reflect.InvocationTargetException
import java.lang.reflect.Method

/// The scooter's own Wi-Fi hotspot: whether it is on, and switching it.
///
/// Android has no public call for either. The state comes from the sticky
/// `WIFI_AP_STATE_CHANGED` broadcast, which Android 8-10 sends to everyone
/// (`SoftApManager.updateApState`), so registering for it answers at once.
///
/// Switching goes through the binder behind `ConnectivityManager`
/// (`IConnectivityManager.startTethering` / `stopTethering`). On Android
/// 7-10 that checks `ConnectivityManager.enforceTetherChangePermission`:
/// TETHER_PRIVILEGED where the build names a carrier provisioning app,
/// otherwise only "Modify system settings" (WRITE_SETTINGS), which the
/// command service grants (`Access.hotspot`). Android 11 moved tethering to
/// its own module and the call is gone: [UNSUPPORTED], and the dashboard
/// opens Android's hotspot page instead.
object Hotspot {
    const val ACTION_AP_STATE = "android.net.wifi.WIFI_AP_STATE_CHANGED"
    const val EXTRA_AP_STATE = "wifi_state"
    private const val AP_ENABLING = 12
    private const val AP_ENABLED = 13
    private const val TETHERING_WIFI = 0
    private const val TETHER_ERROR_NO_ERROR = 0
    private const val START_WAIT_MS = 15_000L

    /// Switched, or asked to start (whether it came up is the broadcast's).
    const val OK = "ok"

    /// "Modify system settings" is off for OpenDash.
    const val NO_ACCESS = "no_access"

    /// Android refused or failed for another reason (provisioning, a radio
    /// error), or the call is not on this build.
    const val FAILED = "failed"
    const val UNSUPPORTED = "unsupported"

    /// Starting and started both show as on: the rider asked for it.
    fun isOn(state: Int) = state == AP_ENABLING || state == AP_ENABLED

    fun isOn(intent: Intent?) = intent != null && isOn(intent.getIntExtra(EXTRA_AP_STATE, -1))

    /// Where the sticky broadcast has not been sent yet: WifiManager's
    /// hidden `getWifiApState`. Null when that is not reachable.
    fun readState(context: Context): Boolean? = try {
        val wifi = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
        isOn(WifiManager::class.java.getMethod("getWifiApState").invoke(wifi) as Int)
    } catch (_: Throwable) {
        null
    }

    fun canWriteSettings(context: Context) = Settings.System.canWrite(context)

    /// Switches the hotspot [on] or off and answers [done] once, on the main
    /// thread, with one of the results above.
    fun set(context: Context, on: Boolean, done: (String) -> Unit) {
        if (Build.VERSION.SDK_INT > Build.VERSION_CODES.Q) return done(UNSUPPORTED)
        if (!canWriteSettings(context)) return done(NO_ACCESS)
        val main = Handler(Looper.getMainLooper())
        var answered = false
        val once = { r: String ->
            if (!answered) {
                answered = true
                Analytics.log("hotspot", "set", mapOf("on" to on, "result" to r))
                done(r)
            }
        }
        val service = try {
            val field = ConnectivityManager::class.java.getDeclaredField("mService").apply { isAccessible = true }
            field.get(context.getSystemService(Context.CONNECTIVITY_SERVICE))
        } catch (_: Throwable) {
            null
        } ?: return once(UNSUPPORTED)
        val pkg = context.packageName
        try {
            if (on) {
                val start = method(service, "startTethering") ?: return once(UNSUPPORTED)
                val receiver = object : ResultReceiver(main) {
                    override fun onReceiveResult(code: Int, data: Bundle?) {
                        once(if (code == TETHER_ERROR_NO_ERROR) OK else FAILED)
                    }
                }
                // Android 8-10: (type, receiver, showProvisioningUi, callingPkg);
                // 7: without the package.
                when (start.parameterTypes.size) {
                    4 -> start.invoke(service, TETHERING_WIFI, receiver, false, pkg)
                    3 -> start.invoke(service, TETHERING_WIFI, receiver, false)
                    else -> return once(UNSUPPORTED)
                }
                // The answer is the receiver's; a build that never sends it
                // still gets one.
                main.postDelayed({ once(OK) }, START_WAIT_MS)
            } else {
                val stop = method(service, "stopTethering") ?: return once(UNSUPPORTED)
                val code = when (stop.parameterTypes.size) {
                    2 -> stop.invoke(service, TETHERING_WIFI, pkg)
                    1 -> stop.invoke(service, TETHERING_WIFI)
                    else -> return once(UNSUPPORTED)
                }
                once(if (code == null || code == TETHER_ERROR_NO_ERROR) OK else FAILED)
            }
        } catch (e: Throwable) {
            val cause = (e as? InvocationTargetException)?.targetException ?: e
            Analytics.log("hotspot", "set_error", mapOf("on" to on, "error" to cause.javaClass.simpleName))
            once(FAILED)
        }
    }

    private fun method(service: Any, name: String): Method? =
        service.javaClass.methods.firstOrNull { it.name == name }
}
