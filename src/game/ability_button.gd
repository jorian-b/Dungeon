class_name AbilityButton
extends Button
## The button of an ability: only its icon. Dim when it is used up, half lit when it can't be used
## right now. When a use comes back, lights fly to it and it lights up with a flash.

## A finger rested on it, also when it can't be used.
signal held

const CHOSEN := preload("res://scenes/chosen_button.tres")
const SPENT := Color(1, 1, 1, 0.13)
const WAITING := Color(1, 1, 1, 0.45)
const LIGHT := Color("ffd76a")
const MOTES := 7
## Seconds between one light and the next, and how long each is on its way.
const MOTE_GAP := 0.035
const FLIGHT := 0.45
const FLASH := 0.55
const RAYS := 10
## Seconds a finger has to rest on it.
const HOLD_TIME := 0.45

var spent := false
## Where the lights come from, on the screen.
var _from: Vector2
## Seconds since the lights left. Below zero they still have to.
var _time := 0.0
var _arrived := true
var _pop: Tween
var _hold := Timer.new()


func _ready() -> void:
	set_process(false)
	_tint()
	_hold.one_shot = true
	_hold.timeout.connect(_held)
	add_child(_hold)
	gui_input.connect(_feel)


func _feel(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_hold.start(HOLD_TIME)
		else:
			_hold.stop()
	elif event is InputEventMouseMotion and not Rect2(Vector2.ZERO, size).has_point(event.position):
		_hold.stop()


func _held() -> void:
	# Lifting the finger is no press any more: a button that gets disabled forgets it was touched.
	var was := disabled
	disabled = true
	disabled = was
	held.emit()


func show_uses(uses: int, usable: bool) -> void:
	spent = uses < 1
	disabled = not usable
	_tint()


## Plays the return of a use, after `delay` seconds.
func regain(from: Vector2, delay: float) -> void:
	settle()
	_from = from
	_time = -delay
	_arrived = false
	_tint()
	set_process(true)


func is_regaining() -> bool:
	return is_processing()


## Stops the effect. The button looks the way it should at once.
func settle() -> void:
	if _pop != null:
		_pop.kill()
	scale = Vector2.ONE
	_arrived = true
	set_process(false)
	_tint()
	queue_redraw()


## Until the lights arrive it still looks used up.
func _tint() -> void:
	add_theme_color_override("icon_disabled_color", SPENT if spent or not _arrived else WAITING)
	for state: String in ["normal", "hover", "pressed"]:
		add_theme_color_override("icon_%s_color" % state, Color.WHITE if _arrived else SPENT)
		if _arrived and state == "pressed":
			# Chosen, and waiting for where to aim it: golden.
			add_theme_stylebox_override(state, CHOSEN)
		elif _arrived:
			remove_theme_stylebox_override(state)
		else:
			add_theme_stylebox_override(state, get_theme_stylebox("disabled"))


func _process(delta: float) -> void:
	_time += delta
	if not _arrived and _time >= FLIGHT:
		_arrived = true
		_tint()
		pivot_offset = size / 2.0
		_pop = create_tween()
		_pop.tween_property(self, "scale", Vector2.ONE * 1.18, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_pop.tween_property(self, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _time >= FLIGHT + FLASH:
		settle()
	queue_redraw()


func _draw() -> void:
	if not is_processing():
		return
	var middle := size / 2.0
	var start := get_global_transform().affine_inverse() * _from
	var side := (middle - start).orthogonal().normalized()
	for i in MOTES:
		var along := (_time - MOTE_GAP * i) / FLIGHT
		if along <= 0.0 or along >= 1.0:
			continue
		# Each takes its own bend, and they speed up towards the button.
		var bend := (start + middle) / 2.0 + side * 130.0 * (i - (MOTES - 1) / 2.0) / MOTES * 2.0
		for tail in 5:
			var at := pow(maxf(0.0, along - 0.03 * tail), 1.6)
			var point := start.lerp(bend, at).lerp(bend.lerp(middle, at), at)
			draw_circle(point, 11.0 - 2.0 * tail, Color(LIGHT, 0.9 - 0.18 * tail), true, -1.0, true)
	var after := (_time - FLIGHT) / FLASH
	if after < 0.0:
		return
	var fade := 1.0 - after
	var out := 1.0 - fade * fade
	draw_style_box(_glow(0.75 * fade * fade), Rect2(Vector2.ZERO, size))
	draw_arc(middle, size.x * (0.6 + 0.14 * out), 0.0, TAU, 48, Color(LIGHT, 0.8 * fade), 10.0 * fade + 1.0, true)
	for i in RAYS:
		var ray := Vector2.from_angle(TAU * (i + 0.5) / RAYS)
		draw_line(middle + ray * size.x * (0.66 + 0.12 * out), middle + ray * size.x * (0.72 + 0.16 * out),
			Color(LIGHT, fade), 7.0, true)


func _glow(strength: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(LIGHT, strength)
	box.set_corner_radius_all(28)
	return box
