package com.manuito.tornpda;

import android.appwidget.AppWidgetManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.view.View;
import android.widget.RemoteViews;
import androidx.annotation.NonNull;

import es.antonborri.home_widget.HomeWidgetProvider;

public class HomeWidgetChain extends HomeWidgetProvider {

    @Override
    public void onUpdate(@NonNull Context context, @NonNull AppWidgetManager appWidgetManager, int[] appWidgetIds, @NonNull SharedPreferences prefs) {
        boolean dark = WidgetCommon.isDark(prefs);
        long now = WidgetCommon.nowSeconds();
        long timeoutEnd = WidgetCommon.readTime(prefs, "chain_timeout_end");
        long cooldownEnd = WidgetCommon.readTime(prefs, "chain_cooldown_end");
        int current = prefs.getInt("chain_current", 0);
        int max = prefs.getInt("chain_max", 10);

        for (int widgetId : appWidgetIds) {
            RemoteViews view = new RemoteViews(context.getPackageName(), R.layout.widget_chain);
            if (WidgetCommon.setupFrame(view, context, prefs, dark)) {
                view.setImageViewResource(R.id.chain_icon, dark ? R.drawable.chain_mini_white : R.drawable.chain_mini);
                view.setTextViewText(R.id.chain_count, String.valueOf(current));
                view.setTextColor(R.id.chain_count, WidgetCommon.textColor(context, dark));
                view.setProgressBar(R.id.chain_bar, Math.max(max, 1), Math.min(current, max), false);
                view.setTextColor(R.id.chain_next, WidgetCommon.secondaryTextColor(context, dark));
                view.setViewVisibility(R.id.chain_timer, View.GONE);

                if (cooldownEnd > now) {
                    view.setTextViewText(R.id.chain_next, "Cooldown");
                    view.setTextColor(R.id.chain_timer, WidgetCommon.textColor(context, dark));
                    view.setViewVisibility(R.id.chain_timer, View.VISIBLE);
                    WidgetCommon.startCountdown(view, R.id.chain_timer, cooldownEnd);
                } else {
                    view.setTextViewText(R.id.chain_next, max > current ? "Next " + max : "");
                    if (current > 0 && timeoutEnd > now) {
                        view.setTextColor(R.id.chain_timer, timeoutEnd - now < 60
                                ? context.getColor(R.color.widget_red) : WidgetCommon.textColor(context, dark));
                        view.setViewVisibility(R.id.chain_timer, View.VISIBLE);
                        WidgetCommon.startCountdown(view, R.id.chain_timer, timeoutEnd);
                    }
                }

                view.setOnClickPendingIntent(R.id.widget_content, WidgetCommon.getUniquePendingIntent(context,
                        "ChainBoxClicked", "pdaWidget://chain:box:clicked", 0));
            }
            appWidgetManager.updateAppWidget(widgetId, view);
        }

        // Also a minute before timeout, for red
        long next = 0;
        for (long time : new long[]{cooldownEnd, timeoutEnd - 60, timeoutEnd}) {
            if (time > now && (next == 0 || time < next)) next = time;
        }
        WidgetCommon.scheduleRedraw(context, HomeWidgetChain.class, next);
    }

    @Override
    public void onDisabled(Context context) {
        WidgetCommon.scheduleRedraw(context, HomeWidgetChain.class, 0);
    }
}
