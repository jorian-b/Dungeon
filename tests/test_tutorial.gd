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


func test_room_1_shows_a_swipe(t) -> void:
	var tutorial := Tutorial.new(1)
	var state := load_room(1)
	var cue := tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.SWIPE, "starts with a swipe")
	t.check(cue.to - cue.from == Vector2(cue.direction), "one tile long")
	t.check(Rules.step(state, cue.direction) != null, "in a direction that is open")
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.SWIPE, "and stays until you move")
	state = follow(tutorial, state, moves([Vector2i.UP]))
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and that is all")


func test_room_2_leads_you_behind_the_guard(t) -> void:
	var tutorial := Tutorial.new(2)
	var state := load_room(2)
	var guard := state.enemies[0]
	var dagger: Dictionary = Tutorial.ENGRAVINGS[2].back()
	t.check(DungeonArt.engraved_tiles(dagger) == [guard.pos - guard.facing], "a dagger lies on the tile behind it")
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and no hand yet")
	state = follow(tutorial, state, moves([Vector2i.LEFT, Vector2i.LEFT, Vector2i.UP, Vector2i.UP]))
	var cue := tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.SWIPE and cue.direction == guard.facing, "there, a swipe into its back")
	var back := Rules.step(state, Vector2i.DOWN)
	t.check(tutorial.cue(back, MOVE).point == Tutorial.Point.NOTHING, "but not once you step away")
	state = follow(tutorial, state, moves([cue.direction]))
	t.check(state.enemies.is_empty(), "that swipe is the backstab")
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and then nothing is pointed at")


func test_room_3_shows_waiting_and_leaves_you_free(t) -> void:
	var tutorial := Tutorial.new(3)
	var state := load_room(3)
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.TAP, "a tap")
	for way in [Vector2i.UP, Vector2i.RIGHT, Rules.WAIT]:
		t.check(tutorial.allows(state, HeroAction.move(way)), "but you can do what you like")
	var words: Dictionary = Tutorial.ENGRAVINGS[3][0]
	for y in state.size.y:
		for x in state.size.x:
			var there := state.copy()
			there.hero = Vector2i(x, y)
			if state.walls.has(there.hero):
				continue
			var tip := tutorial.cue(there, MOVE).from
			t.check(tip.distance_to(there.hero) < 2.1, "the hand goes along to %s" % there.hero)
			t.check(not Rect2(tip + Tutorial.HAND.position, Tutorial.HAND.size).intersects(
				Rect2(words.at - words.size / 2, words.size)), "and leaves the words free at %s" % there.hero)
	state = follow(tutorial, state, moves([Rules.WAIT]))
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
				t.check(cue.point == Tutorial.Point.BUTTON and cue.button == kind, "room %d: the button" % number)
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
	t.check(cue.point == Tutorial.Point.NOTHING, "no cue once you are out")


func test_words_are_cut_into_stone(t) -> void:
	for number: int in Tutorial.ENGRAVINGS:
		var room := load_room(number)
		for engraving: Dictionary in Tutorial.ENGRAVINGS[number]:
			var tiles := DungeonArt.engraved_tiles(engraving)
			if not engraving.has("lines"):
				t.check(not room.walls.has(tiles[0]), "room %d: the dagger lies on the floor" % number)
				continue
			t.check(tiles.size() == int(engraving.size.x * engraving.size.y), "room %d: the words fill their tiles" % number)
			for tile in tiles:
				t.check(room.walls.has(tile) and DungeonArt.wall_top(room, tile) == DungeonArt.LOW_TOP,
					"room %d: they lie on low walls, also at %s" % [number, tile])


func test_nothing_covers_the_words(t) -> void:
	for number: int in Tutorial.ENGRAVINGS:
		var room := load_room(number)
		var taken := {}
		for engraving: Dictionary in Tutorial.ENGRAVINGS[number]:
			for tile in DungeonArt.engraved_tiles(engraving):
				taken[tile] = true
		var plan := CritterPlan.make(room, taken)
		for i in plan.beetle_routes.size():
			if plan.beetle_ups[i] == Vector3.UP:
				for tile: Vector2i in taken:
					var away := (plan.beetle_routes[i][0] - CritterPlan.tile_center(tile, room.size)).abs()
					t.check(maxf(away.x, away.z) > 0.5, "room %d: no beetle at %s" % [number, tile])


func test_the_words_can_be_translated(t) -> void:
	var words := Engraving.new(Tutorial.ENGRAVINGS[1][0])
	t.root.add_child(words)
	t.check(words.words() == ["Swipe", "to move"], "as they are written")
	var dutch := Translation.new()
	dutch.locale = "nl"
	dutch.add_message("Swipe", "Veeg")
	var before := TranslationServer.get_locale()
	await t.process_frame
	var carved := words._carved
	TranslationServer.add_translation(dutch)
	TranslationServer.set_locale("nl")
	await t.process_frame
	t.check(words.words() == ["Veeg", "to move"], "or in another language")
	t.check(words._carved != null and words._carved != carved, "and carved anew when that changes")
	TranslationServer.set_locale(before)
	TranslationServer.remove_translation(dutch)
	await t.process_frame
	await t.process_frame
	words.free()
