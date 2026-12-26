extends "res://tests/helper.gd"

const MOVE := HeroAction.Kind.MOVE
const RoomCheck := preload("res://tools/room_check.gd")
const NOISE := HeroAction.Kind.NOISE
const SHADOW_STEP := HeroAction.Kind.SHADOW_STEP


## Plays these actions, telling the tutorial about each.
func follow(tutorial: Tutorial, state: RoomState, actions: Array) -> RoomState:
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
	state = follow(tutorial, state, moves([Vector2i.UP]))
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
	state = follow(tutorial, state, moves([Vector2i.LEFT]))
	cue = tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.TILES and not cue.dim, "the room is bright while you walk there")
	state = follow(tutorial, state, moves([Vector2i.LEFT, Vector2i.UP, Vector2i.UP]))
	cue = tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.SWIPE and cue.direction == guard.facing and cue.dim, "then a swipe into its back")
	var back := Rules.step(state, Vector2i.DOWN)
	t.check(tutorial.cue(back, MOVE).point == Tutorial.Point.TILES, "stepping away brings the tile back")
	state = follow(tutorial, state, moves([cue.direction]))
	t.check(state.enemies.is_empty(), "that swipe is the backstab")
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and then nothing is pointed at")


func test_room_3_makes_you_wait(t) -> void:
	var tutorial := Tutorial.new(3)
	var state := load_room(3)
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.TAP_HERO and tutorial.cue(state, MOVE).dim, "tap yourself")
	t.check(not tutorial.allows(state, HeroAction.move(Vector2i.UP)), "no moving first")
	t.check(tutorial.allows(state, HeroAction.move(Rules.WAIT)), "waiting is allowed")
	state = follow(tutorial, state, moves([Rules.WAIT]))
	t.check(tutorial.allows(state, HeroAction.move(Vector2i.UP)), "after that you can move")
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and the tutorial is done")
	t.check(not Solver.solve(state).is_empty(), "and the room can still be solved")


func test_an_ability_is_pointed_out_when_it_is_time(t) -> void:
	for number: int in Tutorial.LEARNED:
		var kind: HeroAction.Kind = Tutorial.LEARNED[number].kind
		var tutorial := Tutorial.new(number)
		var state := load_room(number)
		for action in Solver.solve(state):
			var cue := tutorial.cue(state, MOVE)
			if action.kind == kind:
				t.check(cue.point == Tutorial.Point.BUTTON and cue.button == kind and cue.dim, "room %d: the button" % number)
				cue = tutorial.cue(state, kind)
				if kind == NOISE:
					t.check(cue.point == Tutorial.Point.NOTHING, "nothing once it is pressed")
				else:
					t.check(cue.point == Tutorial.Point.ENEMIES and action.enemy_id in cue.enemies, "then the enemies in reach")
			else:
				t.check(cue.point == Tutorial.Point.NOTHING, "room %d: nothing before that or after it" % number)
			state = follow(tutorial, state, [action])


## If this fails after changing a room or a rule, run tools/count_turns.gd.
func test_the_moments_to_point_out_an_ability_are_up_to_date(t) -> void:
	for number: int in Tutorial.LEARNED:
		var moments := RoomCheck.ability_moments(load_room(number), Tutorial.LEARNED[number].kind)
		t.check(moments == AbilityMoments.MOMENTS.get(number, []) and not moments.is_empty(), "room %d" % number)


func test_nothing_after_the_room_is_over(t) -> void:
	var tutorial := Tutorial.new(1)
	var state := load_room(1)
	state.status = RoomState.Status.WON
	var cue := tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.NOTHING and cue.text == "", "no cue once you are out")
