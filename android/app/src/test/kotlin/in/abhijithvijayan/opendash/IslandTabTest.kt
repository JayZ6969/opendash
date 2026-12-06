package `in`.abhijithvijayan.opendash

import `in`.abhijithvijayan.opendash.island.IslandTab
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class IslandTabTest {
    private val w = 1280f
    private val h = 768f

    @Test fun `the band starts at the top edge when the status bar is hidden`() {
        val b = IslandTab.band(w, h, "tc", statusTop = 0f)
        assertEquals(0f, b.top)
        assertEquals(88f, b.bottom)
        assertEquals(1280f / 2, (b.left + b.right) / 2)
    }

    @Test fun `with the status bar shown the band starts under it, not on Android's shade pull`() {
        val b = IslandTab.band(w, h, "tc", statusTop = 24f)
        assertEquals(24f, b.top)
        assertEquals(24f + 88f, b.bottom)
        assertFalse(IslandTab.hit(b, 640f, 10f))
        assertTrue(IslandTab.hit(b, 640f, 24f))
    }

    @Test fun `the band is at least DashTouch deep and wider than the pill`() {
        val b = IslandTab.band(w, h, "tc", 0f)
        assertTrue(b.bottom - b.top >= 88f)
        assertTrue(b.right - b.left >= IslandTab.WIDTH + 2 * 24f)
    }

    @Test fun `the pill is 120 x 8 and sits 10 px in from the top edge`() {
        val b = IslandTab.band(w, h, "tc", 0f)
        val p = IslandTab.pill(b, "tc")
        assertEquals(120f, p.right - p.left)
        assertEquals(8f, p.bottom - p.top)
        assertEquals(10f, p.top)
        assertEquals((b.left + b.right) / 2, (p.left + p.right) / 2)
    }

    @Test fun `snapped to the bottom the band and the pill keep to the bottom edge`() {
        val b = IslandTab.band(w, h, "bc", statusTop = 24f)
        assertEquals(768f, b.bottom)
        assertEquals(768f - 88f, b.top)
        val p = IslandTab.pill(b, "bc")
        assertEquals(768f - 10f, p.bottom)
    }

    @Test fun `left and right snaps put the band against the side edge`() {
        assertEquals(0f, IslandTab.band(w, h, "tl", 0f).left)
        assertEquals(1280f, IslandTab.band(w, h, "tr", 0f).right)
    }

    @Test fun `a finger at the edge, inside the band or on the pill hits, outside does not`() {
        val b = IslandTab.band(w, h, "tc", 0f)
        assertTrue("at the very edge", IslandTab.hit(b, 640f, 0f))
        assertTrue("under the pill, deep in the band", IslandTab.hit(b, 640f, 80f))
        assertTrue("beside the pill", IslandTab.hit(b, b.left + 4f, 40f))
        assertTrue("on the pill", IslandTab.hit(b, 640f, 14f))
        assertFalse("below the band", IslandTab.hit(b, 640f, 90f))
        assertFalse("beside the band", IslandTab.hit(b, b.left - 1f, 40f))
        assertFalse("past the band's right", IslandTab.hit(b, b.right, 40f))
    }

    @Test fun `a pull moves the pill, never the band`() {
        val b = IslandTab.band(w, h, "tc", 0f)
        assertEquals(30f, IslandTab.pill(b, "tc", pull = 20f).top)
        assertEquals(768f - 10f - 20f, IslandTab.pill(IslandTab.band(w, h, "bc", 0f), "bc", pull = -20f).bottom)
    }
}
