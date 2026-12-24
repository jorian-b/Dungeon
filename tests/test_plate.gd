extends RefCounted
## The pressure plate and its gate.

const MOVES: Dictionary[String, Vector2i] = {
	"u": Vector2i.UP, "r": Vector2i.RIGHT, "d": Vector2i.DOWN, "l": Vector2i.LEFT, "w": Vector2i.ZERO,
}
const CALM := EnemyState.Mode.CALM
const CHASING := EnemyState.Mode.CHASING


## Null as soon as a move is refused.
func play(room: String, moves: String) -> RoomState:
	var state := RoomParser.parse(room)
	for move in moves:
		state = Rules.step(state, MOVES[move]) if state != null else null
	return state


func test_it_is_open_while_someone_stands_on_the_plate(t) -> void:
	t.check(play("S=..E\n....o", "r") == null, "closed, it is a wall")
	t.check(play("So=.E", "rr") != null, "right next to it you just slip through")
	t.check(play("So.=E", "rrr") == null, "it closes when you step off")
	t.check(play("S.=E\nr.o#", "rr") == null, "the patrol is not there yet")
	t.check(play("S.=E\nr.o#", "rwrr").status == RoomState.Status.WON, "a patrol holds it open")


func test_it_never_closes_on_anyone(t) -> void:
	var s := play("So=.E", "rrw")
	t.check(not Rules.is_closed(s, Vector2i(2, 0)), "stays open around you")
	t.check(Rules.is_closed(Rules.step(s, Vector2i.RIGHT), Vector2i(2, 0)), "and closes behind you")


func test_a_closed_gate_blocks_the_view(t) -> void:
	t.check(play("S=<.E\n....o", "w").enemies[0].mode == CALM, "closed")
	var s := play("So=<E", "r")
	t.check(s.enemies[0].mode == CHASING and s.enemies[0].pos == Vector2i(2, 0), "open, it sees you and comes")


func test_enemies_at_a_closed_gate(t) -> void:
	var turned := play("r=..\nS.oE", "w").enemies[0]
	t.check(turned.pos == Vector2i.ZERO and turned.facing == Vector2i.LEFT, "a patrol turns around")
	var hunter := play("o.=.<\nS..#E", "ud").enemies[0]
	t.check(hunter.mode == CALM and hunter.pos == Vector2i(3, 0), "a hunter gives up when it closes before it")
	hunter = play("o.=.<\nS..#E", "udww").enemies[0]
	t.check(hunter.pos == hunter.post and hunter.facing == Vector2i.LEFT, "and goes home")
	var shut_out := RoomParser.parse("<.=..\n####.\nSo..E")
	shut_out.enemies[0].pos = Vector2i(3, 0)
	shut_out.enemies[0].facing = Vector2i.RIGHT
	t.check(Rules.step(shut_out, Rules.WAIT).enemies[0].pos == Vector2i(3, 0), "without a way home it waits")


func test_a_dash_reaches_the_gate_from_the_plate(t) -> void:
	var s := play("S.o=.\n....E\n\nhero two_tiles", "rr")
	t.check(s != null and s.hero == Vector2i(4, 0), "through it in one go")


func test_the_warning_counts_on_you_holding_the_gate(t) -> void:
	var s := play("r.=.E\nSo###", "r")
	t.check(Rules.next_danger(s, s.enemies[0]) == Vector2i(3, 0), "the patrol will walk into the gate")


func test_a_copy_keeps_them(t) -> void:
	var s := RoomParser.parse("So.=E").copy()
	t.check(s.plates.has(Vector2i(1, 0)) and s.gates.has(Vector2i(3, 0)), "plate and gate")


func test_you_see_them_move(t) -> void:
	Progress.path = "user://test_progress.cfg"
	var game: Node = load("res://scenes/main.tscn").instantiate()
	t.root.add_child(game)
	await t.process_frame
	game.start_room(RoomParser.parse("So.=E\n....."))
	var plate: Node3D = game.view._lids[Vector2i(1, 0)]
	var gate: Node3D = game.view._lids[Vector2i(3, 0)]
	t.check(plate.position.y > 0.0 and gate.position.y == 0.0, "the plate is up and the gate is closed")
	await game.act(Vector2i.RIGHT)
	while game.view.busy:
		await t.process_frame
	t.check(is_zero_approx(plate.position.y) and gate.position.y < -0.4, "both go down")
	await game.act(Vector2i.RIGHT)
	while game.view.busy:
		await t.process_frame
	t.check(plate.position.y > 0.0 and is_zero_approx(gate.position.y), "and come up again")
	game.undo()
	while game.view.is_rewinding():
		await t.process_frame
	t.check(game.view._lids[Vector2i(3, 0)].position.y < -0.4, "undo opens it")
	game.free()
