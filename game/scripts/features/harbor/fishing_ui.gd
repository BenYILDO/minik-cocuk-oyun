extends CanvasLayer
## Fishing overlay: one big touch button (Olta At / Bekle / ÇEK! / SAR!), a status line, the reel mini game bar
## (green zone + sweeping marker), a bait button and a catch card.
## Emits `action` (button, or interact/jump pressed: handled both by _unhandled_input AND by polling
## Input.is_action_just_pressed, de-duplicated per frame, so synthetic touch actions work too),
## `bait_cycle` (choose the next bait) and `finished` ("Bitti"). Driven by harbor.gd from a FishingSession.

const HarborData := preload("res://scripts/features/harbor/harbor_data.gd")

signal action
signal bait_cycle
signal finished

const ZONE_COL := Color(0.3, 0.85, 0.4)
const ZONE_HOT := Color(0.55, 1.0, 0.5)

var _root: Control
var _status: Label
var _sub: Label
var _btn: Button
var _bar: ProgressBar
var _done: Button
var _card: PanelContainer
var _pulse: Tween
var _state: String = ""
## The interact press that opened this UI can arrive here a moment later (the touch button pushes a
## deferred InputEventAction): ignore action keys right after opening so it never casts by itself.
const OPEN_GUARD_MS := 300
## The touch button both sets the Input state (seen by polling) and pushes a deferred event (seen by
## _unhandled_input) - the two can land a frame apart, so one press is one action within this window.
const ACTION_DEDUP_FRAMES := 3
var _opened_ms: int = 0
var _track: Control
var _zone: ColorRect
var _marker: ColorRect
var _bait_btn: Button
var _last_action_frame: int = -1
var _born_frame: int = 0


func _ready() -> void:
	_opened_ms = Time.get_ticks_msec()
	layer = 20
	_born_frame = Engine.get_process_frames()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.anchor_left = 0.15
	top.anchor_right = 0.85
	top.offset_top = 250.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 6)
	_root.add_child(top)
	_status = UI.make_label("", 54, Color.WHITE, true)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_outline_color", Color(0.05, 0.2, 0.35))
	_status.add_theme_constant_override("outline_size", 12)
	top.add_child(_status)
	_sub = UI.make_label("", 28, Color(1, 1, 0.9))
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_color_override("font_outline_color", Color(0.05, 0.2, 0.35))
	_sub.add_theme_constant_override("outline_size", 8)
	top.add_child(_sub)

	var bottom := VBoxContainer.new()
	bottom.anchor_left = 0.5
	bottom.anchor_right = 0.5
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = -300.0
	bottom.offset_right = 300.0
	bottom.offset_top = -262.0
	bottom.offset_bottom = -22.0
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 10)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	_root.add_child(bottom)
	_track = Control.new()
	_track.custom_minimum_size = Vector2(600, 58)
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.visible = false
	bottom.add_child(_track)
	var tbg := ColorRect.new()
	tbg.color = Color(0.06, 0.18, 0.3, 0.85)
	tbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	tbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.add_child(tbg)
	_zone = ColorRect.new()
	_zone.color = ZONE_COL
	_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.add_child(_zone)
	_marker = ColorRect.new()
	_marker.color = Color.WHITE
	_marker.size = Vector2(12, 58)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.add_child(_marker)
	_bar = UI.make_progress_bar(0.0, 1.0, UI.COL_ORANGE, 18.0)
	_bar.max_value = 1.0
	_bar.visible = false
	bottom.add_child(_bar)
	_btn = UI.make_button("Olta At", UI.COL_BLUE, Vector2(600, 130), 56)
	_btn.pressed.connect(func() -> void: _emit_action())
	bottom.add_child(_btn)

	_bait_btn = UI.make_button("Yem: Solucan", Color(0.95, 0.65, 0.25), Vector2(240, 76), 28)
	_bait_btn.anchor_left = 1.0
	_bait_btn.anchor_right = 1.0
	_bait_btn.anchor_top = 0.5
	_bait_btn.anchor_bottom = 0.5
	_bait_btn.offset_left = -262.0
	_bait_btn.offset_right = -22.0
	_bait_btn.offset_top = -40.0
	_bait_btn.offset_bottom = 36.0
	_bait_btn.pressed.connect(func() -> void: bait_cycle.emit())
	_root.add_child(_bait_btn)

	_done = UI.make_button("Bitti", UI.COL_RED, Vector2(150, 76), 32)
	_done.anchor_top = 0.5
	_done.anchor_bottom = 0.5
	_done.offset_left = 22.0
	_done.offset_right = 172.0
	_done.offset_top = -40.0
	_done.offset_bottom = 36.0
	_done.pressed.connect(func() -> void: finished.emit())
	_root.add_child(_done)
	set_state("idle")
	# input gate: touch controls hide (the big button is the control); close_panels / back = "Bitti"
	UI.push_overlay("fishing", self, func() -> void: finished.emit())


func _emit_action() -> void:
	# one action per frame, whichever path saw the press first (button, _unhandled_input, polling)
	if Time.get_ticks_msec() - _opened_ms < OPEN_GUARD_MS:
		return
	var f := Engine.get_process_frames()
	if _last_action_frame >= 0 and f - _last_action_frame < ACTION_DEDUP_FRAMES:
		return
	_last_action_frame = f
	action.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("jump"):
		_emit_action()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cancel_ui"):
		finished.emit()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	# polling path: touch buttons that fire Input.action_press() / Input.parse_input_event without reaching _unhandled_input
	if not visible or UI.is_panel_open() or Engine.get_process_frames() <= _born_frame + 1:
		return
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump"):
		_emit_action()
	elif Input.is_action_just_pressed("cancel_ui"):
		finished.emit()


## Reel mini game bar: marker 0..1, green zone centre/width 0..1.
func set_reel(marker: float, zone_c: float, zone_w: float) -> void:
	var w := _track.custom_minimum_size.x
	var zw := zone_w * w
	_zone.position = Vector2(zone_c * w - zw * 0.5, 0)
	_zone.size = Vector2(zw, 58)
	_marker.position = Vector2(clampf(marker, 0.0, 1.0) * w - 6.0, 0)
	var inside := absf(marker - zone_c) <= zone_w * 0.5
	_zone.color = ZONE_HOT if inside else ZONE_COL
	_marker.color = Color(1, 1, 0.4) if inside else Color.WHITE


func set_bait(bait_name: String, count: int) -> void:
	_bait_btn.text = "Yem: %s%s" % [bait_name, "" if count < 0 else " x%d" % count]
	_bait_btn.visible = true


func set_state(state: String, fish: String = "", progress: float = 0.0) -> void:
	_state = state
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	_btn.scale = Vector2.ONE
	_btn.pivot_offset = _btn.custom_minimum_size * 0.5
	_bar.visible = state == "reel"
	_track.visible = state == "reel"
	_bait_btn.visible = state == "idle" or state == "caught" or state == "escaped"
	_bar.value = progress
	match state:
		"idle":
			_status.text = "Balık tutalım!"
			_sub.text = ""
			_set_btn("Olta At", UI.COL_BLUE, false)
		"wait":
			_status.text = "Bekle…"
			_sub.text = "Şamandıra batınca bas!"
			_set_btn("Bekle…", Color(0.55, 0.6, 0.7), false)
		"bite":
			_status.text = "BALIK GELDİ!"
			_sub.text = ""
			_set_btn("ÇEK!", UI.COL_GREEN, true)
		"reel":
			_status.text = "Yeşilde bas!"
			_sub.text = "Beyaz çizgi yeşile gelince SAR!"
			_set_btn("SAR!", UI.COL_ORANGE, true)
		"caught":
			_status.text = ""
			_sub.text = ""
			_set_btn("Tekrar At", UI.COL_BLUE, false)
		"escaped":
			_status.text = "Az kaldı!"
			_sub.text = "Hiç sorun yok, tekrar bekleyelim"
			_set_btn("Bekle…", Color(0.55, 0.6, 0.7), false)
		"away":
			_status.text = "Kaçtı! Üzülme…"
			_sub.text = "Bir daha dene, bekleyen balık var"
			_set_btn("Bekle…", Color(0.55, 0.6, 0.7), false)


func set_progress(p: float) -> void:
	_bar.value = p


func hint(text: String) -> void:
	_sub.text = text


func _set_btn(text: String, col: Color, pulse: bool) -> void:
	_btn.text = text
	_btn.add_theme_stylebox_override("normal", UI._btn_style(col, col.darkened(0.3)))
	_btn.add_theme_stylebox_override("hover", UI._btn_style(col.lightened(0.1), col.darkened(0.3)))
	_btn.add_theme_stylebox_override("pressed", UI._btn_style(col.darkened(0.12), col.darkened(0.45), true))
	_btn.add_theme_stylebox_override("disabled", UI._btn_style(col, col.darkened(0.3)))
	if pulse:
		_pulse = create_tween().set_loops()
		_pulse.tween_property(_btn, "scale", Vector2(1.07, 1.07), 0.22).set_trans(Tween.TRANS_SINE)
		_pulse.tween_property(_btn, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)


## Result card in the middle of the screen. `new_fish` shows a YENİ! ribbon.
func show_catch(fish: String, new_fish: bool, price: int, daily: bool, size_cm: int = 0, record: bool = false, wanted: bool = false) -> void:
	hide_catch()
	_card = UI.make_card(Color(1, 0.98, 0.9), HarborData.rarity_color(HarborData.rarity(fish)))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card.offset_top = -120.0
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	_card.add_child(vb)
	if new_fish:
		var nl := UI.make_label("YENİ! Albüme eklendi", 30, Color(0.9, 0.3, 0.1), true)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(nl)
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(UI.make_tile("fish_" + fish, 190, HarborData.rarity_color(HarborData.rarity(fish))))
	vb.add_child(cc)
	var nm := UI.make_label(HarborData.fish_name(fish), 44, UI.COL_INK, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(nm)
	var st := UI.make_label(HarborData.stars_text(HarborData.rarity(fish)), 36, HarborData.rarity_color(HarborData.rarity(fish)).darkened(0.1))
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(st)
	if size_cm > 0:
		var sl := UI.make_label(("REKOR! " if record else "") + "Boy: %d cm" % size_cm, 28, Color(0.85, 0.3, 0.1) if record else Color(0.3, 0.4, 0.5), record)
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(sl)
	var row := CenterContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(UI.make_price(price, 34))
	vb.add_child(row)
	if wanted and not daily:
		var wl := UI.make_label("Aranan balık: 1,5 kat değerli!", 26, Color(0.2, 0.6, 0.35), true)
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(wl)
	if daily:
		var dl := UI.make_label("Günün balığı: 2 kat değerli!", 26, Color(0.85, 0.5, 0.0), true)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(dl)
	_root.add_child(_card)
	_card.pivot_offset = Vector2(180, 200)
	_card.scale = Vector2(0.3, 0.3)
	var tw := _card.create_tween()
	tw.tween_property(_card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hide_catch() -> void:
	if _card != null and is_instance_valid(_card):
		_card.queue_free()
	_card = null


func has_card() -> bool:
	return _card != null and is_instance_valid(_card)
