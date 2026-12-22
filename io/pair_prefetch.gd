class_name PairPrefetch
extends RefCounted

var _task_id: int = -1
var _pair: Array[String] = []
var _img_a: Image = null
var _img_b: Image = null


func start(pair: Array[String], path_a: String, path_b: String) -> void:
	clear()
	if pair.size() < 2:
		return
	_pair = pair
	_task_id = WorkerThreadPool.add_task(_decode.bind(path_a, path_b))


func take() -> Dictionary:
	if _task_id == -1:
		return {}
	WorkerThreadPool.wait_for_task_completion(_task_id)
	var result: Dictionary = {"pair": _pair, "img_a": _img_a, "img_b": _img_b}
	_reset()
	return result


func clear() -> void:
	if _task_id == -1:
		return
	WorkerThreadPool.wait_for_task_completion(_task_id)
	_reset()


func _reset() -> void:
	_task_id = -1
	_pair = []
	_img_a = null
	_img_b = null


func _decode(path_a: String, path_b: String) -> void:
	_img_a = ImageFolderLoader.load_image(path_a, 0)
	_img_b = ImageFolderLoader.load_image(path_b, 0)
