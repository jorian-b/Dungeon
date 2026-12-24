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


func test_a_backstab_takes_a_hit_and_it_leaps(t) -> void:
	var state := RoomParser.parse("E.1\nS..\nB..")
	state.enemies[0].facing = Vector2i.DOWN
	state = Rules.step(state, Vector2i.DOWN)
	t.check(state.enemies[0].hits == 1 and state.hurt == {0: Vector2i(0, 2)} and state.beaten.is_empty(), "one hit less")
	t.check(state.enemies[0].pos == Vector2i(2, 0) and state.hero == Vector2i(0, 2), "leaps to its tile")


func test_it_has_as_many_hits_as_tiles_to_leap_to_and_one(t) -> void:
	t.check(RoomParser.parse("SE1B2").enemies[0].hits == 3, "three")
	t.check(RoomParser.parse("SEB").enemies[0].hits == 1, "one")
	t.check(RoomParser.parse("SEB2") == null, "a 2 without a 1")


func test_spikes_hit_it_where_it_is_stuck(t) -> void:
	var state := play("E.1..\nB...x\n#..S.", "uuw")
	t.check(state.hurt.has(0) or state.enemies[0].hits == 1, "within the time it is stuck")
	state = RoomParser.parse("E....\nB...x\n#..S1")
	state.turn = 1
	state.enemies[0].pos = Vector2i(4, 1)
	state.enemies[0].stuck = 3
	t.check(Rules.next_danger(state, state.enemies[0]) == Vector2i(4, 2), "it is about to land there")
	t.check(Rules.step(state, Vector2i.RIGHT).status == RoomState.Status.DEAD, "on top of you")
	t.check(Rules.step(state, Rules.WAIT).status == RoomState.Status.PLAYING, "or next to you")


func test_the_gate_opens_when_it_is_beaten(t) -> void:
	var state := RoomParser.parse("E=S\n#.B")
	t.check(Rules.is_closed(state, Vector2i(1, 0)), "closed")
	state = Rules.step(state, Vector2i.DOWN)
	t.check(state.enemies.is_empty() and not Rules.is_closed(state, Vector2i(1, 0)), "open")
	t.check(state.status == RoomState.Status.PLAYING, "without harm")


func test_the_solver_tells_its_states_apart(t) -> void:
	var state := RoomParser.parse("SE1B")
	var other := state.copy()
	t.check(other.key() == state.key() and other.leaps == state.leaps, "a copy is the same")
	other.enemies[0].stuck = 2
	t.check(other.key() != state.key() and state.enemies[0].stuck == 0, "stuck matters")
	other = state.copy()
	other.enemies[0].hits = 1
	t.check(other.key() != state.key(), "and so do its hits")
