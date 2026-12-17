package com.manuito.tornpda;

import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Typeface;
import android.net.Uri;
import android.text.SpannableStringBuilder;
import android.text.Spanned;
import android.text.style.StyleSpan;
import android.view.View;
import android.widget.RemoteViews;
import android.widget.RemoteViewsService;

import com.manuito.tornpda.liveupdates.TravelLiveUpdateAssets;

import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public class ListWidgetService extends RemoteViewsService {

    @Override
    public RemoteViewsFactory onGetViewFactory(Intent intent) {
        return new Factory(getApplicationContext(), intent.getStringExtra(HomeWidgetList.EXTRA_KIND));
    }

    static class Factory implements RemoteViewsFactory {

        private final Context context;
        private final String kind;
        private List<JSONObject> items = new ArrayList<>();
        private SharedPreferences prefs;
        private boolean dark;

        Factory(Context context, String kind) {
            this.context = context;
            this.kind = kind;
        }

        @Override
        public void onCreate() {
        }

        @Override
        public void onDataSetChanged() {
            prefs = context.getSharedPreferences(WidgetCommon.PREFS, Context.MODE_PRIVATE);
            dark = WidgetCommon.isDark(prefs);
            items = HomeWidgetList.readItems(prefs, kind);
        }

        @Override
        public void onDestroy() {
            items.clear();
        }

        @Override
        public int getCount() {
            return items.size();
        }

        @Override
        public RemoteViews getViewAt(int position) {
            if (HomeWidgetForeignRestock.KIND.equals(kind)) return restockRow(position);
            RemoteViews row = new RemoteViews(context.getPackageName(), R.layout.widget_list_row);
            if (position >= items.size()) return row;
            JSONObject item = items.get(position);
            boolean unread = item.optBoolean("unread", false);

            SpannableStringBuilder text = new SpannableStringBuilder();
            switch (kind) {
                case "messages":
                    text.append(item.optString("sender"), new StyleSpan(Typeface.BOLD), Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
                    text.append("  ").append(item.optString("title"));
                    break;
                case "logs":
                    text.append(item.optString("title"));
                    break;
                default:
                    text.append(item.optString("text"));
            }
            if (unread) text.setSpan(new StyleSpan(Typeface.BOLD), 0, text.length(), Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);

            long minutes = Math.max(0, WidgetCommon.nowSeconds() - item.optLong("timestamp", 0)) / 60;
            String age;
            if (minutes < 1) age = "now";
            else if (minutes < 60) age = minutes + "m";
            else if (minutes < 1440) age = minutes / 60 + "h";
            else if (minutes < 43200) age = minutes / 1440 + "d";
            else age = minutes / 43200 + "mo";

            row.setTextViewText(R.id.row_age, age);
            row.setTextColor(R.id.row_age, WidgetCommon.secondaryTextColor(context, dark));
            row.setViewVisibility(R.id.row_dot, unread ? View.VISIBLE : View.INVISIBLE);
            row.setTextViewText(R.id.row_text, text);
            row.setTextColor(R.id.row_text, WidgetCommon.textColor(context, dark));
            String link = HomeWidgetList.link(kind);
            String id = item.optString("id");
            if ("messages".equals(kind) && !id.isEmpty()) {
                link = "pdaWidget://shortcut:https://www.torn.com/messages.php#/p=read&ID=" + id + "&suffix=inbox";
            }
            row.setOnClickFillInIntent(R.id.row_root, WidgetCommon.rowIntent(link));
            return row;
        }

        // Grey once older than stale_at
        private RemoteViews restockRow(int position) {
            RemoteViews row = new RemoteViews(context.getPackageName(), R.layout.widget_restock_row);
            if (position >= items.size()) return row;
            JSONObject item = items.get(position);
            int quantity = item.optInt("quantity", 0);
            long now = WidgetCommon.nowSeconds();
            boolean stale = now >= item.optLong("stale_at", 0);
            int text = stale ? WidgetCommon.secondaryTextColor(context, dark) : WidgetCommon.textColor(context, dark);

            row.setImageViewResource(R.id.row_flag, TravelLiveUpdateAssets.INSTANCE.flagIconFor(item.optString("country"), null));
            row.setInt(R.id.row_flag, "setImageAlpha", stale ? 110 : 255);
            row.setTextViewText(R.id.row_text, item.optString("name"));
            row.setTextColor(R.id.row_text, text);

            // Foreign Stock card wording
            long at = item.optLong("restock_at", 0);
            if (quantity == 0 && at > 0) {
                long spread = item.optLong("restock_spread", 0);
                int reliability = item.optInt("reliability", 0);
                int color;
                String restock;
                if (at <= now) {
                    restock = "Overdue (due " + WidgetCommon.formatTime(prefs, at) + ")";
                    color = context.getColor(R.color.widget_orange);
                } else {
                    long start = item.optLong("restock_from", 0);
                    if (start > 0) {
                        String from = start > now ? WidgetCommon.formatTime(prefs, start) : "Now";
                        restock = from + " to " + WidgetCommon.formatTime(prefs, at + spread) + " (" + reliability + "%)";
                    } else {
                        restock = "~" + WidgetCommon.formatTime(prefs, at) + " (±" + Math.round(spread / 60.0) + "m, " + reliability + "%)";
                    }
                    color = context.getColor(reliability < 33 ? R.color.widget_red : reliability < 66 ? R.color.widget_orange : R.color.widget_green);
                }
                row.setTextViewText(R.id.row_restock, restock);
                row.setTextColor(R.id.row_restock, stale ? text : color);
                row.setViewVisibility(R.id.row_restock, View.VISIBLE);
            } else {
                row.setViewVisibility(R.id.row_restock, View.GONE);
            }
            row.setTextViewText(R.id.row_stock, quantity > 0 ? String.format(Locale.US, "%,d", quantity) : "Empty");
            row.setTextColor(R.id.row_stock, quantity > 0 || stale ? text : context.getColor(R.color.widget_red));
            String country = item.optString("country");
            row.setOnClickFillInIntent(R.id.row_root, WidgetCommon.rowIntent(
                    country.isEmpty() ? HomeWidgetForeignRestock.LINK : HomeWidgetForeignRestock.LINK + ":" + Uri.encode(country)));
            return row;
        }

        @Override
        public RemoteViews getLoadingView() {
            return null;
        }

        @Override
        public int getViewTypeCount() {
            return 1;
        }

        @Override
        public long getItemId(int position) {
            return position;
        }

        @Override
        public boolean hasStableIds() {
            return false;
        }
    }
}
