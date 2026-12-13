extends "res://scripts/features/store/purchase_backend.gd"
## Fake store: no money moves. Shows a "Test satın alması" dialog with three buttons (Onayla / Başarısız / İptal).
## Tests set `auto_result` ("ok" / "failed" / "cancelled") to skip the dialog.

const StoreData := preload("res://scripts/features/store/store_data.gd")

var auto_result: String = ""
var calls: int = 0


func backend_name() -> String:
	return "fake"


func is_available() -> bool:
	return StoreData.fake_store_enabled()


func price_text(product_id: String) -> String:
	var pr: Dictionary = StoreData.PRODUCTS.get(product_id, {})
	return StoreData.tl_text(float(pr.get("tl", 0.0))) if not pr.is_empty() else ""


func purchase(product_id: String, cb: Callable) -> void:
	calls += 1
	if not is_available():
		cb.call({"ok": false, "status": "unavailable", "receipt": "", "store": "fake"})
		return
	if auto_result != "":
		cb.call(_result(auto_result))
		return
	var pr: Dictionary = StoreData.PRODUCTS.get(product_id, {})
	UI.open_dialog("Test satın alması", "%s\n%s\n(Gerçek para çekilmez.)" % [str(pr.get("name", "")), price_text(product_id)],
		[{"id": "ok", "text": "Onayla", "icon": "check"},
		 {"id": "failed", "text": "Başarısız", "color": UI.COL_ORANGE},
		 {"id": "cancelled", "text": "İptal", "color": UI.COL_RED}],
		func(id: String) -> void: cb.call(_result(id)), null, "lock")


func restore(cb: Callable) -> void:
	# the fake store "remembers" through the purchase log of the save file
	var ids: Array = []
	for e in StoreData.premium()["purchases"]:
		var d: Dictionary = e
		var pr: Dictionary = StoreData.PRODUCTS.get(str(d.get("id", "")), {})
		if not pr.is_empty() and str(pr["kind"]) == "non_consumable":
			ids.append(str(d["id"]))
	cb.call(ids)


func _result(kind: String) -> Dictionary:
	match kind:
		"ok":
			return {"ok": true, "status": "ok", "receipt": "FAKE-%d" % int(GameState.now()), "store": "fake"}
		"failed":
			return {"ok": false, "status": "failed", "receipt": "", "store": "fake"}
	return {"ok": false, "status": "cancelled", "receipt": "", "store": "fake"}
