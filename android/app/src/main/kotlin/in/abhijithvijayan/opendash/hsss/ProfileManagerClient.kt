package `in`.abhijithvijayan.opendash.hsss

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Binder
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Parcel
import `in`.abhijithvijayan.opendash.Analytics

/// `IProfileManagerService.updateInt` on HPMS
/// (`com.olaelectric.profilemanagerservice`), for the two profile values
/// behind "phone calls on the dashboard", each named by its
/// `ProfileManagerCmd` constant. The transaction code and the constant's
/// ordinal are those of the HPMS installed on this scooter, read before
/// each write ([StockCallsReader]), or [HpmsCalls.BUILTIN] when that
/// cannot be read; `bt.stock_calls` says which. Stock HHMIC writes them the same
/// way (`TelephonyInfoManager.setPhoneCallAllowed` /
/// `setPhoneCallConsentAccepted`); HHMIS has no ClientCmd for them and only
/// replays them at unlock (`INT_PERSISTED_SYNC_CONTACT` / `_CONSENT`).
///
/// Also the three MoveOS 5 Emergency SOS calls ([sos]), as stock HHMIC
/// makes them after an accident.
///
/// The service is exported with no permission and `ProfileController.
/// updateInt` checks no caller. Bound for the one call and released, so
/// HPMS sees a client only while a value is being written.
class ProfileManagerClient(private val context: Context) {
    companion object {
        val COMPONENT = ComponentName(HpmsCalls.PACKAGE, "${HpmsCalls.PACKAGE}.services.ProfileManagerService")
        private const val DESCRIPTOR = "com.olaelectric.pmservice.IProfileManagerService"
        private const val TIMEOUT_MS = 5000L
        private const val SOS_ANSWER_MS = 30_000L
    }

    private val main = Handler(Looper.getMainLooper())

    /// Main thread. [done] gets null on success, else what went wrong.
    fun updateInt(cmd: String, value: Int, done: (String?) -> Unit) {
        if (cmd !in HpmsCalls.ALLOWED || value !in 0..1) {
            done("not allowed")
            return
        }
        withService({ _, error -> done(error) }) { write(it, cmd, value) }
    }

    /// One of [HpmsCalls.SOS], main thread. [done] gets the answer and null,
    /// or null and what went wrong: the setting for [HpmsCalls.GET_SOS_SETTING];
    /// for the two sends, HPMS's own answer (true for onSuccess, false for
    /// onFailure), or null when it gave none within [SOS_ANSWER_MS]. What
    /// HPMS says alongside (contacts, a location) is never read.
    fun sos(method: String, notify: Boolean, done: (Any?, String?) -> Unit) {
        if (method !in HpmsCalls.SOS) {
            done(null, "not allowed")
            return
        }
        var answered = false
        val token = Any()
        fun answer(value: Boolean?) {
            if (answered) return
            answered = true
            main.removeCallbacksAndMessages(token)
            done(value, null)
        }
        withService({ value, error ->
            when {
                error != null -> done(null, error)
                method == HpmsCalls.GET_SOS_SETTING -> done(value, null)
                else -> main.postAtTime({ answer(null) }, token, android.os.SystemClock.uptimeMillis() + SOS_ANSWER_MS)
            }
        }) { service -> sosCall(service, method, notify) { ok -> main.post { answer(ok) } } }
    }

    /// One of [HpmsCalls.FENCE], main thread: the answer of an
    /// `isInside*` (true when HPMS has no such fence on), null for an
    /// alert; or what went wrong. [state] is the vehicle state the alert
    /// carries, as stock sends it.
    fun fence(method: String, alert: String?, state: Int, done: (Any?, String?) -> Unit) {
        if (method !in HpmsCalls.FENCE) {
            done(null, "not allowed")
            return
        }
        withService(done) { service ->
            val (code, ordinal) = HpmsCalls.fence(calls(), method, alert)
            val data = Parcel.obtain()
            val reply = Parcel.obtain()
            try {
                data.writeInterfaceToken(DESCRIPTOR)
                if (ordinal != null) {
                    data.writeInt(1)
                    data.writeInt(ordinal)
                    data.writeInt(state)
                }
                service.transact(code, data, reply, 0)
                reply.readException()
                if (ordinal == null) reply.readInt() != 0 else null
            } finally {
                reply.recycle()
                data.recycle()
            }
        }
    }

    private var readCalls: StockCalls? = null

    /// Read once per process for the calls made at every stop; a failed
    /// read is tried again next time.
    private fun calls(): StockCalls = readCalls ?: HpmsCalls.resolve(StockCallsReader.hpms(context)).also {
        if (it.source == StockCalls.READ) readCalls = it
    }

    private fun sosCall(service: IBinder, method: String, notify: Boolean, onAnswer: (Boolean) -> Unit): Any? {
        val calls = HpmsCalls.resolve(StockCallsReader.hpms(context))
        val code = HpmsCalls.sos(calls, method)
        val data = Parcel.obtain()
        val reply = Parcel.obtain()
        try {
            data.writeInterfaceToken(DESCRIPTOR)
            if (method == HpmsCalls.SEND_SAFE) data.writeInt(if (notify) 1 else 0)
            if (method != HpmsCalls.GET_SOS_SETTING) data.writeStrongBinder(Answer(calls, onAnswer))
            service.transact(code, data, reply, 0)
            reply.readException()
            return if (method == HpmsCalls.GET_SOS_SETTING) reply.readInt() != 0 else null
        } finally {
            reply.recycle()
            data.recycle()
        }
    }

    /// `ILocationApiCallback`: only which of its two methods HPMS called.
    private class Answer(private val calls: StockCalls, private val onAnswer: (Boolean) -> Unit) : Binder() {
        override fun onTransact(code: Int, data: Parcel, reply: Parcel?, flags: Int): Boolean {
            val ok = when (code) {
                calls.code(HpmsCalls.CALLBACK, HpmsCalls.ON_SUCCESS) -> true
                calls.code(HpmsCalls.CALLBACK, HpmsCalls.ON_FAILURE) -> false
                else -> return super.onTransact(code, data, reply, flags)
            }
            onAnswer(ok)
            reply?.writeNoException()
            return true
        }
    }

    /// Binds for one piece of [work] off the main thread and releases.
    private fun withService(done: (Any?, String?) -> Unit, work: (IBinder) -> Any?) {
        var finished = false
        lateinit var connection: ServiceConnection
        fun finish(value: Any?, error: String?) {
            if (finished) return
            finished = true
            main.removeCallbacksAndMessages(connection)
            try {
                context.unbindService(connection)
            } catch (_: IllegalArgumentException) {
            }
            done(value, error)
        }
        connection = object : ServiceConnection {
            override fun onServiceConnected(name: ComponentName, service: IBinder) {
                Thread {
                    var value: Any? = null
                    val error = try {
                        value = work(service)
                        null
                    } catch (e: Exception) {
                        e.toString()
                    }
                    main.post { finish(value, error) }
                }.start()
            }

            override fun onServiceDisconnected(name: ComponentName) = finish(null, "disconnected")

            override fun onNullBinding(name: ComponentName) = finish(null, "null binding")
        }
        val ok = try {
            context.bindService(Intent().setComponent(COMPONENT), connection, Context.BIND_AUTO_CREATE)
        } catch (e: SecurityException) {
            false
        }
        if (!ok) {
            finish(null, "bind refused")
            return
        }
        main.postAtTime({ finish(null, "timeout") }, connection, android.os.SystemClock.uptimeMillis() + TIMEOUT_MS)
    }

    /// The enum parcels as a presence int and its ordinal, then the value.
    /// A value this HPMS has no constant for is not written.
    private fun write(service: IBinder, cmd: String, value: Int) {
        val calls = HpmsCalls.resolve(StockCallsReader.hpms(context))
        Analytics.log(
            "bt", "stock_calls",
            mapOf("service" to "hpms", "source" to calls.source, "differs" to calls.differences(HpmsCalls.BUILTIN)),
        )
        val (code, ordinal) = HpmsCalls.updateInt(calls, cmd)
        val data = Parcel.obtain()
        val reply = Parcel.obtain()
        try {
            data.writeInterfaceToken(DESCRIPTOR)
            data.writeInt(1)
            data.writeInt(ordinal)
            data.writeInt(value)
            service.transact(code, data, reply, 0)
            reply.readException()
        } finally {
            reply.recycle()
            data.recycle()
        }
    }
}
