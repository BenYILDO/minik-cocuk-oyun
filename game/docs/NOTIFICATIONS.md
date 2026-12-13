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

## Native plugin "MinikNotify" (Android + iOS)

Both platforms expose the same Engine singleton `MinikNotify` (written in this repo, no third-party binaries):
`schedule(id:int, title, body, delay_seconds:int)`, `cancel(id)`, `cancelAll()`, `requestPermission()`,
`hasPermission() -> bool`. `local_notifications.gd` detects it (log line `NOTIFY plugin: MinikNotify (minik) on
android|ios`; without it: `NOTIFY no native plugin ... (log only)`). It also still understands the older
`showLocal`/`schedule` style third-party singletons.

### Permission moment
- `Notifier.request_device_permission()` (public): shows the OS prompt (Android 13+ `POST_NOTIFICATIONS`, iOS
  one-time prompt; older Android needs nothing). Called by `set_device_enabled(true)`, so the settings toggle
  "Cihaz bildirimleri" only has to call `Notifier.set_device_enabled(on)` (or this function directly).
- Automatically once (`perm_asked` in `notify.cfg`): after the main quest moved past the first quest, or after
  ~8 min of play, never while a panel is open and never at launch.
- Test hook: start with `-- --notify-test[=secs]`: asks permission at launch and, when the app goes to the
  background, additionally schedules `notify_test` (default 45 s).

### Android (verified plugin: `plugins/android`)
- Source: `plugins/android` (Java, Godot plugin v2). AlarmManager `setAndAllowWhileIdle` (inexact, no exact-alarm
  permission), `BroadcastReceiver` posts the notification (channel `minik_reminders`, monochrome star small icon,
  app icon as large icon, tap opens the game), pending alarms are stored and re-registered after reboot
  (`RECEIVE_BOOT_COMPLETED`). `cancelAll` also clears notifications already shown (called on every start/resume).
- Build the AAR (only when the Java changes): `plugins/android/gradlew assembleRelease -PgodotLib=<path to
  godot-lib.template_release.aar>` (JDK 17, Android SDK), copy `build/outputs/aar/MinikNotify-release.aar` to
  `game/addons/minik_notify/bin/MinikNotify.aar` (committed, ~9 KB).
- `game/addons/minik_notify` (enabled in project.godot) registers the AAR with the exporter. It needs the Gradle
  build: the preset has `gradle_build/use_gradle_build=true`. The build template (`game/android/`, 200+ MB, git-ignored)
  is installed once with Project > Install Android Build Template (or unzip `android_source.zip` from the export
  templates into `game/android/build` and write the version, e.g. `4.7.2.stable`, into `game/android/.build_version`).
  If the project path contains non-ASCII characters (e.g. "Masaüstü") add `android.overridePathCheck=true` to
  `game/android/build/gradle.properties`.
- Debug APK: `Godot --headless --path game --export-debug Android ../build/MinikDunya-debug.apk`; install with
  `adb install -r`.

### iOS (`plugins/ios`)
- `plugins/ios/minik_notify.mm`: `UNUserNotificationCenter` + `UNTimeIntervalNotificationTrigger`. Local
  notifications need **no push/APNs entitlement**, so they work with a free Apple ID.
- `game/ios/plugins/MinikNotify.gdip` registers it (preset option `plugins/MinikNotify=true`). The static libs
  (`MinikNotify.release.a` / `.debug.a`) are built in CI (`.github/workflows/ios.yml`, step "Build MinikNotify iOS
  plugin") against the official 4.7.2 source headers and the workflow fails if the plugin string is not found in the
  final app binary.
- Log lines (Xcode/Console, `NSLog`): `MinikNotify: plugin init`, `authorization status=...`, `scheduled minik_<id>`.

## Limits / notes
- Free Apple ID sideloading: the app signature expires after 7 days (re-sign with Sideloadly); notifications
  already scheduled still fire until then. iOS asks for permission only once; if the player says no, it has to be
  enabled in iOS Settings > Notifications > Minik Dünya. iOS keeps at most 64 pending local notifications (we use <= 4).
- Android 13+: runtime permission; if denied nothing is shown (receiver swallows the SecurityException).
  Inexact alarms can be delayed by minutes under Doze/battery saver; a "force stop" (Settings) cancels alarms until
  the game is opened again.
- Manufacturer battery optimisers (Samsung "sleeping apps") may delay or drop alarms.

## Windows desktop

While the game is running but unfocused/minimized, due notices also show a real Windows toast (PowerShell,
`ToastNotificationManager`, shown under the "Windows PowerShell" app id), max 1 per 2 minutes, text
sanitized to letters/digits/basic punctuation and passed via `-EncodedCommand`. **When the game is fully
closed nothing is sent on desktop** (no background service). Other desktop OSes: no-op.
