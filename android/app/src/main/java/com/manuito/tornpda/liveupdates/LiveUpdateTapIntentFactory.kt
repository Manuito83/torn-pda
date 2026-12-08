package com.manuito.tornpda.liveupdates

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import com.manuito.tornpda.MainActivity

class LiveUpdateTapIntentFactory(private val context: Context) {

    fun buildTravelTapIntent(sessionId: String, travelIdentifier: String?): PendingIntent {
        return buildTapIntent(
            sessionId = sessionId,
            action = LiveUpdateIntentExtras.ACTION_TRAVEL_LIVE_UPDATE,
            route = LiveUpdateIntentExtras.ROUTE_TRAVEL,
            entryPoint = LiveUpdateIntentExtras.ENTRY_POINT_TRAVEL,
            contentIdentifier = travelIdentifier,
        )
    }

    fun buildRacingTapIntent(sessionId: String, stateIdentifier: String?): PendingIntent {
        return buildTapIntent(
            sessionId = sessionId,
            action = LiveUpdateIntentExtras.ACTION_RACING_LIVE_UPDATE,
            route = LiveUpdateIntentExtras.ROUTE_RACING,
            entryPoint = LiveUpdateIntentExtras.ENTRY_POINT_RACING,
            contentIdentifier = stateIdentifier,
        )
    }

    fun buildScriptTapIntent(sessionId: String, stateIdentifier: String?, urlCallback: String?): PendingIntent {
        return buildTapIntent(
            sessionId = sessionId,
            action = LiveUpdateIntentExtras.ACTION_SCRIPT_LIVE_UPDATE,
            route = LiveUpdateIntentExtras.ROUTE_SCRIPT,
            entryPoint = LiveUpdateIntentExtras.ENTRY_POINT_SCRIPT,
            contentIdentifier = stateIdentifier,
            urlCallback = urlCallback,
        )
    }

    private fun buildTapIntent(
        sessionId: String,
        action: String,
        route: String,
        entryPoint: String,
        contentIdentifier: String?,
        urlCallback: String? = null,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            this.action = action
            data = Uri.parse(
                when (route) {
                    LiveUpdateIntentExtras.ROUTE_TRAVEL -> "tornpda://travel/live"
                    LiveUpdateIntentExtras.ROUTE_RACING -> "tornpda://www.torn.com/page.php?sid=racing"
                    LiveUpdateIntentExtras.ROUTE_SCRIPT -> scriptDeepLink(urlCallback)
                    else -> "tornpda://www.torn.com"
                }
            )
            putExtra(LiveUpdateIntentExtras.EXTRA_TARGET_ROUTE, route)
            putExtra(LiveUpdateIntentExtras.EXTRA_ENTRY_POINT, entryPoint)
            putExtra(LiveUpdateIntentExtras.EXTRA_SESSION_ID, sessionId)
            contentIdentifier?.let {
                putExtra(LiveUpdateIntentExtras.EXTRA_CONTENT_IDENTIFIER, it)
            }
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }

        val pendingIntentFlags = PendingIntent.FLAG_UPDATE_CURRENT or immutableFlag()
        val requestCode = sessionId.hashCode()
        return PendingIntent.getActivity(context, requestCode, intent, pendingIntentFlags)
    }

    private fun immutableFlag(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE
        } else {
            0
        }
    }
}

private const val DEFAULT_SCRIPT_DEEP_LINK = "tornpda://www.torn.com"

/** Turns a script's http(s) link into the `tornpda://` deep link the app already routes */
internal fun scriptDeepLink(urlCallback: String?): String {
    val url = urlCallback?.trim().orEmpty()
    val rest = when {
        url.startsWith("https://", ignoreCase = true) -> url.substring("https://".length)
        url.startsWith("http://", ignoreCase = true) -> url.substring("http://".length)
        else -> return DEFAULT_SCRIPT_DEEP_LINK
    }
    // Dotless hosts (travel, settings, map) are in-app routes, not web pages
    val host = rest.substringBefore('/').substringBefore('?').substringBefore('#')
    return if (!host.contains('.') || host.contains('@')) DEFAULT_SCRIPT_DEEP_LINK else "tornpda://$rest"
}
