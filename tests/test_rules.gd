extends "res://tests/helper.gd"
## Walking, enemies, spikes and undo. The skills are in test_abilities.gd.

const PLAYING := RoomState.Status.PLAYING
const WON := RoomState.Status.WON
const DEAD := RoomState.Status.DEAD
const CALM := EnemyState.Mode.CALM
const CHASING := EnemyState.Mode.CHASING
const LOST := EnemyState.Mode.LOST


func test_refused_moves(t) -> void:
	for case: Array in [["S#E", "r", "wall"], ["S.E", "u", "edge"], ["SLE", "r", "front of an enemy"],
			["SU.E", "r", "side of an enemy"]]:
		t.check(Rules.step(RoomParser.parse(case[0]), MOVES[case[1]]) == null, case[2])
	t.check(Rules.step(play("SE", "r"), Vector2i.LEFT) == null, "after winning")
	t.check(Rules.step(play("S.LE", "r"), Vector2i.LEFT) == null, "after being caught")


func test_how_a_turn_ends(t) -> void:
	for case: Array in [
		["SEL", "r", WON, "the exit wins, even in front of a guard"],
		["S.LE", "r", DEAD, "in front of a guard"],
		["S.UE", "r", PLAYING, "beside a guard"],
		["S.l.E", "w", DEAD, "a patrol walks up and strikes in one go"],
		["S..lE", "w", PLAYING, "a patrol further away"],
		["S.r#E", "r", DEAD, "a patrol turns around and strikes in one go"],
		["S.r#E", "w", PLAYING, "a patrol turning around further away"],
		["S.<E", "ww", DEAD, "a hunter catches up"],
		["Sx.E", "rr", PLAYING, "spikes are safe to cross while flat"],
		["Sx.E", "rw", DEAD, "spikes rise under you"],
		["Sx.E", "wr", DEAD, "spikes with the tips showing are about to rise"],
		["Sx.E", "wwr", DEAD, "raised spikes"],
		["Sx.E", "wwwrr", PLAYING, "spikes are flat again after three turns"],
	]:
		t.check(play(case[0], case[1]).status == case[2], case[3])


func test_backstab(t) -> void:
	var s := play("SR.E", "r")
	t.check(s.enemies.is_empty() and s.hero == Vector2i(1, 0) and s.status == PLAYING, "takes its tile")


func test_patrol_walks_and_turns(t) -> void:
	t.check(play("r..#\nS..E", "w").enemies[0].pos == Vector2i(1, 0), "one tile on")
	var turned := play("r#\nSE", "w").enemies[0]
	t.check(turned.pos == Vector2i(0, 0) and turned.facing == Vector2i.LEFT, "turns on the spot")


func test_spikes_beat_enemies(t) -> void:
	t.check(play("r.x.\nS..E", "ww").enemies.is_empty(), "they rise under a patrol")
	t.check(play("r..x\nS..E", "www").enemies.is_empty(), "a patrol walks onto raised ones")
	t.check(play("Sx.<E", "ww").enemies.is_empty(), "a hunter is lured onto them")


func test_what_a_hunter_notices(t) -> void:
	var s := play("S..<E", "w")
	t.check(s.enemies[0].mode == CHASING and s.enemies[0].pos == Vector2i(2, 0), "chases what it sees")
	for case: Array in [["S#<E", "a wall"], ["S.U<E", "another enemy"], ["S.>.E", "its back"]]:
		t.check(play(case[0], "w").enemies[-1].mode == CALM, "not past " + case[1])


func test_hunter_turns_the_corner_with_you(t) -> void:
	t.check(play("S..<\n.##E", "wd").enemies[0].mode == LOST, "loses sight")
	var hunter := play("S..<\n.##E", "wdw").enemies[0]
	t.check(hunter.pos == Vector2i(0, 0) and hunter.facing == Vector2i.DOWN and hunter.mode == CHASING,
		"turned at the corner and chasing again")
	t.check(play("S..<\n.##E", "wdww").status == DEAD, "without losing a turn")


func test_hunter_gives_up_and_goes_back(t) -> void:
	var s := play("S...<\n.####\n...E#", "wddr")
	t.check(s.enemies[0].pos == Vector2i(0, 0) and s.enemies[0].mode == LOST, "does not know where next")
	s = Rules.step(s, Vector2i.RIGHT)
	t.check(s.enemies[0].pos == Vector2i(0, 0) and s.enemies[0].mode == CALM, "looks for a turn, then gives up")
	for i in 4:
		s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[0].pos == Vector2i(4, 0) and s.enemies[0].facing == Vector2i.LEFT, "back at its post")


## It can lose the hero while it stands on its own post, looking another way than it does there.
func test_a_hunter_that_gives_up_on_its_post_turns_back(t) -> void:
	var s := RoomParser.parse("...<\n####\nS..E")
	s.enemies[0].facing = Vector2i.UP
	s.enemies[0].mode = LOST
	s.enemies[0].target = s.enemies[0].pos
	s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[0].mode == CALM and s.enemies[0].facing == Vector2i.UP, "gives up")
	s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[0].pos == Vector2i(3, 0) and s.enemies[0].facing == Vector2i.LEFT, "looks the way it did")


## A guard at its post never moves, so whoever wants past it takes another way, if there is one.
func test_the_way_back_goes_around_a_guard(t) -> void:
	for case: Array in [[">U..E\n.....\n#####\nS....", Vector2i(3, 0), "around the guard"],
			[">U..E\n#####\nS....", Vector2i(0, 0), "waits if there is no other way"]]:
		var s := RoomParser.parse(case[0])
		var hunter := s.enemies[0]
		hunter.post = Vector2i(3, 0)
		for i in 8:
			s = Rules.step(s, Rules.WAIT)
		t.check(s.enemies[0].pos == case[1], "%s: %s" % [case[2], s.enemies[0].pos])


func test_watched_tiles(t) -> void:
	for case: Array in [["S..LE", [Vector2i(2, 0)], "guard: the tile in front"],
			["S#..<\n....E", [Vector2i(3, 0), Vector2i(2, 0)], "hunter: up to the wall"],
			["LSE", [], "nothing past the edge"], ["S.RE", [], "never the exit"]]:
		var room := RoomParser.parse(case[0])
		t.check(Array(Rules.watched_tiles(room, room.enemies[0])) == case[1], case[2])


## The orange skull: where a patrol strikes after it has walked on or turned around this turn.
func test_where_a_patrol_strikes_next(t) -> void:
	for case: Array in [
		["..r#E\nS....", 0, Vector2i(1, 0), "behind a patrol at a wall"],
		["r...E\nS....", 0, Vector2i(2, 0), "two tiles ahead while it can walk on"],
		[".r.#E\nS....", 0, null, "not into a wall behind the next tile"],
		["..r.E\nS....", 0, null, "not on the exit, which always wins"],
		["r.L..\nS...E", 0, null, "not where another enemy stands"],
		["#r#.E\nS....", 0, null, "not into a wall"],
		["..R#E\nS....", 0, null, "a guard does not turn"],
		["..rL.\nS...E", 0, Vector2i(1, 0), "also when another enemy is in its way"],
		["..^..\n.....\n..u..\nS...E", 1, null, "another enemy stands two tiles ahead"],
		["....r\n.....\nS...E", 0, Vector2i(3, 0), "at the edge of the room"],
	]:
		var room := RoomParser.parse(case[0])
		t.check(Rules.next_danger(room, room.enemies[case[1]]) == case[2], case[3])
	# Whoever stands on the skull and waits is caught.
	var room := RoomParser.parse(".Sr#E")
	t.check(Rules.next_danger(room, room.enemies[0]) == room.hero, "the skull is under the hero")
	t.check(Rules.step(room, Rules.WAIT).status == DEAD, "and it is right")
	# Every skull in every room, a while long: true for whoever would stand there.
	for file in DirAccess.get_files_at(Floors.FOLDER):
		var state := RoomParser.parse(FileAccess.get_file_as_string(Floors.FOLDER + "/" + file))
		for turn in 24:
			for enemy in state.enemies:
				var danger: Variant = Rules.next_danger(state, enemy)
				if danger != null:
					var there := state.copy()
					there.hero = danger
					var after := Rules.step(there, Rules.WAIT)
					t.check(after.status == DEAD, "%s, turn %d: caught on the skull" % [file, turn])
			state.hero = Vector2i(-9, -9)
			state = Rules.step(state, Rules.WAIT)


func test_undo_restores_every_step(t) -> void:
	var session := RoomSession.new(RoomParser.parse("S...u\n.....\n..L.E\n\nshadow_step 1\ndistract 1"))
	t.check(not session.undo(), "nothing to undo at the start")
	t.check(not session.act(Vector2i.UP) and not session.undo(), "a refused move is not recorded")
	var states: Array[RoomState] = []
	var keys: Array[String] = []
	for action: HeroAction in [HeroAction.move(Vector2i.DOWN), HeroAction.distract(Vector2i.RIGHT),
			HeroAction.shadow_step(1), HeroAction.move(Vector2i.LEFT)]:
		states.append(session.state)
		keys.append(str(session.state.key()))
		t.check(session.perform(action), "allowed")
		t.check(str(states[-1].key()) == keys[-1], "the rules leave the old state alone")
	for i in range(keys.size() - 1, -1, -1):
		t.check(session.undo() and str(session.state.key()) == keys[i], "undo to step %d" % i)
	session.act(Vector2i.DOWN)
	session.restart()
	t.check(str(session.state.key()) == keys[0] and not session.undo(), "restart forgets the moves")
	var caught := RoomSession.new(RoomParser.parse("S.LE"))
	caught.act(Vector2i.RIGHT)
	t.check(caught.undo() and caught.state.status == PLAYING, "also after being caught")


## A forgotten field goes wrong only much later: in undo, or as a wrong answer from the solver.
func test_a_copy_keeps_every_field(t) -> void:
	for state: Object in [RoomState.new(), EnemyState.new()]:
		var fields: Array[String] = []
		for property in state.get_property_list():
			# These only describe the turn that led here.
			if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not property.name in ["beaten", "hurt", "looked", "asked"]:
				fields.append(property.name)
		for field in fields:
			var value: Variant = state.get(field)
			match typeof(value):
				TYPE_INT: state.set(field, value + 1)
				TYPE_BOOL: state.set(field, not value)
				TYPE_STRING: state.set(field, "someone")
				TYPE_VECTOR2I: state.set(field, Vector2i(3, 4))
				TYPE_VECTOR3I: state.set(field, Vector3i(3, 4, 5))
				TYPE_DICTIONARY: value[Vector2i(3, 4)] = true
				TYPE_ARRAY: value.append(EnemyState.new())
				_: t.check(false, "this test does not know what to do with " + field)
		if state is RoomState:
			var moved: RoomState = state.with_hero(Vector2i(7, 7))
			for field in fields:
				t.check(moved.get(field) == state.get(field) or field == "hero", field + " goes along with the hero")
		var other: Object = state.copy()
		for field in fields:
			if typeof(state.get(field)) == TYPE_ARRAY:
				t.check(other.get(field).size() == 1 and other.get(field)[0] != state.get(field)[0], field + " are copies too")
			else:
				t.check(other.get(field) == state.get(field), field)


func test_what_you_have_left_is_in_the_key(t) -> void:
	var room := RoomParser.parse("SE.B")
	for field: String in ["stride", "shadow_steps", "distracts", "noises", "stuck", "hits"]:
		var other := room.copy()
		var owner: Object = other if field in other else other.enemies[0]
		owner.set(field, owner.get(field) + 1)
		t.check(other.key() != room.key() and other.code() != room.code(), field)


## The search for the fewest turns plays this one turn for all the tiles the hero could step on,
## so it has to be the turn the rules play for each of them.
func test_the_turn_without_the_hero_is_the_turn_wherever_nobody_asked(t) -> void:
	var texts: Array[String] = [
		"..E...\n.r..U.\n..#...\n.o.=..\n..S...\n\ndivider 0 2 down gate\ndivider 3 1 right wall\n",
		".E....\n..d.v.\n.r....\n....l.\n..S...\n\nshadow_step 1\nnoise 1\ndistract 1\n",
		"E....\n.B...\n...#.\n..T.S\n\nnoise 1\n",
	]
	for file in DirAccess.get_files_at(Floors.FOLDER):
		if file.ends_with(".txt"):
			texts.append(FileAccess.get_file_as_string(Floors.FOLDER + "/" + file))
	var same := 0
	var caught := 0
	var rooms_with_some := 0
	for text in texts:
		var start := RoomParser.parse(text)
		t.check(start != null, "a room to try")
		var seen := {start.key(): true}
		var states: Array[RoomState] = [start]
		var index := 0
		var before := same
		while index < states.size() and index < 300:
			var state := states[index]
			index += 1
			for way: Array in Solver.ways_on(state):
				if way[1].status == RoomState.Status.PLAYING and not seen.has(way[2]):
					seen[way[2]] = true
					states.append(way[1])
			var alone := Rules.turn_without_hero(state)
			if alone == null:
				continue
			for move: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Rules.WAIT]:
				var to := state.hero + move
				var next := Rules.step(state, move)
				if next != null and Rules.is_caught_at_once(state, to):
					caught += 1
					t.check(next.status == RoomState.Status.DEAD, "caught at once on %s, turn %d" % [to, state.turn])
				# Stepping off crust changes the room.
				if move != Rules.WAIT and state.crust.has(state.hero):
					continue
				if next == null or alone.asked[to.y * state.size.x + to.x] == 1:
					continue
				same += 1
				if next.status != RoomState.Status.PLAYING or next.hero != to or next.code_of_world() != alone.code_of_world():
					t.check(false, "%s, turn %d, a step %s from %s: %s, and without the hero %s" % [text.get_slice("\n\n", 0).replace("\n", "/"), state.turn, move, state.hero, next.key(), alone.key()])
					return
		rooms_with_some += int(same > before)
	t.check(same > 5000 and rooms_with_some == texts.size(), "%d turns were the same, in %d of %d rooms" % [same, rooms_with_some, texts.size()])
	t.check(caught > 500, "%d steps were told to end at once" % caught)
