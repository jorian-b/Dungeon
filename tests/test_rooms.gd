extends RefCounted
## Every numbered room, checked with the solver. To add a room, add a row to LENGTHS.

## Room number: the least and most moves its shortest solution may take.
const LENGTHS: Dictionary[int, Array] = {
	1: [5, 10], 2: [6, 14], 3: [7, 18], 4: [7, 18], 5: [7, 16], 6: [10, 22], 7: [8, 20], 8: [8, 20],
	9: [8, 22], 10: [8, 20], 11: [8, 20], 12: [8, 20], 13: [5, 8], 14: [8, 12], 15: [20, 26],
}
## In the first rooms, and in room 7, you can always still win.
const FORGIVING: Array[int] = [1, 2, 3, 4, 7]

var _solutions: Dictionary[int, Array] = {}


func load_room(number: int) -> RoomState:
	return RoomParser.parse(FileAccess.get_file_as_string("res://rooms/%02d.txt" % number))


func solution(number: int) -> Array:
	if not _solutions.has(number):
		_solutions[number] = Solver.solve(load_room(number))
	return _solutions[number]


func test_solver(t) -> void:
	var one := Solver.solve(RoomParser.parse("SE"))
	t.check(one.size() == 1 and one[0].direction == Vector2i.RIGHT, "one move")
	t.check(Solver.solve(RoomParser.parse("S#E")).is_empty(), "no way through")
	t.check(not Solver.can_get_stuck(RoomParser.parse("S.E")), "always a way out")


## See "Placing enemies" in docs/design.md.
func test_every_room_follows_the_rules(t) -> void:
	for number in LENGTHS:
		var name := "room %d: " % number
		var room := load_room(number)
		t.check(room != null and room.size == Vector2i(5, 7), name + "5 by 7 " + RoomParser.last_error)
		t.check(room.distracts == (1 if number >= 7 else 0), name + "distract from room 7 on")
		t.check(room.shadow_steps == (1 if number >= 11 else 0), name + "shadow step from room 11 on")
		for enemy in room.enemies:
			var to := enemy.pos + enemy.facing
			t.check(Rect2i(Vector2i.ZERO, room.size).has_point(to) and not room.walls.has(to),
				name + "nobody stares at a wall")
			t.check(not room.hero in Rules.watched_tiles(room, enemy), name + "nobody sees you at the start")
		# Patrols repeat themselves well within this many turns.
		var later := room
		for i in 48:
			later = Rules.step(later, Rules.WAIT) if later != null else null
		t.check(later != null and later.enemies.size() == room.enemies.size(), name + "nobody dies by itself")


func test_every_room_can_be_solved(t) -> void:
	for number in LENGTHS:
		var name := "room %d: " % number
		var room := load_room(number)
		var length := solution(number).size()
		t.check(length >= LENGTHS[number][0] and length <= LENGTHS[number][1], name + "takes %d moves" % length)
		for skill: String in ["distracts", "shadow_steps"]:
			if room.get(skill) > 0:
				var without := room.copy()
				without.set(skill, 0)
				t.check(Solver.solve(without).is_empty(), name + "needs its " + skill)
		if not number in FORGIVING:
			t.check(can_be_doomed(room), name + "a bad plan can doom you")


func test_room_02_needs_the_backstab(t) -> void:
	var room := load_room(2)
	# The square it watches is as good as a wall while it stands there.
	room.walls[room.enemies[0].pos] = true
	room.walls[room.enemies[0].pos + room.enemies[0].facing] = true
	room.enemies.clear()
	t.check(Solver.solve(room).is_empty(), "no way around the guard")


func test_room_06_patrol_leaves_the_shortest_path_alone(t) -> void:
	var room := load_room(6)
	room.enemies = room.enemies.filter(func(e: EnemyState) -> bool: return e.kind != EnemyState.Kind.PATROL)
	t.check(Solver.solve(room).size() == solution(6).size(), "as long without it")


func test_rooms_10_and_14_need_a_chase(t) -> void:
	for number: int in [10, 14]:
		t.check(not can_win_unnoticed(load_room(number)), "room %d" % number)


func test_room_13_crosses_the_double_spikes(t) -> void:
	var room := load_room(13)
	for action: HeroAction in solution(13):
		room = Rules.perform(room, action)
		if action.kind == HeroAction.Kind.SHADOW_STEP:
			t.check(room.spikes.has(room.hero), "shadow steps onto the first spikes")


## Searching every way to play is slow, so in rooms with distract it looks for a direction to waste it in.
func can_be_doomed(room: RoomState) -> bool:
	if room.distracts == 0:
		return Solver.can_get_stuck(room)
	for direction: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var wasted := Rules.perform(room, HeroAction.distract(direction))
		if wasted.status == RoomState.Status.PLAYING and Solver.solve(wasted).is_empty():
			return true
	return false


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
