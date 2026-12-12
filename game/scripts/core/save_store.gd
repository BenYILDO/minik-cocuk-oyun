extends RefCounted
## SaveStore: storage interface for ONE player document (a JSON-style Dictionary).
## GameState only talks to this interface, never to files directly.
##
## Implementation today: local_json_store.gd (atomic write + rotating backups).
##
## Future RemoteStore (NOT implemented, no networking here): same API over HTTP:
##   load_doc()  -> GET  /players/{id}/save   -> body is the document (JSONB / NoSQL doc)
##   save_doc(d) -> PUT  /players/{id}/save   with header If-Match / body fields
##                  `save_version` + `saved_at`; server rejects with 409 if the stored
##                  doc is newer (higher saved_at or save_version) so a stale device
##                  cannot overwrite newer progress; client then loads + merges/asks.
##   list_backups() -> GET /players/{id}/save/history ; export/import -> same as local.
## A real RemoteStore should still keep a LocalJsonStore as offline cache/fallback.

## Last load source for logging: "main", "bak1".., "none".
var last_source: String = "none"


## Returns the stored document, or {} if nothing valid exists.
func load_doc() -> Dictionary:
	return {}


## Persists the document. Returns true on success.
func save_doc(_doc: Dictionary) -> bool:
	return false


## Returns an Array of Dictionaries: {"name": String, "path": String, "modified": int}.
func list_backups() -> Array:
	return []


## Writes the current stored document to an arbitrary path. Returns true on success.
func export_to(_path: String) -> bool:
	return false


## Replaces the stored document with the one in `path` (must be a valid JSON object).
func import_from(_path: String) -> bool:
	return false
