class_name SaveManager
extends RefCounted

const SAVE_DIR: String = "user://saves"
const MAX_SLOTS: int = 4

static func get_slot_path(slot_idx: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot_idx]

static func has_save(slot_idx: int) -> bool:
	return FileAccess.file_exists(get_slot_path(slot_idx))

static func load_slot(slot_idx: int) -> Dictionary:
	var path := get_slot_path(slot_idx)
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	return {}

static func save_slot(slot_idx: int, data: Dictionary) -> void:
	if slot_idx < 0 or slot_idx >= MAX_SLOTS:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	var file := FileAccess.open(get_slot_path(slot_idx), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "\t"))

static func delete_slot(slot_idx: int) -> void:
	var path := get_slot_path(slot_idx)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func create_new_save(slot_idx: int, difficulty: int) -> Dictionary:
	var def_levels := {}
	var placed := {}
	for dt in GameData.DEFENSE_ORDER:
		def_levels[str(dt)] = 0
		placed[str(dt)] = 0
	var data := {
		"slot": slot_idx,
		"difficulty": difficulty,
		"wave": 1,
		"score": 0,
		"paperclips": GameData.INITIAL_PAPERCLIPS,
		"base_hp": GameData.INITIAL_BASE_HP,
		"auto_skip": false,
		"velocity_level": 0,
		"damage_level": 0,
		"defense_levels": def_levels,
		"placed_counts": placed,
		"grid_items": [],
	}
	save_slot(slot_idx, data)
	return data
