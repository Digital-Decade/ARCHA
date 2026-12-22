class_name ThumbQueue
extends RefCounted

signal work_added

var _urgent: Array[String] = []
var _backlog: Array[String] = []
var _in_flight: Dictionary = {}
var _finished: Dictionary = {}


func set_urgent(paths: Array[String]) -> void:
	_urgent.clear()
	for path in paths:
		if not path.is_empty() and not _in_flight.has(path) and not _finished.has(path):
			_urgent.append(path)
	if not _urgent.is_empty():
		work_added.emit()


func set_backlog(paths: Array[String]) -> void:
	_backlog.clear()
	for path in paths:
		if not path.is_empty() and not _in_flight.has(path) and not _finished.has(path):
			_backlog.append(path)
	if not _backlog.is_empty():
		work_added.emit()


func pop_next() -> String:
	for src in [_urgent, _backlog]:
		while not src.is_empty():
			var path: String = str(src.pop_front())
			if not path.is_empty() and not _in_flight.has(path) and not _finished.has(path):
				_in_flight[path] = true
				return path
	return ""


func mark_done(path: String) -> void:
	_in_flight.erase(path)
	_finished[path] = true


func clear() -> void:
	_urgent.clear()
	_backlog.clear()
	_in_flight.clear()
	_finished.clear()
