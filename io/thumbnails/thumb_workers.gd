class_name ThumbWorkers
extends RefCounted

signal decoded(file_path: String, img: Image)

const MAX_WORKERS: int = 3

var queue: ThumbQueue = ThumbQueue.new()
var _running_ids: Array[int] = []
var _active_count: int = 0
var _generation: int = 0
var _done_mutex: Mutex = Mutex.new()
var _done: Array[Dictionary] = []


func dispatch() -> void:
	while _active_count < MAX_WORKERS:
		var path: String = queue.pop_next()
		if path.is_empty():
			return
		_active_count += 1
		var task_id: int = WorkerThreadPool.add_task(
			_worker_decode.bind(path, _generation)
		)
		_running_ids.append(task_id)


func invalidate() -> void:
	_generation += 1


func shutdown() -> void:
	_generation += 1
	queue.clear()
	for task_id in _running_ids:
		WorkerThreadPool.wait_for_task_completion(task_id)
	_running_ids.clear()
	_active_count = 0


func _worker_decode(file_path: String, gen: int) -> void:
	var img: Image = ImageFolderLoader.load_image(file_path, ThumbCache.BASE_THUMB_SIZE)
	_done_mutex.lock()
	_done.append({"gen": gen, "path": file_path, "image": img})
	_done_mutex.unlock()


func _on_finished(file_path: String, img: Image, gen: int) -> void:
	_active_count = maxi(0, _active_count - 1)
	var remaining: Array[int] = []
	for task_id in _running_ids:
		if WorkerThreadPool.is_task_completed(task_id):
			WorkerThreadPool.wait_for_task_completion(task_id)
		else:
			remaining.append(task_id)
	_running_ids = remaining
	if gen == _generation:
		queue.mark_done(file_path)
		decoded.emit(file_path, img)
	dispatch()


func poll_done(max_items: int = 4, budget_usec: int = 2000) -> void:
	var t0: int = Time.get_ticks_usec()
	for _i in max_items:
		_done_mutex.lock()
		if _done.is_empty():
			_done_mutex.unlock()
			break
		var item: Dictionary = _done.pop_front()
		_done_mutex.unlock()

		_on_finished(item["path"], item["image"], item["gen"])
		if Time.get_ticks_usec() - t0 >= budget_usec:
			break
