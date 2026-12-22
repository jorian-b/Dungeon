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


## Also waits for the remembered input to play.
func settle_all(t, game: Node) -> void:
	for i in 3:
		await settle(t, game)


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


func test_swipe_while_moving_is_played_next(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("S...E"))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	t.check(game.session.state.hero == Vector2i(1, 0), "not before the first move is done")
	await settle_all(t, game)
	t.check(game.session.state.hero == Vector2i(2, 0), "played afterwards")
	game.free()


func test_a_waiting_move_cuts_the_current_one_short(t) -> void:
	var game := await open(t)
	var times: Array[int] = []
	for swipes in [1, 2]:
		game.start_room(RoomParser.parse("S...E"))
		# Loading makes the first frames long, which would shorten the first move.
		for i in 5:
			await t.process_frame
		var start := Time.get_ticks_msec()
		for i in swipes:
			drag(t, Vector2(300, 500), Vector2(450, 510))
		while game.view.busy and game.session.state.turn == 1:
			await t.process_frame
		times.append(Time.get_ticks_msec() - start)
		await settle_all(t, game)
	t.check(times[1] < times[0] * 0.75, "%d ms with one waiting, %d ms without" % [times[1], times[0]])
	game.free()


func test_only_the_last_swipe_is_remembered(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("S...E\n....."))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	drag(t, Vector2(300, 500), Vector2(310, 650))
	await settle_all(t, game)
	t.check(game.session.state.hero == Vector2i(1, 1), "right, then down")
	t.check(game.session.state.turn == 2, "two turns")
	game.free()


func test_undo_while_moving(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("S...E"))
	await t.process_frame
	drag(t, Vector2(300, 500), Vector2(450, 510))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	drag(t, center_of(game.undo_button), center_of(game.undo_button))
	t.check(game.session.state.hero == Vector2i(0, 0), "undone at once")
	await settle_all(t, game)
	t.check(game.session.state.hero == Vector2i(0, 0), "and the remembered swipe is forgotten")
	game.free()


func test_a_remembered_swipe_does_not_reach_the_next_room(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("SE"))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	drag(t, Vector2(300, 500), Vector2(310, 350))
	await settle(t, game)
	game.load_room(2)
	await settle_all(t, game)
	t.check(game.session.state.turn == 0, "nothing played yet")
	game.free()


func test_aiming_while_moving(t) -> void:
	var game := await open_with_kit(t, "S...E\n.....\n#R..#")
	drag(t, Vector2(300, 500), Vector2(450, 510))
	tap(t, center_of(game.distract_button))
	drag(t, Vector2(300, 500), Vector2(310, 350))
	await settle_all(t, game)
	t.check(game.session.state.hero == Vector2i(1, 0), "the second swipe was no move")
	t.check(game.session.state.distracts == 0, "but a distraction")
	t.check(game.session.state.enemies[0].facing == Vector2i.UP, "in that direction")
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


func open_caught(t) -> Node:
	var game := await open(t)
	game.start_room(RoomParser.parse("S..LE"))
	await game.act(Vector2i.RIGHT)
	await game.act(Vector2i.RIGHT)
	await t.process_frame
	return game


func test_undo_and_reset_in_the_middle_after_being_caught(t) -> void:
	var game := await open_caught(t)
	t.check(game.fallen.visible, "the game fades behind the options")
	var middle: Vector2 = game.fallen.get_global_rect().get_center()
	for button: Button in [game.big_undo_button, game.big_retry_button]:
		t.check(button.is_visible_in_tree(), button.text + " is offered")
		t.check(absf(center_of(button).y - middle.y) < 200, button.text + " is in the middle")
	tap(t, center_of(game.big_undo_button))
	t.check(game.session.state.hero == Vector2i(1, 0), "undo takes back one move")
	t.check(not game.fallen.visible, "and the options are gone")
	game.free()


func test_tapping_outside_resets(t) -> void:
	var game := await open_caught(t)
	drag(t, Vector2(300, 1700), Vector2(500, 1700))
	t.check(game.session.state.status == RoomState.Status.DEAD, "a swipe does not")
	tap(t, Vector2(300, 1700))
	t.check(game.session.state.hero == Vector2i(0, 0), "a tap does")
	t.check(not game.fallen.visible, "playing again")
	game.free()


func test_space_resets_after_being_caught(t) -> void:
	var game := await open_caught(t)
	press_key(t, KEY_SPACE)
	t.check(game.session.state.hero == Vector2i(0, 0), "back to the start")
	t.check(game.session.state.turn == 0, "without waiting a turn")
	press_key(t, KEY_SPACE)
	t.check(game.session.state.turn == 1, "and then it waits again")
	await settle(t, game)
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
	game.start_room(RoomParser.parse("Sx.<E"))
	var piece: Node3D = game.view._enemies[0]
	var spikes: Vector3 = game.view._to_world(Vector2i(1, 0))
	await game.act(Rules.WAIT)
	game.act(Rules.WAIT)
	await settle(t, game)
	t.check(piece.position.is_equal_approx(spikes), "beaten on the spikes, not before them")
	game.free()


func test_android_back_does_not_quit(t) -> void:
	t.check(not ProjectSettings.get_setting("application/config/quit_on_go_back"), "keeps playing")


func tap(t, at: Vector2) -> void:
	drag(t, at, at)


func open_with_kit(t, map: String) -> Node:
	var game := await open(t)
	game.start_room(RoomParser.parse(map + "\n\nshadow_step 1\ndistract 1"))
	await t.process_frame
	await t.process_frame
	return game


func test_ability_buttons_only_with_kit(t) -> void:
	var game := await open_with_kit(t, "S.L.E")
	t.check(game.shadow_button.is_visible_in_tree(), "shadow step offered")
	t.check(game.distract_button.is_visible_in_tree(), "distract offered")
	game.start_room(RoomParser.parse("S.L.E"))
	t.check(not game.shadow_button.is_visible_in_tree(), "no shadow step without the kit")
	t.check(not game.distract_button.is_visible_in_tree(), "no distract without the kit")
	game.free()


func test_shadow_step_by_tapping(t) -> void:
	var game := await open_with_kit(t, "S.L.E")
	tap(t, center_of(game.shadow_button))
	tap(t, game.view.enemy_screen_position(0))
	t.check(game.session.state.hero == Vector2i(3, 0), "behind the guard")
	await settle(t, game)
	t.check(game.view._hero.position.is_equal_approx(game.view._to_world(Vector2i(3, 0))), "shown there")
	t.check(game.shadow_button.disabled, "used up")
	game.free()


func test_distract_by_swiping(t) -> void:
	var game := await open_with_kit(t, "S.L.E")
	tap(t, center_of(game.distract_button))
	drag(t, Vector2(300, 500), Vector2(310, 350))
	t.check(game.session.state.enemies[0].facing == Vector2i.UP, "guard looks up")
	t.check(game.session.state.hero == Vector2i(0, 0), "hero stays")
	await settle(t, game)
	drag(t, Vector2(300, 500), Vector2(450, 510))
	t.check(game.session.state.hero == Vector2i(1, 0), "the next swipe moves again")
	await settle(t, game)
	game.free()


func test_aiming_can_be_cancelled(t) -> void:
	var game := await open_with_kit(t, "S.L.E")
	tap(t, center_of(game.distract_button))
	tap(t, center_of(game.distract_button))
	drag(t, Vector2(300, 500), Vector2(450, 510))
	t.check(game.session.state.distracts == 1, "not used")
	t.check(game.session.state.hero == Vector2i(1, 0), "the swipe moves")
	await settle(t, game)
	game.free()


func test_no_shadow_step_while_chased(t) -> void:
	var game := await open_with_kit(t, "S..<.\n....E")
	t.check(not game.shadow_button.disabled, "allowed at first")
	await game.act(Rules.WAIT)
	t.check(game.shadow_button.disabled, "not while chased")
	t.check(game.distract_button.disabled, "no distract while chased either")
	game.free()


func test_no_shadow_step_without_a_landing(t) -> void:
	var game := await open_with_kit(t, "S.L#E\n.....")
	t.check(game.shadow_button.disabled, "a wall behind the only enemy")
	game.free()


func test_hero_fades_while_a_hunter_has_lost_it(t) -> void:
	var game := await open_with_kit(t, "S..<.\n....E")
	await game.act(Rules.WAIT)
	t.check(not game.view._hero.faded, "seen")
	await game.act(Vector2i.DOWN)
	t.check(game.view._hero.faded, "in stealth")
	game.undo()
	t.check(not game.view._hero.faded, "seen again after undo")
	game.free()


func test_hero_walks_into_the_dark_doorway(t) -> void:
	var game := await open_with_kit(t, "E....\nS....")
	t.check(game.view._hero.visible, "visible before")
	game.act(Vector2i.UP)
	while game.view.busy:
		await game.get_tree().process_frame
	t.check(not game.view._hero.visible, "gone through the door")
	game.free()


func test_undo_keeps_the_dungeon_and_a_new_room_replaces_it(t) -> void:
	var game := await open_with_kit(t, "S...E\n.....")
	var dungeon: Node3D = game.view._dungeon
	await game.act(Vector2i.DOWN)
	game.undo()
	t.check(game.view._dungeon == dungeon, "not rebuilt")
	game.start_room(RoomParser.parse("S..#E\n....."))
	t.check(game.view._dungeon != dungeon, "rebuilt")
	game.free()


func test_undo_is_top_left_and_settings_top_right(t) -> void:
	var game := await open_with_kit(t, "S...E\n.....")
	var screen: Vector2 = game.get_viewport().get_visible_rect().size
	var undo_at := center_of(game.undo_button)
	var settings_at := center_of(game.settings_button)
	t.check(undo_at.x < screen.x * 0.2 and undo_at.y < screen.y * 0.15, "undo")
	t.check(settings_at.x > screen.x * 0.8 and settings_at.y < screen.y * 0.15, "settings")
	game.free()


func test_reset_is_behind_the_settings_cog(t) -> void:
	var game := await open_with_kit(t, "S...E\n.....")
	await game.act(Vector2i.DOWN)
	t.check(not game.retry_button.is_visible_in_tree(), "hidden at first")
	tap(t, center_of(game.settings_button))
	await t.process_frame
	t.check(game.retry_button.is_visible_in_tree(), "shown in the menu")
	var turn: int = game.session.state.turn
	drag(t, Vector2(500, 1500), Vector2(800, 1500))
	press_key(t, KEY_RIGHT)
	t.check(game.session.state.turn == turn, "no moves behind the menu")
	tap(t, center_of(game.retry_button))
	await t.process_frame
	t.check(game.session.state.turn == 0, "room is reset")
	t.check(not game.menu.visible, "menu is closed")
	game.free()


func press_key(t, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	t.root.push_input(event, true)


func test_a_distraction_shows_how_long_it_lasts(t) -> void:
	var game := await open_with_kit(t, "S....\n...LE")
	var piece: PieceView = game.view._enemies[0]
	var shown: Array[String] = []
	await game.perform(HeroAction.distract(Vector2i.UP))
	for i in 4:
		shown.append(piece._mark.text)
		await game.act(Rules.WAIT)
	t.check(shown == (["!!!", "!", "...", ""] as Array[String]), "shows %s" % [shown])
	game.free()


func test_the_square_an_enemy_turns_back_to_is_red(t) -> void:
	var s := Rules.perform(RoomParser.parse("S....\n...LE\n\ndistract 1"), HeroAction.distract(Vector2i.UP))
	var red := Vector3i(2, 1, RoomView.Mark.CAUGHT)
	s = Rules.step(s, Rules.WAIT)
	t.check(not RoomView._marks(s).has(red), "not yet")
	s = Rules.step(s, Rules.WAIT)
	t.check(RoomView._marks(s).has(red), "one turn ahead")


func test_markings_stay_while_nothing_changes(t) -> void:
	var game := await open_with_kit(t, "S....\n...LE")
	var marker: Node = game.view._watched.get_child(0)
	game.act(Vector2i.RIGHT)
	while game.view.busy:
		t.check(is_instance_valid(marker) and marker.get_parent() == game.view._watched, "never taken away")
		await t.process_frame
	t.check(game.view._watched.get_children() == [marker], "same marking afterwards")
	game.free()


func test_markings_follow_a_moving_enemy(t) -> void:
	var game := await open_with_kit(t, "r....\nS...E")
	var before: Vector3 = game.view._watched.get_child(0).position
	await game.act(Rules.WAIT)
	await t.process_frame
	t.check(game.view._watched.get_child_count() == 1, "only the new one is left")
	t.check(game.view._watched.get_child(0).position.x > before.x, "one tile further")
	game.free()


func test_room_picker(t) -> void:
	var game := await open(t)
	tap(t, center_of(game.settings_button))
	await t.process_frame
	t.check(game.room_buttons.size() == 15, "a button for every room")
	t.check(game.room_buttons[0].button_pressed, "room 1 is marked as the current one")
	tap(t, center_of(game.room_buttons[8]))
	await t.process_frame
	t.check(game._title.text == "Room 9", "opens room 9")
	t.check(not game.menu.visible, "menu is closed")
	t.check(game.room_buttons[8].button_pressed and not game.room_buttons[0].button_pressed, "room 9 is marked")
	game.free()


func test_hidden_whenever_nobody_is_after_you(t) -> void:
	var game := await open_with_kit(t, "S.L.E")
	t.check(game.view._hero.faded, "a guard that does not see you")
	game.start_room(RoomParser.parse("S...E"))
	t.check(not game.view._hero.faded, "nobody to hide from")
	game.free()


func test_only_the_current_room_is_marked(t) -> void:
	var game := await open(t)
	game.load_room(3)
	var marked: Array = game.room_buttons.filter(func(button: Button) -> bool: return button.button_pressed)
	t.check(marked == [game.room_buttons[2]], "just room 3")
	game.free()


func test_a_caught_hero_is_thrown_back(t) -> void:
	var game := await open(t)
	game.start_room(RoomParser.parse("...LE\nS...."))
	await game.act(Vector2i.RIGHT)
	await game.act(Vector2i.RIGHT)
	await game.act(Vector2i.UP)
	var tile: Vector3 = game.view._to_world(Vector2i(2, 0))
	t.check(game.view._hero.position.x < tile.x - 0.1, "away from the guard")
	t.check(game.view._hero._crosses.visible, "crosses for eyes")
	t.check(game.big_retry_button.is_visible_in_tree(), "then offers retry")
	game.free()


func test_a_spiked_hero_stays_on_the_spikes(t) -> void:
	var game := await open_with_kit(t, "Sx..E")
	await game.act(Vector2i.RIGHT)
	await game.act(Rules.WAIT)
	t.check(game.view._hero._crosses.visible, "crosses for eyes")
	t.check(game.view._hero._body.position.y > 0.05, "stuck above the floor")
	game.free()


func test_not_hidden_on_a_watched_tile(t) -> void:
	var game := await open_with_kit(t, "S..<E")
	t.check(not game.view._hero.faded, "in plain view of the hunter")
	game.free()


## Waits until the tutorial's cue has faded in.
func fade_in(t, game: Node) -> void:
	for i in 3000:
		if game.cues.shown > 0.9:
			return
		await t.process_frame


func test_the_tutorial_waits_for_a_swipe(t) -> void:
	var game := await open(t)
	await settle(t, game)
	t.check(game.cues.cue().point == Tutorial.Point.SWIPE, "room 1 starts with a swipe to copy")
	await fade_in(t, game)
	t.check(game.cues.shown > 0.9, "the cue is on screen")
	t.check(game.cues.caption.is_visible_in_tree() and "Swipe" in game.cues.caption.text, "with what to do")
	t.check(game.cues._shade.visible and game.cues.spots().size() == 1, "and the rest of the screen dark")
	var lit: Array = game.cues.spots()[0]
	var hero: Vector2 = game.view.hero_screen_position()
	t.check(lit[0] == lit[1] and absf(lit[0].x - hero.x) < 1.0 and lit[0].y < hero.y, "one round light, from the hero upwards")
	await game.act(Vector2i.UP)
	await game.act(Vector2i.UP)
	t.check(game.session.state.turn == 1, "after the move, a second swipe right away does nothing")
	t.check(game.cues.cue().point == Tutorial.Point.AREA, "the guard and its red square are lit instead")
	t.check(game.cues.cue().tiles == [Vector2i(3, 2), Vector2i(2, 2)], "both of them")
	await fade_in(t, game)
	t.check("hidden" in game.cues.caption.text, "with the words about hiding")
	t.check(game.cues.caption.position.y > 1200, "at the bottom")
	tap(t, Vector2(540, 300))
	t.check(game.cues.cue().tiles == [game.session.state.exit], "a tap anywhere shows the exit")
	await fade_in(t, game)
	t.check("leave" in game.cues.caption.text, "and says what it is for")
	tap(t, Vector2(540, 300))
	t.check(game.cues.cue().point == Tutorial.Point.NOTHING, "and another tap ends the tutorial")
	t.check(game.session.state.turn == 1, "none of those taps was a move")
	await game.act(Vector2i.LEFT)
	t.check(game.session.state.turn == 2, "then you play on")
	game.free()


func test_the_tutorial_makes_you_wait_once(t) -> void:
	var game := await open(t)
	game.load_room(3)
	await settle(t, game)
	await game.act(Vector2i.UP)
	t.check(game.session.state.turn == 0, "a swipe does nothing yet")
	tap(t, game.view.hero_screen_position())
	await settle(t, game)
	t.check(game.session.state.turn == 1, "tapping the hero waits")
	await game.act(Vector2i.UP)
	t.check(game.session.state.turn == 2, "and then you are free to move")
	game.free()


func test_a_new_ability_gets_its_own_screen(t) -> void:
	var game := await open(t)
	t.check(not game.learned.visible, "not in room 1")
	game.load_room(7)
	await settle(t, game)
	t.check(game.learned.is_visible_in_tree() and game.get_node("%LearnedName").text == "Distract", "distract in room 7")
	drag(t, Vector2(300, 900), Vector2(310, 700))
	await settle(t, game)
	t.check(game.session.state.turn == 0, "no move behind it")
	tap(t, center_of(game.get_node("%CloseLearned")))
	t.check(not game.learned.visible, "closed with its button")
	t.check(game.cues.cue().point == Tutorial.Point.NOTHING, "the button is not pointed out yet")
	for direction in [Vector2i.RIGHT, Vector2i.UP, Vector2i.UP, Vector2i.LEFT]:
		await game.act(direction)
	t.check(game.cues.cue().point == Tutorial.Point.BUTTON, "but it is where the guards block the way")
	tap(t, center_of(game.distract_button))
	t.check(game.cues.cue().point == Tutorial.Point.NOTHING, "which goes away once it is pressed")
	game.load_room(11)
	t.check(game.get_node("%LearnedName").text == "Shadow step", "shadow step in room 11")
	game.start_room(RoomParser.parse("S...E"))
	t.check(not game.learned.visible and game.cues.cue().point == Tutorial.Point.NOTHING, "nothing in other rooms")
	t.check(game.cues.caption.text == "", "and no text")
	game.free()
