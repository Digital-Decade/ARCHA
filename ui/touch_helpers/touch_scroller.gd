class_name TouchScroller
extends RefCounted

signal tapped(pos: Vector2)

enum State { IDLE, PRESSED, DRAGGING, SUPPRESSED }

const DRAG_THRESHOLD: float = 16.0
const STOP_COAST_SPEED: float = 50.0

var _fling: AospFling = AospFling.new()
var _tracker: FlickTracker = FlickTracker.new()
var _state: State = State.IDLE
var _touch_start: Vector2 = Vector2.ZERO
var _scroll_pos: float = 0.0


func handle_event(event: InputEvent, bar: VScrollBar) -> bool:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseMotion:
			return true
		if event is InputEventMouseButton:
			return (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if event is InputEventScreenTouch:
		return _on_touch(event as InputEventScreenTouch, bar)
	if event is InputEventScreenDrag:
		return _on_drag(event as InputEventScreenDrag, bar)
	return false


func step(bar: VScrollBar, active: bool) -> void:
	if _state != State.IDLE or not _fling.is_active():
		return
	if not active:
		_fling.stop()
		return
	var max_scroll: float = maxf(bar.min_value, bar.max_value - bar.page)
	var raw_pos: float = _fling.sample()
	_scroll_pos = clampf(raw_pos, bar.min_value, max_scroll)
	bar.value = _scroll_pos
	if raw_pos != _scroll_pos:
		_fling.stop()


func reset() -> void:
	_fling.stop()
	_state = State.IDLE


func _on_touch(event: InputEventScreenTouch, bar: VScrollBar) -> bool:
	if event.index != 0:
		return false
	if event.pressed:
		var prev_vel: float = _fling.stop()
		_tracker.begin(event.position.y, prev_vel)
		_touch_start = event.position
		_scroll_pos = bar.value
		_state = State.SUPPRESSED if absf(prev_vel) > STOP_COAST_SPEED else State.PRESSED
		return true
	if _state == State.PRESSED:
		tapped.emit(event.position)
	elif _state == State.DRAGGING:
		_fling.start(_scroll_pos, _tracker.release())
	_state = State.IDLE
	return true


func _on_drag(event: InputEventScreenDrag, bar: VScrollBar) -> bool:
	if _state == State.IDLE or event.index != 0:
		return false
	var dy: float = _tracker.push(event.position.y, event.relative.y)
	if _state != State.DRAGGING:
		if event.position.distance_to(_touch_start) < DRAG_THRESHOLD:
			return true
		_state = State.DRAGGING
	var max_scroll: float = maxf(bar.min_value, bar.max_value - bar.page)
	_scroll_pos = clampf(_scroll_pos - dy, bar.min_value, max_scroll)
	bar.value = _scroll_pos
	return true
