class_name ImageBrowserView
extends ItemList

signal image_selected(item_id: String)

const TILE_WIDTH: int = 152
const PLACEHOLDER: Texture2D = preload("res://ui/assets/icon.svg")

var _scroller: TouchScroller = TouchScroller.new()
var _thumb_cache: ThumbCache
var _thumb_queue: ThumbQueue
var _item_idx_by_path: Dictionary = {}
var _priorities_dirty: bool = false


func _ready() -> void:
	max_columns = 0
	same_column_width = true
	fixed_column_width = TILE_WIDTH
	icon_mode = ItemList.ICON_MODE_TOP
	fixed_icon_size = Vector2i(ThumbCache.BASE_THUMB_SIZE, ThumbCache.BASE_THUMB_SIZE)
	get_v_scroll_bar().custom_minimum_size.x = 28.0
	get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _priorities_dirty = true)
	resized.connect(func() -> void: _priorities_dirty = true)
	_scroller.tapped.connect(func(pos: Vector2) -> void:
		var idx: int = get_item_at_position(pos, true)
		if idx >= 0:
			image_selected.emit(str(get_item_metadata(idx)["id"]))
	)
	item_selected.connect(func(idx: int) -> void:
		deselect_all()
		image_selected.emit(str(get_item_metadata(idx)["id"]))
	)


func _process(_delta: float) -> void:
	_scroller.step(get_v_scroll_bar(), visible)
	if not _priorities_dirty or not visible or _thumb_queue == null or item_count == 0:
		return
	if size.y <= 0.0 or get_item_rect(0).size == Vector2.ZERO:
		return
	_priorities_dirty = false
	_thumb_queue.set_urgent(collect_paths(TILE_WIDTH))


func _gui_input(event: InputEvent) -> void:
	if _scroller.handle_event(event, get_v_scroll_bar()):
		accept_event()


func update_grid(
	sorted_items: Array[ItemBelief],
	paths_by_id: Dictionary,
	thumb_cache: ThumbCache,
	thumb_queue: ThumbQueue
) -> void:
	_scroller.reset()
	_thumb_cache = thumb_cache
	_thumb_queue = thumb_queue
	_item_idx_by_path.clear()
	clear()
	var all_paths: Array[String] = []
	for i in sorted_items.size():
		var item: ItemBelief = sorted_items[i]
		var path: String = str(paths_by_id.get(item.id, ""))
		var tex: Texture2D = _thumb_cache.get_thumb(path)
		var idx: int = add_item("#%d | %.2f" % [i + 1, item.score], tex if tex != null else PLACEHOLDER)
		set_item_metadata(idx, {"id": item.id, "path": path})
		if not path.is_empty():
			_item_idx_by_path[path] = idx
			all_paths.append(path)
	_priorities_dirty = true
	_thumb_queue.set_backlog(all_paths)


func apply_ready_thumb(path: String) -> void:
	if _thumb_cache == null:
		return
	var idx: int = int(_item_idx_by_path.get(path, -1))
	if idx < 0 or idx >= item_count:
		return
	var tex: Texture2D = _thumb_cache.get_thumb(path)
	if tex != null:
		set_item_icon(idx, tex)


func collect_paths(col_width: int) -> Array[String]:
	var paths: Array[String] = []
	var first_idx: int = get_item_at_position(Vector2(4.0, 4.0), false)
	var last_idx: int = get_item_at_position(Vector2(size.x - 4.0, size.y - 4.0), false)
	if first_idx < 0 or last_idx < 0:
		return paths
	if last_idx < first_idx:
		var tmp: int = first_idx
		first_idx = last_idx
		last_idx = tmp
	_append_range(paths, first_idx, last_idx)
	var cols: int = maxi(1, int(size.x / float(col_width)) + 1)
	_append_range(paths, last_idx + 1, mini(item_count - 1, last_idx + cols))
	_append_range(paths, maxi(0, first_idx - cols), first_idx - 1)
	return paths


func _append_range(out: Array[String], start_idx: int, end_idx: int) -> void:
	for idx in range(start_idx, end_idx + 1):
		var path: String = str(get_item_metadata(idx)["path"])
		if not path.is_empty():
			out.append(path)
