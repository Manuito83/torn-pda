package com.manuito.tornpda;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.SystemClock;
import android.view.View;
import android.widget.RemoteViews;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.TimeZone;

import es.antonborri.home_widget.HomeWidgetBackgroundIntent;

final class WidgetCommon {

    static final String PREFS = "HomeWidgetPreferences";
    static final String CHOICE_PREFIX = "widget_choice_";
    // Same as widgetsPauseAfter in Dart
    private static final long PAUSE_AFTER_SECONDS = 10L * 24 * 60 * 60;

    private WidgetCommon() {
    }

    static boolean isDark(SharedPreferences prefs) {
        return prefs.getBoolean("darkMode", false);
    }

    static int textColor(Context context, boolean dark) {
        return dark ? Color.WHITE : context.getColor(R.color.widget_text_light);
    }

    static int secondaryTextColor(Context context, boolean dark) {
        return context.getColor(dark ? R.color.widget_text_secondary : R.color.widget_text_secondary_light);
    }

    // No recorded open counts as open, switch off never pauses
    static boolean isPaused(SharedPreferences prefs) {
        if (prefs.getBoolean("widgets_pause_off", false)) return false;
        long lastOpen = readTime(prefs, "app_last_open");
        return lastOpen > 0 && nowSeconds() - lastOpen > PAUSE_AFTER_SECONDS;
    }

    static RemoteViews pausedViews(Context context, SharedPreferences prefs) {
        RemoteViews view = new RemoteViews(context.getPackageName(), R.layout.widget_paused);
        boolean dark = isDark(prefs);
        view.setInt(R.id.widget_root, "setBackgroundResource",
                dark ? R.drawable.widget_background_dark : R.drawable.widget_background_light);
        view.setTextColor(R.id.widget_open_app, textColor(context, dark));
        view.setOnClickPendingIntent(R.id.widget_open_app,
                getUniquePendingIntent(context, "OpenApp", "pdaWidget://open:app", 0));
        return view;
    }

    // Background, and Open app until data
    static boolean setupFrame(RemoteViews view, Context context, SharedPreferences prefs, boolean dark) {
        view.setInt(R.id.widget_root, "setBackgroundResource",
                dark ? R.drawable.widget_background_dark : R.drawable.widget_background_light);
        view.setTextColor(R.id.widget_open_app, textColor(context, dark));
        boolean paused = isPaused(prefs);
        if (paused) view.setTextViewText(R.id.widget_open_app, context.getString(R.string.widget_paused));
        boolean hasData = !paused && prefs.getBoolean("background_active", false);
        view.setViewVisibility(R.id.widget_content, hasData ? View.VISIBLE : View.GONE);
        view.setViewVisibility(R.id.widget_open_app, hasData ? View.GONE : View.VISIBLE);
        view.setOnClickPendingIntent(R.id.widget_open_app,
                getUniquePendingIntent(context, "OpenApp", "pdaWidget://open:app", 0));
        return hasData;
    }

    static PendingIntent reloadIntent(Context context) {
        return HomeWidgetBackgroundIntent.INSTANCE.getBroadcast(context, Uri.parse("pdaWidget://reload_clicked"), "Reloading...");
    }

    // Needs the widget_reload include
    static void setupReload(RemoteViews view, Context context, SharedPreferences prefs, boolean dark) {
        view.setInt(R.id.widget_icon_reload, "setColorFilter", secondaryTextColor(context, dark));
        showReloading(view, prefs);
        view.setOnClickPendingIntent(R.id.widget_reload_box, reloadIntent(context));
    }

    static void showReloading(RemoteViews view, SharedPreferences prefs) {
        boolean reloading = prefs.getBoolean("reloading", false);
        view.setViewVisibility(R.id.widget_icon_reload, reloading ? View.INVISIBLE : View.VISIBLE);
        view.setViewVisibility(R.id.widget_icon_reload_active, reloading ? View.VISIBLE : View.GONE);
    }

    static String choice(SharedPreferences prefs, int appWidgetId, String fallback) {
        return prefs.getString(CHOICE_PREFIX + appWidgetId, fallback);
    }

    static void forgetChoices(Context context, int[] appWidgetIds) {
        SharedPreferences.Editor editor = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit();
        for (int id : appWidgetIds) {
            editor.remove(CHOICE_PREFIX + id);
        }
        editor.apply();
    }

    static long nowSeconds() {
        return System.currentTimeMillis() / 1000;
    }

    // Dart may send int or long
    static long readTime(SharedPreferences prefs, String key) {
        try {
            return prefs.getInt(key, 0);
        } catch (ClassCastException e) {
            return prefs.getLong(key, 0);
        }
    }

    static String formatTime(SharedPreferences prefs, long epochSeconds) {
        boolean h12 = "12".equals(prefs.getString("widget_time_format", "24"));
        TimeZone zone = "torn".equals(prefs.getString("widget_time_zone", "local"))
                ? TimeZone.getTimeZone("UTC")
                : TimeZone.getDefault();
        SimpleDateFormat day = new SimpleDateFormat("yyyyMMdd", Locale.US);
        day.setTimeZone(zone);
        boolean today = day.format(new Date(epochSeconds * 1000)).equals(day.format(new Date()));
        String pattern = h12 ? "hh:mm a" : "HH:mm";
        SimpleDateFormat format = new SimpleDateFormat(today ? pattern : "EEE " + pattern, Locale.US);
        format.setTimeZone(zone);
        return format.format(new Date(epochSeconds * 1000));
    }

    static void startCountdown(RemoteViews view, int chronometerId, long endSeconds) {
        long base = SystemClock.elapsedRealtime() + (endSeconds * 1000 - System.currentTimeMillis());
        view.setChronometer(chronometerId, base, null, true);
        view.setChronometerCountDown(chronometerId, true);
    }

    static int cooldownIcon(String type, int level) {
        switch (type) {
            case "booster":
                switch (level) {
                    case 2: return R.drawable.booster2;
                    case 3: return R.drawable.booster3;
                    case 4: return R.drawable.booster4;
                    case 5: return R.drawable.booster5;
                    default: return R.drawable.booster1;
                }
            case "medical":
                switch (level) {
                    case 2: return R.drawable.medical2;
                    case 3: return R.drawable.medical3;
                    case 4: return R.drawable.medical4;
                    case 5: return R.drawable.medical5;
                    default: return R.drawable.medical1;
                }
            default:
                switch (level) {
                    case 2: return R.drawable.drug2;
                    case 3: return R.drawable.drug3;
                    case 4: return R.drawable.drug4;
                    case 5: return R.drawable.drug5;
                    default: return R.drawable.drug1;
                }
        }
    }

    static void bindCooldown(RemoteViews view, Context context, SharedPreferences prefs, boolean dark, String type,
                             int iconId, int modeIconId, int timerId, int textId, int boxId) {
        long end = readTime(prefs, type + "_end");
        boolean running = end > nowSeconds();
        boolean endTimeMode = "endTime".equals(prefs.getString("widget_cooldown_mode", "remaining"));

        view.setImageViewResource(iconId, cooldownIcon(type, prefs.getInt(type + "_level", 0)));
        view.setInt(iconId, "setImageAlpha", running ? 255 : 90);
        view.setInt(modeIconId, "setColorFilter", secondaryTextColor(context, dark));
        view.setTextColor(timerId, textColor(context, dark));
        view.setTextColor(textId, running ? textColor(context, dark) : context.getColor(R.color.widget_green));

        if (!running) {
            view.setViewVisibility(modeIconId, View.GONE);
            view.setViewVisibility(timerId, View.GONE);
            view.setViewVisibility(textId, View.VISIBLE);
            view.setTextViewText(textId, "Ready");
        } else if (endTimeMode) {
            view.setImageViewResource(modeIconId, R.drawable.ic_widget_clock);
            view.setViewVisibility(modeIconId, View.VISIBLE);
            view.setViewVisibility(timerId, View.GONE);
            view.setViewVisibility(textId, View.VISIBLE);
            view.setTextViewText(textId, formatTime(prefs, end));
        } else {
            view.setImageViewResource(modeIconId, R.drawable.ic_widget_hourglass);
            view.setViewVisibility(modeIconId, View.VISIBLE);
            view.setViewVisibility(textId, View.GONE);
            view.setViewVisibility(timerId, View.VISIBLE);
            startCountdown(view, timerId, end);
        }

        view.setOnClickPendingIntent(boxId,
                getUniquePendingIntent(context, type + "Clicked", "pdaWidget://" + type + ":clicked", 0));
    }

    // Earliest pending end among the keys, 0 if none
    static long nextEnd(SharedPreferences prefs, String... keys) {
        long now = nowSeconds();
        long next = 0;
        for (String key : keys) {
            long end = readTime(prefs, key);
            if (end > now && (next == 0 || end < next)) next = end;
        }
        return next;
    }

    // Redraws every copy when a countdown ends
    static void scheduleRedraw(Context context, Class<?> provider, long nextEndSeconds) {
        AlarmManager alarmManager = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        Intent intent = new Intent(context, provider);
        intent.setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE);
        intent.putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS,
                AppWidgetManager.getInstance(context).getAppWidgetIds(new ComponentName(context, provider)));
        PendingIntent pendingIntent = PendingIntent.getBroadcast(context, 0, intent,
                PendingIntent.FLAG_UPDATE_CURRENT | getImmutableFlag());
        if (nextEndSeconds <= 0) {
            alarmManager.cancel(pendingIntent);
            return;
        }
        long triggerAt = nextEndSeconds * 1000 + 1000;
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms()) {
            alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC, triggerAt, pendingIntent);
        } else {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC, triggerAt, pendingIntent);
        }
    }

    static PendingIntent getUniquePendingIntent(Context context, String action, String uri, int requestCode) {
        Intent intent = new Intent(context, MainActivity.class);
        intent.setAction(action);
        intent.setData(Uri.parse(uri));
        return PendingIntent.getActivity(context, requestCode, intent, PendingIntent.FLAG_UPDATE_CURRENT | getImmutableFlag());
    }

    static void setupList(RemoteViews view, Context context, int widgetId, String kind, String action, String link) {
        Intent service = new Intent(context, ListWidgetService.class);
        service.putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId);
        service.putExtra(HomeWidgetList.EXTRA_KIND, kind);
        // One factory per widget copy
        service.setData(Uri.parse(service.toUri(Intent.URI_INTENT_SCHEME)));
        view.setRemoteAdapter(R.id.list_view, service);
        view.setEmptyView(R.id.list_view, R.id.list_notice);

        view.setOnClickPendingIntent(R.id.list_header, getUniquePendingIntent(context, action, link, 0));

        // Every row fills in its own link
        Intent rows = new Intent(context, MainActivity.class);
        rows.setAction(action + "Row");
        view.setPendingIntentTemplate(R.id.list_view,
                PendingIntent.getActivity(context, 0, rows, PendingIntent.FLAG_UPDATE_CURRENT | getMutableFlag()));
    }

    static Intent rowIntent(String link) {
        return new Intent().setData(Uri.parse(link));
    }

    // Fill-in intents need a mutable template
    static int getMutableFlag() {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ? PendingIntent.FLAG_MUTABLE : 0;
    }

    // Mandatory from Android 12
    static int getImmutableFlag() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            return PendingIntent.FLAG_IMMUTABLE;
        } else {
            return 0;
        }
    }
}
