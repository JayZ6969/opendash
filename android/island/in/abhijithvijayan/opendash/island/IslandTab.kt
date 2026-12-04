package `in`.abhijithvijayan.opendash.island

import android.graphics.Color
import android.graphics.drawable.GradientDrawable

/** Same handle over Diagnostics, external apps and Helper's standalone navigation. */
object IslandTab {
    const val WIDTH = 120
    const val HEIGHT = 12
    const val HIT_WIDTH = 144
    const val HIT_HEIGHT = 56
    const val EDGE = 4

    fun drawable(light: Boolean) = GradientDrawable().apply {
        cornerRadius = HEIGHT / 2f
        setColor(if (light) Color.rgb(20, 22, 26) else Color.rgb(232, 234, 240))
        setStroke(2, if (light) Color.WHITE else Color.BLACK)
    }
}
