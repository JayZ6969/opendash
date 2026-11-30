package `in`.abhijithvijayan.opendash

import android.content.Context
import android.hardware.input.InputManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/// What Android itself says about touch, for the times the screen stops
/// answering (`lib/state/touch_watch.dart` decides what that means):
/// every finger that reaches the activity's window, before Flutter sees
/// it, and the touchscreen input devices coming, going or being disabled.
/// No device names: an input device can be a phone over Bluetooth.
///
/// Main thread only.
object TouchWatch {
    private const val CHANNEL = "in.abhijithvijayan.opendash.touch"
    private const val DOWN_EVERY_MS = 500L
    private val main = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    private var input: InputManager? = null
    private var lastDownMs = 0L
    private var lastScreens: Int? = null

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                if (call.method == "screens") {
                    report("asked")
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    fun start(context: Context) {
        if (input != null) return
        val manager = context.applicationContext.getSystemService(Context.INPUT_SERVICE) as InputManager
        input = manager
        manager.registerInputDeviceListener(listener, main)
        report("start")
    }

    /// From the activity's dispatchTouchEvent: the finger reached our window.
    fun nativeTouch(event: MotionEvent) {
        if (event.actionMasked != MotionEvent.ACTION_DOWN) return
        val now = SystemClock.uptimeMillis()
        if (now - lastDownMs < DOWN_EVERY_MS) return
        lastDownMs = now
        send("native_down", emptyMap())
    }

    private val listener = object : InputManager.InputDeviceListener {
        override fun onInputDeviceAdded(deviceId: Int) = changed("added", deviceId)
        override fun onInputDeviceRemoved(deviceId: Int) = changed("removed", deviceId)
        override fun onInputDeviceChanged(deviceId: Int) = changed("changed", deviceId)
    }

    private fun changed(how: String, id: Int) {
        val device = InputDevice.getDevice(id)
        // A removed device is gone by now: whether it was a screen shows in
        // the count.
        if (device != null && !isScreen(device)) return
        val screens = enabledScreens()
        if (device == null && screens == lastScreens) return
        Analytics.log("touch", "device", mapOf(
            "change" to how,
            "id" to id,
            "vendor" to device?.let { "%04x".format(it.vendorId) },
            "product" to device?.let { "%04x".format(it.productId) },
            "enabled" to device?.let(::enabled),
            "screens" to screens,
        ))
        report(how)
    }

    private fun report(why: String) {
        val screens = enabledScreens()
        if (why == "start") Analytics.log("touch", "devices", mapOf("screens" to screens, "all" to allScreens()))
        lastScreens = screens
        send("screens", mapOf("count" to screens, "why" to why))
    }

    private fun isScreen(d: InputDevice) =
        !d.isVirtual && (d.sources and InputDevice.SOURCE_TOUCHSCREEN) == InputDevice.SOURCE_TOUCHSCREEN

    private fun enabled(d: InputDevice) = Build.VERSION.SDK_INT < Build.VERSION_CODES.O_MR1 || d.isEnabled

    private fun screens(): List<InputDevice> {
        val found = ArrayList<InputDevice>()
        for (id in InputDevice.getDeviceIds()) {
            val device = InputDevice.getDevice(id) ?: continue
            if (isScreen(device)) found.add(device)
        }
        return found
    }

    private fun enabledScreens(): Int = screens().count { d -> enabled(d) }

    private fun allScreens(): Int = screens().size

    private fun send(method: String, args: Map<String, Any?>) {
        try {
            channel?.invokeMethod(method, args)
        } catch (_: Exception) {
        }
    }
}
