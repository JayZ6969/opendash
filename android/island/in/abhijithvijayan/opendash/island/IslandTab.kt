package `in`.abhijithvijayan.opendash.island

import android.graphics.Color
import android.graphics.drawable.GradientDrawable

/** Same handle over Diagnostics, external apps and Helper's standalone navigation. Design pixels. */
object IslandTab {
    const val WIDTH = 120
    const val HEIGHT = 12
    const val HIT_WIDTH = 144
    // The only way back after 5 s idle: 56 was below DashTouch's floors.
    const val HIT_HEIGHT = IslandScale.TOUCH_MIN
    const val EDGE = 4

    /// [f]: drawn into a view in the panel's pixels; 1 under a canvas
    /// already scaled to design pixels.
    fun drawable(light: Boolean, f: Float = 1f) = GradientDrawable().apply {
        cornerRadius = HEIGHT * f / 2f
        setColor(if (light) Color.rgb(20, 22, 26) else Color.rgb(232, 234, 240))
        setStroke(maxOf(1, (2 * f).toInt()), if (light) Color.WHITE else Color.BLACK)
    }
}
