package com.manuito.tornpda;

import android.appwidget.AppWidgetManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.view.View;
import android.widget.RemoteViews;
import androidx.annotation.NonNull;

import com.manuito.tornpda.liveupdates.TravelLiveUpdateAssets;

import es.antonborri.home_widget.HomeWidgetProvider;

public class HomeWidgetTravel extends HomeWidgetProvider {

    @Override
    public void onUpdate(@NonNull Context context, @NonNull AppWidgetManager appWidgetManager, int[] appWidgetIds, @NonNull SharedPreferences prefs) {
        boolean dark = WidgetCommon.isDark(prefs);
        for (int widgetId : appWidgetIds) {
            RemoteViews view = new RemoteViews(context.getPackageName(), R.layout.widget_travel);
            if (WidgetCommon.setupFrame(view, context, prefs, dark)) {
                String state = prefs.getString("travel_state", "none");
                String destination = prefs.getString("travel_destination", "");
                long arrival = WidgetCommon.readTime(prefs, "travel_arrival");
                boolean flying = "traveling".equals(state) && arrival > WidgetCommon.nowSeconds();
                // Status is stale if landed since refresh
                String status = prefs.getString("status", "");
                if ("traveling".equals(state) && !flying) {
                    state = "Torn".equals(destination) ? "none" : "abroad";
                    status = "Okay";
                }

                view.setTextColor(R.id.travel_title, WidgetCommon.textColor(context, dark));
                view.setTextColor(R.id.travel_timer, WidgetCommon.textColor(context, dark));
                view.setTextColor(R.id.travel_detail, WidgetCommon.secondaryTextColor(context, dark));
                view.setViewVisibility(R.id.travel_flight, flying ? View.VISIBLE : View.GONE);

                if (flying) {
                    boolean returning = "Torn".equals(destination);
                    view.setImageViewResource(R.id.travel_plane, returning ? R.drawable.plane_left : R.drawable.plane_right);
                    view.setImageViewResource(R.id.travel_flag, TravelLiveUpdateAssets.INSTANCE.flagIconFor(destination, null));
                    view.setTextViewText(R.id.travel_title, destination);
                    WidgetCommon.startCountdown(view, R.id.travel_timer, arrival);
                    view.setTextViewText(R.id.travel_detail,
                            context.getString(R.string.live_update_eta_pattern, WidgetCommon.formatTime(prefs, arrival)));
                } else if ("abroad".equals(state)) {
                    view.setImageViewResource(R.id.travel_flag, TravelLiveUpdateAssets.INSTANCE.flagIconFor(destination, null));
                    view.setTextViewText(R.id.travel_title, destination);
                    view.setTextViewText(R.id.travel_detail, "Visiting");
                } else {
                    view.setImageViewResource(R.id.travel_flag, R.drawable.ball_torn);
                    view.setTextViewText(R.id.travel_title, "Torn");
                    view.setTextViewText(R.id.travel_detail, status);
                    if ("red".equals(prefs.getString("status_color", "green"))) {
                        view.setTextColor(R.id.travel_detail, context.getColor(R.color.widget_red));
                    }
                }

                view.setOnClickPendingIntent(R.id.widget_content, WidgetCommon.getUniquePendingIntent(context,
                        "TravelClicked", "pdaWidget://blue:status:clicked", 0));
            }
            appWidgetManager.updateAppWidget(widgetId, view);
        }
        WidgetCommon.scheduleRedraw(context, HomeWidgetTravel.class, WidgetCommon.nextEnd(prefs, "travel_arrival"));
    }

    @Override
    public void onDisabled(Context context) {
        WidgetCommon.scheduleRedraw(context, HomeWidgetTravel.class, 0);
    }
}
