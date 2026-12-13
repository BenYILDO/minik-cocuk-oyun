extends SceneTree
## Dog test: godot --headless --path . --script res://tests/test_dog.gd   (timeline in physics frames)

var gs: Node
var frame := 0
var feat: Node
var player: Node3D
var dog: Node3D
var t0 := 0
var last := -1

func _p(s: String) -> void:
	print("[TEST] ", s)

func _process(_d: float) -> bool:
	frame += 1
	if frame == 1:
		gs = root.get_node("GameState")
		gs.reset_game()
		gs.add_coins(2000, "test")
		root.add_child(load("res://scenes/main.tscn").instantiate())
		return false
	if frame < 5:
		return false
	if frame == 5:
		t0 = Engine.get_physics_frames()
		feat = get_first_node_in_group("dog_feature")
		player = gs.get_player()
		_p("feature=%s player=%s" % [feat != null, player != null])
		_p("buy puppy %s" % feat.buy_item("puppy"))
		_p("buy kennel1 %s, 2 %s, 3 %s, 4(expect false) %s" % [feat.buy_item("kennel"), feat.buy_item("kennel"), feat.buy_item("kennel"), feat.buy_item("kennel")])
		_p("buy food %s ball %s" % [feat.buy_item("food"), feat.buy_item("ball")])
		feat.set_dog_name("Boncuk")
		feat.set_dog_color("brown")
		dog = feat.dog
		_p("dog=%s coins=%d food=%d level=%d" % [dog != null, gs.coins, gs.get_count("dog_food"), gs.get_level("doghouse_level")])
		feat.fill_bowl("food")
		feat.fill_bowl("water")
		feat.d.hunger = 60.0
		feat.pet()
		feat._on_menu_select("feed")
		feat._on_menu_select("water")
		_p("data=%s" % str(gs.get_data("dog")))
		_p("default state=%s (pet/roam expected, never follow)" % dog.get_state_name())
		return false
	var t := Engine.get_physics_frames() - t0   # physics frames
	if t == last:
		return false
	last = t
	if t == 300:
		_p("call -> %s state=%s called=%s" % [feat.call_dog(), dog.get_state_name(), dog.is_called()])
	elif t == 900:
		_p("after call window state=%s called=%s dist=%.1f" % [dog.get_state_name(), dog.is_called(), dog.global_position.distance_to(player.global_position)])
	elif t > 120 and t < 900 and t % 60 == 0:
		player.global_position += Vector3(3.0, 0, 0)   # walk away ~3 m/s
		_p("t=%ds dist=%.1f state=%s" % [t / 60, dog.global_position.distance_to(player.global_position), dog.get_state_name()])
	elif t == 1000:
		player.teleport(Vector3(72, player.global_position.y + 1.0, 14))
	elif t == 1020:
		_p("after teleport dist=%.1f" % dog.global_position.distance_to(player.global_position))
		feat.debug_tick(600)
		_p("hunger after decay=%.0f thirst=%.0f" % [feat.d.hunger, feat.d.thirst])
		dog.start_sleep()
	elif t > 1020 and t < 2400 and t % 120 == 0:
		_p("t=%ds state=%s pos=%s inside=%s" % [t / 60, dog.get_state_name(), str(dog.global_position), feat.is_inside_kennel(dog.global_position)])
	elif t == 2500:
		_p("trick sit (bond lvl %d)" % feat.bond_level())
		feat.d.bond_xp = 600
		feat.do_trick("dance")
	elif t > 2500 and t < 3100 and t % 120 == 0:
		_p("t=%ds state=%s" % [t / 60, dog.get_state_name()])
	elif t == 3100:
		player.teleport(Vector3(74, player.global_position.y, 28))
		feat.throw_ball()
	elif t > 3100 and t < 4200 and t % 120 == 0:
		_p("t=%ds state=%s dist=%.1f" % [t / 60, dog.get_state_name(), dog.global_position.distance_to(player.global_position)])
	elif t > 4200:
		_p("final data=%s bond=%d" % [str(gs.get_data("dog")), feat.bond_level()])
		quit()
	return false
