extends "res://tests/helper.gd"
## The Bell Ringer, the boss of the second floor. See "Bosses" in docs/design.md.

const RINGING := EnemyState.Mode.CHASING


func test_he_stands_with_his_back_to_a_wall(t) -> void:
	for case: Array in [["T..\n.SE", Vector2i.DOWN], ["#T#\nE.S", Vector2i.DOWN], ["ES.\n..T", Vector2i.LEFT], ["ES#\nT.#\n###", Vector2i.RIGHT],
			["#E#\n.T.\n.#S", Vector2i.LEFT], [".#E\n.T.\n.#.\nS..", Vector2i.LEFT], ["##E\n.T.\n.#S", Vector2i.LEFT]]:
		t.check(RoomParser.parse(case[0]).enemies[0].facing == case[1], "%s" % [case])


func test_the_bell_calls_the_others(t) -> void:
	var room := "#T#.E\n#...L\n#.#..\n#S..."
	var state := play(room, "u")
	t.check(state.enemies[0].mode == RINGING, "he rings when you step into his line")
	t.check(not Rules.is_in_stealth(state), "you are not in stealth then")
	t.check(state.status == RoomState.Status.PLAYING, "but he does not come himself")
	var guard := state.enemies[1]
	t.check(guard.mode == EnemyState.Mode.CALLED and guard.target == Vector2i(1, 2), "the guard goes there")
	state = Rules.step(state, Vector2i.DOWN)
	t.check(state.enemies[0].pos == Vector2i(1, 0), "he stays at his wall")
	t.check(state.enemies[1].pos == Vector2i(2, 1), "and the guard is on its way")


func test_a_called_guard_finds_its_way_and_goes_home_again(t) -> void:
	var state := RoomParser.parse("S#...\n.#.#.\n...#D\n#####\n....E")
	var guard := state.enemies[0]
	guard.mode = EnemyState.Mode.CALLED
	guard.target = Vector2i(2, 2)
	var way: Array[Vector2i] = []
	for i in 14:
		state = Rules.step(state, Rules.WAIT)
		way.append(state.enemies[0].pos)
	t.check(Vector2i(2, 2) in way, "round the corners")
	t.check(state.enemies[0].pos == Vector2i(4, 2) and state.enemies[0].facing == Vector2i.DOWN, "and back at its post")


func test_what_an_enemy_will_watch_next_is_marked(t) -> void:
	var state := RoomParser.parse("S#...\n.#.#.\n...#D\n#####\n....E")
	var guard := state.enemies[0]
	guard.mode = EnemyState.Mode.CALLED
	guard.target = Vector2i(2, 2)
	var walked_home := false
	var looks := 0
	for i in 14:
		var marks := RoomView._marks(state)
		var next := Rules.step(state, Rules.WAIT)
		walked_home = walked_home or (Rules.is_away(state.enemies[0]) and state.enemies[0].mode == EnemyState.Mode.CALM)
		var watched := Rules.watched_tiles(next, next.enemies[0])
		if next.looked.has(0):
			looks += 1
			t.check(next.enemies[0].pos == Vector2i(2, 2), "it looks to all sides where it was called to")
			watched.assign([Vector2i(2, 1), Vector2i(2, 0), Vector2i(1, 2), Vector2i(0, 2)])
		if next.enemies[0].pos != state.enemies[0].pos:
			watched.push_front(next.enemies[0].pos)
		t.check(Rules.next_watch(state, state.enemies[0]) == watched, "turn %d: it tells what the guard watches a turn later" % i)
		for tile in watched:
			t.check(marks.has(Vector3i(tile.x, tile.y, RoomView.Mark.SEEN)) or marks.has(Vector3i(tile.x, tile.y, RoomView.Mark.WARNING))
				or marks.has(Vector3i(tile.x, tile.y, RoomView.Mark.CAUGHT)), "turn %d: and %s is marked" % [i, tile])
		state = next
	t.check(looks == 1, "once")
	t.check(walked_home and not Rules.is_away(state.enemies[0]), "all the way there and back to its post")
	var before := state.key()
	Rules.next_watch(state, state.enemies[0])
	t.check(state.key() == before, "asking changes nothing")
	# One that looks at a pebble looks back down its whole line.
	var noisy := RoomParser.parse("..T..\n.....\n.....\nS...E\n\nnoise 1")
	noisy = Rules.perform(noisy, HeroAction.noise(Vector2i.UP))
	t.check(not RoomView._marks(noisy).has(Vector3i(2, 2, RoomView.Mark.SEEN)), "while the Bell Ringer looks at a pebble his line is free")
	while noisy.distracted > 1:
		noisy = Rules.step(noisy, Rules.WAIT)
	t.check(RoomView._marks(noisy).has(Vector3i(2, 2, RoomView.Mark.SEEN)), "the line he looks back down is yellow a turn before")
	var patrol := RoomParser.parse("S....\n.....\n...r.\n....E")
	t.check(Rules.next_watch(patrol, patrol.enemies[0]) == [Vector2i(4, 2)], "a patrol: the tile it walks onto, with a wall beyond")
	patrol = Rules.step(patrol, Rules.WAIT)
	t.check(Rules.next_watch(patrol, patrol.enemies[0]) == [Vector2i(3, 2)], "and where it looks once it has turned round")
	patrol.enemies[0].mode = EnemyState.Mode.CHASING
	t.check(Rules.next_watch(patrol, patrol.enemies[0]).is_empty(), "not for one that chases you")


func test_he_catches_who_stands_before_him(t) -> void:
	var state := play("#T#.E\n....S", "l")
	t.check(state.status == RoomState.Status.PLAYING, "not from the side")
	state = play("#T#.E\nS....", "r")
	t.check(state.status == RoomState.Status.DEAD and state.caught_by == 0, "right in front of him")


func test_a_stab_makes_him_spin_round_and_brings_a_guard(t) -> void:
	var state := RoomParser.parse("...E\n....\n.T..\n.S..\n\nshadow_step 1")
	state.enemies[0].facing = Vector2i.UP
	state.shadow_steps = 0
	state.hero = Vector2i(1, 3)
	state.entry = Vector2i(3, 3)
	state = Rules.step(state, Vector2i.UP)
	var ringer := state.enemies[0]
	t.check(ringer.hits == Rules.RINGER_HITS - 1 and state.hurt == {0: Vector2i(1, 2)}, "one hit less")
	t.check(ringer.pos == Vector2i(1, 2) and ringer.facing == Vector2i.DOWN and state.hero == Vector2i(1, 3), "he stays and turns to you")
	t.check(ringer.mode == RINGING and state.shadow_steps == 0, "he rings, and you get nothing back")
	t.check(state.enemies.size() == 2, "a guard comes in")
	var guard := state.enemies[1]
	t.check(guard.kind == EnemyState.Kind.GUARD and guard.id == 101 and guard.post == Vector2i(3, 3), "by the door, which is its post")
	t.check(guard.mode == EnemyState.Mode.CHASING and guard.target == Vector2i(1, 3) and guard.pos == Vector2i(2, 3), "and comes for you at once")
	t.check(state.status == RoomState.Status.PLAYING, "nobody can catch you in that turn")
	t.check(Rules.step(state, Rules.WAIT).status == RoomState.Status.DEAD, "staying there is deadly")
	var again := RoomParser.parse("...E\n....\n.T..\n.S..")
	again.enemies[0].facing = Vector2i.UP
	again = Rules.step(again, Vector2i.UP)
	t.check(again.enemies[1].post != again.hero and again.enemies[1].post in [Vector2i(0, 3), Vector2i(2, 3)],
		"if you stand in the door it comes in next to it")


func test_every_stab_but_the_last_brings_one(t) -> void:
	var state := RoomParser.parse("ST.\n=..\nE..")
	state.entry = Vector2i(2, 2)
	state.enemies[0].facing = Vector2i.RIGHT
	state.enemies[0].hits = 1
	state = Rules.step(state, Vector2i.RIGHT)
	t.check(state.enemies.is_empty() and state.beaten.has(0) and not Rules.is_closed(state, Vector2i(0, 1)), "the last one opens the gate")


func test_a_noise_makes_him_look(t) -> void:
	var state := RoomParser.parse("..T..\n.....\nS...E\n\nnoise 1")
	state = Rules.perform(state, HeroAction.noise(Vector2i.UP))
	t.check(state.enemies[0].facing == Vector2i.LEFT, "at the pebble")
	for i in 3:
		state = Rules.step(state, Rules.WAIT)
	t.check(state.enemies[0].pos == Vector2i(2, 0) and state.enemies[0].facing == Vector2i.DOWN, "and back again")
