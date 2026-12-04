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
import java.io.File

/// What Android itself says about touch, for the times the screen stops
/// answering (`lib/state/touch_watch.dart` decides what that means):
/// every finger that reaches the activity's window, before Flutter sees
/// it, and the touchscreen input devices coming, going or being disabled.
/// No device names: an input device can be a phone over Bluetooth.
///
/// Below Android: while our window has focus, the touch controller's
/// interrupt count (`/proc/interrupts`, Gen 1's Atmel maXTouch) against the
/// touches that reached the window. A finger on the glass raises it at
/// tens a second and idle leaves it still (measured on the owner's head
/// unit). Compare that activity with window events. Whether it produced
/// a touch report can be checked with a live driver trace.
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
    // One summary per active two seconds, including gestures that never end.
    private var downs = 0
    private var moves = 0
    private var ups = 0
    private var cancels = 0
    private var firstEventMs: Long? = null
    private var lastEventMs: Long? = null
    private var maxDeliveryMs = 0L
    private val flushInput = Runnable {
        if (firstEventMs != null) {
            Analytics.log("touch", "window_input", mapOf(
                "downs" to downs, "moves" to moves, "ups" to ups, "cancels" to cancels,
                "first_uptime_ms" to firstEventMs, "last_uptime_ms" to lastEventMs,
                "max_delivery_ms" to maxDeliveryMs,
            ))
            firstEventMs = null
            downs = 0
            moves = 0
            ups = 0
            cancels = 0
            maxDeliveryMs = 0L
        }
    }

    private const val TICK_MS = 1000L
    /// Interrupts in a second that mean a finger; idle is 0.
    private const val FINGER_IRQS = 10
    /// Seconds in a row of a finger with nothing reaching the window.
    private const val MISSES_TO_TELL = 2
    private var irqUnavailable = false
    private var lastIrq: Long? = null
    private var lastSampleMs = 0L
    private var events = 0
    private var misses = 0
    private var told = false
    private var focused = false
    private var power: android.os.PowerManager? = null

    private val tick = object : Runnable {
        override fun run() {
            if (!focused) return
            main.postDelayed(this, TICK_MS)
            if (power?.isInteractive == false) {
                lastIrq = null
                return
            }
            val irq = readIrq() ?: return stopIrq()
            val now = SystemClock.uptimeMillis()
            val sampleMs = now - lastSampleMs
            lastSampleMs = now
            val delta = lastIrq?.let { irq - it } ?: 0L
            lastIrq = irq
            val seen = events
            events = 0
            if (seen > 0) {
                misses = 0
                if (told) {
                    told = false
                    send("irq_ok", emptyMap())
                }
                return
            }
            if (delta < FINGER_IRQS) {
                misses = 0
                return
            }
            misses++
            if (misses == MISSES_TO_TELL && !told) {
                told = true
                Analytics.log("touch", "irq_without_touch", mapOf(
                    "irq_per_s" to delta, "sample_ms" to sampleMs, "uptime_ms" to now, "screens" to enabledScreens(),
                    "since_window_event_ms" to lastEventMs?.let { now - it },
                ))
                send("irq_without_touch", mapOf("irq_per_s" to delta))
            }
        }
    }

    /// From the activity: our window gained or lost input focus (another
    /// app, a dialog or the island's page in front means touches are
    /// rightly not ours).
    fun focus(on: Boolean) {
        if (on == focused) return
        focused = on
        Analytics.log("touch", "window_focus", mapOf("focused" to on, "uptime_ms" to SystemClock.uptimeMillis()))
        main.removeCallbacks(tick)
        lastIrq = null
        events = 0
        misses = 0
        if (on && !irqUnavailable) main.postDelayed(tick, TICK_MS)
    }

    private fun stopIrq() {
        irqUnavailable = true
        main.removeCallbacks(tick)
        Analytics.log("touch", "irq_unavailable", emptyMap())
    }

    /// The touch controller's interrupts across every CPU, or null when the
    /// table cannot be read or names no touch controller.
    private fun readIrq(): Long? = try {
        File("/proc/interrupts").useLines { lines ->
            lines.firstOrNull { line -> TOUCH_IRQ.containsMatchIn(line) && !line.contains("tsens") }
                ?.trim()?.split(Regex("\\s+"))?.drop(1)
                ?.takeWhile { it.all(Char::isDigit) }
                ?.sumOf { it.toLong() }
        }
    } catch (_: Exception) {
        null
    }

    private val TOUCH_IRQ = Regex("maxtouch|touch|_ts\\b|mxt", RegexOption.IGNORE_CASE)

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
        main.removeCallbacks(flushInput)
        flushInput.run()
        focus(false)
        channel?.setMethodCallHandler(null)
        channel = null
    }

    fun start(context: Context) {
        if (input != null) return
        val manager = context.applicationContext.getSystemService(Context.INPUT_SERVICE) as InputManager
        input = manager
        manager.registerInputDeviceListener(listener, main)
        power = context.applicationContext.getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
        report("start")
    }

    /// From the activity's dispatchTouchEvent: the finger reached our window.
    fun nativeTouch(event: MotionEvent) {
        events++
        val now = SystemClock.uptimeMillis()
        when (event.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN -> downs++
            MotionEvent.ACTION_MOVE -> moves++
            MotionEvent.ACTION_UP, MotionEvent.ACTION_POINTER_UP -> ups++
            MotionEvent.ACTION_CANCEL -> cancels++
            else -> return
        }
        if (firstEventMs == null) {
            firstEventMs = event.eventTime
            main.postDelayed(flushInput, 2000L)
        }
        lastEventMs = event.eventTime
        maxDeliveryMs = maxOf(maxDeliveryMs, now - event.eventTime)
        if (event.actionMasked != MotionEvent.ACTION_DOWN) return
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
        // At wake the controller can disappear from /proc/interrupts until
        // Android registers the replacement touchscreen.
        if (irqUnavailable && screens > 0 && how == "added") {
            irqUnavailable = false
            lastIrq = null
            misses = 0
            if (focused) main.postDelayed(tick, TICK_MS)
        }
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
