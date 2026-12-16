extends Node
## Atomic JSON Save/Load system (Schema v2) with:
## - Temp file + flush + atomic rename (prevents corrupt saves if Android kills app mid-write)
## - Automatic .bak backup & self-healing recovery if primary save is damaged
## - Manual Export/Import backup file support so players never lose long careers

const SAVE_DIR: String = "user://saves"
const SAVE_PATH: String = "user://saves/pitch_life_demo.json"
const SAVE_TMP_PATH: String = "user://saves/pitch_life_demo.json.tmp"
const SAVE_BAK_PATH: String = "user://saves/pitch_life_demo.json.bak"
const EXPORT_BACKUP_PATH: String = "user://saves/pitch_life_backup_export.json"
const SCHEMA_VERSION: int = 2

var last_load_recovered_from_backup: bool = false
var last_error: String = ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if has_node("/root/GameState") and get_node("/root/GameState").is_active:
			save_game()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_BAK_PATH)


func has_export_backup() -> bool:
	return FileAccess.file_exists(EXPORT_BACKUP_PATH)


func save_game() -> bool:
	last_error = ""
	if not has_node("/root/GameState"):
		last_error = "GameState unavailable"
		return false
	var gs: Node = get_node("/root/GameState")
	if not gs.is_active:
		last_error = "No active career"
		return false
	var payload_dict: Dictionary = gs.to_dict()
	payload_dict["schema_version"] = SCHEMA_VERSION
	payload_dict["saved_unix"] = int(Time.get_unix_time_from_system())
	return _write_atomic(SAVE_PATH, payload_dict, true)


func _write_atomic(dest_path: String, data: Dictionary, maintain_backup: bool) -> bool:
	var dir_err: Error = DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		last_error = "Cannot create save directory"
		return false

	var tmp_path: String = dest_path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		last_error = "Could not open temp file for writing"
		push_error("SaveManager: Could not open %s for writing" % tmp_path)
		return false
	var json_str: String = JSON.stringify(data, "\t")
	file.store_string(json_str)
	file.flush()
	file.close()

	# Verify temp file parses back cleanly before replacing live save
	if _read_and_parse_json(tmp_path).is_empty():
		last_error = "Temp save verification failed"
		DirAccess.remove_absolute(tmp_path)
		return false

	if maintain_backup and FileAccess.file_exists(dest_path):
		# Only overwrite .bak if current primary save is valid JSON
		if not _read_and_parse_json(dest_path).is_empty():
			DirAccess.copy_absolute(dest_path, SAVE_BAK_PATH)

	var ren_err: Error = DirAccess.rename_absolute(tmp_path, dest_path)
	if ren_err != OK:
		# Fallback on filesystems where rename over existing fails: copy then remove tmp
		var cp_err: Error = DirAccess.copy_absolute(tmp_path, dest_path)
		DirAccess.remove_absolute(tmp_path)
		if cp_err != OK:
			last_error = "Atomic replace failed"
			return false
	return true


func _read_and_parse_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	if text.strip_edges() == "":
		return {}
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data as Dictionary


func load_game() -> bool:
	last_load_recovered_from_backup = false
	last_error = ""
	if not has_node("/root/GameState"):
		last_error = "GameState unavailable"
		return false

	var data: Dictionary = _read_and_parse_json(SAVE_PATH)
	if data.is_empty() and FileAccess.file_exists(SAVE_BAK_PATH):
		data = _read_and_parse_json(SAVE_BAK_PATH)
		if not data.is_empty():
			last_load_recovered_from_backup = true
			# Heal primary save from valid backup immediately
			_write_atomic(SAVE_PATH, data, false)

	if data.is_empty():
		last_error = "Save file missing or unreadable"
		return false

	var migrated: Dictionary = _migrate_schema(data)
	return get_node("/root/GameState").from_dict(migrated)


func _migrate_schema(data: Dictionary) -> Dictionary:
	var ver: int = int(data.get("schema_version", 1))
	if ver < 2:
		data["schema_version"] = SCHEMA_VERSION
	return data


func export_save_json() -> String:
	if not has_node("/root/GameState") or not get_node("/root/GameState").is_active:
		return ""
	var d: Dictionary = get_node("/root/GameState").to_dict()
	d["schema_version"] = SCHEMA_VERSION
	d["exported_unix"] = int(Time.get_unix_time_from_system())
	return JSON.stringify(d, "\t")


func export_backup_file() -> Dictionary:
	if not save_game():
		return {"ok": false, "message": "ไม่สามารถบันทึกไฟล์ก่อนสำรองได้"}
	var d: Dictionary = _read_and_parse_json(SAVE_PATH)
	if d.is_empty():
		return {"ok": false, "message": "ไม่พบข้อมูลเซฟสำหรับสำรอง"}
	if not _write_atomic(EXPORT_BACKUP_PATH, d, false):
		return {"ok": false, "message": "เขียนไฟล์สำรองไม่สำเร็จ"}
	return {
		"ok": true,
		"path": EXPORT_BACKUP_PATH,
		"message": "สำรองไฟล์เซฟสำเร็จ! เก็บไว้ที่ %s" % EXPORT_BACKUP_PATH,
	}


func import_backup_file() -> Dictionary:
	var d: Dictionary = _read_and_parse_json(EXPORT_BACKUP_PATH)
	if d.is_empty():
		return {"ok": false, "message": "ไม่พบไฟล์สำรอง หรือไฟล์สำรองเสียหาย"}
	return import_save_json(JSON.stringify(d))


func import_save_json(json_text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "message": "รูปแบบไฟล์เซฟไม่ถูกต้อง"}
	var data: Dictionary = _migrate_schema(parsed as Dictionary)
	if not data.has("role") or not data.has("current_club_id"):
		return {"ok": false, "message": "ข้อมูลเซฟไม่สมบูรณ์"}
	if not has_node("/root/GameState"):
		return {"ok": false, "message": "ไม่พบระบบ GameState"}
	var ok: bool = get_node("/root/GameState").from_dict(data)
	if not ok:
		return {"ok": false, "message": "โหลดข้อมูลจากไฟล์สำรองไม่สำเร็จ"}
	_write_atomic(SAVE_PATH, data, true)
	return {"ok": true, "message": "กู้คืนเซฟจากไฟล์สำรองสำเร็จ!"}


func delete_save() -> void:
	for p: String in [SAVE_PATH, SAVE_TMP_PATH, SAVE_BAK_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
