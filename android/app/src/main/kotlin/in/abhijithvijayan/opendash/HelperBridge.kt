package `in`.abhijithvijayan.opendash

import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.ServiceConnection
import android.content.pm.PackageManager
import android.graphics.Rect
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.SystemClock
import `in`.abhijithvijayan.opendash.helper.HelperContract

/// OpenDash's end of the link to OpenDash Helper (android/helper), the
/// separate app that keeps the way back on screen and offers recovery when
/// OpenDash is gone. OpenDash tells it what it knows (locked, moving, in
/// front, where the island is); the helper decides nothing from OpenDash's
/// side and OpenDash decides nothing from the helper's, except that the
/// island drops its own way back while the helper is connected (Dart).
object HelperBridge {
    private val main = Handler(Looper.getMainLooper())
    private var app: Context? = null
    private var service: Messenger? = null
    private var bound = false

    var connected = false
        private set
    var version = 0
        private set
    var accessibilityOn = false
        private set

    private val dart = Bundle()
    private var islandRect: Rect? = null
    private var attention = false
    private var lastMoving = 0L
    private var lastSent: String? = null

    private val inbox = Messenger(Handler(Looper.getMainLooper()) { msg ->
        val d = msg.data
        when (msg.what) {
            HelperContract.MSG_WELCOME -> {
                val was = connected to accessibilityOn
                connected = true
                version = d.getInt(HelperContract.K_VERSION)
                accessibilityOn = d.getBoolean(HelperContract.K_ACCESSIBILITY)
                if (was != (connected to accessibilityOn)) Analytics.log("helper", "link", mapOf("state" to "welcome", "version" to version, "a11y" to accessibilityOn))
                tell()
            }
            HelperContract.MSG_TAP -> Analytics.log("ui", "tap", mapOf("id" to "helper-${d.getString(HelperContract.K_ID)}"))
            HelperContract.MSG_RECOVERY -> Analytics.log("helper", "recovery", mapOf(
                "cause" to d.getString(HelperContract.K_CAUSE),
                "shown_at" to d.getLong(HelperContract.K_SHOWN_AT),
                "choice" to d.getString(HelperContract.K_CHOICE),
            ))
        }
        true
    })

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            binder ?: return
            val m = Messenger(binder)
            service = m
            lastSent = null
            send(HelperContract.MSG_HELLO, Bundle().apply { putInt(HelperContract.K_VERSION, HelperContract.VERSION) }, replyTo = true)
            sendState()
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            service = null
            connected = false
            Analytics.log("helper", "link", mapOf("state" to "lost"))
            tell()
        }

        override fun onBindingDied(name: ComponentName?) {
            unbind()
            main.postDelayed({ bind() }, 1000)
        }

        override fun onNullBinding(name: ComponentName?) = unbind()
    }

    /// A helper installed, updated or removed while OpenDash runs.
    private val packages = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.data?.schemeSpecificPart != HelperContract.HELPER) return
            unbind()
            bind()
            tell()
        }
    }

    fun attach(context: Context) {
        if (app != null) return
        app = context.applicationContext
        context.applicationContext.registerReceiver(packages, IntentFilter().apply {
            addAction(Intent.ACTION_PACKAGE_ADDED)
            addAction(Intent.ACTION_PACKAGE_REPLACED)
            addAction(Intent.ACTION_PACKAGE_REMOVED)
            addDataScheme("package")
        })
        bind()
    }

    /// Called when OpenDash comes to the front, to pick up a helper that
    /// was not there before.
    fun ensure() {
        if (!bound) bind()
    }

    private fun bind() {
        val context = app ?: return
        if (bound) return
        if (installedVersion(context) < 0) return
        bound = try {
            context.bindService(Intent().setClassName(HelperContract.HELPER, HelperContract.SERVICE), connection, Context.BIND_AUTO_CREATE)
        } catch (e: SecurityException) {
            // Signed with another key: not ours to talk to.
            Analytics.log("helper", "link", mapOf("state" to "refused"))
            false
        }
        if (!bound) {
            try {
                context.unbindService(connection)
            } catch (_: Exception) {
            }
        }
    }

    private fun unbind() {
        val context = app ?: return
        if (bound) {
            try {
                context.unbindService(connection)
            } catch (_: Exception) {
            }
        }
        bound = false
        service = null
        if (connected) {
            connected = false
            tell()
        }
    }

    fun installedVersion(context: Context): Long = try {
        context.packageManager.getPackageInfo(HelperContract.HELPER, 0).longVersionCode
    } catch (_: PackageManager.NameNotFoundException) {
        -1
    }

    /// What Dart knows: locked, moving, in front, the theme's colours, the
    /// projection apps' packages.
    fun dart(state: Map<String, Any?>) {
        val moving = state[HelperContract.K_MOVING] == true
        if (moving || dart.getBoolean(HelperContract.K_MOVING, false)) lastMoving = SystemClock.elapsedRealtime()
        for ((k, v) in state) {
            when (v) {
                is Boolean -> dart.putBoolean(k, v)
                is Int -> dart.putInt(k, v)
                is Long -> dart.putInt(k, v.toInt())
                is List<*> -> dart.putStringArray(k, v.filterIsInstance<String>().toTypedArray())
            }
        }
        sendState()
    }

    /// Where the island is (null when it is not up), and whether an alert
    /// or the open panel holds it.
    fun island(rect: Rect?, holding: Boolean) {
        if (rect == islandRect && holding == attention) return
        islandRect = rect?.let { Rect(it) }
        attention = holding
        sendState()
    }

    private fun sendState() {
        if (service == null) return
        val b = Bundle(dart)
        val r = islandRect
        b.putBoolean(HelperContract.K_ISLAND, r != null)
        b.putBoolean(HelperContract.K_ATTENTION, r != null && attention)
        if (r != null) {
            b.putInt(HelperContract.K_ISLAND_X, r.left)
            b.putInt(HelperContract.K_ISLAND_Y, r.top)
            b.putInt(HelperContract.K_ISLAND_W, r.width())
            b.putInt(HelperContract.K_ISLAND_H, r.height())
        }
        b.putLong(HelperContract.K_LAST_MOVING, lastMoving)
        val key = b.keySet().sorted().joinToString { k ->
            @Suppress("DEPRECATION")
            val v = b.get(k)
            "$k=${if (v is Array<*>) v.joinToString("|") else v}"
        }
        if (key == lastSent) return
        lastSent = key
        send(HelperContract.MSG_STATE, b)
    }

    private fun send(what: Int, data: Bundle, replyTo: Boolean = false) {
        val m = service ?: return
        try {
            m.send(Message.obtain(null, what).apply {
                this.data = data
                if (replyTo) this.replyTo = inbox
            })
        } catch (_: Exception) {
        }
    }

    /// Dart hears whether the helper is there (`DashIsland`, "helper").
    private fun tell() {
        val context = app ?: return
        DashIsland.helper(mapOf(
            "connected" to connected,
            "version" to version,
            "a11y" to accessibilityOn,
            "installed" to installedVersion(context),
        ))
    }
}
