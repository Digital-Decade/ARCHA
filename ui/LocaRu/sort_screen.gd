class_name SortScreen
extends Control

var _session: RankSession = RankSession.new()
var _thumb_cache: ThumbCache = ThumbCache.new()
var _thumb_workers: ThumbWorkers = ThumbWorkers.new()
var _prefetch: AsyncSlot = AsyncSlot.new()
var _browse_dirty: bool = true


func _ready() -> void:
	_thumb_workers.set_job(_load_thumb)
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
	%SkipButton.disabled = true
	if not _session.open_folder(folder_path):
		%UndoButton.disabled = true
		%StatusLabel.text = "Need at least 2 images"
		return
	_browse_dirty = true
	_update_status()
	_show_next_pair()
	if %ImageBrowserView.visible:
		_refresh_browse_if_dirty()


func _on_pair_picked(winner_id: String, loser_id: String) -> void:
	var times: Dictionary = _session.record_pick(winner_id, loser_id)
	var t_pair: int = Time.get_ticks_usec()
	_browse_dirty = true
	_update_status()
	_show_next_pair()
	print("io: %.1f ms | solve: %.1f ms | next_pair: %.1f ms" % [
		times["io_ms"], times["solve_ms"], (Time.get_ticks_usec() - t_pair) / 1000.0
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
		_build_browser_entries(), _thumb_cache, _thumb_workers.queue
	)
	print("browse rebuild: %.1f ms" % [(Time.get_ticks_usec() - t0) / 1000.0])
	_browse_dirty = false


func _build_browser_entries() -> Array[Dictionary]:
	var sorted: Array[ItemBelief] = _session.sorted_items()
	var entries: Array[Dictionary] = []
	for i in sorted.size():
		var item: ItemBelief = sorted[i]
		entries.append({
			"id": item.id,
			"path": _session.path_for(item.id),
			"label": "#%d | %.2f" % [i + 1, item.score],
		})
	return entries


func _on_browse_item_selected(item_id: String) -> void:
	var ranked: Dictionary = _session.find_ranked_item(item_id)
	if ranked.is_empty():
		return
	var item: ItemBelief = ranked["item"] as ItemBelief
	var caption: String = "#%d | %s | score: %.3f" % [ranked["rank"], item.id, item.score]
	%ImagePreviewOverlay.show_item(str(ranked["path"]), caption)


func _on_undo_pressed() -> void:
	if not _session.can_undo():
		return
	_prefetch.clear()
	var restored_pair: Array[String] = _session.undo_last()
	_browse_dirty = true
	_update_status()
	if restored_pair.size() == 2:
		_show_pair(restored_pair[0], restored_pair[1])
	else:
		_show_next_pair()


func _on_skip_pressed() -> void:
	if not _session.skip_current():
		return
	_show_next_pair()


func _show_pair(left_id: String, right_id: String) -> void:
	var img_l: Image = ImageFolderLoader.load_image(_session.path_for(left_id), 0)
	var img_r: Image = ImageFolderLoader.load_image(_session.path_for(right_id), 0)
	_display_pair(left_id, right_id, img_l, img_r)


func _display_pair(left_id: String, right_id: String, img_l: Image, img_r: Image) -> void:
	_session.set_current_pair(left_id, right_id)
	var tex_l: Texture2D = ImageTexture.create_from_image(img_l) if img_l != null else null
	var tex_r: Texture2D = ImageTexture.create_from_image(img_r) if img_r != null else null
	%PairCompareView.show_pair(left_id, tex_l, right_id, tex_r)
	%SkipButton.disabled = false
	_queue_prefetch()


func _queue_prefetch() -> void:
	var next_pair: Array[String] = _session.pick_next_pair()
	if next_pair.size() < 2:
		_prefetch.clear()
		return
	var path_a: String = _session.path_for(next_pair[0])
	var path_b: String = _session.path_for(next_pair[1])
	_prefetch.start(_decode_pair.bind(next_pair, path_a, path_b))


func _show_next_pair() -> void:
	var next_raw: Variant = _prefetch.take()
	if next_raw is Dictionary:
		var next: Dictionary = next_raw as Dictionary
		var p: Array[String] = next["pair"]
		if not _session.is_skipped(p[0], p[1]):
			_display_pair(p[0], p[1], next["img_a"], next["img_b"])
			return
	var pair: Array[String] = _session.pick_next_pair()
	if pair.is_empty():
		_session.clear_current_pair()
		%SkipButton.disabled = true
		%StatusLabel.text = "No unskipped pair found"
		return
	_show_pair(pair[0], pair[1])


func _update_status() -> void:
	%StatusLabel.text = "%d images | %d comparisons" % [
		_session.item_count(), _session.comparison_count()
	]
	%UndoButton.disabled = not _session.can_undo()


static func _decode_pair(pair: Array[String], path_a: String, path_b: String) -> Dictionary:
	return {
		"pair": pair,
		"img_a": ImageFolderLoader.load_image(path_a, 0),
		"img_b": ImageFolderLoader.load_image(path_b, 0),
	}


static func _load_thumb(file_path: String) -> Image:
	return ImageFolderLoader.load_image(file_path, ThumbCache.BASE_THUMB_SIZE)
