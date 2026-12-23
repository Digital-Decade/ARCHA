class_name RankSession
extends RefCounted

const WARM_EPOCHS: int = 15

var folder: String = ""
var state: SolverState = SolverState.new()
var _paths_by_id: Dictionary = {}
var _items_by_id: Dictionary = {}
var _comp_counts: Dictionary = {}
var _skipped: Dictionary = {}
var _current_pair: Array[String] = []


func open_folder(folder_path: String) -> bool:
	folder = folder_path
	state = SolverState.new()
	_paths_by_id.clear()
	_items_by_id.clear()
	_comp_counts.clear()
	_skipped.clear()
	_current_pair.clear()
	for path in ImageFolderLoader.list_image_paths(folder_path):
		var id: String = path.get_file()
		_paths_by_id[id] = path
		var item: ItemBelief = ItemBelief.new()
		item.id = id
		state.items.append(item)
		_items_by_id[id] = item
	if state.items.size() < 2:
		return false
	_skipped = ComparisonStore.load_skips(folder)
	state.comparisons = ComparisonStore.load_comparisons(folder)
	_comp_counts = PairPicker.build_counts(state.comparisons)
	BtSolver.solve(state, SolverConfig.new(), _items_by_id)
	return true


func record_pick(winner_id: String, loser_id: String) -> Dictionary:
	var comp: Comparison = Comparison.new()
	comp.winner_id = winner_id
	comp.loser_id = loser_id
	var t0: int = Time.get_ticks_usec()
	state.comparisons.append(comp)
	ComparisonStore.save_comparisons(folder, state.comparisons)
	_comp_counts[winner_id] = int(_comp_counts.get(winner_id, 0)) + 1
	_comp_counts[loser_id] = int(_comp_counts.get(loser_id, 0)) + 1
	var t1: int = Time.get_ticks_usec()
	var warm: SolverConfig = SolverConfig.new()
	warm.epochs = WARM_EPOCHS
	BtSolver.solve(state, warm, _items_by_id)
	var t2: int = Time.get_ticks_usec()
	return {"io_ms": (t1 - t0) / 1000.0, "solve_ms": (t2 - t1) / 1000.0}


func undo_last() -> Array[String]:
	if state.comparisons.is_empty():
		return []
	var undone: Comparison = state.comparisons.pop_back()
	ComparisonStore.save_comparisons(folder, state.comparisons)
	_comp_counts = PairPicker.build_counts(state.comparisons)
	for item in state.items:
		item.score = 0.0
	BtSolver.solve(state, SolverConfig.new(), _items_by_id)
	if _paths_by_id.has(undone.winner_id) and _paths_by_id.has(undone.loser_id):
		return [undone.winner_id, undone.loser_id]
	return []


func skip_current() -> bool:
	if _current_pair.size() < 2:
		return false
	var a: String = _current_pair[0]
	var b: String = _current_pair[1]
	_skipped[Comparison.pair_key(a, b)] = [a, b] if a < b else [b, a]
	ComparisonStore.save_skips(folder, _skipped)
	return true


func pick_next_pair() -> Array[String]:
	return PairPicker.pick(state.items, _comp_counts, _skipped)


func set_current_pair(left_id: String, right_id: String) -> void:
	_current_pair = [left_id, right_id]


func clear_current_pair() -> void:
	_current_pair.clear()


func is_skipped(a: String, b: String) -> bool:
	return _skipped.has(Comparison.pair_key(a, b))


func path_for(item_id: String) -> String:
	return str(_paths_by_id.get(item_id, ""))


func sorted_items() -> Array[ItemBelief]:
	var sorted: Array[ItemBelief] = state.items.duplicate()
	sorted.sort_custom(func(a: ItemBelief, b: ItemBelief) -> bool: return a.score > b.score)
	return sorted


func find_ranked_item(item_id: String) -> Dictionary:
	var sorted: Array[ItemBelief] = sorted_items()
	for i in sorted.size():
		if sorted[i].id == item_id:
			return {
				"rank": i + 1,
				"item": sorted[i],
				"path": path_for(item_id),
			}
	return {}


func item_count() -> int:
	return state.items.size()


func comparison_count() -> int:
	return state.comparisons.size()


func can_undo() -> bool:
	return not state.comparisons.is_empty()
