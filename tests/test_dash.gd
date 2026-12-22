extends RefCounted
## The character who moves two tiles at once. See "A quirk for each character" in docs/design.md.

const RoomCheck := preload("res://tools/room_check.gd")


func dash(map: String, direction: Vector2i, turn := 0) -> RoomState:
	var room := RoomParser.parse(map)
	Heroes.enter(room, "two_tiles")
	room.turn = turn
	return Rules.step(room, direction)


func test_he_has_no_abilities(t) -> void:
	var room := RoomParser.parse("S...E\n\nshadow_step 1\ndistract 1")
	Heroes.equip(room, "two_tiles")
	t.check(room.shadow_steps == 0 and room.distracts == 0, "whatever the room hands out")


func test_dash_moves_two_tiles(t) -> void:
	t.check(dash("S...E", Vector2i.RIGHT).hero == Vector2i(2, 0), "two at once")
	t.check(dash("S...E", Vector2i.RIGHT).turn == 1, "in one turn")
	t.check(dash("S.#.E", Vector2i.RIGHT).hero == Vector2i(1, 0), "one if a wall is behind it")
	t.check(dash("S#..E", Vector2i.RIGHT) == null, "none against a wall")
	t.check(dash("S...E", Rules.WAIT).hero == Vector2i.ZERO, "he can wait")
	t.check(dash("SE.", Vector2i.RIGHT).status == RoomState.Status.WON, "he does not run past the exit")
	var rogue := RoomParser.parse("S...E")
	t.check(Rules.step(rogue, Vector2i.RIGHT).hero == Vector2i(1, 0), "the rogue still moves one")


func test_dash_goes_through_an_enemy_from_behind(t) -> void:
	var first := dash("SR..E", Vector2i.RIGHT)
	t.check(first.enemies.is_empty() and first.hero == Vector2i(2, 0), "knocks it out and runs on")
	t.check(first.beaten == {0: Vector2i(1, 0)}, "it falls where it stood")
	var second := dash("S.R.E", Vector2i.RIGHT)
	t.check(second.enemies.is_empty() and second.hero == Vector2i(2, 0), "also at the end of the dash")
	t.check(dash("SRR.E", Vector2i.RIGHT).enemies.is_empty(), "two in a row")


func test_dash_stops_at_an_enemy_from_the_front_or_side(t) -> void:
	t.check(dash("SL..E", Vector2i.RIGHT) == null, "not through the front")
	t.check(dash("SU..E\n.....", Vector2i.RIGHT) == null, "not through the side")
	var side := dash(".....\nS.D.E\n.....", Vector2i.RIGHT)
	t.check(side.hero == Vector2i(1, 1) and side.enemies.size() == 1, "he stops in front of it")


func test_what_dash_runs_over_counts(t) -> void:
	# On turn 2 the spikes are up.
	t.check(dash("Sx..E", Vector2i.RIGHT, 2).status == RoomState.Status.DEAD, "raised spikes on the way")
	t.check(dash("Sx..E", Vector2i.RIGHT, 0).status == RoomState.Status.PLAYING, "flat spikes on the way")
	t.check(dash("Sx..E", Vector2i.RIGHT, 1).hero == Vector2i(2, 0), "he is past the tips before they rise")
	var caught := dash(".D...\nS...E", Vector2i.RIGHT)
	t.check(caught.status == RoomState.Status.DEAD and caught.caught_by == 0, "past the front of a guard")
	t.check(caught.hero == Vector2i(1, 1), "and it stops him there")
	var seen := dash(".v...\n.....\nS...E", Vector2i.RIGHT)
	t.check(seen.enemies[0].mode != EnemyState.Mode.CALM, "a hunter spots him as he crosses its line")


func test_stride_is_part_of_the_state(t) -> void:
	var room := RoomParser.parse("S...E")
	var key := room.key()
	room.stride = 2
	t.check(room.copy().stride == 2 and room.key() != key, "copied, and in the key")


func test_a_room_can_be_made_for_him(t) -> void:
	t.check(RoomParser.parse("S...E\n\nhero two_tiles").stride == 2, "the room says so")
	t.check(RoomParser.parse("S...E").stride == 1, "the others are for the rogue")
	t.check(RoomParser.parse("S...E\n\nhero nobody") == null, "not for someone unknown")
	for case: Array in [["SR..E", "run through an enemy"], ["S.L.E", "stop at an enemy"], ["Sx..E", "run over spikes"]]:
		var room := RoomParser.parse(case[0] + "\n\nhero two_tiles")
		var action := HeroAction.move(Vector2i.RIGHT)
		# Looking away, or it would catch him.
		if case[0] == "S.L.E":
			room.enemies[0].facing = Vector2i.UP
		for name: String in ["run through an enemy", "stop at an enemy", "run over spikes"]:
			var used: bool = RoomCheck.PRINCIPLES[name].call(room, action, Rules.perform(room, action))
			t.check(used == (name == case[1]), "%s: %s" % [case[0], name])


func test_switching_characters_leaves_nothing_behind(t) -> void:
	var room := RoomParser.parse("S...E")
	var before := room.key()
	for id in Heroes.ALL:
		Heroes.enter(room, id)
		for name: String in Heroes.ALL[id].traits:
			t.check(name in room, "%s of %s is a field of RoomState" % [name, id])
	Heroes.enter(room, "rogue")
	t.check(room.key() == before, "the rogue is the rogue again")
