extends RefCounted
## Abstract "PurchaseBackend": the only thing that talks to a payment provider.
## Today: fake_purchase_backend.gd ("Test satın alması"). Later: Google Play Billing / StoreKit 2 plugins implement the
## same four calls, and Store.get_backend() returns them. Nothing else in the game knows about the provider.
##
## Result dictionary handed to callbacks: {ok: bool, status: "ok"|"failed"|"cancelled"|"unavailable", receipt: String, store: String}

func backend_name() -> String:
	return "none"


## False = the shop shows "Yakında" instead of products.
func is_available() -> bool:
	return false


## cb(Array of product ids that the store knows). Real backends fetch localized prices here.
func query_products(ids: Array, cb: Callable) -> void:
	cb.call(ids)


## Start a purchase; cb(result_dictionary) is called exactly once (maybe on a later frame).
func purchase(_product_id: String, cb: Callable) -> void:
	cb.call({"ok": false, "status": "unavailable", "receipt": "", "store": backend_name()})


## cb(Array of product ids restored). Consumables are never restored.
func restore(cb: Callable) -> void:
	cb.call([])


## Localized price text for a product ("54,99 TL"). Real backends return the store's own string.
func price_text(_product_id: String) -> String:
	return ""
