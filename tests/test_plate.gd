extends RefCounted
## The pressure plate and its gate.

const MOVES: Dictionary[String, Vector2i] = {
	"u": Vector2i.UP, "r": Vector2i.RIGHT, "d": Vector2i.DOWN, "l": Vector2i.LEFT, "w": Vector2i.ZERO,
}
const DEAD := RoomState.Status.DEAD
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
	t.check(play("So.=E", "rrr") == null, "it closes when you step off")
	t.check(play("S.=E\nr.o#", "rr") == null, "the patrol is not there yet")
	t.check(play("S.=E\nr.o#", "rwrr").status == RoomState.Status.WON, "a patrol holds it open")


func test_it_knocks_out_whoever_is_in_it(t) -> void:
	t.check(play("So=.E", "rr").status == DEAD, "you, when you step off the plate into it")
	# The patrol steps on, turns around and steps off.
	var patrol := "S.=.E\nr.o##"
	t.check(play(patrol, "rwr").status == RoomState.Status.PLAYING, "not while the patrol is on the plate")
	var s := play(patrol, "rwrw")
	t.check(s.status == DEAD and s.caught_by < 0, "you, when the patrol steps off")
	t.check(play(patrol, "rwrr").status == RoomState.Status.PLAYING, "unless you are out in time")
	s = play("So=<E", "rl")
	t.check(s.enemies.is_empty() and s.beaten.has(0), "an enemy, when you step off")
	t.check(s.status == RoomState.Status.PLAYING, "and you are safe")


func test_a_shadow_step_off_the_plate_closes_it(t) -> void:
	var s := RoomParser.parse("So=.E\n.....\n.R...\n\nshadow_step 1")
	s = Rules.step(s, Vector2i.RIGHT)
	s.enemies.append(s.enemies[0].copy())
	s.enemies[1].id = 1
	s.enemies[1].pos = Vector2i(2, 0)
	s = Rules.perform(s, HeroAction.shadow_step(0))
	t.check(s.enemies.size() == 1 and s.beaten.has(1), "on the enemy in the gate")


func test_the_warning_before_it_closes(t) -> void:
	var patrol := "S.=.E\nr.o##"
	t.check(Rules.deadly_gates(play(patrol, "")).is_empty(), "closed")
	t.check(Rules.deadly_gates(play(patrol, "rw")).is_empty(), "the patrol turns around first")
	t.check(Rules.deadly_gates(play(patrol, "rwr")) == ([Vector2i(2, 0)] as Array[Vector2i]), "it is about to step off")
	t.check(Rules.deadly_gates(play("So=.E", "r")) == ([Vector2i(2, 0)] as Array[Vector2i]), "you would step off yourself")
	t.check(Rules.deadly_gates(play("So.=E", "r")).is_empty(), "not when you are too far away to do so")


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


func test_a_dash_off_the_plate_is_no_quicker(t) -> void:
	var s := play("S.o=.\n....E\n\nhero two_tiles", "rr")
	t.check(s.status == DEAD and s.hero == Vector2i(3, 0), "it still catches him in the gate")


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
	game.start_room(RoomParser.parse("So=.E\n....."))
	await game.act(Vector2i.RIGHT)
	var marks := RoomView._marks(game.session.state)
	t.check(marks.has(Vector3i(2, 0, RoomView.Mark.WARNING)), "a skull on the gate next to you")
	await game.act(Vector2i.RIGHT)
	while game.view.busy:
		await t.process_frame
	t.check(is_equal_approx(game.view._hero.position.y, DungeonArt.GATE_TOP), "the gate lifts you up")
	game.undo()
	while game.view.is_rewinding():
		await t.process_frame
	t.check(is_zero_approx(game.view._hero.position.y), "and undo puts you down again")
	game.free()
