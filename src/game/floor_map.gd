class_name FloorMap
extends ColorRect
## The screen to choose a room: the plan of one floor. A corridor winds through it, with the
## rooms along it as numbered chambers in the order you play them. Stairs come in at the first room and lead down after a boss.

signal picked(room: int)
signal closed

const BOSS := preload("res://src/art/icons/boss.svg")
const SIDE := preload("res://scenes/side_button.tres")
const SHUT := preload("res://scenes/shut_button.tres")
## The plan is a grid of places. A corridor winds through it, and the rooms lie along it.
const GRID := Vector2i(4, 6)
const PLACE := Vector2(200, 200)
## How many ways the corridor may wander before a floor gives up. A full floor may need thousands, and all of them take
## about half a second on the phone.
const TRIES := 6000
const CHAMBER := Vector2(124, 124)
const BOSS_CHAMBER := Vector2(150, 150)
const SIDE_CHAMBER := Vector2(108, 108)
const CORRIDOR := Color("585f88")
## Side passages that lead nowhere.
const DEAD_END := Color("353a5e")
const SIDE_PASSAGE := Color("4c7078")
## The stars that are left to get.
const GREY := Color("8d8c9c")
## How fast the ball rolls to a new room, and how long it takes at most.
const ROLL_SPEED := 560.0
const ROLL_TIME := 1.2
## How far the stairs reach from the middle of a chamber.
const STAIRS := 140.0

## The button of every room, on all floors.
var tiles: Dictionary[int, Button] = {}
## The floor that is shown.
var number := 1
var screen := MarginContainer.new()
var close_button := Button.new()
var quit_button := Button.new()
## Goes to the room that the map points at, in the place of the way back to a room that is over.
var play_button := Button.new()
## A tap on stairs goes to the floor they lead to: [up, down] for each floor, null where there is none.
var stairs: Dictionary[int, Array] = {}
var previous_button := Button.new()
var next_button := Button.new()
var _title := Label.new()
var _total := Label.new()
## How many stars this floor still has for you.
var _left := Label.new()
## Under each room: its stars, or what it takes to open it.
var _under: Dictionary[int, HBoxContainer] = {}
var _plans: Dictionary[int, Control] = {}
var _group := ButtonGroup.new()
## Rooms that are open, but look shut until the ball gets there.
var _held: Array[int] = []
var _stars: Dictionary[int, int] = {}
var _all_open := false
var _balls: Array[Ball] = []
## Goes up when something else is shown, which ends what was moving.
var _turn := 0
var _invite: Tween
## The room that `play_button` goes to.
var _next := 0


## The places the corridor of a floor passes, from its first room to its last. It wanders, so no
## two floors look alike, but a floor always looks the same. `count` is how many stops lie on it.
## `spare` places are left for what lies beside it, and another `attempt` wanders another way.
static func corridor(floor_number: int, count: int, spare := 0, attempt := 0) -> Array[Vector2i]:
	var random := RandomNumberGenerator.new()
	random.seed = hash(["floor map", floor_number] + ([attempt] if attempt > 0 else []))
	# Longer than the stops need, so there are bends between them.
	# But never shorter, or stops would lie on top of each other.
	var length := maxi(count, mini(GRID.x * GRID.y - spare, count + count / 2 + 2))
	var path: Array[Vector2i] = [Vector2i(random.randi_range(0, GRID.x - 1), 0)]
	_wander(path, length, random)
	return path


## The index in the corridor of each stop: spread out, with the first and last at its ends.
static func places(length: int, count: int) -> Array[int]:
	var all: Array[int] = []
	for i in count:
		all.append(0 if count < 2 else roundi(i * (length - 1.0) / (count - 1.0)))
	return all


## Where each side room lies: on a free place next to the corridor, between the stops before and
## after it. `rooms` are the stops with the side rooms among them, and `at` tells where the stops of the main path
## are on the corridor. Empty if they don't fit. Each side room gets [its place, the place in the corridor it is next to].
static func side_places(path: Array[Vector2i], rooms: Array[int], at: Array[int], taken: Array[Vector2i]) -> Dictionary[int, Array]:
	var found: Dictionary[int, Array] = {}
	var used := taken.duplicate()
	var stop := -1
	for room in rooms:
		if not Floors.SIDE.has(room):
			stop += 1
			continue
		for i in range(at[stop], at[stop + 1]):
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]:
				var to := path[i] + way
				if not found.has(room) and Rect2i(Vector2i.ZERO, GRID).has_point(to) and not to in used:
					found[room] = [to, path[i]]
					used.append(to)
		if not found.has(room):
			return {}
	return found


## Goes on from the end of the path until it has this length, never crossing itself. False if
## that cannot be done from here.
static func _wander(path: Array[Vector2i], length: int, random: RandomNumberGenerator) -> bool:
	if path.size() == length:
		return true
	var ways: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	CritterPlan.shuffle(ways, random)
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
	visibility_changed.connect(func() -> void:
		if not visible:
			_stop_moving())
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_theme_constant_override("margin_left", 20)
	screen.add_theme_constant_override("margin_right", 20)
	add_child(screen)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 40)
	screen.add_child(rows)
	var top := HBoxContainer.new()
	rows.add_child(top)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_total.add_theme_font_size_override("font_size", 42)
	_total.add_theme_color_override("font_color", StarBanner.GOLD)
	titles.add_child(_title)
	var sum := HBoxContainer.new()
	sum.alignment = BoxContainer.ALIGNMENT_CENTER
	sum.add_child(_total)
	sum.add_child(StarBanner.icon(true, 44))
	var gap := Control.new()
	gap.custom_minimum_size.x = 28
	sum.add_child(gap)
	_left.add_theme_font_size_override("font_size", 42)
	_left.add_theme_color_override("font_color", GREY)
	sum.add_child(_left)
	var left_icon := StarBanner.icon(false, 44)
	left_icon.modulate = GREY
	sum.add_child(left_icon)
	titles.add_child(sum)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 64)
	for button: Button in [previous_button, next_button]:
		Buttons.plain(button, "<" if button == previous_button else ">", Vector2(150, 130))
	previous_button.pressed.connect(func() -> void: open(number - 1))
	next_button.pressed.connect(func() -> void: open(number + 1))
	top.add_child(previous_button)
	top.add_child(titles)
	top.add_child(next_button)
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(middle)
	for floor_number in range(1, Floors.ROOMS.size() + 1):
		var plan := _make_plan(floor_number)
		_plans[floor_number] = plan
		middle.add_child(plan)
	Buttons.plain(close_button, "Resume", Vector2(560, 150))
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(func() -> void:
		hide()
		closed.emit())
	# Keeps its place when it is hidden, so the map does not move.
	var place := CenterContainer.new()
	place.custom_minimum_size.y = 150
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.add_child(close_button)
	Buttons.plain(play_button, "Play", Vector2(560, 150))
	play_button.hide()
	play_button.pressed.connect(func() -> void: picked.emit(_next))
	place.add_child(play_button)
	rows.add_child(place)
	Buttons.plain(quit_button, "Quit to main menu", Vector2(560, 110))
	quit_button.theme_type_variation = &"QuietButton"
	quit_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(quit_button)


## Shows a floor.
func open(floor_number: int) -> void:
	_stop_moving()
	_show_floor(floor_number)
	show()


func _show_floor(floor_number: int) -> void:
	number = clampi(floor_number, 1, _plans.size())
	_title.text = "Floor %d" % number
	previous_button.disabled = number == 1
	next_button.disabled = number == _plans.size()
	for other in _plans:
		_plans[other].visible = other == number
	_count_floor()


## Shows the stars of every room, and which rooms are shut. With `all_open` none is.
func show_stars(stars: Dictionary[int, int], all_open: bool) -> void:
	_stars = stars
	_all_open = all_open
	_count_floor()
	for room in tiles:
		_show_room(room)


## Whether a room is shut, and what is under it.
func _show_room(room: int) -> void:
	var shut := room in _held or not _all_open and not Floors.is_open(room, _stars)
	tiles[room].disabled = shut
	var row := _under[room]
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	if not shut:
		for star in Stars.of(room):
			row.add_child(StarBanner.icon(_stars.get(room, 0) & star[0] != 0, 34))
	elif room in _held:
		pass
	elif Floors.wants(room) > 0:
		row.add_child(_small(str(Floors.wants(room))))
		row.add_child(StarBanner.icon(true, 34))


## After a room: a ball rolls from it to each of the `fresh` rooms, which are shut until it gets there. After a boss it
## goes down the stairs to the next floor. Then `next` turns golden and moves a little, to say that you can go there, and
## there is a button that does.
func reveal(from: int, fresh: Array[int], next: int) -> void:
	var turn := _turn
	_held = fresh.duplicate()
	for room in fresh:
		_show_room(room)
	var plan: Plan = _plans[number]
	var routes: Array[PackedVector2Array] = []
	var here: Array[int] = []
	for room in fresh:
		if Floors.of(room) == number:
			routes.append(plan.route(from, room))
			here.append(room)
	await get_tree().create_timer(0.35).timeout
	if turn != _turn or not await _roll(plan, routes, here, turn):
		return
	if next != 0 and Floors.of(next) != number:
		var down: Array[PackedVector2Array] = [PackedVector2Array([plan.path[-1], plan.path[-1] + plan.onward * STAIRS])]
		if not await _roll(plan, down, [0], turn):
			return
		_show_floor(Floors.of(next))
		plan = _plans[number]
		await get_tree().create_timer(0.35).timeout
		var in_from: Array[PackedVector2Array] = [PackedVector2Array([plan.path[0] + Vector2.UP * STAIRS, plan.path[0]])]
		if turn != _turn or not await _roll(plan, in_from, [next], turn):
			return
	if tiles.has(next) and not tiles[next].disabled:
		mark(next)
		_next = next
		play_button.show()
		await get_tree().create_timer(0.5).timeout
		if turn == _turn:
			_invite = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			_invite.tween_property(tiles[next], "scale", Vector2.ONE * 1.1, 0.45)
			_invite.tween_property(tiles[next], "scale", Vector2.ONE, 0.45)


## A ball along each route. When one arrives, its room opens. False if something else was shown before that.
func _roll(plan: Plan, routes: Array[PackedVector2Array], rooms: Array[int], turn: int) -> bool:
	var rolling: Array[Ball] = []
	for i in routes.size():
		var ball := Ball.new()
		ball.route = routes[i]
		ball.room = rooms[i]
		plan.add_child(ball)
		# Over the corridor and under the chambers.
		plan.move_child(ball, 0)
		rolling.append(ball)
	_balls.append_array(rolling)
	while not rolling.is_empty():
		await get_tree().process_frame
		if turn != _turn:
			return false
		for ball: Ball in rolling.duplicate():
			if ball.roll(get_process_delta_time()):
				rolling.erase(ball)
				_balls.erase(ball)
				ball.queue_free()
				if ball.room != 0:
					_unlock(ball.room)
	return true


## The room pops up in its own colour, and then its stars under it.
func _unlock(room: int) -> void:
	_held.erase(room)
	_show_room(room)
	var tile := tiles[room]
	tile.scale = Vector2.ONE * 0.5
	tile.modulate = Color(2.2, 2.0, 1.7)
	var burst := Burst.new()
	burst.position = tile.position + tile.size / 2
	burst.seed_of = room
	tile.get_parent().add_child(burst)
	# From behind the chambers, so no number is ever covered.
	tile.get_parent().move_child(burst, 0)
	var pop := tile.create_tween().set_parallel()
	pop.tween_property(tile, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(tile, "modulate", Color.WHITE, 0.4)
	var wait := 0.2
	for star: Control in _under[room].get_children():
		star.pivot_offset = star.custom_minimum_size / 2
		star.scale = Vector2.ZERO
		star.create_tween().tween_property(star, "scale", Vector2.ONE, 0.25).set_delay(wait).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		wait += 0.1


## Whether a ball rolls.
func is_rolling() -> bool:
	return not _balls.is_empty()


func _stop_moving() -> void:
	_turn += 1
	for ball in _balls:
		ball.queue_free()
	_balls.clear()
	play_button.hide()
	if _invite != null:
		_invite.kill()
		_invite = null
		for room in tiles:
			tiles[room].scale = Vector2.ONE
	var held := _held
	_held = []
	for room in held:
		_show_room(room)


## All your stars, and how many there are left to get on this floor.
func _count_floor() -> void:
	_total.text = str(Floors.total(_stars))
	var left := 0
	for room in Floors.stops(number):
		left += Stars.how_many(room) - Stars.count(_stars.get(room, 0))
	_left.text = str(left)


static func _small(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 30)
	return label


## Marks the room that is being played. 0 marks none.
func mark(room: int) -> void:
	for other in tiles:
		tiles[other].set_pressed_no_signal(other == room)


func _make_plan(floor_number: int) -> Control:
	var boss := 100 + floor_number
	var all := Floors.stops(floor_number)
	var main: Array[int] = all.filter(func(room: int) -> bool: return not Floors.SIDE.has(room))
	var plan := Plan.new()
	plan.custom_minimum_size = Vector2(GRID) * PLACE
	plan.stairs = Floors.is_boss(boss)
	var path: Array[Vector2i] = []
	var taken: Array[Vector2i] = []
	var at: Array[int] = []
	var sides: Dictionary[int, Array] = {}
	# Wander again until every side room has a place beside the corridor and the stairs have one too, and less far if it takes long.
	# After the shortest corridor it starts over with the longest: on a full floor the shortest may hardly ever fit.
	var lengths := maxi(1, GRID.x * GRID.y - all.size())
	for attempt in TRIES:
		path = corridor(floor_number, main.size(), all.size() - main.size() + 1 + attempt / 60 % lengths, attempt)
		taken = path.duplicate()
		# The stairs lead on from the boss, to where nothing else is: to the right, because the skulls are under it.
		# Only a floor that keeps finding no room there gets them to the left, and after that above or under it.
		if plan.stairs:
			plan.onward = Vector2.ZERO
			var ways: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]
			for way in ways.slice(0, 1 if attempt < TRIES - 600 else 2 if attempt < TRIES - 300 else 4):
				if not path[-1] + way in taken:
					plan.onward = Vector2(way)
					taken.append(path[-1] + way)
					break
		at = places(path.size(), main.size())
		sides = side_places(path, all, at, taken)
		if sides.size() == all.size() - main.size() and (not plan.stairs or plan.onward != Vector2.ZERO):
			break
	for place in path:
		plan.path.append(_middle(place))
	for room in sides:
		taken.append(sides[room][0])
		plan.side_passages.append([_middle(sides[room][1]), _middle(sides[room][0])])
	var random := RandomNumberGenerator.new()
	random.seed = hash(["dead ends", floor_number])
	for place in path:
		for way: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var to := place + way
			if random.randf() < 0.3 and Rect2i(Vector2i.ZERO, GRID).has_point(to) and not to in taken:
				taken.append(to)
				var from := _middle(place)
				plan.dead_ends.append([from, from + Vector2(way) * PLACE * random.randf_range(0.6, 1.0)])
	# Before the rooms, so a room always gets the tap where they touch.
	stairs[floor_number] = [
		_make_stairs(plan, plan.path[0], Vector2.UP, floor_number - 1) if floor_number > 1 else null,
		_make_stairs(plan, plan.path[-1], plan.onward, floor_number + 1) if plan.stairs and floor_number < Floors.ROOMS.size() else null]
	for room in all:
		var side := sides.has(room)
		var stop: int = path.find(sides[room][1]) if side else at[main.find(room)]
		var middle := _middle(sides[room][0]) if side else plan.path[stop]
		plan.stop[room] = stop
		var tile := Button.new()
		# A boss has a skull instead of a number.
		if room == boss:
			tile.icon = BOSS
			tile.expand_icon = true
			tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			tile.text = str(Floors.number_on_floor(room))
		tile.size = BOSS_CHAMBER if room == boss else SIDE_CHAMBER if side else CHAMBER
		tile.position = middle - tile.size / 2
		tile.pivot_offset = tile.size / 2
		tile.add_theme_stylebox_override("disabled", SHUT)
		if side:
			plan.beside[room] = middle
			for look: String in ["normal", "hover"]:
				tile.add_theme_stylebox_override(look, SIDE)
		tile.focus_mode = Control.FOCUS_NONE
		tile.add_theme_font_size_override("font_size", 56)
		Buttons.choosable(tile, _group)
		tile.pressed.connect(func() -> void: picked.emit(room))
		plan.add_child(tile)
		tiles[room] = tile
		var under := HBoxContainer.new()
		under.alignment = BoxContainer.ALIGNMENT_CENTER
		under.add_theme_constant_override("separation", 2)
		under.mouse_filter = Control.MOUSE_FILTER_IGNORE
		under.size = Vector2(PLACE.x, 40)
		under.position = middle + Vector2(-PLACE.x / 2, tile.size.y / 2 + 6)
		plan.add_child(under)
		_under[room] = under
	return plan


## An unseen button, no larger than the stairs that are drawn there.
func _make_stairs(plan: Plan, chamber: Vector2, way: Vector2, to: int) -> Button:
	var button := Buttons.unseen()
	button.size = Vector2(110, 74) if way.x == 0 else Vector2(74, 110)
	button.position = chamber + way * 116 - button.size / 2
	button.pressed.connect(func() -> void: open(to))
	plan.add_child(button)
	return button


## The middle of a place, in the plan.
static func _middle(place: Vector2i) -> Vector2:
	return (Vector2(place) + Vector2(0.5, 0.5)) * PLACE


## The corridor through a floor, its dead ends, and the stairs down after a boss.
class Plan:
	extends Control

	var path: Array[Vector2] = []
	## Pairs of points.
	var dead_ends: Array[Array] = []
	var side_passages: Array[Array] = []
	var onward := Vector2.RIGHT
	## Whether stairs lead down from the last stop.
	var stairs := false
	## Where on the path each room lies, or the passage to it begins.
	var stop: Dictionary[int, int] = {}
	## The middle of each side room.
	var beside: Dictionary[int, Vector2] = {}

	## The way along the corridor from one room to another.
	func route(from: int, to: int) -> PackedVector2Array:
		var way := PackedVector2Array()
		if beside.has(from):
			way.append(beside[from])
		var step := 1 if stop[to] >= stop[from] else -1
		for i in range(stop[from], stop[to] + step, step):
			way.append(path[i])
		if beside.has(to):
			way.append(beside[to])
		return way

	func _draw() -> void:
		for passage in dead_ends:
			draw_line(passage[0], passage[1], DEAD_END, 22.0)
			draw_circle(passage[1], 20.0, DEAD_END)
		for passage in side_passages:
			draw_line(passage[0], passage[1], SIDE_PASSAGE, 18.0)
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


## Dust and golden sparks that shoot out from behind a room as it opens.
class Burst:
	extends Control

	const TIME := 0.8
	const SPARKS := 14
	const FALLING := 260.0

	var seed_of := 0
	var _age := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_age += delta
		queue_redraw()
		if _age >= TIME:
			queue_free()

	func _draw() -> void:
		StarBanner.draw_dust(self, Vector2.ZERO, 0.0, _age, seed_of)
		var random := RandomNumberGenerator.new()
		random.seed = seed_of
		for i in SPARKS:
			var way := Vector2.UP.rotated(TAU * i / SPARKS + random.randf_range(-0.15, 0.15))
			var far := random.randf_range(110.0, 190.0)
			var life := random.randf_range(0.6, 1.0) * TIME
			if _age >= life:
				continue
			var left := 1.0 - _age / life
			var color := StarBanner.GOLD if i % 3 != 0 else StarBanner.BONE
			# A short streak, along the way it flies.
			draw_line(_spark(way, far, _age), _spark(way, far, maxf(0.0, _age - 0.05)), Color(color, minf(1.0, left * 2.0)), 3.0 + 6.0 * left, true)

	## Quick at first, then it slows down and falls.
	static func _spark(way: Vector2, far: float, age: float) -> Vector2:
		var out := 1.0 - pow(1.0 - age / TIME, 3.0)
		return way * (45.0 + far * out) + Vector2(0, FALLING * age * age / 2)


## Rolls along a route, with a tail of smaller ones.
class Ball:
	extends Control

	var route: PackedVector2Array
	var room := 0
	var _gone := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## True when it has arrived.
	func roll(delta: float) -> bool:
		var length := _length()
		_gone += delta * maxf(ROLL_SPEED, length / ROLL_TIME)
		queue_redraw()
		return _gone >= length

	func _length() -> float:
		var all := 0.0
		for i in range(1, route.size()):
			all += route[i - 1].distance_to(route[i])
		return all

	func _at(gone: float) -> Vector2:
		for i in range(1, route.size()):
			var piece := route[i - 1].distance_to(route[i])
			if gone <= piece:
				return route[i - 1].move_toward(route[i], gone)
			gone -= piece
		return route[-1]

	func _draw() -> void:
		for i in range(6, 0, -1):
			if _gone > i * 16.0:
				draw_circle(_at(_gone - i * 16.0), 17.0 - i * 2.0, Color(StarBanner.GOLD, 0.6 - i * 0.08))
		draw_circle(_at(_gone), 24.0, StarBanner.BONE)
		draw_circle(_at(_gone), 19.0, StarBanner.GOLD)
