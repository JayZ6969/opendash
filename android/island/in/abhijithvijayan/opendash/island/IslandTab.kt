package `in`.abhijithvijayan.opendash.island

import android.graphics.Color
import android.graphics.drawable.GradientDrawable

/// Same handle over Diagnostics, external apps and Helper's standalone
/// navigation. Design pixels. As on a phone, the pill sits a little in from
/// the edge it is tucked to, and the whole band from that edge to past the
/// pill takes the finger: a finger aimed at a thin pill lands beside it.
object IslandTab {
    const val WIDTH = 120
    const val HEIGHT = 8

    /// From the band's outer edge to the pill.
    const val INSET = 10

    /// The pill and 24 either side.
    const val BAND_WIDTH = 168

    /// `DashTouch.primary`: the only way back after 5 s idle.
    const val BAND_DEPTH = 88

    data class Box(val left: Float, val top: Float, val right: Float, val bottom: Float)

    private fun bottom(snap: String) = snap.getOrNull(0) == 'b'

    /// The band on a [screenW] x [screenH] area for [snap]. [statusTop]: how
    /// far down the area the status bar reaches where it shows over the app
    /// (0 where it is hidden), so the band never takes Android's own pull
    /// for the notification shade.
    fun band(screenW: Float, screenH: Float, snap: String, statusTop: Float): Box {
        val left = when (snap.getOrNull(1)) {
            'l' -> 0f
            'r' -> screenW - BAND_WIDTH
            else -> (screenW - BAND_WIDTH) / 2f
        }
        val top = if (bottom(snap)) screenH - BAND_DEPTH else statusTop
        return Box(left, top, left + BAND_WIDTH, top + BAND_DEPTH)
    }

    /// The pill in [band], [INSET] from its outer edge, moved [pull] down
    /// (negative: up) by a finger pulling it.
    fun pill(band: Box, snap: String, pull: Float = 0f): Box {
        val left = band.left + (BAND_WIDTH - WIDTH) / 2f
        val top = (if (bottom(snap)) band.bottom - INSET - HEIGHT else band.top + INSET) + pull
        return Box(left, top, left + WIDTH, top + HEIGHT)
    }

    fun hit(band: Box, x: Float, y: Float): Boolean = x >= band.left && x < band.right && y >= band.top && y < band.bottom

    /// [f]: drawn into a view in the panel's pixels; 1 under a canvas
    /// already scaled to design pixels. The island's inks, with a hairline
    /// of the other so the pill holds over an app of its own colour.
    fun drawable(light: Boolean, f: Float = 1f) = GradientDrawable().apply {
        cornerRadius = HEIGHT * f / 2f
        setColor(if (light) Color.rgb(20, 22, 26) else Color.rgb(232, 234, 240))
        setStroke(maxOf(1, (1.5f * f).toInt()), if (light) Color.argb(200, 255, 255, 255) else Color.argb(200, 0, 0, 0))
    }
}
