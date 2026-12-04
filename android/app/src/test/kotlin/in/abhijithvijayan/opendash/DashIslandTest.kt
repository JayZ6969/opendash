package `in`.abhijithvijayan.opendash

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DashIslandTest {
    @Test
    fun `resuming keeps the diagnostics ride island visible`() {
        assertFalse(shouldHideIslandOnResume(mapOf("over_self" to true)))
    }

    @Test
    fun `resuming hides an island over another app`() {
        assertTrue(shouldHideIslandOnResume(mapOf("over_self" to false)))
        assertTrue(shouldHideIslandOnResume(null))
    }

    @Test
    fun `helper overlay is withdrawn as soon as dashboard resumes`() {
        val model = mapOf<String, Any?>("app" to "diagnostics-ride")

        assertTrue(helperIslandModel(model, inFront = true, drawsIsland = true, snap = "br", stale = false) == null)
    }

    @Test
    fun `helper overlay keeps its saved position while dashboard is backgrounded`() {
        val model = mapOf<String, Any?>("app" to "diagnostics-ride")

        assertTrue(
            helperIslandModel(model, inFront = false, drawsIsland = true, snap = "br", stale = false) ==
                mapOf<String, Any?>("app" to "diagnostics-ride", "snap" to "br", "stale" to false),
        )
    }
}
