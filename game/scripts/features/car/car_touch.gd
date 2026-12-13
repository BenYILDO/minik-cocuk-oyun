extends Control
## Arabadayken dokunmatik kontroller: sol altta ◀ ▶ direksiyon, sağ altta GAZ (üstte) ve FREN/GERİ (altta) pedalı.
## Her düğme çok dokunuşa duyarlı TouchButton'dır: direksiyon + gaz aynı anda basılabilir.
## Girdi araca `touch_throttle` / `touch_steer` olarak yazılır (CarVehicle.read_drive_input okur).
## Araba seviyesi >= 5 iken gaz/fren pedallarının soluna TURBO düğmesi gelir ("run" eylemini basılı tutar).
## TouchUI oluşturur ve car_enter / car_exit'te set_active() çağırır. Boyut: ayarlardaki button_scale çarpanı
## (+ varsa button_scale_changed sinyali). Güvenli alan içinde kalır.

const TouchUI := preload("res://scripts/ui/touch_ui.gd")

const STEER_SIZE := 66.0      # 720p referansında düğme çapı
const PEDAL_SIZE := 80.0
const MARGIN := 36.0
const GAP := 24.0

var btn_left: TouchUI.TouchButton
var btn_right: TouchUI.TouchButton
var btn_gas: TouchUI.TouchButton
var btn_brake: TouchUI.TouchButton
var btn_turbo: TouchUI.TouchButton   # TURBO: arabanın seviyesi >= 5 olunca görünür, "run" eylemini basılı tutar
var _turbo_down: bool = false
var active: bool = false
var scale_factor: float = 1.0


func _ready() -> void:
	name = "CarTouch"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	btn_left = _make("Sol", "left", Color(0.25, 0.55, 1.0), 14.0)
	btn_right = _make("Sağ", "right", Color(0.25, 0.55, 1.0), 14.0)
	btn_gas = _make("GAZ", "", Color(0.2, 0.72, 0.35), 8.0)
	btn_brake = _make("FREN\nGERİ", "", Color(0.9, 0.28, 0.25), 8.0)
	btn_left.name = "SteerLeft"
	btn_right.name = "SteerRight"
	btn_gas.name = "Gas"
	btn_brake.name = "Brake"
	btn_turbo = _make("TURBO", "", Color(0.95, 0.6, 0.1), 8.0)
	btn_turbo.name = "Turbo"
	GameState.game_event.connect(_on_game_event)
	scale_factor = _read_scale()
	for sig_owner in [GameState, UI]:
		if (sig_owner as Object).has_signal("button_scale_changed"):
			(sig_owner as Object).connect("button_scale_changed", _on_scale_changed)
	UI.safe_area_changed.connect(layout)
	layout()


func _make(text: String, sym: String, col: Color, pad: float) -> TouchUI.TouchButton:
	var b := TouchUI.TouchButton.new()
	b.label_text = text
	b.symbol = sym
	b.color = col
	b.hit_pad = pad
	b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if sym != "" else Control.PRESET_BOTTOM_RIGHT)
	b.state_changed.connect(_on_state)
	add_child(b)
	return b


func _read_scale() -> float:
	var st: Variant = GameState.data.get("settings", {})
	var v := 1.0
	if typeof(st) == TYPE_DICTIONARY:
		v = float((st as Dictionary).get("button_scale", 1.0))
	return clampf(v, 0.5, 2.0)


func _on_scale_changed(s: float) -> void:
	scale_factor = clampf(s, 0.5, 2.0)
	layout()


## Boyut + konum: güvenli alan ve buton ölçeği uygulanır.
func layout() -> void:
	if btn_left == null:
		return
	var s: Vector4 = UI.safe_insets
	var k := scale_factor
	var ss := STEER_SIZE * k
	var ps := PEDAL_SIZE * k
	var gap := GAP * k
	var bottom := -(MARGIN + s.w)
	_place(btn_left, MARGIN + s.x, bottom - ss, ss)
	_place(btn_right, MARGIN + s.x + ss + gap, bottom - ss, ss)
	var rx := -(MARGIN + s.z) - ps
	_place(btn_brake, rx, bottom - ps, ps)
	_place(btn_gas, rx, bottom - ps - ps - gap * 0.7, ps)
	# turbo: fren pedalının soluna (direksiyon düğmeleri ve gaz/fren ile çakışmaz)
	_place(btn_turbo, rx - ps - gap, bottom - ps, ps)
	refresh_turbo()


func _place(b: Control, x: float, y: float, size_px: float) -> void:
	b.offset_left = x
	b.offset_right = x + size_px
	b.offset_top = y
	b.offset_bottom = y + size_px


func _on_game_event(ev: String, _p: Dictionary) -> void:
	if ev == "car_upgrade" or ev == "car_buy" or ev == "car_enter":
		refresh_turbo()


## Turbo düğmesi yalnız araba seviyesi 5 ve üstündeyken görünür.
func refresh_turbo() -> void:
	if btn_turbo == null:
		return
	btn_turbo.visible = GameState.get_level("car_level") >= 5
	if not btn_turbo.visible:
		btn_turbo.reset_touch()


func set_active(on: bool) -> void:
	active = on
	visible = on
	if on:
		refresh_turbo()
	if not on:
		release_all()


## Her parmağı unut (panel açıldı, arka plana gidildi, arabadan inildi).
func release_all() -> void:
	for b in [btn_left, btn_right, btn_gas, btn_brake, btn_turbo]:
		if b != null:
			(b as TouchUI.TouchButton).reset_touch()
	_apply()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()


func _on_state(_down: bool) -> void:
	_apply()


func _apply() -> void:
	# "run" eylemi (car_vehicle.gd turbo için okur); klavye Shift'ini ezmemek için yalnız kendi bastığımızı bırakırız
	var turbo := btn_turbo != null and btn_turbo.is_held()
	if turbo and not _turbo_down:
		_turbo_down = true
		Input.action_press("run")
	elif not turbo and _turbo_down:
		_turbo_down = false
		Input.action_release("run")
	var veh := _vehicle()
	if veh == null or btn_gas == null:
		return
	var gas := 1.0 if btn_gas.is_held() else 0.0
	var brk := 1.0 if btn_brake.is_held() else 0.0
	var st := (1.0 if btn_right.is_held() else 0.0) - (1.0 if btn_left.is_held() else 0.0)
	veh.set("touch_throttle", gas - brk)
	veh.set("touch_steer", st)


func _vehicle() -> Node:
	if not is_inside_tree():
		return null
	var cf := get_tree().get_first_node_in_group("car_feature")
	return cf.get("vehicle") as Node if cf != null else null
