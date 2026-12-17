extends "res://scripts/features/store/ad_backend.gd"
## Fake rewarded ad: full-screen "Test reklamı" card for 2 s, then a big "Kapat" button. No network.

const StoreData := preload("res://scripts/features/store/store_data.gd")
const DURATION := 2.0

## Tests: true = reward immediately, no screen.
var instant: bool = false
var shown: int = 0


func backend_name() -> String:
	return "fake"


func is_available() -> bool:
	return StoreData.simulated_ads_available()


func show_rewarded(_slot: String, on_done: Callable) -> void:
	shown += 1
	if instant or not is_available():
		on_done.call(is_available())
		return
	var layer := CanvasLayer.new()
	layer.layer = 90
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.06, 0.18, 0.97)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	root.add_child(box)
	var t := UI.make_label("Test reklamı", 52, Color.WHITE, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var sub := UI.make_label("Reklam", 28, UI.COL_GOLD, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var bar := UI.make_progress_bar(0.0, DURATION, UI.COL_ORANGE, 26)
	bar.custom_minimum_size = Vector2(520, 26)
	box.add_child(bar)
	var close := UI.make_button("Kapat", UI.COL_GREEN, Vector2(260, 96), 36, "check")
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.disabled = true
	close.modulate.a = 0.4
	box.add_child(close)
	var cancel := UI.make_button("Vazgeç", UI.COL_RED, Vector2(260, 70), 28)
	cancel.name = "CancelRewardedAd"
	cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(cancel)
	cancel.pressed.connect(func() -> void:
		layer.queue_free()
		on_done.call(false))
	UI.add_child(layer)
	var tw := layer.create_tween()
	tw.tween_property(bar, "value", DURATION, DURATION)
	tw.tween_callback(func() -> void:
		close.disabled = false
		close.modulate.a = 1.0)
	close.pressed.connect(func() -> void:
		layer.queue_free()
		on_done.call(true))
