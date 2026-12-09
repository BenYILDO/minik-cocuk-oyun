extends RefCounted
## Crop table (from docs/CONTRACT.md economy). Items: seed_<id>, crop_<id>.

const ORDER: Array = ["carrot", "tomato", "corn", "strawberry", "pumpkin", "watermelon"]

const CROPS := {
	"carrot": {"name": "Havuç", "seed": 5, "sell": 12, "grow": 30.0, "waters": 1, "color": Color(0.95, 0.5, 0.12)},
	"tomato": {"name": "Domates", "seed": 10, "sell": 24, "grow": 50.0, "waters": 1, "color": Color(0.9, 0.2, 0.15)},
	"corn": {"name": "Mısır", "seed": 15, "sell": 36, "grow": 70.0, "waters": 2, "color": Color(0.98, 0.85, 0.2)},
	"strawberry": {"name": "Çilek", "seed": 25, "sell": 60, "grow": 90.0, "waters": 2, "color": Color(0.95, 0.2, 0.3)},
	"pumpkin": {"name": "Balkabağı", "seed": 40, "sell": 100, "grow": 120.0, "waters": 2, "color": Color(0.95, 0.55, 0.1)},
	"watermelon": {"name": "Karpuz", "seed": 60, "sell": 160, "grow": 150.0, "waters": 3, "color": Color(0.25, 0.65, 0.3)},
}

## Prices of extra plots 7..12.
const PLOT_PRICES: Array = [40, 60, 80, 100, 130, 160]


static func crop_name(id: String) -> String:
	return str((CROPS.get(id, {}) as Dictionary).get("name", id))
