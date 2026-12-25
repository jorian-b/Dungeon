extends RefCounted
## Every numbered room, checked with the solver. To add a room, add a row to LENGTHS.

const RoomCheck := preload("res://tools/room_check.gd")

## Room number: the least and most moves its shortest solution may take.
const LENGTHS: Dictionary[int, Array] = {
	1: [5, 10], 2: [6, 14], 3: [7, 18], 4: [7, 18], 5: [7, 16], 6: [10, 22], 7: [8, 20], 8: [8, 20],
	9: [8, 22], 10: [8, 20], 11: [8, 20], 12: [7, 20], 13: [5, 8], 14: [8, 12], 15: [15, 20],
	16: [8, 12], 17: [12, 16], 18: [9, 13], 19: [14, 18], 20: [16, 20], 21: [16, 20],
	101: [17, 23], 102: [11, 13],
}
## In the first rooms, and in room 7, you can always still win.
const FORGIVING: Array[int] = [1, 2, 3, 4, 7]

var _solutions: Dictionary[int, Array] = {}


func load_room(number: int) -> RoomState:
	return RoomParser.parse(FileAccess.get_file_as_string("res://rooms/%02d.txt" % number))


func load_dash_room(number: int) -> RoomState:
	return RoomParser.parse(FileAccess.get_file_as_string("res://rooms/two_tiles/%d.txt" % number))


func solution(number: int) -> Array:
	if not _solutions.has(number):
		_solutions[number] = Solver.solve(load_room(number))
	return _solutions[number]


func test_solver(t) -> void:
	var one := Solver.solve(RoomParser.parse("SE"))
	t.check(one.size() == 1 and one[0].direction == Vector2i.RIGHT, "one move")
	t.check(Solver.solve(RoomParser.parse("S#E")).is_empty(), "no way through")
	t.check(not Solver.can_get_stuck(RoomParser.parse("S.E")), "always a way out")


## If this fails after changing a room, a character or a rule, run tools/count_turns.gd.
func test_the_fewest_turns_are_up_to_date(t) -> void:
	for number in LENGTHS:
		for id in Heroes.ALL:
			var room := load_room(number)
			var kit := [room.stride, room.shadow_steps, room.distracts]
			Heroes.enter(room, id)
			Heroes.equip(room, id)
			var fewest: int = BestTurns.TURNS.get(BestTurns.fingerprint(room), -2)
			t.check(fewest != -2, "room %d with %s is worked out" % [number, id])
			if kit == [room.stride, room.shadow_steps, room.distracts]:
				# A shadow step is an action, but not a turn.
				var actions := solution(number).size()
				# Against the Bell Ringer you get your shadow step back twice.
				var most := room.shadow_steps * (Rules.RINGER_HITS if number == 102 else 1)
				t.check(fewest in range(actions - most, actions + 1), "room %d: %d turns" % [number, fewest])


## Only while noise is on trial. Rooms still say distract, and every one but the Bell Ringer's can
## be won with either.
func test_rooms_with_distract_can_be_won_with_noise(t) -> void:
	for number in LENGTHS:
		var room := load_room(number)
		var distracts := room.distracts
		Heroes.swap_distract(room)
		if number == 102:
			t.check(room.distracts == 1 and room.noises == 0, "the Bell Ringer keeps distract")
		elif distracts > 0:
			t.check(room.noises == distracts and room.distracts == 0, "room %d hands out noise" % number)
			t.check(BestTurns.TURNS.get(BestTurns.fingerprint(room), -2) > 0, "room %d can be won with it" % number)


## See "Placing enemies" in docs/design.md.
func test_every_room_follows_the_rules(t) -> void:
	for number in LENGTHS:
		var name := "room %d: " % number
		var room := load_room(number)
		t.check(room != null and room.size == Vector2i(5, 7), name + "5 by 7 " + RoomParser.last_error)
		var owners := Heroes.ALL.keys().filter(func(id: String) -> bool: return number in Heroes.ALL[id].rooms)
		t.check(owners.size() == 1, name + "made for one character")
		var own := room.copy()
		Heroes.enter(own, owners[0])
		Heroes.equip(own, owners[0])
		t.check(own.key() == room.key(), name + "says what %s can do" % owners[0])
		for enemy in room.enemies:
			var to := enemy.pos + enemy.facing
			t.check(enemy.kind == EnemyState.Kind.BULL or Rect2i(Vector2i.ZERO, room.size).has_point(to) and not room.walls.has(to),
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
			t.check(RoomCheck.can_be_doomed(room), name + "a bad plan can doom you")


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


## They are set aside until that character can be chosen.
func test_the_rooms_for_who_dashes(t) -> void:
	for number in range(1, 4):
		var made := load_dash_room(number)
		t.check(made.hero_id == "two_tiles" and Solver.solve(made).size() in range(9, 20), "room %d can be won" % number)
	var walking := load_dash_room(1)
	Heroes.enter(walking, "rogue")
	t.check(Solver.solve(walking).is_empty(), "without abilities, one tile at a time is not enough")
	var room := load_dash_room(1)
	t.check(RoomCheck.needs(room, RoomCheck.best(room), ["run through an enemy", "run over spikes"]).size() == 2,
		"it takes a run through an enemy and over spikes")


func test_the_rooms_with_a_plate(t) -> void:
	var needs := {
		16: ["an enemy holds the gate"], 18: ["an enemy holds the gate", "backstab"],
		19: ["an enemy holds the gate", "enemies block each other"], 20: ["an enemy holds the gate"],
		21: ["an enemy holds the gate", "enemies block each other", "shadow step first"],
	}
	for number: int in needs:
		var room := load_room(number)
		var needed := RoomCheck.needs(room, RoomCheck.best(room), needs[number])
		t.check(needed.size() == needs[number].size(), "room %d needs %s, not only %s" % [number, needs[number], needed])
	var trap := load_room(17)
	t.check(RoomCheck.uses(trap, RoomCheck.best(trap).actions, RoomCheck.PRINCIPLES["gate trap"]),
		"room 17 shows how to beat an enemy with the gate")


func test_the_boss(t) -> void:
	var room := load_room(101)
	t.check(room.enemies.size() == 1 and room.enemies[0].hits == 3 and room.spikes.is_empty(), "three hits, all by dagger")


func test_the_bell_ringer(t) -> void:
	var room := load_room(102)
	t.check(room.enemies.filter(func(enemy: EnemyState) -> bool: return enemy.is_boss()).size() == 1, "one boss")
	for ability in ["distract", "shadow_step"]:
		var less := load_room(102)
		if ability == "distract":
			less.distracts = 0
			less.kit.y = 0
		else:
			less.shadow_steps = 0
			less.kit.x = 0
		t.check(Solver.solve(less).is_empty(), "can't be beaten without %s" % ability)
	var places := {}
	var directions := {}
	for action: HeroAction in solution(102):
		var before := room
		room = Rules.perform(room, action)
		for id: int in room.hurt.keys() + room.beaten.keys():
			for enemy in before.enemies:
				if enemy.id == id and enemy.is_boss():
					places[enemy.pos] = true
					directions[action.direction] = true
	t.check(places.size() == 3 and directions.size() == 3, "every hit is somewhere else and from another side")


func test_room_13_crosses_the_double_spikes(t) -> void:
	var room := load_room(13)
	for action: HeroAction in solution(13):
		room = Rules.perform(room, action)
		if action.kind == HeroAction.Kind.SHADOW_STEP:
			t.check(room.spikes.has(room.hero), "shadow steps onto the first spikes")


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
