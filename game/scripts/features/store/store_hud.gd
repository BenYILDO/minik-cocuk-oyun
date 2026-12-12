extends HBoxContainer
## HUD extras of the store: diamond counter + store button, next to the coin counter. Hidden until the first diamond
## was ever earned (after the guide). hud.gd only instantiates this and adds it to the top row.

const StoreData := preload("res://scripts/features/store/store_data.gd")
const StoreArt := preload("res://scripts/features/store/store_art.gd")

var _label: Label
var _pill: PanelContainer
var _shown: float = 0.0
var _tw: Tween
var _badge: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 12)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pill = PanelContainer.new()
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.add_theme_stylebox_override("panel", UI.make_style(Color(0.15, 0.12, 0.28, 0.92), 34, Color(0.45, 0.85, 1.0), 4, 14, 4, 8))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	_pill.add_child(h)
	var gem := StoreArt.make("gem", 48)
	gem.add_to_group("hud_gem_target")
	h.add_child(gem)
	_label = UI.make_label(str(GameState.gems), 38, Color.WHITE, true)
	_label.custom_minimum_size.x = 56
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_label)
	_pill.resized.connect(func() -> void: _pill.pivot_offset = Vector2(30, _pill.size.y * 0.5))
	add_child(_pill)
	var btn := UI.make_button("", UI.COL_PURPLE, Vector2(72, 72), 24)
	btn.name = "StoreButton"
	btn.tooltip_text = "Mağaza"
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var art := StoreArt.make("hanger", 52)
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 10
	art.offset_right = -10
	art.offset_top = 8
	art.offset_bottom = -14
	btn.add_child(art)
	btn.pressed.connect(_on_pressed)
	add_child(btn)
	# one-time "Yeni!" badge until the store was opened once
	if not StoreData.store_seen():
		_badge = UI.make_label("Yeni!", 20, Color.WHITE, true)
		_badge.add_theme_stylebox_override("normal", UI.make_style(Color(0.95, 0.25, 0.3), 12, Color.WHITE, 2, 6, 0, 0))
		_badge.position = Vector2(-6, -8)
		_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(_badge)
	_shown = GameState.gems
	GameState.gems_changed.connect(_on_gems)
	_update_visible()


func _update_visible() -> void:
	visible = StoreData.hud_unlocked()


func _on_gems(g: int) -> void:
	_update_visible()
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var from := _shown
	_tw = create_tween()
	_tw.tween_method(_set_shown, from, float(g), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if float(g) > from:
		_pill.scale = Vector2(1.15, 1.15)
		_tw.parallel().tween_property(_pill, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_shown(v: float) -> void:
	_shown = v
	_label.text = str(roundi(v))


func _on_pressed() -> void:
	if _badge != null:
		_badge.queue_free()
		_badge = null
	var s := get_tree().get_first_node_in_group("store_feature")
	if s != null and s.has_method("open_panel"):
		s.call("open_panel", "dost")
