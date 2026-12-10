package com.benyildo.minikdunya.notify;

import android.app.AlarmManager;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;

import org.json.JSONArray;
import org.json.JSONObject;

/** Alarm scheduling + persistence shared by the plugin, the alarm receiver and the boot receiver. */
final class NotifyStore {
    static final String CHANNEL_ID = "minik_reminders";
    private static final String PREFS = "minik_notify";
    private static final String KEY = "pending";

    private NotifyStore() {}

    static void ensureChannel(Context ctx) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return;
        NotificationManager nm = ctx.getSystemService(NotificationManager.class);
        if (nm == null || nm.getNotificationChannel(CHANNEL_ID) != null) return;
        NotificationChannel ch = new NotificationChannel(CHANNEL_ID, "Hatirlatmalar", NotificationManager.IMPORTANCE_DEFAULT);
        ch.setDescription("Minik Dunya hatirlatmalari");
        nm.createNotificationChannel(ch);
    }

    private static PendingIntent pending(Context ctx, int id, String title, String body, int flags) {
        Intent i = new Intent(ctx, NotifyReceiver.class);
        i.setAction("com.benyildo.minikdunya.NOTIFY." + id);
        i.putExtra("id", id);
        i.putExtra("title", title);
        i.putExtra("body", body);
        return PendingIntent.getBroadcast(ctx, id, i, flags | PendingIntent.FLAG_IMMUTABLE);
    }

    private static JSONArray without(JSONArray arr, int id) throws Exception {
        JSONArray out = new JSONArray();
        for (int k = 0; k < arr.length(); k++) {
            JSONObject o = arr.getJSONObject(k);
            if (o.getInt("id") != id) out.put(o);
        }
        return out;
    }

    static synchronized void schedule(Context ctx, int id, String title, String body, long triggerAtMs) {
        AlarmManager am = ctx.getSystemService(AlarmManager.class);
        if (am == null) return;
        PendingIntent pi = pending(ctx, id, title, body, PendingIntent.FLAG_UPDATE_CURRENT);
        // Inexact (no SCHEDULE_EXACT_ALARM needed) but allowed while the device is dozing.
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi);
        try {
            JSONArray out = without(load(ctx), id);
            JSONObject o = new JSONObject();
            o.put("id", id).put("title", title).put("body", body).put("at", triggerAtMs);
            out.put(o);
            save(ctx, out);
        } catch (Exception ignored) {}
    }

    static synchronized void cancel(Context ctx, int id) {
        AlarmManager am = ctx.getSystemService(AlarmManager.class);
        if (am != null) am.cancel(pending(ctx, id, "", "", PendingIntent.FLAG_UPDATE_CURRENT));
        forget(ctx, id);
    }

    static synchronized void cancelAll(Context ctx) {
        AlarmManager am = ctx.getSystemService(AlarmManager.class);
        try {
            JSONArray arr = load(ctx);
            for (int k = 0; k < arr.length(); k++) {
                if (am != null) am.cancel(pending(ctx, arr.getJSONObject(k).getInt("id"), "", "", PendingIntent.FLAG_UPDATE_CURRENT));
            }
        } catch (Exception ignored) {}
        save(ctx, new JSONArray());
    }

    static synchronized void forget(Context ctx, int id) {
        try {
            save(ctx, without(load(ctx), id));
        } catch (Exception ignored) {}
    }

    /** After a reboot: re-register still-future alarms. */
    static synchronized void restore(Context ctx) {
        try {
            JSONArray arr = load(ctx);
            long now = System.currentTimeMillis();
            for (int k = 0; k < arr.length(); k++) {
                JSONObject o = arr.getJSONObject(k);
                if (o.getLong("at") > now) {
                    schedule(ctx, o.getInt("id"), o.getString("title"), o.getString("body"), o.getLong("at"));
                }
            }
        } catch (Exception ignored) {}
    }

    private static JSONArray load(Context ctx) {
        SharedPreferences sp = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        try {
            return new JSONArray(sp.getString(KEY, "[]"));
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    private static void save(Context ctx, JSONArray arr) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, arr.toString()).apply();
    }
}
