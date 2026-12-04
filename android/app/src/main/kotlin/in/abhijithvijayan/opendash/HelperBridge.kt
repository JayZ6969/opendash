package `in`.abhijithvijayan.opendash

import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.ServiceConnection
import android.app.PendingIntent
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.SystemClock
import `in`.abhijithvijayan.opendash.helper.HelperContract
import `in`.abhijithvijayan.opendash.island.IslandModel
import java.io.File

/// OpenDash's end of the link to OpenDash Helper (android/helper), the
/// separate app that keeps the way back on screen and offers recovery when
/// OpenDash is gone. OpenDash tells it what it knows (locked, moving, in
/// front, where the island is) and, from contract
/// [HelperContract.ISLAND_SINCE] on, hands it the island's model to draw;
/// the helper decides nothing from OpenDash's side and OpenDash decides
/// nothing from the helper's, except that the island drops its own way back
/// while the helper is connected (Dart). Taps on the island the helper
/// draws come back here and go to Dart as taps on OpenDash's own.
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

    /// The helper can draw the island, and its service is on to do it.
    val drawsIsland: Boolean get() = service != null && connected && accessibilityOn && version >= HelperContract.ISLAND_SINCE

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
                DashIsland.helperChanged()
            }
            HelperContract.MSG_ISLAND_EVENT -> DashIsland.helperEvent(
                event = d.getString(HelperContract.K_EVENT),
                id = d.getString(HelperContract.K_ID),
                snap = d.getString(HelperContract.K_SNAP),
                seq = d.getInt(HelperContract.K_SEQ, -1),
                state = d.getString(HelperContract.K_STATE),
                on = d.getBoolean(HelperContract.K_ON),
            )
            HelperContract.MSG_TAP -> {
                val id = d.getString(HelperContract.K_ID)
                Analytics.log("ui", "tap", mapOf("id" to "helper-$id"))
                // The row's More opens the island's panel. Not a "row" tap:
                // over Android's own screens that tap is the way back.
                if (id == "more") DashIsland.helperTap("more")
                if (id == "dashboard") DashIsland.helperDashboard()
            }
            HelperContract.MSG_RECOVERY -> Analytics.log("helper", "recovery", mapOf(
                "cause" to d.getString(HelperContract.K_CAUSE),
                "shown_at" to d.getLong(HelperContract.K_SHOWN_AT),
                "choice" to d.getString(HelperContract.K_CHOICE),
            ))
        }
        true
    })

    /// From the main thread, so a dashboard whose main thread hangs (a leak,
    /// a freeze) falls silent and the helper offers the way out.
    private val ping = object : Runnable {
        override fun run() {
            if (service == null) return
            send(HelperContract.MSG_PING, Bundle.EMPTY)
            main.postDelayed(this, HelperContract.PING_MS)
        }
    }

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            binder ?: return
            val m = Messenger(binder)
            service = m
            lastSent = null
            lastIsland = null
            send(HelperContract.MSG_HELLO, Bundle().apply { putInt(HelperContract.K_VERSION, HelperContract.VERSION) }, replyTo = true)
            sendState()
            main.removeCallbacks(ping)
            main.postDelayed(ping, HelperContract.PING_MS)
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            service = null
            connected = false
            Analytics.log("helper", "link", mapOf("state" to "lost"))
            tell()
            DashIsland.helperChanged()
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
        toldDart = false // The new Flutter engine needs its own initial status.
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
        DashIsland.helperChanged()
    }

    fun installedVersion(context: Context): Long = try {
        context.packageManager.getPackageInfo(HelperContract.HELPER, 0).longVersionCode
    } catch (_: PackageManager.NameNotFoundException) {
        -1
    }

    /// The helper this build carries (android/app/build.gradle.kts copies
    /// it in), or null in a build without one.
    private fun bundled(context: Context): File? {
        val file = File(context.cacheDir, "helper/helper.apk")
        return try {
            file.parentFile?.mkdirs()
            context.assets.open(BUNDLED).use { input -> file.outputStream().use { input.copyTo(it) } }
            file
        } catch (_: Exception) {
            null
        }
    }

    private var bundledCode: Long? = null

    fun bundledVersion(context: Context): Long = bundledCode ?: run {
        val file = bundled(context)
        val code = file?.let { context.packageManager.getPackageArchiveInfo(it.path, 0)?.longVersionCode } ?: -1L
        bundledCode = code
        code
    }

    private var pendingInstall: Pair<Int, (Boolean) -> Unit>? = null

    /// Complete only after Android reports the installer outcome. Committing
    /// the session can bring up a confirmation while the package is still absent.
    fun installBundled(context: Context, done: (Boolean) -> Unit) {
        val installer = context.packageManager.packageInstaller
        pendingInstall?.let { (oldId, oldDone) ->
            if (installer.getSessionInfo(oldId) != null) return done(false)
            pendingInstall = null
            oldDone(false)
        }
        val file = bundled(context) ?: return done(false)
        var sessionId: Int? = null
        try {
            val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
            params.setAppPackageName(HelperContract.HELPER)
            val id = installer.createSession(params)
            sessionId = id
            installer.openSession(id).use { session ->
                file.inputStream().use { input ->
                    session.openWrite("helper", 0, file.length()).use { out ->
                        input.copyTo(out)
                        session.fsync(out)
                    }
                }
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
                val appContext = context.applicationContext
                val result = PendingIntent.getBroadcast(appContext, id, Intent(appContext, HelperInstallReceiver::class.java), flags)
                pendingInstall = id to done
                session.commit(result.intentSender)
            }
            Analytics.log("helper", "install", mapOf("state" to "handed", "to" to bundledVersion(context), "from" to installedVersion(context)))
        } catch (e: Exception) {
            pendingInstall = null
            sessionId?.let { runCatching { installer.abandonSession(it) } }
            Analytics.log("helper", "install", mapOf("state" to "failed", "error" to e.javaClass.simpleName))
            done(false)
        }
    }

    fun installFinished(id: Int, installed: Boolean) {
        val pending = pendingInstall ?: return
        if (pending.first != id) return
        pendingInstall = null
        tell()
        // Deliver the updated helper status to Dart before resolving the
        // method call, so callers reading helperStatusProvider see it at once.
        main.post { pending.second(installed) }
    }

    /// OpenDash's own updater is about to replace OpenDash: what follows is an
    /// update, not a crash, and the helper says so.
    fun updating(expectMs: Long) = send(HelperContract.MSG_UPDATING, Bundle().apply { putLong(HelperContract.K_EXPECT_MS, expectMs) })

    private const val BUNDLED = "helper/helper.apk"
    private var toldDart = false

    /// What Dart knows: locked, moving, in front, the theme's colours, the
    /// projection apps' packages.
    fun dart(state: Map<String, Any?>) {
        // Dart's first word: it is listening now, so it hears where the
        // helper stands even if nothing changes.
        if (!toldDart) {
            toldDart = true
            tell()
        }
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

    private var islandMoving = false

    /// The rider picked the island up (true) or it has landed (false).
    fun islandMoving(on: Boolean) {
        if (on == islandMoving) return
        islandMoving = on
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

    private var lastIsland: String? = null

    /// The island for the helper to draw, or null for none. Sent only when
    /// it changes: Dart sends a model only when what is drawn changes.
    fun islandModel(model: Map<String, Any?>?) {
        if (service == null || version < HelperContract.ISLAND_SINCE) return
        val json = model?.let { IslandModel.encode(it) } ?: ""
        if (json == lastIsland) return
        lastIsland = json
        send(HelperContract.MSG_ISLAND, Bundle().apply { if (model != null) putString(HelperContract.K_MODEL, json) })
    }

    fun anchor(snap: String) {
        if (dart.getString(HelperContract.K_SNAP) == snap) return
        dart.putString(HelperContract.K_SNAP, snap)
        sendState()
    }

    private fun sendState() {
        if (service == null) return
        val b = Bundle(dart)
        val r = islandRect
        b.putBoolean(HelperContract.K_ISLAND, r != null)
        b.putBoolean(HelperContract.K_ATTENTION, r != null && attention)
        b.putBoolean(HelperContract.K_ISLAND_MOVING, r != null && islandMoving)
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
            "drawsIsland" to drawsIsland,
            "installed" to installedVersion(context),
            "bundled" to bundledVersion(context),
        ))
    }
}

/// What Android's installer says about the bundled helper's session:
/// "pending user action" carries the confirmation screen, which is opened;
/// anything else is the end, logged.
class HelperInstallReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(PackageInstaller.EXTRA_SESSION_ID, -1)
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            @Suppress("DEPRECATION")
            val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
            try {
                context.startActivity(confirm!!.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } catch (e: Exception) {
                HelperBridge.installFinished(id, false)
                Analytics.log("helper", "install", mapOf("state" to "confirm_failed", "error" to e.javaClass.simpleName))
            }
            return
        }
        HelperBridge.installFinished(id, status == PackageInstaller.STATUS_SUCCESS)
        Analytics.log("helper", "install", mapOf("state" to if (status == PackageInstaller.STATUS_SUCCESS) "installed" else "refused", "status" to status))
    }
}
