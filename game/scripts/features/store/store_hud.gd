extends HBoxContainer
## HUD extras of the store: the diamond half of the single money capsule (gold | diamonds). Hidden until the first
## diamond was ever earned (after the guide). hud.gd puts this inside the coin capsule; tapping the capsule's diamond
## half opens the store (hud.gd forwards the tap to open_store()). The store (hanger) button lives in the top-right row.

const StoreData := preload("res://scripts/features/store/store_data.gd")
const StoreArt := preload("res://scripts/features/store/store_art.gd")

var _label: Label
var _gem: Control
var _shown: float = 0.0
var _tw: Tween
var _badge: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sep := ColorRect.new()
	sep.color = Color(1, 1, 1, 0.25)
	sep.custom_minimum_size = Vector2(3, 34)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sep)
	_gem = StoreArt.make("gem", 40)
	_gem.add_to_group("hud_gem_target")
	add_child(_gem)
	_label = UI.make_label(str(GameState.gems), 32, Color.WHITE, true)
	_label.custom_minimum_size.x = 44
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label)
	_shown = GameState.gems
	_badge = UI.make_label("Yeni!", 18, Color.WHITE, true)
	_badge.position = Vector2(-4, -16)
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gem.add_child(_badge)
	GameState.gems_changed.connect(_on_gems)
	GameState.game_event.connect(func(ev: String, _p: Dictionary) -> void:
		if ev == "store_seen":
			_update_badge())
	_update_visible()


func _update_visible() -> void:
	visible = StoreData.hud_unlocked()
	_update_badge()


## "Yeni!" on the diamond until the store was opened ANY way (HUD button, capsule tap, a hint, ...): store.gd emits "store_seen".
func _update_badge() -> void:
	if _badge != null:
		_badge.visible = not StoreData.store_seen()


func _on_gems(g: int) -> void:
	_update_visible()
	if _tw != null and _tw.is_valid():
		_tw.kill()
	var from := _shown
	_tw = create_tween()
	_tw.tween_method(_set_shown, from, float(g), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if float(g) > from:
		_gem.pivot_offset = _gem.custom_minimum_size * 0.5
		_gem.scale = Vector2(1.3, 1.3)
		_tw.parallel().tween_property(_gem, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_shown(v: float) -> void:
	_shown = v
	_label.text = str(roundi(v))


func open_store() -> void:
	var s := get_tree().get_first_node_in_group("store_feature")
	if s != null and s.has_method("open_panel"):
		s.call("open_panel", "dost")
