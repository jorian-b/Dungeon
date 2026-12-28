extends "res://tests/helper.gd"
## The stars of a room, and which rooms they open.


## Goals are kept per room number, and 27 of the tests' own rooms has "kill all". The room played here is a tiny one,
## where killing the guard takes longer than getting out.
func test_only_the_shortest_way_is_the_fastest(t) -> void:
	var start := RoomParser.parse("S..E\n.R..")
	var shortest := Solver.solve(start)
	BestTurns.TURNS = {BestTurns.fingerprint(start): shortest.size()}
	var session := _played(start, shortest)
	t.check(Stars.earned(27, session) == Stars.FINISH | Stars.SHORTEST, "the fastest way out misses the goal")
	t.check(not RoomGoal.is_met(RoomGoal.Kind.ONLY_DAGGER, session.run()), "an assassin leaves nobody alive")
	session = _played(start, _way_with(start, RoomGoal.Kind.KILL_ALL))
	t.check(session.turns() > shortest.size() and Stars.earned(27, session) == Stars.FINISH | Stars.GOAL, "the fastest way that kills all only earns the goal")
	t.check(RoomGoal.is_met(RoomGoal.Kind.ONLY_DAGGER, session.run()), "all of them with the dagger")
	# The hunter comes for you over the spikes.
	var corridor := RoomParser.parse("S.x.<\nE####")
	var spiked := _played(corridor, _way_with(corridor, RoomGoal.Kind.KILL_ALL))
	t.check(RoomGoal.is_met(RoomGoal.Kind.KILL_ALL, spiked.run()) and not RoomGoal.is_met(RoomGoal.Kind.ONLY_DAGGER, spiked.run()), "spikes are no dagger")
	session = _played(start, [HeroAction.move(Rules.WAIT)] as Array[HeroAction])
	for action in Solver.solve(session.state):
		session.perform(action)
	t.check(Stars.earned(27, session) == Stars.FINISH, "a slower one only the first")


func _played(start: RoomState, way: Array[HeroAction]) -> RoomSession:
	var session := RoomSession.new(start)
	for action in way:
		session.perform(action)
	return session


## A shortest way out that meets the goal, for a room without shadow steps.
func _way_with(start: RoomState, goal: RoomGoal.Kind) -> Array[HeroAction]:
	var ways: Array = [[start, [] as Array[HeroAction]]]
	var seen := {start.key(): true}
	var i := 0
	while i < ways.size():
		var from: Array = ways[i]
		i += 1
		for way: Array in Solver.ways_on(from[0]):
			if RoomGoal.breaks(goal, start, from[0], way[1]) or seen.has(way[2]) and way[1].status != RoomState.Status.WON:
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
	# Room 9 has "kill all" and "no dagger". The way straight out misses the first, and the guard dies by the dagger.
	var start := RoomParser.parse("S..E\n.R..")
	BestTurns.TURNS = {BestTurns.fingerprint(start): 3}
	var got := 0
	for goal: RoomGoal.Kind in Stars.GOALS[9]:
		var run := Stars.earned(9, _played(start, _way_with(start, goal)))
		t.check(run != Stars.possible(9), "no run earns them all: %d" % run)
		t.check(Stars.count(run) >= 2, "one run earns at least one of them: %d" % run)
		got |= run
	t.check(got == Stars.possible(9), "together they earn them all")
	t.check(Stars.of(9, "21")[1][1] == "21 turns", "and it says how few turns it takes")


func test_mercy(t) -> void:
	var all := RoomParser.parse("S.E\n###\nU#U\n###\nU##")
	var one_less := all.copy()
	one_less.enemies.pop_back()
	var two_less := one_less.copy()
	two_less.enemies.pop_back()
	var mercy := RoomGoal.Kind.KILL_ONE
	t.check(RoomGoal.is_met(mercy, [all, all] as Array[RoomState]), "nobody dying is fine")
	t.check(RoomGoal.is_met(mercy, [all, one_less, one_less] as Array[RoomState]), "and so is one")
	t.check(not RoomGoal.is_met(mercy, [all, one_less, two_less] as Array[RoomState]), "but not a second one later on")
	t.check(not RoomGoal.is_met(mercy, [all, two_less] as Array[RoomState]), "or two at once")


func test_ninja(t) -> void:
	var all := RoomParser.parse("S.E\n###\nU#U\n###\nU##")
	var ninja := RoomGoal.Kind.NINJA
	t.check(RoomGoal.is_met(ninja, [all, all] as Array[RoomState]), "nobody noticed you and nobody died")
	var one_less := all.copy()
	one_less.enemies.pop_back()
	t.check(not RoomGoal.is_met(ninja, [all, one_less] as Array[RoomState]), "a kill spoils it")
	var chased := all.copy()
	chased.enemies[0].mode = EnemyState.Mode.CHASING
	t.check(not RoomGoal.is_met(ninja, [all, chased, all] as Array[RoomState]), "and so does being chased, also when it is over")
	var called := all.copy()
	called.enemies[0].mode = EnemyState.Mode.CALLED
	t.check(RoomGoal.is_met(ninja, [all, called, all] as Array[RoomState]), "an enemy that comes to look at a noise has not noticed you")


func test_tactician(t) -> void:
	var all := RoomParser.parse("S.E\n###\nU#U\n###\nU##")
	var one_less := all.copy()
	one_less.enemies.pop_back()
	var none := all.copy()
	none.enemies.clear()
	var tactician := RoomGoal.Kind.TACTICIAN
	t.check(RoomGoal.is_met(tactician, [all, all, none] as Array[RoomState]), "all three in one turn")
	t.check(not RoomGoal.is_met(tactician, [all, one_less, none] as Array[RoomState]), "not one of them before the others")
	var out := all.copy()
	out.status = RoomState.Status.WON
	t.check(not RoomGoal.is_met(tactician, [all, out] as Array[RoomState]), "and nobody may be left")


func test_puppeteer(t) -> void:
	var all := RoomParser.parse("S.E\n###\nU##")
	var none := all.copy()
	none.enemies.clear()
	var puppeteer := RoomGoal.Kind.PUPPETEER
	t.check(RoomGoal.is_met(puppeteer, [all, none] as Array[RoomState]), "it died without you")
	var stabbed := none.copy()
	stabbed.hero = all.enemies[0].pos
	t.check(not RoomGoal.is_met(puppeteer, [all, stabbed] as Array[RoomState]), "not with the dagger")
	var out := all.copy()
	out.status = RoomState.Status.WON
	t.check(not RoomGoal.is_met(puppeteer, [all, out] as Array[RoomState]), "and nobody may be left")


func test_most_wanted(t) -> void:
	var calm := RoomParser.parse("S.E\n###\nU#U")
	var one := calm.copy()
	one.enemies[0].mode = EnemyState.Mode.CHASING
	var other := calm.copy()
	other.enemies[1].mode = EnemyState.Mode.CHASING
	var both := one.copy()
	both.enemies[1].mode = EnemyState.Mode.CHASING
	var wanted := RoomGoal.Kind.MOST_WANTED
	t.check(not RoomGoal.is_met(wanted, [calm, calm] as Array[RoomState]), "it has to happen")
	t.check(RoomGoal.is_met(wanted, [calm, one, both, calm] as Array[RoomState]), "once is enough, also when it is over")
	t.check(not RoomGoal.is_met(wanted, [calm, one, other] as Array[RoomState]), "but both at the same time")
	var dead := one.copy()
	dead.enemies.pop_back()
	t.check(not RoomGoal.is_met(wanted, [calm, dead] as Array[RoomState]), "and whoever died can't be after you")


func test_a_new_goal_is_not_earned_by_an_old_one(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	Progress.add_stars("rogue", 9, Stars.possible(9))
	Stars.GONE = {9: 2}
	t.check(Stars.how_many(9) == 4 and Stars.count(Stars.possible(9)) == 4, "it still has a star for each")
	t.check(Progress.stars("rogue")[9] == Stars.FINISH | Stars.SHORTEST, "what the old goals earned is gone")
	Progress.add_stars("rogue", 9, Stars.of(9)[2][0])
	t.check(Stars.count(Progress.stars("rogue")[9]) == 3, "a new one counts")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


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
			t.check(not Floors.is_open(number, stars), "boss %d wants more stars than finishing the main path gives" % number)
			var side: Array = Floors.rooms(Floors.of(number)).filter(func(room: int) -> bool:
				return Floors.SIDE.has(room) and Floors.is_open(room, stars))
			t.check(not side.is_empty(), "which is open by then: %s" % [side])
			t.check(Floors.onward(side[0], stars) == number, "and after it comes the boss")
			stars[side[0]] = Stars.FINISH
		t.check(Floors.is_open(number, stars), "room %d is open once you get there" % number)
		stars[number] = Stars.FINISH
	t.check(Floors.next(Floors.order()[-1]) == 0, "nothing after the last boss")


func test_a_boss_wants_stars(t) -> void:
	var stars: Dictionary[int, int] = {}
	for number: int in Floors.rooms(1):
		stars[number] = Stars.FINISH
	var have := Floors.total(stars)
	Floors.BOSS_STARS = {101: have + 1}
	t.check(not Floors.is_open(101, stars), "every room done is not enough when it wants more")
	stars[3] |= Stars.SHORTEST
	t.check(Floors.is_open(101, stars), "one more star from a room you had finished opens it")
	stars.erase(28)
	stars[4] |= Stars.SHORTEST
	t.check(Floors.total(stars) == have + 1 and not Floors.is_open(101, stars), "but the room before it has to be done")
	Floors.BOSS_STARS = {101: 99}
	stars[101] = Stars.FINISH
	t.check(Floors.is_open(101, stars), "a boss you beat stays open")


func test_stars_are_kept(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	Progress.add_stars("rogue", 9, Stars.FINISH)
	Progress.add_stars("rogue", 9, Stars.GOAL)
	Progress.add_stars("rogue", 9, Stars.FINISH)
	var stars := Progress.stars("rogue")
	t.check(stars == ({9: Stars.FINISH | Stars.GOAL} as Dictionary[int, int]), "from different runs together: %s" % stars)
	t.check(Floors.total(stars) == 2 and Progress.stars("two_tiles").is_empty(), "each character has its own")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_failed_tries_are_kept(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	t.check(Hints.left("rogue", 9) == Hints.TRIES, "a hint is shut at first")
	for i in Hints.TRIES + 2:
		Progress.add_try("rogue", 9)
	t.check(Hints.left("rogue", 9) == 0 and Progress.tries("rogue", 9) == Hints.TRIES, "it opens, and the count stops there")
	t.check(Hints.left("rogue", 16) == Hints.TRIES and Hints.left("two_tiles", 9) == Hints.TRIES, "each room and character has its own")
	Progress.wipe("rogue")
	t.check(Hints.left("rogue", 9) == Hints.TRIES, "wiping shuts it again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))


func test_the_hint_is_for_the_next_star_you_lack(t) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
	var goal := Stars.bit(9, 0)
	var other := Stars.bit(9, 1)
	t.check(Hints.star(9, 0) == Stars.FINISH and Hints.text(9, Stars.FINISH) == Hints.TEXT[9], "first for getting out")
	t.check(Hints.star(9, Stars.FINISH) == goal and Hints.text(9, goal) == "Spare nobody.", "then for the first goal")
	t.check(Hints.star(9, Stars.FINISH | goal) == other and Hints.text(9, other) == "Use the spikes.", "and the second")
	t.check(Hints.star(9, Stars.FINISH | other) == goal, "whichever you lack")
	t.check(Hints.star(9, Stars.FINISH | goal | other) == Stars.SHORTEST and Hints.text(9, Stars.SHORTEST) == "Take the short cut.", "then for the fewest turns")
	t.check(Hints.star(9, Stars.possible(9)) == 0 and Hints.star(1, 0) == 0, "none when you have it all, or without a hint")
	t.check(Hints.star(3, Stars.FINISH) == Stars.SHORTEST and Hints.text(3, Stars.SHORTEST) == Hints.TEXT[3], "the fewest turns can share the hint for getting out")
	Hints.fail("rogue", 9, goal)
	t.check(Hints.left("rogue", 9, goal) == Hints.TRIES - 1 and Hints.left("rogue", 9) == Hints.TRIES, "each star has its own tries")
	Hints.fail("rogue", 3, Stars.SHORTEST)
	t.check(Hints.left("rogue", 3) == Hints.TRIES - 1, "but a shared hint opens once")
	Progress.wipe("rogue")
	t.check(Hints.left("rogue", 9, goal) == Hints.TRIES, "wiping shuts them all")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
