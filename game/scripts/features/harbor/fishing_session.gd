extends RefCounted
## Pure fishing state machine (no nodes, no UI) so it can be tested headless.
## States: idle -> wait -> bite -> reel -> caught -> (idle).
##   wait:  a bite comes after a few seconds (shorter with a better rod / bait).
##   bite:  press once ("ÇEK!") inside the window, else the fish swims away and the line waits again (no punishment).
##   reel:  MINI GAME. A marker sweeps back and forth over a bar; a green zone sits on it. Press while the marker is
##          inside the zone = a good pull. `taps_need` good pulls catch the fish. A press outside the zone never loses
##          the fish, it only slows the marker for a moment. If the reel time runs out the fish gets away
##          ("Az kaldı!", `escaped` = true) and the line goes back to waiting: nothing is lost.
##   var s := FishingSession.new(); s.start(zone, rod_level, bad_streak, seed); s.cast()
##   each frame: s.tick(delta); on press: s.tap()   -> read s.state / s.fish / s.marker / s.zone_c / s.zone_w

const HarborData := preload("res://scripts/features/harbor/harbor_data.gd")

signal state_changed(state: String)

const REEL_TIME := 14.0
const SLOW_TIME := 1.4
const SLOW_MULT := 0.4

var state: String = "idle"
var zone: String = "pier"            # "pier" | "rock" | "deep"
var rod_level: int = 1
var bad_streak: int = 0
var night: bool = false              # set by the feature before cast (day_night)
var bait: String = "worm"            # set by the feature before cast
var fish: String = ""
var size_cm: int = 0                 # length of the fish on the line
var taps_need: int = 0               # good pulls needed
var taps_left: int = 0
var timer: float = 0.0               # seconds left in wait / bite window
var misses: int = 0                  # fish that got away in a row (after 2 the next bite is easier)
var escaped: bool = false            # true right after a reel timeout ("Az kaldı!")
var marker: float = 0.0              # 0..1 position of the sweeping marker
var zone_c: float = 0.5              # green zone centre
var zone_w: float = 0.3              # green zone width
var last_hit: bool = true            # result of the last press in reel
var reel_left: float = 0.0
var slow_left: float = 0.0
var rng := RandomNumberGenerator.new()
var _dir: float = 1.0


func start(p_zone: String, p_rod: int, p_bad_streak: int, p_seed: int = -1) -> void:
	zone = p_zone
	rod_level = clampi(p_rod, 1, HarborData.max_rod())
	bad_streak = p_bad_streak
	if p_seed >= 0:
		rng.seed = p_seed
	else:
		rng.randomize()
	escaped = false
	_enter("idle")


func cast() -> void:
	if state != "idle":
		return
	timer = _wait_time()
	fish = ""
	escaped = false
	_enter("wait")


func _wait_time() -> float:
	var w: Array = HarborData.rod_info(rod_level)["wait"]
	var m := float((HarborData.BAITS.get(bait, HarborData.BAITS["worm"]) as Dictionary)["wait_mult"])
	return rng.randf_range(float(w[0]), float(w[1])) * m


func tick(delta: float) -> void:
	if state == "wait":
		timer -= delta
		if timer <= 0.0:
			fish = HarborData.roll(zone, rod_level, rng, bad_streak, night, bait, _golden_luck())
			size_cm = HarborData.roll_size(fish, rng)
			timer = float(HarborData.rod_info(rod_level)["window"]) + (1.0 if misses >= 2 else 0.0)
			_enter("bite")
	elif state == "bite":
		timer -= delta
		if timer <= 0.0:
			misses += 1
			fish = ""
			timer = _wait_time()
			_enter("wait")
	elif state == "reel":
		var spd := HarborData.marker_speed(fish)
		if slow_left > 0.0:
			slow_left -= delta
			spd *= SLOW_MULT
		marker += _dir * spd * delta
		if marker >= 1.0:
			marker = 1.0
			_dir = -1.0
		elif marker <= 0.0:
			marker = 0.0
			_dir = 1.0
		reel_left -= delta
		if reel_left <= 0.0:
			# the fish slips off: no cost, try again right away
			escaped = true
			misses += 1
			fish = ""
			timer = _wait_time()
			_enter("wait")


## Altın Olta: +50 % weight on rare (3+) fish.
## (store_data.gd is loaded at run time: preloading it would break test scripts that compile this file before the
## GameState autoload exists.)
func _golden_luck() -> float:
	var sd: GDScript = load("res://scripts/features/store/store_data.gd")
	return float(sd.get("GOLDEN_ROD_LUCK")) if bool(sd.call("has_perk", "golden_rod")) else 1.0


func _golden_zone() -> float:
	var sd: GDScript = load("res://scripts/features/store/store_data.gd")
	return float(sd.get("GOLDEN_ROD_ZONE")) if bool(sd.call("has_perk", "golden_rod")) else 0.0


func in_zone() -> bool:
	return absf(marker - zone_c) <= zone_w * 0.5


## Returns "ignored" | "hooked" | "reel" (good pull) | "slip" (outside the zone, only slows) | "caught".
func tap() -> String:
	match state:
		"bite":
			taps_need = HarborData.reel_taps(fish, rod_level)
			taps_left = taps_need
			misses = 0
			zone_w = HarborData.zone_width(fish, rod_level, _golden_zone())
			marker = 0.0
			_dir = 1.0
			slow_left = 0.0
			reel_left = REEL_TIME
			last_hit = true
			_new_zone()
			_enter("reel")
			return "hooked"
		"reel":
			if not in_zone():
				last_hit = false
				slow_left = SLOW_TIME
				return "slip"
			last_hit = true
			taps_left -= 1
			if taps_left <= 0:
				if HarborData.rarity(fish) == 1:
					bad_streak += 1
				else:
					bad_streak = 0
				_enter("caught")
				return "caught"
			_new_zone()
			return "reel"
	return "ignored"


## Test / assist helper: put the marker in the middle of the green zone.
func aim() -> void:
	marker = zone_c


func _new_zone() -> void:
	var half := zone_w * 0.5
	zone_c = rng.randf_range(half + 0.02, 1.0 - half - 0.02)


## After the result card: ready for the next cast.
func reset_for_next() -> void:
	fish = ""
	escaped = false
	_enter("idle")


func progress() -> float:
	if state == "reel" and taps_need > 0:
		return float(taps_need - taps_left) / float(taps_need)
	return 1.0 if state == "caught" else 0.0


func _enter(s: String) -> void:
	state = s
	state_changed.emit(s)
