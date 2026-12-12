extends SceneTree
## Run: godot --headless --path . --script res://tests/test_barn_enter.gd -- --profile=barn_enter
## Ahır: kapıdan içeri yürünür, yan duvardan geçilmez, içeride pano var, çatı içerideyken gizlenir,
## seviyeyle bölme sayısı artar; hayvan modelleri bütün (bacak/baş/kuyruk gövdeye gömülü, az mesh).

const AnimalData := preload("res://scripts/features/animals/animal_data.gd")
const AnimalModel := preload("res://scripts/features/animals/animal_model.gd")

var gs: Node
var failed := false
var main: Node


func _init() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


## Oyuncu kapsülünü ahır yerel noktasından noktaya kaydırır; true = çarpmadan geçti.
func _can_walk(pl: CharacterBody3D, barn: Node3D, from_l: Vector3, to_l: Vector3) -> bool:
	var p := PhysicsTestMotionParameters3D.new()
	var a := barn.to_global(from_l)
	var b := barn.to_global(to_l)
	p.from = Transform3D(Basis.IDENTITY, a)
	p.motion = b - a
	var r := PhysicsTestMotionResult3D.new()
	var hit := PhysicsServer3D.body_test_motion(pl.get_rid(), p, r)
	return not hit


func _model_check(type: String) -> void:
	var m := AnimalModel.get_model(type)
	var body: ArrayMesh = m["body"]
	var bb := body.get_aabb().grow(0.01)
	_check(bb.has_point(m["head_pos"]), "%s: baş ekseni gövdenin içinde" % type)
	_check(bb.has_point(m["tail_pos"]), "%s: kuyruk ekseni gövdenin içinde" % type)
	var legs_ok := true
	var feet_ok := true
	var leg_aabb: AABB = (m["leg_mesh"] as ArrayMesh).get_aabb()
	for lp in m["legs"]:
		var v: Vector3 = lp
		if not bb.has_point(v):
			legs_ok = false
		if absf(v.y + leg_aabb.position.y) > 0.01:
			feet_ok = false
	_check(legs_ok, "%s: bacak üstleri gövdenin içine gömülü" % type)
	_check(feet_ok, "%s: bacaklar yere basıyor (y=0)" % type)


func _run() -> void:
	gs = root.get_node("GameState")
	gs.reset_game()
	for t in ["cow", "sheep", "chicken"]:
		_model_check(t)
	gs.set_data("current_map", "autumn")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(8)
	var an: Node = main.find_child("Animals", true, false)
	gs.add_coins(5000, "test")
	_check(an.call("build_barn"), "ahır yapıldı")
	await _frames(4)
	var barn: Node3D = an.get("barn_root").get_node("Barn")
	var pl := gs.get_player() as CharacterBody3D
	_check(pl != null, "oyuncu var")
	for t in ["chicken", "sheep", "cow"]:
		an.call("buy_animal", t)
	await _frames(3)
	for a in an.get("animals"):
		var n := (a as Node).find_children("*", "MeshInstance3D", true, false).size()
		_check(n <= 12, "%s: %d mesh (<=12)" % [a.get("type"), n])
	# kapıdan içeri
	pl.global_position = barn.to_global(Vector3(0, 0.3, 6.0))
	await _frames(3)
	_check(_can_walk(pl, barn, Vector3(0, 0.3, 6.0), Vector3(0, 0.3, 0.0)), "kapıdan içeri yürünebilir")
	_check(_can_walk(pl, barn, Vector3(0, 0.3, 0.0), Vector3(0, 0.3, -1.2)), "içeride koridor boş")
	_check(not _can_walk(pl, barn, Vector3(3.0, 0.3, 6.0), Vector3(3.0, 0.3, 0.0)), "yan duvardan geçilmez")
	_check(not _can_walk(pl, barn, Vector3(0, 0.3, -6.0), Vector3(0, 0.3, 0.0)), "arka duvardan geçilmez")
	var roof: Node3D = barn.get_node("Roof")
	_check(roof.visible and not an.call("is_player_inside"), "dışarıdayken çatı görünür")
	pl.global_position = barn.to_global(Vector3(0, 0.3, 1.0))
	an.call("_check_inside")
	_check(an.call("is_player_inside") and not roof.visible, "içerideyken çatı gizli")
	var board: Interactable = an.get("_board_ia")
	_check(board != null and board.enabled, "içeride pano etkileşimi var")
	var lp := barn.to_local(board.global_position)
	_check(absf(lp.x) < 3.5 and lp.z > -3.0 and lp.z < 3.0, "pano ahırın içinde")
	var door_ia := 0
	for ia in barn.find_children("*", "Area3D", true, false):
		if str(ia.get("prompt")) == "Ahır":
			door_ia += 1
	_check(door_ia == 0, "kapıda eski 'Ahır' etkileşimi yok")
	board.interacted.emit(pl)
	await _frames(2)
	_check(root.get_node("UI").call("is_panel_open"), "pano ahır menüsünü açar")
	root.get_node("UI").call("close_panels")
	await _frames(2)
	pl.global_position = barn.to_global(Vector3(0, 0.3, 8.0))
	an.call("_check_inside")
	_check(not an.call("is_player_inside") and roof.visible, "çıkınca çatı geri gelir")
	var prev := 0
	var inc := true
	for lv in range(1, 6):
		var n: int = AnimalModel.cell_count(lv)
		if n < prev:
			inc = false
		prev = n
	_check(inc and AnimalModel.cell_count(1) >= 3 and AnimalModel.cell_count(5) >= 6, "bölme sayısı seviyeyle artar (3..6)")
	var surf1 := AnimalModel.barn_dress_mesh(1).surface_get_array_len(0)
	var surf5 := AnimalModel.barn_dress_mesh(5).surface_get_array_len(0)
	_check(surf5 > surf1, "seviye 5 görünümü seviye 1'den daha süslü")
	_check(an.call("upgrade_barn") and an.call("barn_level") == 2, "yükseltme çalışır")
	await _frames(2)
	_check(barn.get_node("Dress").get_child_count() > 0, "iç mekan yükseltmeden sonra yeniden kuruldu")
	print("RESULT ", "FAIL" if failed else "OK")
	quit(1 if failed else 0)
