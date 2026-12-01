package `in`.abhijithvijayan.opendash

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.SystemClock

/// Ends OpenDash's process so it starts again with fresh memory. When and
/// whether is decided in Dart (`lib/state/memory_guard.dart`); this only
/// does it. A process that ends itself is not a crash, so Android keeps
/// OpenDash as the home app and starts it again as the activity in front
/// dies; the alarm asks for the same in case it does not. What the
/// process held is kept for the next start to say ([take]).
object MemoryRestart {
    private const val PREFS = "opendash_memory_restart"

    fun restart(context: Context, rssMb: Int) {
        val app = context.applicationContext
        app.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putInt("rss_mb", rssMb)
            .putLong("at", System.currentTimeMillis())
            .commit()
        try {
            val intent = Intent(app, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val pending = PendingIntent.getActivity(app, 7, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val alarms = app.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarms.setExact(AlarmManager.ELAPSED_REALTIME, SystemClock.elapsedRealtime() + 2_000, pending)
        } catch (_: RuntimeException) {
        }
        Analytics.log("app", "memory_restart_now", mapOf("rss_mb" to rssMb))
        Handler(Looper.getMainLooper()).postDelayed({ Process.killProcess(Process.myPid()) }, 500)
    }

    /// The memory the last process had when it restarted itself, once;
    /// null when it did not.
    fun take(context: Context): Int? {
        val p = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!p.contains("rss_mb")) return null
        val mb = p.getInt("rss_mb", 0)
        p.edit().clear().commit()
        return mb
    }
}
