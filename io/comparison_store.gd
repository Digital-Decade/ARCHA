class_name ComparisonStore
extends RefCounted

const META_DIR: String = ".LocaRu"
const COMPARISONS_FILE: String = "comparisons.json"
const SKIPS_FILE: String = "skips.json"
const LEGACY_RELATIONAL_FILE: String = "Relational comparisons.json"
const SCHEMA_VERSION: int = 1


static func save_comparisons(folder_path: String, comparisons: Array[Comparison]) -> void:
	if folder_path.is_empty():
		return
	var entries: Array[Dictionary] = []
	for comp in comparisons:
		entries.append(_comp_to_dict(comp))
	var payload: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"comparisons": entries,
	}
	JsonStore.write_json(_meta_path(folder_path, COMPARISONS_FILE), payload)


static func load_comparisons(folder_path: String) -> Array[Comparison]:
	if folder_path.is_empty():
		return []
	var current_path: String = _meta_path(folder_path, COMPARISONS_FILE)
	if FileAccess.file_exists(current_path):
		return _load_current_comparisons(current_path)
	var legacy_path: String = _meta_path(folder_path, LEGACY_RELATIONAL_FILE)
	if FileAccess.file_exists(legacy_path):
		return _load_legacy_relational(legacy_path)
	return []


static func load_skips(folder_path: String) -> Dictionary:
	var out: Dictionary = {}
	if folder_path.is_empty():
		return out
	var parsed: Variant = JsonStore.read_json(_meta_path(folder_path, SKIPS_FILE))
	if not (parsed is Array):
		return out
	for entry in parsed:
		if entry is Array and entry.size() == 2:
			var a: String = str(entry[0])
			var b: String = str(entry[1])
			out[Comparison.pair_key(a, b)] = [a, b] if a < b else [b, a]
	return out


static func save_skips(folder_path: String, skips: Dictionary) -> void:
	if folder_path.is_empty():
		return
	JsonStore.write_json(_meta_path(folder_path, SKIPS_FILE), skips.values())


static func _meta_path(folder_path: String, file_name: String) -> String:
	return folder_path.path_join(META_DIR).path_join(file_name)


static func _load_current_comparisons(path: String) -> Array[Comparison]:
	var result: Array[Comparison] = []
	var parsed: Variant = JsonStore.read_json(path)
	if not (parsed is Dictionary):
		return result
	var raw_list: Variant = parsed.get("comparisons", [])
	if not (raw_list is Array):
		return result
	for entry in raw_list:
		var comp: Comparison = _dict_to_comp(entry)
		if comp != null:
			result.append(comp)
	return result


static func _load_legacy_relational(path: String) -> Array[Comparison]:
	var result: Array[Comparison] = []
	var parsed: Variant = JsonStore.read_json(path)
	if not (parsed is Array):
		return result
	for entry in parsed:
		if entry is Array and entry.size() == 2:
			var comp: Comparison = Comparison.new()
			comp.winner_id = str(entry[0])
			comp.loser_id = str(entry[1])
			result.append(comp)
	return result


static func _comp_to_dict(comp: Comparison) -> Dictionary:
	return {
		"winner_id": comp.winner_id,
		"loser_id": comp.loser_id,
		"precision": comp.precision,
	}


static func _dict_to_comp(entry: Variant) -> Comparison:
	if not (entry is Dictionary):
		return null
	if not entry.has("winner_id") or not entry.has("loser_id"):
		return null
	var comp: Comparison = Comparison.new()
	comp.winner_id = str(entry["winner_id"])
	comp.loser_id = str(entry["loser_id"])
	comp.precision = float(entry.get("precision", 1.0))
	return comp
