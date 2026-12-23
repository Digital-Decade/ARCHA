class_name AospFling
extends RefCounted

const DECEL_RATE: float = 2.3582018  # log(0.78) / log(0.9)
const INFLEXION: float = 0.35
const START_TENSION: float = 0.5
const P1: float = START_TENSION * INFLEXION
const P2: float = INFLEXION  # 1.0 - END_TENSION * (1.0 - INFLEXION) with END_TENSION = 1.0
const PHYS_BASE: float = 324.31376  # 9.80665 * 39.37 * 0.84
const FLING_FRICTION: float = 0.015
const MIN_VELOCITY: float = 50.0

var _start_pos: float = 0.0
var _distance: float = 0.0
var _duration_sec: float = 0.0
var _start_usec: int = 0


func start(start_pos: float, velocity: float) -> void:
	if absf(velocity) < MIN_VELOCITY:
		_start_pos = start_pos
		_distance = 0.0
		_duration_sec = 0.0
		return
	var dpi: float = maxf(96.0, float(DisplayServer.screen_get_dpi()))
	var decel: float = FLING_FRICTION * PHYS_BASE * dpi
	var l: float = log(INFLEXION * absf(velocity) / decel)
	var decel_m1: float = DECEL_RATE - 1.0
	_start_pos = start_pos
	_duration_sec = exp(l / decel_m1)
	_distance = signf(velocity) * decel * exp(DECEL_RATE / decel_m1 * l)
	_start_usec = Time.get_ticks_usec()


func stop() -> float:
	if _duration_sec <= 0.0:
		return 0.0
	var t: float = _progress()
	var vel: float = 0.0
	if t < 1.0:
		var t0: float = maxf(0.0, t - 0.005)
		var t1: float = minf(1.0, t + 0.005)
		vel = (_distance / _duration_sec) * (_spline_pos(t1) - _spline_pos(t0)) / (t1 - t0)
	_start_pos += _distance * _spline_pos(t)
	_distance = 0.0
	_duration_sec = 0.0
	return vel


func sample() -> float:
	if _duration_sec <= 0.0:
		return _start_pos + _distance
	var t: float = _progress()
	if t >= 1.0:
		_start_pos += _distance
		_distance = 0.0
		_duration_sec = 0.0
		return _start_pos
	return _start_pos + _distance * _spline_pos(t)


func is_active() -> bool:
	return _duration_sec > 0.0


func _progress() -> float:
	return clampf((Time.get_ticks_usec() - _start_usec) / 1000000.0 / _duration_sec, 0.0, 1.0)


static func _spline_pos(t: float) -> float:
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	var lo: float = 0.0
	var hi: float = 1.0
	var x: float = 0.0
	var c: float = 0.0
	for _i in 20:
		x = (lo + hi) * 0.5
		c = 3.0 * x * (1.0 - x)
		if c * ((1.0 - x) * P1 + x * P2) + x * x * x < t:
			lo = x
		else:
			hi = x
	x = (lo + hi) * 0.5
	c = 3.0 * x * (1.0 - x)
	return c * ((1.0 - x) * START_TENSION + x) + x * x * x
