extends RefCounted
## The character who moves two tiles at once. See "A quirk for each character" in docs/design.md.


func dash(map: String, direction: Vector2i, turn := 0) -> RoomState:
	var room := RoomParser.parse(map)
	room.stride = 2
	room.turn = turn
	return Rules.step(room, direction)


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
