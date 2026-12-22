extends RefCounted
## Plays the real scene with simulated mouse input (touches arrive as mouse events too).


func open(t) -> Node:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	t.root.add_child(game)
	await t.process_frame
	return game


func settle(t, game: Node) -> void:
	await t.process_frame
	while game.view.busy:
		await t.process_frame


func drag(t, from: Vector2, to: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = from if pressed else to
		event.global_position = event.position
		t.root.push_input(event, true)


func center_of(button: Control) -> Vector2:
	return button.get_global_rect().get_center()


func test_swipe_moves_hero(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("S...E"))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	t.check(game.session.state.hero == Vector2i(1, 0), "moved right")
	await settle(t, game)
	game.free()


func test_swipe_while_moving_is_ignored(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("S...E"))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	t.check(game.session.state.hero == Vector2i(1, 0), "second swipe ignored")
	await settle(t, game)
	drag(t, Vector2(300, 500), Vector2(450, 510))
	t.check(game.session.state.hero == Vector2i(2, 0), "works again afterwards")
	await settle(t, game)
	game.free()


func test_tap_waits_only_on_hero(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("S...E"))
	await t.process_frame
	var hero: Vector2 = game.view.hero_screen_position()
	drag(t, hero + Vector2(400, 0), hero + Vector2(405, 3))
	t.check(game.session.state.turn == 0, "tap elsewhere does nothing")
	drag(t, hero, hero + Vector2(8, 5))
	t.check(game.session.state.turn == 1, "tap on the hero waits")
	await settle(t, game)
	game.free()


func test_buttons_never_move(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("S...E"))
	await t.process_frame
	drag(t, Vector2(300, 500), Vector2(450, 510))
	await settle(t, game)
	drag(t, center_of(game.undo_button), center_of(game.undo_button) + Vector2(5, 0))
	t.check(game.session.state.hero == Vector2i(0, 0), "undo goes back")
	t.check(game.session.state.turn == 0, "without using a turn")
	drag(t, center_of(game.undo_button), center_of(game.undo_button) + Vector2(80, 0))
	t.check(game.session.state.turn == 0, "a swipe that starts on a button does nothing")
	game.free()


func test_retry_after_being_caught(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("S.LE"))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	await settle(t, game)
	t.check(game.big_retry_button.is_visible_in_tree(), "retry is offered")
	await t.process_frame
	drag(t, center_of(game.big_retry_button), center_of(game.big_retry_button))
	t.check(game.session.state.hero == Vector2i(0, 0), "back to the start")
	t.check(game.session.state.status == RoomState.Status.PLAYING, "playing again")
	t.check(not game.big_retry_button.is_visible_in_tree(), "retry is gone")
	game.free()


func test_cancelled_touch_does_nothing(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("S...E"))
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.canceled = not pressed
		event.position = Vector2(300, 500) if pressed else Vector2(450, 510)
		t.root.push_input(event, true)
	t.check(game.session.state.turn == 0, "no turn used")
	await settle(t, game)
	game.free()


func test_lured_enemy_reaches_the_spikes(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("Sx<E"))
	var piece: Node3D = game.view._enemies[0]
	var spikes: Vector3 = game.view._to_world(Vector2i(1, 0))
	game.act(Rules.WAIT)
	await settle(t, game)
	t.check(piece.position.is_equal_approx(spikes), "beaten on the spikes, not before them")
	game.free()


func test_android_back_does_not_quit(t) -> void:
	t.check(not ProjectSettings.get_setting("application/config/quit_on_go_back"), "keeps playing")
