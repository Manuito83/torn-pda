package com.manuito.tornpda.liveupdates

import android.annotation.SuppressLint
import android.app.NotificationManager
import android.content.Context
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.getSystemService

/** Renders the single Live Update slot that user scripts share */
class AndroidScriptLiveUpdateAdapter(
    private val context: Context,
    private val tapIntentFactory: LiveUpdateTapIntentFactory,
) : LiveUpdateAdapter, LiveUpdateNotificationReceiver.Listener {

    private val notificationManager = NotificationManagerCompat.from(context)
    private val notificationFactory = ScriptLiveUpdateNotificationFactory(context)
    private var listener: LiveUpdateAdapterListener? = null
    private var activeSessionId: String? = null
    private var cachedPayload: LiveUpdatePayload? = null

    init {
        LiveUpdateNotificationReceiver.registerListener(this)
    }

    @SuppressLint("MissingPermission")
    override fun startOrUpdate(sessionId: String, payload: LiveUpdatePayload): LiveUpdateAdapterResult {
        // targetTimeTimestamp is in Unix seconds, as for racing
        if (isExpired(payload)) {
            return LiveUpdateAdapterResult(
                status = LiveUpdateRequestStatus.ERROR,
                errorMessage = "Live Update target time has already passed",
            )
        }

        LiveUpdateNotificationChannel.ensureCreated(context, LiveUpdateActivityType.SCRIPT)
        LiveUpdateNotificationChannel.sweepForeignIds(context, LiveUpdateActivityType.SCRIPT)
        val previous = cachedPayload
        val isExistingSession = activeSessionId == sessionId && previous != null && !isExpired(previous)

        val tapIntent = tapIntentFactory.buildScriptTapIntent(sessionId, payload.stateIdentifier, payload.urlCallback)
        val dismissIntent = LiveUpdateNotificationReceiver.createDismissIntent(context, sessionId)
        notificationManager.notify(
            LiveUpdateNotificationChannel.SCRIPT_NOTIFICATION_ID,
            notificationFactory.build(payload, tapIntent, dismissIntent),
        )
        activeSessionId = sessionId
        cachedPayload = payload

        return LiveUpdateAdapterResult(
            status = if (isExistingSession) LiveUpdateRequestStatus.UPDATED else LiveUpdateRequestStatus.STARTED,
        )
    }

    override fun end(sessionId: String?): LiveUpdateAdapterResult {
        // Cancelling a card that is not showing is a no-op, which keeps this idempotent
        notificationManager.cancel(LiveUpdateNotificationChannel.SCRIPT_NOTIFICATION_ID)
        activeSessionId = null
        cachedPayload = null
        return LiveUpdateAdapterResult(status = LiveUpdateRequestStatus.UPDATED)
    }

    // Also asks the system: a card removed behind our back (timeout, cancel-all) must not
    // leave the manager deduping the next identical request
    override fun isActivityActive(): Boolean = cachedPayload?.let { !isExpired(it) } == true && isCardShowing()

    override fun setListener(listener: LiveUpdateAdapterListener?) {
        this.listener = listener
    }

    override fun onNotificationDismissed(sessionId: String) {
        if (sessionId != activeSessionId) return
        listener?.onStatus(
            LiveUpdateStatusEvent(
                sessionId = sessionId,
                status = LiveUpdateLifecycleStatus.DISMISSED,
                surface = LiveUpdateSurface.NOTIFICATION,
            ),
        )
        activeSessionId = null
        cachedPayload = null
    }

    private fun isCardShowing(): Boolean {
        val manager = context.getSystemService<NotificationManager>() ?: return true
        return manager.activeNotifications.any { it.id == LiveUpdateNotificationChannel.SCRIPT_NOTIFICATION_ID }
    }

    private fun isExpired(payload: LiveUpdatePayload): Boolean =
        (payload.targetTimeTimestamp ?: 0L) * 1000 <= System.currentTimeMillis()
}
