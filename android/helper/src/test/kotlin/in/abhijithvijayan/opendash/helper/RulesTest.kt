package `in`.abhijithvijayan.opendash.helper

import `in`.abhijithvijayan.opendash.helper.Rules.Body
import `in`.abhijithvijayan.opendash.helper.Rules.Button
import `in`.abhijithvijayan.opendash.helper.Rules.Cause
import `in`.abhijithvijayan.opendash.helper.Rules.Shown
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class RulesTest {
    private val settings = "com.android.settings"
    private val carplay = "com.shihab.diplay"

    private fun alive(front: String? = settings) = Rules.Inputs(
        front = front, keyguard = false, fullScreen = false, idleMs = 0, portrait = false, lockSettled = false,
        linked = true, goneMs = 0, installed = true, home = true, failedOpens = 0, cardClosed = false,
        projection = setOf(carplay),
    )

    private fun gone(front: String? = settings, goneMs: Long = 60_000) = alive(front).copy(linked = false, goneMs = goneMs)

    private fun row(i: Rules.Inputs) = Rules.decide(i).shown as Shown.Row

    @Test
    fun parkedOverAnAppGetsDashboardAndBack() {
        val r = row(alive())
        assertEquals(Body.NONE, r.body)
        assertEquals(listOf(Button.DASHBOARD, Button.BACK), r.buttons)
        assertFalse(r.tucked)
    }

    @Test
    fun moreOpensTheIslandsPanelOnlyStoppedAndOnlyWithAnIsland() {
        assertEquals(listOf(Button.DASHBOARD, Button.BACK, Button.MORE), row(alive(carplay).copy(islandShowing = true)).buttons)
        assertEquals(listOf(Button.DASHBOARD), row(alive(carplay).copy(islandShowing = true, moving = true)).buttons)
        assertFalse(Button.MORE in row(alive()).buttons)
    }

    @Test
    fun movingDropsBack() {
        assertEquals(listOf(Button.DASHBOARD), row(alive(carplay).copy(moving = true)).buttons)
    }

    @Test
    fun theRowSitsUnderTheIslandWhenItShows() {
        assertTrue(row(alive(carplay).copy(islandShowing = true)).underIsland)
        assertFalse(row(alive(carplay)).underIsland)
    }

    @Test
    fun nothingOverOpenDashTheHelperTheKeyguardOrWhileLocked() {
        assertEquals(Shown.Nothing, Rules.decide(alive(HelperContract.OPENDASH)).shown)
        assertEquals(Shown.Nothing, Rules.decide(alive(HelperContract.HELPER)).shown)
        assertEquals(Shown.Nothing, Rules.decide(alive().copy(keyguard = true)).shown)
        assertEquals(Shown.Nothing, Rules.decide(alive().copy(locked = true)).shown)
        assertEquals(Shown.Nothing, Rules.decide(alive().copy(ownFront = true)).shown)
        assertEquals(Shown.Nothing, Rules.decide(alive(null)).shown)
    }

    @Test
    fun neverOverOpenDashWhileAndroidSaysItIsInFrontLinkedOrNot() {
        assertEquals(Shown.Nothing, Rules.decide(gone(HelperContract.OPENDASH, goneMs = 60_000)).shown)
        assertEquals(Shown.Nothing, Rules.decide(gone(HelperContract.OPENDASH).copy(update = Rules.Update.RUNNING)).shown)
    }

    @Test
    fun anOpenDashTooOldToLinkGetsNothingAtAllNotEvenTheLock() {
        val old = gone().copy(openDashKnowsHelper = false)
        assertEquals(Rules.Out(Shown.Nothing, landscapeLock = false), Rules.decide(old))
    }

    @Test
    fun aCriticalAlertHoldsTheIslandAlone() {
        assertEquals(Shown.Nothing, Rules.decide(alive(carplay).copy(islandShowing = true, attention = true)).shown)
    }

    @Test
    fun theRowStepsAsideWhileTheIslandIsCarriedAndComesBackWhenItLands() {
        val carried = alive(carplay).copy(islandShowing = true, islandMoving = true)
        assertEquals(Shown.Nothing, Rules.decide(carried).shown)
        assertTrue(Rules.decide(carried).landscapeLock)
        assertTrue(row(carried.copy(islandMoving = false)).underIsland)
    }

    @Test
    fun theStockDashboardGetsOnlyTheWayBackUnlessTheRiderChoseIt() {
        assertEquals(listOf(Button.DASHBOARD), row(alive(HelperContract.STOCK)).buttons)
        assertEquals(Shown.Nothing, Rules.decide(alive(HelperContract.STOCK).copy(stockChosen = true)).shown)
        assertEquals(Shown.Nothing, Rules.decide(gone(HelperContract.STOCK)).shown)
    }

    @Test
    fun rotateOnlyWhenTheLockHasHadItsChance() {
        assertFalse(Button.ROTATE in row(alive().copy(portrait = true)).buttons)
        assertTrue(Button.ROTATE in row(alive().copy(portrait = true, lockSettled = true)).buttons)
    }

    @Test
    fun landscapeIsLockedOverEveryOtherAppButNotOursOrStock() {
        assertTrue(Rules.decide(alive()).landscapeLock)
        assertTrue(Rules.decide(gone()).landscapeLock)
        assertFalse(Rules.decide(alive(HelperContract.OPENDASH)).landscapeLock)
        assertFalse(Rules.decide(alive(HelperContract.STOCK)).landscapeLock)
        assertFalse(Rules.decide(alive().copy(keyguard = true)).landscapeLock)
    }

    @Test
    fun fullScreenTucksAfterFiveQuietSecondsWhenStopped() {
        val video = alive().copy(fullScreen = true)
        assertFalse(row(video.copy(idleMs = 4_999)).tucked)
        assertTrue(row(video.copy(idleMs = 5_000)).tucked)
        assertFalse(row(video.copy(idleMs = 60_000, moving = true)).tucked)
        assertFalse("the island stays over a video, so its row does", row(video.copy(idleMs = 60_000, islandShowing = true)).tucked)
    }

    @Test
    fun goneFirstSaysRestarting() {
        val r = row(gone(goneMs = 3_000))
        assertEquals(Body.RESTARTING, r.body)
        assertEquals(listOf(Button.DASHBOARD), r.buttons)
    }

    @Test
    fun forceStoppedGoesStraightToTheCard() {
        assertEquals(Shown.Card(Cause.STOPPED, stockFirst = false), Rules.decide(gone(goneMs = 3_000).copy(forceStopped = true)).shown)
    }

    @Test
    fun stillGoneOverSettingsIsTheCard() {
        assertEquals(Shown.Card(Cause.STOPPED, stockFirst = false), Rules.decide(gone(goneMs = 10_000)).shown)
    }

    @Test
    fun stillGoneOverAProjectionAppOrJustAfterRidingStaysSmall() {
        for (i in listOf(gone(carplay), gone().copy(sinceMovingMs = 30_000))) {
            val r = row(i)
            assertEquals(Body.STOPPED, r.body)
            assertEquals(listOf(Button.OPEN_DASHBOARD, Button.STOCK_DASHBOARD), r.buttons)
        }
    }

    @Test
    fun aClosedCardShrinksBackToTheRow() {
        assertEquals(Body.STOPPED, row(gone().copy(cardClosed = true)).body)
    }

    @Test
    fun aDashboardThatKeepsFailingPutsStockFirst() {
        assertEquals(Shown.Card(Cause.STOPPED, stockFirst = true), Rules.decide(gone().copy(failedOpens = 3)).shown)
        assertEquals(listOf(Button.STOCK_DASHBOARD, Button.OPEN_DASHBOARD), row(gone(carplay).copy(failedOpens = 3)).buttons)
    }

    @Test
    fun notInstalledOffersOnlyStock() {
        assertEquals(Shown.Card(Cause.NOT_INSTALLED, stockFirst = true), Rules.decide(gone(goneMs = 0).copy(installed = false)).shown)
        assertEquals(listOf(Button.STOCK_DASHBOARD), row(gone(carplay).copy(installed = false)).buttons)
    }

    @Test
    fun notHomeLeadsWithOpeningTheDashboardAndSkipsTheRestartWait() {
        assertEquals(Shown.Card(Cause.NOT_HOME, stockFirst = false), Rules.decide(gone(goneMs = 0).copy(home = false)).shown)
    }

    @Test
    fun anUpdateSaysUpdatingNotStoppedFromTheFirstSecond() {
        val updating = gone(goneMs = 0).copy(update = Rules.Update.RUNNING)
        assertEquals(Shown.Card(Cause.UPDATING, stockFirst = false), Rules.decide(updating).shown)
        // Even with OpenDash briefly missing or not home mid-install.
        assertEquals(Shown.Card(Cause.UPDATING, stockFirst = false), Rules.decide(updating.copy(installed = false, home = false)).shown)
        val r = row(gone(carplay, goneMs = 0).copy(update = Rules.Update.RUNNING))
        assertEquals(Body.UPDATING, r.body)
        assertEquals(listOf(Button.STOCK_DASHBOARD), r.buttons)
    }

    @Test
    fun anUpdateThatDidNotFinishOffersTheOldDashboardAndStock() {
        assertEquals(Shown.Card(Cause.UPDATE_FAILED, stockFirst = false), Rules.decide(gone(goneMs = 0).copy(update = Rules.Update.FAILED)).shown)
        assertEquals(Shown.Card(Cause.NOT_INSTALLED, stockFirst = true), Rules.decide(gone(goneMs = 0).copy(update = Rules.Update.FAILED, installed = false)).shown)
    }

    @Test
    fun anUpdateWhileOpenDashIsStillUpChangesNothing() {
        assertEquals(listOf(Button.DASHBOARD, Button.BACK), row(alive().copy(update = Rules.Update.RUNNING)).buttons)
    }

    @Test
    fun aRiderWhoChoseStockIsNotToldTheDashboardIsntHome() {
        assertEquals(Shown.Card(Cause.STOPPED, stockFirst = false), Rules.decide(gone().copy(home = false, stockChosen = true)).shown)
    }
}
