extends RefCounted
## Island layout: every gameplay position + facing yaw lives here (const-only; no class_name).
## Use: const Layout := preload("res://scripts/core/layout.gd")
## North = -Z, East = +X. Vector2 = (x, z). `*_YAW` is a Node3D rotation.y in radians chosen so the
## building's FRONT (local +Z for shops/houses/stalls) points toward the street/square it belongs to:
##   yaw 0 -> front faces south (+Z) | PI -> north (-Z) | PI/2 -> east (+X) | -PI/2 -> west (-X)
## Exceptions: the player-house parts use local -X as the front (door) -> see PLAYER_LOT_YAW;
## car heading uses -Z forward (see PARKING_YAW).

# ------------------------------------------------------------------ TOWN SQUARE (paved, 30 x 30)
const SQUARE_C := Vector2(0.0, 0.0)
const SQUARE_HALF := 15.0
const FOUNTAIN := Vector2(0.0, 0.0)
const SPAWN := Vector2(0.0, 6.0)            # player spawn (faces north toward the fountain)

const DEALER := Vector2(-20.0, 0.0)         # "Oto Galeri", west edge, faces east
const DEALER_YAW := PI * 0.5
const PARKING := Vector2(-20.0, 10.0)       # parking lot / new-car spawn (south of the dealer)
const PARKING_YAW := -PI * 0.5              # car heading (-Z forward) -> faces east, toward the square
const PARKING_SIZE := Vector2(10.0, 9.0)    # asphalt pad (x, z)

const PET_SHOP := Vector2(-6.0, -18.0)      # north edge, faces south
const PET_SHOP_YAW := 0.0
const MARKET := Vector2(16.0, -9.0)         # "Pazar", east edge, faces west
const MARKET_YAW := -PI * 0.5
const SEED_SHOP := Vector2(16.0, 9.0)       # "Tohum Dükkanı", east edge, faces west
const SEED_SHOP_YAW := -PI * 0.5

const BENCHES: Array = [                    # [pos, yaw] seat faces the fountain
	[Vector2(-8.0, 14.0), PI], [Vector2(8.0, 14.0), PI],
	[Vector2(-11.0, -14.0), 0.0], [Vector2(11.0, -14.0), 0.0],
	[Vector2(14.0, -3.5), -PI * 0.5], [Vector2(14.0, 3.5), -PI * 0.5],
	[Vector2(-14.0, -4.5), PI * 0.5], [Vector2(-14.0, 4.5), PI * 0.5],
]
const LAMPS: Array = [                      # square corners + street
	Vector2(-14.0, -14.0), Vector2(14.0, -14.0), Vector2(-14.0, 14.0), Vector2(14.0, 14.0),
	Vector2(0.0, 14.5), Vector2(0.0, -14.5),
	Vector2(30.0, -4.5), Vector2(46.0, -4.5), Vector2(62.0, -4.5), Vector2(78.0, -4.5),
]
const STREET_TREES: Array = [
	Vector2(25.0, -6.0), Vector2(25.0, 6.5), Vector2(56.0, 6.0), Vector2(72.0, 6.0),
	Vector2(-30.0, -14.0), Vector2(14.0, 22.0),
]

# ------------------------------------------------------------------ MAIN STREET + NEIGHBORHOOD
const STREET_Z := 0.0
const STREET_X0 := 22.0
const STREET_X1 := 82.0
const STREET_HALF_W := 3.0
const NEIGHBORHOOD_C := Vector2(53.0, 2.0)  # flattened block (center)
const NEIGHBORHOOD_HALF := Vector2(31.0, 25.0)

## Village houses [pos, yaw, wall, roof, door]; front (+Z) faces the street.
const HOUSES: Array = [
	[Vector2(34.0, -13.0), 0.0, Color(1.0, 0.92, 0.8), Color(0.9, 0.25, 0.25), Color(0.4, 0.6, 0.9)],
	[Vector2(48.0, -13.0), 0.0, Color(0.98, 0.95, 0.85), Color(0.25, 0.45, 0.9), Color(0.9, 0.45, 0.35)],
	[Vector2(62.0, -13.0), 0.0, Color(1.0, 0.97, 0.8), Color(1.0, 0.62, 0.2), Color(0.55, 0.35, 0.8)],
	[Vector2(34.0, 13.0), PI, Color(1.0, 0.95, 0.7), Color(1.0, 0.82, 0.2), Color(0.5, 0.7, 0.4)],
	[Vector2(48.0, 13.0), PI, Color(0.92, 0.88, 0.98), Color(0.6, 0.4, 0.8), Color(0.4, 0.6, 0.9)],
]
const PLAYGROUND := Vector2(75.0, -17.0)    # north side of the street, after the houses

const PLAYER_LOT := Vector2(66.0, 16.0)     # 12 x 12 lot, south side, end of the street
const PLAYER_LOT_YAW := -PI * 0.5           # house-part local -X (door) -> faces north, to the street
const PLAYER_LOT_SIZE := 12.0
const MAILBOX := Vector2(66.0, 9.0)         # lot's street edge
const KENNEL := Vector2(76.0, 20.0)         # dog house (door faces south, like the kennel model)
const BOWLS := Vector2(74.0, 23.0)

# ------------------------------------------------------------------ FARMLAND
const FARM_CENTER := Vector2(34.0, 40.0)    # plots 1-6: 3 columns x 2 rows
const FARM_COLS := 3
const FARM_RECT_C := Vector2(37.0, 44.0)    # flattened farm area
const FARM_RECT_HALF := Vector2(17.0, 14.0)
const PUMP := Vector2(40.5, 40.0)
const FIELD2_CENTER := Vector2(34.0, 47.5)  # 1st expansion: purchasable field "Satılık Tarla" (3 x 2), directly behind (south of) the start field
const FIELD2_HALF := Vector2(4.7, 3.6)      # fence / rope rectangle half size (x, z)
const DECOR_FIELDS: Array = [               # decorative crop rows (w=10, d=8)
	Vector2(49.0, 40.0), Vector2(30.0, 57.0), Vector2(-52.0, 48.0), Vector2(-40.0, 61.0),
]
const HAY: Array = [Vector2(44.0, 52.0), Vector2(66.0, 56.0), Vector2(72.0, 47.0), Vector2(62.0, 66.0)]

## Terraces on the lower south-west slope of the windmill hill: plots 7-12 (2 plots per terrace,
## lowest first). yaw: terrace local +X runs along the contour, local +Z points downhill.
## half = shelf half size (along contour, across slope); height step TERRACE_STEP per terrace.
const TERRACES: Array = [
	{"c": Vector2(45.2, -37.6), "yaw": -0.6435, "half": Vector2(3.6, 1.7)},
	{"c": Vector2(48.8, -42.4), "yaw": -0.6435, "half": Vector2(3.6, 1.7)},
	{"c": Vector2(52.4, -47.2), "yaw": -0.6435, "half": Vector2(3.6, 1.7)},
]
const TERRACE_STEP := 1.6
const TERRACE_PLOT_DX := 1.4                # plot offset along terrace local X (+-)

# ------------------------------------------------------------------ WINDMILL HILL, POND, RIVER, PIER
const WINDMILL := Vector2(62.0, -60.0)
const POND := Vector2(-4.0, 44.0)
const POND_R := 11.0
const PIER_BASE := Vector2(-76.0, 64.0)
const PIER_DIR := Vector2(-0.76, 0.65)
const PIER_BOAT := Vector3(-92.2, -0.4, 77.3)   # boat at the end of the pier (travel -> autumn)
const BRIDGE_TARGETS: Array = [Vector2(-29.0, 27.0), Vector2(-66.0, 11.0)]   # picks nearest river point

## Dirt roads (Catmull-Rom control points). Terrain under them is flattened, trees keep away.
const ROADS: Array = [
	[Vector2(10, 0), Vector2(30, 0), Vector2(50, 0), Vector2(70, 0), Vector2(82, 0)],      # main street
	[Vector2(0, -13), Vector2(1, -22), Vector2(0, -32), Vector2(-5, -44), Vector2(-12, -56), Vector2(-20, -64)],  # square -> pet shop side -> forest
	[Vector2(-6, -13), Vector2(-3, -12.5), Vector2(1, -13)],                               # pet shop door
	[Vector2(41, 0), Vector2(41, 14), Vector2(39, 26), Vector2(35, 34)],                   # street -> farm field
	[Vector2(33, 36), Vector2(24, 38), Vector2(14, 41), Vector2(6, 43)],                   # farm -> pond
	[Vector2(41, 0), Vector2(41, -14), Vector2(42, -26), Vector2(40, -38), Vector2(43, -48), Vector2(51, -57), Vector2(59, -60)],  # street -> terraces -> windmill
	[Vector2(66, 9), Vector2(66, 2)],                                                      # player lot -> street
]
## Square -> bridge -> pier road starts here (world_builder appends the bridge ends + pier).
const BRIDGE_ROAD_START: Array = [Vector2(-2, 14), Vector2(-12, 21)]
## Road from the dealer parking lot west over the second bridge (start points; bridge appended).
const WEST_ROAD_START: Array = [Vector2(-25, 13), Vector2(-40, 8), Vector2(-52, 4)]

# ------------------------------------------------------------------ SCREEN (UI) LAYOUT, canvas px (720 high)
# Message placement rules (UI toasts + Notifier cards); safe-area insets are added on top of these.
# Layer order: HUD 5 < touch controls 6 < Notifier cards 9 < UI toasts + modal panels 10 < overlays 18+.
const UI_MARGIN := 16.0
const UI_TOAST_TOP := 12.0          # toasts: top-centre strip between the two HUD clusters
const UI_TOAST_MAX_W := 640.0       # a toast pill is never wider than this
const UI_TOAST_MIN_W := 300.0       # free strip narrower than this -> toasts drop below the HUD rows
const UI_MAX_TOASTS := 2
const UI_HUD_LEFT_W := 400.0        # fallback size of the top-left HUD cluster (coins + quest tracker)
const UI_HUD_LEFT_H := 214.0
const UI_HUD_RIGHT_W := 420.0       # fallback size of the top-right icon buttons
const UI_HUD_RIGHT_H := 128.0
const UI_CARD_W := 340.0            # Notifier cards: top-left column right below the coin / quest panel
const UI_CARD_GAP := 10.0
const UI_MAX_CARDS := 2
const UI_JOYSTICK_TOP := 0.35       # joystick zone starts at this fraction of the height (it wins over cards)
const UI_TOUCH_MIN := 88.0          # smallest tap target for kid fingers
const UI_TOUCH_PAD := 16.0          # extra hit margin around the round touch buttons
