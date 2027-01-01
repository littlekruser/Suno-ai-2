class_name SaveGame
extends RefCounted
## Writes and reads the save file. Always keeps the previous good save as a backup.

const VERSION := 1
static var dir := "user://saves"
static func file() -> String: return dir + "/slot1.json"
static func backup() -> String: return dir + "/slot1.backup.json"

static func exists() -> bool: return not read().is_empty()

static func write(data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	data.version = VERSION; data.saved_at = Time.get_datetime_string_from_system()
	var tmp := dir + "/slot1.new.json"; var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(data, " ")); f.close()
	if _parse(tmp).is_empty(): return false                     # never replace a good save with a broken one
	if not _parse(file()).is_empty(): DirAccess.copy_absolute(file(), backup())
	return DirAccess.rename_absolute(tmp, file()) == OK

static func read() -> Dictionary:
	var d := _parse(file())
	return d if not d.is_empty() else _parse(backup())

static func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK or not j.data is Dictionary: return {}
	var d: Dictionary = j.data
	if not (d.get("x") is float and d.get("y") is float and d.get("minutes") is float and d.get("version") is float): return {}
	return d if d.version <= VERSION else {}
