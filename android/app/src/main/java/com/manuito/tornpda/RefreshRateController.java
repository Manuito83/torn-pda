package com.manuito.tornpda;

import android.os.Build;
import android.util.Log;
import android.view.Display;
import android.view.Surface;
import android.view.SurfaceHolder;
import android.view.Window;
import android.view.WindowManager;

import androidx.annotation.ChecksSdkIntAtLeast;

import java.util.HashMap;
import java.util.Map;

/** Requests a refresh rate without selecting a different display resolution. */
final class RefreshRateController implements SurfaceHolder.Callback {
    private final Window window;
    @ChecksSdkIntAtLeast(api = Build.VERSION_CODES.R)
    private final boolean supportsSurfaceRate;
    @ChecksSdkIntAtLeast(api = Build.VERSION_CODES.BAKLAVA)
    private final boolean supportsRenderRates;
    private SurfaceHolder holder;
    private boolean enabled;

    RefreshRateController(Window window, int sdk) {
        this.window = window;
        supportsSurfaceRate = sdk >= Build.VERSION_CODES.R;
        supportsRenderRates = sdk >= Build.VERSION_CODES.BAKLAVA;
    }

    private float maxRate(Display display) {
        if (supportsRenderRates) {
            // Android 16 exposes render rates for adaptive refresh rate displays.
            float max = 0f;
            for (float rate : display.getSupportedRefreshRates()) {
                max = Math.max(max, rate);
            }
            if (max > 0f) return max;
        }

        Display.Mode current = display.getMode();
        float max = current.getRefreshRate();
        for (Display.Mode mode : display.getSupportedModes()) {
            if (mode.getPhysicalWidth() == current.getPhysicalWidth()
                    && mode.getPhysicalHeight() == current.getPhysicalHeight()) {
                max = Math.max(max, mode.getRefreshRate());
            }
        }
        return max;
    }

    Map<String, Object> info() {
        Map<String, Object> info = new HashMap<>();
        Display display = window.getDecorView().getDisplay();
        if (display != null) {
            info.put("currentRefreshRate", display.getRefreshRate());
            info.put("maximumFramesPerSecond", Math.round(maxRate(display)));
        }
        return info;
    }

    void setEnabled(boolean enabled) {
        if (!this.enabled && !enabled) return;
        this.enabled = enabled;
        apply();
    }

    void reapplyIfEnabled() {
        if (enabled) apply();
    }

    private void apply() {
        float rate = 0f; // Return control to Android when disabled.
        if (enabled) {
            Display display = window.getDecorView().getDisplay();
            if (display == null) return;
            rate = maxRate(display);
        }

        WindowManager.LayoutParams params = window.getAttributes();
        if (params.preferredRefreshRate != rate) {
            params.preferredRefreshRate = rate;
            window.setAttributes(params);
        }

        // Flutter normally draws into its own SurfaceView, separate from the window.
        if (supportsSurfaceRate && holder != null) {
            Surface surface = holder.getSurface();
            if (surface.isValid()) {
                try {
                    int compatibility = supportsRenderRates && enabled
                            ? Surface.FRAME_RATE_COMPATIBILITY_AT_LEAST
                            : Surface.FRAME_RATE_COMPATIBILITY_DEFAULT;
                    surface.setFrameRate(rate, compatibility);
                } catch (IllegalArgumentException | IllegalStateException e) {
                    Log.w("RefreshRate", "Using the window preference only", e);
                }
            }
        }
    }

    @Override
    public void surfaceCreated(SurfaceHolder holder) {
        this.holder = holder;
        reapplyIfEnabled();
    }

    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        this.holder = null;
    }

    @Override
    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {
        reapplyIfEnabled();
    }
}
