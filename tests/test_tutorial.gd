extends RefCounted

const MOVE := HeroAction.Kind.MOVE
const RoomCheck := preload("res://tools/room_check.gd")
const NOISE := HeroAction.Kind.NOISE
const SHADOW_STEP := HeroAction.Kind.SHADOW_STEP


func load_room(number: int) -> RoomState:
	return RoomParser.parse(FileAccess.get_file_as_string("res://rooms/%02d.txt" % number))


## Plays these actions, telling the tutorial about each.
func play(tutorial: Tutorial, state: RoomState, actions: Array) -> RoomState:
	for action: HeroAction in actions:
		state = Rules.perform(state, action)
		tutorial.saw(action)
	return state


func moves(directions: Array) -> Array:
	return directions.map(func(direction: Vector2i) -> HeroAction: return HeroAction.move(direction))


func test_only_some_rooms_teach(t) -> void:
	var teaching := range(1, 16).filter(Tutorial.teaches)
	t.check(teaching == [1, 2, 3, 7, 11], "rooms %s" % [teaching])
	for number in Tutorial.LEARNED:
		t.check(Tutorial.teaches(number), "room %d shows its new ability and teaches it" % number)
		var room := load_room(number)
		var kind: HeroAction.Kind = Tutorial.LEARNED[number].kind
		t.check((room.noises if kind == NOISE else room.shadow_steps) > 0, "room %d has it" % number)
		var before := load_room(number - 1)
		t.check((before.noises if kind == NOISE else before.shadow_steps) == 0, "room %d did not" % (number - 1))


func test_room_1_swipe_then_stealth_then_exit(t) -> void:
	var tutorial := Tutorial.new(1)
	var state := load_room(1)
	var cue := tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.SWIPE and cue.dim, "starts with a swipe, on a dark screen")
	t.check(Rules.step(state, cue.direction) != null, "in a direction that is open")
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.SWIPE, "and stays until you move")
	state = play(tutorial, state, moves([Vector2i.UP]))
	cue = tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.AREA and "hidden" in cue.text, "then the guard, its square and stealth")
	t.check(cue.confirm and cue.dim and cue.low, "to read, until you tap")
	tutorial.acknowledge()
	cue = tutorial.cue(state, MOVE)
	t.check(cue.tiles == [state.exit] and cue.confirm and "leave" in cue.text, "then the exit, and what it is for")
	tutorial.acknowledge()
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and that is all")


func test_room_2_leads_you_behind_the_guard(t) -> void:
	var tutorial := Tutorial.new(2)
	var state := load_room(2)
	var guard := state.enemies[0]
	var cue := tutorial.cue(state, MOVE)
	t.check(cue.tiles == [guard.pos - guard.facing] and cue.dim, "points at the tile behind it")
	state = play(tutorial, state, moves([Vector2i.LEFT]))
	cue = tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.TILES and not cue.dim, "the room is bright while you walk there")
	state = play(tutorial, state, moves([Vector2i.LEFT, Vector2i.UP, Vector2i.UP]))
	cue = tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.SWIPE and cue.direction == guard.facing and cue.dim, "then a swipe into its back")
	var back := Rules.step(state, Vector2i.DOWN)
	t.check(tutorial.cue(back, MOVE).point == Tutorial.Point.TILES, "stepping away brings the tile back")
	state = play(tutorial, state, moves([cue.direction]))
	t.check(state.enemies.is_empty(), "that swipe is the backstab")
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and then nothing is pointed at")


func test_room_3_makes_you_wait(t) -> void:
	var tutorial := Tutorial.new(3)
	var state := load_room(3)
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.TAP_HERO and tutorial.cue(state, MOVE).dim, "tap yourself")
	t.check(not tutorial.allows(state, HeroAction.move(Vector2i.UP)), "no moving first")
	t.check(tutorial.allows(state, HeroAction.move(Rules.WAIT)), "waiting is allowed")
	state = play(tutorial, state, moves([Rules.WAIT]))
	t.check(tutorial.allows(state, HeroAction.move(Vector2i.UP)), "after that you can move")
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and the tutorial is done")
	t.check(not Solver.solve(state).is_empty(), "and the room can still be solved")


func test_room_7_teaches_noise_when_it_is_time(t) -> void:
	var tutorial := Tutorial.new(7)
	var state := load_room(7)
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "not at the start, where it would be wasted")
	var solution := Solver.solve(state)
	var before := solution.find_custom(func(action: HeroAction) -> bool: return action.kind == NOISE)
	t.check(before > 0, "the way out needs a noise, after some moves")
	state = play(tutorial, state, solution.slice(0, before))
	var cue := tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.BUTTON and cue.button == NOISE and cue.dim, "points at the button there")
	t.check(tutorial.cue(state, NOISE).point == Tutorial.Point.NOTHING, "and at nothing once it is pressed")
	state = play(tutorial, state, [solution[before]])
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "nor once it is used")


func test_room_11_teaches_shadow_step_when_it_is_time(t) -> void:
	var tutorial := Tutorial.new(11)
	var state := load_room(11)
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "not at the start")
	var solution := Solver.solve(state)
	var before := solution.find_custom(func(action: HeroAction) -> bool: return action.kind == SHADOW_STEP)
	state = play(tutorial, state, solution.slice(0, before))
	var cue := tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.BUTTON and cue.button == SHADOW_STEP, "points at the button when it is time")
	cue = tutorial.cue(state, SHADOW_STEP)
	t.check(cue.point == Tutorial.Point.ENEMIES and solution[before].enemy_id in cue.enemies, "then at the enemies in reach")
	state = play(tutorial, state, [solution[before]])
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and after the step it is done")


## If this fails after changing a room or a rule, run tools/count_turns.gd.
func test_the_moments_to_point_out_an_ability_are_up_to_date(t) -> void:
	for number: int in Tutorial.LEARNED:
		var moments := RoomCheck.ability_moments(load_room(number), Tutorial.LEARNED[number].kind)
		t.check(moments == AbilityMoments.MOMENTS.get(number, []) and not moments.is_empty(), "room %d" % number)


func test_following_the_tutorial_never_spoils_a_room(t) -> void:
	for number in [7, 11]:
		var tutorial := Tutorial.new(number)
		var state := load_room(number)
		var kind: HeroAction.Kind = Tutorial.LEARNED[number].kind
		for action in Solver.solve(state):
			var cue := tutorial.cue(state, MOVE)
			if cue.point == Tutorial.Point.BUTTON:
				t.check(action.kind == kind, "room %d: the button is only lit when using it is right" % number)
			state = play(tutorial, state, [action])
		t.check(state.status == RoomState.Status.WON, "room %d is won" % number)


func test_nothing_after_the_room_is_over(t) -> void:
	var tutorial := Tutorial.new(1)
	var state := load_room(1)
	state.status = RoomState.Status.WON
	var cue := tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.NOTHING and cue.text == "", "no cue once you are out")
