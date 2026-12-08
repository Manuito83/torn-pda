package com.manuito.tornpda.liveupdates

import java.util.Locale
import java.util.TimeZone
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ScriptLiveUpdateTest {

    @Test
    fun deepLinkKeepsHostPathQueryAndFragment() {
        assertEquals(
            "tornpda://www.torn.com/page.php?sid=racing&x=1#top",
            scriptDeepLink("https://www.torn.com/page.php?sid=racing&x=1#top"),
        )
    }

    @Test
    fun deepLinkConvertsPlainHttpAndIgnoresSchemeCase() {
        assertEquals("tornpda://www.torn.com/gym.php", scriptDeepLink("http://www.torn.com/gym.php"))
        assertEquals("tornpda://www.torn.com/gym.php", scriptDeepLink("HTTPS://www.torn.com/gym.php"))
    }

    @Test
    fun deepLinkFallsBackToTornHome() {
        val home = "tornpda://www.torn.com"
        assertEquals(home, scriptDeepLink(null))
        assertEquals(home, scriptDeepLink(""))
        assertEquals(home, scriptDeepLink("   "))
        assertEquals(home, scriptDeepLink("https://"))
        assertEquals(home, scriptDeepLink("javascript:alert(1)"))
        assertEquals(home, scriptDeepLink("tornpda://www.torn.com/gym.php"))
        // Dotless hosts are in-app routes of the deep link handler
        assertEquals(home, scriptDeepLink("https://travel/live"))
        assertEquals(home, scriptDeepLink("https://settings/browser?highlight=x"))
        assertEquals(home, scriptDeepLink("https://torn.com@example.com/x"))
    }

    @Test
    fun chipTextPrefersTheScriptsOwnText() {
        assertEquals("CHAIN", scriptChipText("CHAIN", 0L))
    }

    @Test
    fun chipTextDefaultsToLocalClockTimeOfTheTarget() {
        // 2026-12-08T12:35:00Z
        val target = 1_796_733_300_000L
        assertEquals("13:35", scriptChipText(null, target, TimeZone.getTimeZone("Europe/Warsaw"), Locale.US))
        assertEquals("07:35", scriptChipText("  ", target, TimeZone.getTimeZone("America/New_York"), Locale.US))
    }

    @Test
    fun payloadIsValidForScriptOnlyWithIdentifierTitleAndTarget() {
        val valid = scriptPayload()
        assertTrue(valid.isValidFor(LiveUpdateActivityType.SCRIPT))
        assertEquals("abc123", valid.contentIdentifier)
        assertEquals("CHAIN", valid.chipText)
        assertEquals("https://www.torn.com/loader.php?sid=attack", valid.urlCallback)

        assertFalse(scriptPayload(stateIdentifier = null).isValidFor(LiveUpdateActivityType.SCRIPT))
        assertFalse(scriptPayload(titleText = " ").isValidFor(LiveUpdateActivityType.SCRIPT))
        assertFalse(scriptPayload(targetTimeTimestamp = null).isValidFor(LiveUpdateActivityType.SCRIPT))
        assertFalse(scriptPayload(targetTimeTimestamp = 0).isValidFor(LiveUpdateActivityType.SCRIPT))
    }

    @Test
    fun scriptSlotHasItsOwnChannelAndNotificationId() {
        val script = LiveUpdateActivityType.SCRIPT
        assertEquals("script", script.wireName)
        assertEquals(script, LiveUpdateActivityType.fromWireName("script"))
        assertEquals("live_updates_script", LiveUpdateNotificationChannel.channelIdFor(script))
        assertEquals(610003, LiveUpdateNotificationChannel.notificationIdFor(script))
        assertNotEquals(
            LiveUpdateNotificationChannel.notificationIdFor(LiveUpdateActivityType.RACING),
            LiveUpdateNotificationChannel.notificationIdFor(script),
        )
        assertNotEquals(
            LiveUpdateNotificationChannel.channelIdFor(LiveUpdateActivityType.TRAVEL),
            LiveUpdateNotificationChannel.channelIdFor(script),
        )
    }

    private fun scriptPayload(
        stateIdentifier: String? = "abc123",
        titleText: String? = "Chain 250",
        targetTimeTimestamp: Int? = 1_796_733_300,
    ): LiveUpdatePayload {
        return LiveUpdatePayload.fromMap(
            LiveUpdateActivityType.SCRIPT,
            mapOf(
                "stateIdentifier" to stateIdentifier,
                "titleText" to titleText,
                "targetTimeTimestamp" to targetTimeTimestamp,
                "chipText" to "CHAIN",
                "urlCallback" to "https://www.torn.com/loader.php?sid=attack",
            ),
        )
    }
}
