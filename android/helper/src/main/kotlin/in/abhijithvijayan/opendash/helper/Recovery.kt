package `in`.abhijithvijayan.opendash.helper

import android.content.Context
import android.content.SharedPreferences
import android.os.Bundle
import android.os.SystemClock

/// The one record the helper keeps: the last time it showed the rider the
/// way out, and what they chose, handed to OpenDash on its next link
/// (`helper.recovery` in its log). Plus the opens that did not bring
/// OpenDash back, which put the stock dashboard first.
object Recovery {
    private const val PREFS = "recovery"
    private const val WINDOW_MS = 10 * 60_000L
    private var prefs: SharedPreferences? = null
    private val opens = ArrayDeque<Long>()
    private val failures = ArrayDeque<Long>()
    private var shownCause: String? = null

    fun init(context: Context) {
        prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    }

    /// The rider was first shown a recovery for [cause].
    fun shown(cause: Rules.Cause) {
        if (shownCause == cause.name) return
        shownCause = cause.name
        prefs?.edit()?.putString("cause", cause.name)?.putLong("shown_at", System.currentTimeMillis())?.remove("choice")?.putBoolean("sent", false)?.apply()
    }

    fun chose(choice: String) {
        if (shownCause == null) return
        prefs?.edit()?.putString("choice", choice)?.apply()
    }

    /// OpenDash is back: the episode is over.
    fun over() {
        shownCause = null
        opens.clear()
    }

    fun pending(): Bundle? {
        val p = prefs ?: return null
        if (p.safeBoolean("sent", true)) return null
        val cause = p.safeString("cause", null) ?: return null
        p.edit().putBoolean("sent", true).apply()
        return Bundle().apply {
            putString(HelperContract.K_CAUSE, cause)
            putLong(HelperContract.K_SHOWN_AT, p.safeLong("shown_at", 0))
            putString(HelperContract.K_CHOICE, p.safeString("choice", "none"))
        }
    }

    /// "Open dashboard" was pressed while OpenDash was gone.
    fun opened() = opens.addLast(SystemClock.elapsedRealtime())

    /// Called every tick: an open that OpenDash did not answer within
    /// [answerMs] counts as failed.
    fun check(linked: Boolean, answerMs: Long = 10_000L) {
        val now = SystemClock.elapsedRealtime()
        if (linked) {
            opens.clear()
        } else {
            while (opens.isNotEmpty() && now - opens.first() > answerMs) failures.addLast(opens.removeFirst())
        }
        while (failures.isNotEmpty() && now - failures.first() > WINDOW_MS) failures.removeFirst()
    }

    val failedOpens: Int get() = failures.size
}
