class_name SlidingText
extends Control
## One line of text in a fixed place. A text that is too long for it slides to its end and back,
## so that all of it can be read. A touch goes through it.

## How long it waits at each end, in seconds, and how fast it slides, in pixels a second.
const WAIT := 1.2
const SPEED := 110.0

var text: String:
	get:
		return _label.text
	set(value):
		if value != _label.text:
			_label.text = value
			_time = 0.0
			_place()
## A text that fits stands in the middle. Otherwise at the left.
var centered := false
var _label := Label.new()
var _time := 0.0


func _init(font_size := 44) -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", font_size)
	add_child(_label)
	resized.connect(_place)


func _get_minimum_size() -> Vector2:
	return Vector2(0, _label.get_minimum_size().y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_THEME_CHANGED:
		# On a button it has the colour of that button's text, whatever it stands on.
		if get_parent() is Button:
			_label.add_theme_color_override("font_color", get_parent().get_theme_color("font_color"))
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_place()


## Only runs while there is something to slide and someone to see it.
func _process(delta: float) -> void:
	pass_time(delta)


## How much of the text does not fit.
func overflow() -> float:
	return _label.get_minimum_size().x - size.x


## How far the text has slid to the left.
func slid() -> float:
	return maxf(0.0, -_label.position.x)


## Where the text itself is on the screen.
func shown_rect() -> Rect2:
	return Rect2(global_position + _label.position, _label.get_minimum_size())


## How long it takes to slide to the end and back.
func round_time() -> float:
	return 2 * (WAIT + maxf(0.0, overflow()) / SPEED)


func pass_time(seconds: float) -> void:
	_time += seconds
	_place()


func _place() -> void:
	var wide := _label.get_minimum_size()
	_label.size = wide
	_label.position.y = (size.y - wide.y) / 2
	var over := overflow()
	set_process(over > 0.0 and is_visible_in_tree())
	if over <= 0.0:
		_label.position.x = -over / 2 if centered else 0.0
		return
	# Waits, slides to the end, waits, slides back.
	var way := over / SPEED
	var at := fmod(_time, round_time())
	var there := clampf((at - WAIT) / way, 0.0, 1.0)
	var back := clampf((at - 2 * WAIT - way) / way, 0.0, 1.0)
	_label.position.x = -over * (there - back)
