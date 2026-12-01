package `in`.abhijithvijayan.opendash

import `in`.abhijithvijayan.opendash.island.IslandRow
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/// Widths are Archivo's at the island's sizes (numeral 50 and 30 px at
/// wdth 125 / wght 600, label and caption 20 px), measured once.
class IslandRowTest {
    private val digit50 = 38.7f
    private val p50 = 42.8f
    private val dashes50 = 62.5f
    private val hundred30 = 65.6f
    private val percent = 19f
    private val normal = 87.1f
    private val reverse = 95.8f
    private val kmh = 44.6f

    /// Where [DashIsland]'s row ends the battery figure, against where it
    /// starts the boot button's circle (6 inside its slot).
    private fun clear(w: Float, speed: Float, label: Float) {
        val socEnd = IslandRow.LEAD + speed + 7f + label + 16f + 17f + 43f + hundred30 + 3f + percent
        val bootCircle = w - IslandRow.TRAIL - IslandRow.BOOT + 6f
        assertTrue("100% ends at $socEnd, the boot button starts at $bootCircle", socEnd + 8f <= bootCircle)
    }

    @Test
    fun stoppedInAModeAtFullChargeKeepsTheBootButtonOffTheBattery() {
        for ((speed, label) in listOf(digit50 to normal, digit50 to reverse, dashes50 to reverse, p50 to 0f)) {
            val room = if (speed == digit50) 2 * digit50 else 0f
            val w = IslandRow.width(speed, room, maxOf(label, kmh), hundred30, percent, trunk = true)
            clear(w, speed, maxOf(label, kmh))
        }
    }

    @Test
    fun theOldWidthIsTheLeast() {
        assertEquals(IslandRow.MIN, IslandRow.width(p50, 0f, 0f, 0f, 0f, trunk = false))
    }

    @Test
    fun oneWidthFromNineToNinetyNine() {
        val one = IslandRow.width(digit50, 2 * digit50, normal, hundred30, percent, trunk = false)
        val two = IslandRow.width(2 * digit50, 2 * digit50, normal, hundred30, percent, trunk = false)
        assertEquals(one, two, 0f)
    }

    @Test
    fun aLitTellTaleGetsItsRoom() {
        val dark = IslandRow.width(2 * digit50, 2 * digit50, normal, hundred30, percent, trunk = false)
        val beam = IslandRow.width(2 * digit50, 2 * digit50, normal, hundred30, percent, trunk = false, lamps = 1)
        assertEquals(dark + IslandRow.TELL_TALE, beam, 1f)
    }
}
