class_name FloorMap
extends ColorRect
## The screen to choose a room: the plan of one floor. A corridor winds through it, with the
## rooms along it as numbered chambers in the order you play them. Stairs come in at the first room and lead down after a boss.

signal picked(room: int)

const CHOSEN := preload("res://scenes/chosen_button.tres")
const BOSS := preload("res://src/art/icons/boss.svg")
## The plan is a grid of places. A corridor winds through it, and the rooms lie along it.
const GRID := Vector2i(4, 6)
const PLACE := Vector2(200, 200)
const CHAMBER := Vector2(124, 124)
const BOSS_CHAMBER := Vector2(150, 150)
const CORRIDOR := Color("585f88")
## Side passages that lead nowhere.
const DEAD_END := Color("353a5e")

## The button of every room, on all floors.
var tiles: Dictionary[int, Button] = {}
## The floor that is shown.
var number := 1
var screen := MarginContainer.new()
var close_button := Button.new()
var previous_button := Button.new()
var next_button := Button.new()
var _title := Label.new()
var _plans: Dictionary[int, Control] = {}
var _group := ButtonGroup.new()


## What is on a floor, in the order you play it: its rooms, then its boss if it has one.
static func stops(floor_number: int, with_boss: bool) -> Array[int]:
	var all: Array[int] = []
	all.assign(Floors.rooms(floor_number))
	if with_boss:
		all.append(100 + floor_number)
	return all


## The places the corridor of a floor passes, from its first room to its last. It wanders, so no
## two floors look alike, but a floor always looks the same. `count` is how many stops lie on it.
static func corridor(floor_number: int, count: int) -> Array[Vector2i]:
	var random := RandomNumberGenerator.new()
	random.seed = hash(["floor map", floor_number])
	# Longer than the stops need, so there are bends between them.
	var length := mini(GRID.x * GRID.y, count + count / 2 + 2)
	var path: Array[Vector2i] = [Vector2i(random.randi_range(0, GRID.x - 1), 0)]
	_wander(path, length, random)
	return path


## The index in the corridor of each stop: spread out, with the first and last at its ends.
static func places(length: int, count: int) -> Array[int]:
	var all: Array[int] = []
	for i in count:
		all.append(0 if count < 2 else roundi(i * (length - 1.0) / (count - 1.0)))
	return all


## Goes on from the end of the path until it has this length, never crossing itself. False if
## that cannot be done from here.
static func _wander(path: Array[Vector2i], length: int, random: RandomNumberGenerator) -> bool:
	if path.size() == length:
		return true
	var ways: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for i in range(ways.size() - 1, 0, -1):
		var other := random.randi_range(0, i)
		var kept := ways[i]
		ways[i] = ways[other]
		ways[other] = kept
	for way in ways:
		var to := path[-1] + way
		if Rect2i(Vector2i.ZERO, GRID).has_point(to) and not to in path:
			path.append(to)
			if _wander(path, length, random):
				return true
			path.pop_back()
	return false


func _init() -> void:
	color = Color(0.1, 0.095, 0.18, 1)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_theme_constant_override("margin_left", 50)
	screen.add_theme_constant_override("margin_right", 50)
	add_child(screen)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 40)
	screen.add_child(rows)
	var top := HBoxContainer.new()
	rows.add_child(top)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 64)
	for button: Button in [previous_button, next_button]:
		button.custom_minimum_size = Vector2(150, 130)
		button.focus_mode = Control.FOCUS_NONE
	previous_button.text = "<"
	next_button.text = ">"
	previous_button.pressed.connect(func() -> void: open(number - 1))
	next_button.pressed.connect(func() -> void: open(number + 1))
	top.add_child(previous_button)
	top.add_child(_title)
	top.add_child(next_button)
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(middle)
	for floor_number in range(1, Floors.ROOMS.size() + 1):
		var plan := _make_plan(floor_number)
		_plans[floor_number] = plan
		middle.add_child(plan)
	close_button.text = "Close"
	close_button.custom_minimum_size = Vector2(560, 150)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(hide)
	rows.add_child(close_button)


## Shows a floor.
func open(floor_number: int) -> void:
	number = clampi(floor_number, 1, _plans.size())
	_title.text = "Floor %d" % number
	previous_button.disabled = number == 1
	next_button.disabled = number == _plans.size()
	for other in _plans:
		_plans[other].visible = other == number
	show()


## Marks the room that is being played. 0 marks none.
func mark(room: int) -> void:
	for other in tiles:
		tiles[other].set_pressed_no_signal(other == room)


func _make_plan(floor_number: int) -> Control:
	var boss := 100 + floor_number
	var all := stops(floor_number, Floors.is_boss(boss))
	var path := corridor(floor_number, all.size())
	var plan := Plan.new()
	plan.custom_minimum_size = Vector2(GRID) * PLACE
	for place in path:
		plan.path.append((Vector2(place) + Vector2(0.5, 0.5)) * PLACE)
	var random := RandomNumberGenerator.new()
	random.seed = hash(["dead ends", floor_number])
	var taken := path.duplicate()
	# The stairs lead on from the boss, to where nothing else is.
	plan.stairs = Floors.is_boss(boss)
	if plan.stairs:
		for way: Vector2i in [path[-1] - path[-2], Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if not path[-1] + way in taken:
				plan.onward = Vector2(way)
				taken.append(path[-1] + way)
				break
	for place in path:
		for way: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var to := place + way
			if random.randf() < 0.3 and Rect2i(Vector2i.ZERO, GRID).has_point(to) and not to in taken:
				taken.append(to)
				var from := (Vector2(place) + Vector2(0.5, 0.5)) * PLACE
				plan.dead_ends.append([from, from + Vector2(way) * PLACE * random.randf_range(0.6, 1.0)])
	var at := places(path.size(), all.size())
	for i in all.size():
		var tile := Button.new()
		# A boss has a skull instead of a number.
		if all[i] == boss:
			tile.icon = BOSS
			tile.expand_icon = true
			tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			tile.text = str(Floors.number_on_floor(all[i]))
		tile.size = BOSS_CHAMBER if all[i] == boss else CHAMBER
		tile.position = plan.path[at[i]] - tile.size / 2
		tile.focus_mode = Control.FOCUS_NONE
		tile.toggle_mode = true
		tile.button_group = _group
		tile.add_theme_font_size_override("font_size", 56)
		tile.add_theme_stylebox_override("pressed", CHOSEN)
		tile.add_theme_stylebox_override("hover_pressed", CHOSEN)
		tile.pressed.connect(func() -> void: picked.emit(all[i]))
		plan.add_child(tile)
		tiles[all[i]] = tile
	return plan


## The corridor through a floor, its dead ends, and the stairs down after a boss.
class Plan:
	extends Control

	var path: Array[Vector2] = []
	## Pairs of points.
	var dead_ends: Array[Array] = []
	var onward := Vector2.RIGHT
	## Whether stairs lead down from the last stop.
	var stairs := false

	func _draw() -> void:
		for passage in dead_ends:
			draw_line(passage[0], passage[1], DEAD_END, 22.0)
			draw_circle(passage[1], 20.0, DEAD_END)
		for i in range(1, path.size()):
			draw_line(path[i - 1], path[i], CORRIDOR, 28.0)
			draw_circle(path[i], 14.0, CORRIDOR)
		# The corridor starts at the top row, so the stairs from the floor above come in from there.
		_draw_stairs(path[0], Vector2.UP, true)
		if stairs:
			_draw_stairs(path[-1], onward, false)

	## Stairs that lead away from a chamber. Going down, every step is narrower and darker than the last,
	## like the stairs in the room. Going up they come closer, so every step is wider and lighter.
	func _draw_stairs(chamber: Vector2, way: Vector2, up: bool) -> void:
		var across := Vector2(way.y, way.x)
		var from := chamber + way * 78
		for i in 4:
			var at := from + way * (8 + i * 16)
			var half := across * (34 + i * (5 if up else -5))
			var color := CORRIDOR.lightened(0.25 + i * 0.1) if up else CORRIDOR.darkened(i * 0.15).lightened(0.25)
			draw_line(at - half, at + half, color, 10.0)
