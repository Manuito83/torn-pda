package com.manuito.tornpda;

import android.appwidget.AppWidgetManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.view.View;
import android.widget.RemoteViews;
import androidx.annotation.NonNull;

import es.antonborri.home_widget.HomeWidgetProvider;

public class HomeWidgetBarSingle extends HomeWidgetProvider {

    @Override
    public void onUpdate(@NonNull Context context, @NonNull AppWidgetManager appWidgetManager, int[] appWidgetIds, @NonNull SharedPreferences prefs) {
        boolean dark = WidgetCommon.isDark(prefs);
        for (int widgetId : appWidgetIds) {
            RemoteViews view = new RemoteViews(context.getPackageName(), R.layout.widget_bar_single);
            if (WidgetCommon.setupFrame(view, context, prefs, dark)) {
                String bar = WidgetCommon.choice(prefs, widgetId, "energy");
                int icon;
                int progressId;
                switch (bar) {
                    case "nerve":
                        icon = R.drawable.nerve_mini;
                        progressId = R.id.bar_progress_nerve;
                        break;
                    case "happy":
                        icon = R.drawable.happy_mini;
                        progressId = R.id.bar_progress_happy;
                        break;
                    case "life":
                        icon = R.drawable.life_mini;
                        progressId = R.id.bar_progress_life;
                        break;
                    default:
                        bar = "energy";
                        icon = R.drawable.energy_mini;
                        progressId = R.id.bar_progress_energy;
                        break;
                }

                int current = prefs.getInt(bar + "_current", 0);
                int max = prefs.getInt(bar + "_max", 100);
                long fullAt = WidgetCommon.readTime(prefs, bar + "_full_at");
                boolean filling = fullAt > WidgetCommon.nowSeconds();
                if (fullAt > 0 && !filling) current = Math.max(current, max);

                view.setImageViewResource(R.id.bar_icon, icon);
                view.setTextViewText(R.id.bar_value, current + "/" + max);
                view.setTextColor(R.id.bar_value, WidgetCommon.textColor(context, dark));

                int[] progressIds = {R.id.bar_progress_energy, R.id.bar_progress_nerve, R.id.bar_progress_happy, R.id.bar_progress_life};
                for (int id : progressIds) {
                    view.setViewVisibility(id, id == progressId ? View.VISIBLE : View.GONE);
                }
                view.setProgressBar(progressId, max, Math.min(current, max), false);

                view.setTextViewText(R.id.bar_full, filling ? "Full " + WidgetCommon.formatTime(prefs, fullAt) : "Full");
                view.setTextColor(R.id.bar_full, WidgetCommon.secondaryTextColor(context, dark));

                view.setOnClickPendingIntent(R.id.widget_content, WidgetCommon.getUniquePendingIntent(context,
                        bar + "BoxClicked", "pdaWidget://" + bar + ":box:clicked", 0));
            }
            appWidgetManager.updateAppWidget(widgetId, view);
        }
        WidgetCommon.scheduleRedraw(context, HomeWidgetBarSingle.class,
                WidgetCommon.nextEnd(prefs, "energy_full_at", "nerve_full_at", "happy_full_at", "life_full_at"));
    }

    @Override
    public void onDeleted(Context context, int[] appWidgetIds) {
        WidgetCommon.forgetChoices(context, appWidgetIds);
    }

    @Override
    public void onDisabled(Context context) {
        WidgetCommon.scheduleRedraw(context, HomeWidgetBarSingle.class, 0);
    }
}
