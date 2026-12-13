extends RefCounted
## Platform abstraction for OS-level notifications (see docs/NOTIFICATIONS.md).
##   schedule(id, title, body, delay_sec)  future notification (mobile plugins; desktop = log only)
##   cancel(id) / cancel_all()
##   request_permission()
##   show_now(title, body)                 immediate toast (Windows desktop only, throttled)
## Everything no-ops safely when no plugin / platform support is present.

const PLUGIN_NAMES := ["MinikNotify", "LocalNotification", "GodotAndroidNotifications", "NotificationScheduler"]
const TOAST_MIN_GAP := 120.0
const APP_ID := "{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\\WindowsPowerShell\\v1.0\\powershell.exe"

## Records what was requested (tests / debugging): id -> {title, body, delay}
var scheduled: Dictionary = {}
var last_toast: Dictionary = {}
var dry_run: bool = false          # true: never spawn a process / call a plugin (tests)
var verbose: bool = true
var _plugin: Object = null
var _plugin_kind: String = ""
var _last_toast_at: float = -100000.0


func _init() -> void:
	dry_run = DisplayServer.get_name() == "headless"
	_detect_plugin()


func platform() -> String:
	if OS.has_feature("android"):
		return "android"
	if OS.has_feature("ios"):
		return "ios"
	if OS.get_name() == "Windows":
		return "windows"
	return "other"


func is_mobile() -> bool:
	var p := platform()
	return p == "android" or p == "ios"


func _detect_plugin() -> void:
	_plugin = null
	_plugin_kind = ""
	if not is_mobile():
		return
	for n in PLUGIN_NAMES:
		if Engine.has_singleton(n):
			_plugin = Engine.get_singleton(n)
			# kyoz/godot-local-notification: showLocal(title, message, interval, tag) / cancelLocal(tag)
			# uralys-style:                  schedule(title, message, seconds, id) / cancel(id)
			if n == "MinikNotify":
				# our own plugin (Android AAR / iOS static lib): schedule(id, title, body, delay_s)
				_plugin_kind = "minik"
			elif _plugin.has_method("showLocal"):
				_plugin_kind = "showLocal"
			elif _plugin.has_method("schedule"):
				_plugin_kind = "schedule"
			else:
				_plugin = null
				continue
			print("NOTIFY plugin: %s (%s) on %s" % [n, _plugin_kind, platform()])
			return
	print("NOTIFY no native plugin on %s (log only)" % platform())


func has_plugin() -> bool:
	return _plugin != null


## Stable positive int tag for plugins that want numeric ids.
static func tag_of(id: String) -> int:
	return absi(id.hash()) % 2000000000


## Android 13+ / iOS permission prompt. Safe to call repeatedly (the OS only asks when it must).
func request_permission() -> void:
	if dry_run or _plugin == null:
		return
	print("NOTIFY request_permission")
	if _plugin.has_method("requestPermission"):
		_plugin.call("requestPermission")
	elif _plugin.has_method("request_permission"):
		_plugin.call("request_permission")


## true when notifications may be shown (always true on desktop / when unknown).
func has_permission() -> bool:
	if dry_run or _plugin == null:
		return true
	if _plugin.has_method("hasPermission"):
		return bool(_plugin.call("hasPermission"))
	return true


func schedule(id: String, title: String, body: String, delay_sec: int) -> void:
	delay_sec = maxi(delay_sec, 1)
	scheduled[id] = {"title": title, "body": body, "delay": delay_sec}
	if verbose:
		print("NOTIFY schedule %s in %ds: %s" % [id, delay_sec, body])
	if dry_run or _plugin == null:
		return
	var tag := tag_of(id)
	if _plugin_kind == "minik":
		_plugin.call("schedule", tag, title, body, delay_sec)
	elif _plugin_kind == "showLocal":
		_plugin.call("showLocal", title, body, delay_sec, tag)
	elif _plugin_kind == "schedule":
		_plugin.call("schedule", title, body, delay_sec, tag)


func cancel(id: String) -> void:
	if not scheduled.has(id):
		return
	scheduled.erase(id)
	if verbose:
		print("NOTIFY cancel ", id)
	if dry_run or _plugin == null:
		return
	if _plugin_kind == "minik":
		_plugin.call("cancel", tag_of(id))
	elif _plugin_kind == "showLocal":
		_plugin.call("cancelLocal", tag_of(id))
	elif _plugin_kind == "schedule":
		_plugin.call("cancel", tag_of(id))


func cancel_all() -> void:
	var ids := scheduled.keys()
	if ids.is_empty():
		# the OS may still hold reminders from an earlier run: always clear natively
		if not dry_run and _plugin != null:
			if _plugin.has_method("cancelAll"):
				_plugin.call("cancelAll")
			elif _plugin.has_method("cancelAllLocal"):
				_plugin.call("cancelAllLocal")
		return
	if verbose:
		print("NOTIFY cancel_all (%d)" % ids.size())
	if not dry_run and _plugin != null:
		if _plugin.has_method("cancelAll"):
			_plugin.call("cancelAll")
		elif _plugin.has_method("cancelAllLocal"):
			_plugin.call("cancelAllLocal")
		else:
			for id in ids:
				cancel(str(id))
	scheduled.clear()


# ---------------------------------------------------------------- desktop toast (Windows)
## Keep only letters, digits, spaces and basic punctuation (our own strings + crop/dog names).
static func sanitize(s: String, max_len: int = 120) -> String:
	var out := ""
	for i in s.length():
		var ch := s[i]
		var c := ch.unicode_at(0)
		var ok := ch == " " or ch == "." or ch == "," or ch == "!" or ch == "?" or ch == ":" or ch == "-"
		if not ok:
			ok = (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or (c > 191 and c != 215 and c != 247 and c < 0x2000) or c == 0x131 or c == 0x130
		if ok:
			out += ch
	return out.strip_edges().left(max_len)


static func _xml_escape(s: String) -> String:
	return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&apos;")


## Builds the PowerShell script that shows one toast. Text is sanitized, XML-escaped and put in a
## single-quoted PS string (quotes doubled) - and the whole script is passed -EncodedCommand.
static func build_toast_script(title: String, body: String) -> String:
	var xml := "<toast><visual><binding template=\"ToastGeneric\"><text>%s</text><text>%s</text></binding></visual></toast>" % [
		_xml_escape(sanitize(title, 60)), _xml_escape(sanitize(body, 120))]
	xml = xml.replace("'", "''")
	return "[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null\n" \
		+ "[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null\n" \
		+ "$x = New-Object Windows.Data.Xml.Dom.XmlDocument\n" \
		+ "$x.LoadXml('%s')\n" % xml \
		+ "$t = [Windows.UI.Notifications.ToastNotification]::new($x)\n" \
		+ "[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('%s').Show($t)\n" % APP_ID.replace("'", "''")


## Immediate toast while the game window is unfocused. Windows only, max 1 per TOAST_MIN_GAP.
## Returns true if a toast was (or, in dry_run, would be) shown.
func show_now(title: String, body: String, now_sec: float = -1.0, force: bool = false) -> bool:
	if platform() != "windows":
		return false
	var now := now_sec if now_sec >= 0.0 else Time.get_ticks_msec() / 1000.0
	if not force and now - _last_toast_at < TOAST_MIN_GAP:
		return false
	_last_toast_at = now
	last_toast = {"title": title, "body": body}
	if verbose:
		print("NOTIFY toast: ", body)
	if dry_run:
		return true
	var script := build_toast_script(title, body)
	var enc := Marshalls.raw_to_base64(script.to_utf16_buffer())
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden",
		"-ExecutionPolicy", "Bypass", "-EncodedCommand", enc])
	return pid > 0
