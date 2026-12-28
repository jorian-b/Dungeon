class_name TouchGuard
extends Control
## Lies over a box that just came up and takes every touch, until the finger that opened it is off
## the screen and a moment has passed. What comes up under a finger is not what that finger meant.

## How long a box takes no touch after it came up, in seconds.
static var wait := 0.3

var _left := 0.0


## From now on this box is guarded every time it is shown.
static func on(box: Control) -> void:
	box.visibility_changed.connect(func() -> void:
		if box.is_visible_in_tree() and wait > 0.0:
			box.add_child(TouchGuard.new()))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_left = wait


func _process(delta: float) -> void:
	_left -= delta
	if not is_visible_in_tree() or (_left <= 0.0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		queue_free()
