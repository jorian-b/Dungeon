class_name Builder
extends Control
## The screen to make rooms of your own. It lies over the room, which is shown as in the game:
## choose a piece below, touch a tile to put it there. Every change is kept at once.

## Someone wants to play the room that is open.
signal test_asked(room: RoomState, title: String)
signal closed

const CHOSEN := preload("res://scenes/chosen_button.tres")
const ICONS := {
	"shadow": preload("res://src/art/icons/shadow_step.svg"),
	"noise": preload("res://src/art/icons/noise.svg"),
}
## A room with more states than this is not searched to the end, so a phone does not get hot.
const CHECK_LIMIT := 60000
## How long after the last change the search starts, in seconds.
const CHECK_DELAY := 0.3
## How many changes back undo goes.
const MOST_UNDOS := 200
const BUTTON_HEIGHT := 104
## How far a finger moves before it drags the list and no longer presses what is under it.
const DRAG_START := 24.0
const DARK := Color(0.1, 0.095, 0.18, 1)

## What the tiles under the room hold at first. The first is the eraser, which makes a tile floor again
## and always stays what it is.
const FIRST_PIECES: Array[String] = [".", "#", "D", "x"]
## What can stand between two tiles, as the tiles for in between hold it: nothing takes it away.
const DIVIDERS: Array[String] = ["", "wall", "gate"]
## Everything that can be put in a room, by kind, as the screen to choose from shows it.
const CATEGORIES: Array[Array] = [
	["Floor", ["#", "x", "o", "="]],
	["Doors", ["S", "E"]],
	["Enemies", ["D", "d", "v"]],
	["Bosses", ["B", "T", "W"]],
]
const UNDO := preload("res://src/art/icons/undo.svg")
const COG := preload("res://src/art/icons/cog.svg")
const ARROW := preload("res://src/art/icons/arrow_up.svg")
## The two pictures of the switch: you put things on the tiles, or on the lines between them.
const TILES := preload("res://src/art/icons/tiles.svg")
const BETWEEN := preload("res://src/art/icons/between.svg")
## Takes away what is on a tile, or between two.
const ERASER := preload("res://src/art/icons/eraser.svg")
## How wide and high one of the tiles you paint with is.
const TILE := 170

## One of the tiles under the room: a piece you can paint with, and the arrow above it that fills it with
## another piece.
class Slot:
	var arrow := Button.new()
	var tile := Button.new()
	var piece: String


## A number with a button on each side.
class Stepper:
	var less := Button.new()
	var more := Button.new()
	var value := Label.new()


var view: RoomView
var draft: RoomDraft
## Of the room that is open, in BuiltRooms.
var room_id := -1
## The tiles under the room. The one that is your painter is yellow.
var slots: Array[Slot] = []
## Which of them you paint with.
var painter := 1
## What a touch puts down: the piece on your painter.
var piece: String:
	get:
		return slots[painter].piece
## True while you put things between the tiles and not on them.
var between := false
## Switches between the two.
var divider_button := Button.new()
## The tiles for in between: nothing, a wall, a gate.
var divider_slots: Array[Slot] = []
var divider_painter := 0
var pictures := PiecePictures.new()
## The screen to choose a piece from, for the tile whose arrow was touched.
var picker := ColorRect.new()
var picker_buttons: Dictionary[String, Button] = {}
var picker_headings: Array[Label] = []
var picker_close := Button.new()
var screen := MarginContainer.new()
var top := HBoxContainer.new()
var panel := PanelContainer.new()
var title := SlidingText.new(60)
var verdict := Label.new()
var back_button := Button.new()
## At the top, as in a room. Undo takes back the last change to the room you build.
var undo_button := RoomyButton.new()
var settings_button := RoomyButton.new()
## Over everything: Test room, Rooms and Main menu.
var settings := ColorRect.new()
## The room as text before each change, oldest first, and as it is now.
var _history: Array[String] = []
var _text := ""
## Whether the finger that is down has already put the room from before it in the history.
var _stroke_kept := false
## Whether the room has changed since it was last written to the phone.
var _unsaved := false
var test_button := Button.new()
var rooms_button := Button.new()
## The only thing that stays while a room is tried out.
var edit_button := Button.new()
## "wide", "high", "shadow" and "noise".
var steppers: Dictionary[String, Stepper] = {}
## Your rooms, to open, rename or delete.
var list := ColorRect.new()
var new_button := Button.new()
## One for each room in the list: {id, open, name, rename, delete}, and "field" while it is renamed.
var list_rows: Array[Dictionary] = []
var _rows := VBoxContainer.new()
var _test_rows := VBoxContainer.new()
var _list_box := VBoxContainer.new()
## Over everything: what whoever starts in the room has. A touch on the start opens it.
var start_options := ColorRect.new()
var start_close := Button.new()
## The part of the list that moves. A finger anywhere on it drags it along, also on a room.
var list_scroll := ScrollContainer.new()
## Shows the rooms of the floors in the list, to start one of your own from, and leads back.
var floors_button := Button.new()
## While those are shown: the button of each room, by its number.
var floor_buttons: Dictionary[int, Button] = {}
var _floors_shown := false
var _list_heading := Label.new()
var _dragging := false
## True from the moment a touch has dragged the list until the next touch: what is let go of
## then was not pressed.
var _dragged := false
var _drag_from := 0.0
var _drag_scroll := 0
var _painting := false
var _tile_row := HBoxContainer.new()
var _divider_row := HBoxContainer.new()
## The tile that the screen to choose from is open for.
var _filling := 0
## The tile or the edge the finger was on last, so it is not touched twice.
var _last_tile: Variant
## Whether the room as it is now still has to be searched, or is being searched.
var _checking := false
## The answers so far, by the text of the room: an undo, or a room opened again, has its own at
## once. Some rooms take seconds to check on a phone.
var _answers: Dictionary[String, int] = {}
var _check_from := 0
var _task := -1
var _answer: Array[int] = [0]
## Holds true once the search that is running may give up: its room has changed.
var _stop: Array[bool] = [false]


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_theme_constant_override("margin_left", 50)
	screen.add_theme_constant_override("margin_right", 50)
	add_child(pictures)
	add_child(screen)
	screen.add_child(_rows)
	_make_top()
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.add_child(gap)
	_make_panel()
	_make_test_rows()
	_make_list()
	_make_start_options()
	_make_settings()
	_make_picker()
	# They are only in place a moment after the screen is shown.
	panel.item_rect_changed.connect(_fit_room)
	top.item_rect_changed.connect(_fit_room)


func _make_top() -> void:
	_rows.add_child(top)
	# As in a room: undo on the left, settings on the right.
	for corner: Array in [[undo_button, UNDO, undo], [settings_button, COG, settings.show]]:
		_plain(corner[0], "", Vector2(140, 140))
		_show_picture(corner[0], corner[1], 140)
		corner[0].pressed.connect(corner[2])
	top.add_child(undo_button)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.centered = true
	top.add_child(title)
	top.add_child(settings_button)


func _make_panel() -> void:
	_rows.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	panel.add_child(rows)
	verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	verdict.add_theme_font_size_override("font_size", 40)
	rows.add_child(verdict)
	var size_row := HBoxContainer.new()
	size_row.alignment = BoxContainer.ALIGNMENT_CENTER
	size_row.add_theme_constant_override("separation", 30)
	rows.add_child(size_row)
	_add_stepper(size_row, "wide")
	var times := Label.new()
	times.text = "x"
	times.add_theme_font_size_override("font_size", 44)
	size_row.add_child(times)
	_add_stepper(size_row, "high")
	_inline(divider_button, "", Vector2(96, 84))
	# Its picture says which of the two you are in.
	divider_button.pressed.connect(func() -> void: _set_between(not between))
	size_row.add_child(divider_button)
	_tile_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tile_row.add_theme_constant_override("separation", 40)
	rows.add_child(_tile_row)
	var group := ButtonGroup.new()
	for symbol in FIRST_PIECES:
		var slot := _add_slot(_tile_row, group, symbol)
		if slots.is_empty():
			_fix(slot)
		slot.arrow.pressed.connect(_open_picker.bind(slots.size()))
		slot.tile.pressed.connect(_paint_with.bind(slots.size()))
		slots.append(slot)
	_divider_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_divider_row.add_theme_constant_override("separation", 40)
	_divider_row.visible = false
	rows.add_child(_divider_row)
	var kinds := ButtonGroup.new()
	for kind in DIVIDERS:
		var slot := _add_slot(_divider_row, kinds, kind)
		_fix(slot)
		slot.tile.pressed.connect(_divide_with.bind(divider_slots.size()))
		if kind == "":
			_show_picture(slot.tile, ERASER, TILE - 56)
		else:
			_show_picture(slot.tile, pictures.texture(kind + "_between"), TILE - 12)
		divider_slots.append(slot)


## A tile that cannot be filled with anything else: its arrow is not shown, but it stands as high as the others.
static func _fix(slot: Slot) -> void:
	slot.arrow.disabled = true
	slot.arrow.self_modulate.a = 0.0


## One of the tiles you paint with, in its row, with its arrow above it.
func _add_slot(row: HBoxContainer, group: ButtonGroup, holds: String) -> Slot:
	var slot := Slot.new()
	slot.piece = holds
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	row.add_child(column)
	_inline(slot.arrow, "", Vector2(TILE, 56))
	_show_picture(slot.arrow, ARROW, 44)
	_plain(slot.tile, "", Vector2(TILE, TILE))
	slot.tile.toggle_mode = true
	slot.tile.button_group = group
	# No button around it, so the picture has all the room: the one in your hand has a golden edge
	# and the others are a little faint.
	slot.tile.theme_type_variation = &"SlotButton"
	column.add_child(slot.arrow)
	column.add_child(slot.tile)
	return slot


## A number between a minus and a plus, with a picture in front of it if it has one.
func _add_stepper(to: Container, what: String) -> void:
	var stepper := Stepper.new()
	steppers[what] = stepper
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	to.add_child(box)
	if ICONS.has(what):
		var icon := TextureRect.new()
		icon.texture = ICONS[what]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(110, 80)
		box.add_child(icon)
	_inline(stepper.less, "-", Vector2(84, 84))
	_inline(stepper.more, "+", Vector2(84, 84))
	stepper.less.pressed.connect(_step.bind(what, -1))
	stepper.more.pressed.connect(_step.bind(what, 1))
	stepper.value.custom_minimum_size = Vector2(50, 0)
	stepper.value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stepper.value.add_theme_font_size_override("font_size", 44)
	box.add_child(stepper.less)
	box.add_child(stepper.value)
	box.add_child(stepper.more)


## Under the undo button of the game, where nothing else is.
func _make_test_rows() -> void:
	_test_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_test_rows)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 170)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_test_rows.add_child(gap)
	_plain(edit_button, "Edit", Vector2(200, 110))
	edit_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	edit_button.add_theme_font_size_override("font_size", 44)
	edit_button.pressed.connect(resume)
	_test_rows.add_child(edit_button)


func _make_list() -> void:
	var rows := _make_overlay(list, _list_heading, "Your rooms", 24)
	# A touch next to a name that is being typed ends the typing.
	list.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			get_viewport().gui_release_focus())
	var scroll := list_scroll
	scroll.custom_minimum_size = Vector2(900, 900)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# It is dragged from here, buttons and all, so it does not also drag itself.
	scroll.scroll_deadzone = 100000
	rows.add_child(scroll)
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 14)
	scroll.add_child(_list_box)
	_add_wide(rows, new_button, "New room", _new_room)
	_add_wide(rows, floors_button, "From a floor", func() -> void:
		_floors_shown = not _floors_shown
		_fill_list())
	_add_wide(rows, Button.new(), "Back", list.hide)


## As the settings of a room: what you can do apart from building.
func _make_settings() -> void:
	var rows := _make_overlay(settings, Label.new(), "Settings", 34)
	for option: Array in [[test_button, "Test room", _test], [rooms_button, "Rooms", _open_list],
			[back_button, "Main menu", _close]]:
		_add_wide(rows, option[0], option[1], settings.hide, 140)
		option[0].pressed.connect(option[2])
	_add_wide(rows, Button.new(), "Back", settings.hide, 140)


## What whoever starts in the room has: for now the abilities of the rogue. It opens with a
## touch on the start, so that another character can have other things here.
func _make_start_options() -> void:
	var rows := _make_overlay(start_options, Label.new(), "Start", 30)
	var face := TextureRect.new()
	face.texture = pictures.texture("S")
	face.custom_minimum_size = Vector2(0, 220)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rows.add_child(face)
	for what: String in ["shadow", "noise"]:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		rows.add_child(row)
		_add_stepper(row, what)
	_add_wide(rows, start_close, "Back", start_options.hide)


## Dims the builder and puts a box in the middle, under a heading. Hidden until it is asked
## for. What goes in the box goes in the rows it gives back.
func _make_overlay(overlay: ColorRect, heading: Label, title: String, separation: int) -> VBoxContainer:
	overlay.color = Color(0.04, 0.04, 0.1, 0.8)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	var box := PanelContainer.new()
	center.add_child(box)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", separation)
	box.add_child(rows)
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 60)
	rows.add_child(heading)
	return rows


## One of the wide buttons at the foot of a box.
func _add_wide(rows: Container, button: Button, text: String, action: Callable, high := 130) -> void:
	_plain(button, text, Vector2(560, high))
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(action)
	rows.add_child(button)


## Every piece with its picture and its name, under the name of its kind. It covers everything.
func _make_picker() -> void:
	picker.color = DARK
	picker.set_anchors_preset(Control.PRESET_FULL_RECT)
	picker.visible = false
	add_child(picker)
	var edges := MarginContainer.new()
	edges.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		edges.add_theme_constant_override("margin_" + side, 50)
	picker.add_child(edges)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 18)
	edges.add_child(rows)
	var heading := Label.new()
	heading.text = "Choose a piece"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 60)
	rows.add_child(heading)
	for category in CATEGORIES:
		var kind := Label.new()
		kind.text = category[0]
		kind.add_theme_color_override("font_color", Color(1, 0.776, 0.24, 1))
		kind.add_theme_font_size_override("font_size", 44)
		rows.add_child(kind)
		picker_headings.append(kind)
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		rows.add_child(grid)
		for symbol: String in category[1]:
			var button := Button.new()
			_plain(button, RoomDraft.NAMES[symbol], Vector2(184, 230))
			_show_picture(button, pictures.texture(symbol), 150)
			button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			button.add_theme_font_size_override("font_size", 32)
			button.pressed.connect(_fill.bind(symbol))
			grid.add_child(button)
			picker_buttons[symbol] = button
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(gap)
	_add_wide(rows, picker_close, "Back", picker.hide)


static func _show_picture(button: Button, picture: Texture2D, wide: int) -> void:
	# Asked again with every change to the room, mostly for the picture that is there already.
	if button.icon == picture:
		return
	button.icon = picture
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", wide)


static func _plain(button: Button, text: String, least: Vector2) -> void:
	button.text = text
	button.custom_minimum_size = least
	button.focus_mode = Control.FOCUS_NONE


## A light button for what stands in a row of text: an outline, and no face that sinks.
static func _inline(button: Button, text: String, least: Vector2) -> void:
	_plain(button, text, least)
	button.theme_type_variation = &"InlineButton"


## Shows the room that was open last. The first time that is a new one.
func open() -> void:
	var id := BuiltRooms.last()
	if id < 0:
		var rooms := BuiltRooms.all()
		id = rooms[-1].id if not rooms.is_empty() else BuiltRooms.add()
	_open_room(id)
	show()


## Back from trying the room out: it is as it was.
func resume() -> void:
	show_edit_only(false)
	_show()


## While a room is tried out, only the button that leads back stays, and touches go to the game.
func show_edit_only(on: bool) -> void:
	_rows.visible = not on
	_test_rows.visible = on
	list.hide()
	picker.hide()
	var filter := Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP
	mouse_filter = filter
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_PASS
	_painting = false
	show()


## True while only the button that leads back from a try-out is shown.
func is_testing() -> bool:
	return visible and _test_rows.visible


## Puts the chosen piece on a tile.
func tap(tile: Vector2i) -> void:
	if draft.place(tile, piece):
		_changed()


## True until the line says whether the room as it is now can be won.
func is_checking() -> bool:
	return _checking


func rename_room(id: int, name: String) -> void:
	BuiltRooms.rename(id, name)
	if id == room_id:
		title.text = _name_of(id)
	_fill_list()


func _open_room(id: int) -> void:
	for room in BuiltRooms.all():
		if room.id == id:
			room_id = id
			draft = RoomDraft.from_text(room.text)
			title.text = room.name
	_history.clear()
	_text = draft.to_text()
	BuiltRooms.set_last(room_id)
	show_edit_only(false)
	_show()
	_check_later()


func _name_of(id: int) -> String:
	for room in BuiltRooms.all():
		if room.id == id:
			return room.name
	return ""


func _changed() -> void:
	# Everything one finger draws before it lets go is undone in one go.
	if not (_painting and _stroke_kept):
		_history.append(_text)
		if _history.size() > MOST_UNDOS:
			_history.pop_front()
		_stroke_kept = _painting
	_keep()


## Takes back the last change to this room.
func undo() -> void:
	if _history.is_empty():
		return
	draft = RoomDraft.from_text(_history.pop_back())
	_keep()


func _save() -> void:
	if _unsaved:
		_unsaved = false
		BuiltRooms.save(room_id, _text)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save()


## Keeps the room as it is now and shows it.
func _keep() -> void:
	_text = draft.to_text()
	# A line that is being drawn is written to the phone once, when the finger lets go.
	_unsaved = true
	if not _painting:
		_save()
	_show()
	_check_later()


## The room as it is now, and the numbers that go with it.
func _show() -> void:
	if view != null:
		var room := RoomParser.parse(_text)
		view.stairs_down = false
		view.stairs_in = false
		view.gates_shown = true
		view.look = hash(["built", room_id])
		view.start = room.hero
		view.show_room(room)
		_fit_room()
	_show_panel()


## What you paint with. Nothing of the room.
func _show_panel() -> void:
	undo_button.disabled = _history.is_empty()
	_tile_row.visible = not between
	_divider_row.visible = between
	_show_picture(divider_button, BETWEEN if between else TILES, 72)
	for i in divider_slots.size():
		divider_slots[i].tile.set_pressed_no_signal(i == divider_painter)
	for i in slots.size():
		slots[i].tile.set_pressed_no_signal(i == painter)
		if i == 0:
			_show_picture(slots[i].tile, ERASER, TILE - 56)
		else:
			_show_picture(slots[i].tile, pictures.texture(slots[i].piece), TILE - 12)
	var values := {"wide": draft.size.x, "high": draft.size.y, "shadow": draft.shadow_steps, "noise": draft.noises}
	for what in steppers:
		steppers[what].value.text = str(values[what])
		steppers[what].less.disabled = not _can_step(what, -1)
		steppers[what].more.disabled = not _can_step(what, 1)


func _can_step(what: String, by: int) -> bool:
	match what:
		"wide":
			var wide := draft.size.x + by
			return wide >= 1 and wide <= RoomParser.LARGEST.x and wide * draft.size.y >= 2
		"high":
			var high := draft.size.y + by
			return high >= 1 and high <= RoomParser.LARGEST.y and high * draft.size.x >= 2
		"shadow":
			return draft.shadow_steps + by >= 0 and draft.shadow_steps + by <= RoomDraft.MOST_USES
	return draft.noises + by >= 0 and draft.noises + by <= RoomDraft.MOST_USES


func _step(what: String, by: int) -> void:
	if not _can_step(what, by):
		return
	match what:
		"wide":
			draft.resize(draft.size + Vector2i(by, 0))
		"high":
			draft.resize(draft.size + Vector2i(0, by))
		"shadow":
			draft.set_kit(draft.shadow_steps + by, draft.noises)
		"noise":
			draft.set_kit(draft.shadow_steps, draft.noises + by)
	_changed()


## A touch on one of the tiles: from now on you paint with what is on it.
func _paint_with(slot: int) -> void:
	painter = slot
	_show_panel()


## From now on a touch puts this between two tiles.
func _divide_with(slot: int) -> void:
	divider_painter = slot
	_show_panel()


## The switch: whether a touch is for a tile, or for what is between two of them.
func _set_between(on: bool) -> void:
	between = on
	_painting = false
	_show_panel()


## The arrow above a tile: shows everything it can be filled with.
func _open_picker(slot: int) -> void:
	_filling = slot
	picker.show()


## Fills the tile whose arrow was touched, and paints with it.
func _fill(symbol: String) -> void:
	slots[_filling].piece = symbol
	picker.hide()
	_paint_with(_filling)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_painting = event.pressed
		_stroke_kept = false
		if not event.pressed:
			_save()
		_last_tile = null
		if event.pressed:
			_touch(event.position, true)
	elif event is InputEventMouseMotion and _painting:
		_touch(event.position, false)


## A finger that goes down on an enemy turns it. One that only passes over it leaves it alone.
func _touch(at: Vector2, first: bool) -> void:
	if between:
		var edge: Variant = view.edge_at(at) if view != null else null
		if edge != null and edge != _last_tile:
			_last_tile = edge
			if draft.set_divider(edge, divider_slots[divider_painter].piece):
				_changed()
		return
	var tile: Variant = view.tile_at(at) if view != null else null
	if tile == null or tile == _last_tile:
		return
	_last_tile = tile
	if first and draft.symbol_at(tile) == "S":
		_painting = false
		start_options.show()
		return
	if not first and RoomDraft.TURNS.any(func(turn: String) -> bool:
			return piece in turn and draft.symbol_at(tile) in turn):
		return
	tap(tile)


func _test() -> void:
	show_edit_only(true)
	_leave_view()
	test_asked.emit(draft.to_room(), title.text)


func _close() -> void:
	hide()
	_leave_view()
	closed.emit()


## The game shows its rooms where it always does.
func _leave_view() -> void:
	_save()
	if view != null:
		view.fit(Vector2.ZERO)


## The room goes between the top row and the pieces.
func _fit_room() -> void:
	var high := get_viewport_rect().size.y if is_inside_tree() else 0.0
	if view == null or not _rows.is_visible_in_tree() or high <= 0.0 or panel.size.y <= 0.0:
		return
	view.fit(Vector2(top.get_global_rect().end.y, panel.get_global_rect().position.y) / high)


func _open_list() -> void:
	_save()
	_floors_shown = false
	_fill_list()
	list.show()


func _new_room() -> void:
	list.hide()
	_open_room(BuiltRooms.add())


func _fill_list() -> void:
	for old in _list_box.get_children():
		_list_box.remove_child(old)
		old.queue_free()
	list_rows.clear()
	floor_buttons.clear()
	list_scroll.scroll_vertical = 0
	_list_heading.text = "Copy a room" if _floors_shown else "Your rooms"
	floors_button.text = "Your rooms" if _floors_shown else "From a floor"
	if _floors_shown:
		_fill_floors()
		return
	for room in BuiltRooms.all():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_list_box.add_child(row)
		var buttons := {"id": room.id, "open": Button.new(), "name": SlidingText.new(44), "rename": Button.new(),
			"delete": Button.new()}
		_plain(buttons.open, "", Vector2(0, BUTTON_HEIGHT))
		buttons.open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# The name is on the button, not its text: a long one slides, so all of it can be read.
		buttons.name.text = room.name
		buttons.name.set_anchors_preset(Control.PRESET_FULL_RECT)
		buttons.name.offset_left = 24
		buttons.name.offset_right = -24
		buttons.open.add_child(buttons.name)
		if room.id == room_id:
			buttons.open.add_theme_stylebox_override("normal", CHOSEN)
			buttons.open.add_theme_stylebox_override("hover", CHOSEN)
		buttons.open.pressed.connect(_tapped.bind(_pick.bind(room.id)))
		_plain(buttons.rename, "Rename", Vector2(190, BUTTON_HEIGHT))
		buttons.rename.pressed.connect(_tapped.bind(_ask_name.bind(row, buttons)))
		_plain(buttons.delete, "Delete", Vector2(190, BUTTON_HEIGHT))
		buttons.delete.pressed.connect(_tapped.bind(_delete.bind(buttons)))
		for button: Button in [buttons.rename, buttons.delete]:
			button.add_theme_font_size_override("font_size", 36)
		for button: Button in [buttons.open, buttons.rename, buttons.delete]:
			row.add_child(button)
		list_rows.append(buttons)


## The rooms of the game you have been in, floor by floor. A touch makes one of them yours.
func _fill_floors() -> void:
	var reached := Progress.room("rogue")
	for number in range(1, Floors.ROOMS.size() + 1):
		var rooms := FloorMap.stops(number, Floors.is_boss(100 + number)).filter(func(room: int) -> bool: return room == reached or Floors.is_before(room, reached))
		if rooms.is_empty():
			continue
		var heading := Label.new()
		heading.text = "Floor %d" % number
		heading.add_theme_font_size_override("font_size", 48)
		heading.add_theme_color_override("font_color", Color("ffc857"))
		_list_box.add_child(heading)
		var grid := HFlowContainer.new()
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		_list_box.add_child(grid)
		for room: int in rooms:
			var button := Button.new()
			_plain(button, "Boss" if Floors.is_boss(room) else str(Floors.number_on_floor(room)),
				Vector2(214 if Floors.is_boss(room) else 138, BUTTON_HEIGHT))
			button.add_theme_font_size_override("font_size", 44)
			button.pressed.connect(_tapped.bind(_copy_floor_room.bind(room)))
			grid.add_child(button)
			floor_buttons[room] = button


## A room of your own that starts as this room of the game.
func _copy_floor_room(room: int) -> void:
	var text := FileAccess.get_file_as_string("res://rooms/%02d.txt" % room)
	var id := BuiltRooms.add(text)
	# The game knows in how few turns its own rooms can be won, for as long as the copy is the room.
	var theirs := RoomParser.parse(text)
	Heroes.enter(theirs, "rogue")
	Heroes.equip(theirs, "rogue")
	var mine := RoomDraft.from_text(text)
	var turns: int = BestTurns.TURNS.get(BestTurns.fingerprint(theirs), -1)
	if turns >= 0 and mine.to_room().key() == theirs.key():
		_answers[mine.to_text()] = turns
	BuiltRooms.rename(id, "F%d boss copy" % Floors.of(room) if Floors.is_boss(room)
		else "F%d-%d copy" % [Floors.of(room), Floors.number_on_floor(room)])
	list.hide()
	_open_room(id)


## What a button in the list does, unless the touch that let go of it dragged the list.
func _tapped(action: Callable) -> void:
	if not _dragged:
		action.call()


## A finger anywhere on the list drags it along, also on a room: there is hardly any room
## between them.
func _input(event: InputEvent) -> void:
	if not list.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed and list_scroll.get_global_rect().has_point(event.position)
		if event.pressed:
			_dragged = false
			_drag_from = event.position.y
			_drag_scroll = list_scroll.scroll_vertical
	elif event is InputEventMouseMotion and _dragging:
		if absf(event.position.y - _drag_from) > DRAG_START:
			_dragged = true
		if _dragged:
			list_scroll.scroll_vertical = _drag_scroll + int(_drag_from - event.position.y)


func _pick(id: int) -> void:
	list.hide()
	_open_room(id)


## The name becomes a field to type in. Enter, or a touch elsewhere, keeps what is typed.
func _ask_name(row: HBoxContainer, buttons: Dictionary) -> void:
	var field := LineEdit.new()
	field.text = buttons.name.text
	field.max_length = BuiltRooms.NAME_LENGTH
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	field.add_theme_font_size_override("font_size", 44)
	buttons.open.hide()
	buttons.rename.disabled = true
	row.add_child(field)
	row.move_child(field, 0)
	buttons["field"] = field
	field.grab_focus()
	field.select_all()
	# Only once: making the list again takes the field away, which also ends the typing.
	var keep := func() -> void:
		if not buttons.has("named"):
			buttons["named"] = true
			rename_room(buttons.id, field.text)
	field.text_submitted.connect(func(_name: String) -> void: keep.call())
	field.focus_exited.connect(keep)


## The first touch asks, the second deletes. After the room that was open, another one opens.
func _delete(buttons: Dictionary) -> void:
	if buttons.delete.text != "Sure?":
		buttons.delete.text = "Sure?"
		return
	BuiltRooms.remove(buttons.id)
	if buttons.id == room_id:
		var rooms := BuiltRooms.all()
		_open_room(rooms[-1].id if not rooms.is_empty() else BuiltRooms.add())
		list.show()
	_fill_list()


func _check_later() -> void:
	_stop[0] = true
	if _answers.has(_text):
		_checking = false
		verdict.text = _words(_answers[_text])
		return
	_checking = true
	_check_from = Time.get_ticks_msec() + int(CHECK_DELAY * 1000)
	verdict.text = "Checking…"


## The search runs next to the game, one at a time. An answer about a room that has changed
## since is thrown away, and the search starts again.
func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		# Not stopped: the room is still the one that was searched.
		if not _stop[0]:
			_answers[_text] = _answer[0]
			_checking = false
			verdict.text = _words(_answer[0])
	if _checking and _task < 0 and Time.get_ticks_msec() >= _check_from:
		_answer = [0]
		_stop = [false]
		_task = WorkerThreadPool.add_task(_count.bind(RoomParser.parse(_text), _answer, _stop))


## Runs on another thread, so it touches nothing but what it is given.
static func _count(room: RoomState, answer: Array[int], stop: Array[bool]) -> void:
	answer[0] = Solver.fewest_turns(room, CHECK_LIMIT, stop)


static func _words(turns: int) -> String:
	match turns:
		Solver.NO_WAY:
			return "Can't be won"
		Solver.TOO_BIG:
			return "Too big to check"
		1:
			return "Can be won in 1 turn"
	return "Can be won in %d turns" % turns


func _exit_tree() -> void:
	if _task >= 0:
		_stop[0] = true
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
