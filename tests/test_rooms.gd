extends "res://tests/helper.gd"
## Every numbered room and boss, checked with the solver. New rooms are included by themselves. If a
## room needs a trick, add it to NEEDS.

const RoomCheck := preload("res://tools/room_check.gd")

## In these rooms you can always still win.
const FORGIVING: Array[int] = [1, 2, 3, 4, 7, 25, 26, 44]
## Room number: the principles from RoomCheck without which it can't be won.
const NEEDS: Dictionary[int, Array] = {
	2: ["backstab"], 4: ["cross spikes"], 5: ["lure"], 10: ["lure"],
	13: ["shadow step onto spikes"], 14: ["shadow step to a lured enemy"], 15: ["shadow step first", "noise trap"],
	25: ["backstab"], 26: ["cross spikes"], 27: ["lure", "backstab"], 28: ["spike trap"], 42: ["backstab", "cross spikes"], 43: ["cross spikes", "lure"],
	44: ["shadow step while distracted"], 45: ["backstab", "hide behind an enemy"],
	29: ["shadow step onto spikes"], 31: ["shadow step first", "spike trap"], 32: ["hide behind an enemy"],
	33: ["an enemy holds the gate", "enemies block each other"], 34: ["an enemy holds the gate"], 35: ["noise trap"],
	36: ["noise holds the gate"], 37: ["shadow step into a gate"], 38: ["an enemy holds the gate", "gate trap"],
	39: ["an enemy holds the gate", "shadow step first"], 40: ["chased by a lured guard", "an enemy holds the gate"],
	41: ["shadow step first", "chased by a lured guard", "an enemy holds the gate"],
	17: ["an enemy holds the gate"], 18: ["an enemy holds the gate", "backstab"],
	19: ["an enemy holds the gate", "enemies block each other"], 20: ["an enemy holds the gate"],
	21: ["an enemy holds the gate", "shadow step first"],
	46: ["backstab", "gate trap", "an enemy holds the gate"], 47: ["an enemy holds the gate"],
	48: ["backstab", "cross spikes", "spike trap", "an enemy holds the gate"],
	49: ["shadow step to a lured enemy", "hide behind an enemy", "gate trap", "an enemy holds the gate"],
	50: ["noise holds the gate"], 51: ["lure", "an enemy holds the gate"], 52: ["lure"], 53: ["shadow step to a lured enemy"], 54: ["lure"],
}
## These show a principle in their shortest solution, but there is another way.
const SHOWS: Dictionary[int, String] = {6: "spike trap", 12: "shadow step while distracted", 16: "gate trap", 31: "noise trap"}


func test_solver(t) -> void:
	var one := Solver.solve(RoomParser.parse("SE"))
	t.check(one.size() == 1 and one[0].direction == Vector2i.RIGHT, "one move")
	t.check(Solver.solve(RoomParser.parse("S#E")).is_empty(), "no way through")
	t.check(not Solver.can_get_stuck(RoomParser.parse("S.E")), "always a way out")


# One test per floor and per boss, so that several processes can share the work.
func test_floor_1(t) -> void:
	check_rooms(t, Floors.rooms(1))


func test_floor_2_first_half(t) -> void:
	check_rooms(t, Floors.rooms(2).slice(0, 8))


func test_floor_2_second_half(t) -> void:
	check_rooms(t, Floors.rooms(2).slice(8))


func test_floor_3(t) -> void:
	check_rooms(t, Floors.rooms(3))


func test_floor_4(t) -> void:
	check_rooms(t, Floors.rooms(4))
	check_needs(t, Floors.rooms(4))


func test_the_bone_bull(t) -> void:
	check_rooms(t, [101])


func test_the_bell_ringer(t) -> void:
	var places := {}
	var directions := {}
	var room := load_room(102)
	var session := RoomSession.new(room)
	var turns := 0
	for action: HeroAction in check_rooms(t, [102]):
		session.perform(action)
		turns += int(action.kind != HeroAction.Kind.SHADOW_STEP)
		var before := room
		room = Rules.perform(room, action)
		for id: int in room.hurt.keys() + room.beaten.keys():
			for enemy in before.enemies:
				if enemy.id == id and enemy.is_boss():
					places[enemy.pos] = true
					directions[action.direction] = true
	# After a hit he faces you, so the same stab never works twice in a row.
	t.check(places.size() > 1 or directions.size() > 1, "not every hit is the same")
	t.check(session.turns() == turns, "every action but the shadow step is a turn: %d of %d" % [session.turns(), turns])


func test_the_warden(t) -> void:
	var room := load_room(103)
	var gates := {}
	var by_hero := []
	for action: HeroAction in check_rooms(t, [103]):
		var before := room
		room = Rules.perform(room, action)
		if room.broken.size() > before.broken.size():
			gates.merge(room.broken)
			by_hero.append(before.plates.has(before.hero))
	t.check(gates.size() == 3 and by_hero == [true, true, true], "three gates, and you shut each of them yourself by stepping off a plate")
	for plate: Vector2i in load_room(103).plates:
		for gate: Vector2i in load_room(103).gates:
			t.check(absi(plate.x - gate.x) + absi(plate.y - gate.y) > 1,
				"no plate lies next to a gate, or he would shut it on himself by walking off the plate")


func test_no_room_is_left_out(t) -> void:
	t.check(Floors.ROOMS.size() == 4 and Floors.BOSSES == ([101, 102, 103] as Array[int]), "a new floor or boss needs a test here")
	var files := 0
	for file in DirAccess.get_files_at("res://rooms"):
		files += int(file.ends_with(".txt"))
	t.check(files == Floors.order().size(), "every room is on a floor")


## Gives the solution of the last one.
func check_rooms(t, numbers: Array) -> Array[HeroAction]:
	var actions: Array[HeroAction] = []
	for number: int in numbers:
		var name := "room %d: " % number
		var room := load_room(number)
		t.check(room != null, name + RoomParser.last_error)
		# See "Placing enemies" in docs/design.md.
		var problems := RoomCheck.quick_problems(room)
		t.check(problems.is_empty(), name + ", ".join(problems))
		var owners := Heroes.ALL.keys().filter(func(id: String) -> bool: return number in Floors.of_hero(id))
		t.check(owners.size() == 1, name + "made for one character")
		var own := room.copy()
		Heroes.enter(own, owners[0])
		Heroes.equip(own, owners[0])
		t.check(own.key() == room.key(), name + "says what %s can do" % owners[0])
		actions = Solver.solve(room)
		t.check(not actions.is_empty(), name + "can be won")
		# A shadow step is an action, but not a turn.
		var most := room.shadow_steps
		t.check(BestTurns.TURNS.get(BestTurns.fingerprint(room), -2) in range(actions.size() - most, actions.size() + 1),
			name + "the turn counter is out of date, run tools/count_turns.gd")
		for skill: String in ["noises", "shadow_steps"]:
			if room.get(skill) > 0:
				var without := room.copy()
				without.set(skill, 0)
				t.check(Solver.solve(without).is_empty(), name + "needs its " + skill)
		if not number in FORGIVING:
			t.check(RoomCheck.can_be_doomed(room), name + "a bad plan can doom you")
		if SHOWS.has(number):
			t.check(RoomCheck.uses(room, actions, RoomCheck.PRINCIPLES[SHOWS[number]]), name + "shows " + SHOWS[number])
	return actions


func test_what_the_rooms_of_floor_1_need(t) -> void:
	check_needs(t, Floors.rooms(1))


func test_what_the_rooms_of_floor_2_need(t) -> void:
	check_needs(t, Floors.rooms(2))


# The last one takes as long as all the others together.
func test_what_the_rooms_of_floor_3_need(t) -> void:
	check_needs(t, Floors.rooms(3).slice(0, -1))


func test_what_the_last_room_needs(t) -> void:
	check_needs(t, [Floors.rooms(3).back()])


func check_needs(t, numbers: Array) -> void:
	for number: int in numbers:
		var room := load_room(number)
		var known := {}
		for name: String in NEEDS.get(number, []):
			var around := RoomCheck.best(room, RoomCheck.PRINCIPLES[name], RoomCheck.MOST_STATES, known)
			t.check(around.length == 0 and around.states < RoomCheck.MOST_STATES, "room %d needs %s" % [number, name])


## You leave every room through a side, so you come in through one too: never in the middle, and
## not from the top, where the way out is.
func test_every_room_is_entered_from_a_side(t) -> void:
	for number: int in Floors.order():
		t.check(DungeonArt.entrance_side(load_room(number)) != Vector2i.ZERO, "room %d" % number)
