# Minik Dünya — Team Contract (read fully before coding)

Godot **4.7.2** project at `C:\Users\Yildiray\Downloads\mgame\game` (res:// = this folder). GDScript 2.0, typed.
Low-poly kids game (age ~5–10), Turkish UI text, mobile renderer, Android + iOS. Everything is built
from primitive meshes in code (no external models). Bright, friendly, flat colors.

## Run / check your work
Godot console exe: `C:\Users\Yildiray\Downloads\mgame\tools\godot\Godot_v4.7.2-stable_win64_console.exe`
- Parse/runtime check (headless, ~3 s of game): `"<exe>" --headless --path . --quit-after 200`
  Any `SCRIPT ERROR` / `Parse Error` / `ERROR` lines are bugs — fix them all.
- Do **not** run `--import` or `-e` (editor); other agents work in parallel and the import cache is shared.
- **Do not add new `class_name`s** (the global class cache only refreshes on import). Use
  `const Foo := preload("res://...gd")` and `Foo.new()` instead. Existing class_names you may use:
  `Interactable`, `KidJoystick`.
- Windows: file paths in bash are `/c/Users/...`.

## Ownership — only create/edit files you own
| Agent | Owns |
|---|---|
| UI/Quests | `scripts/core/ui.gd` (replace stub bodies, keep signatures), `scenes/ui/*`, `scripts/ui/hud*.gd`, `scripts/ui/touch_ui.gd`, `scripts/features/quests/*`, `scenes/features/quests.tscn` |
| Player/Physics | `scripts/player/*`, `scenes/player.tscn`, `scenes/camera_rig.tscn`, `scripts/features/playground/*`, `scenes/features/playground.tscn` |
| Farm | `scripts/features/farm/*`, `scenes/features/farm.tscn` |
| House+Map2 | `scripts/features/house/*`, `scenes/features/house.tscn`, `scripts/features/travel/*`, `scenes/features/travel.tscn`, `scenes/world2.tscn`, `scripts/world2/*` |
| Car | `scripts/features/car/*`, `scenes/features/car.tscn` |
| Dog | `scripts/features/dog/*`, `scenes/features/dog.tscn` |
Orchestrator-owned (read-only for you): `scripts/core/game_state.gd`, `scripts/core/interactable.gd`,
`scripts/main.gd`, `project.godot`, `scripts/world/*`, `scenes/world.tscn`. If you need a change there,
say so in your final report instead.

A feature scene = `scenes/features/<name>.tscn` whose root is a `Node3D` with your script. `main.gd`
instances it after the world + player exist (it's already listed). In `_ready()` place your objects
in world coordinates. Root `.tscn` format:
```
[gd_scene load_steps=2 format=3]
[ext_resource type="Script" path="res://scripts/features/farm/farm.gd" id="1_s"]
[node name="Farm" type="Node3D"]
script = ExtResource("1_s")
```

## Autoloads (global)
### GameState  (`scripts/core/game_state.gd`)
- `coins: int`, `add_coins(n, reason)`, `can_afford(n)`, `spend_coins(n, reason) -> bool`
- `get_count(id)`, `add_item(id, n)`, `remove_item(id, n) -> bool`
- `get_data(key, default)`, `set_data(key, value)` — JSON-safe values only (Dictionary, Array, String,
  int/float, bool). **Store all persistent feature state here** under your key (see below).
- `get_level(key)`, `set_level(key, n)`, `get_flag(f)`, `set_flag(f, on)`
- `emit_event(name, payload)` → signal `game_event(name, payload)`
- `set_interaction_prompt(text)` → signal `interaction_prompt_changed(text)` (player calls it)
- `get_move_input() -> Vector2` (keyboard+joystick, x right, y back), `get_player()`, `get_world()`,
  `ground_y(x, z)` (terrain height), `now()` (unix seconds), `today_key()` ("YYYY-MM-DD")
- `save_game()`, `load_game()`, `reset_game()`; autosaves every 20 s and on pause/quit.
- Signals: `coins_changed`, `inventory_changed`, `data_changed`, `game_event`, `interaction_prompt_changed`
Data keys: `farm` (Farm), `house_level` 0–5, `car` (dict), `car_level` 0–5, `dog` (dict),
`doghouse_level` 0–3, `quests` (dict), `daily` (dict), `current_map`, `unlocked_maps` (Array), `flags`.

### UI  (`scripts/core/ui.gd`)
`toast(text, color=WHITE)`, `open_shop(title, items, on_select: Callable(id))`, `refresh_panel(items)`,
`open_dialog(title, message, options=[{id,text}], on_select: Callable(id))`, `close_panels()`,
`is_panel_open() -> bool`, `celebrate(title, subtitle)`. Signals `panel_opened`, `panel_closed`.
Shop item dict: `{id, name, desc, price:int, color:Color, button:"Al"(opt), disabled:bool(opt), badge:String(opt)}`.
While a panel is open, the player must not move (Player agent: check `UI.is_panel_open()`).

### Interactable  (`class_name Interactable extends Area3D`, layer 4)
`prompt`, `radius`, `enabled`, `interact_priority` (NOT `priority` — Area3D already has one), signal `interacted(player)`, `set_prompt(text)`.
Add one as a child of anything usable. Player picks the nearest enabled one in range, shows
`prompt`, and on action **`interact`** (key E, or the touch "Etkileşim" button) calls `interact(player)`.

## Player API (Player agent implements, others call)
Player is in group `"player"`; camera rig in group `"camera_rig"` (has `target: Node3D`).
- `player.set_controls_enabled(on: bool)` — freeze/unfreeze movement + interaction
- `player.set_body_visible(on: bool)` — hide model + disable collision (used when driving)
- `player.teleport(pos: Vector3)`
- `player.is_swimming() -> bool`
- Camera follow something else: `get_tree().get_first_node_in_group("camera_rig").target = car_node`
  (set it back to the player afterwards).

## Physics layers
1 world (static), 2 player, 3 props (RigidBody3D balls/crates), 4 interact, 5 vehicle, 6 pet.
Player mask: 1|3|5. Car mask: 1|3. Dog mask: 1|3|5. Props mask: 1|2|3|5|6.

## Input actions
`move_forward/back/left/right`, `jump`, `run`, `interact` (E), `cancel_ui` (Esc). Use `GameState.get_move_input()`
for steering (works with the touch joystick).

## Map (island, north = -Z, east = +X; y = `GameState.ground_y(x,z)`)
**All gameplay positions + facing yaws live in `scripts/core/layout.gd` (const-only; `const Layout := preload("res://scripts/core/layout.gd")`).
Never hardcode coordinates in features.** Spawn (0,·,6) on the square, facing north. Yaw convention: `rotation.y` 0 = front faces south (+Z),
PI = north, PI/2 = east, -PI/2 = west (shops/houses/stalls have their front at local +Z; player-house parts have the door at local -X).
**Feature placements (use `Layout`):**
- TOWN SQUARE (0,0), paved 30x30, fountain (0,0), benches/lamps on the perimeter. Car dealer "Oto Galeri" (-20,0) faces east, parking lot + new-car spawn (-20,10)
  (car heading east). Pet shop (-6,-18) faces south. Market "Pazar" (16,-9) and Seed shop (16,9) face west (toward the square).
- MAIN STREET east from the square along z=0, x 22..82. Houses face the street: north side (z=-13) x=34,48,62; south side (z=13) x=34,48.
  Playground (75,-17) (north side, after the houses). Player house lot center (66,16), 12x12, door faces north; mailbox (66,9). Dog house (76,20), bowls (74,23).
- FARM: main field center (34,40), plots 1-6 (3x2, spacing 2.6); water pump (40.5,40). Plots 7-12 on 3 terraces (2 plots each) on the south-west slope of the
  windmill hill (shelves at (45.2,-37.6), (48.8,-42.4), (52.4,-47.2), each +1.6 m higher); dirt path from the street (x=41) to the terraces and windmill.
- WINDMILL hill (62,-60). Pond c(-4,44) r11; river from (-108,3) via bridges (-66,11), (-29,27) into the pond. Pier base (-76,64) -> boat (-92,77) -> map "autumn".
  Forest: north edge + north-west (keepouts around every zone/road). Decorative crop fields (49,40) (30,57) (-52,48) (-40,61).
- Dirt roads (Layout.ROADS): square<->street, square->pet shop->forest, street->farm->pond, street->terraces->windmill, square->bridge->pier.
- World API: `get_height_at(x,z)`, `get_water_level_at(x,z)` (pond/river surface, else sea -0.4).

## Economy (balance — use exactly)
Start coins 50. Crops (`seed_<id>` and `crop_<id>` items):
| id | name | seed | sell | grow s | waters |
|---|---|---|---|---|---|
| carrot | Havuç | 5 | 12 | 30 | 1 |
| tomato | Domates | 10 | 24 | 50 | 1 |
| corn | Mısır | 15 | 36 | 70 | 2 |
| strawberry | Çilek | 25 | 60 | 90 | 2 |
| pumpkin | Balkabağı | 40 | 100 | 120 | 2 |
| watermelon | Karpuz (autumn map only) | 60 | 160 | 150 | 3 |
Start with 6 unlocked plots; extra plots 7–12 cost 40,60,80,100,130,160. Watering can is free (refill at pump optional).
House levels (price → adds): 1 Temel+duvarlar 100 (no roof) · 2 Çatı 250 · 3 Kapı+pencereler+boya 500 ·
4 Bahçe+çit+veranda 900 · 5 İkinci kat+baca+balkon 1500 → unlock "autumn" map + celebrate.
Car: buy 300 (lvl1). Upgrades: 2 Boya+hız 200 · 3 Yeni tekerlekler 400 · 4 Spoiler+farlar 700 · 5 Turbo+neon 1100.
Top speed m/s per level: 9, 11, 13, 15, 18.
Dog: puppy 200 · Dog house lvl1 150 · lvl2 300 · lvl3 600 · Dog food bag (5 meals) 15 · Ball toy 20.
Water for dog bowl is free from the pump/house tap.

## Event names (emit with `GameState.emit_event`) — quests listen to these
`plant{crop}`, `water{}`, `harvest{crop,count}`, `sell{crop,count,coins}`, `buy{item,price}`,
`plot_unlock{index}`, `house_upgrade{level}`, `map_unlocked{map}`, `travel{map}`, `car_buy{}`, `car_upgrade{level}`,
`car_enter{}`, `car_exit{}`, `drive{meters}` (emit every ~10 m), `dog_buy{}`, `dog_feed{}`, `dog_water{}`,
`dog_pet{}`, `dog_trick{trick}`, `doghouse_upgrade{level}`, `dog_sleep{}`, `jump{}`, `walk{meters}` (every ~10 m),
`push_prop{}`, `daily_reward{day,coins}`, `quest_complete{id}`, `coins_earned{amount}`, `coins_spent{amount}`, `map_loaded{map}`.

## Style
Kid-friendly Turkish text (short, positive). Toast on every reward. No ads, no real money, no network.
Keep draw calls low (share materials, MultiMesh for many items). No per-frame allocations in hot loops.


## Round 3 additions (read this too)
### Ownership for round 3 (supersedes the table above where they overlap)
| Agent | Owns |
|---|---|
| UI+Guide | `scripts/core/ui.gd`, `scripts/core/icons.gd`, `scripts/ui/*`, `scenes/ui/*`, `scripts/features/quests/*`, new `scripts/features/guide/*` |
| Signs+Timers | `scripts/features/farm/*`, sign code inside `scripts/features/car/car.gd` (dealer sign only), `scripts/features/dog/dog_feature.gd` (shop sign only), new `scripts/core/sign_builder.gd` |
| Camera | `scripts/player/camera_rig.gd`, `scenes/camera_rig.tscn` |
| Villagers | new `scripts/features/villagers/*`, `scenes/features/villagers.tscn` (already listed in main.gd FEATURES) |
| House interior | `scripts/features/house/*`, `scenes/features/house.tscn` |
Player (`scripts/player/player.gd`) and world (`scripts/world/*`, `scripts/core/layout.gd`) are orchestrator-owned now: ask in your report.
### Positions
All island positions live in `scripts/core/layout.gd` (`const Layout := preload("res://scripts/core/layout.gd")`). Read it.
### New events / groups
- `time_skip{seconds:float}` — emitted when the player sleeps; the farm fast-forwards all growing plots by `seconds`.
- `sleep{}` and `wake{}` — around the sleep screen. `villager_talk{name}`.
- Farm plots are in group `"farm_plot"` and expose `get_state() -> String` (one of `locked, empty, dry, growing, needs_water, ripe`) and `get_time_left() -> float`.
- Anything a quest can point at should be findable: shops are Interactables (group `"interactable"`) whose `prompt` names them; feature roots are in groups `farm`, `house`, `car_feature`, `dog_feature`.
- Camera rig exposes `is_user_rotating() -> bool` and `set_indoor(on: bool)` (closer, lower camera inside buildings).
