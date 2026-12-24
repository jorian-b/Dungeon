extends RefCounted
## The boss of the first floor. See "Bosses" in docs/design.md.

const MOVES := {"u": Vector2i.UP, "r": Vector2i.RIGHT, "d": Vector2i.DOWN, "l": Vector2i.LEFT, "w": Vector2i.ZERO}
const LOWERED := EnemyState.Mode.CHASING


func play(room: String, moves: String) -> RoomState:
	var state := RoomParser.parse(room)
	for move in moves:
		state = Rules.step(state, MOVES[move])
	return state


func test_it_charges_after_a_warning(t) -> void:
	var room := "E....\nB....\n#...S"
	var state := play(room, "u")
	var bull := state.enemies[0]
	t.check(bull.mode == LOWERED and bull.facing == Vector2i.RIGHT and bull.pos == Vector2i(0, 1), "lowers its head")
	t.check(Rules.watched_tiles(state, bull) == ([Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)] as Array[Vector2i]),
		"only its way is marked")
	state = play(room, "uu")
	t.check(state.status == RoomState.Status.PLAYING and state.enemies[0].pos == Vector2i(4, 1), "then runs to the wall")
	state = play(room, "uw")
	t.check(state.status == RoomState.Status.DEAD and state.caught_by == 0, "through whoever is still there")


func test_it_looks_in_every_line_but_not_round_a_wall(t) -> void:
	var state := play("..B..\n#.#..\nS...E", "w")
	t.check(state.enemies[0].mode == EnemyState.Mode.CALM, "not in line")
	t.check(Rules.watched_tiles(state, state.enemies[0]).size() == 4, "sees left and right, not through the wall")
	state = play("..B..\n..#..\n.S..E", "uu")
	t.check(state.enemies[0].facing == Vector2i.LEFT and state.enemies[0].mode == LOWERED, "turns to you from the front or the side")


func test_it_is_stuck_for_three_moves(t) -> void:
	var room := "E....\nB....\n#...S\n#...."
	# Off its line and out of sight.
	t.check(play(room, "udd").enemies[0].stuck == 2, "one move later")
	t.check(play(room, "uddll").enemies[0].stuck == 0, "loose again")
	t.check(Rules.watched_tiles(play(room, "ud"), play(room, "ud").enemies[0]).is_empty(), "sees nothing until then")


func test_a_backstab_takes_a_hit_and_it_turns_on_you(t) -> void:
	var state := RoomParser.parse("..E\nS..\nB..\n...")
	state.enemies[0].facing = Vector2i.DOWN
	state.enemies[0].stuck = 3
	state = Rules.step(state, Vector2i.DOWN)
	var bull := state.enemies[0]
	t.check(bull.hits == 2 and state.hurt == {0: Vector2i(0, 2)} and state.beaten.is_empty(), "one hit less")
	t.check(bull.pos == Vector2i(0, 2) and state.hero == Vector2i(0, 1), "both stay where they are")
	t.check(bull.stuck == 0 and bull.facing == Vector2i.UP and bull.mode == LOWERED, "about to charge you")
	t.check(Rules.step(state, Rules.WAIT).status == RoomState.Status.DEAD, "so you can't stay")
	var aside := Rules.step(state, Vector2i.RIGHT)
	t.check(aside.status == RoomState.Status.PLAYING and aside.enemies[0].pos == Vector2i(0, 0), "but have time to step aside")


func test_a_dash_hits_it_once(t) -> void:
	var state := RoomParser.parse("S..E\nB...\n....")
	state.stride = 2
	state.enemies[0].facing = Vector2i.DOWN
	state = Rules.step(state, Vector2i.DOWN)
	t.check(state.enemies[0].hits == 2 and state.hero == Vector2i(0, 0), "and stops there")


func test_spikes_hit_it_too(t) -> void:
	var state := play("E....\nB...x\n#..S.", "uu")
	t.check(state.enemies[0].hits == 2 and state.hurt.has(0) and state.enemies[0].pos == Vector2i(4, 1), "where it is stuck")
	t.check(play("E....\nB...x\n#..S.", "uuww").enemies[0].hits == 2, "once each time they rise")


func test_the_gate_opens_when_it_is_beaten(t) -> void:
	var state := RoomParser.parse("E=S\n#.B")
	t.check(Rules.is_closed(state, Vector2i(1, 0)), "closed")
	state.enemies[0].hits = 1
	state = Rules.step(state, Vector2i.DOWN)
	t.check(state.enemies.is_empty() and not Rules.is_closed(state, Vector2i(1, 0)), "open")
	t.check(state.status == RoomState.Status.PLAYING, "without harm")


func test_the_solver_tells_its_states_apart(t) -> void:
	var state := RoomParser.parse("SE.B")
	var other := state.copy()
	t.check(other.key() == state.key(), "a copy is the same")
	other.enemies[0].stuck = 2
	t.check(other.key() != state.key() and state.enemies[0].stuck == 0, "stuck matters")
	other = state.copy()
	other.enemies[0].hits = 1
	t.check(other.key() != state.key(), "and so do its hits")
