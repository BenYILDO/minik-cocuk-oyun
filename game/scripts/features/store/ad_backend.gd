extends RefCounted
## Optional rewarded videos. The current simulator runs in debug builds only.

func backend_name() -> String:
	return "none"


func is_available() -> bool:
	return false


## on_done(rewarded: bool) is called once when the ad ended.
func show_rewarded(_slot: String, on_done: Callable) -> void:
	on_done.call(false)
