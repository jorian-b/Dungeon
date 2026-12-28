extends "res://tests/helper.gd"
## The room checker that the room generator relies on. See "Finding new rooms" in docs/design.md.

const RoomCheck := preload("res://tools/room_check.gd")
const RoomMaker := preload("res://tools/make_rooms.gd")
const HardRooms := preload("res://tools/find_hard_rooms.gd")


func test_every_principle_is_taught(t) -> void:
	for name in RoomCheck.PRINCIPLES:
		t.check(RoomCheck.TAUGHT_IN.has(name), name + " is taught somewhere")


func test_it_finds_the_same_solution_as_the_solver(t) -> void:
	for name: String in ["guard", "patrol_without_a_purpose", "spikes"]:
		var room := example(name)
		var whole := RoomCheck.best(room)
		t.check(whole.length == Solver.solve(room).size(), "as short, with a " + name)
		for action: HeroAction in whole.actions:
			room = Rules.perform(room, action)
		t.check(room.status == RoomState.Status.WON, "and it wins, with a " + name)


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
	var room := example("patrol_without_a_purpose")
	var whole := RoomCheck.best(room)
	var idle := RoomCheck.idle_enemies(room, whole, RoomCheck.needs(room, whole))
	t.check(idle == (["patrol (2, 2) makes no difference"] as Array[String]), "only the patrol: %s" % [idle])


func test_it_sees_a_guard_that_watches_nothing_useful(t) -> void:
	# A generated room that the user turned down.
	var room := RoomParser.parse(".L..E\n.#.L#\n..#.x\n#..#.\nS.#..\n#.R..\n..###")
	var idle := RoomCheck.odd_guards(room)
	t.check(idle == (["guard (4, 2) watches a square you never need"] as Array[String]), "only that one: %s" % [idle])


func test_it_sees_an_enemy_that_blocks_the_start(t) -> void:
	var blocked := RoomParser.parse("E....\n.....\n.....\n.....\n#....\nS#...\nr....")
	var free := RoomParser.parse("E....\n.....\n.....\n.....\n#....\nS#...\n.r...")
	var skill := example("both_abilities")
	t.check(RoomCheck.has_to_wait_first(blocked, RoomCheck.best(blocked)), "the patrol stands in the only way out")
	t.check(not RoomCheck.has_to_wait_first(free, RoomCheck.best(free)), "the way out is free")
	t.check(not RoomCheck.has_to_wait_first(skill, RoomCheck.best(skill)), "no step to take there, but you can make noise")


func test_searches_in_one_room_can_share_their_work(t) -> void:
	var room := example("both_abilities")
	var known := {}
	for principle: Callable in [Callable(), RoomCheck.PRINCIPLES["noise"], RoomCheck.PRINCIPLES["shadow step"]]:
		var alone := RoomCheck.best(room, principle)
		var shared := RoomCheck.best(room, principle, RoomCheck.MOST_STATES, known)
		t.check(alone.length == shared.length and alone.count == shared.count and alone.states == shared.states,
			"the same answer: %d and %d moves" % [alone.length, shared.length])


func test_luck_tells_easy_rooms_from_hard_ones(t) -> void:
	t.check(is_equal_approx(RoomCheck.luck(RoomParser.parse("SE")), 1.0), "nothing else to do than to win")
	t.check(RoomCheck.luck(RoomParser.parse("S#E")) == 0.0, "no way out")
	t.check(RoomCheck.luck(example("patrol_without_a_purpose")) > 0.01, "many ways through: easy")
	t.check(RoomCheck.luck(example("hard")) < 0.0001, "one narrow way through: hard")


func test_it_sees_the_same_trick_in_another_room(t) -> void:
	var tricks: Array[String] = []
	for name: String in ["both_abilities", "spikes", "spikes_and_a_lure"]:
		var room := example(name)
		tricks.append(RoomCheck.trick(room, RoomCheck.best(room).actions))
	t.check(tricks[0] != tricks[1], "spikes make it another trick: %s" % [tricks])
	t.check(tricks[1] == tricks[2], "a lure on top of it does not: %s" % [tricks])
	t.check(RoomCheck.trick(RoomParser.parse("S.E\n\nnoise 1"), []) == "", "only for rooms with both abilities")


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
	var room := example("hunter")
	t.check(Solver.can_get_stuck(room) and not Solver.can_get_stuck(room, 5), "too many states to tell")


func test_it_sees_a_guard_in_a_corner_nobody_would_go_to(t) -> void:
	var corner := RoomParser.parse("LL#.E\n###..\n.....\n.....\n.....\n.....\nS....")
	t.check(RoomCheck.guards_a_corner(corner, corner.enemies[1]), "it only sees the corner behind the wall")
	var open := RoomParser.parse("....E\n.....\n....L\n.....\n.....\n.....\nS....")
	t.check(not RoomCheck.guards_a_corner(open, open.enemies[0]), "it looks over the way to the exit")


func test_it_counts_where_the_shadow_step_can_take_you(t) -> void:
	t.check(RoomCheck.landings(RoomParser.parse("S#.R.\n###.E\n\nshadow_step 1")).size() == 1, "behind the only guard")
	t.check(RoomCheck.landings(RoomParser.parse("S#.R.\n#####\nE..R.\n\nshadow_step 1")).size() == 2, "behind either guard")


func test_the_shortest_way_with_a_goal(t) -> void:
	var room := example("patrol_without_a_purpose")
	var any := RoomCheck.best(room)
	var pacifist := HardRooms.way_with(room, RoomGoal.Kind.KILL_NONE, {}, 60000)
	t.check(pacifist.length > any.length, "longer than the shortest way out, which kills")
	t.check(HardRooms.way_with(example("guard"), RoomGoal.Kind.KILL_NONE, {}, 60000).length == 0, "and none where you have to kill")
	var states: Array[RoomState] = [room]
	for action: HeroAction in pacifist.actions:
		states.append(Rules.perform(states[-1], action))
	t.check(states[-1].status == RoomState.Status.WON and RoomGoal.is_met(RoomGoal.Kind.KILL_NONE, states), "it wins and meets the goal")
	t.check(HardRooms.way_with(RoomParser.parse("S.E"), RoomGoal.Kind.MOST_WANTED, {}, 100).length == 0, "a goal that has to happen does not come by itself")


func test_a_goal_you_get_on_the_way_has_no_twist(t) -> void:
	# The guard is no danger, so not killing it asks for nothing.
	var room := RoomParser.parse("S...E\n#####\nR....")
	var out := RoomCheck.best(room)
	var met := HardRooms.way_with(room, RoomGoal.Kind.KILL_NONE, {}, 1000)
	t.check(met.length == out.length, "as short as getting out")
	t.check(not HardRooms.has_twist(room, out, RoomGoal.Kind.KILL_NONE, met, {}), "no twist")


func test_luck_with_a_goal_counts_only_who_meets_it(t) -> void:
	var free := RoomParser.parse("S...E\n#####\nR....")
	t.check(is_equal_approx(RoomCheck.luck(free, {}, RoomGoal.Kind.KILL_NONE), RoomCheck.luck(free)), "everyone, where you can't kill")
	var guard := example("guard")
	t.check(RoomCheck.luck(guard) > 0.0 and RoomCheck.luck(guard, {}, RoomGoal.Kind.KILL_NONE) == 0.0, "nobody, where you have to kill")


func test_it_counts_turns_as_the_turn_counter_does(t) -> void:
	for name: String in ["patrol_without_a_purpose", "both_abilities", "spikes"]:
		var room := example(name)
		var turns := HardRooms.turns_of(room, RoomCheck.best(room).actions)
		t.check(turns == Solver.fewest_turns(room, 60000), "%d turns, with %s" % [turns, name])
