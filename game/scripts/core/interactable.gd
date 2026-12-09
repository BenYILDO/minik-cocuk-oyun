class_name Interactable
extends Area3D
## Attach (or add as child) to anything the player can use: shops, crops, car, dog...
## The player detects these on physics layer 4 ("interact") and calls interact().
## Usage:
##   var it := Interactable.new()
##   it.prompt = "Sula"
##   it.radius = 1.5
##   it.interacted.connect(_on_use)
##   add_child(it)

signal interacted(player: Node)

@export var prompt: String = "Kullan"
@export var radius: float = 1.6
@export var enabled: bool = true
## Higher wins when several interactables overlap at similar distance.
@export var interact_priority: int = 0

const INTERACT_LAYER := 8  # bit value of physics layer 4


func _ready() -> void:
	collision_layer = INTERACT_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true
	if get_child_count() == 0 or not _has_shape():
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = radius
		cs.shape = sh
		add_child(cs)
	add_to_group("interactable")


func _has_shape() -> bool:
	for c in get_children():
		if c is CollisionShape3D:
			return true
	return false


## Prompt can change at runtime (e.g. "Ek" -> "Sula" -> "Hasat et").
func set_prompt(text: String) -> void:
	prompt = text


func interact(player: Node) -> void:
	if enabled:
		interacted.emit(player)
