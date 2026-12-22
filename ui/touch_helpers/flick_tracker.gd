class_name FlickTracker
extends RefCounted

const SAMPLE_WINDOW_SEC: float = 0.10
const MIN_SAMPLE_DT_SEC: float = 0.016
const MAX_SAMPLE_SPAN_SEC: float = 0.15
const DRAG_PAUSE_SEC: float = 0.10
const CHAIN_WINDOW_SEC: float = 0.30
const CHAIN_KEEP: float = 0.8
const STOP_COAST_SPEED: float = 50.0
const MAX_VELOCITY: float = 12000.0

var _samples: Array[Vector2] = []
var _down_usec: int = 0
var _last_rel_y: float = 0.0
var _prev_vel: float = 0.0


func begin(pos_y: float, prev_vel: float) -> void:
	_down_usec = Time.get_ticks_usec()
	_prev_vel = prev_vel
	_last_rel_y = 0.0
	_samples.clear()
	push(pos_y, 0.0)


func push(pos_y: float, rel_y: float) -> float:
	var now: float = _now_sec()
	var dy: float = 0.0 if _samples.is_empty() else pos_y - _samples[-1].y
	_samples.append(Vector2(now, pos_y))
	while _samples.size() > 2 and now - _samples[0].x > SAMPLE_WINDOW_SEC:
		_samples.pop_front()
	_last_rel_y = rel_y
	return dy


func release() -> float:
	var vel: float = _raw_velocity()
	var can_chain: bool = (
		_now_sec() <= CHAIN_WINDOW_SEC
		and absf(_prev_vel) > STOP_COAST_SPEED
		and absf(vel) > STOP_COAST_SPEED
		and signf(_prev_vel) == signf(vel)
	)
	if can_chain:
		vel = _prev_vel * CHAIN_KEEP + vel
	return clampf(vel, -MAX_VELOCITY, MAX_VELOCITY)


func _now_sec() -> float:
	return (Time.get_ticks_usec() - _down_usec) / 1000000.0


func _raw_velocity() -> float:
	if _samples.size() < 2:
		return 0.0
	var newest: Vector2 = _samples[-1]
	if _now_sec() - newest.x > DRAG_PAUSE_SEC:
		return 0.0
	var dt: float = newest.x - _samples[0].x
	if dt > MAX_SAMPLE_SPAN_SEC:
		return -_last_rel_y / MIN_SAMPLE_DT_SEC
	return -(newest.y - _samples[0].y) / maxf(dt, MIN_SAMPLE_DT_SEC)
