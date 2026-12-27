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


## An open room of the usual size, to try a lesson in. No lesson needs the room it is given in.
const OPEN := ".....\n....E\n.....\n.....\n.....\n.....\nS...."


func test_the_first_lesson_shows_a_swipe(t) -> void:
	var tutorial := Tutorial.new(Tutorial.MOVE_ROOM)
	var state := RoomParser.parse(OPEN)
	var cue := tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.SWIPE, "starts with a swipe")
	t.check(cue.to - cue.from == Vector2(cue.direction), "one tile long")
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.SWIPE, "and stays until you move")
	state = follow(tutorial, state, moves([Vector2i.RIGHT]))
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and that is all")


func test_the_second_lesson_shows_the_stab_once_you_are_behind_an_enemy(t) -> void:
	var tutorial := Tutorial.new(Tutorial.BACKSTAB_ROOM)
	var state := RoomParser.parse("....E\n..U..\n.....\nS....")
	var guard := state.enemies[0]
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "no hand yet")
	state = follow(tutorial, state, moves([Vector2i.RIGHT, Vector2i.RIGHT, Vector2i.UP]))
	var cue := tutorial.cue(state, MOVE)
	t.check(cue.point == Tutorial.Point.SWIPE and cue.direction == guard.facing, "behind it, a swipe into its back")
	var back := Rules.step(state, Vector2i.DOWN)
	t.check(tutorial.cue(back, MOVE).point == Tutorial.Point.NOTHING, "but not once you step away")
	state = follow(tutorial, state, moves([cue.direction]))
	t.check(state.enemies.is_empty(), "that swipe is the backstab")
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and then nothing is pointed at")


func test_the_third_lesson_shows_waiting_and_leaves_you_free(t) -> void:
	var tutorial := Tutorial.new(Tutorial.WAIT_ROOM)
	var state := RoomParser.parse(OPEN)
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.TAP, "a tap")
	for way in [Vector2i.UP, Vector2i.RIGHT, Rules.WAIT]:
		t.check(tutorial.allows(state, HeroAction.move(way)), "but you can do what you like")
	var words: Dictionary = Tutorial.ENGRAVINGS[Tutorial.WAIT_ROOM][0]
	for y in state.size.y:
		for x in state.size.x:
			var there := state.copy()
			there.hero = Vector2i(x, y)
			var tip := tutorial.cue(there, MOVE).from
			t.check(tip.distance_to(there.hero) < 2.1, "the hand goes along to %s" % there.hero)
			t.check(not Rect2(tip + Tutorial.HAND.position, Tutorial.HAND.size).intersects(
				Rect2(words.at - words.size / 2, words.size)), "and leaves the words free at %s" % there.hero)
	state = follow(tutorial, state, moves([Rules.WAIT]))
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "and the tutorial is done")


func test_nothing_after_the_room_is_over(t) -> void:
	var tutorial := Tutorial.new(Tutorial.MOVE_ROOM)
	var state := RoomParser.parse(OPEN)
	state.status = RoomState.Status.WON
	t.check(tutorial.cue(state, MOVE).point == Tutorial.Point.NOTHING, "no cue once you are out")


func test_a_room_teaches_or_it_does_not(t) -> void:
	for number: int in [Tutorial.MOVE_ROOM, Tutorial.BACKSTAB_ROOM, Tutorial.WAIT_ROOM] + Tutorial.LEARNED.keys():
		t.check(Tutorial.teaches(number), "a room with a lesson teaches")
	t.check(not Tutorial.teaches(-1), "a room without one does not")


## A room check: whether what the tutorial says and shows fits the rooms it is said in, whichever
## those are. If the moments fail after changing a room or a rule, run tools/count_turns.gd.
func test_the_lessons_fit_their_rooms(t) -> void:
	var first := load_room(Tutorial.MOVE_ROOM)
	t.check(Rules.step(first, Tutorial.new(Tutorial.MOVE_ROOM).cue(first, MOVE).direction) != null, "the first swipe goes where you can go")
	var second := load_room(Tutorial.BACKSTAB_ROOM)
	for engraving: Dictionary in Tutorial.ENGRAVINGS[Tutorial.BACKSTAB_ROOM]:
		if not engraving.has("lines"):
			var at: Vector2i = DungeonArt.engraved_tiles(engraving)[0]
			t.check(second.enemies.any(func(enemy: EnemyState) -> bool: return enemy.pos - enemy.facing == at), "the dagger lies behind an enemy")
	t.check(not Solver.solve(Rules.step(load_room(Tutorial.WAIT_ROOM), Rules.WAIT)).is_empty(), "after the wait it asks for, the room can still be won")
	for number: int in Tutorial.ENGRAVINGS:
		var room := load_room(number)
		var name := "%s: " % Floors.path_of(number).get_file()
		var taken := {}
		for engraving: Dictionary in Tutorial.ENGRAVINGS[number]:
			var tiles := DungeonArt.engraved_tiles(engraving)
			if engraving.has("icon"):
				t.check(room.walls.has(tiles[0]) and not taken.has(tiles[0]), name + "the icon has a wall tile of its own")
				taken[tiles[0]] = true
				continue
			if not engraving.has("lines"):
				t.check(not room.walls.has(tiles[0]), name + "the dagger lies on the floor")
				continue
			t.check(tiles.size() == int(engraving.size.x * engraving.size.y), name + "the words fill their tiles")
			for tile in tiles:
				taken[tile] = true
				t.check(room.walls.has(tile) and DungeonArt.wall_top(room, tile) == DungeonArt.LOW_TOP,
					name + "they lie on low walls, also at %s" % tile)
		var plan := CritterPlan.make(room, taken)
		for i in plan.beetle_routes.size():
			if plan.beetle_ups[i] == Vector3.UP:
				for tile: Vector2i in taken:
					var away := (plan.beetle_routes[i][0] - CritterPlan.tile_center(tile, room.size)).abs()
					t.check(maxf(away.x, away.z) > 0.5, name + "no beetle at %s" % tile)
	for number: int in Tutorial.LEARNED:
		var kind: HeroAction.Kind = Tutorial.LEARNED[number].kind
		var name := "%s: " % Floors.path_of(number).get_file()
		var state := load_room(number)
		t.check((state.noises if kind == NOISE else state.shadow_steps) > 0, name + "has what it teaches")
		var moments := RoomCheck.ability_moments(state, kind)
		t.check(moments == AbilityMoments.MOMENTS.get(number, []) and not moments.is_empty(), name + "the moments to point it out are up to date")
		var tutorial := Tutorial.new(number)
		for action in Solver.solve(state):
			var cue := tutorial.cue(state, MOVE)
			if action.kind == kind:
				t.check(cue.point == Tutorial.Point.BUTTON and cue.button == kind, name + "the button")
				cue = tutorial.cue(state, kind)
				if kind == NOISE:
					t.check(cue.point == Tutorial.Point.NOTHING, name + "nothing once it is pressed")
				else:
					t.check(cue.point == Tutorial.Point.ENEMIES and action.enemy_id in cue.enemies, name + "then the enemies in reach")
			else:
				t.check(cue.point == Tutorial.Point.NOTHING, name + "nothing before that or after it")
			state = follow(tutorial, state, [action])


func test_the_words_can_be_translated(t) -> void:
	var words := Engraving.new({"at": Vector2(0.5, 4), "size": Vector2(2, 1),
		"lines": [["Swipe", true], ["to move", false]], "letters": 0.38, "spacing": 0.42})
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
