package com.manuito.tornpda;

import android.appwidget.AppWidgetManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.widget.RemoteViews;
import androidx.annotation.NonNull;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

import es.antonborri.home_widget.HomeWidgetProvider;

// Events, messages and logs share this provider
public abstract class HomeWidgetList extends HomeWidgetProvider {

    static final String EXTRA_KIND = "list_kind";

    private final String kind;

    HomeWidgetList(String kind) {
        this.kind = kind;
    }

    @Override
    public void onUpdate(@NonNull Context context, @NonNull AppWidgetManager appWidgetManager, int[] appWidgetIds, @NonNull SharedPreferences prefs) {
        boolean dark = WidgetCommon.isDark(prefs);
        List<JSONObject> items = readItems(prefs, kind);
        int unread = 0;
        for (JSONObject item : items) {
            if (item.optBoolean("unread", false)) unread++;
        }

        String notice;
        if ("logs".equals(kind) && !prefs.getString("logs_error", "").isEmpty()) {
            notice = "Full access key needed";
        } else if (!prefs.contains(kind + "_list")) {
            notice = "Loading...";
        } else {
            notice = "No " + kind;
        }

        String link = link(kind);

        for (int widgetId : appWidgetIds) {
            RemoteViews view = new RemoteViews(context.getPackageName(), R.layout.widget_list);
            if (WidgetCommon.setupFrame(view, context, prefs, dark)) {
                view.setTextViewText(R.id.list_title, kind.substring(0, 1).toUpperCase() + kind.substring(1));
                view.setTextColor(R.id.list_title, WidgetCommon.secondaryTextColor(context, dark));
                view.setTextViewText(R.id.list_unread, unread > 0 ? String.valueOf(unread) : "");
                view.setInt(R.id.list_open, "setColorFilter", WidgetCommon.secondaryTextColor(context, dark));
                WidgetCommon.setupReload(view, context, prefs, dark);
                view.setTextViewText(R.id.list_notice, notice);
                view.setTextColor(R.id.list_notice, WidgetCommon.secondaryTextColor(context, dark));
                WidgetCommon.setupList(view, context, widgetId, kind, kind + "Clicked", link);
            }
            appWidgetManager.updateAppWidget(widgetId, view);
        }
        appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetIds, R.id.list_view);
    }

    static String link(String kind) {
        switch (kind) {
            case "messages": return "pdaWidget://messages:clicked";
            case "logs": return "pdaWidget://shortcut:https://www.torn.com/page.php?sid=log";
            default: return "pdaWidget://events:clicked";
        }
    }

    // Empty list on missing or bad JSON
    static List<JSONObject> readItems(SharedPreferences prefs, String kind) {
        List<JSONObject> items = new ArrayList<>();
        try {
            JSONArray json = new JSONArray(prefs.getString(kind + "_list", "[]"));
            for (int i = 0; i < json.length(); i++) {
                JSONObject item = json.optJSONObject(i);
                if (item != null) items.add(item);
            }
        } catch (JSONException e) {
            items.clear();
        }
        return items;
    }
}
