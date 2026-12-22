class_name SortScreen
extends Control

const WARM_EPOCHS: int = 15

var _state: SolverState = SolverState.new()
var _paths_by_id: Dictionary = {}
var _items_by_id: Dictionary = {}
var _folder: String = ""
var _thumb_cache: ThumbCache = ThumbCache.new()
var _thumb_workers: ThumbWorkers = ThumbWorkers.new()
var _browse_dirty: bool = true
var _skipped: Dictionary = {}
var _current_pair: Array[String] = []
var _comp_counts: Dictionary = {}
var _prefetch: PairPrefetch = PairPrefetch.new()


func _ready() -> void:
	_thumb_workers.queue.work_added.connect(_thumb_workers.dispatch)
	_thumb_workers.decoded.connect(_thumb_cache.store_image)
	_thumb_cache.thumb_ready.connect(%ImageBrowserView.apply_ready_thumb)
	%OpenFolderButton.pressed.connect(func() -> void: %FolderDialog.popup_centered_ratio(0.8))
	%ModeButton.pressed.connect(_toggle_mode)
	%FolderDialog.dir_selected.connect(_on_folder_selected)
	%PairCompareView.pair_picked.connect(_on_pair_picked)
	%ImageBrowserView.image_selected.connect(_on_browse_item_selected)
	%PairCompareView.visible = true
	%ImageBrowserView.visible = false
	%ModeButton.text = "Browse"
	%StatusLabel.text = "Pick a folder of images"
	%UndoButton.pressed.connect(_on_undo_pressed)
	%SkipButton.pressed.connect(_on_skip_pressed)
	%UndoButton.disabled = true
	%SkipButton.disabled = true


func _exit_tree() -> void:
	_thumb_workers.shutdown()
	_prefetch.clear()


func _process(_delta: float) -> void:
	_thumb_workers.poll_done()


func _on_folder_selected(folder_path: String) -> void:
	_thumb_workers.invalidate()
	_prefetch.clear()
	_thumb_cache.clear()
	_thumb_workers.queue.clear()
	_folder = folder_path
	_state = SolverState.new()
	_paths_by_id.clear()
	_items_by_id.clear()
	for path in ImageFolderLoader.list_image_paths(folder_path):
		var id: String = path.get_file()
		_paths_by_id[id] = path
		var item: ItemBelief = ItemBelief.new()
		item.id = id
		_state.items.append(item)
		_items_by_id[id] = item
	_skipped.clear()
	_current_pair.clear()
	%SkipButton.disabled = true
	if _state.items.size() < 2:
		%StatusLabel.text = "Need at least 2 images"
		return
	_skipped = ComparisonStore.load_skips(_folder)
	_state.comparisons = ComparisonStore.load_comparisons(_folder)
	_comp_counts = PairPicker.build_counts(_state.comparisons)
	BtSolver.solve(_state, SolverConfig.new(), _items_by_id)
	_browse_dirty = true
	_update_status()
	_show_next_pair()
	if %ImageBrowserView.visible:
		_refresh_browse_if_dirty()


func _on_pair_picked(winner_id: String, loser_id: String) -> void:
	var comp: Comparison = Comparison.new()
	comp.winner_id = winner_id
	comp.loser_id = loser_id
	var t0: int = Time.get_ticks_usec()
	_state.comparisons.append(comp)
	ComparisonStore.save_comparisons(_folder, _state.comparisons)
	_comp_counts[winner_id] = int(_comp_counts.get(winner_id, 0)) + 1
	_comp_counts[loser_id] = int(_comp_counts.get(loser_id, 0)) + 1
	var t1: int = Time.get_ticks_usec()
	var warm: SolverConfig = SolverConfig.new()
	warm.epochs = WARM_EPOCHS
	BtSolver.solve(_state, warm, _items_by_id)
	var t2: int = Time.get_ticks_usec()
	_browse_dirty = true
	_update_status()
	_show_next_pair()
	print("io: %.1f ms | solve: %.1f ms | next_pair: %.1f ms" % [
		(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (Time.get_ticks_usec() - t2) / 1000.0
	])


func _toggle_mode() -> void:
	var browse: bool = not %ImageBrowserView.visible
	%PairCompareView.visible = not browse
	%ImageBrowserView.visible = browse
	%ModeButton.text = "Rank" if browse else "Browse"
	%UndoButton.visible = not browse
	%SkipButton.visible = not browse
	if browse:
		_refresh_browse_if_dirty()


func _refresh_browse_if_dirty() -> void:
	if not _browse_dirty:
		return
	var t0: int = Time.get_ticks_usec()
	%ImageBrowserView.update_grid(
		_sorted_items(), _paths_by_id, _thumb_cache, _thumb_workers.queue
	)
	print("browse rebuild: %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0])
	_browse_dirty = false


func _on_browse_item_selected(item_id: String) -> void:
	var sorted: Array[ItemBelief] = _sorted_items()
	for i in sorted.size():
		if sorted[i].id == item_id:
			%ImagePreviewOverlay.show_item(str(_paths_by_id.get(item_id, "")), i + 1, sorted[i])
			return


func _sorted_items() -> Array[ItemBelief]:
	var sorted: Array[ItemBelief] = _state.items.duplicate()
	sorted.sort_custom(func(a: ItemBelief, b: ItemBelief) -> bool: return a.score > b.score)
	return sorted


func _on_undo_pressed() -> void:
	_prefetch.clear()
	if _state.comparisons.is_empty():
		return
	var undone: Comparison = _state.comparisons.pop_back()
	ComparisonStore.save_comparisons(_folder, _state.comparisons)
	_comp_counts = PairPicker.build_counts(_state.comparisons)
	for item in _state.items:
		item.score = 0.0
	BtSolver.solve(_state, SolverConfig.new(), _items_by_id)
	_browse_dirty = true
	_update_status()
	if _paths_by_id.has(undone.winner_id) and _paths_by_id.has(undone.loser_id):
		_show_pair(undone.winner_id, undone.loser_id)
	else:
		_show_next_pair()


func _on_skip_pressed() -> void:
	if _current_pair.size() < 2:
		return
	var a: String = _current_pair[0]
	var b: String = _current_pair[1]
	_skipped[Comparison.pair_key(a, b)] = [a, b] if a < b else [b, a]
	ComparisonStore.save_skips(_folder, _skipped)
	_show_next_pair()


func _show_pair(left_id: String, right_id: String) -> void:
	var img_l: Image = ImageFolderLoader.load_image(str(_paths_by_id.get(left_id, "")), 0)
	var img_r: Image = ImageFolderLoader.load_image(str(_paths_by_id.get(right_id, "")), 0)
	_display_pair(left_id, right_id, img_l, img_r)


func _display_pair(left_id: String, right_id: String, img_l: Image, img_r: Image) -> void:
	_current_pair = [left_id, right_id]
	var tex_l: Texture2D = ImageTexture.create_from_image(img_l) if img_l != null else null
	var tex_r: Texture2D = ImageTexture.create_from_image(img_r) if img_r != null else null
	%PairCompareView.show_pair(left_id, tex_l, right_id, tex_r)
	%SkipButton.disabled = false
	_queue_prefetch()


func _queue_prefetch() -> void:
	var next_pair: Array[String] = PairPicker.pick(_state.items, _comp_counts, _skipped)
	if next_pair.size() < 2:
		_prefetch.clear()
		return
	_prefetch.start(
		next_pair,
		str(_paths_by_id.get(next_pair[0], "")),
		str(_paths_by_id.get(next_pair[1], ""))
	)


func _show_next_pair() -> void:
	var next: Dictionary = _prefetch.take()
	if not next.is_empty():
		var p: Array[String] = next["pair"]
		if not _skipped.has(Comparison.pair_key(p[0], p[1])):
			_display_pair(p[0], p[1], next["img_a"], next["img_b"])
			return
	var pair: Array[String] = PairPicker.pick(_state.items, _comp_counts, _skipped)
	if pair.is_empty():
		_current_pair.clear()
		%SkipButton.disabled = true
		%StatusLabel.text = "No unskipped pair found"
		return
	_show_pair(pair[0], pair[1])


func _update_status() -> void:
	%StatusLabel.text = "%d images | %d comparisons" % [
		_state.items.size(), _state.comparisons.size()
	]
	%UndoButton.disabled = _state.comparisons.is_empty()
