extends RefCounted
## The player's watering can: limited water, refilled at a water source (pump / well, group "water_source").
## One watering action costs ONE charge (the golden can's 3x3 block included). The level lives in
## GameState data "water_can" (persisted with the save); a missing value means a full can, so new saves,
## old saves and the tutorial all start with water.

const StoreData := preload("res://scripts/features/store/store_data.gd")

## Waterings per fill. 6 = the whole 6-plot start field once (most crops need 1-2 waters), so a child
## fills up, waters the field and walks back to the pump (~7 m away) a few times per harvest round.
const CAPACITY := 6
## Altın Sulama Kabı: double capacity (and one charge already covers a 3x3 block).
const GOLDEN_CAPACITY := 12
const KEY := "water_can"
const GROUP := "water_source"


static func capacity() -> int:
	return GOLDEN_CAPACITY if StoreData.has_perk("golden_can") else CAPACITY


## Current charges 0..capacity (a missing save value counts as full).
static func level() -> int:
	var v := int(GameState.get_data(KEY, -1))
	var cap := capacity()
	return cap if v < 0 else clampi(v, 0, cap)


static func is_empty() -> bool:
	return level() <= 0


static func is_full() -> bool:
	return level() >= capacity()


## Spends one charge. False when the can is empty.
static func use() -> bool:
	var l := level()
	if l <= 0:
		return false
	GameState.set_data(KEY, l - 1)
	return true


## Fills the can. Returns how many charges were added (0 = was already full).
static func refill() -> int:
	var before := level()
	var cap := capacity()
	if before >= cap:
		return 0
	GameState.set_data(KEY, cap)
	return cap - before


## Nearest node of group "water_source" (null when the map has none).
static func nearest_source(tree: SceneTree, from: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for n in tree.get_nodes_in_group(GROUP):
		var s := n as Node3D
		if s == null or not s.is_inside_tree():
			continue
		var d := s.global_position.distance_to(from)
		if d < bd:
			bd = d
			best = s
	return best
