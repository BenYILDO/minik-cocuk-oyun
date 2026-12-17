extends CanvasLayer
## In-game HUD: coin counter, quest tracker, Görevler/Çanta/Ödül icon buttons, interaction prompt.

const QD := preload("res://scripts/features/quests/quest_data.gd")
const Icons := preload("res://scripts/core/icons.gd")
const Layout := preload("res://scripts/core/layout.gd")
const GuideScript := preload("res://scripts/features/guide/guide.gd")
const GuideDraw := preload("res://scripts/features/guide/guide_draw.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const StoreHud := preload("res://scripts/features/store/store_hud.gd")
const StoreArt := preload("res://scripts/features/store/store_art.gd")
const StoreData := preload("res://scripts/features/store/store_data.gd")
const WaterCanHud := preload("res://scripts/features/farm/water_can_hud.gd")

const HUD_BTN := 66.0   # top-right icon button size at "Orta" (720p reference); x GameState.get_button_scale()
const HUD_EYE := 40.0   # small hide/show-guide icon on the quest card

var _root: Control
var _top_left: VBoxContainer
var _top_right: HBoxContainer
var _coin_label: Label
var _coin_icon: Control
var _coin_pill: PanelContainer
var _shown_coins: float = 0.0
var _coin_tween: Tween
var _tracker: PanelContainer
var _tracker_title: Label
var _tracker_bar: ProgressBar
var _tracker_chip: Control
var _tracker_chip_label: Label
var _tracker_tile_holder: Control
var _tracker_icon_name: String = ""
var _prompt_pill: PanelContainer
var _prompt_label: Label
var _prompt_icon_holder: Control
var _prompt_icon_name: String = ""
var _inv_open: bool = false
var _is_touch: bool = false
var _quest_dot: Control
var _daily_dot: Control
var _mgr_connected: bool = false
var _guide: Node = null
var _guide_row: HBoxContainer
var _guide_arrow: Control
var _guide_dist: Label
var _guide_btn: Button
var _guide_eye: Control
var _call_btn: Control
var _gem_video: Button
var _settings_btn: Button
var _store_dot: Control
var _store_btn: Control
var _store_hud: HBoxContainer
var _btns: Array = []
var _tick_acc: float = 0.0
var _tr: Dictionary = {}
var _extra: float = 0.0          # live meters walked since the last "walk" event (smooth progress)
var _last_pos: Vector3 = Vector3.INF
var _last_prog: int = -1
var _last_qid: String = ""


func _ready() -> void:
	add_to_group("play_hud")
	layer = 5
	_is_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or OS.get_environment("MINIK_TOUCH") == "1"
	var theme := Theme.new()
	theme.default_font_size = 24
	_root = Control.new()
	_root.name = "Root"
	_root.theme = theme
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_build_top_left()
	_build_top_right()
	_build_prompt()
	UI.safe_area_changed.connect(_apply_safe_area)
	_apply_safe_area()

	_shown_coins = GameState.coins
	_coin_label.text = str(GameState.coins)
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.button_scale_changed.connect(_on_button_scale)
	GameState.interaction_prompt_changed.connect(_on_prompt)
	GameState.data_changed.connect(_on_data_changed)
	GameState.inventory_changed.connect(_on_inventory_changed)
	UI.panel_closed.connect(func() -> void:
		_inv_open = false
		_update_dots())
	# Guide (3D arrow / trail / beacon) lives in the main scene next to us.
	_guide = GuideScript.new()
	_guide.name = "Guide"
	get_parent().add_child.call_deferred(_guide)
	# Quest manager is instanced after the HUD: refresh once it exists.
	_refresh_tracker.call_deferred()
	get_tree().create_timer(0.5).timeout.connect(_refresh_tracker)


# ================================================================ build
func _no_mouse(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Keeps HUD out of notch / rounded corners / home indicator (UI.safe_insets: l, t, r, b).
func _apply_safe_area() -> void:
	var s: Vector4 = UI.safe_insets
	if _top_left != null:
		_top_left.offset_left = 16.0 + s.x
		_top_left.offset_top = 12.0 + s.y
	if _top_right != null:
		_top_right.offset_right = -(16.0 + s.z)
		_top_right.offset_top = 10.0 + s.y
	if _prompt_pill != null:
		_prompt_pill.offset_bottom = -(90.0 + s.w)
	_publish_rects.call_deferred()


func _build_top_left() -> void:
	var vb := VBoxContainer.new()
	_no_mouse(vb)
	vb.offset_left = 16.0
	_top_left = vb
	vb.offset_top = 12.0
	vb.add_theme_constant_override("separation", 8)
	_root.add_child(vb)

	# ONE money capsule: gold | diamonds (the diamond half opens the store)
	_coin_pill = PanelContainer.new()
	_coin_pill.name = "MoneyCapsule"
	_coin_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_coin_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_coin_pill.add_theme_stylebox_override("panel", UI.make_style(Color(0.15, 0.12, 0.28, 0.92), 30, UI.COL_GOLD, 4, 14, 3, 6))
	var h := HBoxContainer.new()
	_no_mouse(h)
	h.add_theme_constant_override("separation", 10)
	_coin_pill.add_child(h)
	_coin_icon = UI.make_icon("coin", 42)
	_coin_icon.add_to_group("hud_coin_target")
	h.add_child(_coin_icon)
	_coin_label = UI.make_label("0", 32, Color.WHITE, true)
	_coin_label.custom_minimum_size.x = 64
	_coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_coin_label)
	_store_hud = StoreHud.new()   # diamond half (hidden until the first diamond)
	h.add_child(_store_hud)
	_gem_video = UI.make_button("Reklam +2", UI.COL_PURPLE, Vector2(116,44),18)
	_gem_video.name = "GemVideoHUD"
	_gem_video.visible = false
	_gem_video.pressed.connect(func() -> void:
		var store := get_tree().get_first_node_in_group("store_feature")
		if store != null:
			store.watch_ad("gem_well"))
	h.add_child(_gem_video)
	_coin_pill.gui_input.connect(_on_pill_input)
	_coin_pill.resized.connect(func() -> void: _coin_pill.pivot_offset = Vector2(30, _coin_pill.size.y * 0.5))
	vb.add_child(_coin_pill)
	vb.add_child(WaterCanHud.new())

	# quest card: width follows its content; the hide-guide eye is a small icon at the card's top right
	_tracker = PanelContainer.new()
	_no_mouse(_tracker)
	_tracker.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_tracker.add_theme_stylebox_override("panel", UI.make_style(Color(1, 0.98, 0.9, 0.94), 22, UI.COL_ORANGE, 4, 10, 6, 8))
	var th := HBoxContainer.new()
	_no_mouse(th)
	th.add_theme_constant_override("separation", 10)
	_tracker.add_child(th)
	_tracker_tile_holder = Control.new()
	_no_mouse(_tracker_tile_holder)
	_tracker_tile_holder.custom_minimum_size = Vector2(56, 56)
	_tracker_tile_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(_tracker_tile_holder)
	var tv := VBoxContainer.new()
	_no_mouse(tv)
	tv.add_theme_constant_override("separation", 2)
	th.add_child(tv)
	var title_row := HBoxContainer.new()
	_no_mouse(title_row)
	title_row.add_theme_constant_override("separation", 8)
	tv.add_child(title_row)
	_tracker_title = UI.make_label("", 21, UI.COL_INK, true)
	_tracker_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tracker_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(_tracker_title)
	_guide_btn = UI.make_button("", UI.COL_BLUE, Vector2(HUD_EYE, HUD_EYE), 16)
	_guide_btn.name = "GuideEyeButton"
	_guide_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_guide_btn.tooltip_text = "Yol göster"
	_guide_eye = GuideDraw.new()
	_guide_eye.set_anchors_preset(Control.PRESET_FULL_RECT)
	_guide_eye.offset_left = 7
	_guide_eye.offset_right = -7
	_guide_eye.offset_top = 6
	_guide_eye.offset_bottom = -10
	_guide_btn.add_child(_guide_eye)
	_guide_btn.pressed.connect(_on_guide_toggle)
	title_row.add_child(_guide_btn)
	var pr := HBoxContainer.new()
	_no_mouse(pr)
	pr.add_theme_constant_override("separation", 8)
	_tracker_bar = UI.make_progress_bar(0, 1, UI.COL_ORANGE, 18)
	_tracker_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tracker_bar.custom_minimum_size.x = 120
	_no_mouse(_tracker_bar)
	pr.add_child(_tracker_bar)
	_tracker_chip = UI.make_chip("", "", UI.COL_ORANGE, 20, 24)
	_tracker_chip_label = UI.make_label("", 20, Color.WHITE, true)
	_tracker_chip.get_child(0).add_child(_tracker_chip_label)
	pr.add_child(_tracker_chip)
	tv.add_child(pr)
	_guide_row = HBoxContainer.new()
	_no_mouse(_guide_row)
	_guide_row.add_theme_constant_override("separation", 8)
	_guide_arrow = GuideDraw.new()
	_guide_arrow.custom_minimum_size = Vector2(26, 26)
	_guide_arrow.pivot_offset = Vector2(13, 13)
	_guide_arrow.set("color", UI.COL_ORANGE)
	_guide_row.add_child(_guide_arrow)
	_guide_dist = UI.make_label("", 20, UI.COL_INK, true)
	_guide_dist.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_guide_row.add_child(_guide_dist)
	tv.add_child(_guide_row)
	_tracker.visible = false
	vb.add_child(_tracker)



## Tap on the diamond half of the money capsule -> store.
func _on_pill_input(ev: InputEvent) -> void:
	var mb := ev as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or not _store_hud.visible:
		return
	var gem_x: float = _store_hud.global_position.x - _coin_pill.global_position.x
	if mb.position.x >= gem_x - 10.0:
		Sfx.play("ui_click")
		_store_hud.open_store()


## Round icon button with a caption under it. `glyph` (optional) is a drawn Control used instead of a PNG icon.
func _icon_button(icon_name: String, label: String, col: Color, cb: Callable, glyph: Control = null) -> Control:
	var v := VBoxContainer.new()
	_no_mouse(v)
	v.add_theme_constant_override("separation", 0)
	var holder := Control.new()
	_no_mouse(holder)
	v.add_child(holder)
	var b := UI.make_button("", col, Vector2(HUD_BTN, HUD_BTN), 20, icon_name)
	b.pressed.connect(cb)
	holder.add_child(b)
	if glyph != null:
		glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
		glyph.offset_left = 0
		glyph.offset_right = 0
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(glyph)
	var l := UI.make_label(label, 17, Color.WHITE, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.2, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	_no_mouse(l)
	v.add_child(l)
	v.set_meta("button", b)
	v.set_meta("holder", holder)
	if glyph != null:
		v.set_meta("glyph", glyph)
	_btns.append(v)
	_size_button(v, GameState.get_button_scale())
	return v


## Applies the button-size multiplier to one icon button (holder, button, icon, glyph, notification dot).
func _size_button(v: Control, k: float) -> void:
	var sz := roundf(HUD_BTN * k)
	var holder: Control = v.get_meta("holder")
	var b: Button = v.get_meta("button")
	holder.custom_minimum_size = Vector2(sz, sz)
	b.custom_minimum_size = Vector2(sz, sz)
	b.size = Vector2(sz, sz)
	b.add_theme_constant_override("icon_max_width", int(sz * 0.68))
	if v.has_meta("glyph"):
		var gc: Control = v.get_meta("glyph")
		gc.offset_left = sz * 0.2
		gc.offset_right = -sz * 0.2
		gc.offset_top = sz * 0.17
		gc.offset_bottom = -sz * 0.24
	for c in holder.get_children():
		if c != b and c.has_meta("hud_dot"):
			(c as Control).position = Vector2(sz - 14.0, -8.0)


func _on_button_scale(k: float) -> void:
	for v in _btns:
		_size_button(v, k)
	if _guide_btn != null:
		var e := roundf(HUD_EYE * clampf(k, 0.85, 1.15))
		_guide_btn.custom_minimum_size = Vector2(e, e)
		_guide_btn.size = Vector2(e, e)
	_publish_rects.call_deferred()


func _make_dot() -> Control:
	var dot := PanelContainer.new()
	_no_mouse(dot)
	dot.add_theme_stylebox_override("panel", UI.make_style(Color(0.95, 0.15, 0.2), 20, Color.WHITE, 3, 9, 0, 4))
	var l := UI.make_label("!", 22, Color.WHITE, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dot.add_child(l)
	dot.position = Vector2(HUD_BTN - 14.0, -8.0)
	dot.visible = false
	dot.set_meta("hud_dot", true)
	UI.pulse(dot, 0.18, 0.7)
	return dot


func _build_top_right() -> void:
	var hb := HBoxContainer.new()
	_no_mouse(hb)
	hb.anchor_left = 1.0
	hb.anchor_right = 1.0
	hb.offset_right = -16.0
	hb.offset_top = 10.0
	_top_right = hb
	hb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hb.add_theme_constant_override("separation", 10)
	_root.add_child(hb)
	var b1 := _icon_button("quest", "Görevler", UI.COL_ORANGE, _on_quests_pressed)
	hb.add_child(b1)
	_quest_dot = _make_dot()
	(b1.get_meta("holder") as Control).add_child(_quest_dot)
	b1.name = "QuestHelp"
	var b2 := _icon_button("backpack", "Çanta", UI.COL_BLUE, _open_inventory)
	b2.name = "BagHelp"
	hb.add_child(b2)
	var b3 := _icon_button("gift", "Ödül", UI.COL_GREEN, _on_daily_pressed)
	b3.name = "GiftHelp"
	hb.add_child(b3)
	_daily_dot = _make_dot()
	(b3.get_meta("holder") as Control).add_child(_daily_dot)
	# store (hanger): shown once the first diamond was earned
	_store_btn = _icon_button("", "Mağaza", UI.COL_PURPLE, func() -> void: _store_hud.open_store(),
		StoreArt.make("hanger", 40))
	_store_btn.get_meta("button").name = "StoreButton"
	_store_btn.visible = StoreData.hud_unlocked()
	hb.add_child(_store_btn)
	# "new" dot on the store button until the store was opened once (same red dot as quests / gifts)
	_store_dot = _make_dot()
	_store_dot.name = "StoreDot"
	(_store_btn.get_meta("holder") as Control).add_child(_store_dot)
	_store_dot.visible = not StoreData.store_seen()
	GameState.game_event.connect(_on_store_event)
	# settings gear: same size and style as the others
	var gear := GuideDraw.new()
	gear.set("kind", "gear")
	gear.set("color", UI.COL_PURPLE)
	gear.set("outline", UI.COL_PURPLE.darkened(0.45))
	var sv := _icon_button("", "Ayarlar", UI.COL_PURPLE, _on_settings_pressed, gear)
	_settings_btn = sv.get_meta("button")
	_settings_btn.name = "SettingsButton"
	hb.add_child(sv)
	# "Çağır": call the dog (also key C). Only visible once the player owns the dog.
	_call_btn = _icon_button("dog", "Çağır (C)" if not _is_touch else "Çağır", UI.COL_PURPLE, _on_call_dog)
	_call_btn.visible = false
	hb.add_child(_call_btn)
	hb.move_child(_call_btn, 0)


func _build_prompt() -> void:
	_prompt_pill = PanelContainer.new()
	_no_mouse(_prompt_pill)
	_prompt_pill.anchor_left = 0.5
	_prompt_pill.anchor_right = 0.5
	_prompt_pill.anchor_top = 1.0
	_prompt_pill.anchor_bottom = 1.0
	_prompt_pill.offset_bottom = -90.0
	_prompt_pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_pill.add_theme_stylebox_override("panel", UI.make_style(Color(0.15, 0.12, 0.28, 0.94), 40, Color.WHITE, 4, 16, 6, 10))
	var h := HBoxContainer.new()
	_no_mouse(h)
	h.add_theme_constant_override("separation", 12)
	_prompt_pill.add_child(h)
	_prompt_icon_holder = Control.new()
	_no_mouse(_prompt_icon_holder)
	_prompt_icon_holder.custom_minimum_size = Vector2(64, 64)
	_prompt_icon_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_prompt_icon_holder)
	_prompt_label = UI.make_label("", 30, Color.WHITE, true)
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_prompt_label)
	if not _is_touch:
		var key := PanelContainer.new()
		_no_mouse(key)
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key.add_theme_stylebox_override("panel", UI.make_style(UI.COL_GOLD, 12, Color(0.6, 0.4, 0.0), 3, 14, 2))
		key.add_child(UI.make_label("E", 28, UI.COL_INK, true))
		h.add_child(key)
	_prompt_pill.visible = false
	_root.add_child(_prompt_pill)


func _set_holder_icon(holder: Control, icon_name: String, s: float) -> void:
	for c in holder.get_children():
		holder.remove_child(c)
		c.queue_free()
	if icon_name == "":
		return
	var ic := UI.make_icon(icon_name, s)
	ic.position = (holder.custom_minimum_size - Vector2(s, s)) * 0.5
	holder.add_child(ic)


# ================================================================ coins
func _on_coins_changed(coins: int) -> void:
	if _coin_tween != null and _coin_tween.is_valid():
		_coin_tween.kill()
	var from := _shown_coins
	_coin_tween = create_tween()
	_coin_tween.set_parallel(true)
	_coin_tween.tween_method(_set_shown_coins, from, float(coins), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if float(coins) > from:
		_coin_pill.scale = Vector2(1.15, 1.15)
		_coin_tween.tween_property(_coin_pill, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_shown_coins(v: float) -> void:
	_shown_coins = v
	_coin_label.text = str(roundi(v))


## Tells UI where the two top HUD clusters are, so toasts / notice cards are placed around them.
func _publish_rects() -> void:
	if _top_left == null or _top_right == null or not UI.has_method("set_hud_rects"):
		return
	var l := Rect2(_top_left.global_position, _top_left.get_combined_minimum_size())
	var rr := _top_right.get_global_rect()
	var rm := _top_right.get_combined_minimum_size()
	var r := Rect2(rr.end.x - rm.x, rr.position.y, rm.x, rm.y)
	UI.set_hud_rects(l, r)


# ================================================================ prompt
func _on_prompt(text: String) -> void:
	var t := text.strip_edges()
	if t.begins_with("[E]"):
		t = t.substr(3).strip_edges()
	t = t.replace("(E)", "").strip_edges()
	_prompt_label.text = t
	var ic := Icons.resolve(t) if t != "" else ""
	if ic == "" and t != "":
		ic = "tap"
	if ic != _prompt_icon_name:
		_prompt_icon_name = ic
		_set_holder_icon(_prompt_icon_holder, ic, 60)
	# touch: the interact button shows icon + short text itself; the bottom pill is for keyboard only
	_prompt_pill.visible = t != "" and not _is_touch


# ================================================================ quests / daily
func _manager() -> Node:
	return get_tree().get_first_node_in_group("quest_manager")


func _on_quests_pressed() -> void:
	var m := _manager()
	if m != null:
		m.call("open_quests_panel")
	else:
		UI.toast("Görevler yükleniyor...")


func _dog_feature() -> Node:
	return get_tree().get_first_node_in_group("dog_feature")


func _dog_owned() -> bool:
	var f := _dog_feature()
	return f != null and bool(f.call("owned")) and f.get("dog") != null


func _cat_active() -> bool:
	var pets := get_tree().get_first_node_in_group("companions")
	return pets != null and pets.has_cat()


func _on_call_dog() -> void:
	if _dog_owned() and _cat_active():
		UI.open_dialog("Dostlar", "Kimi çağırmak istersin?",
			[{"id":"cat","text":"Pamuk"},{"id":"dog","text":"Köpeğim","icon":"dog"}],_call_pet)
	else:
		_call_pet("cat" if _cat_active() else "dog")


func _call_pet(id: String) -> void:
	if id == "cat" and _cat_active():
		get_tree().get_first_node_in_group("companions").call_cat()
	elif id == "dog" and _dog_owned():
		_dog_feature().call("call_dog")


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_C 			and not (k.ctrl_pressed or k.alt_pressed or k.meta_pressed) and not UI.is_panel_open():
		_on_call_dog()


func _on_settings_pressed() -> void:
	if UI.is_panel_open():
		return
	SettingsPanel.open()


func _on_daily_pressed() -> void:
	var m := _manager()
	if m != null:
		m.call("open_daily_panel")
	else:
		UI.toast("Ödül yükleniyor...")


func _on_data_changed(key: String, _v: Variant) -> void:
	if key in ["quests", "daily", "requests", "requests_winter", "requests_autumn"]:
		_refresh_tracker()


func _update_dots() -> void:
	var m := _manager()
	if m == null:
		return
	if m.has_method("has_claimable_daily_login"):
		_daily_dot.visible = bool(m.call("has_claimable_daily_login"))
	if m.has_method("has_claimable_daily_quest"):
		_quest_dot.visible = bool(m.call("has_claimable_daily_quest")) 			or (m.has_method("has_new_requests") and bool(m.call("has_new_requests")))


func _refresh_tracker() -> void:
	var m := _manager()
	if m == null:
		return
	if not _mgr_connected and m.has_signal("quests_changed"):
		_mgr_connected = true
		m.connect("quests_changed", _update_dots)
	_update_dots()
	var tr: Dictionary = m.call("get_tracker")
	_tr = tr
	var lesson := get_tree().get_first_node_in_group("tutorial")
	_tracker.visible = lesson == null or not lesson.is_active()
	_set_tracker_title(str(tr.get("title", "")))
	var done := bool(tr.get("done", false))
	var qid := str(tr.get("id", ""))
	if int(tr.get("progress", 0)) != _last_prog or qid != _last_qid:
		_extra = 0.0
	_last_prog = int(tr.get("progress", 0))
	_last_qid = qid
	var ic := "trophy" if done else str(tr.get("icon", "quest"))
	if ic != _tracker_icon_name:
		_tracker_icon_name = ic
		for c in _tracker_tile_holder.get_children():
			_tracker_tile_holder.remove_child(c)
			c.queue_free()
		_tracker_tile_holder.add_child(UI.make_tile(ic, 56, UI.COL_ORANGE))
	_tracker_chip.visible = not done
	_guide_btn.visible = not done
	_apply_progress()
	_update_guide_ui()


## Short titles stay on one line (card shrinks to its content); long ones wrap at ~250 px.
func _set_tracker_title(t: String) -> void:
	_tracker_title.text = t
	var w := _tracker_title.get_theme_font("font").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 6.0
	if w <= 250.0:
		_tracker_title.autowrap_mode = TextServer.AUTOWRAP_OFF
		_tracker_title.custom_minimum_size.x = 0
	else:
		_tracker_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tracker_title.custom_minimum_size.x = 250


## Bar + "x/y" chip. Walk quests add the live meters since the last 10 m event so the bar fills smoothly.
func _apply_progress() -> void:
	var target := int(_tr.get("target", 1))
	var prog := float(int(_tr.get("progress", 0)))
	if str(_tr.get("event", "")) == "walk" and not bool(_tr.get("done", false)):
		prog = minf(prog + _extra, float(target) - 0.5)
	_tracker_bar.max_value = maxf(target, 1)
	_tracker_bar.value = clampf(prog, 0.0, float(maxi(target, 1)))
	_tracker_chip_label.text = "%d/%d" % [mini(int(prog), target), target]


func _process(delta: float) -> void:
	_tick_acc += delta
	if _guide_arrow != null and _guide != null and is_instance_valid(_guide) and _guide.has_method("get_bearing") 			and _guide_row.visible:
		_guide_arrow.rotation = lerp_angle(_guide_arrow.rotation, float(_guide.call("get_bearing")), 1.0 - exp(-14.0 * delta))
	if _tick_acc < 0.1:
		return
	_tick_acc = 0.0
	_publish_rects()
	var dog := _dog_owned()
	var cat := _cat_active()
	_call_btn.visible = dog or cat
	var call_button: Button = _call_btn.get_meta("button")
	if cat and not dog:
		call_button.icon = StoreArt.ART.cat
	elif call_button.icon == StoreArt.ART.cat:
		UI.set_button_icon(call_button,"dog",call_button.size.y)
	_gem_video.visible = _store_hud.visible and StoreData.ad_button_visible("gem_well")
	_store_btn.visible = StoreData.hud_unlocked()
	_update_guide_ui()
	if str(_tr.get("event", "")) == "walk" and not bool(_tr.get("done", false)):
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if pl != null:
			var p := pl.global_position
			if _last_pos != Vector3.INF:
				var d := Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length()
				if d < 3.0:
					_extra = minf(_extra + d, 9.5)
			_last_pos = p
			_apply_progress()
	else:
		_extra = 0.0
		_last_pos = Vector3.INF


func _update_guide_ui() -> void:
	if _guide == null or not is_instance_valid(_guide) or not _guide.has_method("is_on"):
		_guide_row.visible = false
		return
	var on := bool(_guide.call("is_on"))
	_guide_eye.set("kind", "eye" if on else "eye_off")
	_guide_eye.queue_redraw()
	var has := on and bool(_guide.call("has_target")) and not bool(_tr.get("done", false))
	_guide_row.visible = has
	if has:
		var d := float(_guide.call("get_distance"))
		var near := float(_guide.call("near_distance")) if _guide.has_method("near_distance") else 3.0
		var hint := str(_guide.get("step_hint"))
		var distance := "%d m" % int(round(d))
		_guide_dist.text = ("Buradasın!" if d < near else distance) if hint == "" else (hint if d < near else "%s · %s" % [hint, distance])
		_guide_arrow.visible = d >= near


func _on_guide_toggle() -> void:
	if _guide != null and is_instance_valid(_guide):
		_guide.call("toggle")
		var bird := get_tree().get_first_node_in_group("story")
		if bird != null:
			bird.request_flight(_guide.is_on())
		UI.toast("Pırpır • " + str(_tr.get("title","Sarı yol")) if _guide.is_on() else "Sarı yol kapalı")
		_update_guide_ui()


# ================================================================ inventory
func _on_inventory_changed(_id: String, _n: int) -> void:
	if _tr.get("event") == "request_target":
		_refresh_tracker()
	if _inv_open and UI.is_custom_open():
		UI.update_custom(_build_inventory())


func _open_inventory() -> void:
	UI.open_custom("Çanta", _build_inventory(), "backpack")
	_inv_open = true


func _group_of(id: String) -> String:
	if id.begins_with("seed_"):
		return "seeds"
	if id.begins_with("crop_"):
		return "crops"
	if ["dog_food", "toy_ball", "ball", "dog_ball", "bone"].has(id):
		return "dog"
	return "other"


func _build_inventory() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	var ids: Array = []
	for k in GameState.inventory.keys():
		if GameState.get_count(str(k)) > 0:
			ids.append(str(k))
	ids.sort()
	if ids.is_empty():
		var c := CenterContainer.new()
		var ev := VBoxContainer.new()
		ev.add_theme_constant_override("separation", 12)
		ev.alignment = BoxContainer.ALIGNMENT_CENTER
		c.add_child(ev)
		var big := CenterContainer.new()
		var bk := UI.make_icon("backpack", 170)
		bk.modulate = Color(1, 1, 1, 0.55)
		big.add_child(bk)
		ev.add_child(big)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		for n in ["seed_bag", "sprout", "carrot", "tomato", "basket"]:
			var ic := UI.make_icon(n, 56)
			ic.modulate = Color(1, 1, 1, 0.8)
			row.add_child(ic)
		ev.add_child(row)
		var l := UI.make_label("Çantan boş! Tohum al, ek, hasat et!", 28, UI.COL_MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ev.add_child(l)
		c.custom_minimum_size.y = 380
		vb.add_child(c)
		return vb
	var groups := [["seeds", "Tohumlar", "seed_bag"], ["crops", "Ürünler", "basket"], ["dog", "Köpek", "dog"],
		["other", "Diğer", "gift"]]
	for g in groups:
		var items: Array = ids.filter(func(i: String) -> bool: return _group_of(i) == g[0])
		if items.is_empty():
			continue
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		head.add_child(UI.make_icon(str(g[2]), 40))
		var hl := UI.make_label(str(g[1]), 28, Color(0.72, 0.36, 0.05), true)
		hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.add_child(hl)
		vb.add_child(head)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 14)
		flow.add_theme_constant_override("v_separation", 14)
		vb.add_child(flow)
		for sid in items:
			flow.add_child(_inventory_tile(str(sid)))
	return vb


func _inventory_tile(sid: String) -> Control:
	var col := QD.item_color(sid)
	var card := UI.make_card(Color(1, 1, 1), col.lerp(Color(0.9, 0.85, 0.75), 0.4))
	card.custom_minimum_size = Vector2(150, 236)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var icon_name := Icons.resolve(sid)
	var tc := CenterContainer.new()
	tc.add_child(UI.make_tile(icon_name, 100, col, Icons.badge_for(sid)))
	v.add_child(tc)
	var cc := CenterContainer.new()
	cc.add_child(UI.make_chip("", "x%d" % GameState.get_count(sid), Color(0.35, 0.55, 0.9), 28, 4))
	v.add_child(cc)
	var nl := UI.make_clamped_label(QD.item_name(sid), 17, UI.COL_MUTED, 2)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.custom_minimum_size.x = 110
	v.add_child(nl)
	return card


func _on_store_event(ev: String, _payload: Dictionary) -> void:
	if ev == "store_seen":
		_store_dot.hide()


func focus_lesson(on: bool) -> void:
	_tracker.visible = not on
	_top_left.visible = not on
	_top_right.visible = not on


func teach_water(force := false) -> void:
	_top_left.visible = true
	var water := _top_left.get_node("WaterCanPill")
	water.refresh()
	if (GameState.is_test_run and not force) or has_node("HelpTour"):
		return
	await get_tree().process_frame
	var pages := [[water, "Sulama kabın", "Mavi damlalar kalan suyu gösterir. Havucuna yaklaş ve sulama düğmesine dokun."]]
	var src := preload("res://scripts/features/farm/water_can.gd").nearest_source(get_tree(), GameState.get_player().global_position)
	if src != null:
		pages.append([src, "Suyu nereden alırım?", "Bahçedeki çeşmeye yaklaş ve doldur düğmesine dokun. Su bitince sarı yol seni çeşmeye götürür."])
	preload("res://scripts/ui/help_tour.gd").new().begin(self, pages)


func teach_menu(force := false) -> void:
	if (GameState.is_test_run and not force) or has_node("HelpTour"):
		return
	await get_tree().process_frame
	var pages := []
	if _guide_btn.is_visible_in_tree():
		pages.append([_guide_btn, "Sarı yolu takip et", "Görev kartındaki göze dokun. Sarı yol seni hedefine götürür. Tekrar dokunursan yol gizlenir."])
	pages.append([_top_right.get_node("QuestHelp"), "Görevler", "Ana görevini ve komşuların isteklerini burada bul. Günlük görevlerin ödüllerini buradan al."])
	pages.append([_top_right.get_node("BagHelp"), "Çanta", "Tohumlarını, topladığın ürünleri ve eşyalarını burada görebilirsin."])
	pages.append([_top_right.get_node("GiftHelp"), "Günlük ödül", "Her gün paketine dokunup altınını al. Yedinci gün bir de oyuncak top kazanırsın."])
	pages.append([_store_btn if _store_btn.visible else _coin_pill, "Elmaslarınla neler alırsın?", "Her gün oynayarak ve görevleri bitirerek elmas kazan. Askı simgesinden mağazayı aç. Dostlar, altın aletler ve süsler seni bekliyor."])
	preload("res://scripts/ui/help_tour.gd").new().begin(self, pages)
