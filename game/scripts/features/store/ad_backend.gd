extends RefCounted
## Abstract "RewardedAdBackend". Only optional, rewarded ads exist in this game (no banner, no interstitial), only on Android.
## Today: fake_ad_backend.gd (2 s "Test reklamı" screen). Later: an AdMob (Families-certified) plugin with the same calls.

func backend_name() -> String:
	return "none"


func is_available() -> bool:
	return false


## on_done(rewarded: bool) is called once when the ad ended.
func show_rewarded(_slot: String, on_done: Callable) -> void:
	on_done.call(false)
