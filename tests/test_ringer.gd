extends "res://tests/helper.gd"
## The Bell Ringer, the boss of the second floor. See "Bosses" in docs/design.md.

const RINGING := EnemyState.Mode.CHASING


func test_he_sets_out_away_from_a_wall(t) -> void:
	for case: Array in [["T..\n.SE", Vector2i.DOWN], ["#T#\nE.S", Vector2i.DOWN], ["ES.\n..T", Vector2i.LEFT], ["ES#\nT.#\n###", Vector2i.RIGHT],
			["#E#\n.T.\n.#S", Vector2i.LEFT], [".#E\n.T.\n.#.\nS..", Vector2i.LEFT], ["##E\n.T.\n.#S", Vector2i.LEFT]]:
		t.check(RoomParser.parse(case[0]).enemies[0].facing == case[1], "%s" % [case])


func test_he_walks_every_other_turn_and_his_bell_tolls(t) -> void:
	var state := RoomParser.parse("T.S\n...\n...\n..E")
	t.check(state.enemies[0].stuck == 4, "four turns to the first toll")
	var places: Array[Vector2i] = []
	var counts: Array[int] = []
	for i in 6:
		state = Rules.step(state, Rules.WAIT)
		places.append(state.enemies[0].pos)
		counts.append(state.enemies[0].stuck)
	t.check(places == ([Vector2i(0, 1), Vector2i(0, 1), Vector2i(0, 2), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 3)] as Array[Vector2i]),
		"a step every other turn: %s" % [places])
	t.check(counts == ([3, 2, 1, 4, 3, 2] as Array[int]), "and the bell counts down and starts again: %s" % [counts])
	state = Rules.step(state, Rules.WAIT)
	t.check(state.enemies[0].pos == Vector2i(0, 3) and state.enemies[0].facing == Vector2i.UP, "at the end of his line he turns round")


func test_when_it_tolls_everyone_looks_round(t) -> void:
	for hidden: bool in [false, true]:
		var state := RoomParser.parse(("S.#D" if hidden else "S..D") + "\n....\n...E\n#T##")
		t.check(state.enemies[1].facing == Vector2i.UP, "he walks up, past you")
		for i in 3:
			state = Rules.step(state, Rules.WAIT)
		t.check(state.enemies[0].mode == EnemyState.Mode.CALM and Rules.is_in_stealth(state), "nothing before the toll")
		state = Rules.step(state, Rules.WAIT)
		var guard := state.enemies[0]
		if hidden:
			t.check(guard.mode == EnemyState.Mode.CALM and guard.facing == Vector2i.DOWN, "a guard that can't see you stays as it was")
		else:
			t.check(guard.mode == EnemyState.Mode.CHASING and guard.facing == Vector2i.LEFT, "a guard with you in a straight line comes")
		t.check(state.enemies[1].mode == EnemyState.Mode.CALM, "he does not see you himself")


func test_he_rings_at_once_when_he_sees_you(t) -> void:
	var state := play("#T#.E\n#...L\n#.#..\n#S..U", "w")
	t.check(state.enemies[0].mode == RINGING and state.enemies[0].stuck == 4, "you are in his line, far away")
	t.check(not Rules.is_in_stealth(state), "you are not in stealth then")
	t.check(state.status == RoomState.Status.PLAYING, "but he is too far to catch you")
	t.check(state.enemies[2].mode == EnemyState.Mode.CHASING and state.enemies[2].facing == Vector2i.LEFT, "and the guard in your row comes")
	t.check(state.enemies[1].mode == EnemyState.Mode.CALM, "the other one has no line to you")


func test_he_catches_who_stands_before_him(t) -> void:
	var state := play("#T#.E\n....S", "l")
	t.check(state.status == RoomState.Status.PLAYING, "not from the side")
	state = play("#T#.E\nS....", "r")
	t.check(state.status == RoomState.Status.DEAD and state.caught_by == 0, "right in front of him")
	state = play("T.#\n..#\nS.E", "w")
	t.check(state.status == RoomState.Status.DEAD, "nor do you stand where he walks to")


func test_a_stab_makes_him_spin_round_and_ring(t) -> void:
	var state := RoomParser.parse("ST...\n...E.\n\nshadow_step 1\nnoise 1")
	state.enemies[0].facing = Vector2i.RIGHT
	state.shadow_steps = 0
	state = Rules.step(state, Vector2i.RIGHT)
	var ringer := state.enemies[0]
	t.check(ringer.hits == Rules.RINGER_HITS - 1 and state.hurt == {0: Vector2i(1, 0)}, "one hit less")
	t.check(ringer.pos == Vector2i(1, 0) and ringer.facing == Vector2i.LEFT and state.hero == Vector2i(0, 0), "he stays and turns to you")
	t.check(ringer.stuck == 3 and Rules.toll_every(ringer) == 3, "his bell tolls, and sooner from now on")
	t.check(state.shadow_steps == 0, "you get nothing back")
	t.check(state.status == RoomState.Status.PLAYING, "he can't catch you in that turn")
	t.check(Rules.step(state, Rules.WAIT).status == RoomState.Status.DEAD, "staying there is deadly")
	var away := Rules.step(state, Vector2i.DOWN)
	t.check(away.status == RoomState.Status.PLAYING and away.enemies[0].mode == EnemyState.Mode.CALM, "stepping out of his line is not")


func test_a_stab_calls_whoever_sees_you(t) -> void:
	var state := RoomParser.parse("ST..\n....\nU..E")
	state.enemies[0].facing = Vector2i.RIGHT
	state = Rules.step(state, Vector2i.RIGHT)
	t.check(state.enemies[1].mode == EnemyState.Mode.CHASING, "the guard below looks up at the sound")


func test_a_noise_stops_the_bell_for_a_while(t) -> void:
	var state := RoomParser.parse("..T..\n.....\nS...E\n\nnoise 1")
	state = Rules.perform(state, HeroAction.noise(Vector2i.UP))
	t.check(state.enemies[0].facing == Vector2i.LEFT, "he looks at it")
	for i in 3:
		state = Rules.step(state, Rules.WAIT)
	t.check(state.enemies[0].pos == Vector2i(2, 0) and state.enemies[0].stuck == 4, "and neither walks nor counts")
	t.check(state.enemies[0].facing == Vector2i.DOWN, "then he looks the way he was going")
	state = Rules.step(state, Rules.WAIT)
	t.check(state.enemies[0].pos == Vector2i(2, 1) and state.enemies[0].stuck == 3, "and goes on")


func test_the_last_stab_beats_him(t) -> void:
	var state := RoomParser.parse("ST.\n=..\nE..")
	state.enemies[0].facing = Vector2i.RIGHT
	state.enemies[0].hits = 1
	state = Rules.step(state, Vector2i.RIGHT)
	t.check(state.enemies.is_empty() and state.beaten.has(0) and not Rules.is_closed(state, Vector2i(0, 1)), "and the gate opens")
