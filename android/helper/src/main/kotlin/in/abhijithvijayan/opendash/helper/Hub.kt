package `in`.abhijithvijayan.opendash.helper

import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.SystemClock

/// What the helper knows of OpenDash, shared by the link (HelperLink) and
/// the accessibility service that draws (HelperService). Main thread only.
object Hub {
    val main = Handler(Looper.getMainLooper())

    /// OpenDash's own messenger, while its binder lives.
    private var opendash: Messenger? = null
    private var deathWatch: IBinder.DeathRecipient? = null

    val linked: Boolean get() = opendash != null

    /// When OpenDash went away; at start, when the helper started, so a
    /// helper that comes up before OpenDash waits the same grace.
    var goneAt: Long = SystemClock.elapsedRealtime()
        private set

    /// The last state OpenDash sent. Kept when it goes, for its colours and
    /// for how long ago the scooter was moving.
    var state: Bundle = Bundle()
        private set

    var accessibilityOn = false
        set(value) {
            field = value
            welcome()
        }

    /// HelperService redraws when anything here changes.
    var onChange: (() -> Unit)? = null

    fun hello(replyTo: Messenger) {
        unlink()
        opendash = replyTo
        val watch = IBinder.DeathRecipient { main.post { gone(replyTo) } }
        try {
            replyTo.binder.linkToDeath(watch, 0)
            deathWatch = watch
        } catch (_: Exception) {
            opendash = null
            return
        }
        welcome()
        Recovery.over()
        Updates.over()
        Recovery.pending()?.let { send(HelperContract.MSG_RECOVERY, it) }
        onChange?.invoke()
    }

    fun state(next: Bundle) {
        state = next
        onChange?.invoke()
    }

    /// OpenDash unbound or died.
    fun gone(which: Messenger? = null) {
        if (which != null && which != opendash) return
        if (opendash == null) return
        unlink()
        goneAt = SystemClock.elapsedRealtime()
        onChange?.invoke()
    }

    /// When OpenDash last said anything (MSG_PING at least every few
    /// seconds while its main thread runs).
    var lastHeard: Long = SystemClock.elapsedRealtime()
        private set

    fun heard() {
        val wasHung = hung()
        lastHeard = SystemClock.elapsedRealtime()
        if (wasHung) onChange?.invoke()
    }

    /// Linked, but silent too long: it hangs.
    fun hung(now: Long = SystemClock.elapsedRealtime()) = linked && now - lastHeard > HelperContract.HUNG_MS

    /// An installed update that never came up: from now on it counts as a
    /// dashboard that stopped, as if it had just gone.
    fun restartGrace(at: Long) {
        goneAt = at
    }

    private fun unlink() {
        val m = opendash ?: return
        deathWatch?.let {
            try {
                m.binder.unlinkToDeath(it, 0)
            } catch (_: Exception) {
            }
        }
        deathWatch = null
        opendash = null
    }

    private fun welcome() = send(HelperContract.MSG_WELCOME, Bundle().apply {
        putInt(HelperContract.K_VERSION, HelperContract.VERSION)
        putBoolean(HelperContract.K_ACCESSIBILITY, accessibilityOn)
    })

    fun tap(id: String) = send(HelperContract.MSG_TAP, Bundle().apply { putString(HelperContract.K_ID, id) })

    /// Oneway; a dead OpenDash is noticed by the death watch, not here.
    fun send(what: Int, data: Bundle): Boolean {
        val m = opendash ?: return false
        return try {
            m.send(Message.obtain(null, what).apply { this.data = data })
            true
        } catch (_: Exception) {
            false
        }
    }
}
