class_name FloorMap
extends ColorRect
## The screen to choose a room: the plan of one floor. Its rooms are small copies of the real
## ones, joined by corridors in the order you play them. Stairs lead down after the last.

signal picked(room: int)

const CHOSEN := preload("res://scenes/chosen_button.tres")
const BOSS := preload("res://src/art/icons/boss.svg")
const COLUMNS := 3
## The size of one tile of a room on the plan.
const CELL := 34.0
const FRAME := 14.0
const GAP := 90.0
const ROOM := Vector2(5, 7) * CELL + Vector2(FRAME, FRAME) * 2
const CORRIDOR := Color("585f88")
const WALL := Color("2a2d4d")
const FLOOR := Color("a3a7c4")
const SPIKES := Color("7d82a6")
const GOLD := Color("ffc63d")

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


## Where the stop with this index lies on the plan: rows from the top, each running back the other
## way, so that every stop is next to the one before it.
static func cell(index: int) -> Vector2i:
	var row := index / COLUMNS
	var column := index % COLUMNS
	return Vector2i(column if row % 2 == 0 else COLUMNS - 1 - column, row)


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
	for floor_number in range(1, Floors.LAST_ROOMS.size() + 1):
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
	var plan := Plan.new()
	for i in all.size():
		plan.centers.append(Vector2(cell(i)) * (ROOM + Vector2(GAP, GAP)) + ROOM / 2)
	plan.custom_minimum_size = Vector2(COLUMNS, cell(all.size() - 1).y + 1) * (ROOM + Vector2(GAP, GAP)) \
		- Vector2(GAP, GAP)
	# The stairs lead on from the last stop, the way its row was going, and need room at that end.
	var last_row := cell(all.size() - 1).y
	plan.onward = Vector2.RIGHT if last_row % 2 == 0 else Vector2.LEFT
	for i in all.size():
		var tile := Button.new()
		tile.position = plan.centers[i] - ROOM / 2
		tile.size = ROOM
		tile.focus_mode = Control.FOCUS_NONE
		tile.toggle_mode = true
		tile.button_group = _group
		tile.add_theme_stylebox_override("pressed", CHOSEN)
		tile.add_theme_stylebox_override("hover_pressed", CHOSEN)
		tile.pressed.connect(func() -> void: picked.emit(all[i]))
		var small := Small.new()
		small.room = RoomParser.parse(FileAccess.get_file_as_string(_path(all[i])))
		small.title = str(all[i])
		small.boss = all[i] == boss
		small.size = ROOM
		small.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(small)
		plan.add_child(tile)
		tiles[all[i]] = tile
	return plan


func _path(room: int) -> String:
	return "res://rooms/%02d.txt" % room


## The corridors between the rooms of a floor, and the stairs down at the end.
class Plan:
	extends Control

	var centers: Array[Vector2] = []
	var onward := Vector2.RIGHT

	func _draw() -> void:
		for i in range(1, centers.size()):
			draw_line(centers[i - 1], centers[i], CORRIDOR, 30.0)
		# Every step is narrower and darker than the last, like the stairs in the room.
		var from := centers[-1] + onward * (ROOM.x / 2 + 8)
		for i in 4:
			var at := from + onward * (8 + i * 16)
			var half := Vector2(0, 34 - i * 5)
			draw_line(at - half, at + half, CORRIDOR.darkened(i * 0.15).lightened(0.25), 10.0)


## A room as you would see it from above.
class Small:
	extends Control

	var room: RoomState
	var title := ""
	## A boss has a skull instead of a number.
	var boss := false

	func _draw() -> void:
		var corner := Vector2(FRAME, FRAME)
		if room != null:
			# Smaller rooms stand in the middle.
			corner += (Vector2(5, 7) - Vector2(room.size)) * CELL / 2
			for y in room.size.y:
				for x in room.size.x:
					var tile := Vector2i(x, y)
					var shade := WALL if room.walls.has(tile) else FLOOR
					if room.spikes.has(tile):
						shade = SPIKES
					if tile == room.exit:
						shade = Color.BLACK
					draw_rect(Rect2(corner + Vector2(tile) * CELL, Vector2(CELL, CELL)).grow(-1), shade)
		if boss:
			var icon := Rect2(size / 2 - Vector2(55, 55), Vector2(110, 110))
			for i in 16:
				var edge := Vector2.from_angle(TAU * i / 16) * 7
				draw_texture_rect(BOSS, Rect2(icon.position + edge, icon.size), false, Color(0.07, 0.07, 0.14) / Color("fff5de"))
			draw_texture_rect(BOSS, icon, false, GOLD)
			return
		var font := get_theme_default_font()
		var text_size := font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, 72)
		var at := (size - text_size) / 2 + Vector2(0, font.get_ascent(72))
		draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, 14, Color(0.07, 0.07, 0.14))
		draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, GOLD)
