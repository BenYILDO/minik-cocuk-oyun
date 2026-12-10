package com.benyildo.minikdunya.notify;

import android.Manifest;
import android.app.Activity;
import android.app.NotificationManager;
import android.content.pm.PackageManager;
import android.os.Build;
import android.util.Log;

import androidx.annotation.NonNull;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Godot singleton "MinikNotify": local notifications via AlarmManager (works while the game is closed). */
public class MinikNotifyPlugin extends GodotPlugin {
    private static final String TAG = "MinikNotify";

    public MinikNotifyPlugin(Godot godot) {
        super(godot);
    }

    @NonNull
    @Override
    public String getPluginName() {
        return "MinikNotify";
    }

    @UsedByGodot
    public void schedule(int id, String title, String body, int delaySeconds) {
        Activity a = getActivity();
        if (a == null) return;
        long at = System.currentTimeMillis() + Math.max(1, delaySeconds) * 1000L;
        NotifyStore.ensureChannel(a);
        NotifyStore.schedule(a.getApplicationContext(), id, title, body, at);
        Log.i(TAG, "schedule id=" + id + " in " + delaySeconds + "s: " + body);
    }

    @UsedByGodot
    public void cancel(int id) {
        Activity a = getActivity();
        if (a == null) return;
        NotifyStore.cancel(a.getApplicationContext(), id);
    }

    /** Cancels every pending alarm and clears notifications already shown. */
    @UsedByGodot
    public void cancelAll() {
        Activity a = getActivity();
        if (a == null) return;
        NotifyStore.cancelAll(a.getApplicationContext());
        NotificationManager nm = a.getSystemService(NotificationManager.class);
        if (nm != null) nm.cancelAll();
        Log.i(TAG, "cancelAll");
    }

    @UsedByGodot
    public boolean hasPermission() {
        Activity a = getActivity();
        if (a == null) return false;
        if (Build.VERSION.SDK_INT < 33) return true;
        return a.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED;
    }

    /** Shows the Android 13+ runtime prompt if needed (no-op on older versions / when already granted). */
    @UsedByGodot
    public void requestPermission() {
        Activity a = getActivity();
        if (a == null || Build.VERSION.SDK_INT < 33) return;
        if (hasPermission()) return;
        a.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 7401);
        Log.i(TAG, "requestPermission: prompt shown");
    }
}
