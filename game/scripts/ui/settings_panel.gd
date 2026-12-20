extends VBoxContainer
## "Ayarlar" panel content (graphics quality, sound, notifications). Open with SettingsPanel.open().
## Built on the shared UI helpers; the quality choice is applied LIVE through Quality.apply_choice().

const QUALITY_BUTTONS: Array = [["low", "Düşük"], ["medium", "Orta"], ["high", "Yüksek"]]
const BUTTON_SCALES: Array = [["small", "Küçük", 0.8], ["medium", "Orta", 1.0], ["large", "Büyük", 1.25]]
const OFF_COL := Color(0.62, 0.6, 0.74)
const SECTION_COL := Color(0.72, 0.36, 0.05)

static var _knob: Texture2D

var _grid: GridContainer
var _quality_row: HBoxContainer
var _scale_row: HBoxContainer
var _warn: Label
var _auto_btn: Button
var _auto_note: Label
var _pct: Dictionary = {}          # bus key -> percent label
var _dragging: Dictionary = {}     # bus key -> bool


static func open() -> void:
	UI.open_custom("Ayarlar", (load("res://scripts/ui/settings_panel.gd") as GDScript).new())


func _init() -> void:
	name = "SettingsPanel"
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# wide (landscape phone / PC): two columns so little scrolling is needed; narrow: one column
	_grid = GridContainer.new()
	_grid.name = "Sections"
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_grid)
	for sec in [_build_quality(), _build_sound(), _build_button_size(), _build_notifications(), _build_feedback()]:
		(sec as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(sec as Control).size_flags_vertical = Control.SIZE_FILL
		_grid.add_child(sec)
	var help := UI.make_button("Ekranı tanı", UI.COL_BLUE, Vector2(220, 66), 25)
	help.pressed.connect(func() -> void:
		UI.close_panels()
		UI.get_tree().call_group("play_hud", "teach_menu", true))
	add_child(help)
	if OS.is_debug_build() or OS.has_feature("pirpir_playtest"):
		var developer := UI.make_button("Geliştirici paneli", UI.COL_PURPLE, Vector2(250, 66), 25)
		developer.pressed.connect(_developer)
		add_child(developer)
		move_child(developer, 0)
	resized.connect(_update_columns)
	var ver := UI.make_label("Minik Dünya  -  Sürüm %s" % str(ProjectSettings.get_setting("application/config/version", "0.1.0")), 22, UI.COL_MUTED)
	ver.name = "Version"
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(ver)


func _update_columns() -> void:
	if _grid != null:
		var cols := 2 if size.x >= 900.0 else 1
		if _grid.columns != cols:
			_grid.columns = cols


# ================================================================ helpers
func _section(title: String) -> Array:
	var card := UI.make_card()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	v.add_child(UI.make_label(title, 30, SECTION_COL, true))
	return [card, v]


func _hint(text: String, col: Color = UI.COL_MUTED) -> Label:
	var l := UI.make_label(text, 24, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ================================================================ quality
func _build_quality() -> Control:
	var s := _section("Görüntü Kalitesi")
	var v: VBoxContainer = s[1]
	_quality_row = HBoxContainer.new()
	_quality_row.name = "QualityRow"
	_quality_row.add_theme_constant_override("separation", 16)
	v.add_child(_quality_row)
	_warn = UI.make_label("Oyun yavaşlayabilir", 28, Color(0.85, 0.35, 0.05), true)
	_warn.name = "Warn"
	_warn.visible = false
	v.add_child(_warn)
	var ar := HBoxContainer.new()
	ar.add_theme_constant_override("separation", 14)
	v.add_child(ar)
	_auto_btn = UI.make_button("Otomatik / Önerilene dön", UI.COL_BLUE, Vector2(0, 56), 24)
	_auto_btn.name = "Q_auto"
	_auto_btn.pressed.connect(_choose.bind("auto"))
	ar.add_child(_auto_btn)
	_auto_note = UI.make_label("", 24, UI.COL_MUTED)
	_auto_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ar.add_child(_auto_note)
	_refresh_quality()
	return s[0]


func _refresh_quality() -> void:
	for c in _quality_row.get_children():
		_quality_row.remove_child(c)
		c.queue_free()
	var rec: int = Quality.recommended_tier()
	var cur: int = Quality.tier
	for i in QUALITY_BUTTONS.size():
		var id: String = QUALITY_BUTTONS[i][0]
		var selected := i == cur
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(0, 100)
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := UI.make_button(QUALITY_BUTTONS[i][1], UI.COL_GREEN if selected else OFF_COL, Vector2(0, 90),
			34, "check" if selected else "")
		b.name = "Q_" + id
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.offset_top = 10.0
		b.pressed.connect(_choose.bind(id))
		holder.add_child(b)
		if i == rec:
			var chip := UI.make_chip("star", "Önerilen", UI.COL_ORANGE, 22, 26)
			chip.name = "Badge_" + id
			chip.anchor_left = 1.0
			chip.anchor_right = 1.0
			chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			chip.offset_right = -10.0
			chip.offset_top = -6.0
			holder.add_child(chip)
		_quality_row.add_child(holder)
	_warn.visible = cur > rec
	var auto := Quality.get_override() == "auto"
	_auto_note.text = "Otomatik seçili" if auto else "Şu an elle seçildi"


func _choose(id: String) -> void:
	if id != "auto" and Quality.get_override() == id and Quality.tier_name == id:
		return
	Quality.apply_choice(id)
	_refresh_quality()


# ================================================================ button size
func _build_button_size() -> Control:
	var s := _section("Düğme boyutu")
	var v: VBoxContainer = s[1]
	_scale_row = HBoxContainer.new()
	_scale_row.name = "ScaleRow"
	_scale_row.add_theme_constant_override("separation", 12)
	v.add_child(_scale_row)
	_refresh_scale()
	return s[0]


func _refresh_scale() -> void:
	for c in _scale_row.get_children():
		_scale_row.remove_child(c)
		c.queue_free()
	var cur := GameState.get_button_scale()
	for d in BUTTON_SCALES:
		var selected := is_equal_approx(cur, float(d[2]))
		var b := UI.make_button(str(d[1]), UI.COL_GREEN if selected else OFF_COL, Vector2(0, 64), 28, "check" if selected else "")
		b.name = "Scale_" + str(d[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_choose_scale.bind(float(d[2])))
		_scale_row.add_child(b)


func _choose_scale(k: float) -> void:
	GameState.set_button_scale(k)
	_refresh_scale()


# ================================================================ sound
func _build_sound() -> Control:
	var s := _section("Ses")
	var v: VBoxContainer = s[1]
	v.add_child(_slider_row("music", "Müzik", ["Music", "Ambient"]))
	v.add_child(_slider_row("sfx", "Efektler", ["SFX"]))
	v.add_child(_toggle_row("mute", "Sessiz", Sfx.is_muted(), func(on: bool) -> void: Sfx.set_muted(on), "Kapalı", "Açık"))
	return s[0]


func _slider_row(key: String, title: String, buses: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := UI.make_label(title, 30, UI.COL_INK, true)
	l.custom_minimum_size.x = 150
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var sl := HSlider.new()
	sl.name = "Slider_" + key
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = Sfx.get_bus_volume(buses[0])
	sl.custom_minimum_size = Vector2(200, 60)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_NONE
	_style_slider(sl)
	row.add_child(sl)
	var pct := UI.make_label("%d%%" % int(round(sl.value * 100.0)), 28, UI.COL_INK, true)
	pct.custom_minimum_size.x = 90
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(pct)
	_pct[key] = pct
	sl.drag_started.connect(func() -> void: _dragging[key] = true)
	sl.drag_ended.connect(func(_changed: bool) -> void:
		_dragging[key] = false
		_apply_volume(buses, sl.value, true)
		if key == "sfx":
			Sfx.play("ui_click"))
	sl.value_changed.connect(func(val: float) -> void:
		pct.text = "%d%%" % int(round(val * 100.0))
		# while dragging only touch the audio bus (no file write per frame); saved on release
		_apply_volume(buses, val, not bool(_dragging.get(key, false))))
	return row


func _apply_volume(buses: Array, val: float, save: bool) -> void:
	for b in buses:
		if save:
			Sfx.set_bus_volume(b, val)
		else:
			var idx := AudioServer.get_bus_index(b)
			if idx != -1:
				AudioServer.set_bus_volume_db(idx, linear_to_db(val) if val > 0.001 else -80.0)


static func _knob_tex() -> Texture2D:
	if _knob == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var c := Vector2(n, n) * 0.5 - Vector2(0.5, 0.5)
		for y in n:
			for x in n:
				var d := Vector2(x, y).distance_to(c)
				var col := Color(0, 0, 0, 0)
				if d <= 31.0:
					col = Color(1.0, 0.8, 0.15) if d <= 24.0 else Color(0.72, 0.5, 0.0)
					col.a = clampf(31.5 - d, 0.0, 1.0)
				img.set_pixel(x, y, col)
		_knob = ImageTexture.create_from_image(img)
	return _knob


func _style_slider(sl: HSlider) -> void:
	var bg := UI.make_style(Color(0.86, 0.82, 0.74), 12, Color(0.7, 0.64, 0.55), 2, 0, 0)
	bg.content_margin_top = 12
	bg.content_margin_bottom = 12
	var fill := UI.make_style(UI.COL_ORANGE, 12, UI.COL_ORANGE.darkened(0.3), 2, 0, 0)
	fill.content_margin_top = 12
	fill.content_margin_bottom = 12
	sl.add_theme_stylebox_override("slider", bg)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	var k := _knob_tex()
	sl.add_theme_icon_override("grabber", k)
	sl.add_theme_icon_override("grabber_highlight", k)
	sl.add_theme_icon_override("grabber_disabled", k)


# ================================================================ feedback (haptics)
func _build_feedback() -> Control:
	var s := _section("Pırpır ve titreşim")
	var v: VBoxContainer = s[1]
	v.add_child(_toggle_row("haptics", "Dokunma titreşimi", Haptics.enabled, func(on: bool) -> void: Haptics.set_enabled(on)))
	v.add_child(_toggle_row("pirpir", "Pırpır’ın sesi", not GameState.get_flag("pirpir_muted"), func(on: bool) -> void:
		GameState.set_flag("pirpir_muted", not on)
		GameState.emit_event("voice_setting", {"on": on})))
	# Replay the first-launch tutorial (closes the settings so the guide bubbles are visible).
	var replay := UI.make_button("Rehberi tekrar göster", UI.COL_BLUE, Vector2(0, 56), 24)
	replay.pressed.connect(func() -> void:
		UI.close_panels()
		preload("res://scripts/features/tutorial/tutorial.gd").restart())
	v.add_child(replay)
	return s[0]


# ================================================================ notifications
func _build_notifications() -> Control:
	var s := _section("Bildirimler")
	var v: VBoxContainer = s[1]
	v.add_child(_toggle_row("ingame", "Oyun içi bildirimler", Notifier.in_game_enabled,
		func(on: bool) -> void: Notifier.set_in_game_enabled(on)))
	v.add_child(_toggle_row("device", "Cihaz bildirimleri", Notifier.device_enabled,
		func(on: bool) -> void: Notifier.set_device_enabled(on)))
	v.add_child(_hint("Oyun kapalıyken hasat ve günlük ödül hatırlatmaları alabilirsin."))
	var data := preload("res://scripts/features/store/store_data.gd")
	if OS.has_feature("pirpir_playtest") or data.ios_demo_ads():
		v.add_child(_toggle_row("test_ads", "Ödüllü test reklamları", data.parent()["ads_allowed"] == true,
			func(on: bool) -> void: data.set_parent_value("ads_allowed", on)))
	return s[0]


## label + big on/off button. For "Sessiz" the texts are swapped (on = muted) via on_text/off_text.
func _toggle_row(key: String, title: String, start_on: bool, cb: Callable, off_text: String = "Kapalı",
		on_text: String = "Açık") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l := UI.make_label(title, 30, UI.COL_INK, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var b := UI.make_button("", OFF_COL, Vector2(170, 60), 30)
	b.name = "Toggle_" + key
	b.toggle_mode = true
	b.set_pressed_no_signal(start_on)
	_style_toggle(b, start_on, key, on_text, off_text)
	b.toggled.connect(func(on: bool) -> void:
		_style_toggle(b, on, key, on_text, off_text)
		cb.call(on))
	row.add_child(b)
	return row


## The "Sessiz" toggle reads "Açık" when sound is muted (on) and "Kapalı" otherwise; others "Açık"/"Kapalı".
func _style_toggle(b: Button, on: bool, key: String, on_text: String, off_text: String) -> void:
	b.text = on_text if on else off_text
	if key == "mute":
		b.text = "Sessiz" if on else "Sesli"
	var col := UI.COL_GREEN if on else OFF_COL
	if key == "mute":
		col = UI.COL_RED if on else UI.COL_GREEN
	b.add_theme_stylebox_override("normal", UI._btn_style(col, col.darkened(0.3)))
	b.add_theme_stylebox_override("hover", UI._btn_style(col.lightened(0.1), col.darkened(0.3)))
	b.add_theme_stylebox_override("pressed", UI._btn_style(col.darkened(0.12), col.darkened(0.45), true))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("hover_pressed", UI._btn_style(col.lightened(0.1), col.darkened(0.3)))


static func _developer() -> void:
	if not OS.is_debug_build() and not OS.has_feature("pirpir_playtest"):
		return
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	for currency in ["Altın", "Elmas"]:
		var gold: bool = currency == "Altın"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		box.add_child(row)
		var balance := UI.make_label("%s   %d" % [currency, GameState.coins if gold else GameState.gems], 30, UI.COL_INK, true)
		balance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(balance)
		for amount in ([-500, -50, 50, 500] if gold else [-50, -5, 5, 50]):
			var button := UI.make_button("%+d" % amount, UI.COL_BLUE if amount < 0 else UI.COL_GREEN, Vector2(118, 70), 26)
			button.pressed.connect(_adjust.bind(gold, amount))
			row.add_child(button)
	var guide := UI.get_tree().get_first_node_in_group("guide")
	var data := preload("res://scripts/features/store/store_data.gd")
	if guide != null:
		_dev_switch(box, "Sarı yol", guide.is_on(), guide.set_on)
	_dev_switch(box, "Oyun içi bildirimler", Notifier.in_game_enabled, Notifier.set_in_game_enabled)
	_dev_switch(box, "Test reklamları", data.parent()["ads_allowed"] == true,
		func(on: bool) -> void: data.set_parent_value("ads_allowed", on))
	_dev_switch(box, "Premium denemesi (bu oturum)", bool(Engine.get_meta("test_premium",false)),
		func(on: bool) -> void: Engine.set_meta("test_premium",on))
	var reset := UI.make_button("Bu kaydı sıfırla", UI.COL_RED, Vector2(300, 72), 26)
	reset.pressed.connect(_confirm_reset)
	box.add_child(reset)
	UI.open_custom("Geliştirici paneli", box)


static func _dev_switch(box: Control, caption: String, on: bool, change: Callable) -> void:
	var b := UI.make_button(caption + ("  •  Açık" if on else "  •  Kapalı"), UI.COL_GREEN if on else OFF_COL, Vector2(300, 65), 24)
	b.pressed.connect(func() -> void:
		change.call(not on)
		GameState.save_game()
		_developer())
	box.add_child(b)


static func _adjust(gold: bool, amount: int) -> void:
	if gold:
		GameState.add_coins(amount, "developer")
	elif amount > 0:
		preload("res://scripts/features/store/store_data.gd").unlock_hud()
		GameState.add_gems(amount, "developer")
	else:
		GameState.spend_gems(mini(GameState.gems, -amount), "developer")
	GameState.save_game()
	_developer()


static func _confirm_reset() -> void:
	var profile := GameState.profile if GameState.profile != "" else "Ana kayıt"
	UI.open_dialog("Baştan başla", "%s içindeki görevler, eşyalar, altın ve elmaslar sıfırlanacak. Emin misin?" % profile,
		[{"id":"cancel", "text":"Vazgeç"}, {"id":"reset", "text":"Sıfırla", "color":UI.COL_RED}],
		func(choice: String) -> void:
			if choice == "reset":
				Notifier.ln.cancel_all()
				GameState.reset_game()
				UI.get_tree().reload_current_scene.call_deferred()
			else:
				_developer())
