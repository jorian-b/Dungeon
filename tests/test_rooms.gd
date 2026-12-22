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


func test_nobody_stares_at_a_wall(t) -> void:
	for number in range(1, 16):
		var room := load_room(t, number)
		for enemy in room.enemies:
			var to := enemy.pos + enemy.facing
			var open: bool = Rect2i(Vector2i.ZERO, room.size).has_point(to) and not room.walls.has(to)
			t.check(open, "room %d: enemy at %s" % [number, enemy.pos])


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
	for enemy in room.enemies:
		var easier := room.copy()
		easier.enemies = easier.enemies.filter(func(e: EnemyState) -> bool: return e.id != enemy.id)
		var saved := Solver.solve(room).size() - Solver.solve(easier).size()
		if enemy.kind == HUNTER:
			t.check(saved > 0, "the hunter is in the way")
		else:
			t.check(saved == 0, "the patrol leaves the shortest path alone")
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


func test_nobody_sees_you_at_the_start(t) -> void:
	for number in range(1, 16):
		var room := load_room(t, number)
		for enemy in room.enemies:
			t.check(not room.hero in Rules.watched_tiles(room, enemy), "room %d: seen from %s" % [number, enemy.pos])


## Patrols repeat themselves well within this many turns.
func test_no_enemy_dies_by_itself(t) -> void:
	for number in range(1, 16):
		var room := load_room(t, number)
		var enemies := room.enemies.size()
		for i in 48:
			room = Rules.step(room, Rules.WAIT)
			if room == null:
				break
		t.check(room != null and room.enemies.size() == enemies, "room %d, while you wait at the start" % number)


## Skills only ever grow: none, then distract, then distract and shadow step.
func test_skills_are_never_taken_away(t) -> void:
	for number in range(1, 16):
		var room := load_room(t, number)
		t.check(room.distracts == (1 if number >= 7 else 0), "distract in room %d" % number)
		t.check(room.shadow_steps == (1 if number >= 11 else 0), "shadow step in room %d" % number)


func test_room_07_distract(t) -> void:
	check_ability_room(t, 7)


func test_room_08_distract_patrol(t) -> void:
	check_ability_room(t, 8)
	check_doomed(t, 8)


func test_room_09_distract_hunters(t) -> void:
	check_ability_room(t, 9)
	check_doomed(t, 9)


func test_room_10_lure_the_hunter(t) -> void:
	check_ability_room(t, 10)
	check_doomed(t, 10)
	var room := load_room(t, 10)
	t.check(room.spikes.is_empty(), "no spikes")
	t.check(not can_win_unnoticed(room), "the hunter has to chase you")
	var past_its_post := false
	for action in Solver.solve(room):
		room = Rules.perform(room, action)
		past_its_post = past_its_post or room.enemies.any(
			func(e: EnemyState) -> bool: return e.kind == EnemyState.Kind.HUNTER and e.post == room.hero)
	t.check(past_its_post, "you run past the place it left")


func test_room_11_both(t) -> void:
	check_ability_room(t, 11)
	check_doomed(t, 11)


func test_room_12_turn_the_corner(t) -> void:
	check_ability_room(t, 12)
	check_doomed(t, 12)
	var room := load_room(t, 12)
	for action in Solver.solve(room):
		if action.kind == HeroAction.Kind.SHADOW_STEP:
			t.check(room.enemies.any(func(e: EnemyState) -> bool: return e.mode == EnemyState.Mode.LOST),
				"shadow step while a hunter has just lost you")
		room = Rules.perform(room, action)


## You can't walk over two spikes in a row, but a shadow step onto the first one gets you across.
func test_room_13_cross_double_spikes(t) -> void:
	check_ability_room(t, 13, 5, 8)
	check_doomed(t, 13)
	var room := load_room(t, 13)
	for action in Solver.solve(room):
		room = Rules.perform(room, action)
		if action.kind == HeroAction.Kind.SHADOW_STEP:
			t.check(room.spikes.has(room.hero), "lands on the spikes")
		t.check(room.enemies.all(func(e: EnemyState) -> bool: return e.mode == EnemyState.Mode.CALM),
			"nobody has to chase you")


func test_room_14_lure_and_shadow_step(t) -> void:
	check_ability_room(t, 14, 8, 12)
	check_doomed(t, 14)
	var room := load_room(t, 14)
	t.check(count(room, GUARD) == 1 and room.enemies.size() == 1, "one guard")
	t.check(not can_win_unnoticed(room), "the guard has to chase you")


func test_room_15_finale(t) -> void:
	check_ability_room(t, 15, 20, 26)
	check_doomed(t, 15)
	var uses: Array[int] = []
	var solution := Solver.solve(load_room(t, 15))
	for i in solution.size():
		if solution[i].kind != HeroAction.Kind.MOVE:
			uses.append(i)
	t.check(uses.size() == 2 and uses[0] >= 5 and uses[1] - uses[0] >= 5, "skills at different moments")


## Tries every way to play that never makes an enemy leave its calm state.
func can_win_unnoticed(start: RoomState) -> bool:
	var seen := {start.key(): true}
	var queue: Array[RoomState] = [start]
	while not queue.is_empty():
		var state: RoomState = queue.pop_back()
		for action in Solver._actions(state):
			var next := Rules.perform(state, action)
			if next == null or seen.has(next.key()):
				continue
			seen[next.key()] = true
			if next.status == RoomState.Status.WON:
				return true
			if next.status == RoomState.Status.PLAYING and next.enemies.all(
					func(e: EnemyState) -> bool: return e.mode == EnemyState.Mode.CALM):
				queue.append(next)
	return false


func check_doomed(t, number: int) -> void:
	t.check(Solver.can_get_stuck(load_room(t, number)), "a bad plan can doom you")


## The room can be solved, but not if any one of its abilities is taken away.
func check_ability_room(t, number: int, least := 8, most := 20) -> void:
	var room := load_room(t, number)
	check_length(t, room, least, most)
	if room.shadow_steps > 0:
		var without := room.copy()
		without.shadow_steps = 0
		t.check(Solver.solve(without).is_empty(), "needs shadow step")
	if room.distracts > 0:
		var without := room.copy()
		without.distracts = 0
		t.check(Solver.solve(without).is_empty(), "needs distract")
