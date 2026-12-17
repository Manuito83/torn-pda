package com.manuito.tornpda;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Typeface;
import android.os.Build;
import android.os.Bundle;
import android.text.SpannableStringBuilder;
import android.text.Spanned;
import android.text.style.ForegroundColorSpan;
import android.text.style.StyleSpan;
import android.util.ArrayMap;
import android.util.SizeF;
import android.view.View;
import android.widget.RemoteViews;
import androidx.annotation.NonNull;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.Locale;
import java.util.Map;

import es.antonborri.home_widget.HomeWidgetProvider;

public class HomeWidgetStocks extends HomeWidgetProvider {

    private static final int MEDIUM_MIN_WIDTH = 250;
    private static final String ACTION_TOGGLE_MODE = "com.manuito.tornpda.STOCKS_TOGGLE_MODE";
    private static final String DAY_MODE_KEY = "stocks_day_mode";

    @Override
    public void onReceive(Context context, Intent intent) {
        if (!ACTION_TOGGLE_MODE.equals(intent.getAction())) {
            super.onReceive(context, intent);
            return;
        }
        SharedPreferences prefs = context.getSharedPreferences(WidgetCommon.PREFS, Context.MODE_PRIVATE);
        prefs.edit().putBoolean(DAY_MODE_KEY, !prefs.getBoolean(DAY_MODE_KEY, false)).apply();
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        onUpdate(context, manager, manager.getAppWidgetIds(new ComponentName(context, HomeWidgetStocks.class)), prefs);
    }

    @Override
    public void onUpdate(@NonNull Context context, @NonNull AppWidgetManager appWidgetManager, int[] appWidgetIds, @NonNull SharedPreferences prefs) {
        boolean dark = WidgetCommon.isDark(prefs);
        JSONObject portfolio;
        try {
            portfolio = new JSONObject(prefs.getString("stocks_portfolio", ""));
        } catch (JSONException e) {
            portfolio = null;
        }
        JSONArray companies = portfolio == null ? null : portfolio.optJSONArray("companies");
        String notice = prefs.getBoolean("stocks_denied", false) ? "Limited access key needed"
                : portfolio == null ? "Loading..." : companies == null || companies.length() == 0 ? "No stocks" : null;

        RemoteViews small = buildViews(context, prefs, dark, R.layout.widget_stocks, portfolio, notice);
        if (notice != null) {
            appWidgetManager.updateAppWidget(appWidgetIds, small);
            return;
        }

        RemoteViews medium = buildViews(context, prefs, dark, R.layout.widget_stocks_medium, portfolio, null);
        medium.removeAllViews(R.id.stocks_rows);
        int green = context.getColor(R.color.widget_green);
        int bar = dark ? R.id.stock_progress_bar : R.id.stock_progress_bar_light;
        boolean dayMode = prefs.getBoolean(DAY_MODE_KEY, false);
        medium.setTextViewText(R.id.stocks_mode_toggle, modeLabel(context, dark, dayMode));
        medium.setOnClickPendingIntent(R.id.stocks_mode_toggle, PendingIntent.getBroadcast(context, 0,
                new Intent(context, HomeWidgetStocks.class).setAction(ACTION_TOGGLE_MODE),
                PendingIntent.FLAG_UPDATE_CURRENT | WidgetCommon.getImmutableFlag()));
        for (int i = 0; i < Math.min(companies.length(), 5); i++) {
            JSONObject company = companies.optJSONObject(i);
            if (company == null) continue;
            RemoteViews row = new RemoteViews(context.getPackageName(), R.layout.widget_stocks_row);
            boolean hasDay = company.has("dayProfit");
            long profit = company.optLong(dayMode ? "dayProfit" : "profit");
            int frequency = company.optInt("bonusFrequency");
            boolean ready = company.optBoolean("bonusReady");
            row.setTextViewText(R.id.stock_acronym, company.optString("acronym"));
            row.setTextColor(R.id.stock_acronym, WidgetCommon.textColor(context, dark));
            row.setTextViewText(R.id.stock_value, compactMoney(company.optLong("value")));
            row.setTextColor(R.id.stock_value, WidgetCommon.textColor(context, dark));
            if (dayMode && !hasDay) {
                row.setTextViewText(R.id.stock_profit, "-");
                row.setTextColor(R.id.stock_profit, WidgetCommon.secondaryTextColor(context, dark));
            } else {
                row.setTextViewText(R.id.stock_profit, signedMoney(profit));
                row.setTextColor(R.id.stock_profit, profit < 0 ? context.getColor(R.color.widget_red) : green);
            }
            row.setViewVisibility(R.id.stock_ready, ready ? View.VISIBLE : View.GONE);
            // Column stays, empty without a bonus
            row.setViewVisibility(R.id.stock_progress, !ready && frequency > 0 ? View.VISIBLE : View.INVISIBLE);
            if (!ready && frequency > 0) {
                int progress = company.optInt("bonusProgress");
                row.setTextViewText(R.id.stock_progress_text, progress + "/" + frequency);
                row.setTextColor(R.id.stock_progress_text, WidgetCommon.secondaryTextColor(context, dark));
                row.setViewVisibility(R.id.stock_progress_bar, dark ? View.VISIBLE : View.GONE);
                row.setViewVisibility(R.id.stock_progress_bar_light, dark ? View.GONE : View.VISIBLE);
                row.setProgressBar(bar, frequency, progress, false);
            }
            medium.addView(R.id.stocks_rows, row);
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Map<SizeF, RemoteViews> sizes = new ArrayMap<>();
            sizes.put(new SizeF(100f, 100f), small);
            sizes.put(new SizeF(MEDIUM_MIN_WIDTH, 100f), medium);
            appWidgetManager.updateAppWidget(appWidgetIds, new RemoteViews(sizes));
            return;
        }
        for (int widgetId : appWidgetIds) {
            int width = appWidgetManager.getAppWidgetOptions(widgetId).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH);
            appWidgetManager.updateAppWidget(widgetId, width >= MEDIUM_MIN_WIDTH ? medium : small);
        }
    }

    // Size switch below Android 12
    @Override
    public void onAppWidgetOptionsChanged(Context context, AppWidgetManager appWidgetManager, int appWidgetId, Bundle newOptions) {
        onUpdate(context, appWidgetManager, new int[]{appWidgetId},
                context.getSharedPreferences(WidgetCommon.PREFS, Context.MODE_PRIVATE));
    }

    private static RemoteViews buildViews(Context context, SharedPreferences prefs, boolean dark, int layout,
                                          JSONObject portfolio, String notice) {
        RemoteViews view = new RemoteViews(context.getPackageName(), layout);
        if (!WidgetCommon.setupFrame(view, context, prefs, dark)) return view;

        view.setTextColor(R.id.stocks_title, WidgetCommon.secondaryTextColor(context, dark));
        WidgetCommon.setupReload(view, context, prefs, dark);
        view.setViewVisibility(R.id.stocks_notice, notice != null ? View.VISIBLE : View.GONE);
        view.setViewVisibility(R.id.stocks_summary, notice == null ? View.VISIBLE : View.GONE);
        view.setViewVisibility(R.id.stocks_bonuses, notice == null ? View.VISIBLE : View.GONE);
        view.setOnClickPendingIntent(R.id.widget_content,
                WidgetCommon.getUniquePendingIntent(context, "StocksClicked", "pdaWidget://stocks:clicked", 0));

        if (notice != null) {
            view.setTextViewText(R.id.stocks_notice, notice);
            view.setTextColor(R.id.stocks_notice, WidgetCommon.secondaryTextColor(context, dark));
            return view;
        }

        int green = context.getColor(R.color.widget_green);
        long profit = portfolio.optLong("profit");
        view.setTextViewText(R.id.stocks_value, compactMoney(portfolio.optLong("value")));
        view.setTextColor(R.id.stocks_value, WidgetCommon.textColor(context, dark));
        int red = context.getColor(R.color.widget_red);
        String profitText = signedMoney(profit);
        if (portfolio.has("profitPercent")) {
            profitText += String.format(Locale.US, "  %+.1f%%", portfolio.optDouble("profitPercent"));
        }
        view.setTextViewText(R.id.stocks_profit, profitText);
        view.setTextColor(R.id.stocks_profit, profit < 0 ? red : green);

        boolean hasDay = portfolio.has("dayProfit");
        view.setViewVisibility(R.id.stocks_day_profit, hasDay ? View.VISIBLE : View.GONE);
        if (hasDay) {
            long dayProfit = portfolio.optLong("dayProfit");
            SpannableStringBuilder day = new SpannableStringBuilder("24h  ");
            day.setSpan(new ForegroundColorSpan(WidgetCommon.secondaryTextColor(context, dark)), 0, day.length(),
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
            int start = day.length();
            day.append(signedMoney(dayProfit));
            day.setSpan(new ForegroundColorSpan(dayProfit < 0 ? red : green), start, day.length(),
                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
            view.setTextViewText(R.id.stocks_day_profit, day);
        }

        int ready = 0;
        JSONArray companies = portfolio.optJSONArray("companies");
        for (int i = 0; i < companies.length(); i++) {
            JSONObject company = companies.optJSONObject(i);
            if (company != null && company.optBoolean("bonusReady")) ready++;
        }
        view.setTextViewText(R.id.stocks_bonuses_text,
                ready == 0 ? "No bonus ready" : ready == 1 ? "1 bonus ready" : ready + " bonuses ready");
        view.setTextColor(R.id.stocks_bonuses_text,
                ready > 0 ? WidgetCommon.textColor(context, dark) : WidgetCommon.secondaryTextColor(context, dark));
        view.setInt(R.id.stocks_bonuses_icon, "setColorFilter",
                ready > 0 ? green : WidgetCommon.secondaryTextColor(context, dark));
        return view;
    }

    private static SpannableStringBuilder modeLabel(Context context, boolean dark, boolean dayMode) {
        SpannableStringBuilder label = new SpannableStringBuilder("Total / 24h");
        int activeStart = dayMode ? 8 : 0;
        int activeEnd = dayMode ? label.length() : 5;
        label.setSpan(new ForegroundColorSpan(WidgetCommon.textColor(context, dark)), activeStart, activeEnd,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
        label.setSpan(new StyleSpan(Typeface.BOLD), activeStart, activeEnd, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
        return label;
    }

    private static String signedMoney(long value) {
        return (value < 0 ? "-" : "+") + compactMoney(Math.abs(value));
    }

    private static String compactMoney(long value) {
        if (value >= 999_950_000_000L) return String.format(Locale.US, "$%.1fT", value / 1e12);
        if (value >= 999_950_000L) return String.format(Locale.US, "$%.1fB", value / 1e9);
        if (value >= 999_500L) return String.format(Locale.US, "$%.1fM", value / 1e6);
        if (value >= 9_950L) return String.format(Locale.US, "$%.0fK", value / 1e3);
        if (value >= 1_000L) return String.format(Locale.US, "$%.1fK", value / 1e3);
        return "$" + value;
    }
}
