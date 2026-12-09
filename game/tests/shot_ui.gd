extends SceneTree
## Not headless: godot --path . --resolution 1280x720 --script res://tests/shot_ui.gd -- <out_dir> [prefix]

var out_dir := "user://shots_ui"
var prefix := ""
var gs: Node
var ui: Node
var main: Node
var step := 0
var wait := 0
var jobs: Array = []


func _initialize() -> void:
	_setup.call_deferred()


func _setup() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		prefix = args[1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	gs = root.get_node("GameState")
	ui = root.get_node("UI")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	jobs = [
		["reset", 40, Callable(self, "_j_reset")],
		["hud_idle", 20, Callable(self, "_j_idle")],
		["hud_prompt", 20, Callable(self, "_j_prompt")],
		["hud_touch", 20, Callable(self, "_j_touch")],
		["shop_seed", 30, Callable(self, "_j_seed")],
		["shop_market", 30, Callable(self, "_j_market")],
		["shop_dog", 30, Callable(self, "_j_dog")],
		["shop_car", 30, Callable(self, "_j_car")],
		["shop_house", 30, Callable(self, "_j_house")],
		["shop_house2", 30, Callable(self, "_j_house2")],
		["shop_car2", 30, Callable(self, "_j_car2")],
		["shop_misc", 30, Callable(self, "_j_misc")],
		["shop_mixed", 30, Callable(self, "_j_mixed")],
		["inventory", 30, Callable(self, "_j_inventory")],
		["daily", 30, Callable(self, "_j_daily")],
		["quests", 30, Callable(self, "_j_quests")],
		["dialog", 30, Callable(self, "_j_dialog")],
		["celebrate", 55, Callable(self, "_j_celebrate")],
		["toast", 30, Callable(self, "_j_toast")],
		["buy_fx", 14, Callable(self, "_j_buy_fx")],
	]


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(out_dir.path_join(prefix + name + ".png"))
	print("SHOT ", prefix + name)


func _find(group: String) -> Node:
	return get_first_node_in_group(group)


func _j_reset() -> void:
	gs.reset_game()
	gs.add_coins(480, "test")
	gs.add_item("seed_carrot", 3)
	gs.add_item("seed_tomato", 2)
	gs.add_item("crop_carrot", 4)
	gs.add_item("crop_tomato", 2)
	gs.add_item("crop_pumpkin", 1)
	gs.add_item("dog_food", 2)
	gs.add_item("toy_ball", 1)


func _j_idle() -> void:
	ui.close_panels()


func _j_prompt() -> void:
	ui.close_panels()
	gs.set_interaction_prompt("Sula")


func _j_touch() -> void:
	ui.close_panels()
	var tc := root.find_child("TouchControls", true, false)
	if tc != null:
		tc.visible = true
	gs.set_interaction_prompt("Hasat et")


func _j_seed() -> void:
	gs.set_interaction_prompt("")
	var tc := root.find_child("TouchControls", true, false)
	if tc != null:
		tc.visible = false
	_find("farm").call("open_seed_shop")


func _j_market() -> void:
	_find("farm").call("open_market")


func _j_dog() -> void:
	_find("dog_feature").call("open_shop")


func _j_car() -> void:
	_find("car_feature").call("_on_dealer_interacted", null)


func _j_house() -> void:
	_find("house").call("_open_shop")


func _j_house2() -> void:
	gs.set_level("house_level", 2)
	_find("house").call("_open_shop")


func _j_car2() -> void:
	gs.set_level("car_level", 2)
	_find("car_feature").call("_on_dealer_interacted", null)


func _j_misc() -> void:
	ui.open_shop("Mia", [
		{"id": "info", "name": "Mia - Sadakat 3", "desc": "40 puan.", "price": 0, "color": Color(1, 0.5, 0.65), "disabled": true, "badge": "♥♥♥♡♡"},
		{"id": "pet", "name": "Sev", "desc": "Okşama.", "price": 0, "button": "Sev", "color": Color(1, 0.6, 0.7)},
		{"id": "feed", "name": "Mama ver", "desc": "2 mama.", "price": 0, "button": "Ver", "color": Color(0.85, 0.55, 0.25)},
		{"id": "water", "name": "Su ver", "desc": "Bedava", "price": 0, "button": "Ver", "color": Color(0.35, 0.65, 1)},
		{"id": "ball", "name": "Top at", "desc": "Top gerekli.", "price": 0, "button": "At", "color": Color(0.95, 0.3, 0.25), "disabled": true},
		{"id": "trick_sit", "name": "Otur", "desc": "Sadakat 2. seviyede açılır.", "price": 0, "button": "Yap", "color": Color(0.6, 0.5, 1), "disabled": true, "badge": "Kilitli"},
		{"id": "none", "name": "Tohumun yok", "desc": "Tohum Dükkanı'ndan al!", "price": 0, "color": Color(0.7, 0.7, 0.7), "disabled": true, "button": "Ek"},
		{"id": "x", "name": "Pahalı", "desc": "Yetmiyor", "price": 9999, "color": Color(0.7, 0.4, 0.9), "disabled": true, "icon": "star"},
	], func(_id): pass)


func _j_mixed() -> void:
	ui.open_shop("Tohum Dükkanı", [
		{"id": "a", "name": "Mısır tohumu", "desc": "Hızlı büyür.", "price": 15, "color": Color(0.98, 0.85, 0.2), "icon": "corn"},
		{"id": "b", "name": "Domates tohumu x5", "desc": "5 tane birden, daha ucuz ve çok uzun bir açıklama metni burada.", "price": 45, "color": Color(0.9, 0.22, 0.2), "icon": "tomato", "badge": "5"},
		{"id": "c", "name": "Çok Uzun Bir Balkabağı Tohumu Paketi Büyük", "desc": "", "price": 40, "color": Color(0.95, 0.5, 0.1), "icon": "pumpkin"},
		{"id": "d", "name": "Çilek", "desc": "Tatlı.", "price": 25, "color": Color(0.95, 0.25, 0.4), "icon": "strawberry", "badge": "3"},
		{"id": "e", "name": "Karpuz", "desc": "Sonbahar haritasında.", "price": 9999, "color": Color(0.25, 0.7, 0.35), "icon": "watermelon", "disabled": true},
		{"id": "f", "name": "Havuç", "desc": "En kolay.", "price": 5, "color": Color(1, 0.55, 0.1), "icon": "carrot"},
	], func(_id): pass)


func _j_inventory() -> void:
	ui.close_panels()
	root.find_child("HUD", true, false).call("_open_inventory")


func _j_daily() -> void:
	root.find_child("Quests", true, false).call("open_daily_panel")


func _j_quests() -> void:
	root.find_child("Quests", true, false).call("open_quests_panel")


func _j_dialog() -> void:
	ui.close_panels()
	ui.open_dialog("Yeni parsel", "60 altına bu parseli açalım mı?",
		[{"id": "yes", "text": "Aç (60)"}, {"id": "no", "text": "Vazgeç"}], func(_id): pass)


func _j_celebrate() -> void:
	ui.close_panels()
	ui.celebrate("Görev Tamamlandı!", "Minik Çiftçi  (+15 altın)")


func _j_toast() -> void:
	ui.toast("+12 altın", Color(1, 0.9, 0.3))
	ui.toast("Havuç tohumu x5", Color(0.7, 1, 0.7))
	ui.toast("Yetersiz altın!", Color(1, 0.5, 0.4))
	ui.toast_icon("dog", "Yavru köpeğin geldi!", Color(1, 0.9, 0.5))


func _j_buy_fx() -> void:
	ui.close_panels()
	_find("farm").call("open_seed_shop")
	gs.add_coins(-20, "test")
	ui.sparkle(Vector2(300, 300), 8)
	ui.fly_coins(Vector2(640, 360), Vector2(1000, 60), 6)


func _process(_d: float) -> bool:
	if main == null or jobs.is_empty():
		return false
	if wait > 0:
		wait -= 1
		return false
	if step >= jobs.size() * 2:
		quit(0)
		return true
	var job: Array = jobs[step / 2]
	if step % 2 == 0:
		(job[2] as Callable).call()
		wait = int(job[1])
	else:
		if job[0] != "reset":
			_shot(str(job[0]))
	step += 1
	return false
