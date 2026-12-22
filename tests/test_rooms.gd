extends RefCounted

const GUARD := EnemyState.Kind.GUARD
const PATROL := EnemyState.Kind.PATROL
const HUNTER := EnemyState.Kind.HUNTER


func test_solver_shortest(t) -> void:
	var solution := Solver.solve(RoomParser.parse("SE"))
	t.check(solution.size() == 1 and solution[0].direction == Vector2i.RIGHT, "one move")
	t.check(Solver.solve(RoomParser.parse("S#E")).is_empty(), "no way through")


func test_solver_can_get_stuck(t) -> void:
	t.check(not Solver.can_get_stuck(RoomParser.parse("S.E")), "always a way out")
	t.check(Solver.can_get_stuck(RoomParser.parse("S#E")), "no way out")


func test_room_01_guard(t) -> void:
	var room := load_room(t, 1)
	t.check(count(room, GUARD) == 1 and room.enemies.size() == 1, "one guard")
	check_length(t, room, 5, 10)


func test_room_02_backstab(t) -> void:
	var room := load_room(t, 2)
	t.check(count(room, GUARD) == 1 and room.enemies.size() == 1, "one guard")
	check_length(t, room, 6, 14)
	var blocked := room.copy()
	blocked.walls = room.walls.duplicate()
	blocked.walls[room.enemies[0].pos] = true
	blocked.enemies.clear()
	t.check(Solver.solve(blocked).is_empty(), "needs the backstab")


func test_room_03_patrol(t) -> void:
	var room := load_room(t, 3)
	t.check(count(room, PATROL) == 1 and room.enemies.size() == 1, "one patrol")
	check_length(t, room, 7, 18)
	check_danger_matters(t, room)


func test_room_04_spikes(t) -> void:
	var room := load_room(t, 4)
	t.check(room.enemies.is_empty() and room.spikes.size() >= 2, "only spikes")
	check_length(t, room, 7, 18)
	check_danger_matters(t, room)


func test_room_05_hunter(t) -> void:
	var room := load_room(t, 5)
	t.check(count(room, HUNTER) == 1 and room.enemies.size() == 1, "one hunter")
	check_length(t, room, 7, 16)
	check_danger_matters(t, room)
	t.check(Solver.can_get_stuck(room), "a bad plan can doom you")


func test_room_06_everything(t) -> void:
	var room := load_room(t, 6)
	t.check(count(room, HUNTER) == 1 and room.enemies.size() == 2, "a hunter and one other enemy")
	t.check(room.spikes.size() >= 1, "spikes")
	check_length(t, room, 10, 22)
	check_danger_matters(t, room)
	t.check(Solver.can_get_stuck(room), "a bad plan can doom you")


func load_room(t, number: int) -> RoomState:
	var room := RoomParser.parse(FileAccess.get_file_as_string("res://rooms/%02d.txt" % number))
	t.check(room != null, "parses: " + RoomParser.last_error)
	if room != null:
		t.check(room.size == Vector2i(5, 7), "5 by 7")
	return room


func count(room: RoomState, kind: EnemyState.Kind) -> int:
	return room.enemies.filter(func(e: EnemyState) -> bool: return e.kind == kind).size()


func check_length(t, room: RoomState, least: int, most: int) -> void:
	var length := Solver.solve(room).size()
	t.check(length >= least and length <= most, "solution takes %d moves" % length)


func check_danger_matters(t, room: RoomState) -> void:
	var harmless := room.copy()
	harmless.enemies.clear()
	harmless.spikes = {}
	t.check(Solver.solve(room).size() > Solver.solve(harmless).size(), "danger makes it longer")


func test_room_07_shadow_step(t) -> void:
	check_ability_room(t, 7, 1, 0)


func test_room_08_distract(t) -> void:
	check_ability_room(t, 8, 0, 1)


func test_room_09_shadow_step_past_hunter(t) -> void:
	check_ability_room(t, 9, 1, 0)


func test_room_10_distract_patrol(t) -> void:
	check_ability_room(t, 10, 0, 1)


func test_room_11_both(t) -> void:
	check_ability_room(t, 11, 1, 1)


func test_room_12_finale(t) -> void:
	check_ability_room(t, 12, 1, 1)


## The room can be solved, but not if any one of its abilities is taken away.
func check_ability_room(t, number: int, shadow_steps: int, distracts: int) -> void:
	var room := load_room(t, number)
	t.check(room.shadow_steps == shadow_steps and room.distracts == distracts, "the right kit")
	check_length(t, room, 8, 20)
	if shadow_steps > 0:
		var without := room.copy()
		without.shadow_steps = 0
		t.check(Solver.solve(without).is_empty(), "needs shadow step")
	if distracts > 0:
		var without := room.copy()
		without.distracts = 0
		t.check(Solver.solve(without).is_empty(), "needs distract")
	# Rooms 7 and 8 only introduce an ability.
	if number >= 9:
		t.check(Solver.can_get_stuck(room), "a bad plan can doom you")
