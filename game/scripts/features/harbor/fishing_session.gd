extends RefCounted
## Pure fishing state machine (no nodes, no UI) so it can be tested headless.
## States: idle -> wait -> bite -> reel -> caught -> (idle). A missed bite only makes the fish "swim away":
## the line goes back to waiting (no punishment). Tapping too early is simply ignored.
##   var s := FishingSession.new(); s.start(zone, rod_level, bad_streak, seed); s.cast()
##   each frame: s.tick(delta); on tap: s.tap()   -> read s.state / s.fish / s.taps_left / s.taps_need

const HarborData := preload("res://scripts/features/harbor/harbor_data.gd")

signal state_changed(state: String)

var state: String = "idle"
var zone: String = "pier"
var rod_level: int = 1
var bad_streak: int = 0
var fish: String = ""
var taps_need: int = 0
var taps_left: int = 0
var timer: float = 0.0            # seconds left in wait / bite window
var misses: int = 0               # fish that got away in a row (after 2 the next bite is easier)
var rng := RandomNumberGenerator.new()


func start(p_zone: String, p_rod: int, p_bad_streak: int, p_seed: int = -1) -> void:
	zone = p_zone
	rod_level = clampi(p_rod, 1, HarborData.max_rod())
	bad_streak = p_bad_streak
	if p_seed >= 0:
		rng.seed = p_seed
	else:
		rng.randomize()
	_enter("idle")


func cast() -> void:
	if state != "idle":
		return
	var w: Array = HarborData.rod_info(rod_level)["wait"]
	timer = rng.randf_range(float(w[0]), float(w[1]))
	fish = ""
	_enter("wait")


func tick(delta: float) -> void:
	if state == "wait":
		timer -= delta
		if timer <= 0.0:
			fish = HarborData.roll(zone, rod_level, rng, bad_streak)
			timer = float(HarborData.rod_info(rod_level)["window"]) + (1.0 if misses >= 2 else 0.0)
			_enter("bite")
	elif state == "bite":
		timer -= delta
		if timer <= 0.0:
			misses += 1
			fish = ""
			var w: Array = HarborData.rod_info(rod_level)["wait"]
			timer = rng.randf_range(float(w[0]), float(w[1]))
			_enter("wait")


## Returns "ignored" | "hooked" | "reel" | "caught".
func tap() -> String:
	match state:
		"bite":
			taps_need = HarborData.reel_taps(fish, rod_level)
			taps_left = taps_need
			misses = 0
			_enter("reel")
			return "hooked"
		"reel":
			taps_left -= 1
			if taps_left <= 0:
				if HarborData.rarity(fish) == 1:
					bad_streak += 1
				else:
					bad_streak = 0
				_enter("caught")
				return "caught"
			return "reel"
	return "ignored"


## After the result card: ready for the next cast.
func reset_for_next() -> void:
	fish = ""
	_enter("idle")


func progress() -> float:
	if state == "reel" and taps_need > 0:
		return float(taps_need - taps_left) / float(taps_need)
	return 1.0 if state == "caught" else 0.0


func _enter(s: String) -> void:
	state = s
	state_changed.emit(s)
