package `in`.abhijithvijayan.opendash

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class UiWatchTest {
    private class Store : UiWatch.Store {
        var saved: String? = null
        override fun save(theme: String) { saved = theme }
        override fun clear() { saved = null }
    }

    private val store = Store()
    private val watch = UiWatch(store)

    @Test
    fun nothingBeforeTheFirstAnswer() {
        watch.resume(0)
        assertFalse(watch.tick(60_000))
        assertNull(store.saved)
    }

    @Test
    fun answeringEverySecondIsNoHang() {
        watch.resume(0)
        for (t in 0L..20_000L step 1_000) {
            assertNull(watch.alive(t, "apex"))
            assertFalse(watch.tick(t + 500))
        }
        assertNull(store.saved)
    }

    @Test
    fun silentForTheLimitInFrontIsAHangNotedOnce() {
        watch.resume(0)
        watch.alive(1_000, "apex")
        assertFalse(watch.tick(1_000 + UiWatch.HANG_MS - 1))
        assertTrue(watch.tick(1_000 + UiWatch.HANG_MS))
        assertEquals("apex", store.saved)
        assertFalse(watch.tick(1_000 + UiWatch.HANG_MS + 1_000))
    }

    @Test
    fun anAnswerAfterAHangEndsItAndSaysHowLong() {
        watch.resume(0)
        watch.alive(1_000, "apex")
        watch.tick(1_000 + UiWatch.HANG_MS)
        assertEquals(8_000L, watch.alive(9_000, "apex"))
        assertNull(store.saved)
    }

    @Test
    fun notInFrontIsNotWatched() {
        watch.resume(0)
        watch.alive(1_000, "apex")
        watch.pause()
        assertFalse(watch.tick(60_000))
        assertNull(store.saved)
    }

    @Test
    fun backInFrontGetsTheFullLimitAgain() {
        watch.resume(0)
        watch.alive(1_000, "apex")
        watch.pause()
        watch.resume(60_000)
        assertFalse(watch.tick(60_000 + UiWatch.HANG_MS - 1))
        assertTrue(watch.tick(60_000 + UiWatch.HANG_MS))
    }
}
