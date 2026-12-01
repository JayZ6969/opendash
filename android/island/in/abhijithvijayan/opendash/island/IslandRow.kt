package `in`.abhijithvijayan.opendash.island

/// The closed island's row, left to right: arrow, mode bar, speed, unit or
/// mode word, divider, battery, then the boot button and the right arrow.
/// The gaps are the ones [IslandWindow] draws with; the widths are measured
/// with its paints, so this stays free of Android for the JVM tests.
object IslandRow {
    /// The island's width before it sized to its content, and its least.
    const val MIN = 460f
    const val BOOT = 68f
    const val TELL_TALE = 40f

    /// From the island's left edge to where the speed is drawn.
    const val LEAD = 79f

    /// From the end of what is drawn to the island's right edge: the right
    /// arrow's room.
    const val TRAIL = 62f

    /// How wide the closed row must be so the boot button stays clear of
    /// the battery figure. [speed] is the speed as drawn, [speedRoom] the
    /// room kept for it (two digits, so the island does not change size
    /// between 9 and 10 km/h); [socNumber] and [percent] are 0 with no
    /// battery figure. [lamps] is how many of the high beam and open boot
    /// tell-tales are lit, [TELL_TALE] each.
    fun width(speed: Float, speedRoom: Float, label: Float, socNumber: Float, percent: Float, trunk: Boolean, lamps: Int = 0): Float {
        var x = LEAD + maxOf(speed, speedRoom) + 7f + label + 16f + 17f
        if (socNumber > 0f) x += 43f + socNumber + 3f + percent + 14f
        if (trunk) x += BOOT
        x += lamps * TELL_TALE
        return maxOf(MIN, x + TRAIL).let { Math.ceil(it.toDouble()).toFloat() }
    }
}
