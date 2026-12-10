# Bildirimler (Notifications)

Two layers, both in autoload `Notifier` (`scripts/core/notifier.gd`):

1. **In-game cards** (top-right, under the HUD buttons): max 3, auto-hide after ~4 s, tap to dismiss.
2. **Device / OS notifications** via `scripts/core/local_notifications.gd`.

## Triggers (polled ~1 Hz) and cooldowns

| Trigger | Text | Cooldown |
|---|---|---|
| Plot becomes ripe | "Domatesler hasata hazır!" / "3 tarla hasata hazır!" (mixed) | 30 s per crop key |
| Plot needs 2nd/3rd watering | "Mısırlar susadı!" | 60 s |
| Dog hunger/thirst < 40 | "Boncuk acıktı! Mama kabını doldur." | 3 min |
| Daily login reward unclaimed (after 45 s in session, no panel open) | "Günlük ödülün seni bekliyor!" / star milestone | 10 min |
| Main quest not progressed for 5 min | "Görev ipucu: <başlık>" | 5 min |

`dog.gd` no longer shows its own hungry toast (the Notifier owns it, avoids double notices).

## Settings

`Notifier.set_in_game_enabled(bool)` / `set_device_enabled(bool)`; stored in `notify.cfg` next to the save
(`user://notify.cfg`, `user://profiles/<p>/notify.cfg` for profiles). Defaults: both on. There is no
settings screen in the game yet; hook these two calls to toggles when one exists.

## Away reminders

On `NOTIFICATION_APPLICATION_PAUSED`, `APPLICATION_FOCUS_OUT`, `WM_WINDOW_FOCUS_OUT`, `WM_CLOSE_REQUEST`
the Notifier calls `compute_schedule()` and schedules (max 4, priority order):
crop ready/thirsty (aggregated into <= 2), next-day 10:00 daily reward, dog hungry (hunger model:
-10/hour offline, threshold 40), "we miss you" after 24 h, and 72 h. Everything is cancelled on resume/start.
Texts are friendly, no pressure. On desktop these are only logged (`NOTIFY schedule <id> in <s>s: <body>`).

## Android

Export with a **custom Android build** (Project > Install Android Build Template) and add a plugin. The
backend supports any plugin that registers an `Engine` singleton named `LocalNotification`,
`GodotAndroidNotifications` or `NotificationScheduler` exposing either:

- `showLocal(title, message, seconds, tag:int)`, `cancelLocal(tag)`, `cancelAllLocal()`
  (kyoz/godot-local-notification style), or
- `schedule(title, message, seconds, id:int)`, `cancel(id)`
  (uralys/godot-android-notifications style).

`requestPermission()` / `request_permission()` is called if present. Candidates:
- kyoz/godot-local-notification (Android + iOS, Godot 3/4)
- cengiz-pz "Android/iOS Notification Scheduler Plugin" (Asset Library; node/signal based API, NOT a plain
  singleton: would need a small adapter in `local_notifications.gd`)

Verify method names against the plugin version you install. Android 13+ (API 33) needs the
`POST_NOTIFICATIONS` permission: tick it in the export preset (Permissions) and request it at runtime
(`Notifier.set_device_enabled(true)` calls `request_permission()`); exact alarms
(`SCHEDULE_EXACT_ALARM`) are optional, inexact delivery is fine for these reminders.

## iOS

Add the iOS plugin of the same package to `ios/plugins` and enable it in the export preset. iOS shows the
system permission prompt the first time `requestPermission()` runs; call it at a friendly moment (e.g. after
the first harvest) rather than at launch. Same singleton API as above.

## Windows desktop

While the game is running but unfocused/minimized, due notices also show a real Windows toast (PowerShell,
`ToastNotificationManager`, shown under the "Windows PowerShell" app id), max 1 per 2 minutes, text
sanitized to letters/digits/basic punctuation and passed via `-EncodedCommand`. **When the game is fully
closed nothing is sent on desktop** (no background service). Other desktop OSes: no-op.
