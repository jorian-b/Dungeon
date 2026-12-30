extends RefCounted
## The back button of a phone.

const Main := preload("res://tests/test_main.gd")

var m := Main.new()


func back(t, game: Node) -> void:
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await t.process_frame


func test_in_a_room_it_opens_and_closes_the_menu(t) -> void:
	var game := await m.open(t)
	await back(t, game)
	t.check(game.menu.visible, "the menu opens")
	game.learned.show()
	await back(t, game)
	t.check(not game.learned.visible and game.menu.visible, "only what lies on top closes")
	await back(t, game)
	t.check(not game.menu.visible, "then the menu")
	t.check(game.session.state.turn == 0, "and nothing was done in the room")
	game.free()


func test_escape_does_the_same(t) -> void:
	var game := await m.open(t)
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.pressed = true
	for open: bool in [true, false]:
		t.root.push_input(key)
		await t.process_frame
		t.check(game.menu.visible == open, "the menu: %s" % open)
	game.free()


func test_it_lets_go_of_an_ability_first(t) -> void:
	var game := await m.open(t, "S..R.E\n......\n\nshadow_step 1")
	game.toggle_aim(HeroAction.Kind.SHADOW_STEP)
	t.check(game._aiming == HeroAction.Kind.SHADOW_STEP, "aimed")
	await back(t, game)
	t.check(game._aiming == HeroAction.Kind.MOVE and not game.menu.visible, "let go, and no menu yet")
	game.free()


func test_when_caught_it_undoes(t) -> void:
	var game := await m.open_caught(t)
	t.check(game.fallen.visible, "caught")
	await back(t, game)
	t.check(not game.fallen.visible and game.session.state.status == RoomState.Status.PLAYING, "a turn back")
	game.free()


func test_the_map_goes_back_to_the_room_or_to_the_start(t) -> void:
	var game := await m.open(t)
	game.menu.show()
	game.map_button.pressed.emit()
	await back(t, game)
	t.check(not game.floor_map.visible and not game.heroes.visible, "back in the room")
	game.map_button.pressed.emit()
	# As after a room that is done.
	game.floor_map.close_button.hide()
	await back(t, game)
	t.check(not game.floor_map.visible and game.heroes.visible, "the start screen")
	game.free()


func test_after_a_room_it_goes_on(t) -> void:
	var game := await m.start(t)
	game.heroes.hide()
	game.load_room(1)
	game.start_room(RoomParser.parse("SE"))
	game.act(Vector2i.RIGHT)
	var until := Time.get_ticks_msec() + 5000
	while not game.result.visible and Time.get_ticks_msec() < until:
		await t.process_frame
	t.check(game.result.visible, "the skulls")
	await back(t, game)
	await t.process_frame
	t.check(not game.result.visible and game.floor_map.visible, "on to the map")
	game.free()


func test_only_the_start_screen_leaves_the_game(t) -> void:
	var game := await m.start(t)
	var left := [0]
	game.leave_game = func() -> void: left[0] += 1
	game.licences.open()
	game.licences.read(Licences.CINZEL)
	await back(t, game)
	t.check(game.licences.visible and game.licences.short.visible, "from a licence to the list")
	await back(t, game)
	t.check(not game.licences.visible and left[0] == 0, "from the list to the start screen")
	await back(t, game)
	t.check(left[0] == 1, "and out")
	game.free()


func test_in_the_builder(t) -> void:
	var game := await m.start(t)
	game.heroes.build.emit()
	game.heroes.hide()
	await t.process_frame
	var builder: Builder = game.builder
	await back(t, game)
	t.check(builder.visible and builder.settings.visible, "the settings open")
	await back(t, game)
	t.check(not builder.settings.visible, "and close")
	builder.floors_button.pressed.emit()
	builder.list.show()
	for shut: bool in [false, true]:
		await back(t, game)
		t.check(builder.list.visible != shut, "from the rooms of the floors to yours, and then out: %s" % shut)
	for over: Control in [builder.picker, builder.start_options]:
		over.show()
		await back(t, game)
		t.check(not over.visible and builder.visible, "what lies over it closes")
	game.free()


func test_from_trying_a_room_out_to_building_it(t) -> void:
	var game := await m.start(t)
	game.heroes.build.emit()
	game.heroes.hide()
	await t.process_frame
	game.builder.test_button.pressed.emit()
	await t.process_frame
	t.check(game.builder.is_testing(), "trying it out")
	await back(t, game)
	t.check(game.builder.visible and not game.builder.is_testing(), "building again")
	game.free()
