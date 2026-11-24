package com.manuito.tornpda;

import android.appwidget.AppWidgetManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.widget.RemoteViews;
import androidx.annotation.NonNull;

import es.antonborri.home_widget.HomeWidgetProvider;

public class HomeWidgetCooldowns extends HomeWidgetProvider {

    @Override
    public void onUpdate(@NonNull Context context, @NonNull AppWidgetManager appWidgetManager, int[] appWidgetIds, @NonNull SharedPreferences prefs) {
        boolean dark = WidgetCommon.isDark(prefs);
        for (int widgetId : appWidgetIds) {
            RemoteViews view = new RemoteViews(context.getPackageName(), R.layout.widget_cooldowns);
            if (WidgetCommon.setupFrame(view, context, prefs, dark)) {
                WidgetCommon.bindCooldown(view, context, prefs, dark, "drug", R.id.cooldown_drug_icon,
                        R.id.cooldown_drug_mode, R.id.cooldown_drug_timer, R.id.cooldown_drug_text, R.id.cooldown_drug_box);
                WidgetCommon.bindCooldown(view, context, prefs, dark, "medical", R.id.cooldown_medical_icon,
                        R.id.cooldown_medical_mode, R.id.cooldown_medical_timer, R.id.cooldown_medical_text, R.id.cooldown_medical_box);
                WidgetCommon.bindCooldown(view, context, prefs, dark, "booster", R.id.cooldown_booster_icon,
                        R.id.cooldown_booster_mode, R.id.cooldown_booster_timer, R.id.cooldown_booster_text, R.id.cooldown_booster_box);
            }
            appWidgetManager.updateAppWidget(widgetId, view);
        }
        WidgetCommon.scheduleRedraw(context, HomeWidgetCooldowns.class,
                WidgetCommon.nextEnd(prefs, "drug_end", "medical_end", "booster_end"));
    }

    @Override
    public void onDisabled(Context context) {
        WidgetCommon.scheduleRedraw(context, HomeWidgetCooldowns.class, 0);
    }
}
