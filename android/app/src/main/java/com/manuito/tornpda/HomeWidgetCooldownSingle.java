package com.manuito.tornpda;

import android.appwidget.AppWidgetManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.widget.RemoteViews;
import androidx.annotation.NonNull;

import es.antonborri.home_widget.HomeWidgetProvider;

public class HomeWidgetCooldownSingle extends HomeWidgetProvider {

    @Override
    public void onUpdate(@NonNull Context context, @NonNull AppWidgetManager appWidgetManager, int[] appWidgetIds, @NonNull SharedPreferences prefs) {
        boolean dark = WidgetCommon.isDark(prefs);
        for (int widgetId : appWidgetIds) {
            RemoteViews view = new RemoteViews(context.getPackageName(), R.layout.widget_cooldown_single);
            if (WidgetCommon.setupFrame(view, context, prefs, dark)) {
                String type = WidgetCommon.choice(prefs, widgetId, "drug");
                WidgetCommon.bindCooldown(view, context, prefs, dark, type, R.id.cooldown_icon,
                        R.id.cooldown_mode, R.id.cooldown_timer, R.id.cooldown_text, R.id.widget_content);
            }
            appWidgetManager.updateAppWidget(widgetId, view);
        }
        WidgetCommon.scheduleRedraw(context, HomeWidgetCooldownSingle.class,
                WidgetCommon.nextEnd(prefs, "drug_end", "medical_end", "booster_end"));
    }

    @Override
    public void onDeleted(Context context, int[] appWidgetIds) {
        WidgetCommon.forgetChoices(context, appWidgetIds);
    }

    @Override
    public void onDisabled(Context context) {
        WidgetCommon.scheduleRedraw(context, HomeWidgetCooldownSingle.class, 0);
    }
}
