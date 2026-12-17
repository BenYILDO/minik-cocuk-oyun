extends CanvasLayer
## Autoload "UI": toasts, shop / dialog / custom modal panels and celebration banners.
## Public API is fixed by docs/CONTRACT.md. Extra helpers (make_button, make_card, make_icon,
## make_tile, make_chip, open_custom ...) are used by the HUD and quest panels.
## Shop item dicts may carry optional keys: icon (icon name), icon_badge, icon_badge_text,
## button_icon, locked:bool.

const Icons := preload("res://scripts/core/icons.gd")
const DragScrollScript := preload("res://scripts/ui/drag_scroll.gd")
const Layout := preload("res://scripts/core/layout.gd")

signal panel_opened
signal panel_closed
## Central input gate: true while anything owns the screen (a modal panel or a full-screen overlay such
## as sleep / piano / fishing / transition / loading). Touch controls hide, the player stays frozen.
signal blocking_changed(blocked: bool)

const FONT_SIZE := 24
const COL_PANEL := Color(0.99, 0.96, 0.88)
const COL_INK := Color(0.2, 0.17, 0.3)
const COL_MUTED := Color(0.45, 0.42, 0.5)
const COL_GREEN := Color(0.2, 0.72, 0.36)
const COL_BLUE := Color(0.22, 0.54, 0.95)
const COL_RED := Color(0.92, 0.32, 0.32)
const COL_ORANGE := Color(1.0, 0.6, 0.15)
const COL_GOLD := Color(1.0, 0.8, 0.15)
const COL_PURPLE := Color(0.62, 0.42, 0.95)
const COL_NIGHT := Color(0.15, 0.12, 0.28)
const MAX_TOASTS := Layout.UI_MAX_TOASTS
const TOAST_TOP := Layout.UI_TOAST_TOP   # top-centre strip between the HUD clusters (+ safe-area top)
const TOAST_MIN_SEC := 3.5
const TOAST_MAX_SEC := 5.5

signal safe_area_changed

## Safe-area insets in canvas (viewport) pixels: x=left, y=top, z=right, w=bottom.
var safe_insets: Vector4 = Vector4.ZERO
## Ids of everything that currently blocks gameplay input, oldest first. "panel" = the UI modal panel;
## overlays register with push_overlay(id, node) (sleep, piano, fishing, transition, loading ...).
var modal_stack: Array[String] = []
var _overlay_nodes: Dictionary = {}     # id -> Node (auto-pop when it leaves the tree)
var _overlay_closers: Dictionary = {}   # id -> Callable (close_panels / back button can close it)
## Screen rects of the HUD clusters (canvas px), published by hud.gd: messages are placed around them.
var hud_left_rect: Rect2 = Rect2(0, 0, Layout.UI_HUD_LEFT_W, Layout.UI_HUD_LEFT_H)
var hud_right_rect: Rect2 = Rect2(-1, 0, Layout.UI_HUD_RIGHT_W, Layout.UI_HUD_RIGHT_H)   # x<0 = unknown
signal hud_rects_changed
var _safe_poll: float = 0.0
var _toast_by_key: Dictionary = {}

var _root: Control
var _toasts: VBoxContainer
var _theme: Theme
var _modal: Control = null
var _modal_kind: String = ""
var _panel: PanelContainer = null
var _scroll: ScrollContainer = null
var _grid: GridContainer = null
var _on_select: Callable = Callable()
var _fx: Control = null
var _fx_layer: Control = null
var _shop_title: String = ""
var _hdr_coin_chip: Control = null
var _hdr_coin_label: Label = null
var _last_coins: int = 0
var _last_press_pos: Vector2 = Vector2(-1, -1)
var _last_press_ms: int = -100000
var _lay: Dictionary = {}


func _ready() -> void:
	layer = 10
	get_tree().set_quit_on_go_back(false)   # back button handled in _notification
	process_mode = Node.PROCESS_MODE_ALWAYS
	_theme = Theme.new()
	_theme.default_font_size = FONT_SIZE
	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = _theme
	add_child(_root)

	_toasts = VBoxContainer.new()
	_toasts.name = "Toasts"
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.anchor_left = 0.0
	_toasts.anchor_right = 1.0
	_toasts.offset_top = TOAST_TOP
	_toasts.add_theme_constant_override("separation", 8)
	_root.add_child(_toasts)

	get_tree().root.size_changed.connect(refresh_safe_area)
	get_tree().root.size_changed.connect(_layout_toasts)
	refresh_safe_area()

	_fx_layer = Control.new()
	_fx_layer.name = "FxLayer"
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fx_layer)
	_fx_layer.z_index = 50

	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		_last_coins = int(gs.get("coins"))
		gs.connect("coins_changed", _on_coins_changed)


## Android back button: closes the open panel / closable overlay (the game only quits when nothing is open).
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _modal != null:
			_close_modal()
		elif is_blocking():
			_close_top_overlay()
		elif OS.has_feature("android"):
			get_tree().quit()


# ================================================================ input gate (modal stack)
## Registers a full-screen overlay that owns the input (touch controls hide, player freezes).
## With `node` the entry pops itself when the node leaves the tree (queue_free can never leave a stale lock).
## `closer` (optional) lets close_panels() / the Android back button close it.
func push_overlay(id: String, node: Node = null, closer: Callable = Callable()) -> void:
	if id == "":
		return
	var was := is_blocking()
	if not modal_stack.has(id):
		modal_stack.append(id)
	if closer.is_valid():
		_overlay_closers[id] = closer
	if node != null and is_instance_valid(node) and _overlay_nodes.get(id) != node:
		_overlay_nodes[id] = node
		# one handler per node (it pops every id that node owns)
		var cb := _on_overlay_node_exit.bind(node)
		if not node.tree_exiting.is_connected(cb):
			node.tree_exiting.connect(cb)
	_after_stack_change(was)


func pop_overlay(id: String) -> void:
	if not modal_stack.has(id):
		return
	var was := is_blocking()
	modal_stack.erase(id)
	_overlay_nodes.erase(id)
	_overlay_closers.erase(id)
	_after_stack_change(was)


func has_overlay(id: String) -> bool:
	return modal_stack.has(id)


## True while a modal panel or any overlay owns the screen (gameplay input must wait).
func is_blocking() -> bool:
	return not modal_stack.is_empty()


func _on_overlay_node_exit(node: Node) -> void:
	for id in _overlay_nodes.keys():
		if _overlay_nodes[id] == node:
			pop_overlay(id)
	if is_instance_valid(node):
		var cb := _on_overlay_node_exit.bind(node)
		if node.tree_exiting.is_connected(cb):
			node.tree_exiting.disconnect(cb)


func _after_stack_change(was: bool) -> void:
	var now := is_blocking()
	_layout_toasts()
	if now != was:
		blocking_changed.emit(now)


func _close_top_overlay() -> void:
	for i in range(modal_stack.size() - 1, -1, -1):
		var id := modal_stack[i]
		if _overlay_closers.has(id):
			var c: Callable = _overlay_closers[id]
			if c.is_valid():
				c.call()
			pop_overlay(id)
			return


func _input(event: InputEvent) -> void:
	if _modal != null and event.is_action_pressed("cancel_ui"):
		_close_modal()
		get_viewport().set_input_as_handled()


# ================================================================ style helpers
func make_style(col: Color, radius: int = 18, border: Color = Color(0, 0, 0, 0), border_w: int = 0,
		mx: int = 14, my: int = 10, shadow: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.content_margin_left = mx
	sb.content_margin_right = mx
	sb.content_margin_top = my
	sb.content_margin_bottom = my
	if shadow > 0:
		sb.shadow_size = shadow
		sb.shadow_color = Color(0.15, 0.1, 0.05, 0.22)
		sb.shadow_offset = Vector2(0, maxi(2, shadow / 2))
	sb.anti_aliasing = true
	return sb


func _btn_style(col: Color, border: Color, pressed: bool = false) -> StyleBoxFlat:
	var sb := make_style(col, 22, border, 3, 16, 8, 0 if pressed else 6)
	sb.border_width_bottom = 3 if pressed else 7
	sb.content_margin_bottom = 8 if pressed else 8
	return sb


## Big rounded colored button (touch friendly, no keyboard focus so Space/E never trigger it).
## icon_name (optional): icon image shown left of the text (or alone if text is empty).
func make_button(text: String, col: Color = COL_GREEN, min_size: Vector2 = Vector2(140, 68),
		font_size: int = 26, icon_name: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.85))
	b.add_theme_color_override("font_outline_color", col.darkened(0.45))
	b.add_theme_constant_override("outline_size", 4)
	b.add_theme_stylebox_override("normal", _btn_style(col, col.darkened(0.3)))
	b.add_theme_stylebox_override("hover", _btn_style(col.lightened(0.1), col.darkened(0.3)))
	b.add_theme_stylebox_override("pressed", _btn_style(col.darkened(0.12), col.darkened(0.45), true))
	b.add_theme_stylebox_override("disabled", _btn_style(Color(0.7, 0.69, 0.74), Color(0.55, 0.54, 0.6)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if icon_name != "":
		set_button_icon(b, icon_name, min_size.y)
	b.button_down.connect(func() -> void: _note_press(b))
	return b


func set_button_icon(b: Button, icon_name: String, h: float = 68.0) -> void:
	var t := Icons.tex(icon_name)
	if t == null:
		return
	var isz := clampf(h * 0.72, 28.0, 84.0)
	if b.text == "":
		b.icon = t
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", int(isz))
		b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.8))
		return
	# icon + text side by side, centered inside the button
	var txt := b.text
	b.set_meta("label", txt)
	b.tooltip_text = txt
	b.text = ""
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.offset_bottom = -4.0
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	hb.add_child(make_icon(icon_name, isz * 0.9))
	var l := make_label(txt, int(b.get_theme_font_size("font_size", "Button")), Color.WHITE, true)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.35))
	l.add_theme_constant_override("outline_size", 4)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(l)
	cc.add_child(hb)
	b.add_child(cc)


func _note_press(c: Control) -> void:
	if c == null or not is_instance_valid(c):
		return
	_last_press_pos = c.global_position + c.size * 0.5
	_last_press_ms = Time.get_ticks_msec()
	Sfx.play("ui_click")
	bounce(c)


## Quick squash-and-pop animation (call on tap).
func bounce(c: Control, amount: float = 0.12) -> void:
	if c == null or not c.is_inside_tree():
		return
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector2.ONE * (1.0 - amount), 0.06)
	tw.tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Endless gentle pulse (e.g. "claim me" tiles).
func pulse(c: Control, amount: float = 0.06, period: float = 0.8) -> void:
	if c == null:
		return
	c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
	var tw := c.create_tween()
	tw.set_loops()
	tw.tween_property(c, "scale", Vector2.ONE * (1.0 + amount), period * 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale", Vector2.ONE, period * 0.5).set_trans(Tween.TRANS_SINE)


## Rounded card container (white card, soft shadow).
func make_card(col: Color = Color(1, 1, 1), border: Color = Color(0.9, 0.85, 0.75)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", make_style(col, 22, border, 3, 14, 12, 8))
	return p


func make_label(text: String, size: int = FONT_SIZE, col: Color = COL_INK, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_color_override("font_outline_color", col)
		l.add_theme_constant_override("outline_size", 2)
	return l


## Square icon (image) with optional small badge icon / text in the bottom-right corner.
func make_icon(icon_name: String, s: float = 48.0, badge_icon: String = "", badge_text: String = "") -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t := Icons.tex(icon_name)
	if t != null:
		var tr := TextureRect.new()
		tr.texture = t
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.add_child(tr)
	if badge_icon != "" and Icons.tex(badge_icon) != null:
		var bt := TextureRect.new()
		bt.texture = Icons.tex(badge_icon)
		bt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bt.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		bt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bt.anchor_left = 0.55
		bt.anchor_top = 0.55
		bt.anchor_right = 1.08
		bt.anchor_bottom = 1.08
		c.add_child(bt)
	if badge_text != "":
		var pc := PanelContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_theme_stylebox_override("panel", make_style(COL_ORANGE, 14, Color.WHITE, 2, 8, 0))
		pc.add_child(make_label(badge_text, maxi(14, int(s * 0.26)), Color.WHITE, true))
		pc.anchor_left = 1.0
		pc.anchor_right = 1.0
		pc.anchor_top = 1.0
		pc.anchor_bottom = 1.0
		pc.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
		c.add_child(pc)
	return c


## Soft colored rounded tile holding an icon (the "picture" of an item).
func make_tile(icon_name: String, s: float = 96.0, col: Color = Color(0.7, 0.85, 1.0), badge_icon: String = "",
		badge_text: String = "") -> PanelContainer:
	var tile := PanelContainer.new()
	var soft := col.lerp(Color.WHITE, 0.62)
	tile.add_theme_stylebox_override("panel", make_style(soft, int(s * 0.24), col.lerp(Color.WHITE, 0.2), 3, 0, 0))
	tile.custom_minimum_size = Vector2(s, s)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pad := int(s * 0.1)
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(k, pad)
	m.add_child(make_icon(icon_name, s - pad * 2.0, badge_icon, badge_text))
	tile.add_child(m)
	return tile


## Pill with an icon and a (bold) number / short text.
func make_chip(icon_name: String, text: String, col: Color = COL_NIGHT, font_size: int = 22,
		icon_size: float = 30.0, text_col: Color = Color.WHITE) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override("panel", make_style(col, 22, col.darkened(0.2), 2, 10, 3))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)
	chip.add_child(h)
	if icon_name != "":
		h.add_child(make_icon(icon_name, icon_size))
	if text != "":
		var l := make_label(text, font_size, text_col, true)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
	return chip


## Coin icon followed by an amount, e.g. price rows and rewards.
func make_price(amount: int, font_size: int = 32, col: Color = COL_INK, icon_size: float = 40.0) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)
	h.add_child(make_icon("coin", icon_size))
	var l := make_label(str(amount), font_size, col, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return h


func make_coin_icon(s: float = 28.0) -> Control:
	return make_icon("coin", s)


func make_star_icon(s: float = 28.0, _col: Color = COL_GOLD) -> Control:
	return make_icon("star", s)


func make_progress_bar(value: float, max_value: float, col: Color = COL_GREEN, h: float = 20.0) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = maxf(max_value, 1.0)
	pb.value = clampf(value, 0.0, pb.max_value)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(80, h)
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.add_theme_stylebox_override("background", make_style(Color(0.88, 0.85, 0.78), int(h / 2), Color(0.75, 0.7, 0.6), 2, 0, 0))
	pb.add_theme_stylebox_override("fill", make_style(col, int(h / 2), col.darkened(0.2), 2, 0, 0))
	return pb


# ================================================================ toast
## Short floating message (e.g. "+12 altın", "Yetersiz altın!"). Icon is picked from the text.
func toast(text: String, color: Color = Color.WHITE) -> void:
	toast_icon(Icons.resolve_toast(text), text, color)


## Toast with an explicit icon name ("" = none). A new toast with the same icon replaces the
## older one (no stacking); it lasts 3.5-5.5 s depending on text length and a tap dismisses it.
func toast_icon(icon_name: String, text: String, color: Color = Color.WHITE) -> void:
	if _toasts == null:
		print("[toast] ", text)
		return
	var hp := get_node_or_null("/root/Haptics")
	if hp != null:
		hp.for_toast(text)
	var key := icon_name if icon_name != "" else "plain"
	if _toast_by_key.has(key):
		var oldp = _toast_by_key[key]
		if is_instance_valid(oldp):
			_kill_toast(oldp)
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_STOP
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END if _modal == null else Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", make_style(Color(0.13, 0.1, 0.25, 0.92), 34, color.darkened(0.1), 3, 18, 6, 8))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	pill.add_child(h)
	if icon_name != "":
		h.add_child(make_icon(icon_name, 46))
	var l := make_label(text, 26, color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var max_w := maxf(toast_strip().size.x - (92.0 if icon_name != "" else 40.0), 180.0)
	l.custom_minimum_size.x = minf(float(text.length()) * 14.0, max_w)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	h.add_child(l)
	pill.modulate.a = 0.0
	pill.scale = Vector2(0.7, 0.7)
	pill.set_meta("key", key)
	_toast_by_key[key] = pill
	pill.gui_input.connect(func(ev: InputEvent) -> void:
		if _is_tap(ev):
			pill.accept_event()
			_kill_toast(pill))
	_toasts.add_child(pill)
	while _toasts.get_child_count() > MAX_TOASTS:
		_kill_toast(_toasts.get_child(0) as Control)
	pill.resized.connect(func() -> void: pill.pivot_offset = pill.size * 0.5)
	var hold := clampf(TOAST_MIN_SEC + maxf(0.0, text.length() - 24.0) * 0.04, TOAST_MIN_SEC, TOAST_MAX_SEC)
	pill.set_meta("hold", hold)
	var tw := pill.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pill, "modulate:a", 1.0, 0.18)
	if _modal == null:
		_slide_toast.call_deferred(pill)
	tw.tween_property(pill, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(hold)
	tw.chain().tween_property(pill, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(func() -> void: _kill_toast(pill))


func _is_tap(ev: InputEvent) -> bool:
	if ev is InputEventMouseButton:
		return (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	return ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed


func _kill_toast(pill: Control) -> void:
	if pill == null or not is_instance_valid(pill) or pill.is_queued_for_deletion():
		return
	var key = pill.get_meta("key", "")
	if _toast_by_key.get(key) == pill:
		_toast_by_key.erase(key)
	if pill.get_parent() != null:
		pill.get_parent().remove_child(pill)
	pill.queue_free()


## Number of toasts currently on screen.
func toast_count() -> int:
	return _toasts.get_child_count() if _toasts != null else 0


## True when a screen position is on a toast / message card (touch controls must ignore it).
func blocks_touch(pos: Vector2) -> bool:
	var nt := get_node_or_null("/root/Notifier")
	if nt != null and nt.has_method("blocks_touch") and nt.blocks_touch(pos):
		return true
	if _toasts == null:
		return false
	for c in _toasts.get_children():
		if c is Control and (c as Control).get_global_rect().has_point(pos):
			return true
	return false


# ================================================================ safe area
## Reads MINIK_SAFE_INSET="left,top,right,bottom" (canvas px) or the OS display cutout/safe area.
func _compute_safe_insets() -> Vector4:
	var env := OS.get_environment("MINIK_SAFE_INSET")
	var vp := get_tree().root.get_visible_rect().size
	if env != "":
		var p := env.split(",")
		if p.size() == 4:
			return Vector4(float(p[0]), float(p[1]), float(p[2]), float(p[3]))
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var scr := Vector2(DisplayServer.screen_get_size())
	var win := Vector2(DisplayServer.window_get_size())
	var r := Rect2(DisplayServer.get_display_safe_area())
	if scr.x <= 0.0 or win.x <= 0.0 or r.size.x <= 0.0:
		return Vector4.ZERO
	var k := vp.x / win.x
	var v := Vector4(r.position.x, r.position.y, scr.x - r.end.x, scr.y - r.end.y) * k
	var mx := vp.x * 0.2
	var my := vp.y * 0.2
	return Vector4(clampf(v.x, 0, mx), clampf(v.y, 0, my), clampf(v.z, 0, mx), clampf(v.w, 0, my))


func refresh_safe_area() -> void:
	set_safe_insets(_compute_safe_insets())


## Applies insets (also used by tests to fake a notch).
func set_safe_insets(v: Vector4) -> void:
	if v != safe_insets:
		safe_insets = v
		_apply_modal_safe()
		safe_area_changed.emit()
	_layout_toasts()


# ================================================================ message placement
## Called by the HUD whenever its top-left (coins + quest tracker) / top-right (icon buttons) clusters move.
func set_hud_rects(left: Rect2, right: Rect2) -> void:
	if left.is_equal_approx(hud_left_rect) and right.is_equal_approx(hud_right_rect):
		return
	hud_left_rect = left
	hud_right_rect = right
	_layout_toasts()
	hud_rects_changed.emit()


func _view_size() -> Vector2:
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2.ZERO
	return vs if vs.x > 10.0 else Vector2(1280, 720)


## Screen rect the toasts live in: the top-centre strip between the two HUD clusters (inside the safe area).
## When that strip is too narrow, toasts drop below the HUD rows (still above the touch buttons).
## While a modal panel is open, toasts sit on top of it (shop feedback like "Yetersiz altın!" must show).
func toast_strip() -> Rect2:
	var vs := _view_size()
	var s := safe_insets
	var m := Layout.UI_MARGIN
	if _modal != null:
		var w := minf(Layout.UI_TOAST_MAX_W, vs.x - s.x - s.z - 2.0 * m)
		return Rect2((vs.x - w) * 0.5 + (s.x - s.z) * 0.5, s.y + 6.0, w, 0.0)
	var right := vs.x - s.z - m
	var width := minf(Layout.UI_TOAST_MAX_W, minf(vs.x * 0.42, right - s.x - m))
	return Rect2(right - width, maxf(s.y, hud_right_rect.end.y) + 12.0, width, 0.0)



func _layout_toasts() -> void:
	if _toasts == null:
		return
	var r := toast_strip()
	_toasts.anchor_left = 0.0
	_toasts.anchor_right = 0.0
	_toasts.offset_left = r.position.x
	_toasts.offset_right = r.end.x
	_toasts.offset_top = r.position.y
	# toasts draw above an open modal panel (feedback must stay visible), below the FX layer
	if _toasts.get_parent() == _root and _toasts.get_index() != _root.get_child_count() - 1:
		_root.move_child(_toasts, -1)


func _apply_modal_safe() -> void:
	if _panel == null or _modal == null or _panel.get_parent() != _modal:
		return
	var vp := _root.size if _root.size.x > 10.0 else Vector2(1280, 720)
	_panel.offset_left = maxf(0.0, safe_insets.x - vp.x * 0.05)
	_panel.offset_right = -maxf(0.0, safe_insets.z - vp.x * 0.05)
	_panel.offset_top = maxf(0.0, safe_insets.y - vp.y * 0.04)
	_panel.offset_bottom = -maxf(0.0, safe_insets.w - vp.y * 0.04)


func _process(delta: float) -> void:
	# Landscape-left <-> landscape-right keeps the window size: poll the OS safe area.
	_safe_poll += delta
	if _safe_poll >= 0.5:
		_safe_poll = 0.0
		refresh_safe_area()


# ================================================================ modal frame
func _free_modal() -> void:
	if _modal != null:
		_modal.queue_free()
	_modal = null
	_panel = null
	_scroll = null
	_grid = null
	_modal_kind = ""
	_on_select = Callable()
	_hdr_coin_chip = null
	_hdr_coin_label = null


## Creates dim background + rounded panel. Returns the VBox body (title row already added).
func _begin_modal(title: String, dialog: bool, icon_name: String = "", show_coins: bool = false) -> VBoxContainer:
	var was_open := _modal != null
	if not was_open:
		Sfx.play("ui_open")
	_free_modal()
	if was_open:
		panel_closed.emit()
		# a panel_closed listener may already have opened its own panel: this newer request wins,
		# never leave two modals on screen (the stack keeps exactly one "panel" entry)
		if _modal != null:
			_free_modal()
	_modal = Control.new()
	_modal.name = "Modal"
	_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_modal)
	push_overlay("panel")   # one entry for the panel, also when it replaces another one
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.03, 0.15, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal.add_child(dim)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", make_style(COL_PANEL, 32, Color(1.0, 0.75, 0.2), 6, 22, 16, 18))
	if dialog:
		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_modal.add_child(cc)
		cc.add_child(_panel)
	else:
		_panel.anchor_left = 0.05
		_panel.anchor_right = 0.95
		_panel.anchor_top = 0.04
		_panel.anchor_bottom = 0.96
		_panel.offset_left = 0.0
		_panel.offset_right = 0.0
		_panel.offset_top = 0.0
		_panel.offset_bottom = 0.0
		_modal.add_child(_panel)

	_apply_modal_safe()
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	_panel.add_child(body)

	if not dialog:
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 12)
		body.add_child(head)
		var ic := icon_name if icon_name != "" else Icons.resolve_title(title)
		if ic != "":
			head.add_child(make_tile(ic, 68, COL_ORANGE))
		var tl := make_label(title, 38, Color(0.72, 0.36, 0.05), true)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tl.clip_text = true
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		head.add_child(tl)
		if show_coins:
			_hdr_coin_chip = make_chip("coin", "", COL_NIGHT, 34, 44)
			_hdr_coin_label = make_label(str(int(GameState.coins)), 34, Color.WHITE, true)
			_hdr_coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_hdr_coin_chip.get_child(0).add_child(_hdr_coin_label)
			head.add_child(_hdr_coin_chip)
		var x := make_button("X", COL_RED, Vector2(72, 72), 36)
		x.pressed.connect(_close_modal)
		head.add_child(x)

	_panel.modulate.a = 0.0
	_panel.scale = Vector2(0.92, 0.92)
	_panel.resized.connect(func() -> void:
		if _panel != null:
			_panel.pivot_offset = _panel.size * 0.5)
	var tw := _panel.create_tween()
	tw.set_parallel(true)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.15)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return body


func _make_scroll(body: VBoxContainer) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(sc)
	enable_drag_scroll(sc)
	return sc


## Makes a ScrollContainer scroll by dragging (mouse or finger), even when the drag starts on a Button/Slider.
## Every panel scroll built by the game goes through _make_scroll(), which calls this.
func enable_drag_scroll(sc: ScrollContainer) -> void:
	if sc.find_child("DragScroll", false, false) != null:
		return
	var ds: Node = DragScrollScript.new()
	ds.name = "DragScroll"
	sc.add_child(ds)


## Closes the modal panel and every closable overlay (piano, fishing ...). Non-closable overlays
## (sleep, transition, loading) finish on their own.
func close_panels() -> void:
	for id in modal_stack.duplicate():
		if id != "panel" and _overlay_closers.has(id):
			var c: Callable = _overlay_closers[id]
			if c.is_valid():
				c.call()
			pop_overlay(id)
	_close_modal()


## Closes only the modal panel (X button, dialog choice, Esc, back button): an overlay under it stays.
func _close_modal() -> void:
	if _modal == null:
		pop_overlay("panel")
		return
	Sfx.play("ui_close")
	_free_modal()
	pop_overlay("panel")   # before the signal: a listener may open the next panel right away
	panel_closed.emit()


func is_panel_open() -> bool:
	return _modal != null


# ================================================================ shop
## Shop / list panel. items: Array of Dictionary
##   {id, name, desc, price:int, color:Color, button:String (opt), disabled:bool (opt), badge:String (opt),
##    icon:String (opt icon name), icon_badge, icon_badge_text, button_icon, locked:bool (opt)}
## on_select(id) is called when an item's button is tapped; the panel stays open.
func open_shop(title: String, items: Array, on_select: Callable) -> void:
	var hdr_icon := ""
	for it in items:
		if (it as Dictionary).has("header_icon"):
			hdr_icon = str(it["header_icon"])
			break
	if hdr_icon == "" and Icons.resolve_title(title) == "":
		hdr_icon = "shop"
	var body := _begin_modal(title, false, hdr_icon, true)
	_modal_kind = "shop"
	_shop_title = title
	_on_select = on_select
	_scroll = _make_scroll(body)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	_grid.columns = 2
	_scroll.add_child(_grid)
	_scroll.resized.connect(_update_columns)
	_fill_grid(items)
	panel_opened.emit()


func _update_columns() -> void:
	if _grid != null and _scroll != null:
		_grid.columns = clampi(int(_scroll.size.x / 340.0), 1, 3)


func refresh_panel(items: Array) -> void:
	if _modal_kind != "shop" or _grid == null:
		return
	var keep := _scroll.scroll_vertical
	_fill_grid(items)
	_scroll.set_deferred("scroll_vertical", keep)


func _fill_grid(items: Array) -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	# Reserved slots: every card of one panel gets the same content layout (price row, name,
	# desc, chip row) so the buttons line up at the bottom of equally tall cards.
	_lay = {"price": false, "chip": false, "desc": false}
	for it in items:
		var d := it as Dictionary
		if int(d.get("price", 0)) > 0:
			_lay["price"] = true
		if str(d.get("desc", "")) != "":
			_lay["desc"] = true
		var bg := str(d.get("badge", ""))
		if bg != "" and not ["Kilitli", "Tamam", "Tamamlandı"].has(bg):
			_lay["chip"] = true
	for it in items:
		_grid.add_child(_make_item_card(it as Dictionary))
	_update_columns()


func _button_look(btn_text: String, id: String, item_icon: String, it: Dictionary) -> Array:
	## returns [icon_name, short_text]
	if it.has("button_icon"):
		return [str(it["button_icon"]), btn_text]
	var l := btn_text.to_lower().strip_edges()
	if id.begins_with("trick_"):
		return ["star", btn_text]
	if l.begins_with("al"):
		return ["basket", btn_text]
	if l.begins_with("hepsini") or l.begins_with("sat"):
		return ["coin", "Hepsi" if l.begins_with("hepsini") else "Sat"]
	if l == "yap":
		return ["hammer", btn_text]
	if l.begins_with("yükselt"):
		return ["upgrade", btn_text]
	if l == "ek":
		return ["sprout", btn_text]
	if l.begins_with("tamam"):
		return ["check", "Tamam"]
	if l == "getir":
		return ["car", btn_text]
	if l == "sev":
		return ["heart", btn_text]
	if l == "ver" or l == "at":
		return [item_icon, btn_text]
	return [item_icon if item_icon != "" else "", btn_text]


func _make_item_card(it: Dictionary) -> Control:
	var col: Color = it.get("color", Color(0.5, 0.7, 1.0))
	var disabled: bool = bool(it.get("disabled", false))
	var id := str(it.get("id", ""))
	var nm := str(it.get("name", "?"))
	var badge := str(it.get("badge", ""))
	var btn_text := str(it.get("button", "Al"))
	var res := Icons.resolve_item(it, _shop_title)
	var icon_name := str(res["icon"])
	if icon_name == "":
		icon_name = "star"
	var done: bool = id.begins_with("done_") or btn_text.begins_with("Tamamland") or badge == "Tamam" or badge == "Tamamlandı"
	var price: int = int(it.get("price", 0))
	var afford := price <= 0 or GameState.can_afford(price)
	var desc_l := str(it.get("desc", "")).to_lower()
	var locked: bool = bool(it.get("locked", false)) or badge == "Kilitli" or (disabled and not done and (
			(price > 0 and afford) or desc_l.begins_with("önce") or desc_l.find("açılır") >= 0))

	var card := make_card(Color(1, 1, 1), col.lerp(Color(0.9, 0.85, 0.75), 0.45))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(row)

	# ---- picture tile
	var tile_col := Color(0.6, 0.8, 0.6) if done else col
	var tile := make_tile(icon_name, 108, tile_col, str(res["badge"]), str(res["badge_text"]))
	if locked or (disabled and not done):
		for ch in tile.get_children():
			ch.modulate = Color(1, 1, 1, 0.5)
	var tile_holder := Control.new()
	tile_holder.custom_minimum_size = tile.custom_minimum_size
	tile_holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tile_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile_holder.add_child(tile)
	if locked:
		var lk := make_icon("lock", 56)
		lk.position = Vector2(26, 26)
		tile_holder.add_child(lk)
	elif done:
		var ck := make_icon("check", 48)
		ck.position = Vector2(66, -6)
		tile_holder.add_child(ck)
	row.add_child(tile_holder)

	# ---- info (fixed slots: price / name x2 lines / desc x2 lines / chip row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	info.add_theme_constant_override("separation", 3)
	row.add_child(info)
	if bool(_lay.get("price", false)):
		var ps := Control.new()
		ps.custom_minimum_size.y = 44
		ps.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(ps)
		if price > 0 and not done:
			var pr := make_price(price, 36, COL_INK if afford else COL_RED, 42)
			pr.set_anchors_preset(Control.PRESET_FULL_RECT)
			ps.add_child(pr)
	var name_l := make_clamped_label(nm, 21, COL_INK, 2)
	info.add_child(name_l)
	if bool(_lay.get("desc", false)):
		info.add_child(make_clamped_label(str(it.get("desc", "")), 16, COL_MUTED, 2))
	if bool(_lay.get("chip", false)):
		var cs := Control.new()
		cs.custom_minimum_size.y = 36
		cs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(cs)
		var holder := VBoxContainer.new()
		holder.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cs.add_child(holder)
		_add_badge_chip(holder, badge, icon_name, str(res["badge"]), locked, done, id)

	# ---- main button (pinned to the bottom of the card)
	var look := _button_look(btn_text, id, icon_name, it)
	var bcol := COL_GREEN
	if locked:
		look = ["lock", ""]
	elif done:
		bcol = Color(0.55, 0.78, 0.58)
	elif price > 0 and not afford:
		bcol = Color(0.72, 0.7, 0.76)
	if disabled and not it.has("button") and not locked and not done:
		return card   # pure info card (no action)
	var btn := make_button(str(look[1]), bcol, Vector2(120, 72), 28, str(look[0]))
	if it.get("upgrade", false) and not locked and upgrade_video():
		btn.icon = null
		btn.text = "Altın + Reklam"
		btn.add_theme_font_size_override("font_size", 21)
		btn.set_meta("upgrade_cost", price)
	btn.disabled = disabled
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_SHRINK_END
	if done:
		btn.add_theme_stylebox_override("disabled", _btn_style(Color(0.6, 0.82, 0.62), Color(0.4, 0.62, 0.44)))
	btn.pressed.connect(func() -> void: _on_item_pressed(id, btn))
	vb.add_child(btn)
	return card


## Label that wraps to at most `lines` lines (ellipsis) and always reserves exactly that height,
## so neighbouring cards never change height with the text length.
func make_clamped_label(text: String, size: int, col: Color, lines: int = 2, bold: bool = false) -> Label:
	var l := make_label(text, size, col, bold)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = lines
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.x = 80
	l.custom_minimum_size.y = ceilf(l.get_line_height() * lines) + 2.0
	l.tooltip_text = text
	return l


func _add_badge_chip(info: VBoxContainer, badge: String, main_icon: String, badge_icon: String,
		locked: bool, done: bool, id: String = "") -> void:
	if badge == "" or locked or done:
		return
	if badge.is_valid_int():
		var ic := badge_icon if badge_icon != "" and not ["coin", "dog", "heart"].has(badge_icon) else main_icon
		if id.begins_with("x5_"):
			ic = "seed_bag"
		if ic == "":
			ic = "backpack"
		var chip := make_chip(ic, "x" + badge, Color(0.35, 0.55, 0.9), 22, 30)
		chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		info.add_child(chip)
		return
	if badge.find("♥") >= 0 or badge.find("♡") >= 0:
		var hr := HBoxContainer.new()
		hr.add_theme_constant_override("separation", 2)
		for ch in badge:
			var h := make_icon("heart", 26)
			if ch == "♡":
				h.modulate = Color(1, 1, 1, 0.3)
			hr.add_child(h)
		info.add_child(hr)
		return
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pc.add_theme_stylebox_override("panel", make_style(COL_ORANGE, 16, Color.WHITE, 2, 10, 1))
	var l := make_label(badge, 17, Color.WHITE, true)
	pc.add_child(l)
	info.add_child(pc)


func _on_item_pressed(id: String, btn: Button) -> void:
	_note_press(btn)
	if _on_select.is_valid():
		if btn.has_meta("upgrade_cost"):
			request_upgrade(int(btn.get_meta("upgrade_cost")), _on_select.bind(id))
		else:
			_on_select.call(id)


func upgrade_video() -> bool:
	var store := get_tree().get_first_node_in_group("store_feature")
	return store != null and bool(store._can_watch("upgrade"))


func upgrade_label(label: String) -> String:
	return label + " + Reklam" if upgrade_video() else label


# Features own spending and level checks. Never charge before a confirmed video.
func request_upgrade(cost: int, apply: Callable) -> void:
	if not GameState.can_afford(cost):
		toast("Yetersiz altın!")
		return
	if not upgrade_video():
		apply.call()
		return
	var store := get_tree().get_first_node_in_group("store_feature")
	store.watch_ad("upgrade", func(ok: bool) -> void:
		if ok and apply.is_valid() and GameState.can_afford(cost):
			apply.call()
		elif not ok:
			toast("İşlem iptal edildi. Altının sende kaldı."))


# ================================================================ coin / sparkle effects
func _coin_target() -> Vector2:
	if _hdr_coin_chip != null and is_instance_valid(_hdr_coin_chip) and _hdr_coin_chip.is_inside_tree():
		return _hdr_coin_chip.global_position + Vector2(30, _hdr_coin_chip.size.y * 0.5)
	var hud := get_tree().get_first_node_in_group("hud_coin_target")
	if hud is Control and (hud as Control).is_inside_tree():
		var c := hud as Control
		return c.global_position + c.size * 0.5
	return Vector2(60, 40)


func _press_origin() -> Vector2:
	if Time.get_ticks_msec() - _last_press_ms < 1500 and _last_press_pos.x >= 0.0:
		return _last_press_pos
	var vs := _root.size if _root != null else Vector2(1280, 720)
	return vs * 0.5


func _on_coins_changed(coins: int) -> void:
	var delta := coins - _last_coins
	_last_coins = coins
	var hp := get_node_or_null("/root/Haptics")
	if hp != null and delta != 0:
		hp.play("coin" if delta > 0 else "medium")
	if _hdr_coin_label != null and is_instance_valid(_hdr_coin_label):
		_hdr_coin_label.text = str(coins)
		if _hdr_coin_chip != null:
			bounce(_hdr_coin_chip, 0.1)
	if _modal == null or delta == 0:
		return
	if delta > 0:
		fly_coins(_press_origin(), _coin_target(), clampi(3 + delta / 25, 3, 10))
	else:
		sparkle(_press_origin(), 7)
		fly_coins(_coin_target(), _press_origin(), clampi(2 + (-delta) / 40, 2, 6))


## Coins fly from `from` to `to` (viewport coordinates) in an arc.
func fly_coins(from: Vector2, to: Vector2, n: int = 5, icon_name: String = "coin") -> void:
	if _fx_layer == null:
		return
	var t := Icons.tex(icon_name)
	if t == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in n:
		var c := TextureRect.new()
		c.texture = t
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		c.size = Vector2(44, 44)
		c.pivot_offset = c.size * 0.5
		var start := from + Vector2(rng.randf_range(-30, 30), rng.randf_range(-20, 20)) - c.size * 0.5
		c.position = start
		c.scale = Vector2.ZERO
		_fx_layer.add_child(c)
		var delay := i * 0.06
		var mid := start + (to - start) * 0.4 + Vector2(rng.randf_range(-90, 90), rng.randf_range(-110, -40))
		var tw := c.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(c, "scale", Vector2.ONE, 0.12)
		tw.tween_property(c, "position", mid, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "position", to - c.size * 0.5, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(c, "scale", Vector2.ONE * 0.5, 0.38)
		tw.tween_callback(c.queue_free)


## Little star burst at a point.
func sparkle(at: Vector2, n: int = 8, icon_name: String = "star") -> void:
	if _fx_layer == null:
		return
	var t := Icons.tex(icon_name)
	if t == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in n:
		var s := TextureRect.new()
		s.texture = t
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var sz := rng.randf_range(22, 38)
		s.size = Vector2(sz, sz)
		s.pivot_offset = s.size * 0.5
		s.position = at - s.size * 0.5
		_fx_layer.add_child(s)
		var a := TAU * float(i) / float(n) + rng.randf_range(-0.3, 0.3)
		var dist := rng.randf_range(60, 120)
		var tw := s.create_tween()
		tw.set_parallel(true)
		tw.tween_property(s, "position", s.position + Vector2(cos(a), sin(a)) * dist, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "rotation", rng.randf_range(-3.0, 3.0), 0.6)
		tw.tween_property(s, "modulate:a", 0.0, 0.6).set_delay(0.2)
		tw.chain().tween_callback(s.queue_free)


# ================================================================ custom content
## Generic panel with a scrollable area; `content` is any Control (VBox etc.).
func open_custom(title: String, content: Control, icon_name: String = "", show_coins: bool = false) -> void:
	var body := _begin_modal(title, false, icon_name, show_coins)
	_modal_kind = "custom"
	_scroll = _make_scroll(body)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	panel_opened.emit()


## Replace the content of an open custom panel (no open/close signals).
func update_custom(content: Control) -> void:
	if _modal_kind != "custom" or _scroll == null:
		content.queue_free()
		return
	var keep := _scroll.scroll_vertical
	for c in _scroll.get_children():
		if c is Control:      # keep the DragScroll helper node
			_scroll.remove_child(c)
			c.queue_free()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	_scroll.set_deferred("scroll_vertical", keep)


func is_custom_open() -> bool:
	return _modal_kind == "custom"


# ================================================================ dialog
## Simple modal with a message and buttons. options: Array of {id, text, icon (opt), color (opt)}
## `extra` (optional Control) is shown between the message and the buttons; `icon_name` overrides the
## icon that is otherwise guessed from the title / message.
func open_dialog(title: String, message: String, options: Array, on_select: Callable, extra: Control = null,
		icon_name: String = "") -> void:
	var body := _begin_modal(title, true)
	_modal_kind = "dialog"
	_on_select = on_select
	body.add_theme_constant_override("separation", 14)
	var ic := icon_name if icon_name != "" else Icons.resolve_title(title)
	if ic == "":
		ic = Icons.resolve_toast(message)
	var title_l := make_label(title, 34, Color(0.72, 0.36, 0.05), true)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_l.custom_minimum_size.x = 520
	if ic != "":
		var ir := CenterContainer.new()
		ir.add_child(make_tile(ic, 120, COL_ORANGE))
		body.add_child(ir)
	body.add_child(title_l)
	var msg := make_label(message, 26, COL_INK)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size.x = 520
	body.add_child(msg)
	if extra != null:
		body.add_child(extra)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 12)
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	body.add_child(row)
	var first := true
	for o in options:
		var od: Dictionary = o
		var id := str(od.get("id", ""))
		var text := str(od.get("text", "Tamam"))
		var oic := str(od.get("icon", ""))
		var negative := ["no", "cancel", "hayir", "later"].has(id.to_lower())
		if oic == "":
			if ["yes", "ok", "tamam"].has(id.to_lower()):
				oic = "check"
			elif not negative:
				oic = Icons.resolve(id, title)
				if oic == "":
					oic = Icons.resolve(text, "")
		var bcol: Color = od.get("color", COL_RED if negative else (COL_GREEN if first else COL_BLUE))
		first = false
		var b := make_button(text, bcol, Vector2(170, 76), 28, oic)
		b.pressed.connect(func() -> void: _on_dialog_pressed(id))
		row.add_child(b)
	if options.is_empty():
		var ok := make_button("Tamam", COL_GREEN, Vector2(170, 76), 28, "check")
		ok.pressed.connect(_close_modal)
		row.add_child(ok)
	panel_opened.emit()


func _on_dialog_pressed(id: String) -> void:
	var cb := _on_select
	_close_modal()
	if cb.is_valid():
		cb.call(id)


# ================================================================ celebrate
## Big celebratory banner with confetti and star particles (2.5 s). `icon_name` is optional;
## otherwise it is resolved from title/subtitle (house level -> house, car, quest -> trophy ...).
func celebrate(title: String, subtitle: String = "", icon_name: String = "") -> void:
	if _root == null:
		print("[celebrate] ", title, " ", subtitle)
		return
	Sfx.play("celebrate")
	Haptics.play("success")
	if _fx != null and is_instance_valid(_fx):
		_fx.queue_free()
	var fx := Control.new()
	fx.name = "Celebrate"
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(fx)
	_fx = fx

	var vp_size := _root.size
	if vp_size.x < 10.0:
		vp_size = Vector2(1280, 720)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var palette := [COL_RED, COL_ORANGE, COL_GOLD, COL_GREEN, COL_BLUE, Color(0.7, 0.4, 0.95), Color(1.0, 0.45, 0.75)]
	for i in 50:
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.color = palette[rng.randi() % palette.size()]
		r.size = Vector2(rng.randf_range(10, 18), rng.randf_range(14, 24))
		r.pivot_offset = r.size * 0.5
		r.position = Vector2(rng.randf() * vp_size.x, -30.0)
		fx.add_child(r)
		var dur := rng.randf_range(1.4, 2.3)
		var delay := rng.randf_range(0.0, 0.5)
		var tw := r.create_tween()
		tw.set_parallel(true)
		tw.tween_property(r, "position:y", vp_size.y + 40.0, dur).set_delay(delay).set_ease(Tween.EASE_IN)
		tw.tween_property(r, "position:x", r.position.x + rng.randf_range(-120, 120), dur).set_delay(delay)
		tw.tween_property(r, "rotation", rng.randf_range(-8.0, 8.0), dur).set_delay(delay)
	var star_tex := Icons.tex("star")
	if star_tex != null:
		for i in 18:
			var s := TextureRect.new()
			s.texture = star_tex
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var sz := rng.randf_range(28, 60)
			s.size = Vector2(sz, sz)
			s.pivot_offset = s.size * 0.5
			s.position = Vector2(rng.randf() * vp_size.x, -60.0)
			fx.add_child(s)
			var dur2 := rng.randf_range(1.6, 2.6)
			var delay2 := rng.randf_range(0.0, 0.7)
			var tw2 := s.create_tween()
			tw2.set_parallel(true)
			tw2.tween_property(s, "position:y", vp_size.y + 60.0, dur2).set_delay(delay2).set_ease(Tween.EASE_IN)
			tw2.tween_property(s, "rotation", rng.randf_range(-6.0, 6.0), dur2).set_delay(delay2)

	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.anchor_left = 0.0
	banner.anchor_right = 1.0
	banner.anchor_top = 0.14
	banner.anchor_bottom = 0.14
	banner.grow_vertical = Control.GROW_DIRECTION_END
	banner.add_theme_stylebox_override("panel", make_style(Color(1.0, 0.62, 0.12, 0.97), 0, Color(1.0, 0.9, 0.4), 6, 24, 14, 14))
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	banner.add_child(vb)
	var ic := icon_name if icon_name != "" else Icons.resolve_celebrate(title, subtitle)
	var big: Control = null
	if ic != "":
		var cc := CenterContainer.new()
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		big = make_icon(ic, 140)
		cc.add_child(big)
		vb.add_child(cc)
	var t := make_label(title, 52, Color.WHITE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_outline_color", Color(0.5, 0.2, 0.0))
	t.add_theme_constant_override("outline_size", 8)
	vb.add_child(t)
	if subtitle != "":
		var s := make_label(subtitle, 30, Color(1, 1, 0.9))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(s)
	banner.scale = Vector2(1.0, 0.0)
	banner.resized.connect(func() -> void: banner.pivot_offset = banner.size * 0.5)
	fx.add_child(banner)
	if big != null:
		big.resized.connect(func() -> void: big.pivot_offset = big.size * 0.5)
		big.scale = Vector2.ZERO
		var it := big.create_tween()
		it.tween_interval(0.25)
		it.tween_property(big, "scale", Vector2.ONE * 1.2, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		it.tween_property(big, "scale", Vector2.ONE, 0.2)
		it.set_loops(3)
	var bt := banner.create_tween()
	bt.tween_property(banner, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bt.tween_property(banner, "scale", Vector2(1.0, 1.06), 0.2).set_trans(Tween.TRANS_SINE)
	bt.tween_property(banner, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_SINE)
	bt.tween_interval(1.35)
	bt.tween_property(banner, "modulate:a", 0.0, 0.4)
	bt.tween_callback(fx.queue_free)

func _slide_toast(pill: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(pill) or not pill.is_inside_tree():
		return
	var end := _toasts.size.x - pill.size.x
	pill.create_tween().tween_property(pill, "position:x", end, 0.32).from(_toasts.size.x + 60.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
