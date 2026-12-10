extends "res://scripts/core/save_store.gd"
## LocalJsonStore: save.json on disk. Atomic write (tmp + rename) and rotating
## backups save.json.bak1..bak3 (newest = bak1).

const BACKUP_COUNT := 3
const BACKUP_INTERVAL := 300.0   # seconds between rotations during play

var path: String
var _last_backup_unix: float = 0.0


func _init(p_path: String = "user://save.json") -> void:
	path = p_path
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)


func _bak(i: int) -> String:
	return "%s.bak%d" % [path, i]


static func _read_dict(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var j := JSON.new()   # .parse() reports errors via return code (no engine error spam)
	if j.parse(text) == OK and typeof(j.data) == TYPE_DICTIONARY:
		return j.data
	return {}


func load_doc() -> Dictionary:
	var d := _read_dict(path)
	if not d.is_empty():
		last_source = "main"
		backup_now()   # snapshot a known-good save on every start
		return d
	var had_main := FileAccess.file_exists(path)
	d = _read_dict(path + ".tmp")   # interrupted swap: tmp was verified when written
	if not d.is_empty():
		last_source = "tmp"
		push_warning("SaveStore: restored from " + path + ".tmp")
		return d
	for i in range(1, BACKUP_COUNT + 1):
		d = _read_dict(_bak(i))
		if not d.is_empty():
			last_source = "bak%d" % i
			push_warning("SaveStore: %s unusable, restored from %s" % [path, _bak(i)])
			return d
	last_source = "none"
	if had_main:
		push_warning("SaveStore: save corrupt and no valid backup, starting fresh")
	return {}


func save_doc(doc: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("SaveStore: cannot write " + tmp)
		return false
	var text := JSON.stringify(doc)
	f.store_string(text)
	f.flush()
	f.close()
	# verify what we just wrote before it replaces the good file
	if _read_dict(tmp).is_empty():
		push_warning("SaveStore: tmp verification failed, keeping old save")
		DirAccess.remove_absolute(tmp)
		return false
	if Time.get_unix_time_from_system() - _last_backup_unix >= BACKUP_INTERVAL:
		backup_now()
	if DirAccess.rename_absolute(tmp, path) != OK:
		# some platforms refuse to rename over an existing file: replace manually
		DirAccess.remove_absolute(path)
		if DirAccess.rename_absolute(tmp, path) != OK:
			push_warning("SaveStore: rename failed, tmp kept at " + tmp)
			return false
	return true


## Rotates bak1->bak2->bak3 and copies the current (valid) save to bak1.
func backup_now() -> void:
	_last_backup_unix = Time.get_unix_time_from_system()
	if _read_dict(path).is_empty():
		return   # never rotate a corrupt/missing file over good backups
	for i in range(BACKUP_COUNT, 1, -1):
		if FileAccess.file_exists(_bak(i - 1)):
			DirAccess.copy_absolute(_bak(i - 1), _bak(i))
	DirAccess.copy_absolute(path, _bak(1))


func list_backups() -> Array:
	var out: Array = []
	for i in range(1, BACKUP_COUNT + 1):
		if FileAccess.file_exists(_bak(i)):
			out.append({"name": "bak%d" % i, "path": _bak(i),
				"modified": FileAccess.get_modified_time(_bak(i))})
	return out


func export_to(out_path: String) -> bool:
	var d := _read_dict(path)
	if d.is_empty():
		return false
	var dir := out_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	return true


func import_from(in_path: String) -> bool:
	var d := _read_dict(in_path)
	if d.is_empty():
		return false
	backup_now()
	return save_doc(d)
