extends RefCounted

const MAIN := preload("res://tests/test_main.gd")


func heard(map: String, action: HeroAction, set_up := Callable()) -> String:
	var room := RoomParser.parse(map)
	if set_up.is_valid():
		set_up.call(room)
	return Sounds.of_turn(room, Rules.perform(room, action))


func test_a_turn_has_the_sound_of_what_matters_most_in_it(t) -> void:
	var right := HeroAction.move(Vector2i.RIGHT)
	t.check(heard("S..E", right) == "step", "a step")
	t.check(heard("S..E", HeroAction.move(Rules.WAIT)) == "", "waiting is silent")
	t.check(heard("SE..", right) == "solved", "out")
	t.check(heard("SR..E", right) == "stab", "a stab, not also a step")
	t.check(heard("S.L.E", right) == "caught", "caught")
	t.check(heard("S..E\n...R\n\nnoise 1", HeroAction.noise(Vector2i.RIGHT)) == "pebble", "a pebble")
	t.check(heard("S..R.E\n\nshadow_step 1", HeroAction.shadow_step(0)) == "shadow_step", "a shadow step")


func test_you_hear_a_chase_begin_but_not_go_on(t) -> void:
	var room := RoomParser.parse("S....\n.....\n#...<\nE....")
	var seen := Rules.step(room, Vector2i.DOWN)
	seen = Rules.step(seen, Vector2i.RIGHT)
	var before := seen
	var spotted := 0
	for way: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.UP]:
		var next := Rules.step(before, way)
		if next == null or next.status != RoomState.Status.PLAYING:
			break
		spotted += 1 if Sounds.of_turn(before, next) == "spotted" else 0
		before = next
	t.check(spotted == 1, "once: %d" % spotted)


func test_only_spikes_near_you_are_heard(t) -> void:
	for far: bool in [false, true]:
		var room := RoomParser.parse("S.....x\nE......" if far else "S.x....\nE......")
		var sounds := {}
		for i in 6:
			var next := Rules.step(room, Rules.WAIT)
			sounds[Sounds.of_turn(room, next)] = true
			room = next
		t.check(sounds.has("spikes") != far, "far away: %s" % far)


func test_the_menu_turns_the_sound_off(t) -> void:
	var game: Node = await MAIN.new().open(t)
	t.check(game.sounds.on, "on at first")
	game.sound_button.pressed.emit()
	t.check(not game.sounds.on and not Progress.sound() and game.sound_button.text == "Sound: off", "off, and remembered")
	Progress.wipe("rogue")
	t.check(not Progress.sound(), "also after wiping the progress")
	Progress.set_sound(true)
	game.free()


func test_a_move_plays_its_sound(t) -> void:
	var game: Node = await MAIN.new().open(t, "SR..E")
	var played: Array[String] = []
	game.view.sounded.connect(func(what: String) -> void: played.append(what))
	await game.act(Vector2i.RIGHT)
	t.check(",".join(played) == "stab", "one sound: %s" % [played])
	for what in Sounds.ALL:
		var some: AudioStreamRandomizer = game.sounds._players[what].stream
		t.check(some.streams_count == Sounds.ALL[what][0] and range(some.streams_count).all(func(i: int) -> bool:
			return some.get_stream(i) != null), "every variation of " + what)
	game.free()
