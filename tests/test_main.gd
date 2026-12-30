extends RefCounted
## Plays the real scene with simulated mouse input (touches arrive as mouse events too).

const KIT := "\n\nshadow_step 1\ndistract 1"
const FROM := Vector2(300, 500)
const RIGHT := Vector2(450, 510)
const UP := Vector2(310, 350)
const DOWN := Vector2(310, 650)
## Empty floor, away from every button.
const NOWHERE := Vector2(300, 1700)


const HELPER := preload("res://tests/helper.gd")
const EXAMPLES := HELPER.EXAMPLES


## A way the hero can go from where it stands, whatever the room looks like.
func free_way(game: Node) -> Vector2i:
	for way: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN]:
		var next := Rules.step(game.session.state, way)
		if next != null and next.status == RoomState.Status.PLAYING:
			return way
	return Vector2i.ZERO


func open(t, map := "S...E\n.....") -> Node:
	var game := await start(t)
	game.start_room(RoomParser.parse(map))
	await t.process_frame
	await t.process_frame
	return game


func start(t) -> Node:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	t.root.add_child(game)
	await t.process_frame
	return game


func open_caught(t) -> Node:
	var game := await open(t, "S..LE")
	await game.act(Vector2i.RIGHT)
	await game.act(Vector2i.RIGHT)
	await t.process_frame
	return game


## Waits for the moves, the remembered input and the undo animation.
func settle(t, game: Node) -> void:
	for i in 3:
		await t.process_frame
		while game.view.busy or game.view.is_rewinding():
			await t.process_frame


func mouse(t, at: Vector2, pressed: Variant = null, canceled := false) -> void:
	var event: InputEventMouse
	if pressed == null:
		event = InputEventMouseMotion.new()
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.canceled = canceled
	event.position = at
	event.global_position = at
	t.root.push_input(event, true)


func drag(t, from: Vector2, to: Vector2) -> void:
	mouse(t, from, true)
	mouse(t, to)
	mouse(t, to, false)


func tap(t, at: Vector2) -> void:
	drag(t, at, at)


func press_key(t, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	t.root.push_input(event, true)


func center_of(button: Control) -> Vector2:
	return button.get_global_rect().get_center()


func stands_on(game: Node, tile: Vector2i) -> bool:
	return game.view._hero.position.is_equal_approx(game.view.to_world(tile))


func looks(piece: PieceView, direction: Vector2i) -> bool:
	return absf(angle_difference(piece.rotation.y, atan2(direction.x, direction.y))) < 0.05


func test_swipe_directions(t) -> void:
	for case: Array in [[Vector2(100, 20), Vector2i.RIGHT], [Vector2(-100, 20), Vector2i.LEFT],
			[Vector2(10, -90), Vector2i.UP], [Vector2(10, 90), Vector2i.DOWN], [Vector2(12, 9), Vector2i.ZERO]]:
		t.check(SwipeInput.classify(Vector2.ZERO, case[0]) == case[1], "%s" % case[0])


func test_the_last_swipe_during_a_move_is_played_next(t) -> void:
	var game := await open(t)
	for to: Vector2 in [RIGHT, RIGHT, DOWN]:
		drag(t, FROM, to)
	t.check(game.session.state.hero == Vector2i(1, 0), "not before the first move is done")
	await settle(t, game)
	t.check(game.session.state.hero == Vector2i(1, 1) and game.session.state.turn == 2, "right, then down")
	drag(t, FROM, RIGHT)
	drag(t, FROM, RIGHT)
	tap(t, center_of(game.undo_button))
	t.check(game.session.state.hero == Vector2i(1, 1), "undo works at once")
	drag(t, FROM, UP)
	await settle(t, game)
	t.check(game.session.state.hero == Vector2i(1, 0), "and forgets the remembered swipe")
	game.free()


func test_a_remembered_swipe_does_not_reach_the_next_room(t) -> void:
	var game := await open(t, "SE")
	drag(t, FROM, RIGHT)
	drag(t, FROM, UP)
	await settle(t, game)
	game.load_room(2)
	await settle(t, game)
	t.check(game.session.state.turn == 0, "nothing played yet")
	game.free()


func test_a_tap_waits(t) -> void:
	var game := await open(t, "S.L.E\n\ndistract 1")
	var hero: Vector2 = game.view.hero_screen_position()
	drag(t, hero, hero + Vector2(8, 5))
	t.check(game.session.state.turn == 1 and game.session.state.hero == Vector2i(0, 0), "waits")
	await settle(t, game)
	tap(t, center_of(game.distract_button))
	tap(t, hero)
	t.check(game.session.state.turn == 1, "not while aiming")
	tap(t, center_of(game.distract_button))
	await game.perform(HeroAction.distract(Vector2i.UP))
	tap(t, center_of(game.distract_button))
	t.check(game.session.state.turn == 2, "not on a button, even one that is used up")
	drag(t, center_of(game.undo_button), center_of(game.undo_button) + Vector2(400, 0))
	t.check(game.session.state.turn == 2, "nor does a swipe from a button move")
	mouse(t, FROM, true)
	mouse(t, RIGHT, false, true)
	t.check(game.session.state.turn == 2, "nor a touch the phone cancels")
	game.free()


func test_after_being_caught(t) -> void:
	var game := await open_caught(t)
	drag(t, NOWHERE, NOWHERE + Vector2(200, 0))
	t.check(game.session.state.status == RoomState.Status.DEAD, "a swipe does nothing")
	for way: Callable in [func() -> void: tap(t, center_of(game.big_undo_button)),
			func() -> void: tap(t, NOWHERE), func() -> void: press_key(t, KEY_SPACE)]:
		t.check(game.fallen.visible and game.big_undo_button.is_visible_in_tree(), "the choices are shown")
		way.call()
		t.check(game.session.state.hero == Vector2i(1, 0) and not game.fallen.visible, "takes back one move")
		await game.act(Vector2i.RIGHT)
		await t.process_frame
	tap(t, center_of(game.big_retry_button))
	t.check(game.session.state.hero == Vector2i(0, 0) and not game.fallen.visible, "reset goes to the start")
	game.free()


func test_an_enemy_that_falls_as_it_strikes_still_knocks_you_out(t) -> void:
	# The patrol strikes from the spikes in the same turn that they rise.
	var game := await open(t, "S.xlE")
	await game.act(Rules.WAIT)
	await game.act(Vector2i.RIGHT)
	var state: RoomState = game.session.state
	t.check(state.caught_by == 0 and state.enemies.is_empty(), "it caught you and fell")
	t.check(game.view._hero._out, "you get crosses for eyes")
	t.check(game.view._hero.position.x < game.view.to_world(state.hero).x - 0.1, "and are thrown back")
	game.free()


func test_tapping_the_big_undo_twice_undoes_twice(t) -> void:
	var game := await open_caught(t)
	var at := center_of(game.big_undo_button)
	tap(t, at)
	tap(t, at)
	t.check(game.session.state.hero == Vector2i(0, 0) and game.session.state.turn == 0, "the second is no wait")
	game._undo_taps_until = 0
	tap(t, at)
	t.check(game.session.state.turn == 1, "but later a tap waits again")
	await settle(t, game)
	game.free()


func test_only_a_tap_in_the_dungeon_waits(t) -> void:
	var game := await open_room(t, 5)
	var view: RoomView = game.view
	for tile: Vector2i in [Vector2i(0, 0), Vector2i(4, 0), Vector2i(0, 6), Vector2i(4, 6)]:
		t.check(view.is_in_dungeon(view.tile_screen_position(tile)), "the corner %s is inside" % tile)
	var top: float = view.tile_screen_position(Vector2i(2, 0)).y
	var below := Vector2(540, view.tile_screen_position(Vector2i(2, 6)).y + 200)
	for at: Vector2 in [Vector2(540, 100), Vector2(540, top - 200), below]:
		tap(t, at)
		await settle(t, game)
		t.check(game.session.state.turn == 0, "a tap at %s does nothing" % at)
	tap(t, view.hero_screen_position())
	await settle(t, game)
	t.check(game.session.state.turn == 1, "a tap in the dungeon waits")
	var undo_area: Rect2 = game.undo_button.get_global_rect()
	tap(t, undo_area.end + Vector2(30, 30))
	await settle(t, game)
	t.check(game.session.state.turn == 0, "just next to undo still undoes")
	var cog: Rect2 = game.settings_button.get_global_rect()
	tap(t, Vector2(cog.position.x - 30, cog.end.y + 30))
	t.check(game.menu.visible, "and just next to the cog opens the settings")
	game.free()


func test_settings_menu(t) -> void:
	Progress.set_all_open(true)
	var game := await open(t)
	await game.act(Vector2i.DOWN)
	t.check(not game.retry_button.is_visible_in_tree(), "reset is hidden at first")
	tap(t, center_of(game.settings_button))
	await t.process_frame
	drag(t, NOWHERE, NOWHERE + Vector2(300, 0))
	press_key(t, KEY_RIGHT)
	t.check(game.session.state.turn == 1, "no moves behind the menu")
	var options: Array = game.menu.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.is_visible_in_tree() and button.text != "")
	options.sort_custom(func(a: Button, b: Button) -> bool: return center_of(a).y < center_of(b).y)
	t.check(options.map(func(button: Button) -> String: return button.text) == ["Resume", "Reset room", "Sound: on", "Back to map", "Quit to main menu"],
		"what you can do")
	tap(t, center_of(options[0]))
	t.check(game.session.state.turn == 1 and not game.menu.visible, "Resume only closes it")
	tap(t, center_of(game.settings_button))
	await t.process_frame
	tap(t, center_of(game.retry_button))
	t.check(game.session.state.turn == 0 and not game.menu.visible, "reset closes the menu")
	tap(t, center_of(game.settings_button))
	await t.process_frame
	tap(t, center_of(game.map_button))
	await t.process_frame
	var map: FloorMap = game.floor_map
	t.check(map.visible and not game.menu.visible and map.number == 1, "Back to map opens the floor you are on")
	tap(t, center_of(map.next_button))
	await t.process_frame
	t.check(map.tiles[9].is_visible_in_tree() and not map.tiles[1].is_visible_in_tree(), "with only its own rooms")
	press_key(t, KEY_RIGHT)
	t.check(game.session.state.turn == 0, "no moves behind the map")
	tap(t, center_of(map.tiles[9]))
	await t.process_frame
	t.check(game._title.text == "Room 3" and not map.visible, "opens room 9, the third on its floor")
	var marked: Array = map.tiles.keys().filter(func(room: int) -> bool: return map.tiles[room].button_pressed)
	t.check(marked == [9], "only room 9 is marked")
	tap(t, center_of(game.settings_button))
	await t.process_frame
	tap(t, center_of(game.map_button))
	await t.process_frame
	tap(t, center_of(map.next_button))
	t.check(map.number == 3 and map.tiles[16].is_visible_in_tree(), "the arrows turn to the next floor")
	t.check(map.close_button.is_visible_in_tree(), "with a way back to the room")
	tap(t, center_of(map.close_button))
	t.check(not map.visible and game._title.text == "Room 3", "closing it changes nothing")
	game.free()
	Progress.set_all_open(false)


func test_the_map_of_a_floor(t) -> void:
	for number in range(1, Floors.ROOMS.size() + 1):
		var path := FloorMap.corridor(number, 10)
		t.check(path == FloorMap.corridor(number, 10), "floor %d always looks the same" % number)
		for i in path.size():
			t.check(Rect2i(Vector2i.ZERO, FloorMap.GRID).has_point(path[i]) and path.find(path[i]) == i,
				"the corridor stays on the plan and never crosses itself")
			t.check(i == 0 or (path[i] - path[i - 1]).length_squared() == 1, "and goes from place to place")
	t.check(FloorMap.corridor(1, 7) != FloorMap.corridor(2, 7), "every floor has its own plan")
	t.check(FloorMap.corridor(1, 14, 13).size() == 14, "never shorter than its stops, however much lies beside it")
	var map := FloorMap.new()
	for room: int in map.tiles:
		var others: Array = map.tiles.keys().filter(func(other: int) -> bool:
			return other != room and Floors.of(other) == Floors.of(room) \
				and map.tiles[other].get_rect().intersects(map.tiles[room].get_rect()))
		t.check(others.is_empty(), "room %d has its own place" % room)
	for floor_number: int in map._plans:
		var plan: FloorMap.Plan = map._plans[floor_number]
		var beyond := plan.path[-1] + plan.onward * FloorMap.PLACE
		t.check(not plan.stairs or not plan.path.any(func(place: Vector2) -> bool: return place.is_equal_approx(beyond)),
			"the stairs of floor %d lead to an empty place" % floor_number)
		t.check(not plan.stairs or plan.onward == Vector2.RIGHT, "to the right of the boss, clear of its skulls: floor %d" % floor_number)
	t.check(map.tiles[101].icon == FloorMap.BOSS and map.tiles[101].text == "", "the boss is a skull")
	t.check(map.tiles[7].text == "1" and map.tiles[21].text == "4", "that start again on every floor")
	map.free()


## [the room that was finished, the rooms finished before it, the floor of the map then, the room that moves (0 for none),
## the room you are in when you open the game again].
func test_the_map_only_shows_what_you_opened(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	var game := await start(t)
	var floor_1: Array[int] = [1, 2, 3, 4, 26, 5, 27, 28]
	for one: Array in [
		[3, [1, 2], 1, 4, 4],
		[3, floor_1 + [101, 7], 1, 0, 8],
		[101, floor_1, 2, 7, 7],
		[101, floor_1 + [101, 7], 1, 0, 8],
		[26, floor_1 + [101, 7], 1, 0, 8],
		[27, [1, 2, 3, 4, 5, 28], 1, 101, 101],
		[28, Floors.order(), 1, 0, 28],
	]:
		Progress.wipe("rogue")
		for room: int in one[1]:
			Progress.add_stars("rogue", room, Stars.FINISH)
		var before := Progress.stars("rogue")
		game.load_room(one[0])
		Progress.add_stars("rogue", one[0], Stars.FINISH)
		game._open_map_after(before)
		var map: FloorMap = game.floor_map
		var rolled := false
		for i in 400:
			await t.process_frame
			rolled = rolled or not map._balls.is_empty()
			if map._invite != null and map._invite.is_valid():
				break
		var name := "room %d after %s: " % [one[0], one[1]]
		t.check(map.visible and map.number == one[2], name + "the map shows floor %d" % map.number)
		var moves: bool = map._invite != null and map._invite.is_valid()
		t.check(moves == (one[3] != 0) and rolled == moves, name + "a ball only for what is new")
		t.check(one[3] == 0 or not before.has(one[3]) and Floors.is_open(one[3], Progress.stars("rogue")), name + "which is open now")
		t.check(Progress.room("rogue") == one[4], name + "goes on in room %d" % Progress.room("rogue"))
		var golden := map.tiles.keys().filter(func(room: int) -> bool: return map.tiles[room].button_pressed)
		t.check(golden == [one[3] if moves else one[0]], name + "golden is %s" % [golden])
		t.check(map.play_button.is_visible_in_tree() == moves, name + "Play is only there if the map points at a room")
		if moves:
			await t.process_frame
			tap(t, center_of(map.play_button))
			await t.process_frame
			t.check(game._room_number == one[3] and not map.visible, name + "Play goes to room %d" % game._room_number)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_stairs_only_after_a_boss(t) -> void:
	var game := await open(t, "SE")
	var view: RoomView = game.view
	for down: bool in [false, true]:
		var room := RoomParser.parse("SE")
		view.stairs_down = down
		view.show_room(room)
		view.animate_to(Rules.perform(room, HeroAction.move(Vector2i.RIGHT)))
		while view.busy:
			await t.process_frame
		t.check((view._hero.position.y < -0.5) == down, "walks %s" % ("down the stairs" if down else "out on the level"))
	var room := RoomParser.parse(".....\n....E\nS....")
	view.stairs_in = false
	view.show_room(room)
	view.enter(room)
	t.check(view.is_entering() and view._hero.position.y < 0.2, "comes in on the level")
	view.stairs_in = true
	view.show_room(room)
	view.enter(room)
	t.check(view.is_entering() and view._hero.position.y > 0.3, "or down the stairs, from another floor")
	for number: int in [1, 2, 101, 7, 8, 102, 16, 17, 103]:
		game.load_room(number)
		t.check(view.stairs_down == Floors.is_boss(number), "only a boss has stairs down: room %d" % number)
		t.check(view.stairs_in == (number in [1, 7, 16]), "only the first room of a floor has stairs in: room %d" % number)
	game.free()


func test_the_start_menu(t) -> void:
	Progress.set_room("rogue", 1)
	var game := await start(t)
	await t.process_frame
	t.check(game.heroes.is_visible_in_tree(), "you choose a character first")
	t.check(game.heroes.squares[0].button_pressed and game.get_node("%HeroName").text == "Rogue", "the rogue")
	press_key(t, KEY_UP)
	t.check(game.session == null, "no moves behind it")
	# The shape of a short phone. The window of the tests is wider.
	game.heroes.set_anchors_preset(Control.PRESET_TOP_LEFT)
	game.heroes.size = Vector2(1080, 1920)
	await t.process_frame
	t.check(game.heroes.get_node("%HeroScreen").get_combined_minimum_size().y <= 1920, "fits on a short phone")
	tap(t, center_of(game.heroes.play_button))
	t.check(not game.heroes.visible and game._title.text == "Room 1", "then room 1 starts")
	t.check(game._tutorial != null and game.session.state.distracts == 0, "with its lesson, without abilities")
	await game.act(Vector2i.UP)
	tap(t, center_of(game.settings_button))
	await t.process_frame
	tap(t, center_of(game.hero_button))
	t.check(game.heroes.visible and not game.menu.visible, "the settings lead back to it")
	game.heroes.pick()
	t.check(not game.heroes.visible and game.session.state.turn == 1, "and your room is as you left it")
	game.free()


func test_you_go_on_where_you_were(t) -> void:
	Progress.set_room("rogue", 9)
	var game := await start(t)
	game.heroes.pick()
	t.check(game._title.text == "Room 3", "in the room you were in")
	game.load_room(12)
	t.check(Progress.room("rogue") == 12, "which is remembered")
	Progress.set_room("rogue", 99)
	t.check(Progress.room("rogue") == 1, "a room that no longer exists is not")
	game.free()


## Waits until nothing rolls over the map any more.
func rolled(t, game: Node) -> void:
	for i in 400:
		if game.floor_map._invite != null:
			return
		await t.process_frame


func test_stairs_on_the_map_lead_to_the_other_floor(t) -> void:
	var game := await open(t)
	var map: FloorMap = game.floor_map
	game._open_map(1)
	await t.process_frame
	t.check(map.stairs[1][0] == null and map.stairs[3][1] == null, "nothing above the first floor or below the last")
	for step: Array in [[1, 1, 2], [2, 1, 3], [3, 0, 2], [2, 0, 1]]:
		tap(t, center_of(map.stairs[step[0]][step[1]]))
		await t.process_frame
		t.check(map.visible and map.number == step[2], "from floor %d to floor %d" % [step[0], step[2]])
	for number in map.stairs:
		for button: Button in map.stairs[number].filter(func(one: Variant) -> bool: return one != null):
			for room: int in Floors.stops(number):
				t.check(not button.get_rect().intersects(map.tiles[room].get_rect()), "floor %d: the stairs keep clear of room %d" % [number, room])
	game.free()


func test_a_ball_opens_the_next_rooms(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	for number: int in [1, 2, 3]:
		Progress.add_stars("rogue", number, Stars.FINISH)
	var game := await open(t, "SE")
	game._room_number = 4
	await finish(t, game)
	var map: FloorMap = game.floor_map
	var fresh: Array[int] = []
	for number: int in Floors.rooms(1):
		if Floors.is_open(number, Progress.stars("rogue")) and Floors.before(number) == 4:
			fresh.append(number)
	t.check(map.visible and map.number == 1 and fresh == [26, 5], "after a room comes the map, with two rooms to open")
	t.check(map.tiles[26].disabled and map.tiles[5].disabled, "still shut")
	var have := Floors.total(Progress.stars("rogue"))
	var on_floor := func(floor_number: int) -> int:
		var all := 0
		for number: int in Floors.stops(floor_number):
			all += Stars.how_many(number)
		return all
	t.check(map._total.text == str(have) and map._left.text == str(on_floor.call(1) - have), "all your stars at the top, and what this floor has left")
	map._show_floor(2)
	t.check(on_floor.call(2) != on_floor.call(1) - have and map._total.text == str(have) and map._left.text == str(on_floor.call(2)),
		"which is another number on another floor")
	var every: Dictionary[int, int] = {}
	for number: int in Floors.stops(2):
		every[number] = Stars.possible(number)
	map.show_stars(every, false)
	t.check(map._left.text == "0", "down to nothing")
	map.show_stars(Progress.stars("rogue"), false)
	map._show_floor(1)
	await rolled(t, game)
	t.check(not map.tiles[26].disabled and not map.tiles[5].disabled, "until the ball gets there")
	for i in 60:
		await t.process_frame
	t.check(map._plans[1].get_children().all(func(part: Node) -> bool: return not part is FloorMap.Burst), "and its sparks are gone after a moment")
	t.check(map._under[5].get_child_count() == 2 and map._balls.is_empty(), "with what you can earn under it")
	tap(t, center_of(map.tiles[5]))
	await t.process_frame
	t.check(not map.visible and game._room_number == 5, "and a tap goes in")
	game._room_number = 5
	game.start_room(RoomParser.parse("SE"))
	await finish(t, game)
	map.open(2)
	map.open(1)
	t.check(not map.tiles[28].disabled, "looking elsewhere does not keep it shut")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_the_boss_lies_between_two_floors(t) -> void:
	Progress.set_all_open(true)
	var game := await open(t)
	for floor: int in [1, 2]:
		game._room_number = Floors.rooms(floor).back()
		game.start_room(RoomParser.parse("SE"))
		await finish(t, game)
		await rolled(t, game)
		tap(t, center_of(game.floor_map.tiles[Floors.BOSSES[floor - 1]]))
		await t.process_frame
		t.check(game._room_number == Floors.BOSSES[floor - 1], "after the last room")
		t.check(game.get_node("%BossIcon").visible and not game._title.visible, "the boss, with a skull for a title")
		t.check(game.floor_map.tiles[game._room_number].button_pressed, "marked on the map")
		game.start_room(RoomParser.parse("SE"))
		await finish(t, game)
		await rolled(t, game)
		t.check(game.floor_map.visible and game.floor_map.number == floor + 1, "then the map goes down to the next floor")
		tap(t, center_of(game.floor_map.tiles[Floors.rooms(floor + 1)[0]]))
		await t.process_frame
		t.check(not game.heroes.visible and game._title.text == "Room 1", "where you go on")
		t.check(game.get_node("%Floor").text == "F%d ·" % (floor + 1), "which it says")
	game.free()
	Progress.set_all_open(false)


func test_the_bull_takes_a_hit(t) -> void:
	var game := await open(t, "..E\nS..\nB..\n...")
	var view: RoomView = game.view
	t.check(view._enemies[0]._armour.all(func(part: Node3D) -> bool: return part.visible), "two pieces of armour")
	var skulls: BossSkulls = game.get_node("%BossIcon")
	t.check(skulls.visible and skulls.left() == 3 and skulls._skulls.all(func(skull: Control) -> bool: return skull.visible),
		"and a skull over the room for every hit it takes")
	await game.act(Vector2i.DOWN)
	t.check(skulls.left() == 2 and skulls._skulls[2].visible, "one is knocked off, when the blow lands")
	await t.create_timer(RoomView.HIT_TIME + 0.1).timeout
	t.check(view.find_child("LooseArmour", true, false) != null, "and the piece of armour flies off it")
	await settle(t, game)
	var loose := view.find_child("LooseArmour", true, false) as LoosePiece
	if loose != null:
		var inside := true
		while is_instance_valid(loose):
			inside = inside and absf(loose.position.x) <= 1.5 and absf(loose.position.z) <= 2.0 and loose.position.y > 0.0
			await t.process_frame
		t.check(inside, "it bounces about and stays in the room")
	t.check(not skulls._skulls[2].visible and skulls._skulls[1].visible, "then it is gone")
	t.check(view.find_child("LooseArmour", true, false) == null, "and so is the piece")
	t.check(view._enemies[0].position.is_equal_approx(view.to_world(Vector2i(0, 2))), "it stays there")
	t.check(view._hero.position.is_equal_approx(view.to_world(Vector2i(0, 1))), "and so do you")
	t.check(view._enemies[0]._armour[0].visible and not view._enemies[0]._armour[1].visible, "without a piece")
	game.undo()
	await settle(t, game)
	t.check(view._enemies[0]._armour[1].visible, "undo gives it back")
	t.check(skulls.left() == 3 and skulls._skulls[2].visible and skulls._skulls[2].modulate == Color.WHITE, "and the skull")
	game.free()


func test_the_bell_ringer_rings_and_a_guard_comes_in(t) -> void:
	var game := await open(t, "ST...\n.##.E\n.#...\n.#...\n\nnoise 1")
	var view: RoomView = game.view
	var state: RoomState = game.session.state
	state.enemies[0].facing = Vector2i.RIGHT
	state.noises = 0
	view.show_room(state)
	t.check(view._enemies[0]._mark.text == "", "nothing stands over him")
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	t.check(view._enemies[0].position.is_equal_approx(view.to_world(Vector2i(1, 0))), "he stays where he is")
	t.check(view._enemies[0]._armour[0].visible and not view._enemies[0]._armour[1].visible, "a piece is out of his bell")
	t.check(view._enemies[0]._swing > 0.0, "his bell swings")
	t.check(view._enemies.has(101) and view._enemies[101].scale.is_equal_approx(Vector3.ONE), "a guard has come in")
	t.check(view._enemies[101]._mark.text == "!", "and comes for you")
	var marks := RoomView._marks(game.session.state)
	t.check(marks.has(Vector3i(0, 0, RoomView.Mark.WARNING)) and not marks.has(Vector3i(0, 0, RoomView.Mark.CAUGHT)),
		"he has only just turned: the tile in front of him warns and is not red yet")
	var later: RoomState = game.session.state.copy()
	later.hurt = {}
	t.check(RoomView._marks(later).has(Vector3i(0, 0, RoomView.Mark.CAUGHT)), "once he has found his feet it is")
	t.check(game.session.state.noises == 0 and game.noise_button.spent, "and you get nothing back")
	game.undo()
	await settle(t, game)
	t.check(view._enemies[0]._armour[1].visible and not view._enemies.has(101), "undo mends the bell and sends the guard away")
	game.free()


func test_a_gate_breaks_on_the_warden(t) -> void:
	var game := await open(t)
	var view: RoomView = game.view
	var gate := Vector2i(2, 1)
	game.start_room(HELPER.warden_in_the_gate())
	game.view.skip_intro()
	await settle(t, game)
	var exit: Vector2i = game.session.state.exit
	var whole: Mesh = view._lids[gate].mesh
	t.check(is_zero_approx(view._lids[exit].position.y), "bars before the way out")
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	t.check(game.session.state.broken.has(gate) and view._lids[gate].mesh != whole, "the gate that shut on him is broken")
	t.check(is_zero_approx(view._lids[gate].position.y), "stumps where the gate was")
	t.check(view._enemies[0]._armour[0].visible and not view._enemies[0]._armour[1].visible, "and the band round his foot is off him")
	t.check(is_zero_approx(view._enemies[0].position.y), "back on his feet")
	game.undo()
	await settle(t, game)
	t.check(view._enemies[0]._armour[1].visible and game.session.state.broken.is_empty(), "undo mends both")
	var last := HELPER.warden_in_the_gate()
	last.enemies[0].hits = 1
	game.start_room(last)
	game.view.skip_intro()
	await settle(t, game)
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	t.check(game.session.state.enemies.is_empty() and view._lids[exit].position.y < -0.4, "with him down, the bars are gone")
	game.free()


## Where the lava has hardened, a plate pushes lava out over its tile, but never goes under itself.
func test_a_pressed_slab_pushes_lava_out(t) -> void:
	var game := await open(t, "So.=E\n.....")
	game.view.heat = 1.0
	game.start_room(RoomParser.parse("So.=E\n....."))
	await settle(t, game)
	var slab: MeshInstance3D = game.view._lids[Vector2i(1, 0)]
	var flood: MeshInstance3D = slab.get_meta("flood")
	var spread := func() -> float: return flood.material_override.get_shader_parameter("spread")
	t.check(is_zero_approx(spread.call()), "no lava on the tile before anyone steps on it")
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	await (flood.get_meta("run") as Tween).finished
	t.check(is_equal_approx(spread.call(), 1.0), "it runs over the tile")
	t.check(slab.position.y + slab.mesh.get_aabb().end.y > flood.position.y + 0.02, "the slab lies above it")
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	await (flood.get_meta("run") as Tween).finished
	t.check(is_zero_approx(spread.call()), "and it runs back")
	game.free()


## Where the lava has hardened, the way out is shut by molten rock. It falls apart instead of sinking.
func test_molten_rock_falls_apart(t) -> void:
	var game := await open(t, EXAMPLES["warden"])
	game.view.heat = 1.0
	game.start_room(RoomParser.parse(EXAMPLES["warden"]))
	game.view.skip_intro()
	await settle(t, game)
	var exit: Vector2i = game.session.state.exit
	var gate: Node3D = game.view._lids[exit]
	t.check(gate is MoltenGate and is_zero_approx(gate.position.y), "rock before the way out")
	var beaten: RoomState = game.session.state.copy()
	beaten.enemies.clear()
	game.view._tween = game.view.create_tween().set_parallel(true)
	game.view._move_lids(beaten)
	await game.view._tween.finished
	t.check(gate._rocks.all(func(rock: Node3D) -> bool: return rock.scale.x < 0.1), "nothing is left of the rocks")
	t.check(gate.position.y < -0.4, "and the way out is free")
	game.free()


func test_a_stuck_bull_sees_stars(t) -> void:
	var game := await open(t, "S...E\n.....\nB....")
	var view: RoomView = game.view
	for stuck in [3, 2, 1, 0]:
		var state: RoomState = game.session.state.copy()
		state.enemies[0].stuck = stuck
		view.show_room(state)
		t.check(view._enemies[0].stars() == stuck, "%d stars for %d moves" % [stuck, stuck])
		t.check(view._enemies[0]._mark.text == "", "and no mark of alarm")
	game.free()


func test_the_turn_counter(t) -> void:
	var game := await open(t)
	game.load_room(1)
	t.check(BestTurns.tell(game.session.state).is_valid_int(), "it knows the fewest turns")
	t.check(game.turn_counter.is_visible_in_tree() and game.turn_counter.text == "Turn 0", "at the start")
	await game.act(free_way(game))
	t.check(game.turn_counter.text == "Turn 1", "one turn later")
	game.undo()
	t.check(game.turn_counter.text == "Turn 0", "undo takes it back")
	# Without a number, so it stays in this room after winning.
	game._room_number = 0
	game.start_room(RoomParser.parse("S.R.E" + KIT))
	await game.perform(HeroAction.shadow_step(0))
	t.check(game.turn_counter.text == "Turn 0", "a shadow step takes no turn")
	await game.act(Vector2i.RIGHT)
	await game.act(Vector2i.RIGHT)
	await game.act(Vector2i.RIGHT)
	t.check(game.session.state.status == RoomState.Status.WON and game.turn_counter.text == "Turn 3", "winning takes one too")
	game.free()


func test_a_one_off_room_can_be_restarted(t) -> void:
	var game := await open(t)
	game._room_number = 0
	game.start_room(RoomParser.parse("S.E"))
	await game.act(Vector2i.RIGHT)
	t.check(not game.play_again_button.visible, "not while you play")
	await game.act(Vector2i.RIGHT)
	t.check(game.play_again_button.is_visible_in_tree() and game.play_again_button.text == "Restart", "once you are out")
	await t.process_frame
	tap(t, center_of(game.play_again_button))
	t.check(game._room_number == 0 and game.session.state.status == RoomState.Status.PLAYING, "it starts the same room, not the first one")
	t.check(not game.play_again_button.visible, "and is gone again")
	game.free()


func test_an_ability_icon_explains_itself(t) -> void:
	var game := await open(t)
	game._open_heroes()
	await t.process_frame
	await t.process_frame
	var icons: Array = game.heroes.get_node("%HeroAbilities").get_children()
	t.check(icons.size() == 2 and icons.all(func(icon: Control) -> bool: return icon is Button), "two icons")
	tap(t, center_of(icons[1]))
	await t.process_frame
	t.check(game.learned.is_visible_in_tree() and game.get_node("%LearnedName").text == "Shadow step", "a pop-up")
	press_key(t, KEY_SPACE)
	t.check(not game.learned.visible and game.heroes.visible, "a key closes only the pop-up")
	tap(t, center_of(icons[0]))
	await t.process_frame
	tap(t, center_of(game.get_node("%CloseLearned")))
	t.check(not game.learned.visible and game.heroes.visible, "and so does its button")
	game.free()


func test_shadow_step_onto_raised_spikes(t) -> void:
	var game := await open(t, "S...E\n..Lx." + KIT)
	await game.act(Rules.WAIT)
	await game.act(Rules.WAIT)
	t.check(not game.shadow_button.disabled, "you can try it")
	game.toggle_aim(HeroAction.Kind.SHADOW_STEP)
	var landing: MeshInstance3D = game.view._targets[0].landing
	t.check(landing.material_override == RoomView._mark_material(RoomView.Mark.CAUGHT), "marked as deadly")
	await game.perform(HeroAction.shadow_step(0))
	t.check(game.fallen.visible and stands_on(game, Vector2i(3, 1)), "you fall there")
	game.undo()
	await settle(t, game)
	t.check(not game.fallen.visible and game.session.state.shadow_steps == 1, "undo gives it back")
	game.free()


func test_when_the_skill_buttons_work(t) -> void:
	var game := await open(t, "S....\n...<.\n....E" + KIT)
	t.check(not game.shadow_button.disabled and not game.distract_button.disabled, "from stealth")
	await game.act(Vector2i.DOWN)
	t.check(game.shadow_button.disabled and game.distract_button.disabled, "not while chased")
	game.start_room(RoomParser.parse("S..<.\n....E" + KIT))
	t.check(game.shadow_button.disabled and game.distract_button.disabled, "not while an enemy looks at you")
	game.start_room(RoomParser.parse("S.L#E\n....." + KIT))
	t.check(game.shadow_button.disabled, "not with a wall behind the only enemy")
	game.start_room(RoomParser.parse("S.L.E"))
	t.check(not game.shadow_button.is_visible_in_tree() and not game.distract_button.is_visible_in_tree(),
		"hidden in rooms without them")
	game.free()


func test_shadow_step_by_tapping(t) -> void:
	# The second guard has a wall behind it.
	var game := await open(t, "S.L.E\n..L#.\n....." + KIT)
	var view: RoomView = game.view
	tap(t, center_of(game.shadow_button))
	t.check(view._targets.keys() == [0], "only the guard with room behind it")
	var at := view.enemy_screen_position(0)
	mouse(t, at, true)
	var frame: MeshInstance3D = view._targets[0].frame
	var landing: MeshInstance3D = view._targets[0].landing
	t.check(frame.material_override == RoomView._mark_material(RoomView.Mark.TARGET)
		and is_equal_approx(frame.position.x, view.to_world(Vector2i(2, 0)).x), "a frame on the guard's tile")
	t.check(view.hovered_target() == 0 and is_equal_approx(landing.get_instance_shader_parameter("strength"), 1.0),
		"hovered, it shows in full where you would land")
	mouse(t, at + Vector2(0, 400))
	mouse(t, at + Vector2(0, 400), false)
	t.check(game.session.state.shadow_steps == 1 and not view._targets.is_empty(), "lifted elsewhere: still aiming")
	t.check(landing.visible and is_equal_approx(landing.get_instance_shader_parameter("strength"), RoomView.LANDING_REST),
		"and the square is faint again")
	tap(t, at)
	t.check(game.session.state.hero == Vector2i(3, 0) and view._targets.is_empty(), "behind the guard")
	await settle(t, game)
	t.check(stands_on(game, Vector2i(3, 0)) and looks(view._hero, Vector2i.LEFT), "shown there, facing its back")
	t.check(game.shadow_button.disabled, "used up")
	game.free()


func test_aiming_a_noise_shows_where_it_lands(t) -> void:
	# To the right it lands two steps from the guard, down it is out of its reach.
	var game := await open(t, "S...#\n.##D.\n.##..\n.##..\n....E\n\nnoise 1")
	var view: RoomView = game.view
	tap(t, center_of(game.noise_button))
	t.check(view._throws.size() == 4, "one for every direction")
	var right: Dictionary = view._throws[Vector2i.RIGHT]
	var down: Dictionary = view._throws[Vector2i.DOWN]
	t.check(right.tile == Vector2i(3, 0) and down.tile == Vector2i(0, 4), "at the wall it hits")
	t.check(right.rest.visible and down.rest.visible and not right.held.visible, "at first only the tiles")
	t.check(right.rest.get_child_count() == 1 and view._throws[Vector2i.UP].rest.get_child_count() == 0, "but not the one you stand on")
	mouse(t, FROM, true)
	mouse(t, RIGHT)
	t.check(right.held.visible and not right.rest.visible and down.rest.visible, "pointing that way lights up that tile")
	t.check(right.coming.size() == 1 and right.coming[0].text == "?"
		and is_equal_approx(right.coming[0].position.x, view.enemy_position(0).x), "with a mark over who would come")
	mouse(t, DOWN)
	t.check(down.held.visible and not right.held.visible and down.coming.is_empty(), "down nobody comes")
	mouse(t, FROM)
	mouse(t, FROM, false)
	t.check(game.session.state.noises == 1 and not down.held.visible and down.rest.visible, "lifted where it came down: still aiming")
	drag(t, FROM, RIGHT)
	t.check(game.session.state.noises == 0 and view._throws.is_empty(), "thrown, and the preview is gone")
	t.check(game.session.state.enemies[0].mode == EnemyState.Mode.CALLED, "and the one with the mark comes")
	await settle(t, game)
	game.free()


func test_a_noise_goes_to_the_marked_tile_you_tap(t) -> void:
	var game := await open(t, "S...#\n.##D.\n.##..\n.##..\n....E\n\nnoise 1")
	var view: RoomView = game.view
	tap(t, center_of(game.noise_button))
	var tiles := view.throw_screen_positions()
	t.check(tiles.size() == 2 and tiles.has(Vector2i.RIGHT) and tiles.has(Vector2i.DOWN), "not the tile you stand on")
	mouse(t, tiles[Vector2i.DOWN], true)
	t.check(view._throws[Vector2i.DOWN].held.visible, "a finger on the tile shows that throw")
	mouse(t, tiles[Vector2i.DOWN] + Vector2(0, -200))
	t.check(view._throws[Vector2i.UP].held.visible, "but a swipe from there counts as a swipe")
	mouse(t, tiles[Vector2i.DOWN], false, true)
	t.check(game.session.state.noises == 1, "nothing is thrown yet")
	tap(t, tiles[Vector2i.RIGHT])
	t.check(game.session.state.noises == 0 and game.session.state.enemies[0].mode == EnemyState.Mode.CALLED, "a tap throws it there")
	await settle(t, game)
	game.free()


func test_a_marking_leaves_the_plate_in_sight(t) -> void:
	var game := await open(t, "S.o.D\n....E\n...=.")
	var on_plate: MeshInstance3D = game.view._make_marker(Vector2i(2, 0), RoomView.Mark.CAUGHT, 0.03)
	var on_floor: MeshInstance3D = game.view._make_marker(Vector2i(1, 0), RoomView.Mark.CAUGHT, 0.03)
	t.check(on_plate.get_instance_shader_parameter("window") == 1.0, "clear in the middle on a plate")
	t.check(on_floor.get_instance_shader_parameter("window") == 0.0, "but filled on the floor")
	on_plate.free()
	on_floor.free()
	game.free()


func test_hero_fades_only_in_stealth(t) -> void:
	var game := await open(t, "S..<.\n....E")
	t.check(not game.view._hero.faded, "in view of a hunter")
	await game.act(Rules.WAIT)
	await game.act(Vector2i.DOWN)
	t.check(game.view._hero.faded, "around the corner")
	game.undo()
	t.check(not game.view._hero.faded, "in view again after undo")
	game.start_room(RoomParser.parse("S...E"))
	t.check(not game.view._hero.faded, "nobody to hide from")
	game.free()


func test_danger_squares(t) -> void:
	var game := await open(t, "r....\nS...E")
	var before: Vector3 = game.view._watched.get_child(0).position
	await game.act(Rules.WAIT)
	await t.process_frame
	t.check(game.view._watched.get_child_count() == 2
		and game.view._watched.get_child(0).position.x > before.x, "move along with a patrol")
	game.free()
	var s := Rules.perform(RoomParser.parse("S....\n...LE" + KIT), HeroAction.distract(Vector2i.UP))
	for expected: Array in [[], [RoomView.Mark.WARNING], [RoomView.Mark.CAUGHT]]:
		s = Rules.step(s, Rules.WAIT)
		for mark: RoomView.Mark in [RoomView.Mark.WARNING, RoomView.Mark.CAUGHT]:
			t.check(RoomView._marks(s).has(Vector3i(2, 1, mark)) == (mark in expected),
				"a warning the turn before a guard looks back, then red")


func test_the_skull_of_an_enemy_away_from_its_post_is_orange(t) -> void:
	var room := RoomParser.parse(".....\nS.<..\n....E")
	var front := func(state: RoomState) -> Array:
		var enemy := state.enemies[0]
		var tile := enemy.pos + enemy.facing
		return [RoomView.Mark.CAUGHT, RoomView.Mark.WARNING].filter(func(mark: RoomView.Mark) -> bool:
			return RoomView._marks(state).has(Vector3i(tile.x, tile.y, mark)))
	t.check(front.call(room) == [RoomView.Mark.CAUGHT], "red at its post")
	room.enemies[0].mode = EnemyState.Mode.CHASING
	t.check(front.call(room) == [RoomView.Mark.WARNING], "orange while it chases you")
	room.enemies[0].mode = EnemyState.Mode.CALM
	room.enemies[0].post = Vector2i(4, 1)
	t.check(front.call(room) == [RoomView.Mark.WARNING], "orange on the way back to its post")
	room.enemies[0].kind = EnemyState.Kind.PATROL
	t.check(front.call(room) == [RoomView.Mark.CAUGHT], "a patrol is never away from its post")


func test_undo_plays_the_move_backwards(t) -> void:
	var game := await open(t, "S...E\n.....\nr....")
	var view: RoomView = game.view
	await game.act(Vector2i.DOWN)
	await game.act(Vector2i.RIGHT)
	game.undo()
	t.check(game.session.state.hero == Vector2i(0, 1) and not view.busy, "undone at once")
	t.check(stands_on(game, Vector2i(1, 1)) and looks(view._hero, Vector2i.RIGHT), "seen from where it was")
	await settle(t, game)
	t.check(stands_on(game, Vector2i(0, 1)) and looks(view._hero, Vector2i.DOWN), "ends as it stood before")
	t.check(view._enemies[0].position.is_equal_approx(view.to_world(Vector2i(1, 2))), "the patrol too")
	game.start_room(RoomParser.parse("SR..E"))
	await game.act(Vector2i.RIGHT)
	game.undo()
	await settle(t, game)
	t.check(view._enemies[0].scale.is_equal_approx(Vector3.ONE), "a beaten enemy is whole again")
	game.free()


func test_undoing_quickly_keeps_to_the_path(t) -> void:
	var game := await open(t, "S..#E\n##..#\nr....")
	for direction: Vector2i in [Vector2i.RIGHT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.DOWN]:
		await game.act(direction)
	var corner: Vector3 = game.view.to_world(Vector2i(2, 0))
	var furthest := 0.0
	for undone in 4:
		game.undo()
		for i in 3:
			var at: Vector3 = game.view._hero.position
			furthest = maxf(furthest, minf(absf(at.x - corner.x), absf(at.z - corner.z)))
			await t.process_frame
	while game.view.is_rewinding():
		var at: Vector3 = game.view._hero.position
		furthest = maxf(furthest, minf(absf(at.x - corner.x), absf(at.z - corner.z)))
		await t.process_frame
	t.check(furthest < 0.01, "back around the corner, not through the wall: %.2f off" % furthest)
	t.check(stands_on(game, Vector2i(0, 0)), "all the way to the start")
	game.free()


func test_a_move_cuts_other_animations_short(t) -> void:
	var game := await open(t)
	await game.act(Vector2i.RIGHT)
	game.undo()
	await game.act(Vector2i.DOWN)
	t.check(stands_on(game, Vector2i(0, 1)), "the undo")
	game.load_room(1)
	var start: Vector2i = game.session.state.hero
	t.check(game.view.is_entering(), "walks in")
	var way := free_way(game)
	await game.act(way)
	t.check(stands_on(game, start + way), "the walk down the stairs")
	game.free()


## Waits until the tutorial's cue has faded in.
func fade_in(t, game: Node) -> void:
	for i in 3000:
		if game.cues.shown > 0.9:
			return
		await t.process_frame


## Opens a numbered room the way the game does, tutorial included.
func open_room(t, number: int) -> Node:
	var game := await open(t)
	game.load_room(number)
	await settle(t, game)
	return game


func test_a_hand_shows_the_first_swipe(t) -> void:
	var game := await open_room(t, 1)
	await fade_in(t, game)
	var hands: Array = game.cues.hands()
	t.check(hands.size() == 1 and hands[0].get_parent() == game.view, "a hand in the room")
	var engraved: Array = game.view._dungeon.get_children().filter(func(part: Node) -> bool:
		return part is MeshInstance3D and part.mesh is PlaneMesh and part.mesh.size == Vector2(2, 1))
	t.check(engraved.size() == 1, "and words in the stone")
	game.act(Vector2i.UP)
	await settle(t, game)
	t.check(game.session.state.turn == 1, "the swipe is a move")
	for i in 30:
		await t.process_frame
	t.check(game.cues.hands().is_empty(), "then the hand is gone")
	t.check(is_instance_valid(engraved[0]) and engraved[0].is_visible_in_tree(), "but the words stay")
	await game.act(Vector2i.LEFT)
	t.check(game.session.state.turn == 2, "and nothing holds you up")
	game.free()


func test_the_hand_shows_a_tap_until_you_tap(t) -> void:
	var game := await open_room(t, 3)
	await game.act(Vector2i.UP)
	t.check(game.session.state.turn == 1, "you can move right away")
	t.check(game.cues.cue().point == Tutorial.Point.TAP, "and the hand still shows a tap")
	tap(t, game.view.hero_screen_position())
	await settle(t, game)
	t.check(game.session.state.turn == 2, "a tap waits")
	t.check(game.cues.cue().point == Tutorial.Point.NOTHING, "and the hand is gone")
	game.free()


func test_rooms_without_a_lesson_say_nothing(t) -> void:
	var game := await open_room(t, 7)
	t.check(not game.learned.visible and not game.view.engravings.is_empty(), "room 7 only has words in the stone")
	game.load_room(12)
	t.check(game.view.engravings.is_empty() and game.cues.cue().point == Tutorial.Point.NOTHING, "room 12 has none")
	game.load_room(1)
	game._open_builder()
	t.check(game.view.engravings.is_empty(), "nor has a room you build")
	game.free()


func test_only_the_new_ability_works_when_it_is_pointed_out(t) -> void:
	for number: int in Tutorial.LEARNED:
		var kind: HeroAction.Kind = Tutorial.LEARNED[number].kind
		var game := await open_room(t, number)
		var button: Button = game.cues.buttons[kind]
		var use: HeroAction
		for action in Solver.solve(game.session.state):
			use = action
			if action.kind == kind:
				break
			await game.perform(action)
		await fade_in(t, game)
		var before: RoomState = game.session.state
		tap(t, game.view.hero_screen_position())
		for direction in Rules.LOOK_ORDER:
			await game.act(direction)
		game.undo()
		press_key(t, KEY_Z)
		await settle(t, game)
		t.check(game.session.state == before, "room %d: no wait, move or undo" % number)
		t.check(game.cues.cue().point == Tutorial.Point.BUTTON and game.cues.is_at_button(), "the hand stays at the button")
		tap(t, center_of(button))
		t.check(game._aiming == kind and game.cues.cue().point != Tutorial.Point.BUTTON, "the button works")
		await game.perform(use)
		t.check(game.session.state != before, "and so does the ability")
		game.undo()
		await settle(t, game)
		t.check(game.session.state.key() == before.key(), "after that you can undo again")
		await game.act(Rules.WAIT)
		t.check(game.session.state.turn == before.turn + 1, "and do anything else")
		game.free()


func test_slows_down_only_while_nothing_happens(t) -> void:
	var game := await open(t)
	game._lively_until = 0
	t.check(game.wanted_fps() == game.IDLE_FPS, "fewer frames while the player thinks")
	mouse(t, NOWHERE, true)
	t.check(game.wanted_fps() == 0, "a finger on the screen brings back full speed at once")
	await t.process_frame
	game._lively_until = 0
	await t.process_frame
	t.check(game.wanted_fps() == 0, "which stays for as long as it is down")
	mouse(t, NOWHERE, false, true)
	game._lively_until = 0
	game.act(Vector2i.RIGHT)
	await t.process_frame
	t.check(game.view.busy and game.wanted_fps() == 0, "and a move is shown at full speed")
	await settle(t, game)
	t.check(game.wanted_fps() == 0, "with what comes just after it")
	game.free()


func test_make_noise_by_swiping(t) -> void:
	var game := await open(t, "S...E\n....U\n.R...\n\nnoise 1")
	t.check(game.noise_button.is_visible_in_tree() and not game.distract_button.visible, "it has its own button")
	tap(t, center_of(game.noise_button))
	tap(t, center_of(game.noise_button))
	drag(t, FROM, RIGHT)
	t.check(game.session.state.hero == Vector2i(1, 0) and game.session.state.noises == 1, "pressing it again cancels")
	game.undo()
	tap(t, center_of(game.noise_button))
	drag(t, FROM, DOWN)
	await settle(t, game)
	var state: RoomState = game.session.state
	t.check(state.hero == Vector2i(0, 0) and state.noises == 0, "used, not walked")
	t.check(game.noise_button.spent and game.view._enemies[1]._mark.text == "?", "the one close by will come to check")
	t.check(game.view._enemies[0]._mark.text == "!!!", "the other only looks")
	game.undo()
	t.check(game.session.state.noises == 1 and not game.noise_button.spent, "undo gives it back")
	game.free()


func test_a_noise_is_a_thrown_pebble(t) -> void:
	var game := await open(t, "S..#.\n..D.E\n.....\n\nnoise 1")
	var view: RoomView = game.view
	# Counted as they are added: they can come and go between two frames here.
	var seen := {}
	var count := func(node: Node) -> void:
		# A second ring gets a name of its own from the engine, so they are told by their shape.
		var name := "Wave" if node is MeshInstance3D and node.mesh is TorusMesh else String(node.name)
		seen[name] = seen.get(name, 0) + 1
	view._pieces.child_entered_tree.connect(count)
	await game.perform(HeroAction.noise(Vector2i.RIGHT))
	await settle(t, game)
	t.check(seen.get("Pebble") == 1, "one pebble")
	t.check(view.hero_facing == Vector2i.RIGHT and absf(angle_difference(view._hero.rotation.y, PI / 2)) < 0.01, "the rogue faces the way it threw")
	t.check(seen.get("Wave") == 2, "and the sound of it in two rings")
	await game.act(Vector2i.DOWN)
	await settle(t, game)
	t.check(seen.get("Pebble") == 1, "none for a step")
	view._pieces.child_entered_tree.disconnect(count)
	var left := view._pieces.get_children().filter(func(node: Node) -> bool:
		return node.name == "Pebble" or (node is MeshInstance3D and node.mesh is TorusMesh))
	t.check(left.is_empty(), "nothing is left lying around")
	game.free()


func test_a_lured_enemy_turns_to_all_sides(t) -> void:
	# Out of its sight, and in the line behind it.
	for case: Array in [[Vector2i.RIGHT, 4, "all the way round"], [Vector2i.ZERO, 3, "until it spots you"]]:
		var game := await open(t, "S....\n.....\n.....\n.....\n..U.E\n\nnoise 1")
		await game.perform(HeroAction.noise(Vector2i.DOWN))
		await settle(t, game)
		for move: Vector2i in [case[0], Vector2i.ZERO]:
			await game.act(move)
			await settle(t, game)
		var piece: PieceView = game.view._enemies[0]
		game.act(Vector2i.ZERO)
		t.check(game.session.state.looked.has(0), "it arrives and looks")
		var ways := {}
		while game.view.busy:
			for way in Rules.LOOK_ORDER:
				if absf(angle_difference(piece.rotation.y, atan2(way.x, way.y))) < 0.5:
					ways[way] = true
			await t.process_frame
		t.check(ways.size() >= 2 and (case[1] < 4 or ways.size() == 4), "%s: %s" % [case[2], ways.keys()])
		t.check(looks(piece, game.session.state.enemies[0].facing), "and ends up as the rules have it")
		game.free()


func test_a_boss_is_shown_as_you_come_in(t) -> void:
	var game := await open(t)
	var view: RoomView = game.view
	for number: int in Floors.BOSSES:
		game.load_room(number)
		var wide := view._camera.size
		t.check(view.is_introducing() and game.boss_intro.is_playing(), "boss %d is shown" % number)
		var boss: PieceView
		for enemy: EnemyState in game.session.state.enemies:
			if enemy.is_boss():
				boss = view._enemies[enemy.id]
		t.check(not boss.visible and not view._watched.visible, "it is not there yet, and nothing gives it away")
		var shadows := view._pieces.get_children().filter(func(node: Node) -> bool: return node.name == "Shadow")
		t.check(shadows.size() == 1, "but its shadow is")
		var skulls: BossSkulls = game.get_node("%BossIcon")
		t.check(skulls.is_held() and skulls.get_child(0).modulate.a == 0.0, "and neither are its skulls")
		t.check(skulls.z_index > game.boss_intro.z_index, "which are drawn over the dark bars")
		var popped := false
		var highest := 0.0
		var closest := view._camera.size
		var away := 0.0
		while view.is_introducing():
			await t.process_frame
			closest = minf(closest, view._camera.size)
			away = maxf(away, Vector2(view._camera.h_offset, view._camera.v_offset).length())
			if boss.visible:
				highest = maxf(highest, boss.position.y)
			popped = popped or (not skulls.is_held() and skulls.get_child(0).scale.x > 1.0 and boss.visible)
		t.check(popped and not skulls.is_held(), "its skulls pop up when it has landed")
		t.check(closest < view._camera.size * 0.7 and away > 0.3, "the camera goes to it")
		t.check(is_zero_approx(view._camera.h_offset) and is_zero_approx(view._camera.v_offset)
			and is_equal_approx(view._camera.size, wide), "and comes back")
		t.check(highest > 1.0 and boss.visible and is_zero_approx(boss.position.y), "it drops in from above")
		t.check(view._watched.visible, "and then looks around")
		t.check(game.session.state.turn == 0, "without a turn passing")
	# The first touch only ends the show.
	game.load_room(Floors.BOSSES[0])
	var wide := view._camera.size
	var hero: Vector2i = game.session.state.hero
	await game.act(free_way(game))
	t.check(not view.is_introducing() and game.session.state.turn == 0 and game.session.state.hero == hero,
		"a swipe ends it and does nothing else")
	t.check(is_zero_approx(view._camera.v_offset) and is_equal_approx(view._camera.size, wide), "with the camera back at once")
	var bull: PieceView = view._enemies[game.session.state.enemies[0].id]
	t.check(bull.visible and is_zero_approx(bull.position.y) and view._watched.visible, "and the boss in its place")
	var shown: BossSkulls = game.get_node("%BossIcon")
	t.check(not shown.is_held() and shown.get_child(0).modulate == Color.WHITE, "with its skulls")
	await settle(t, game)
	await game.act(free_way(game))
	t.check(game.session.state.turn == 1, "the next one moves")
	# Not again when you start over, and not in a room without a boss.
	game.retry()
	t.check(not view.is_introducing(), "not on a retry")
	game.load_room(3)
	t.check(not view.is_introducing() and not game.boss_intro.is_playing(), "not in room 3")
	game.free()


func test_you_see_the_plate_and_the_gate_move(t) -> void:
	var game := await open(t, "So.=E\n.....")
	var plate: Node3D = game.view._lids[Vector2i(1, 0)]
	var gate: Node3D = game.view._lids[Vector2i(3, 0)]
	t.check(plate.position.y > 0.0 and gate.position.y == 0.0, "the plate is up and the gate is closed")
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	t.check(is_equal_approx(plate.position.y, RoomView.PLATE_DOWN) and gate.position.y < -0.4, "both go down")
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	t.check(plate.position.y > RoomView.PLATE_DOWN and is_zero_approx(gate.position.y), "and come up again")
	game.undo()
	await settle(t, game)
	t.check(game.view._lids[Vector2i(3, 0)].position.y < -0.4, "undo opens it")
	game.start_room(RoomParser.parse("So=.E\n....."))
	await game.act(Vector2i.RIGHT)
	var marks := RoomView._marks(game.session.state)
	t.check(marks.has(Vector3i(2, 0, RoomView.Mark.WARNING)), "a skull on the gate next to you")
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	t.check(game.view._hero.position.y > 0.2, "the gate lifts you up")
	game.undo()
	await settle(t, game)
	t.check(is_zero_approx(game.view._hero.position.y), "and undo puts you down again")
	game.free()


const TO_THE_BLOCK: Array[Vector2i] = [Vector2i.LEFT, Vector2i.LEFT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT,
	Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]


## Room 33: lure both hunters, and on their way back each is in the other's way.
func test_two_that_block_each_other_squabble(t) -> void:
	var game: Node = await open(t, EXAMPLES["two_hunters_and_a_gate"])
	game.view.skip_intro()
	for move: Vector2i in TO_THE_BLOCK + ([Vector2i.RIGHT, Vector2i.UP] as Array[Vector2i]):
		await game.act(move)
	t.check(Rules.blocking_each_other(game.session.state).is_empty(), "not yet in each other's way")
	var pieces: Array = game.view._enemies.values()
	var fumes := [0]
	for piece: PieceView in pieces:
		piece.child_entered_tree.connect(func(node: Node) -> void:
			if node.name.begins_with("Anger"):
				fumes[0] += 1)
	var furthest := [0.0, 0.0]
	var watch := func() -> void:
		for i in 2:
			furthest[i] = maxf(furthest[i], (pieces[i] as PieceView)._body.position.z)
	t.process_frame.connect(watch)
	await game.act(Vector2i.ZERO)
	for i in 40:
		await t.process_frame
	# Two bumps take a while.
	for i in 300:
		if is_zero_approx((pieces[0] as PieceView)._body.position.z) and furthest[0] > 0.1:
			break
		await t.process_frame
	t.process_frame.disconnect(watch)
	t.check(Rules.blocking_each_other(game.session.state).size() == 1, "now they are")
	t.check(furthest[0] > 0.1 and furthest[1] > 0.1, "and each jumps at the other: %s" % [furthest])
	t.check(is_zero_approx((pieces[0] as PieceView)._body.position.z), "then they stand as before")
	t.check(fumes[0] == 2, "each with an anger mark over its head: %d" % fumes[0])
	var gone := func() -> bool:
		return pieces.all(func(piece: PieceView) -> bool: return piece.find_child("Anger*", false, false) == null)
	for i in 300:
		if gone.call():
			break
		await t.process_frame
	t.check(gone.call(), "which is gone again")
	game.free()


## One hunter steps off the plate and the other onto it in the same turn. The gate is
## open again at the end, but it got you in between, and it shows.
func test_a_gate_that_closes_and_opens_in_one_turn_stabs(t) -> void:
	var game: Node = await open(t, EXAMPLES["two_hunters_and_a_gate"])
	game.view.skip_intro()
	for move: Vector2i in TO_THE_BLOCK + ([Vector2i.UP] as Array[Vector2i]):
		await game.act(move)
	var state: RoomState = game.session.state
	var gate: Vector2i = state.gates.keys()[0]
	var lid: Node3D = game.view._lids[gate]
	var down := lid.position.y
	var highest := [down]
	var watch := func() -> void: highest[0] = maxf(highest[0], lid.position.y)
	t.process_frame.connect(watch)
	await game.act(Vector2i.UP)
	for i in 60:
		await t.process_frame
	t.process_frame.disconnect(watch)
	state = game.session.state
	t.check(state.status == RoomState.Status.DEAD and state.hero == gate and not Rules.is_closed(state, gate),
		"knocked out in a gate that is open again")
	t.check(highest[0] > down + DungeonArt.GATE_TOP * 0.8, "the spikes came up: %s" % [highest])
	t.check(is_equal_approx(lid.position.y, down), "and went down again")
	game.free()


func test_tile_under_a_point(t) -> void:
	var game := await open(t, "S..\n...\n.#.\n..E")
	for band: Vector2 in [Vector2.ZERO, Vector2(0.1, 0.5)]:
		game.view.fit(band)
		var wrong := ""
		for y in 4:
			for x in 3:
				var tile := Vector2i(x, y)
				if game.view.tile_at(game.view.tile_screen_position(tile)) != tile:
					wrong += str(tile)
		t.check(wrong == "", "every tile is found under its own middle, in %s: %s" % [band, wrong])
		t.check(game.view.tile_at(Vector2(2, 2)) == null, "and none next to the room")
	var high: float = game.get_viewport().get_visible_rect().size.y
	t.check(game.view.tile_screen_position(Vector2i(1, 0)).y > 0.1 * high
		and game.view.tile_screen_position(Vector2i(1, 3)).y < 0.5 * high, "the room is in its part of the screen")
	var low: float = game.view.tile_screen_position(Vector2i(1, 3)).y
	game.view.fit(Vector2.ZERO)
	t.check(low < game.view.tile_screen_position(Vector2i(1, 3)).y - 50, "and back where the game has it")
	game.free()


func test_hammer_square(t) -> void:
	var game := await start(t)
	var abilities: Control = game.heroes.get_node("%HeroAbilities")
	t.check(game.heroes.squares.size() == Heroes.playable().size() and not game.heroes.build_square.disabled,
		"the last square is no character")
	t.check(game.heroes.build_square.icon is ViewportTexture and game.heroes.build_square.text == "", "but a hammer")
	t.check(game.heroes.build_square.get_parent().get_child(-2) is HSeparator, "under a line")
	tap(t, center_of(game.heroes.build_square))
	await t.process_frame
	t.check(game.heroes.play_button.text == "Build" and game.get_node("%HeroName").text == "Builder", "it builds")
	t.check(not abilities.visible and not game.heroes.get_node("%StealthText").visible, "and has no abilities")
	t.check(not game.heroes.squares[0].button_pressed and game.heroes.build_square.button_pressed, "only it is chosen")
	game.heroes.set_anchors_preset(Control.PRESET_TOP_LEFT)
	game.heroes.size = Vector2(1080, 1920)
	await t.process_frame
	t.check(game.heroes.get_node("%HeroScreen").get_combined_minimum_size().y <= 1920, "fits on a short phone")
	tap(t, center_of(game.heroes.squares[0]))
	await t.process_frame
	t.check(game.heroes.play_button.text == "Play" and game.get_node("%HeroName").text == "Rogue", "a character plays")
	t.check(abilities.visible and game.heroes.get_node("%StealthText").visible, "and has them again")
	game.heroes.build_square.pressed.emit()
	game._open_heroes()
	t.check(game.heroes.play_button.text == "Play", "the screen opens on your character")
	game.free()


## The game in the builder with this room open, on a fresh device.
func build(t, text: String) -> Node:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BuiltRooms.path))
	var game := await start(t)
	tap(t, center_of(game.heroes.build_square))
	await t.process_frame
	tap(t, center_of(game.heroes.play_button))
	await t.process_frame
	BuiltRooms.save(game.builder.room_id, text)
	game.builder.open()
	await t.process_frame
	return game


func test_build_and_test(t) -> void:
	var before := Progress.room("rogue")
	var game := await build(t, "S.E\n\nnoise 1\n")
	t.check(not game.heroes.visible and game.builder.is_visible_in_tree() and not game.builder.is_testing(), "Build opens the builder")
	t.check(not game.get_node("%Screen").visible and game.session == null, "without the buttons of the game")
	game.builder.test_button.pressed.emit()
	await t.process_frame
	t.check(game.builder.is_testing() and game.get_node("%Screen").visible, "Test plays it")
	t.check(game._title.text == "My room 1" and game._title.visible and game.get_node("%Floor").text == "Your room", "under its own name")
	t.check(game.noise_button.visible and not game.shadow_button.visible, "with its abilities")
	t.check(game.view.band == Vector2.ZERO and not game.learned.visible, "as any room")
	t.check(game.builder.edit_button.is_visible_in_tree() and not game.builder.panel.is_visible_in_tree(), "only Edit is left of the builder")
	for button: Control in [game.undo_button, game.settings_button, game.noise_button]:
		t.check(not button.get_global_rect().intersects(game.builder.edit_button.get_global_rect()), "which covers no button")
	await game.act(Vector2i.RIGHT)
	t.check(game.builder.is_testing() and game.session.state.hero == Vector2i(1, 0), "a step is a step")
	# Returns after the win has been shown.
	await game.act(Vector2i.RIGHT)
	await t.process_frame
	t.check(not game.builder.is_testing() and game.builder.panel.is_visible_in_tree(), "then you are back in the builder")
	t.check(game.builder.draft.to_text() == "S.E\n\nnoise 1\n" and game.view._size == Vector2i(3, 1), "with the room as it was")
	t.check(not game.play_again_button.visible and not game.get_node("%Screen").visible, "and nothing about the rooms of the game")
	t.check(Progress.room("rogue") == before, "the rogue is still where it was")
	game.free()


func test_edit_leaves_test(t) -> void:
	var game := await build(t, "S..LE")
	game.builder.test_button.pressed.emit()
	await t.process_frame
	await game.act(Vector2i.RIGHT)
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	t.check(game.fallen.visible, "caught in your own room")
	game.builder.edit_button.pressed.emit()
	await t.process_frame
	t.check(not game.builder.is_testing() and game.builder.panel.is_visible_in_tree() and not game.fallen.visible, "Edit leads back")
	t.check(game.builder.draft.to_text() == "S..LE\n" and game.session == null, "to the room as it was")
	tap(t, game.view.tile_screen_position(Vector2i(1, 0)))
	t.check(game.builder.draft.symbol_at(Vector2i(1, 0)) == "#", "where you build on")
	game.free()


func test_rogue_after_testing(t) -> void:
	var game := await build(t, "S...E")
	game.builder.test_button.pressed.emit()
	await t.process_frame
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	game.settings_button.pressed.emit()
	game.hero_button.pressed.emit()
	t.check(game.heroes.visible and not game.builder.visible, "the main menu closes the builder")
	game.heroes.pick()
	await t.process_frame
	t.check(game._title.text == "Room %d" % Floors.number_on_floor(Progress.room("rogue")) and game.get_node("%Floor").text.begins_with("F"),
		"the rogue goes on in its own room, not in yours")
	t.check(not game.builder.visible and game.get_node("%Screen").visible and game.session.state.size != Vector2i(5, 1), "as always")
	game.free()


func test_back_from_the_builder(t) -> void:
	var game := await build(t, "S.E")
	game.builder.back_button.pressed.emit()
	await t.process_frame
	t.check(game.heroes.visible and not game.builder.visible, "Back leads to the start")
	game.heroes.pick()
	await t.process_frame
	t.check(game.get_node("%Screen").visible and game.session != null and game.view.band == Vector2.ZERO, "where you play on")
	game.free()


func test_a_large_room_of_your_own(t) -> void:
	var rows: Array[String] = []
	for y in 14:
		rows.append(".".repeat(10))
	rows[0] = ".........E"
	rows[13] = "S........."
	rows[6] = "...d..x.o="
	var game := await build(t, "\n".join(rows) + "\n")
	t.check(game.builder.draft.size == Vector2i(10, 14), "ten by fourteen")
	game.builder.test_button.pressed.emit()
	await t.process_frame
	await game.act(Vector2i.RIGHT)
	await game.act(Vector2i.UP)
	await settle(t, game)
	t.check(game.session.state.hero == Vector2i(1, 12) and game.view._size == Vector2i(10, 14), "plays like any room")
	var wide: float = game.get_viewport().get_visible_rect().size.x
	t.check(game.view.tile_screen_position(Vector2i(0, 7)).x > 0 and game.view.tile_screen_position(Vector2i(9, 7)).x < wide, "and fits on the screen")
	game.free()


func test_dividers_are_shown(t) -> void:
	var game := await open(t, "S...\n.o.E\n\ndivider 1 0 right wall\ndivider 2 0 down gate")
	var view: RoomView = game.view
	t.check(view._fences.size() == 2 and view._fence_gates.size() == 1, "a wall and a gate between the tiles")
	var wall: Node3D = view._fences[Vector3i(1, 0, 0)]
	var gate: Node3D = view._fences[Vector3i(2, 0, 1)]
	t.check(wall.position.is_equal_approx((view.to_world(Vector2i(1, 0)) + view.to_world(Vector2i(2, 0))) / 2), "right between them")
	t.check(is_equal_approx(gate.position.x, view.to_world(Vector2i(2, 0)).x) and gate.position.y >= 0.0, "the gate is up")
	t.check(not is_equal_approx(wall.rotation.y, gate.rotation.y), "each along its own edge")
	var stone: MeshInstance3D = view._dungeon.find_children("*", "MeshInstance3D", false, false)[0]
	t.check((wall as MeshInstance3D).material_override is ShaderMaterial
		and (wall as MeshInstance3D).material_override == stone.material_override, "the wall is of the room's stone")
	await game.act(Vector2i.RIGHT)
	await game.act(Vector2i.RIGHT)
	await settle(t, game)
	t.check(game.session.state.hero == Vector2i(1, 0), "the wall stops you")
	await game.act(Vector2i.DOWN)
	await settle(t, game)
	t.check(view._fences[Vector3i(2, 0, 1)].position.y < -0.3, "on the plate the gate sinks away")
	game.undo()
	await settle(t, game)
	t.check(view._fences[Vector3i(2, 0, 1)].position.y >= 0.0, "and undo brings it back up")
	t.check(view.edge_at((view.tile_screen_position(Vector2i(1, 0)) + view.tile_screen_position(Vector2i(2, 0))) / 2) == Vector3i(1, 0, 0)
		and view.edge_at((view.tile_screen_position(Vector2i(2, 0)) + view.tile_screen_position(Vector2i(2, 1))) / 2) == Vector3i(2, 0, 1),
		"a point between two tiles is on their edge")
	var left: Vector2 = view.tile_screen_position(Vector2i(0, 0))
	var next: Vector2 = view.tile_screen_position(Vector2i(1, 0))
	t.check(view.edge_at(left + (next - left) * 0.3) == Vector3i(0, 0, 0) and view.edge_at(left - (next - left) * 0.4) == null
		and view.edge_at(Vector2(2, 2)) == null, "the nearest one, but not the edge of the room")
	game.free()


## The stone works out its own light, so it has to know the light of the scene.
func test_the_stone_is_lit_as_the_rest(t) -> void:
	var game := await start(t)
	var sun: DirectionalLight3D = game.get_node("Sun")
	var sky: Environment = (game.get_node("Environment") as WorldEnvironment).environment
	t.check(sun.light_color.is_equal_approx(StoneLight.SUN) and is_equal_approx(sun.light_energy, StoneLight.SUN_ENERGY)
		and sun.rotation_degrees.is_equal_approx(StoneLight.SUN_TURN), "by the same sun")
	t.check(sky.ambient_light_color.is_equal_approx(StoneLight.AMBIENT)
		and is_equal_approx(sky.ambient_light_energy, StoneLight.AMBIENT_ENERGY), "and the same light from all around")
	game.free()


func test_the_next_room_is_built_ahead(t) -> void:
	var game := await start(t)
	game.load_room(5)
	var number := Floors.next(5)
	for i in 400:
		await t.process_frame
	t.check(game.view._coming._to_do.is_empty(), "while the player thinks")
	var ahead: DungeonArt = game.view._coming
	var plan: Array = game.view._coming_plan
	game.load_room(number)
	t.check(ahead != game.view._coming and game.view._dungeon_plan == plan, "and it is the room that comes")
	game.free()


func test_every_part_of_a_skull_feels_a_tap(t) -> void:
	var game := await open_room(t, 9)
	tap(t, center_of(game.settings_button))
	await t.process_frame
	await t.process_frame
	var stars := Stars.of(9)
	var ribbon: StarBanner = game.menu_stars
	for i in 4:
		var middle := ribbon.global_position + ribbon.middle_of(i)
		for off: Vector2 in [Vector2.ZERO, Vector2(0, 55), Vector2(0, -55), Vector2(-45, 0), Vector2(45, 0)]:
			game._tip_text.text = ""
			tap(t, middle + off)
			await t.process_frame
			t.check(game.session.turns() == 0 and game._tip_text.text == stars[i][2], "skull %d feels a tap %s from its middle" % [i, off])
	game.free()


func test_the_goals_you_miss_stand_under_the_title(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	# One with two goals.
	var game := await open_room(t, 9)
	var goals := Stars.of(9).slice(2)
	var names := func() -> Array: return game.goals_row.get_children().map(func(goal: Button) -> String: return goal.text)
	t.check(goals.size() == 2 and names.call() == goals.map(func(star: Array) -> String: return star[1]), "both at first: %s" % [names.call()])
	t.check(game.goals_row.get_index() < game.turn_counter.get_index(), "above the turns")
	tap(t, center_of(game.goals_row.get_child(1)))
	await t.process_frame
	t.check(game.tip.is_visible_in_tree() and game._tip_text.text == goals[1][2] and game.session.turns() == 0, "a tap tells how to get it")
	mouse(t, FROM, true)
	t.check(not game.tip.visible, "until you go on")
	game._pressing = false
	Progress.add_stars("rogue", 9, Stars.FINISH)
	game.load_room(9)
	t.check(names.call() == [goals[0][1], goals[1][1]], "no turns next to two goals: %s" % [names.call()])
	Progress.add_stars("rogue", 9, goals[0][0])
	game.retry()
	var turns := "%s turns" % BestTurns.tell(game.session.start())
	t.check(names.call() == [turns, goals[1][1]], "but next to one, once you got out: %s" % [names.call()])
	Progress.add_stars("rogue", 9, Stars.SHORTEST)
	game.retry()
	t.check(names.call() == [goals[1][1]], "what you have is gone")
	Progress.add_stars("rogue", 9, goals[1][0])
	game.retry()
	t.check(not game.goals_row.visible, "and with all of them there is no line")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	game.free()


func test_stars_on_screen(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	var game := await open_room(t, 16)
	# Stars are kept per room number, so this needs a room of the game. Any with one goal will do.
	var fewest := BestTurns.tell(game.session.start())
	tap(t, center_of(game.settings_button))
	await t.process_frame
	t.check(game.menu_stars._texts.size() == 3 and game.menu_stars.is_visible_in_tree(), "the menu shows the three stars of the room")
	t.check(game.menu_stars.get_global_rect().end.y < game.get_node("%CloseMenu").global_position.y, "above its buttons")
	t.check(game.menu_stars._texts[1].text == "? turns", "but not yet in how few turns it can be done")
	tap(t, center_of(game.menu_stars._texts[1]) + Vector2(0, 90))
	await t.process_frame
	t.check(game.menu.visible, "a tap on a skull leaves the menu open")
	t.check(game.tip.visible and game._tip_text.text == "Solve the room to reveal the fewest turns.", "and tells how to get to know the turns")
	tap(t, center_of(game.menu_stars.taps[2]))
	await t.process_frame
	t.check(game._tip_text.text == Stars.HOW[Stars.GOALS[16][0]], "each skull tells how to get it")
	game.menu.hide()
	var way := Solver.solve(game.session.state)
	for action in way:
		if action == way[-1]:
			game.perform(action)
		else:
			await game.perform(action)
	for i in 600:
		if game.result.visible:
			break
		await t.process_frame
	t.check(game.result.visible and Progress.stars("rogue").get(16, 0) & 3 == 3, "being out gives stars and shows them")
	t.check(game.result_stars._texts[1].text == fewest + " turns", "and now in how few turns it can be done")
	tap(t, NOWHERE)
	for i in 5:
		await t.process_frame
	t.check(not game.result.visible and game.floor_map.visible, "a tap goes on to the map at once")
	game.load_room(16)
	await t.process_frame
	tap(t, center_of(game.settings_button))
	await t.process_frame
	t.check(game.menu_stars._texts[1].text == fewest + " turns", "the menu tells it too from then on")
	tap(t, center_of(game.menu_stars.taps[1]))
	await t.process_frame
	t.check(game._tip_text.text == "Solve the room in %s turns." % fewest, "and so does a tap on that skull")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_a_shut_boss_opens_the_map(t) -> void:
	Progress.wipe("rogue")
	for number: int in Floors.rooms(1).slice(0, -1):
		if not Floors.SIDE.has(number):
			Progress.add_stars("rogue", number, Stars.FINISH)
	var game := await open(t, "S.E")
	game._room_number = 28
	await game.act(Vector2i.RIGHT)
	await finish(t, game)
	var map: FloorMap = game.floor_map
	t.check(map.visible and map.number == 1 and map.tiles[101].disabled, "the boss is shut, so the map opens")
	t.check(not map.tiles[26].disabled and not map.tiles[27].disabled, "with the side rooms open")
	await t.process_frame
	t.check(not map.close_button.is_visible_in_tree(), "without a way back, for the room is over")
	tap(t, center_of(map.quit_button))
	await t.process_frame
	t.check(game.heroes.is_visible_in_tree() and not map.visible, "but you can quit to the main menu")
	game.heroes.hide()
	game._open_map(1)
	await t.process_frame
	tap(t, center_of(map.tiles[28]))
	await t.process_frame
	t.check(game._title.text == "Room 8" and game.session.state.status == RoomState.Status.PLAYING, "but you can play it again")
	Progress.add_stars("rogue", 27, Stars.FINISH)
	game._open_map(1)
	t.check(not map.tiles[101].disabled, "one more star opens the boss")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_a_boss_tells_how_many_stars_it_wants(t) -> void:
	Progress.wipe("rogue")
	Floors.BOSS_STARS = {101: 12}
	for number: int in Floors.rooms(1):
		if number != 27:
			Progress.add_stars("rogue", number, Stars.FINISH)
	var before := Progress.stars("rogue")
	Progress.add_stars("rogue", 27, Stars.FINISH)
	var game := await start(t)
	game.load_room(27)
	game._open_map_after(before)
	var map: FloorMap = game.floor_map
	await t.create_timer(0.6).timeout
	t.check(map.tiles[101].disabled and map._under[101].get_child(0).text == "12", "the number is under the shut boss")
	t.check(map.visible and not map.play_button.visible, "with no new room left the map points at none")
	before = Progress.stars("rogue")
	Progress.add_stars("rogue", 27, Stars.possible(27))
	Progress.add_stars("rogue", 3, Stars.possible(3))
	Progress.add_stars("rogue", 4, Stars.possible(4))
	game._open_map_after(before)
	await rolled(t, game)
	t.check(not map.tiles[101].disabled and map.play_button.visible, "stars from rooms you had finished open it")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_unlock_all_and_wipe_progress(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	Progress.add_stars("rogue", 1, Stars.FINISH)
	var game := await open_room(t, 2)
	game._open_heroes()
	await t.process_frame
	tap(t, center_of(game.heroes.unlock_button))
	await t.process_frame
	game._show_progress()
	t.check(Progress.all_open() and not game.floor_map.tiles[103].disabled, "Unlock all opens every room")
	t.check(game.heroes.unlock_button.disabled, "once")
	tap(t, center_of(game.heroes.wipe_button))
	await t.process_frame
	game._show_progress()
	t.check(Progress.stars("rogue").is_empty() and game.floor_map.tiles[2].disabled, "Wipe progress shuts them again and takes the stars")
	t.check(game.heroes.visible and game._room_number == 1, "and Play starts in the first room")
	t.check(game.heroes.wipe_button.disabled, "there is nothing left to wipe")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_the_rogue_keeps_facing_the_way_it_came_in(t) -> void:
	var game := await open_room(t, 1)
	var view: RoomView = game.view
	var way := -DungeonArt.entrance_side(game.session.state)
	t.check(way != Vector2i.ZERO and view.hero_facing == way, "into the room")
	for i in 90:
		await t.process_frame
	t.check(absf(angle_difference(view._hero.rotation.y, atan2(way.x, way.y))) < 0.01, "also when it stands still")
	await game.act(Vector2i.UP)
	game.retry_button.pressed.emit()
	await t.process_frame
	t.check(view.hero_facing == way, "and after a reset")
	game.free()


## Waits until this part of the screen is there, or ten seconds.
func until_shown(t, part: Control) -> void:
	for i in 600:
		if part.visible:
			return
		await t.process_frame


## Steps right into the exit and goes on to the map.
func finish(t, game: Node) -> void:
	game.act(Vector2i.RIGHT)
	await until_shown(t, game.result)
	game.continue_button.pressed.emit()
	await until_shown(t, game.floor_map)


func test_reset_or_continue_after_a_room(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	var game := await open_room(t, 16)
	var way := Solver.solve(game.session.state)
	for go_on: bool in [false, true]:
		for action in way.slice(0, -1):
			await game.perform(action)
		game.perform(way[-1])
		await until_shown(t, game.result)
		await t.process_frame
		await t.process_frame
		var again: Rect2 = game.again_button.get_global_rect()
		var further: Rect2 = game.continue_button.get_global_rect()
		t.check(is_equal_approx(again.position.y, further.position.y) and again.end.x < further.position.x, "Restart and Continue in one row")
		t.check(again.position.y > game.result_stars.get_global_rect().end.y, "under the skulls")
		for i in 200:
			await t.process_frame
		t.check(game.result.visible, "they wait for you")
		var goals := Stars.of(16, BestTurns.tell(game.session.start()))
		for i in goals.size():
			game._tip_text.text = ""
			tap(t, game.result_stars.global_position + game.result_stars.middle_of(i))
			await t.process_frame
			t.check(game.result.visible and game.tip.is_visible_in_tree() and game._tip_text.text == goals[i][2],
				"a tap on skull %d tells how to get it and does not go on" % i)
		tap(t, center_of(game.continue_button if go_on else game.again_button))
		for i in 5:
			await t.process_frame
		t.check(not game.result.visible and game.floor_map.visible == go_on, "Continue goes to the map, Restart does not")
		t.check(not game.tip.is_visible_in_tree(), "and what a skull told goes with the screen")
		if not go_on:
			t.check(game.session.state.status == RoomState.Status.PLAYING and game.session.turns() == 0, "Restart starts the room again")
			t.check(Progress.stars("rogue").get(16, 0) & 3 == 3, "and you keep what you earned")
	t.check(not game._stars_before.has(16), "the map still knows what was new")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


## The skulls of a finished room once showed through the map.
func test_no_ribbon_over_another_screen(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	var game := await open_room(t, 16)
	var way := Solver.solve(game.session.state)
	for action in way.slice(0, -1):
		await game.perform(action)
	game.perform(way[-1])
	await t.process_frame
	t.check(game.session.state.status == RoomState.Status.WON and game.settings_button.disabled, "no menu while the rogue walks out")
	for i in 600:
		if game.floor_map.visible:
			break
		tap(t, NOWHERE)
		await t.process_frame
	t.check(game.floor_map.visible and not game.result.visible and not game.menu.visible, "the map comes alone")
	await t.process_frame
	tap(t, center_of(game.floor_map.tiles[16]))
	await t.process_frame
	t.check(not game.settings_button.disabled, "in a room the menu is there again")
	var top := func(screen: CanvasItem) -> int: return screen.z_index
	for under: Control in [game.menu, game.result]:
		t.check(top.call(under) + 1 < top.call(game.floor_map) and top.call(under) + 1 < top.call(game.heroes), "a ribbon stays under the map and the start screen")
	t.check(game.fps_counter.is_visible_in_tree() and game.fps_counter.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the frame counter is there and in nobody's way")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_a_tap_next_to_the_menu_closes_it(t) -> void:
	var game := await open_room(t, 16)
	tap(t, center_of(game.settings_button))
	await t.process_frame
	await t.process_frame
	tap(t, center_of(game.menu_stars) + Vector2(80, 0))
	await t.process_frame
	t.check(game.menu.visible, "not a tap on the ribbon")
	tap(t, NOWHERE)
	await t.process_frame
	t.check(not game.menu.visible and game.session.turns() == 0, "a tap outside it only closes it")
	game.free()


func test_holding_an_ability_explains_it(t) -> void:
	var game := await open_room(t, 13)
	await t.process_frame
	for usable: bool in [true, false]:
		game.shadow_button.disabled = not usable
		var at := center_of(game.shadow_button)
		mouse(t, at)
		mouse(t, at, true)
		await t.create_timer(AbilityButton.HOLD_TIME + 0.1).timeout
		t.check(game.learned.visible and game.get_node("%LearnedName").text == "Shadow step", "a long press explains it, usable or not")
		t.check(game.shadow_button.disabled != usable, "and leaves the button as it was")
		mouse(t, at, false)
		await t.process_frame
		t.check(game.learned.visible and game._aiming == HeroAction.Kind.MOVE, "lifting the finger does not use it")
		tap(t, Vector2(300, 200))
		await t.process_frame
		t.check(not game.learned.visible and game.session.turns() == 0, "a tap next to it closes it")
	game.shadow_button.disabled = false
	tap(t, center_of(game.shadow_button))
	await t.create_timer(AbilityButton.HOLD_TIME + 0.1).timeout
	t.check(game._aiming == HeroAction.Kind.SHADOW_STEP and not game.learned.visible, "a short tap still aims")
	game.free()


## It does not slide onto them sideways.
func test_an_enemy_faces_the_spikes_it_walks_onto(t) -> void:
	var game := await open(t, EXAMPLES["guard_onto_spikes"])
	for action in Solver.solve(game.session.state):
		var before := {}
		for enemy: EnemyState in game.session.state.enemies:
			before[enemy.id] = enemy.pos
		var pieces: Dictionary = game.view._enemies.duplicate()
		game.perform(action)
		var beaten: Dictionary = game.session.state.beaten
		if beaten.is_empty():
			await settle(t, game)
			continue
		var id: int = beaten.keys()[0]
		var piece: PieceView = pieces[id]
		var way := Vector2(beaten[id] - before[id])
		t.check(way == Vector2.LEFT, "the guard steps left onto the spikes")
		while piece.position.distance_to(game.view.to_world(beaten[id])) > 0.01:
			await t.process_frame
		t.check(Vector2(piece.basis.z.x, piece.basis.z.z).dot(way) > 0.8, "and faces that way as it lands")
		break
	game.free()


## Without these texts the game may not be passed on.
func test_the_licences(t) -> void:
	var game := await start(t)
	await t.process_frame
	tap(t, center_of(game.heroes.licences_button))
	await t.process_frame
	var licences: Licences = game.licences
	t.check(licences.is_visible_in_tree() and licences.short.visible and not licences.scroll.visible, "the start screen leads to a short list")
	var needed := {
		Licences.GODOT: ["Godot Engine contributors", "Permission is hereby granted, free of charge, to any person obtaining a copy of this software", "FreeType", "License: Zlib"],
		Licences.CINZEL: ["Copyright 2020 The Cinzel Project Authors", "SIL OPEN FONT LICENSE"],
		Licences.ALEGREYA: ["Copyright 2011 The Alegreya Project Authors", "SIL OPEN FONT LICENSE"],
		Licences.ANDROID: ["JetBrains", "Apache License"],
	}
	for part: String in licences.buttons:
		tap(t, center_of(licences.buttons[part]))
		while licences.is_processing():
			await t.process_frame
		var all := "\n".join(licences._texts.get_children().map(func(label: Label) -> String: return label.text))
		for text: String in needed[part]:
			t.check(licences.scroll.visible and text in all, "%s opens: %s" % [part, text.left(40)])
		var from := center_of(licences.scroll)
		drag(t, from, from - Vector2(0, 300))
		t.check(part != Licences.GODOT or licences.scroll.scroll_vertical >= 250, "a finger on the text drags it along: %d" % licences.scroll.scroll_vertical)
		tap(t, center_of(licences.close_button))
		await t.process_frame
		t.check(licences.visible and licences.short.visible, "and back to the list")
	var preset := ConfigFile.new()
	preset.load("res://export_presets.cfg")
	for font: String in Licences.FONTS:
		var file := Licences.FONTS[font].trim_prefix("res://")
		t.check(file in (preset.get_value("preset.0", "include_filter") as String).split(","), "that of %s is also in the game on a phone" % font)
	press_key(t, KEY_SPACE)
	t.check(game.session == null, "no key starts a room behind them")
	tap(t, center_of(licences.close_button))
	await t.process_frame
	t.check(not licences.visible and game.heroes.visible, "and back")
	game.free()


## What you see of the crust has to be what the rules say, after a move and after undo.
func test_the_crust_on_screen(t) -> void:
	var game := await open(t, "SCcE\n....")
	var view: RoomView = game.view
	var states: Array[RoomState] = [game.session.state]
	view.show_room(states[0])
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.RIGHT, Vector2i.DOWN]:
		states.append(Rules.perform(states[-1], HeroAction.move(way)))
		view.animate_to(states[-1])
		while view.busy:
			await t.process_frame
	var lies := func(tile: Vector2i) -> Array:
		return [CrustArt.LOOSE, CrustArt.BROKEN, CrustArt.SUNK, CrustArt.FIRST_UNDER, CrustArt.LAST_UNDER].map(func(part: String) -> float: return view._crust[tile].get(part))
	t.check(lies.call(Vector2i(1, 0)) == [1.0, 1.0, 1.0, 0.0, 0.0], "it breaks once you are off it")
	for part: String in [CrustArt.FIRST_HEAVE, CrustArt.LAST_HEAVE]:
		t.check(view._crust[Vector2i(1, 0)].get(part) == 0.0, "and its pieces come to rest")
	t.check(lies.call(Vector2i(2, 0)) == [1.0, 1.0, 1.0, 1.0, 1.0], "broken crust goes under")
	view.rewind(states[2], Vector2i.RIGHT)
	while view.is_rewinding():
		await t.process_frame
	t.check(lies.call(Vector2i(2, 0)) == [1.0, 1.0, 1.0, 0.0, 0.0], "undo brings it back up")
	game.free()


## All of the hero but the dagger, which is at their side.
func test_the_hero_fits_through_the_cave_mouth(t) -> void:
	var game := await open(t, "SE")
	var hero: Node3D = game.view._hero
	var mouth := PackedVector2Array(CaveRock.MOUTH)
	var outside := 0
	var in_teeth := 0
	var highest := 0.0
	for part: MeshInstance3D in hero.find_children("*", "MeshInstance3D", true, false):
		var place := hero.global_transform.affine_inverse() * part.global_transform
		if not part.is_visible_in_tree() or (place * part.get_aabb()).end.x > 0.5:
			continue
		for corner in part.mesh.get_faces():
			var at := place * corner
			highest = maxf(highest, at.y)
			# The hood ends in a point that hangs behind them, and is in the dark by the time it gets there.
			if at.y < 0.02 or at.z < -0.35:
				continue
			outside += int(not Geometry2D.is_point_in_polygon(Vector2(at.x, at.y), mouth))
			for tooth in CaveRock.TEETH:
				in_teeth += int(at.y > tooth.y and at.x * signf(tooth.x) > absf(tooth.x))
	t.check(highest > 0.9, "the head is among it: %.2f" % highest)
	t.check(outside == 0 and in_teeth == 0, "%d points in the rock, %d in a stalactite" % [outside, in_teeth])
	game.free()


func test_what_counts_as_a_failed_try(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	var game := await open_room(t, 9)
	game.start_room(RoomParser.parse("S..LE\n....."))
	var tries := func() -> int: return Progress.tries("rogue", 9)
	game.retry()
	t.check(tries.call() == 0, "a reset without a move is none")
	await game.act(Vector2i.RIGHT)
	game.undo()
	game.undo()
	game.retry()
	t.check(tries.call() == 1, "undoing everything is one")
	await game.act(Vector2i.RIGHT)
	game.retry()
	t.check(tries.call() == 2, "a reset is one")
	await game.act(Vector2i.RIGHT)
	game.act(Vector2i.RIGHT)
	t.check(tries.call() == 3 and game.session.state.status == RoomState.Status.DEAD, "being caught is one, at once")
	await t.process_frame
	game.undo()
	game.undo()
	t.check(tries.call() == 3, "and going back to the start after that is no other")
	await settle(t, game)
	game.start_room(RoomParser.parse("SE"))
	game.act(Vector2i.RIGHT)
	game.retry()
	t.check(tries.call() == 3, "getting out is none")
	game.play_built(RoomParser.parse("S..LE"), "Mine")
	await game.act(Vector2i.RIGHT)
	game.retry()
	game.menu.show()
	t.check(Progress.tries("rogue", 0) == 0 and not game.hint_button.visible, "a room from the builder has no hint")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_a_hint_opens_after_failed_tries(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	for i in Hints.TRIES - 2:
		Progress.add_try("rogue", 9)
	var game := await open_room(t, 9)
	game.start_room(RoomParser.parse("S..LE"))
	game.menu.show()
	t.check(game.hint_button.disabled and game.hint_button.text == "Hint after 2 more tries", "the menu tells what it takes")
	game.menu.hide()
	for last: bool in [false, true]:
		await game.act(Vector2i.RIGHT)
		await game.act(Vector2i.RIGHT)
		await t.process_frame
		t.check(game.fallen.visible and game.fallen_hint.visible == last, "being caught shows the hint only once it is open")
		if not last:
			game.menu.show()
			t.check(game.hint_button.text == "Hint after 1 more try", "one more")
			game.retry()
	tap(t, center_of(game.fallen_hint))
	await t.process_frame
	var text: Label = game.get_node("%LearnedText")
	t.check(game.learned.visible and text.text == Hints.TEXT[9], "a tap shows it")
	press_key(t, KEY_SPACE)
	t.check(not game.learned.visible and game.fallen.visible, "and closing it goes back")
	game.retry()
	tap(t, center_of(game.settings_button))
	await t.process_frame
	t.check(not game.hint_button.disabled and game.hint_button.text == "Hint", "the menu has it too")
	tap(t, center_of(game.hint_button))
	await t.process_frame
	t.check(game.learned.visible and not game.get_node("%LearnedIcon").visible, "without the picture of an ability")
	tap(t, center_of(game.get_node("%CloseLearned")))
	game.menu.hide()
	game._explain("noise")
	t.check(game.get_node("%LearnedIcon").visible and game.get_node("%LearnedName").visible, "which an ability still has")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_a_hint_for_a_star_you_lack(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	Progress.add_stars("rogue", 9, Stars.FINISH)
	var goal := Stars.bit(9, 0)
	for i in Hints.TRIES - 1:
		Progress.add_try("rogue", 9, goal)
	var game := await open_room(t, 9)
	# Nobody dies in this one, so it does not meet the goal.
	game.start_room(RoomParser.parse("SE\nL."))
	game.menu.show()
	t.check(game.hint_button.text == "Hint after 1 more try", "shut at first")
	game.menu.hide()
	game.act(Vector2i.RIGHT)
	await until_shown(t, game.result)
	t.check(Hints.left("rogue", 9, goal) == 0, "getting out without the goal is a failed try at it")
	game.retry()
	game.menu.show()
	t.check(not game.hint_button.disabled, "which opens its hint")
	game._show_hint()
	var name: Label = game.get_node("%LearnedName")
	t.check(name.visible and name.text == Stars.NAMES[Stars.GOALS[9][0]] and game.get_node("%LearnedText").text == Hints.GOALS[9][Stars.GOALS[9][0]], "that says what it is for")
	Progress.add_stars("rogue", 9, Stars.possible(9) & ~Stars.SHORTEST)
	game._show_hint()
	t.check(game.get_node("%LearnedText").text == "Take the short cut.\n\nGetting out: Look behind you.", "the one for the fewest turns comes with the one for getting out")
	Hints.SHORTEST = {}
	game._show_hint()
	t.check(game.get_node("%LearnedText").text == Hints.TEXT[9], "but only once if they share it")
	Progress.add_stars("rogue", 9, Stars.possible(9))
	game.menu.hide()
	game.menu.show()
	t.check(not game.hint_button.visible, "with every star there is no hint left")
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
