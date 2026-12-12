extends VBoxContainer
## Parent gate: "Kırk yedi yazın" (a random two-digit number written in words) + a big 0-9 keypad.
## A child who cannot read cannot pass; a parent needs ~10 seconds. 3 wrong answers lock it for 30 s.
##   ParentGate.open("Reklam izni", func(): ...)     # modal on its own
##   embed an instance (signals passed / cancelled) inside another panel
## After a pass the gate stays "open" for GATE_VALID_MS so the Packs tab / purchase flow does not ask twice.

const StoreData := preload("res://scripts/features/store/store_data.gd")

signal passed
signal cancelled

static var passed_at_msec: int = -1000000

var reason: String = ""
var target: int = 0
var typed: String = ""
var fails: int = 0
var _disp: Label
var _msg: Label
var _prompt: Label
var _keys: Array[Button] = []
var _lock_t: float = 0.0
var _rng := RandomNumberGenerator.new()


# ---------------------------------------------------------------- static helpers
static func is_valid() -> bool:
	return Time.get_ticks_msec() - passed_at_msec < StoreData.GATE_VALID_MS


static func mark_passed() -> void:
	passed_at_msec = Time.get_ticks_msec()


static func reset() -> void:
	passed_at_msec = -1000000


## Modal parent gate; on_pass is called after the panel closed. Already-valid gates pass at once.
static func open(why: String, on_pass: Callable, on_cancel: Callable = Callable()) -> void:
	if is_valid():
		on_pass.call()
		return
	var g: VBoxContainer = (load("res://scripts/features/store/parent_gate.gd") as GDScript).new()
	g.set("reason", why)
	g.connect("passed", func() -> void:
		UI.close_panels()
		on_pass.call())
	g.connect("cancelled", func() -> void:
		UI.close_panels()
		if on_cancel.is_valid():
			on_cancel.call())
	UI.open_custom("Büyükler için", g, "lock")


# ---------------------------------------------------------------- UI
func _ready() -> void:
	_rng.randomize()
	add_theme_constant_override("separation", 12)
	_new_target()
	if reason != "":
		var r := UI.make_label(reason, 24, UI.COL_MUTED)
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(r)
	_prompt = UI.make_label("", 44, Color(0.72, 0.36, 0.05), true)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.custom_minimum_size.x = 420
	add_child(_prompt)
	var disp_card := PanelContainer.new()
	disp_card.add_theme_stylebox_override("panel", UI.make_style(Color.WHITE, 20, UI.COL_ORANGE, 4, 20, 6))
	disp_card.custom_minimum_size = Vector2(260, 78)
	disp_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_disp = UI.make_label("", 52, UI.COL_INK, true)
	_disp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	disp_card.add_child(_disp)
	add_child(disp_card)
	_msg = UI.make_label("", 24, UI.COL_RED, true)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_msg)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(grid)
	for d in [1, 2, 3, 4, 5, 6, 7, 8, 9]:
		grid.add_child(_key(str(d), UI.COL_BLUE, func() -> void: press(d)))
	grid.add_child(_key("Sil", UI.COL_ORANGE, erase))
	grid.add_child(_key("0", UI.COL_BLUE, func() -> void: press(0)))
	grid.add_child(_key("Tamam", UI.COL_GREEN, func() -> void: submit()))
	var cancel := UI.make_button("Vazgeç", UI.COL_RED, Vector2(220, 64), 26)
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel.pressed.connect(func() -> void: cancelled.emit())
	add_child(cancel)
	_refresh()
	_check_lock()


func _key(text: String, col: Color, cb: Callable) -> Button:
	var b := UI.make_button(text, col, Vector2(120, 70), 32 if text.length() < 3 else 24)
	b.pressed.connect(cb)
	_keys.append(b)
	return b


func _new_target() -> void:
	target = _rng.randi_range(12, 98)
	typed = ""


func _refresh() -> void:
	if _prompt != null:
		var w := StoreData.number_words(target)
		_prompt.text = w.substr(0, 1).to_upper() + w.substr(1) + " yazın"
	if _disp != null:
		_disp.text = typed if typed != "" else "_ _"


func _check_lock() -> void:
	var left := float(StoreData.parent()["gate_fail_until"]) - GameState.now()
	_lock_t = maxf(left, 0.0)
	for k in _keys:
		k.disabled = _lock_t > 0.0
	if _msg != null and _lock_t > 0.0:
		_msg.text = "Çok fazla yanlış. %d sn bekle." % int(ceil(_lock_t))


func is_locked() -> bool:
	return float(StoreData.parent()["gate_fail_until"]) > GameState.now()


func _process(delta: float) -> void:
	if _lock_t > 0.0:
		_lock_t -= delta
		if _lock_t <= 0.0:
			_msg.text = ""
			fails = 0
			_new_target()
			_refresh()
		_check_lock()


func press(d: int) -> void:
	if is_locked() or typed.length() >= 2:
		return
	typed += str(d)
	_refresh()


func erase() -> void:
	if typed != "":
		typed = typed.substr(0, typed.length() - 1)
		_refresh()


## Returns true if the typed number is right (emits `passed`).
func submit() -> bool:
	if is_locked() or typed == "":
		return false
	if int(typed) == target:
		mark_passed()
		passed.emit()
		return true
	fails += 1
	Sfx.play("error")
	if fails >= StoreData.GATE_FAIL_MAX:
		StoreData.set_parent_value("gate_fail_until", GameState.now() + float(StoreData.GATE_LOCK_SEC))
		_msg.text = "Çok fazla yanlış. %d sn bekle." % StoreData.GATE_LOCK_SEC
		_check_lock()
	else:
		_msg.text = "Olmadı, tekrar dene."
	_new_target()
	_refresh()
	return false
