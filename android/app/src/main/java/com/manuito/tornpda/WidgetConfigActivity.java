package com.manuito.tornpda;

import android.app.Activity;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProviderInfo;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.os.Bundle;
import android.util.TypedValue;
import android.view.Gravity;
import android.widget.LinearLayout;
import android.widget.TextView;

public class WidgetConfigActivity extends Activity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        SharedPreferences prefs = getSharedPreferences(WidgetCommon.PREFS, MODE_PRIVATE);
        setTheme(WidgetCommon.isDark(prefs)
                ? android.R.style.Theme_DeviceDefault_Dialog_NoActionBar
                : android.R.style.Theme_DeviceDefault_Light_Dialog_NoActionBar);
        super.onCreate(savedInstanceState);

        int appWidgetId = getIntent().getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID);
        setResult(RESULT_CANCELED, new Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId));
        AppWidgetProviderInfo info = AppWidgetManager.getInstance(this).getAppWidgetInfo(appWidgetId);
        if (info == null) {
            finish();
            return;
        }

        boolean isBar = info.provider.getClassName().equals(HomeWidgetBarSingle.class.getName());
        Class<?> provider = isBar ? HomeWidgetBarSingle.class : HomeWidgetCooldownSingle.class;
        String[] keys = isBar
                ? new String[]{"energy", "nerve", "happy", "life"}
                : new String[]{"drug", "medical", "booster"};
        String[] names = isBar
                ? new String[]{"Energy", "Nerve", "Happy", "Life"}
                : new String[]{"Drug", "Medical", "Booster"};
        int[] icons = isBar
                ? new int[]{R.drawable.energy_mini, R.drawable.nerve_mini, R.drawable.happy_mini, R.drawable.life_mini}
                : new int[]{R.drawable.drug1, R.drawable.medical1, R.drawable.booster1};

        setContentView(R.layout.widget_config);
        TextView title = findViewById(R.id.config_title);
        title.setText(isBar ? "Bar" : "Cooldown");
        LinearLayout options = findViewById(R.id.config_options);
        String current = WidgetCommon.choice(prefs, appWidgetId, keys[0]);
        float density = getResources().getDisplayMetrics().density;
        TypedValue ripple = new TypedValue();
        getTheme().resolveAttribute(android.R.attr.selectableItemBackground, ripple, true);

        for (int i = 0; i < keys.length; i++) {
            String key = keys[i];
            TextView option = new TextView(this);
            option.setText(names[i]);
            option.setTextAppearance(android.R.style.TextAppearance_DeviceDefault_Medium);
            option.setTextColor(title.getTextColors());
            if (key.equals(current)) option.setTypeface(option.getTypeface(), Typeface.BOLD);
            Drawable icon = getDrawable(icons[i]);
            icon.setBounds(0, 0, (int) (26 * density), (int) (26 * density));
            option.setCompoundDrawablesRelative(icon, null, null, null);
            option.setCompoundDrawablePadding((int) (16 * density));
            option.setGravity(Gravity.CENTER_VERTICAL);
            option.setPadding(0, (int) (12 * density), 0, (int) (12 * density));
            option.setBackgroundResource(ripple.resourceId);
            option.setOnClickListener(v -> {
                prefs.edit().putString(WidgetCommon.CHOICE_PREFIX + appWidgetId, key).apply();
                Intent update = new Intent(this, provider);
                update.setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE);
                update.putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, new int[]{appWidgetId});
                sendBroadcast(update);
                setResult(RESULT_OK, new Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId));
                finish();
            });
            options.addView(option);
        }
    }
}
