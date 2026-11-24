package com.manuito.tornpda;

import android.appwidget.AppWidgetManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.widget.RemoteViews;
import androidx.annotation.NonNull;

import org.json.JSONObject;

import java.util.List;

import es.antonborri.home_widget.HomeWidgetProvider;

public class HomeWidgetForeignRestock extends HomeWidgetProvider {

    static final String KIND = "restocks";
    static final String LINK = "pdaWidget://restocks:clicked";

    @Override
    public void onUpdate(@NonNull Context context, @NonNull AppWidgetManager appWidgetManager, int[] appWidgetIds, @NonNull SharedPreferences prefs) {
        boolean dark = WidgetCommon.isDark(prefs);
        List<JSONObject> rows = HomeWidgetList.readItems(prefs, KIND);
        long now = WidgetCommon.nowSeconds();
        long oldest = 0;
        long nextChange = 0;
        for (JSONObject row : rows) {
            long updated = row.optLong("updated", 0);
            if (oldest == 0 || updated < oldest) oldest = updated;
            // Restock text changes at these
            long at = row.optLong("restock_at", 0);
            long[] changes = {row.optLong("stale_at", 0), at, row.optLong("restock_from", 0)};
            for (long change : changes) {
                if (change > now && (nextChange == 0 || change < nextChange)) nextChange = change;
            }
        }
        String source = prefs.getString("restocks_source", "");
        String updatedText = oldest > 0 ? (source.isEmpty() ? "Updated" : source) + " " + WidgetCommon.formatTime(prefs, oldest) : "";
        String error = prefs.getString("restocks_error", "");
        String notice = prefs.contains(KIND + "_list") ? "No items with restock alerts" : error.isEmpty() ? "Loading..." : error;

        for (int widgetId : appWidgetIds) {
            RemoteViews view = new RemoteViews(context.getPackageName(), R.layout.widget_restock);
            if (WidgetCommon.setupFrame(view, context, prefs, dark)) {
                int secondary = WidgetCommon.secondaryTextColor(context, dark);
                view.setTextColor(R.id.list_title, secondary);
                view.setTextViewText(R.id.restock_updated, updatedText);
                view.setTextColor(R.id.restock_updated, secondary);
                view.setInt(R.id.list_open, "setColorFilter", secondary);
                WidgetCommon.setupReload(view, context, prefs, dark);
                view.setTextViewText(R.id.list_notice, notice);
                view.setTextColor(R.id.list_notice, secondary);
                WidgetCommon.setupList(view, context, widgetId, KIND, "RestocksClicked", LINK);
            }
            appWidgetManager.updateAppWidget(widgetId, view);
        }
        appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetIds, R.id.list_view);
        WidgetCommon.scheduleRedraw(context, HomeWidgetForeignRestock.class, nextChange);
    }

    @Override
    public void onDisabled(Context context) {
        WidgetCommon.scheduleRedraw(context, HomeWidgetForeignRestock.class, 0);
    }
}
