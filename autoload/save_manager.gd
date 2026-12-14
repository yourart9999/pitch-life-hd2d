extends Node
## JSON Save/Load system with automatic save when Android pauses/backgrounds the app.

const SAVE_DIR: String = "user://saves"
const SAVE_PATH: String = "user://saves/pitch_life_demo.json"


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if has_node("/root/GameState") and get_node("/root/GameState").is_active:
			save_game()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	if not has_node("/root/GameState"):
		return false
	var gs: Node = get_node("/root/GameState")
	if not gs.is_active:
		return false
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: Could not open %s for writing" % SAVE_PATH)
		return false
	var payload: String = JSON.stringify(gs.to_dict(), "\t")
	file.store_string(payload)
	file.close()
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	if not has_node("/root/GameState"):
		return false
	return get_node("/root/GameState").from_dict(parsed as Dictionary)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)
