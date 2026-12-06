package `in`.abhijithvijayan.opendash.island

import kotlin.math.abs
import kotlin.math.sign

/// What a finger did on the island or its tab, in design pixels. Only what
/// it was: Dart (`lib/state/dash_island.dart`) decides what it does, and
/// whether pulls count at all (the model's `pulls`).
object IslandGesture {
    const val PULL = 24f
    const val SLOP = 12f
    const val HOLD_MS = 500L
    const val PULL_DOWN = "pull_down"
    const val PULL_UP = "pull_up"
    const val HOLD = "hold"

    enum class Kind { NONE, TAP, PULL_DOWN, PULL_UP, HOLD }

    /// [dx], [dy]: from down to up; [maxTravel]: the furthest the finger got
    /// from where it came down, on either axis.
    fun classify(dx: Float, dy: Float, maxTravel: Float, elapsedMs: Long, pulls: Boolean, moving: Boolean): Kind {
        if (pulls && abs(dy) >= PULL && abs(dy) > abs(dx)) return if (dy > 0) Kind.PULL_DOWN else Kind.PULL_UP
        // On the move the hand shakes, so a little more is a tap.
        val tapTravel = (if (moving) 3 else 2) * SLOP
        if (maxTravel <= tapTravel && (!pulls || abs(dy) < PULL)) return Kind.TAP
        return Kind.NONE
    }

    fun holdReached(maxTravel: Float, elapsedMs: Long): Boolean = maxTravel <= SLOP && elapsedMs >= HOLD_MS

    /// A model from an OpenDash that knows no pulls: any travel past two
    /// slops picks the island up, as before.
    fun legacyDrag(maxTravel: Float): Boolean = maxTravel > 2 * SLOP

    /// How far the drawn island follows a finger [dy] away: all of it at
    /// first, less the further it goes, never a whole [step].
    fun stretch(dy: Float, step: Float): Float {
        if (step <= 0f || dy == 0f) return 0f
        return sign(dy) * step * (1f - 1f / (1f + abs(dy) / step))
    }
}
