extends RefCounted
## The Bell Ringer, the boss of the second floor. See "Bosses" in docs/design.md.

const MOVES := {"u": Vector2i.UP, "r": Vector2i.RIGHT, "d": Vector2i.DOWN, "l": Vector2i.LEFT, "w": Vector2i.ZERO}
const RINGING := EnemyState.Mode.CHASING


func play(room: String, moves: String) -> RoomState:
	var state := RoomParser.parse(room)
	for move in moves:
		state = Rules.step(state, MOVES[move])
	return state


func test_he_stands_with_his_back_to_a_wall(t) -> void:
	for case: Array in [["T..\n.SE", Vector2i.DOWN], ["#T#\nE.S", Vector2i.DOWN], ["ES.\n..T", Vector2i.LEFT], ["ES#\nT.#\n###", Vector2i.RIGHT]]:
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


func test_he_catches_who_stands_before_him(t) -> void:
	var state := play("#T#.E\n....S", "l")
	t.check(state.status == RoomState.Status.PLAYING, "not from the side")
	state = play("#T#.E\nS....", "r")
	t.check(state.status == RoomState.Status.DEAD and state.caught_by == 0, "right in front of him")


func test_a_stab_sends_him_to_the_next_wall(t) -> void:
	var state := RoomParser.parse("ST...E\n......".replace("E\n......", "\n...E."))
	state.enemies[0].facing = Vector2i.RIGHT
	state = Rules.step(state, Vector2i.RIGHT)
	var ringer := state.enemies[0]
	t.check(ringer.hits == Rules.RINGER_HITS - 1 and state.hurt == {0: Vector2i(1, 0)}, "one hit less")
	t.check(ringer.pos == Vector2i(4, 0) and ringer.facing == Vector2i.LEFT, "with his back to that wall")
	t.check(state.hero == Vector2i(0, 0) and ringer.mode == RINGING, "from where he sees you and rings")


func test_a_hit_gives_your_abilities_back(t) -> void:
	var start := RoomParser.parse("ST...\n...E.\n\ndistract 1\nshadow_step 1")
	start.enemies[0].facing = Vector2i.RIGHT
	start.shadow_steps = 0
	start.distracts = 0
	var state := Rules.step(start, Vector2i.RIGHT)
	t.check(state.shadow_steps == 1 and state.distracts == 1, "both")
	t.check(start.shadow_steps == 0, "without changing the state before")


func test_a_wall_in_front_sends_him_to_the_side(t) -> void:
	var state := RoomParser.parse("..T..\n..S..\nE....")
	state.enemies[0].facing = Vector2i.UP
	state = Rules.step(state, Vector2i.UP)
	t.check(state.enemies[0].pos == Vector2i(4, 0) and state.enemies[0].facing == Vector2i.LEFT, "his right if both are as long")
	state = RoomParser.parse("..T.#\n..S..\nE....")
	state.enemies[0].facing = Vector2i.UP
	state = Rules.step(state, Vector2i.UP)
	t.check(state.enemies[0].pos == Vector2i(0, 0) and state.enemies[0].facing == Vector2i.RIGHT, "or the longest")


func test_without_room_to_stumble_you_can_still_get_away(t) -> void:
	var state := RoomParser.parse("#T#\n.S.\n..E")
	state.enemies[0].facing = Vector2i.UP
	state = Rules.step(state, Vector2i.UP)
	t.check(state.status == RoomState.Status.PLAYING and state.enemies[0].facing == Vector2i.DOWN, "he turns to you")
	t.check(Rules.step(state, Rules.WAIT).status == RoomState.Status.DEAD, "waiting is deadly")
	t.check(Rules.step(state, Vector2i.LEFT).status == RoomState.Status.PLAYING, "stepping aside is not")


func test_a_guard_he_leans_on_walks_off_when_he_rings(t) -> void:
	var state := RoomParser.parse("ST..D\n...E.\n.....")
	state.enemies[0].facing = Vector2i.RIGHT
	state = Rules.step(state, Vector2i.RIGHT)
	t.check(state.enemies[0].pos == Vector2i(3, 0), "stopped by the guard")
	for i in 2:
		state = Rules.step(state, Vector2i.DOWN)
	t.check(Rules.shadow_step_target(state, state.enemies[0]) == Vector2i(4, 0), "and his back is open")


func test_distract_turns_him(t) -> void:
	var state := RoomParser.parse("..T..\n.....\nS...E\n\ndistract 1")
	state = Rules.perform(state, HeroAction.distract(Vector2i.LEFT))
	t.check(state.enemies[0].facing == Vector2i.LEFT, "along his wall")
	t.check(Rules.shadow_step_target(state, state.enemies[0]) == Vector2i(3, 0), "so there is room behind him")
	for i in 3:
		state = Rules.step(state, Rules.WAIT)
	t.check(state.enemies[0].facing == Vector2i.DOWN, "until it wears off")


func test_stepping_before_him_wakes_him_and_the_guards(t) -> void:
	var state := RoomParser.parse("..T..\n##.##\nSE...\n####.\nU....\n\ndistract 1")
	state.hero = Vector2i(1, 0)
	state = Rules.perform(state, HeroAction.distract(Vector2i.LEFT))
	t.check(state.enemies[0].mode == RINGING, "he rings if you are right in front of him")
	t.check(state.status == RoomState.Status.PLAYING, "but is too distracted to catch you at once")
	t.check(state.distracted == 0 and state.enemies[1].mode == EnemyState.Mode.CALLED, "the bell ends the distraction")
	t.check(Rules.step(state, Rules.WAIT).status == RoomState.Status.DEAD, "staying there is deadly")
	var away := Rules.step(state, Vector2i.LEFT)
	t.check(away.enemies[0].mode == RINGING, "one step back he still sees you")
	t.check(away.enemies[1].pos != state.enemies[1].pos, "and the guard is on its way")


func test_he_turns_back_when_you_are_gone(t) -> void:
	var state := RoomParser.parse("..T..\n.....\nE...S")
	state.enemies[0].facing = Vector2i.LEFT
	t.check(Rules.next_danger(state, state.enemies[0]) == Vector2i(2, 1), "with a warning")
	t.check(Rules.step(state, Rules.WAIT).enemies[0].facing == Vector2i.DOWN, "away from his wall")
	state.hero = Vector2i(2, 1)
	t.check(Rules.step(state, Rules.WAIT).status == RoomState.Status.DEAD, "and catches you there")


func test_called_guards_queue_up(t) -> void:
	var state := RoomParser.parse("#####\n...LL\n#####\nS..E.")
	for guard in state.enemies:
		guard.mode = EnemyState.Mode.CALLED
		guard.target = Vector2i(0, 1)
		guard.facing = Vector2i.LEFT
	state.enemies.reverse()
	state = Rules.step(state, Rules.WAIT)
	t.check(state.enemies.all(func(guard: EnemyState) -> bool: return guard.mode == EnemyState.Mode.CALLED), "nobody gives up")


func test_the_gate_opens_when_he_is_beaten(t) -> void:
	var state := RoomParser.parse("E=S\n#.T")
	state.enemies[0].facing = Vector2i.DOWN
	state.enemies[0].hits = 1
	t.check(Rules.is_closed(state, Vector2i(1, 0)), "closed")
	t.check(not Rules.is_closed(Rules.step(state, Vector2i.DOWN), Vector2i(1, 0)), "open")
