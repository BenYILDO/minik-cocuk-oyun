extends Node
## Autoload "Haptics": short vibration feedback (Android VIBRATE / iOS Taptic engine).
## Setting lives in user://settings.cfg, section [feedback], key vibrate (default on).
## Desktop: nothing is vibrated (the OS call is skipped) but pulses are still counted for tests.

const CFG_PATH := "user://settings.cfg"
const MIN_GAP_MS := 70            # global rate limit between pulses
const KIND_GAP_MS := 140          # same kind can't repeat faster than this

## kind -> pulses: Array of [duration_ms, amplitude(0..1), pause_after_ms]
const PATTERNS := {
	"light": [[18, 0.4, 0]],                       # plant, water
	"coin": [[15, 0.35, 45], [15, 0.5, 0]],        # coins earned (tiny tick-tick)
	"medium": [[40, 0.6, 0]],                      # harvest, purchase
	"success": [[25, 0.6, 70], [45, 0.9, 0]],      # quest done, level up (double pulse)
	"error": [[35, 1.0, 80], [35, 1.0, 0]],        # not enough coins
}

var enabled: bool = true
## Test hook: every pulse that would be sent to the OS is appended here.
var log: Array = []
var pulses: int = 0

var _last_ms: int = -100000
var _kind_ms: Dictionary = {}
var _seq: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_setting()


func load_setting() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		enabled = bool(cfg.get_value("feedback", "vibrate", true))


func set_enabled(on: bool) -> void:
	enabled = on
	var cfg := ConfigFile.new()
	cfg.load(CFG_PATH)  # keep other sections (Quality etc.); fine if missing
	cfg.set_value("feedback", "vibrate", on)
	cfg.save(CFG_PATH)
	if on:
		play("light", true)


## Plays a named pattern. Returns true when it was actually triggered.
func play(kind: String, force: bool = false) -> bool:
	if not enabled or not PATTERNS.has(kind):
		return false
	var now := Time.get_ticks_msec()
	if not force:
		if now - _last_ms < MIN_GAP_MS:
			return false
		if now - int(_kind_ms.get(kind, -100000)) < KIND_GAP_MS:
			return false
	_last_ms = now
	_kind_ms[kind] = now
	_seq += 1
	_run_pattern(PATTERNS[kind], _seq)
	return true


func _run_pattern(p: Array, seq: int) -> void:
	for i in p.size():
		if seq != _seq:
			return
		var pulse: Array = p[i]
		_vibrate(int(pulse[0]), float(pulse[1]))
		var wait := int(pulse[2])
		if wait > 0:
			await get_tree().create_timer((int(pulse[0]) + wait) / 1000.0).timeout


## Single choke point for the OS call (counted so tests can verify behaviour).
func _vibrate(ms: int, amp: float) -> void:
	pulses += 1
	log.append([ms, amp])
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, amp)


## Maps well-known toast texts to a haptic kind (quest / level / error messages).
func for_toast(text: String) -> void:
	var t := text.to_lower()
	if t.begins_with("yetersiz") or t.begins_with("önce"):
		play("error")
	elif t.find("görev tamam") >= 0 or t.find("seviye") >= 0 or t.find("tamamlandı") >= 0 \
			or t.find("hazır") >= 0 or t.find("hoş geldin") >= 0:
		play("success")
