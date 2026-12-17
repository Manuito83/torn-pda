package com.manuito.tornpda

import android.content.SharedPreferences
import java.lang.reflect.Proxy
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.TextStyle
import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Test

class WidgetCommonTest {

    // Every read returns its default
    private val prefs = Proxy.newProxyInstance(
        javaClass.classLoader,
        arrayOf(SharedPreferences::class.java),
    ) { _, _, args -> args?.get(1) } as SharedPreferences

    private fun at(day: LocalDate, hour: Int, minute: Int) =
        day.atTime(hour, minute).atZone(ZoneId.systemDefault()).toEpochSecond()

    private fun weekday(day: LocalDate) = day.dayOfWeek.getDisplayName(TextStyle.SHORT, Locale.US)

    @Test
    fun timeNotTodayShowsTheWeekday() {
        val today = LocalDate.now()
        val tomorrow = today.plusDays(1)
        val yesterday = today.minusDays(1)
        assertEquals("12:00", WidgetCommon.formatTime(prefs, at(today, 12, 0)))
        assertEquals("${weekday(tomorrow)} 00:08", WidgetCommon.formatTime(prefs, at(tomorrow, 0, 8)))
        assertEquals("${weekday(yesterday)} 23:00", WidgetCommon.formatTime(prefs, at(yesterday, 23, 0)))
    }
}
