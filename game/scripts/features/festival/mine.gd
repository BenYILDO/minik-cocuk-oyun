extends Node3D
## A separate walkable interior on the winter map. Only ore timers and discoveries persist.
const WL := preload("res://scripts/world3/winter_layout.gd")
const K := preload("res://scripts/world2/w2_kit.gd")
const C := preload("res://scripts/features/festival/catalog.gd")
const Sign := preload("res://scripts/core/sign_builder.gd")
const WOOD := Color("8c5640")
const ROCK := Color("45466a")
const INK := Color("21213d")
const BRASS := Color("ffbc4e")
const DEPOSITS := [
	["iron_ore",Vector2(-5,10),120],["iron_ore",Vector2(6,8),120],
	["copper_ore",Vector2(-10,0),180],["copper_ore",Vector2(10,-3),180],
	["gold_ore",Vector2(-7,-11),300],["gold_ore",Vector2(7,-12),300]]
var hub: Node
var interior := Node3D.new()
var entrance: Node3D
var inside := false
var state: Dictionary
var veins := []
var markers := []
var chest: Node3D
var prior_env: Environment
var prior_yaw: float
var prior_pitch: float
var clock := 0.0
var swinging := false
var art := StandardMaterial3D.new()
var crystal := StandardMaterial3D.new()
var pick: Node3D
var return_pos: Vector3

func _ready() -> void:
	add_to_group("mine")
	hub = get_parent()
	state = GameState.get_data("mine",{})
	state.merge({"ready":{},"found":[],"chest_day":""})
	art.vertex_color_use_as_albedo = true
	art.roughness = 0.95
	crystal.vertex_color_use_as_albedo = true
	crystal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	entrance = portal(false)
	add_child(entrance)
	entrance.position = Vector3(WL.MINE.x,GameState.ground_y(WL.MINE.x,WL.MINE.y),WL.MINE.y)
	return_pos = entrance.position + Vector3(0,0.15,3.5)
	use(entrance,Vector3(0,1,1.7),"Kristal Madeni",enter)
	solid(entrance,Vector3(0,2,-1.3),Vector3(8,5,3.6))
	add_child(interior)
	interior.position = WL.CAVERN
	interior.hide()
	set_process(false)

func use(parent: Node3D, pos: Vector3, title: String, action: Callable) -> Interactable:
	var ia := Interactable.new()
	ia.position = pos
	ia.prompt = title
	ia.radius = 1.8
	ia.interacted.connect(func(_pl: Node) -> void: action.call())
	parent.add_child(ia)
	return ia

func solid(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.position = pos
	body.add_child(col)
	parent.add_child(body)

func portal(exit: bool) -> Node3D:
	var pieces := [K.part("box",Vector3(3.7,3.6,0.32),Vector3(0,1.7,0.46),INK)]
	for side in [-1,1]:
		for i in 3:
			var x: float = (2.42+i*0.99)*side
			pieces.append(K.part("ball",Vector3(3.7,8.7-i*1.6,4.6),Vector3(x,0.42,-0.9),Color("63688c")))
			if not exit:
				pieces.append(K.part("ball",Vector3(3.7,1.22,3.3),Vector3(x,4.2-i*0.8,-0.92),Color("d5f5ff")))
		pieces.append(K.part("box",Vector3(0.38,3.8,0.5),Vector3(side*1.65,1.83,0.83),WOOD))
		pieces.append(K.part("box",Vector3(0.4,0.58,0.42),Vector3(side*1.65,2.48,1.22),BRASS))
		pieces.append(K.part("box",Vector3(0.12,0.1,3.1),Vector3(side*0.67,0.07,2.15),Color("819bb0")))
	for i in 5:
		pieces.append(K.part("box",Vector3(1.86,0.08,0.22),Vector3(0,0.035,0.95+i*0.63),WOOD))
	pieces.append(K.part("box",Vector3(4.5,0.45,0.55),Vector3(0,3.51,0.88),WOOD))
	pieces.append(K.part("ball",Vector3(5.5,3.46,4.4),Vector3(0,3.95,-1.25),ROCK))
	if not exit:
		pieces.append(K.part("ball",Vector3(5.6,1.7,4.5),Vector3(0,5.1,-1.25),Color("e0f7ff")))
	var node := K.mesh_node(pieces,"MineGate",art)
	var board := Sign.make_board("ÇIKIŞ" if exit else "KRİSTAL MADENİ",4.45,0.95)
	board.position = Vector3(0,3.98,1.21)
	node.add_child(board)
	return node

func build() -> void:
	var parts := [K.part("box",Vector3(30,1,36),Vector3(0,-0.5,0),Color("47496a"))]
	parts.append(K.part("box",Vector3(30,1,36),Vector3(0,9,0),INK))
	solid(interior,Vector3(0,-0.5,0),Vector3(30,1,36))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3507
	for side in [-1,1]:
		wall(parts,Vector3(14*side,4,0),Vector3(2,9,36))
		wall(parts,Vector3(0,4,17*side),Vector3(30,9,2))
		for i in 16:
			var rock := Vector3(3.6,rng.randf_range(6,14),3.6)
			parts.append(K.part("ball",rock,Vector3(14*side,1.4,i*2-15),ROCK))
			parts.append(K.part("ball",rock,Vector3(i*1.8-13.5,1,17*side),ROCK))
	# The outer galleries lead around a pillar to a narrow central passage.
	wall(parts,Vector3(0,2,4),Vector3(12,4,3))
	for side in [-1,1]:
		wall(parts,Vector3(side*8.5,2,-6),Vector3(10,4,2.5))
		for i in 5:
			parts.append(K.part("ball",Vector3(3.8,6.8,3.3),Vector3(side*(4.7+2*i),1,-6),ROCK))
	for i in 6:
		parts.append(K.part("ball",Vector3(3.95,8.5,4.05),Vector3(i*2-5,1,4),ROCK))
	for i in 130:
		var pos := Vector3(rng.randf_range(-12,12),0.008,rng.randf_range(-15,15))
		parts.append(K.part("cyl",Vector3(rng.randf_range(0.2,1.8),0.02,0.65),pos,Color("55597a")))
	for side in [-1,1]:
		for x in [1.9,4.6]:
			parts.append(K.part("box",Vector3(0.32,3.65,0.4),Vector3(x*side,1.8,6.05),WOOD))
		parts.append(K.part("box",Vector3(5.9,0.36,0.55),Vector3(3*side,3.63,6.05),WOOD))
		parts.append(K.part("box",Vector3(0.35,0.55,0.35),Vector3(side*1.9,2.45,6.4),BRASS))
		parts.append(K.part("box",Vector3(0.42,0.12,0.42),Vector3(side*1.9,2.78,6.4),INK))
	var track := Vector3(0,0.1,15)
	for i in 22:
		var z := 14-i*1.25
		var x := clampf((12-z)*1.48,0,8)*clampf((z+5)/5.0,0,1)
		var next := Vector3(x,0.1,z)
		var segment := next-track
		var angle := rad_to_deg(atan2(-segment.x,-segment.z))
		for side in [-1,1]:
			if side==1 and x==0 and track.x==0:
				continue
			var mid := (track+next)*0.5
			mid.x *= side
			var turn := Vector3(0,angle*side,0)
			parts.append(K.part("box",Vector3(1.45,0.075,0.21),mid-Vector3.UP*0.06,WOOD,turn))
			for offset in [-0.48,0.48]:
				var rail := mid+Vector3(offset,0,0).rotated(Vector3.UP,deg_to_rad(turn.y))
				parts.append(K.part("box",Vector3(0.09,0.08,segment.length()+0.18),rail,Color("9ba3bd"),turn))
		track = next
	interior.add_child(K.mesh_node(parts,"Gallery",art))
	var gate := portal(true)
	interior.add_child(gate)
	gate.position.z = 16
	gate.rotation.y = PI
	use(interior,Vector3(0,1,14.5),"Madenden çık",leave)
	for i in DEPOSITS.size():
		deposit(i)
	var box := [K.part("box",Vector3(1.6,1,1),Vector3.UP*0.5,WOOD),
		K.part("box",Vector3(1.68,0.22,1.06),Vector3.UP*0.88,BRASS)]
	for x in [-0.6,0.6]:
		box.append(K.part("box",Vector3(0.15,1.06,1.08),Vector3(x,0.52,0),BRASS))
	chest = K.mesh_node(box,"MinersChest",art)
	interior.add_child(chest)
	chest.position.z = -13.5
	use(chest,Vector3.UP,"Madenci sandığı",treasure)
	for pos in [Vector3(-7,2,5),Vector3(7,2,5),Vector3(0,2,-8),Vector3(0,2,12)]:
		var lamp := OmniLight3D.new()
		interior.add_child(lamp)
		lamp.position = pos
		lamp.omni_range = 9
		lamp.light_color = Color("81dfff") if pos.z<0 else Color("ffbc72")
		lamp.light_energy = 2.3
		var glow := []
		for j in 3:
			glow.append(K.part("cone",Vector3(0.39,1.2+0.5*j,0.39),Vector3(j*0.32,0.65,0),lamp.light_color,Vector3(0,0,25-j*21)))
		var group := K.mesh_node(glow,"Crystals",crystal)
		interior.add_child(group)
		group.position = Vector3(pos.x if pos.x!=0 else 2.95,0,pos.z)
	pick = K.mesh_node([K.part("box",Vector3(0.09,1.3,0.09),Vector3.UP*0.55,WOOD),
		K.part("box",Vector3(1.05,0.15,0.18),Vector3.UP*1.17,Color("b5edff"))],"Pickaxe",art)
	interior.add_child(pick)
	pick.hide()

func wall(parts: Array, pos: Vector3, size: Vector3) -> void:
	solid(interior,pos,size)
	parts.append(K.part("box",size,pos,INK))

func deposit(i: int) -> void:
	var entry: Array = DEPOSITS[i]
	var pos := Vector3(entry[1].x,0,entry[1].y)
	var base := K.mesh_node([K.part("ball",Vector3(2.8,2.4,2.7),Vector3.UP*0.3,Color("333455")),
		K.part("ball",Vector3(1.47,1.56,1.22),Vector3(0.86,0.28,0.55),Color("61668a"))],"Vein",art)
	interior.add_child(base)
	base.position = pos
	solid(base,Vector3.UP*0.77,Vector3(1.85,1.54,1.85))
	var chunks := []
	var tint: Color = C.ORES[entry[0]]
	for j in 7:
		var a := j*TAU/7
		var center := Vector3(cos(a),0.93+0.27*(j%2),sin(a))
		chunks.append(K.part("ball",Vector3(0.68,0.77,0.67),center,tint.darkened(0.13*(j%3))))
		chunks.append(K.part("ball",Vector3(0.25,0.14,0.27),center+Vector3(0,0.31,0.06),tint.lightened(0.5)))
	var ore := K.mesh_node(chunks,"Ore",crystal)
	base.add_child(ore)
	veins.append(ore)
	markers.append(use(base,Vector3.UP,"Kaz",strike.bind(i)))

func enter() -> void:
	if inside or GameState.get_data("current_map","")!="winter":
		return
	if veins.is_empty():
		build()
	inside = true
	interior.show()
	set_process(true)
	move_player(WL.CAVERN+Vector3(0,0.15,9.5))
	refresh()
	UI.toast_icon("hammer","Üç cevher türünü bul, derindeki sandığı aç!",UI.COL_GOLD)

func leave() -> void:
	if not inside or swinging:
		return
	inside = false
	interior.hide()
	set_process(false)
	move_player(return_pos)
	GameState.save_game()
	UI.toast_icon("hammer","Sonbahar’da Metal Atölyesi’ne git.",UI.COL_GOLD)

func move_player(pos: Vector3) -> void:
	var pl := GameState.get_player()
	pl.teleport(pos)
	var rig := get_tree().get_first_node_in_group("camera_rig")
	if rig != null:
		if inside:
			prior_yaw = rig.yaw
			prior_pitch = rig.pitch
		rig.yaw = 0.0 if inside else prior_yaw
		rig.set_indoor(inside)
		if not inside:
			rig.pitch = prior_pitch
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		if inside:
			prior_env = cam.environment
			var env := Environment.new()
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("161630")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("adbefc")
			env.ambient_light_energy = 0.65
			env.fog_enabled = true
			env.fog_light_color = Color("302b55")
			env.fog_density = 0.022
			cam.environment = env
		else:
			cam.environment = prior_env
	var snow: Variant = GameState.get_world().get("snow")
	if snow != null:
		snow.visible = not inside
	var guide := get_tree().get_first_node_in_group("guide")
	if guide != null:
		guide.refresh_now()

func remaining(i: int) -> int:
	return maxi(0,ceili(float(state.ready.get(str(i),0))-GameState.now()))

func refresh() -> void:
	for i in veins.size():
		var left := remaining(i)
		veins[i].visible = left==0
		var id: String = DEPOSITS[i][0]
		markers[i].set_prompt(C.NAMES[id]+(" kaz" if left==0 else " • %d sn" % left))
	chest.visible = state.chest_day != GameState.today_key()

func _process(delta: float) -> void:
	clock += delta
	if clock>=1:
		clock = 0
		refresh()

func strike(i: int) -> bool:
	if not inside or swinging or i<0 or i>=veins.size() or remaining(i)>0:
		return false
	var pl := GameState.get_player()
	var p: Vector3 = veins[i].global_position
	if pl.global_position.distance_to(p)>4:
		return false
	swinging = true
	pick.global_position = pl.global_position.lerp(p,0.44)+Vector3.UP*1.05
	pick.look_at(Vector3(p.x,pick.global_position.y,p.z))
	pick.show()
	var tween := create_tween()
	tween.tween_property(pick,"rotation:x",-1.9,0.25).from(0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	pick.hide()
	swinging = false
	if not inside or remaining(i)>0 or pl.global_position.distance_to(p)>4:
		return false
	var id: String = DEPOSITS[i][0]
	state.ready[str(i)] = GameState.now()+DEPOSITS[i][2]
	if not state.found.has(id):
		state.found.append(id)
	GameState.set_data("mine",state)
	var amount := 3 if hub.equipped("pick") else 2
	GameState.add_item(id,amount)
	hub.homestead.earn(8)
	refresh()
	Sfx.play("coin")
	Haptics.play("medium")
	UI.toast_icon(id,"+%d %s   •   %d/3 keşif" % [amount,C.NAMES[id],state.found.size()],C.ORES[id])
	return true

func treasure() -> bool:
	if not inside or GameState.get_player().global_position.distance_to(chest.global_position)>4 or state.chest_day==GameState.today_key():
		return false
	if state.found.size()<3:
		UI.toast("Önce demir, bakır ve altın bul. Keşif %d/3" % state.found.size())
		return false
	state.chest_day = GameState.today_key()
	GameState.set_data("mine",state)
	GameState.add_gems(2,"mine")
	refresh()
	GameState.save_game()
	UI.celebrate("Madenci sandığı","+2 elmas","star")
	return true
