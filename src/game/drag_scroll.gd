class_name DragScroll
extends ScrollContainer
## A list that a finger or a mouse drags along from anywhere on it, also from a button in it, and that glides on
## when let go. Godot's own dragging does nothing for a mouse, and not for a finger that starts on a button.

## A touch that moves less than this is a tap.
const DRAG_START := 24.0
## How much of its speed a glide loses in a second, as a power of e.
const SLOWING := 4.0

## Whether the last touch dragged the list. What it let go of was then not tapped.
var dragged := false
var _dragging := false
var _from := 0.0
var _scroll_from := 0
var _at := 0.0
var _speed := 0.0
var _place := 0.0


func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	# It must not also drag itself.
	scroll_deadzone = 100000


## Back to the top, at rest.
func to_top() -> void:
	_dragging = false
	_speed = 0.0
	scroll_vertical = 0


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_dragging = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var bar := get_v_scroll_bar()
			var on_bar := bar.is_visible_in_tree() and bar.get_global_rect().has_point(event.position)
			_dragging = get_global_rect().has_point(event.position) and not on_bar
			dragged = false
			_from = event.position.y
			_at = _from
			_scroll_from = scroll_vertical
			_speed = 0.0
			_place = scroll_vertical
		else:
			_dragging = false
			_place = scroll_vertical
	elif event is InputEventMouseButton:
		# The wheel.
		_speed = 0.0
	elif event is InputEventMouseMotion and _dragging:
		if absf(event.position.y - _from) > DRAG_START:
			dragged = true
		if dragged:
			scroll_vertical = _scroll_from + int(_from - event.position.y)
			_at = event.position.y


func _process(delta: float) -> void:
	if _dragging:
		# How fast the finger goes, evened out over a few frames. A finger that rests before it lets go stops the list.
		var now := float(_scroll_from) + _from - _at if dragged else float(_scroll_from)
		_speed = lerpf(_speed, (now - _place) / maxf(delta, 0.001), 0.3) if dragged else 0.0
		_place = now
	elif absf(_speed) > 20.0:
		_place += _speed * delta
		_speed *= exp(-SLOWING * delta)
		scroll_vertical = int(_place)
		if scroll_vertical != int(_place):
			_speed = 0.0
