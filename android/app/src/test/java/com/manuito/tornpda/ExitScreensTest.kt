package com.manuito.tornpda

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ExitScreensTest {
    @Test
    fun `the dead process keeps its screen after the next one reports`() {
        var saved = ExitScreens.remember("", 100, "profile")
        saved = ExitScreens.remember(saved, 100, "city_map")
        saved = ExitScreens.remember(saved, 200, "profile")
        saved = ExitScreens.remember(saved, 200, "browser_full")

        assertEquals("city_map", ExitScreens.screenOf(saved, 100))
        assertEquals("browser_full", ExitScreens.screenOf(saved, 200))
    }

    @Test
    fun `only two processes are kept`() {
        var saved = ExitScreens.remember("", 100, "city_map")
        saved = ExitScreens.remember(saved, 200, "profile")
        saved = ExitScreens.remember(saved, 300, "travel")

        assertNull(ExitScreens.screenOf(saved, 100))
        assertEquals("profile", ExitScreens.screenOf(saved, 200))
    }

    @Test
    fun `a process that never reported has no screen`() {
        assertNull(ExitScreens.screenOf("", 100))
        assertNull(ExitScreens.screenOf(ExitScreens.remember("", 100, "profile"), 10))
    }
}
