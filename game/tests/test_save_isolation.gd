extends SceneTree
## Headless: --headless --path . --script res://tests/test_save_isolation.gd
const Store := preload("res://scripts/core/local_json_store.gd")
var fails := 0

func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		fails += 1

func _w(p: String, t: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(t)
	f.close()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gs := root.get_node("/root/GameState")
	_check("test run detected", gs.is_test_run)
	_check("save path is not the real one", gs.save_path != gs.REAL_SAVE_PATH)
	_check("save path under profiles/", gs.save_path.begins_with("user://profiles/"))

	# real save untouched by save_game in this run
	var real_before := FileAccess.get_modified_time("user://save.json") if FileAccess.file_exists("user://save.json") else -1
	gs.reset_game()
	gs.add_coins(77, "t")
	gs.save_game()
	var real_after := FileAccess.get_modified_time("user://save.json") if FileAccess.file_exists("user://save.json") else -1
	_check("real save untouched", real_before == real_after)

	# atomic write + version field
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(gs.save_path))
	_check("save is valid JSON dict", typeof(doc) == TYPE_DICTIONARY)
	_check("save_version present", int(doc.get("save_version", 0)) == gs.SAVE_VERSION)
	_check("saved_at present", float(doc.get("saved_at", 0)) > 1.0e9)
	_check("no leftover .tmp", not FileAccess.file_exists(gs.save_path + ".tmp"))

	# separate store in a scratch dir: backups + corruption fallback
	var base := "user://profiles/_iso_scratch/save.json"
	for suffix in ["", ".tmp", ".bak1", ".bak2", ".bak3"]:
		if FileAccess.file_exists(base + suffix):
			DirAccess.remove_absolute(base + suffix)
	var st = Store.new(base)
	_check("save_doc ok", st.save_doc({"coins": 1, "save_version": 2}))
	_check("second save_doc ok", st.save_doc({"coins": 2, "save_version": 2}))
	st.backup_now()
	_check("backup created", st.list_backups().size() >= 1)
	_w(base, "{ this is not json")
	var st2 = Store.new(base)
	var d: Dictionary = st2.load_doc()
	_check("corrupt save falls back to backup", not d.is_empty() and st2.last_source.begins_with("bak"))
	_w(base, "")
	d = Store.new(base).load_doc()
	_check("empty save falls back to backup", not d.is_empty())
	# export / import
	_check("export_save works", gs.export_save("user://profiles/_iso_scratch/export.json"))
	_check("import_from works", st.import_from("user://profiles/_iso_scratch/export.json"))

	# migrate: old-format save (version key, missing fields)
	var m: Dictionary = gs._migrate({"version": 1, "coins": 9})
	_check("migrate adds inventory/data", m.has("inventory") and m.has("data"))
	_check("migrate sets save_version", int(m.get("save_version", 0)) == gs.SAVE_VERSION)
	_check("migrate keeps coins", int(m["coins"]) == 9)
	var m2: Dictionary = gs._migrate({})
	_check("migrate empty -> default coins", int(m2["coins"]) == gs.START_COINS)

	gs.reset_game()
	print("RESULT ", "ALL OK" if fails == 0 else "FAILED %d" % fails)
	quit(fails)
