package `in`.abhijithvijayan.opendash.helper

import android.os.SystemClock

/// An update of OpenDash in progress. The companion app stops OpenDash
/// before it installs the new one (and Android then shows whatever was
/// under it, often a settings page); OpenDash's own updater is killed by
/// the install. Either way the rider is told the dashboard is updating, not
/// that it stopped, and gets fallbacks if it never comes back.
object Updates {
    /// When nobody said how long: a companion push over Wi-Fi of a release
    /// APK, plus the install.
    const val DEFAULT_EXPECT_MS = 3 * 60_000L

    /// Past what was expected by this much, the update did not finish.
    const val SLACK_MS = 60_000L

    /// Installed, and OpenDash should be up within this; otherwise it is a
    /// dashboard that does not start, and the usual recovery takes over.
    const val COME_UP_MS = 30_000L

    /// After the install, this long for the companion (or Android) to start
    /// OpenDash before the helper opens it once itself.
    const val LAUNCH_AFTER_MS = 5_000L

    private var startedAt: Long? = null
    private var expectMs = DEFAULT_EXPECT_MS
    private var failed = false
    private var installedAt: Long? = null
    private var launched = false

    fun start(expect: Long = DEFAULT_EXPECT_MS) {
        startedAt = SystemClock.elapsedRealtime()
        expectMs = expect.coerceIn(30_000L, 15 * 60_000L)
        failed = false
        installedAt = null
        launched = false
    }

    /// Android replaced OpenDash's package, or the companion said "done".
    fun installed() {
        if (startedAt == null) start()
        if (installedAt == null) installedAt = SystemClock.elapsedRealtime()
    }

    fun failed() {
        if (startedAt == null) start()
        failed = true
    }

    /// OpenDash linked: whatever it was, it is over.
    fun over() {
        startedAt = null
        installedAt = null
        failed = false
        launched = false
    }

    fun state(now: Long = SystemClock.elapsedRealtime()): Rules.Update {
        val started = startedAt ?: return Rules.Update.NONE
        return when {
            failed -> Rules.Update.FAILED
            installedAt == null && now - started > expectMs + SLACK_MS -> Rules.Update.FAILED
            else -> Rules.Update.RUNNING
        }
    }

    /// What the helper should do now, once per call.
    enum class Step { NONE, LAUNCH, GIVE_UP }

    fun step(linked: Boolean, now: Long = SystemClock.elapsedRealtime()): Step {
        val installedAt = installedAt
        if (linked || startedAt == null || installedAt == null) return Step.NONE
        if (now - installedAt > COME_UP_MS) {
            over()
            return Step.GIVE_UP
        }
        if (!launched && now - installedAt >= LAUNCH_AFTER_MS) {
            launched = true
            return Step.LAUNCH
        }
        return Step.NONE
    }
}
