extends RefCounted
## The room checker that the room generator relies on. See "Finding new rooms" in docs/design.md.

const RoomCheck := preload("res://tools/room_check.gd")
const RoomMaker := preload("res://tools/make_rooms.gd")


func load_room(number: int) -> RoomState:
	return RoomParser.parse(FileAccess.get_file_as_string("res://rooms/%02d.txt" % number))


func test_it_knows_what_a_room_teaches(t) -> void:
	for name in RoomCheck.PRINCIPLES:
		t.check(RoomCheck.TAUGHT_IN.has(name), name + " is taught somewhere")
	# Room 3 teaches waiting in the tutorial only, and room 6 shows its principle without needing it.
	for number: int in [2, 4, 5, 7, 11, 12, 13, 14, 16, 19]:
		var name: String = RoomCheck.TAUGHT_IN.find_key(number)
		var room := load_room(number)
		t.check(name in RoomCheck.needs(room, RoomCheck.best(room), [name]), "room %d needs %s" % [number, name])


func test_room_06_shows_the_spike_trap(t) -> void:
	var room := load_room(6)
	t.check(RoomCheck.uses(room, RoomCheck.best(room).actions, RoomCheck.PRINCIPLES["spike trap"]),
		"the shortest way lures an enemy onto spikes")


func test_it_finds_the_same_solution_as_the_solver(t) -> void:
	for number: int in [2, 6, 13]:
		var room := load_room(number)
		var whole := RoomCheck.best(room)
		t.check(whole.length == Solver.solve(room).size(), "room %d" % number)
		for action: HeroAction in whole.actions:
			room = Rules.perform(room, action)
		t.check(room.status == RoomState.Status.WON, "room %d is won" % number)


func test_it_sees_what_is_wrong(t) -> void:
	# Each breaks one rule.
	var broken := {
		"R#..E\n.....\n.....\n.....\n.....\n.....\nS....": "stares at a wall",
		"....E\n.....\n.....\n.....\n.....\n.....\nS...L": "",
		"....E\n.....\n.....\n.....\n.....\n.....\nS...<": "sees you at the start",
		"....E\n.....\n.rx..\n.....\n.....\n.....\nS....": "walks into spikes",
		"..#.E\n..#..\n..#..\n..#..\n..#..\n..#..\nS.#..": "no path",
	}
	for grid: String in broken:
		var problems := RoomCheck.quick_problems(RoomParser.parse(grid))
		var expected: String = broken[grid]
		if expected == "":
			t.check(problems.is_empty(), "nothing wrong: %s" % [problems])
		else:
			t.check(expected in ", ".join(problems), "%s: %s" % [expected, problems])


func test_it_sees_an_enemy_without_a_purpose(t) -> void:
	# On purpose, see the table in docs/design.md.
	var room := load_room(6)
	var whole := RoomCheck.best(room)
	var idle := RoomCheck.idle_enemies(room, whole, RoomCheck.needs(room, whole))
	t.check(idle == (["patrol (2, 2) makes no difference"] as Array[String]), "only the patrol: %s" % [idle])


func test_it_sees_a_guard_that_watches_nothing_useful(t) -> void:
	# A generated room that the user turned down: only the first guard watches the way.
	var room := RoomParser.parse(".L..E\n.#.L#\n..#.x\n#..#.\nS.#..\n#.R..\n..###\n\ndistract 1")
	var idle := RoomCheck.odd_guards(room)
	t.check(idle == (["guard (4, 2) watches a square you never need",
		"guard (3, 6) watches a square you never need"] as Array[String]), "two of the three: %s" % [idle])


func test_it_sees_an_enemy_that_blocks_the_start(t) -> void:
	var blocked := RoomParser.parse("E....\n.....\n.....\n.....\n#....\nS#...\nr....")
	var free := RoomParser.parse("E....\n.....\n.....\n.....\n#....\nS#...\n.r...")
	var skill := RoomParser.parse(FileAccess.get_file_as_string("res://rooms/12.txt"))
	t.check(RoomCheck.has_to_wait_first(blocked, RoomCheck.best(blocked)), "the patrol stands in the only way out")
	t.check(not RoomCheck.has_to_wait_first(free, RoomCheck.best(free)), "the way out is free")
	t.check(not RoomCheck.has_to_wait_first(skill, RoomCheck.best(skill)), "no step in room 12, but you can make noise")


func test_searches_in_one_room_can_share_their_work(t) -> void:
	var room := load_room(11)
	var known := {}
	for principle: Callable in [Callable()] + RoomCheck.PRINCIPLES.values():
		var alone := RoomCheck.best(room, principle)
		var shared := RoomCheck.best(room, principle, RoomCheck.MOST_STATES, known)
		t.check(alone.length == shared.length and alone.count == shared.count and alone.states == shared.states,
			"the same answer: %d and %d moves" % [alone.length, shared.length])


func test_luck_tells_easy_rooms_from_hard_ones(t) -> void:
	t.check(is_equal_approx(RoomCheck.luck(RoomParser.parse("SE")), 1.0), "nothing else to do than to win")
	t.check(RoomCheck.luck(RoomParser.parse("S#E")) == 0.0, "no way out")
	t.check(RoomCheck.luck(load_room(6)) > 0.01, "room 6 is easy")
	t.check(RoomCheck.luck(load_room(15)) < 0.0001, "room 15 is hard")


func test_it_sees_the_same_trick_in_another_room(t) -> void:
	var tricks: Array[String] = []
	for number: int in [10, 12, 13, 14]:
		var room := load_room(number)
		tricks.append(RoomCheck.trick(room, RoomCheck.best(room).actions))
	t.check(tricks[0] == "", "only for rooms with both abilities")
	t.check(tricks[1] != tricks[2], "room 13 adds the spikes: %s" % [tricks])
	t.check(tricks[2] == tricks[3], "room 14 is room 13 with a lure: %s" % [tricks])


func test_a_mirrored_room_is_the_same_room(t) -> void:
	t.check(RoomMaker.difference("E#...\n...#.\n.....\n###..\n..R..\n..#.#\n#..S.",
		"...#E\n.#...\n.....\n..###\n..L..\n#.#..\n.S..#") == 0, "no difference")


func test_it_sees_that_an_enemy_has_to_hold_the_gate(t) -> void:
	# You run over the plate, and the hunter that follows you ends up on it.
	var room := RoomParser.parse("#.E.#\n##.##\n.=.##\n..###\no..<.\n.###.\n..S..")
	t.check(RoomCheck.quick_problems(room).is_empty(), "nothing wrong with it")
	var needed := RoomCheck.needs(room, RoomCheck.best(room))
	t.check("lure" in needed and "an enemy holds the gate" in needed, "needs both: %s" % [needed])
	var staring := RoomParser.parse("....E\n.....\n.R=..\n.....\no....\n.....\nS....")
	t.check("stares at a wall" in ", ".join(RoomCheck.quick_problems(staring)), "a closed gate is a wall")
	var broken := RoomParser.parse("....E\n.....\n..=..\n.....\n.....\n.....\nS....")
	t.check("need each other" in ", ".join(RoomCheck.quick_problems(broken)), "a gate without a plate")


func test_the_search_for_ways_to_get_stuck_can_give_up(t) -> void:
	var room := load_room(5)
	t.check(Solver.can_get_stuck(room) and not Solver.can_get_stuck(room, 5), "too many states to tell")
