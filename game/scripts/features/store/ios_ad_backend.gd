extends RefCounted
## The Xcode demo configuration is the only build that links this provider.
var bridge: Object
var tree: SceneTree
var busy := false

func _init(native: Object, scene_tree: SceneTree) -> void:
	bridge = native
	tree = scene_tree

func is_available() -> bool:
	return not busy and bridge != null and bridge.call("hasDemoAds")

func backend_name() -> String:
	return "admob_demo"

func show_rewarded(_slot: String, done: Callable) -> void:
	if not is_available() or not bridge.call("beginReward"):
		done.call(false)
		return
	busy = true
	var blocker := CanvasLayer.new()
	blocker.layer = 90
	var bg := ColorRect.new()
	bg.color = Color(0.04,0.04,0.14,0.7)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	blocker.add_child(bg)
	var label := UI.make_label("Test reklamı yükleniyor…",26,Color.WHITE,true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(label)
	tree.root.add_child(blocker)
	var result := 0
	while result == 0:
		await tree.create_timer(0.2,true,false,true).timeout
		result = int(bridge.call("takeResult"))
	blocker.queue_free()
	busy = false
	if result == -1:
		UI.toast("Reklam yüklenemedi. Hakkın saklı.")
	if done.is_valid():
		done.call(result == 1)
