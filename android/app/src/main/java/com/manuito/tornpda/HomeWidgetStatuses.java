package com.manuito.tornpda;

import android.appwidget.AppWidgetManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.view.View;
import android.widget.RemoteViews;
import androidx.annotation.NonNull;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

import es.antonborri.home_widget.HomeWidgetProvider;

public class HomeWidgetStatuses extends HomeWidgetProvider {

    @Override
    public void onUpdate(@NonNull Context context, @NonNull AppWidgetManager appWidgetManager, int[] appWidgetIds, @NonNull SharedPreferences prefs) {
        boolean dark = WidgetCommon.isDark(prefs);
        long now = WidgetCommon.nowSeconds();

        Set<String> hidden = new HashSet<>();
        List<JSONObject> icons = new ArrayList<>();
        long next = 0;
        try {
            JSONArray hiddenJson = new JSONArray(prefs.getString("status_icons_hidden", "[]"));
            for (int i = 0; i < hiddenJson.length(); i++) {
                hidden.add(hiddenJson.getString(i));
            }
        } catch (JSONException e) {
            hidden.clear();
        }
        try {
            JSONArray iconsJson = new JSONArray(prefs.getString("status_icons", "[]"));
            for (int i = 0; i < iconsJson.length(); i++) {
                JSONObject icon = iconsJson.getJSONObject(i);
                String id = icon.getString("id");
                long until = icon.optLong("until", 0);
                if (iconDrawable(id) == 0 || hidden.contains(id) || (until > 0 && until <= now)) continue;
                icons.add(icon);
                if (until <= 0) continue;
                // Days text changes every hour
                long left = until - now;
                long change = left >= 86400 ? now + left % 3600 : until;
                if (next == 0 || change < next) next = change;
            }
        } catch (JSONException e) {
            icons.clear();
        }

        for (int widgetId : appWidgetIds) {
            RemoteViews view = new RemoteViews(context.getPackageName(), R.layout.widget_statuses);
            if (WidgetCommon.setupFrame(view, context, prefs, dark)) {
                view.setTextColor(R.id.statuses_title, WidgetCommon.secondaryTextColor(context, dark));
                view.setTextColor(R.id.statuses_empty, WidgetCommon.secondaryTextColor(context, dark));
                WidgetCommon.setupReload(view, context, prefs, dark);
                view.removeAllViews(R.id.statuses_grid);

                // 36dp cells, 34dp rows under title
                Bundle options = appWidgetManager.getAppWidgetOptions(widgetId);
                int columns = Math.max(3, options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 110) / 36);
                int rows = Math.max(1, (options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 40) - 29) / 34);
                int shown = Math.min(icons.size(), columns * rows);
                RemoteViews row = null;
                for (int i = 0; i < shown; i++) {
                    if (i % columns == 0) {
                        if (row != null) view.addView(R.id.statuses_grid, row);
                        row = new RemoteViews(context.getPackageName(), R.layout.widget_status_row);
                    }
                    JSONObject icon = icons.get(i);
                    String id = icon.optString("id");
                    long until = icon.optLong("until", 0);
                    long left = until - now;
                    RemoteViews cell = new RemoteViews(context.getPackageName(), R.layout.widget_status_icon);
                    cell.setImageViewResource(R.id.status_icon, iconDrawable(id));
                    cell.setTextColor(R.id.status_timer, WidgetCommon.textColor(context, dark));
                    cell.setTextColor(R.id.status_time, WidgetCommon.textColor(context, dark));
                    if (left >= 86400) {
                        cell.setTextViewText(R.id.status_time, left / 86400 + "d " + left % 86400 / 3600 + "h");
                        cell.setViewVisibility(R.id.status_time, View.VISIBLE);
                    } else if (until > 0) {
                        cell.setViewVisibility(R.id.status_time, View.GONE);
                        cell.setViewVisibility(R.id.status_timer, View.VISIBLE);
                        WidgetCommon.startCountdown(cell, R.id.status_timer, until);
                    }
                    String action = iconAction(id);
                    if (action != null) {
                        cell.setOnClickPendingIntent(R.id.status_cell,
                                WidgetCommon.getUniquePendingIntent(context, action, "pdaWidget://" + action, 0));
                    }
                    row.addView(R.id.status_row, cell);
                }
                if (row != null) {
                    // Blank cells keep the last row aligned
                    for (int i = shown % columns; i > 0 && i < columns; i++) {
                        row.addView(R.id.status_row, new RemoteViews(context.getPackageName(), R.layout.widget_status_icon));
                    }
                    view.addView(R.id.statuses_grid, row);
                }
                view.setViewVisibility(R.id.statuses_grid, icons.isEmpty() ? View.GONE : View.VISIBLE);
                view.setViewVisibility(R.id.statuses_empty, icons.isEmpty() ? View.VISIBLE : View.GONE);
                view.setOnClickPendingIntent(R.id.widget_content,
                        WidgetCommon.getUniquePendingIntent(context, "OpenApp", "pdaWidget://open:app", 0));
            }
            appWidgetManager.updateAppWidget(widgetId, view);
        }
        WidgetCommon.scheduleRedraw(context, HomeWidgetStatuses.class, next);
    }

    @Override
    public void onAppWidgetOptionsChanged(Context context, AppWidgetManager appWidgetManager, int appWidgetId, Bundle newOptions) {
        onUpdate(context, appWidgetManager, new int[]{appWidgetId},
                context.getSharedPreferences(WidgetCommon.PREFS, Context.MODE_PRIVATE));
    }

    @Override
    public void onDisabled(Context context) {
        WidgetCommon.scheduleRedraw(context, HomeWidgetStatuses.class, 0);
    }

    // iOS links, null opens the app
    private static String iconAction(String id) {
        switch (id) {
            case "icon15": return "hospital:status:icon:clicked";
            case "icon16": return "jail:status:icon:clicked";
            case "icon17":
            case "icon18": return "racing:clicked";
            case "icon20": return "education:clicked";
            case "icon29":
            case "icon30": return "bank:clicked";
            case "icon39":
            case "icon40":
            case "icon41":
            case "icon42":
            case "icon43": return "booster:clicked";
            case "icon44":
            case "icon45":
            case "icon46":
            case "icon47":
            case "icon48": return "medical:clicked";
            case "icon49":
            case "icon50":
            case "icon51":
            case "icon52":
            case "icon53": return "drug:clicked";
            default: return null;
        }
    }

    // Profile icons only, 0 otherwise
    private static int iconDrawable(String id) {
        switch (id) {
            case "icon3": return R.drawable.status_icon3;
            case "icon4": return R.drawable.status_icon4;
            case "icon12": return R.drawable.status_icon12;
            case "icon13": return R.drawable.status_icon13;
            case "icon15": return R.drawable.hospital;
            case "icon16": return R.drawable.jail;
            case "icon17": return R.drawable.racing_progress;
            case "icon18": return R.drawable.racing_completed;
            case "icon20": return R.drawable.status_icon20;
            case "icon29": return R.drawable.status_icon29;
            case "icon30": return R.drawable.status_icon30;
            case "icon31": return R.drawable.status_icon31;
            case "icon32": return R.drawable.status_icon32;
            case "icon33": return R.drawable.status_icon33;
            case "icon37": return R.drawable.status_icon37;
            case "icon39": return R.drawable.booster1;
            case "icon40": return R.drawable.booster2;
            case "icon41": return R.drawable.booster3;
            case "icon42": return R.drawable.booster4;
            case "icon43": return R.drawable.booster5;
            case "icon44": return R.drawable.medical1;
            case "icon45": return R.drawable.medical2;
            case "icon46": return R.drawable.medical3;
            case "icon47": return R.drawable.medical4;
            case "icon48": return R.drawable.medical5;
            case "icon49": return R.drawable.drug1;
            case "icon50": return R.drawable.drug2;
            case "icon51": return R.drawable.drug3;
            case "icon52": return R.drawable.drug4;
            case "icon53": return R.drawable.drug5;
            case "icon57": return R.drawable.status_icon57;
            case "icon58": return R.drawable.status_icon58;
            case "icon59": return R.drawable.status_icon59;
            case "icon60": return R.drawable.status_icon60;
            case "icon61": return R.drawable.status_icon61;
            case "icon63": return R.drawable.status_icon63;
            case "icon64": return R.drawable.status_icon64;
            case "icon65": return R.drawable.status_icon65;
            case "icon66": return R.drawable.status_icon66;
            case "icon67": return R.drawable.status_icon67;
            case "icon68": return R.drawable.status_icon68;
            case "icon75": return R.drawable.status_icon75;
            case "icon76": return R.drawable.status_icon76;
            case "icon78": return R.drawable.status_icon78;
            case "icon79": return R.drawable.status_icon79;
            case "icon80": return R.drawable.status_icon80;
            case "icon81": return R.drawable.status_icon81;
            case "icon83": return R.drawable.status_icon83;
            case "icon84": return R.drawable.status_icon84;
            case "icon85": return R.drawable.status_icon85;
            case "icon86": return R.drawable.status_icon86;
            default: return 0;
        }
    }
}
