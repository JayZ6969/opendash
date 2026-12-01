package `in`.abhijithvijayan.opendash.helper

/// What OpenDash and OpenDash Helper say to each other. Both modules compile
/// this one file (android/helper-contract), so a change to it changes both.
///
/// The link is a `Messenger` on the helper's [SERVICE], guarded by the
/// signature permission [PERMISSION]: only an app signed like the helper can
/// bind. OpenDash binds and sends [MSG_HELLO] with its own `Messenger` as
/// `replyTo`; the helper watches that binder die to know OpenDash is gone.
object HelperContract {
    /// Raised with every change to this file's meaning. A helper that answers
    /// with another one is offered again from OpenDash's bundled copy.
    const val VERSION = 1

    const val OPENDASH = "in.abhijithvijayan.opendash"
    const val OPENDASH_ACTIVITY = "in.abhijithvijayan.opendash.MainActivity"
    const val HELPER = "in.abhijithvijayan.opendash.helper"
    const val SERVICE = "in.abhijithvijayan.opendash.helper.HelperLink"
    const val ACCESSIBILITY = "in.abhijithvijayan.opendash.helper/in.abhijithvijayan.opendash.helper.HelperService"
    const val PERMISSION = "in.abhijithvijayan.opendash.permission.HELPER"
    const val STOCK = "com.olaelectric.hmiclient"

    // OpenDash -> helper.
    const val MSG_HELLO = 1
    const val MSG_STATE = 2

    /// OpenDash is about to replace itself (its own updater): what follows is
    /// an update, not a crash. Data: [K_EXPECT_MS].
    const val MSG_UPDATING = 3

    /// Every [PING_MS] from OpenDash's main thread. A link that stays alive
    /// but silent ([HUNG_MS]) is a dashboard that hangs (a leak, a frozen
    /// main thread): the helper treats it as gone.
    const val MSG_PING = 4
    const val PING_MS = 5_000L
    const val HUNG_MS = 20_000L

    /// The same, from the companion app over adb, which stops OpenDash and
    /// installs the new one. Only the shell and the system can send it: the
    /// receiver needs INSTALL_PACKAGES, which no ordinary app can hold.
    ///   am broadcast -a in.abhijithvijayan.opendash.helper.UPDATING \
    ///     -n in.abhijithvijayan.opendash.helper/.UpdateReceiver \
    ///     --es phase start|done|failed [--el expect_ms 120000]
    const val ACTION_UPDATING = "in.abhijithvijayan.opendash.helper.UPDATING"
    const val K_PHASE = "phase"
    const val PHASE_START = "start"
    const val PHASE_DONE = "done"
    const val PHASE_FAILED = "failed"
    const val K_EXPECT_MS = "expect_ms"

    // Helper -> OpenDash.
    const val MSG_WELCOME = 101
    const val MSG_TAP = 102
    const val MSG_RECOVERY = 103

    // MSG_HELLO, MSG_WELCOME
    const val K_VERSION = "version"
    const val K_ACCESSIBILITY = "a11y"

    // MSG_STATE: Dart's part.
    const val K_LOCKED = "locked"
    const val K_MOVING = "moving"
    const val K_OWN_FRONT = "own_front"
    const val K_PROJECTION = "projection"
    const val K_STOCK_CHOSEN = "stock_chosen"
    const val K_LIGHT = "light"
    const val K_BONE = "bone"
    const val K_ASH = "ash"

    // MSG_STATE: the island window's part, from OpenDash's Kotlin.
    const val K_ISLAND = "island"
    const val K_ATTENTION = "attention"

    /// The rider is carrying the island, or it is gliding to its snap point:
    /// the row steps aside until it has landed.
    const val K_ISLAND_MOVING = "island_moving"
    const val K_ISLAND_X = "island_x"
    const val K_ISLAND_Y = "island_y"
    const val K_ISLAND_W = "island_w"
    const val K_ISLAND_H = "island_h"
    const val K_LAST_MOVING = "last_moving"

    // MSG_TAP
    const val K_ID = "id"

    // MSG_RECOVERY
    const val K_CAUSE = "cause"
    const val K_SHOWN_AT = "shown_at"
    const val K_CHOICE = "choice"
}
