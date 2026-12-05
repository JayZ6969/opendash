package `in`.abhijithvijayan.opendash

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.PixelFormat
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.view.Gravity
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.android.TransparencyMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.renderer.FlutterUiDisplayListener
import io.flutter.plugin.common.MethodChannel

/// SPIKE (spike/overlay-engine): lends the dashboard's one engine to a
/// full-screen app-overlay window, so a Flutter sheet can be drawn over
/// another app without bringing MainActivity forward (which pauses that
/// app). Open only while MainActivity exists and is stopped.
object AppsOverlay {
    const val ENGINE_ID = "opendash_main"
    private const val TAG = "AppsOverlay"
    private const val CHANNEL = "in.abhijithvijayan.opendash.apps"
    private const val ACTION_OPEN = "in.abhijithvijayan.opendash.SPIKE_APPS_OPEN"
    private const val ACTION_CLOSE = "in.abhijithvijayan.opendash.SPIKE_APPS_CLOSE"

    private var channel: MethodChannel? = null
    private var activity: java.lang.ref.WeakReference<MainActivity>? = null
    private var window: FlutterView? = null
    private var openedAt = 0L
    private var trigger = ""
    private var receiver: BroadcastReceiver? = null

    val isOpen get() = window != null

    fun attach(activity: MainActivity, engine: FlutterEngine) {
        this.activity = java.lang.ref.WeakReference(activity)
        FlutterEngineCache.getInstance().put(ENGINE_ID, engine)
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "open" -> result.success(open("dart"))
                    "close" -> result.success(close("dart"))
                    else -> result.notImplemented()
                }
            }
        }
        if (receiver == null) {
            val r = object : BroadcastReceiver() {
                override fun onReceive(context: Context, intent: Intent) {
                    when (intent.action) {
                        ACTION_OPEN -> open("adb")
                        ACTION_CLOSE -> close("adb")
                    }
                }
            }
            val filter = IntentFilter().apply { addAction(ACTION_OPEN); addAction(ACTION_CLOSE) }
            val app = activity.applicationContext
            if (Build.VERSION.SDK_INT >= 33) app.registerReceiver(r, filter, Context.RECEIVER_EXPORTED)
            else app.registerReceiver(r, filter)
            receiver = r
        }
    }

    fun detach(activity: MainActivity, engine: FlutterEngine) {
        if (this.activity?.get() !== activity) return
        close("activity_gone")
        channel?.setMethodCallHandler(null)
        channel = null
        if (FlutterEngineCache.getInstance().get(ENGINE_ID) === engine) FlutterEngineCache.getInstance().remove(ENGINE_ID)
        receiver?.let { r -> try { activity.applicationContext.unregisterReceiver(r) } catch (_: Exception) {} }
        receiver = null
    }

    fun open(why: String): Boolean {
        val started = SystemClock.uptimeMillis()
        val host = activity?.get()
        val engine = FlutterEngineCache.getInstance().get(ENGINE_ID)
        val refused = when {
            window != null -> "open"
            host == null || host.isFinishing || host.isDestroyed -> "no_activity"
            !host.stopped -> "activity_visible"
            engine == null -> "no_engine"
            !Settings.canDrawOverlays(host) -> "no_overlay_permission"
            else -> null
        }
        if (refused != null) {
            Log.i(TAG, "open refused: $refused")
            Analytics.log("apps", "sheet_refused", mapOf("why" to refused, "trigger" to why))
            return false
        }
        val wm = host!!.applicationContext.getSystemService(WindowManager::class.java)
        val view = FlutterView(host.applicationContext, TransparencyMode.transparent)
        view.addOnFirstFrameRenderedListener(object : FlutterUiDisplayListener {
            override fun onFlutterUiDisplayed() {
                if (window !== view || openedAt == 0L) return
                val ms = SystemClock.uptimeMillis() - openedAt
                openedAt = 0L
                Log.i(TAG, "apps.sheet_open ms=$ms surface=overlay trigger=$trigger")
                Analytics.log("apps", "sheet_open", mapOf("ms" to ms, "surface" to "overlay", "trigger" to trigger))
            }

            override fun onFlutterUiNoLongerDisplayed() {}
        })
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            title = "OpenDash apps"
        }
        openedAt = started
        trigger = why
        window = view
        // Dart first: the engine builds a fresh frame once the new surface
        // exists, and by then the root should already be the sheet.
        channel?.invokeMethod("surface", "overlay")
        engine!!.lifecycleChannel.appIsResumed()
        host.findViewById<FlutterView>(FlutterActivity.FLUTTER_VIEW_ID)?.detachFromFlutterEngine()
        view.attachToFlutterEngine(engine)
        wm.addView(view, params)
        Log.i(TAG, "open trigger=$why")
        return true
    }

    fun close(why: String): Boolean {
        val view = window ?: return false
        window = null
        openedAt = 0L
        val host = activity?.get()
        val engine = FlutterEngineCache.getInstance().get(ENGINE_ID)
        channel?.invokeMethod("surface", "dash")
        view.detachFromFlutterEngine()
        try {
            host?.applicationContext?.getSystemService(WindowManager::class.java)?.removeViewImmediate(view)
        } catch (e: Exception) {
            Log.w(TAG, "remove failed", e)
        }
        if (engine != null && host != null && !host.isDestroyed) {
            host.findViewById<FlutterView>(FlutterActivity.FLUTTER_VIEW_ID)?.attachToFlutterEngine(engine)
            // Back to what the activity says.
            if (host.stopped) engine.lifecycleChannel.appIsPaused() else engine.lifecycleChannel.appIsResumed()
        }
        Log.i(TAG, "close why=$why")
        Analytics.log("apps", "sheet_close", mapOf("why" to why))
        return true
    }
}
