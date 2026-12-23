class_name ThumbWorkers
extends RefCounted

signal decoded(key: String, result: Variant)

const MAX_WORKERS: int = 3

var queue: ThumbQueue = ThumbQueue.new()
var _job: Callable
var _running_ids: Array[int] = []
var _active_count: int = 0
var _generation: int = 0
var _done_mutex: Mutex = Mutex.new()
var _done: Array[Dictionary] = []


func _init(job: Callable = Callable()) -> void:
	_job = job


func set_job(job: Callable) -> void:
	_job = job


func dispatch() -> void:
	if not _job.is_valid():
		return
	while _active_count < MAX_WORKERS:
		var key: String = queue.pop_next()
		if key.is_empty():
			return
		_active_count += 1
		var task_id: int = WorkerThreadPool.add_task(
			_worker_run.bind(key, _generation)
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
	_done_mutex.lock()
	_done.clear()
	_done_mutex.unlock()


func _worker_run(key: String, gen: int) -> void:
	var result: Variant = _job.call(key)
	_done_mutex.lock()
	_done.append({"gen": gen, "key": key, "result": result})
	_done_mutex.unlock()


func _on_finished(key: String, result: Variant, gen: int) -> void:
	_active_count = maxi(0, _active_count - 1)
	var remaining: Array[int] = []
	for task_id in _running_ids:
		if WorkerThreadPool.is_task_completed(task_id):
			WorkerThreadPool.wait_for_task_completion(task_id)
		else:
			remaining.append(task_id)
	_running_ids = remaining
	if gen == _generation:
		queue.mark_done(key)
		decoded.emit(key, result)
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

		_on_finished(item["key"], item["result"], item["gen"])
		if Time.get_ticks_usec() - t0 >= budget_usec:
			break
