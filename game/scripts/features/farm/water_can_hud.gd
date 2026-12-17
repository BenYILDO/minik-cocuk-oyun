extends PanelContainer
## HUD pill under the coin counter: watering-can icon + one water drop per charge (filled = water left), so
## non-readers can see the level. Hidden while there is no farm / nothing planted and the can is full.
## Pure view: reads WaterCan every 0.2 s, rebuilds the drops only when capacity changes.

const WaterCan := preload("res://scripts/features/farm/water_can.gd")

const DROP := 26.0

var _drops: Array = []
var _cap: int = -1
var _last: int = -2
var _row: HBoxContainer
var _acc: float = 0.0


func _ready() -> void:
	name = "WaterCanPill"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_theme_stylebox_override("panel", UI.make_style(Color(0.88, 0.95, 1.0, 0.94), 22, Color(0.3, 0.55, 0.85), 4, 10, 4, 6))
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 3)
	add_child(_row)
	visible = false


func _process(delta: float) -> void:
	_acc += delta
	if _acc < 0.2:
		return
	_acc = 0.0
	refresh()


## True when the pill should show: a farm exists and something is planted, or the can is not full.
func wanted() -> bool:
	var lesson := get_tree().get_first_node_in_group("tutorial")
	if lesson != null and lesson.call("is_active"):
		return lesson.current_step_id() == "water"
	var farm := get_tree().get_first_node_in_group("farm")
	if farm == null:
		return false
	if not WaterCan.is_full():
		return true
	for p in farm.call("all_plots"):
		var st := str((p as Node).call("get_state"))
		if st != "empty" and st != "locked":
			return true
	return false


func refresh() -> void:
	var show_it := wanted()
	if visible != show_it:
		visible = show_it
	if not show_it:
		return
	var cap := WaterCan.capacity()
	if cap != _cap:
		_cap = cap
		_last = -2
		for c in _row.get_children():
			_row.remove_child(c)
			c.queue_free()
		_drops.clear()
		var can := UI.make_icon("watering_can", 34)
		can.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_row.add_child(can)
		for i in cap:
			var d := UI.make_icon("water", DROP)
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_row.add_child(d)
			_drops.append(d)
	var lv := WaterCan.level()
	if lv != _last:
		_last = lv
		for i in _drops.size():
			(_drops[i] as Control).modulate = Color(1, 1, 1, 1) if i < lv else Color(0.35, 0.4, 0.5, 0.35)
