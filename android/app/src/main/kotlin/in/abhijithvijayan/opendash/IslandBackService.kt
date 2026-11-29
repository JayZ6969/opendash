package `in`.abhijithvijayan.opendash

import android.accessibilityservice.AccessibilityService
import android.view.accessibility.AccessibilityEvent

/// The island's Back: the head unit has no Back button, and only an
/// accessibility service may press Android's for another app. It reads no
/// window content and listens to no events; it only presses Back when Dart
/// asks (`DashIsland._tap`, which decides when that is allowed).
class IslandBackService : AccessibilityService() {
    companion object {
        @Volatile
        private var instance: IslandBackService? = null

        val connected: Boolean get() = instance != null

        fun back(): Boolean = instance?.performGlobalAction(GLOBAL_ACTION_BACK) ?: false
    }

    override fun onServiceConnected() {
        instance = this
        Analytics.log("island", "back_service", mapOf("connected" to true))
        DashIsland.backService(true)
    }

    override fun onUnbind(intent: android.content.Intent?): Boolean {
        instance = null
        Analytics.log("island", "back_service", mapOf("connected" to false))
        DashIsland.backService(false)
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        instance = null
        super.onDestroy()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}

    override fun onInterrupt() {}
}
