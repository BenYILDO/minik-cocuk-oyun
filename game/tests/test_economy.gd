extends SceneTree
## Run: godot --headless --path . --script res://tests/test_economy.gd -- --profile=eco
## Economy simulation of island 1, first 15 minutes of a fresh save, played by a greedy player:
## plant the best available crop, water, harvest, sell, reinvest (more plots / second field / house).
## Time is virtual (fast): every action costs fixed "game seconds". Crop data, prices and unlock
## rules come from the REAL scripts (crop_data.gd, GameState); only the player/plot loop is modelled.
## Income that is not farming (quests, daily, login, villager requests) is scheduled with rough averages.

const DURATION := 2400.0     # 40 minutes
const START_DELAY := 90.0     # learning the controls: walking/jumping tutorial quests
const T_PLANT := 3.0
const T_WATER := 3.0
const T_HARVEST := 3.0
const T_TRIP := 45.0          # walk to the stalls, sell + shop + back
const YIELD := 2.3            # average crops per harvest (2, or 3 with 30 %)
# Prices are read from the REAL scripts in _run (so the sim can never drift from the game).
var EXTRA_PLOT_PRICES: Array = []
var FIELD2_PRICE := 0
var HOUSE_PRICES: Array = []
var DOG_PRICE := 0
var KENNEL_PRICE := 0
## Gold sinks of the boat chain (HIKAYE 2.3 steps 8-13) that a player pays before house level 4:
## car + car lvl 2 + trailer (read from car.gd), boathouse 1000, boat parts (oars 450 + paint 400).
var BOAT_CHAIN := 0
var chain_paid := false

var CD: GDScript
var gs: Node
var failed := false

# ---- sim state
var now := 0.0
var gold := 50
var earned := 0            # all income (sales + quests + daily + requests)
var earned_sales := 0
var earned_other := 0
var spent := 0
var seeds := {}
var crops := {}
var plots: Array = []      # {crop, w, t}
var extra_plots_bought := 0
var field2 := false
var house := 0
var dog := false
var kennel := false
var stat := {"harvest": 0, "sold": 0, "planted": 0, "watered": 0, "bought_seed": 0}
var quest_idx := 0
var unlock_t := {}
var log_lines: Array = []
var snap := {}
var _next_req := 150.0
var _daily_given := 0
var _frac := 0.0
var _login := false


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed = true


# ---------------------------------------------------------------- helpers over the real code
func _sell_price(id: String) -> int:
	if CD.has_method("sell_price"):
		return int(CD.call("sell_price", id))
	return int((CD.CROPS[id] as Dictionary)["sell"])


func _mult_other(n: int) -> int:
	if gs.has_method("island_earn") and CD.has_method("sell_price"):   # old crop_data (no sell_price) = pre-change economy
		return int(gs.call("island_earn", n))
	return n


func _income(n: int, is_sale: bool) -> void:
	gold += n
	earned += n
	if is_sale:
		earned_sales += n
	else:
		earned_other += n


func _spend(n: int, what: String) -> void:
	gold -= n
	spent += n
	log_lines.append("  t=%4ds  -%d  %s" % [int(now), n, what])


func _main_ids() -> Array:
	var qd: GDScript = load("res://scripts/features/quests/quest_data.gd")
	var out: Array = []
	for q in qd.MAIN:
		out.append(q["id"])
	return out


func _sync_state() -> void:
	gs.set_level("house_level", house)
	gs.set_level("field2_owned", 1 if field2 else 0)
	var done: Array = []
	var ids := _main_ids()
	for i in quest_idx:
		done.append(ids[i])
	gs.set_data("quests", {"completed": done})
	gs.set_data("harvest_total", stat["harvest"])


func _unlocked(record: bool = true) -> Array:
	_sync_state()
	var out: Array = []
	for id in CD.ORDER:
		if not CD.available_on(str(id), "island"):
			continue    # island 2 / 3 only
		if CD.is_unlocked(str(id)):
			out.append(str(id))
			if record and not unlock_t.has(id):
				unlock_t[id] = now
	return out


func _best_crop(record: bool = true) -> String:
	var best := ""
	var best_rate := -1.0
	for id in _unlocked(record):
		var info: Dictionary = CD.CROPS[id]
		var rate := (float(_sell_price(id)) * YIELD - float(info["seed"])) / (float(info["grow"]) + 12.0 * float(info["waters"]))
		if rate > best_rate:
			best_rate = rate
			best = id
	return best


# ---------------------------------------------------------------- scheduled / quest income
func _quest_done(q: Dictionary) -> bool:
	match str(q["id"]):
		"m_walk", "m_jump":
			return now >= START_DELAY
		"m_buy_seed":
			return stat["bought_seed"] > 0
		"m_plant":
			return stat["planted"] >= 3
		"m_water":
			return stat["watered"] >= 3
		"m_harvest":
			return stat["harvest"] >= 3
		"m_sell":
			return stat["sold"] >= 3
		"m_help":
			return now >= 120.0
		"m_earn100":
			return earned_sales >= 100
		"m_field2":
			return field2
		"m_house1":
			return house >= 1
		"m_dog_buy", "m_dog_feed", "m_dog_pet":
			return dog
		"m_doghouse":
			return kennel
		"m_house2":
			return house >= 2
		"m_house3":
			return house >= 3
		"m_house4":
			return house >= 4
		"m_house5":
			return house >= 5
	return false    # car / travel / island-2 quests: out of reach in 15 min


func _quests() -> void:
	var qd: GDScript = load("res://scripts/features/quests/quest_data.gd")
	while quest_idx < qd.MAIN.size() and _quest_done(qd.MAIN[quest_idx]):
		var c := _mult_other(int(qd.MAIN[quest_idx]["coins"]))
		_income(c, false)
		log_lines.append("  t=%4ds  +%d  quest %s" % [int(now), c, qd.MAIN[quest_idx]["id"]])
		quest_idx += 1


func _scheduled() -> void:
	if not _login:
		_login = true
		_income(_mult_other(20), false)
	# daily quests: ~40 coins each, claimed around minute 6 / 10 / 14
	while _daily_given < 3 and now >= 360.0 + 240.0 * _daily_given:
		_income(_mult_other(40), false)
		_daily_given += 1
	# villager requests: one rewarded request (avg ~40 coins) every ~150 s.
	# Request rewards live in scripts/features/requests and are NOT multiplied, so no _mult_other here.
	while now >= _next_req:
		_income(40, false)
		_next_req += 150.0


# ---------------------------------------------------------------- plot model
func _plot_state(p: Dictionary) -> String:
	if str(p["crop"]) == "":
		return "empty"
	var info: Dictionary = CD.CROPS[str(p["crop"])]
	if int(p["w"]) <= 0:
		return "dry"
	var phase := float(info["grow"]) / float(info["waters"])
	if now - float(p["t"]) >= phase:
		return "ripe" if int(p["w"]) >= int(info["waters"]) else "needs_water"
	return "growing"


func _owned_plots() -> int:
	return 6 + extra_plots_bought + (6 if field2 else 0)


func _ensure_plots() -> void:
	while plots.size() < _owned_plots():
		plots.append({"crop": "", "w": 0, "t": 0.0})


func _next_event_time() -> float:
	var best := now + 1.0
	var found := false
	for p in plots:
		if str(p["crop"]) == "":
			continue
		var info: Dictionary = CD.CROPS[str(p["crop"])]
		var phase := float(info["grow"]) / float(info["waters"])
		var t := float(p["t"]) + phase
		if t > now and (not found or t < best):
			best = t
			found = true
	return best


func _step_task() -> bool:
	for p in plots:
		var st := _plot_state(p)
		if st == "ripe":
			now += T_HARVEST
			var whole := int(YIELD)
			_frac += YIELD - float(whole)
			if _frac >= 1.0:
				whole += 1
				_frac -= 1.0
			var c := str(p["crop"])
			crops[c] = int(crops.get(c, 0)) + whole
			stat["harvest"] += whole
			p["crop"] = ""
			p["w"] = 0
			return true
		if st == "dry" or st == "needs_water":
			now += T_WATER
			p["w"] = int(p["w"]) + 1
			p["t"] = now
			stat["watered"] += 1
			return true
	var best := _best_crop()
	if best != "" and int(seeds.get(best, 0)) > 0:
		for p in plots:
			if str(p["crop"]) == "":
				now += T_PLANT
				seeds[best] = int(seeds[best]) - 1
				p["crop"] = best
				p["w"] = 0
				p["t"] = now
				stat["planted"] += 1
				return true
	return false


func _empty_plots() -> int:
	var n := 0
	for p in plots:
		if str(p["crop"]) == "":
			n += 1
	return n


func _seed_count() -> int:
	var n := 0
	for k in seeds:
		n += int(seeds[k])
	return n


func _seed_price(id: String) -> int:
	return int((CD.CROPS[id] as Dictionary)["seed"]) if id != "" else 5


func _all_plots_bought() -> bool:
	return field2 and extra_plots_bought >= EXTRA_PLOT_PRICES.size()


## Would the next house level unlock a crop that is better than the best one now?
## (A child also builds the house just because it is the goal: see _trip, once all plots are owned.)
func _house_helps() -> bool:
	var before := _best_crop(false)
	var saved := house
	house += 1
	var after := _best_crop(false)
	house = saved
	_sync_state()
	return after != before


func _trip() -> void:
	now += T_TRIP
	for id in crops.keys():
		var n := int(crops[id])
		if n > 0:
			_income(n * _sell_price(str(id)), true)
			stat["sold"] += n
			crops[id] = 0
	_quests()
	# upgrades: cheapest per plot first; house only when it unlocks a better crop
	var reserve := _seed_price(_best_crop()) * 3
	var bought := true
	while bought:
		bought = false
		if not field2 and gold >= FIELD2_PRICE + reserve:
			_spend(FIELD2_PRICE, "field2")
			field2 = true
			bought = true
		elif extra_plots_bought < EXTRA_PLOT_PRICES.size() and gold >= int(EXTRA_PLOT_PRICES[extra_plots_bought]) + reserve:
			_spend(int(EXTRA_PLOT_PRICES[extra_plots_bought]), "plot %d" % (extra_plots_bought + 7))
			extra_plots_bought += 1
			bought = true
		elif house >= 3 and not chain_paid and gold >= BOAT_CHAIN + reserve * 2:
			_spend(BOAT_CHAIN, "boat chain (car, trailer, boathouse, parts)")
			chain_paid = true
			bought = true
		elif house < HOUSE_PRICES.size() and (house < 3 or chain_paid) and (_house_helps() or _all_plots_bought()) and gold >= int(HOUSE_PRICES[house]) + reserve * 2:
			_spend(int(HOUSE_PRICES[house]), "house level %d" % (house + 1))
			house += 1
			bought = true
		elif house >= 1 and not dog and gold >= DOG_PRICE + reserve * 2 and _all_plots_bought():
			_spend(DOG_PRICE, "dog")
			dog = true
			bought = true
		elif dog and not kennel and gold >= KENNEL_PRICE + reserve * 2 and _all_plots_bought():
			_spend(KENNEL_PRICE, "kennel")
			kennel = true
			bought = true
		if bought:
			_ensure_plots()
			_quests()
			reserve = _seed_price(_best_crop()) * 3
	var best := _best_crop()
	var want := _empty_plots() - _seed_count()
	if want > 0 and best != "":
		var price := _seed_price(best)
		var n := mini(want, gold / price)
		if n > 0:
			gold -= n * price
			spent += n * price
			seeds[best] = int(seeds.get(best, 0)) + n
			stat["bought_seed"] += n
	_quests()


func _snapshot(m: String) -> void:
	snap[m] = {"earned": earned, "sales": earned_sales, "other": earned_other, "gold": gold, "spent": spent,
		"plots": _owned_plots(), "house": house}


# ---------------------------------------------------------------- main
func _run() -> void:
	var cd_path := "res://scripts/features/farm/crop_data.gd"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cd="):
			cd_path = a.substr(5)    # compare against an old copy of crop_data.gd
	CD = load(cd_path)
	var cdm: Dictionary = CD.get_script_constant_map()
	EXTRA_PLOT_PRICES = cdm["PLOT_PRICES"]
	FIELD2_PRICE = int(cdm["FIELD2_PRICE"])
	HOUSE_PRICES = load("res://scripts/features/house/house_parts.gd").get_script_constant_map()["PRICES"]
	var dm: Dictionary = load("res://scripts/features/dog/dog_feature.gd").get_script_constant_map()
	DOG_PRICE = int(dm["DOG_PRICE"])
	KENNEL_PRICE = int((dm["KENNEL_PRICES"] as Array)[0])
	var carm: Dictionary = load("res://scripts/features/car/car.gd").get_script_constant_map()
	BOAT_CHAIN = int(carm["BUY_PRICE"]) + int((carm["UPGRADES"] as Dictionary)[2]["price"]) + int(carm["TRAILER_PRICE"]) + 1000 + 850
	gs = root.get_node("GameState")
	gs.reset_game()
	gs.set_data("current_map", "island")
	_ensure_plots()
	var marks := [300.0, 600.0, 900.0, 1200.0, 1800.0, 2400.0]
	var mi := 0
	var guard := 0
	while now < DURATION and guard < 200000:
		guard += 1
		_scheduled()
		_quests()
		if now < START_DELAY:
			now = START_DELAY
			_trip()   # first shopping
		elif not _step_task():
			var crops_n := 0
			for k in crops:
				crops_n += int(crops[k])
			if (_empty_plots() > 0 and _seed_count() < _empty_plots()) or crops_n > 0:
				_trip()
			else:
				now = maxf(now + 0.5, _next_event_time())
		while mi < marks.size() and now >= marks[mi]:
			_snapshot(str(int(marks[mi])))
			mi += 1
	while mi < marks.size():
		_snapshot(str(int(marks[mi])))
		mi += 1

	print("=== ECONOMY SIM (island 1, fresh save, greedy player) ===")
	for line in log_lines:
		print(line)
	for m in ["300", "600", "900", "1200", "1800", "2400"]:
		var s: Dictionary = snap[m]
		print("MINUTE %2d: earned=%d (sales %d, other %d)  spent=%d  balance=%d  plots=%d  house=%d" % [
			int(m) / 60, s["earned"], s["sales"], s["other"], s["spent"], s["gold"], s["plots"], s["house"]])
	var ut := ""
	for id in CD.ORDER:
		if unlock_t.has(id):
			ut += " %s=%ds" % [id, int(unlock_t[id])]
	print("UNLOCK TIMES:", ut)
	print("harvested=%d sold=%d quests_done=%d mult(100)=%d" % [stat["harvest"], stat["sold"], quest_idx, _mult_other(100)])

	# ---- assertions on the design target (docs/HIKAYE.md 2.2 / 2.3)
	var e15: int = int((snap["900"] as Dictionary)["earned"])
	_check(e15 >= 1800 and e15 <= 3200, "15-min earnings in target band 1800..3200 (got %d)" % e15)
	_check(not unlock_t.has("pumpkin") or float(unlock_t["pumpkin"]) >= 1500.0,
		"pumpkin is not available in the first 25 minutes (house 3) (t=%s)" % str(unlock_t.get("pumpkin", "never")))
	_check(unlock_t.has("carrot") and unlock_t.has("tomato"), "carrot + tomato available from the start")
	var e5: int = int((snap["300"] as Dictionary)["earned"])
	_check(e5 >= 150, "first 5 minutes are not stingy (earned %d)" % e5)
	# the ladder: profit per plot-minute rises 22..32 % per step, pumpkin is the last island-1 crop
	var prev := 0.0
	for id in ["carrot", "tomato", "corn", "strawberry", "pumpkin"]:
		var r := _plot_minute_profit(str(id))
		if prev > 0.0:
			var up := r / prev - 1.0
			_check(up >= 0.22 and up <= 0.32, "%s profit/plot-min %.1f is %.0f %% above the step before" % [id, r, up * 100.0])
		prev = r
	_check(_plot_minute_profit("watermelon") > prev, "watermelon (island 2) beats pumpkin")
	var seeds_ok := true
	for id in CD.ORDER:
		if CD.MAP_ONLY.has(id) and CD.available_on(str(id), "island"):
			seeds_ok = false
	_check(seeds_ok, "watermelon / cocoa are not available on island 1")
	print("RESULT: ", "FAILED" if failed else "ALL OK")
	quit(1 if failed else 0)


## Profit per plot-minute (island-1 multiplier, average yield, 12 s of care per water).
func _plot_minute_profit(id: String) -> float:
	var info: Dictionary = CD.CROPS[id]
	var net := float(_sell_price(id)) * YIELD - float(info["seed"])
	return net / ((float(info["grow"]) + 12.0 * float(info["waters"])) / 60.0)
