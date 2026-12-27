extends "res://tests/helper.gd"
## The stars of a room, and which rooms they open.


func test_goals(t) -> void:
	for number: int in Stars.GOALS:
		var start := load_room(number)
		for goal: RoomGoal.Kind in Stars.GOALS[number]:
			var name := "room %d, %s: " % [number, Stars.NAMES[goal]]
			var found := _fewest(start, goal)
			t.check(found[0] > 0, name + "it can be done")
			t.check(found[1] > 0, name + "you can also miss it")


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


## Stars are kept per room number, so this needs a room of the game: 27, where killing both takes
## longer than getting out. How many turns either takes is the room's business, not this test's.
func test_only_the_shortest_way_is_the_fastest(t) -> void:
	var start := load_room(27)
	var session := RoomSession.new(start)
	for action in Solver.solve(start):
		session.perform(action)
	var fewest := session.turns()
	t.check(Stars.earned(27, session) == Stars.FINISH | Stars.SHORTEST, "the fastest way out misses the goal")
	t.check(not RoomGoal.is_met(RoomGoal.Kind.ONLY_DAGGER, session.run()), "a backstabber leaves nobody alive")
	var way := _way_with(start, RoomGoal.Kind.KILL_ALL)
	session = RoomSession.new(start)
	for action in way:
		session.perform(action)
	t.check(session.turns() > fewest and Stars.earned(27, session) == Stars.FINISH | Stars.GOAL, "the fastest way that kills all only earns the goal")
	t.check(RoomGoal.is_met(RoomGoal.Kind.ONLY_DAGGER, session.run()), "all of them with the dagger")
	var spiked := RoomSession.new(example("many_states"))
	for action in _way_with(example("many_states"), RoomGoal.Kind.KILL_ALL):
		spiked.perform(action)
	t.check(RoomGoal.is_met(RoomGoal.Kind.KILL_ALL, spiked.run()) and not RoomGoal.is_met(RoomGoal.Kind.ONLY_DAGGER, spiked.run()), "spikes are no dagger")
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
	for number in Floors.order():
		if not Stars.ONLY_FINISH.has(number):
			t.check(Stars.of(number).size() == 2 + Stars.GOALS.get(number, []).size(), "room %d: two, and one for each goal" % number)


func test_two_goals(t) -> void:
	for number: int in Stars.GOALS:
		t.check(Stars.GOALS[number].size() == 1 or Floors.SIDE.has(number), "room %d: four stars only in a side room" % number)
	t.check(Stars.of(9).size() == 4 and Stars.possible(9) == 15 and Stars.count(15) == 4, "a star for each")
	var start := load_room(9)
	var got := 0
	for goal: RoomGoal.Kind in Stars.GOALS[9]:
		var session := RoomSession.new(start)
		for action in _way_with(start, goal):
			session.perform(action)
		var run := Stars.earned(9, session)
		t.check(Stars.count(run) >= 2, "one run earns at least one of them: %d" % run)
		got |= run
	t.check(got == Stars.possible(9), "together they earn them all")
	t.check(Stars.of(9, "21")[1][1] == "21 turns", "and it says how few turns it takes")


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
