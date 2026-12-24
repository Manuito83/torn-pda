package com.manuito.tornpda;

import android.view.Display;
import android.view.Surface;
import android.view.SurfaceHolder;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;

import org.junit.Before;
import org.junit.Test;

import static org.junit.Assert.assertEquals;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

public class RefreshRateControllerTest {
    private final Window window = mock(Window.class);
    private final WindowManager.LayoutParams params = mock(WindowManager.LayoutParams.class);
    private final Display display = mock(Display.class);
    private final SurfaceHolder holder = mock(SurfaceHolder.class);
    private final Surface surface = mock(Surface.class);

    @Before
    public void setUp() {
        View decor = mock(View.class);
        when(window.getDecorView()).thenReturn(decor);
        when(decor.getDisplay()).thenReturn(display);
        when(window.getAttributes()).thenReturn(params);
        when(display.getRefreshRate()).thenReturn(60f);
        when(display.getSupportedRefreshRates()).thenReturn(new float[]{120f, 60f, 30f});
        when(holder.getSurface()).thenReturn(surface);
        when(surface.isValid()).thenReturn(true);
    }

    @Test
    public void requestsHighestRenderRateOnFlutterSurfaceAndWindow() {
        RefreshRateController controller = new RefreshRateController(window, 36);
        controller.surfaceCreated(holder);
        controller.setEnabled(true);
        verify(surface).setFrameRate(120f, Surface.FRAME_RATE_COMPATIBILITY_AT_LEAST);
        verify(window).setAttributes(params);
        assertEquals(120f, params.preferredRefreshRate, 0f);
        assertEquals(0, params.preferredDisplayModeId);
    }

    @Test
    public void followsRecreatedSurfaceAndReleasesBothRequestsOnDisable() {
        RefreshRateController controller = new RefreshRateController(window, 36);
        controller.setEnabled(true);
        controller.surfaceCreated(holder);
        controller.surfaceDestroyed(holder);
        Surface next = mock(Surface.class);
        when(next.isValid()).thenReturn(true);
        when(holder.getSurface()).thenReturn(next);
        controller.surfaceCreated(holder);
        controller.setEnabled(false);
        verify(surface).setFrameRate(120f, Surface.FRAME_RATE_COMPATIBILITY_AT_LEAST);
        verify(next).setFrameRate(120f, Surface.FRAME_RATE_COMPATIBILITY_AT_LEAST);
        verify(next).setFrameRate(0f, Surface.FRAME_RATE_COMPATIBILITY_DEFAULT);
        assertEquals(0f, params.preferredRefreshRate, 0f);
    }

    @Test
    public void ignoresHigherRatesAtAnotherResolutionOnOlderAndroid() {
        Display.Mode current = mode(1080, 2400, 60f);
        Display.Mode fast = mode(1080, 2400, 89.9f);
        Display.Mode other = mode(1440, 3200, 120f);
        when(display.getMode()).thenReturn(current);
        when(display.getSupportedModes()).thenReturn(new Display.Mode[]{current, fast, other});
        RefreshRateController controller = new RefreshRateController(window, 35);
        controller.setEnabled(true);
        controller.surfaceCreated(holder);
        verify(surface).setFrameRate(89.9f, Surface.FRAME_RATE_COMPATIBILITY_DEFAULT);
        assertEquals(89.9f, params.preferredRefreshRate, 0f);
    }

    @Test
    public void disabledAtStartupLeavesAndroidInControl() {
        RefreshRateController controller = new RefreshRateController(window, 36);
        controller.setEnabled(false);
        controller.surfaceCreated(holder);
        controller.reapplyIfEnabled();
        verifyNoInteractions(surface, window);
    }

    @Test
    public void beforeAndroid11OnlySetsWindowPreference() {
        Display.Mode current = mode(1080, 2400, 60f);
        Display.Mode fast = mode(1080, 2400, 90f);
        when(display.getMode()).thenReturn(current);
        when(display.getSupportedModes()).thenReturn(new Display.Mode[]{current, fast});
        RefreshRateController controller = new RefreshRateController(window, 29);
        controller.surfaceCreated(holder);
        controller.setEnabled(true);
        assertEquals(90f, params.preferredRefreshRate, 0f);
        verifyNoInteractions(surface);
    }

    @Test
    public void showsCurrentDisplayRateSeparatelyFromRequestedMaximum() {
        RefreshRateController controller = new RefreshRateController(window, 36);
        controller.setEnabled(true);
        assertEquals(60f, controller.info().get("currentRefreshRate"));
        assertEquals(120, controller.info().get("maximumFramesPerSecond"));
    }

    private static Display.Mode mode(int width, int height, float rate) {
        Display.Mode mode = mock(Display.Mode.class);
        when(mode.getPhysicalWidth()).thenReturn(width);
        when(mode.getPhysicalHeight()).thenReturn(height);
        when(mode.getRefreshRate()).thenReturn(rate);
        return mode;
    }
}
