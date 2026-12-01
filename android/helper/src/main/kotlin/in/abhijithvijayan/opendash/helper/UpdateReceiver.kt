package `in`.abhijithvijayan.opendash.helper

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/// The companion app's word, over adb, that it is updating OpenDash
/// (HelperContract.ACTION_UPDATING). Guarded by INSTALL_PACKAGES in the
/// manifest, so only the shell and the system can send it.
class UpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != HelperContract.ACTION_UPDATING) return
        when (intent.getStringExtra(HelperContract.K_PHASE)) {
            HelperContract.PHASE_START -> Updates.start(intent.getLongExtra(HelperContract.K_EXPECT_MS, Updates.DEFAULT_EXPECT_MS))
            HelperContract.PHASE_DONE -> Updates.installed()
            HelperContract.PHASE_FAILED -> Updates.failed()
            else -> return
        }
        Hub.onChange?.invoke()
    }
}
