extends "res://tests/helper.gd"
## The stars of a room, and which rooms they open.


func test_goals(t) -> void:
	for number: int in Stars.GOALS:
		var goal: RoomGoal.Kind = Stars.GOALS[number]
		var start := load_room(number)
		var found := _fewest(start, goal)
		var fewest := BestTurns.tell(start)
		t.check(str(found[0]) == str(Stars.GOAL_TURNS.get(number, fewest)), "room %d: the fewest turns with the goal: %d" % [number, found[0]])
		t.check(not Stars.GOAL_TURNS.has(number) or found[0] > int(fewest), "room %d: listed only if it takes longer" % number)
		t.check(found[1] > 0, "room %d: you can also miss it" % number)


## The fewest turns to get out with the goal met, and with it missed. 0 if that can't be done.
func _fewest(start: RoomState, goal: RoomGoal.Kind) -> Array[int]:
	var found: Array[int] = [0, 0]
	var ways := {}
	var level: Array = [[start, start.key(), 0]]
	var seen := {[start.key(), 0]: true}
	var turn := 1
	while not level.is_empty() and found.has(0):
		var later := []
		var i := 0
		while i < level.size():
			var from: Array = level[i]
			i += 1
			if not ways.has(from[1]):
				ways[from[1]] = Solver.ways_on(from[0])
			for way: Array in ways[from[1]]:
				var to: RoomState = way[1]
				var missed := int(from[2] == 1 or RoomGoal.breaks(goal, from[0], to))
				if to.status == RoomState.Status.WON:
					if found[missed] == 0:
						found[missed] = turn
				elif way[0].kind == HeroAction.Kind.SHADOW_STEP:
					# Takes no turn.
					if not seen.has([way[2], missed]):
						seen[[way[2], missed]] = true
						level.append([to, way[2], missed])
				else:
					later.append([to, way[2], missed])
		level = []
		for one: Array in later:
			if not seen.has([one[1], one[2]]):
				seen[[one[1], one[2]]] = true
				level.append(one)
		turn += 1
	return found


## Room 27 can be left in 12 turns, but killing both takes 18.
func test_a_goal_has_its_own_fastest(t) -> void:
	var start := load_room(27)
	var session := RoomSession.new(start)
	for action in Solver.solve(start):
		session.perform(action)
	t.check(session.turns() == 12 and Stars.earned(27, session) == Stars.FINISH | Stars.SHORTEST, "the fastest way out misses the goal")
	var way := _way_with(start, RoomGoal.Kind.KILL_ALL)
	session = RoomSession.new(start)
	for action in way:
		session.perform(action)
	t.check(session.turns() == 18 and Stars.earned(27, session) == 7, "the fastest way that kills all earns every star")
	t.check(Stars.tell(27, "12") == "Fastest: 12 turns\nMassacre: 18 turns", "and it tells both")
	session = RoomSession.new(start)
	session.act(Rules.WAIT)
	for action in Solver.solve(session.state):
		session.perform(action)
	t.check(Stars.earned(27, session) == Stars.FINISH, "a slower one only the first")


## A shortest way out that meets the goal, for a room without shadow steps.
func _way_with(start: RoomState, goal: RoomGoal.Kind) -> Array[HeroAction]:
	var ways: Array = [[start, [] as Array[HeroAction]]]
	var seen := {start.key(): true}
	var i := 0
	while i < ways.size():
		var from: Array = ways[i]
		i += 1
		for way: Array in Solver.ways_on(from[0]):
			if RoomGoal.breaks(goal, from[0], way[1]) or seen.has(way[2]) and way[1].status != RoomState.Status.WON:
				continue
			var done: Array[HeroAction] = from[1].duplicate()
			done.append(way[0])
			if way[1].status == RoomState.Status.WON:
				return done
			seen[way[2]] = true
			ways.append([way[1], done])
	return []


func test_what_a_run_earns(t) -> void:
	var start := load_room(16)
	var session := RoomSession.new(start)
	for action in Solver.solve(start):
		session.perform(action)
	t.check(Stars.earned(16, session) & 3 == 3, "the shortest way earns the first two")
	session.restart()
	session.act(Rules.WAIT)
	t.check(session.run().size() == 2 and session.start() == start, "the run so far")
	session.undo()
	t.check(session.run().size() == 1, "without what was undone")
	var slow := RoomSession.new(RoomParser.parse("S.E"))
	for way in [Rules.WAIT, Vector2i.RIGHT, Vector2i.RIGHT]:
		slow.act(way)
	t.check(Stars.earned(5, slow) == Stars.FINISH, "one for getting out")
	t.check(Stars.earned(1, slow) == Stars.FINISH and Stars.of(1).size() == 1 and Stars.how_many(2) == 1, "the first two rooms have one star")
	t.check(Stars.of(16).size() == 3 and Stars.of(5).size() == 2, "three only where there is a goal")


func test_paths(t) -> void:
	var stars: Dictionary[int, int] = {}
	t.check(Floors.is_open(1, stars) and not Floors.is_open(2, stars), "you start with one room")
	# Along the main path alone, with as few stars as can be.
	for number in Floors.order():
		if Floors.SIDE.has(number):
			t.check(not Tutorial.teaches(number), "room %d teaches nothing" % number)
			t.check(Floors.is_open(number, stars) == (Floors.SIDE[number] == 0), "room %d opens on the way, or wants more stars" % number)
			continue
		if Floors.is_boss(number):
			t.check(not Floors.is_open(number, stars), "boss %d wants a side room" % number)
			var side: Array = Floors.rooms(Floors.of(number)).filter(func(room: int) -> bool:
				return Floors.SIDE.has(room) and Floors.is_open(room, stars))
			t.check(side.size() >= 2, "with a choice of them: %s" % [side])
			t.check(Floors.onward(side[0], stars) == number, "and after it comes the boss")
			stars[side[0]] = Stars.FINISH
		t.check(Floors.is_open(number, stars), "room %d is open once you get there" % number)
		stars[number] = Stars.FINISH
	t.check(Floors.next(Floors.order()[-1]) == 0, "nothing after the last boss")
	for number: int in Floors.SIDE:
		if Floors.SIDE[number] > 0:
			var most := 0
			for before in Floors.order():
				if Floors.is_before(before, number):
					most += Stars.how_many(before)
			t.check(most >= Floors.SIDE[number] + 5, "but can be opened when you pass it: %d" % most)


func test_stars_are_kept(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	Progress.add_stars("rogue", 9, Stars.FINISH)
	Progress.add_stars("rogue", 9, Stars.GOAL)
	Progress.add_stars("rogue", 9, Stars.FINISH)
	var stars := Progress.stars("rogue")
	t.check(stars == ({9: Stars.FINISH | Stars.GOAL} as Dictionary[int, int]), "from different runs together: %s" % stars)
	t.check(Floors.total(stars) == 2 and Progress.stars("two_tiles").is_empty(), "each character has its own")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
