class_name AsyncSlot
extends RefCounted

var _task_id: int = -1
var _result: Variant = null


func start(job: Callable) -> void:
	clear()
	if not job.is_valid():
		return
	_task_id = WorkerThreadPool.add_task(_run.bind(job))


func take() -> Variant:
	if _task_id == -1:
		return null
	WorkerThreadPool.wait_for_task_completion(_task_id)
	var result: Variant = _result
	_reset()
	return result


func clear() -> void:
	if _task_id == -1:
		return
	WorkerThreadPool.wait_for_task_completion(_task_id)
	_reset()


func _reset() -> void:
	_task_id = -1
	_result = null


func _run(job: Callable) -> void:
	_result = job.call()
