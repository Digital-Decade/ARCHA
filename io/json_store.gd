class_name JsonStore
extends RefCounted


static func ensure_dir(dir_path: String) -> bool:
	if dir_path.is_empty():
		return false
	if DirAccess.make_dir_recursive_absolute(dir_path) != OK:
		push_warning("Could not create directory: " + dir_path)
		return false
	return true


static func read_json(path: String) -> Variant:
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_warning("Could not read JSON file: " + path)
		return null
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_warning("Invalid JSON file: " + path)
	return parsed


static func write_json(path: String, data: Variant, indent: String = "") -> bool:
	if path.is_empty():
		return false
	if not ensure_dir(path.get_base_dir()):
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write JSON file: " + path)
		return false
	file.store_string(JSON.stringify(data, indent))
	file.close()
	return true
