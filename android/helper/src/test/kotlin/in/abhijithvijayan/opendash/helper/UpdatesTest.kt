package `in`.abhijithvijayan.opendash.helper

import `in`.abhijithvijayan.opendash.helper.Rules.Update
import `in`.abhijithvijayan.opendash.helper.Updates.Step
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test

/// SystemClock is 0 on the JVM, so an update "starts" at 0 and the tests
/// pass the times after it.
class UpdatesTest {
    @Before
    fun reset() = Updates.over()

    @Test
    fun nothingAnnouncedIsNoUpdate() {
        assertEquals(Update.NONE, Updates.state(1_000))
        assertEquals(Step.NONE, Updates.step(linked = false, now = 1_000))
    }

    @Test
    fun runsUntilWhatWasExpectedPlusSlackThenDidNotFinish() {
        Updates.start(120_000)
        assertEquals(Update.RUNNING, Updates.state(120_000 + Updates.SLACK_MS))
        assertEquals(Update.FAILED, Updates.state(120_001 + Updates.SLACK_MS))
    }

    @Test
    fun theCompanionSayingItFailedIsAtOnce() {
        Updates.start()
        Updates.failed()
        assertEquals(Update.FAILED, Updates.state(1))
    }

    @Test
    fun installedLaunchesOnceThenHandsOverToStoppedIfItNeverComesUp() {
        Updates.start()
        Updates.installed()
        // Installed: no longer subject to the time limit.
        assertEquals(Update.RUNNING, Updates.state(Updates.DEFAULT_EXPECT_MS + Updates.SLACK_MS + 1))
        assertEquals(Step.NONE, Updates.step(linked = false, now = Updates.LAUNCH_AFTER_MS - 1))
        assertEquals(Step.LAUNCH, Updates.step(linked = false, now = Updates.LAUNCH_AFTER_MS))
        assertEquals(Step.NONE, Updates.step(linked = false, now = Updates.LAUNCH_AFTER_MS + 1))
        assertEquals(Step.GIVE_UP, Updates.step(linked = false, now = Updates.COME_UP_MS + 1))
        assertEquals(Update.NONE, Updates.state(Updates.COME_UP_MS + 2))
    }

    @Test
    fun anInstallNobodyAnnouncedStillCountsAsAnUpdate() {
        Updates.installed()
        assertEquals(Update.RUNNING, Updates.state(1))
    }

    @Test
    fun openDashLinkingEndsIt() {
        Updates.start()
        Updates.installed()
        assertEquals(Step.NONE, Updates.step(linked = true, now = Updates.LAUNCH_AFTER_MS))
        Updates.over()
        assertEquals(Update.NONE, Updates.state(1))
    }

    @Test
    fun aRidiculousEstimateIsClamped() {
        Updates.start(1)
        assertEquals(Update.RUNNING, Updates.state(30_000 + Updates.SLACK_MS))
    }
}
