package com.manuito.tornpda.liveupdates

import android.app.Notification
import android.app.PendingIntent
import android.content.Context
import android.os.Build
import androidx.core.app.NotificationCompat
import com.manuito.tornpda.R
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/**
 * Builds the Live Update a user script requests: a promoted-ongoing chip with a
 * countdown to the target time. The system removes it at the target time through
 * the notification timeout, so it goes away even if the app has been killed.
 */
class ScriptLiveUpdateNotificationFactory(
    private val context: Context,
) {

    private val channelId = LiveUpdateNotificationChannel.channelIdFor(LiveUpdateActivityType.SCRIPT)

    fun build(
        payload: LiveUpdatePayload,
        tapIntent: PendingIntent,
        dismissIntent: PendingIntent,
        nowMillis: Long = System.currentTimeMillis(),
    ): Notification {
        val targetMillis = (payload.targetTimeTimestamp ?: 0L) * 1000
        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.drawable.notification_icon)
            .setContentTitle(payload.titleText)
            .setContentIntent(tapIntent)
            .setDeleteIntent(dismissIntent)
            .setOnlyAlertOnce(true)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            // Ongoing only where the user can still swipe it away (Android 14+)
            .setOngoing(Build.VERSION.SDK_INT >= 34)
            .setShowWhen(true)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setWhen(targetMillis)
            .setTimeoutAfter((targetMillis - nowMillis).coerceAtLeast(1L))
            .setRequestPromotedOngoing(true)
            .setShortCriticalText(scriptChipText(payload.chipText, targetMillis))

        payload.bodyText?.takeIf { it.isNotBlank() }?.let {
            builder.setContentText(it)
            builder.setStyle(NotificationCompat.BigTextStyle().bigText(it))
        }

        return builder.build()
    }
}

/** The script's own chip text, or the local clock time of the target (HH:mm) */
internal fun scriptChipText(
    chipText: String?,
    targetMillis: Long,
    timeZone: TimeZone = TimeZone.getDefault(),
    locale: Locale = Locale.getDefault(),
): String {
    chipText?.takeIf { it.isNotBlank() }?.let { return it }
    return SimpleDateFormat("HH:mm", locale).apply { this.timeZone = timeZone }.format(Date(targetMillis))
}
