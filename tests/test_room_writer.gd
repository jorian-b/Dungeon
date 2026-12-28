extends "res://tests/helper.gd"
## Rooms as text again, and the search that stops when a room is too big for it.


## A room check: it looks at every room of the game.
func test_every_room_survives(t) -> void:
	for folder: String in [Floors.FOLDER, Floors.FOLDER + "/two_tiles"]:
		for file in DirAccess.get_files_at(folder):
			var room := RoomParser.parse(FileAccess.get_file_as_string(folder + "/" + file))
			var text := RoomWriter.write(room)
			var again := RoomParser.parse(text)
			var where := folder + "/" + file
			t.check(again != null, where + " parses again: " + RoomParser.last_error)
			if again == null:
				continue
			t.check(RoomWriter.write(again) == text, where + " gives the same text twice")
			t.check(again.size == room.size and again.walls == room.walls and again.spikes == room.spikes
				and again.plates == room.plates and again.gates == room.gates, where + " has the same tiles")
			t.check(again.hero == room.hero and again.exit == room.exit and again.key() == room.key()
				and again.kit == room.kit and again.hero_id == room.hero_id, where + " starts the same")


func test_text(t) -> void:
	var all := RoomParser.parse("S.#\nxo=\nUd<\nBTE\n\nnoise 2\nshadow_step 1")
	t.check(RoomWriter.write(all) == "S.#\nxo=\nUd<\nBTE\n\nshadow_step 1\nnoise 2\n", "every kind of tile")
	t.check(RoomWriter.write(RoomParser.parse("S.E")) == "S.E\n", "no empty line without abilities")
	var other := RoomParser.parse("S.E\n\nhero two_tiles")
	t.check(RoomWriter.write(other) == "S.E\n\nhero two_tiles\n", "made for another character")


func test_fewest_turns(t) -> void:
	t.check(Solver.fewest_turns(RoomParser.parse("S..E"), 1000) == 3, "three steps")
	t.check(Solver.fewest_turns(RoomParser.parse("S#E"), 1000) == Solver.NO_WAY, "no way")
	t.check(Solver.fewest_turns(example("guard"), 10) == Solver.TOO_BIG, "too big to tell")
	t.check(Solver.fewest_turns(example("guard"), 0) == Solver.solve(example("guard")).size(), "no limit")


func test_a_search_can_be_called_off(t) -> void:
	var from := Time.get_ticks_msec()
	t.check(Solver.fewest_turns(example("many_states"), 0, [true]) == Solver.TOO_BIG, "it gives up when told to")
	t.check(Time.get_ticks_msec() - from < 200, "at once")
	t.check(Solver.fewest_turns(RoomParser.parse("S..E"), 0, [false]) == 3, "and goes on otherwise")


func test_fewest_turns_counts_as_the_game_does(t) -> void:
	var with_shadow_steps := 0
	for file in DirAccess.get_files_at(Floors.FOLDER):
		if not file.ends_with(".txt"):
			continue
		var room := RoomParser.parse(FileAccess.get_file_as_string(Floors.FOLDER + "/" + file))
		Heroes.enter(room, "rogue")
		Heroes.equip(room, "rogue")
		with_shadow_steps += int(room.shadow_steps > 0)
		var turns := Solver.fewest_turns(room, 0)
		t.check(str(turns) == BestTurns.tell(room), "%s: %d, not %s" % [file, turns, BestTurns.tell(room)])
	t.check(with_shadow_steps > 3, "among them rooms where a shadow step takes no turn")


func test_fewest_turns_in_a_big_room(t) -> void:
	var open := "....E.....\n..........\n.r......#.\n..........\n....#.....\n......d...\n..........\n.#........\n......l...\n..........\n..........\n...#......\n..........\n....S.....\n"
	t.check(Solver.fewest_turns(RoomParser.parse(open), 300) == Solver.solve(RoomParser.parse(open)).size(),
		"it heads for the way out, and tries little else: %d" % Solver.fewest_turns(RoomParser.parse(open), 300))
	var shut := open.replace("\n..........\n.r", "\n##########\n.r")
	t.check(Solver.fewest_turns(RoomParser.parse(shut), 50) == Solver.NO_WAY, "walled off from the way out: no need to try")
	var fenced := RoomParser.parse("S.E\n...\n\ndivider 1 0 right wall\ndivider 1 1 right wall\n")
	t.check(Solver.fewest_turns(fenced, 50) == Solver.NO_WAY, "or by a wall between tiles")


func test_a_state_as_numbers_tells_the_same_states_apart(t) -> void:
	for name: String in ["many_states", "both_abilities", "spikes_and_a_lure", "bell_ringer", "warden"]:
		var keys := {}
		var codes := {}
		var queue: Array[RoomState] = [example(name)]
		var index := 0
		while index < queue.size() and keys.size() < 1500:
			var state := queue[index]
			index += 1
			for way in Solver.ways_on(state):
				codes[way[1].code()] = true
				if not keys.has(way[2]):
					keys[way[2]] = true
					queue.append(way[1])
		t.check(keys.size() > 100 and codes.size() == keys.size(), "%s: %d states by name, %d by numbers" % [name, keys.size(), codes.size()])


func test_the_quick_search_finds_what_the_rules_find(t) -> void:
	var rooms: Array[RoomState] = []
	for file in DirAccess.get_files_at(Floors.FOLDER):
		# Both would give up on these, which says nothing.
		if file.ends_with(".txt") and not file.get_basename().to_int() in [9, 15, 21, 102, 103]:
			rooms.append(RoomParser.parse(FileAccess.get_file_as_string(Floors.FOLDER + "/" + file)))
	for text: String in [
		# The two bosses that are left out above, in small.
		"....\n..T.\n....\n.#..\n....\nE.L.\n.^.S\n\nshadow_step 1\n",
		"E..#\n.W=.\n..o.\nS..U\n",
		"....E.....\nDDDDDDDDDD\n.r......#.\n..........\n....#.....\n...S..d...\n",
		"..E...\n.v..x.\n.r....\n...d..\nx...<.\n..S...\n",
		"..E...\n.r..U.\n..#...\n.o.=..\n..S...\n\ndivider 0 2 down gate\ndivider 3 1 right wall\n",
		".E....\n..d.v.\n.r....\n....l.\n..S...\n\nshadow_step 1\nnoise 1\n",
	]:
		rooms.append(RoomParser.parse(text))
		t.check(rooms[-1] != null, "a room to try")
	var same := 0
	for room in rooms:
		var quick := Solver.fewest_turns(room, 3000)
		var slow := TurnSearch.fewest(room, 3000, [], false)
		same += int(quick == slow and quick != Solver.TOO_BIG)
		t.check(quick == slow, "a room of %s: %d, and step by step %d" % [room.size, quick, slow])
	t.check(same > 15, "in %d rooms" % same)
	var wall := RoomParser.parse("....E.....\nDDDDDDDDDD\n.r......#.\n..........\n....#.....\n......d...\n..........\n.#........\n......l...\n..........\n..........\n...#......\n..........\n....S.....\n")
	var from := Time.get_ticks_msec()
	t.check(Solver.fewest_turns(wall, 60000) == Solver.NO_WAY and Time.get_ticks_msec() - from < 4000,
		"a big room that can't be won is searched to the end in good time: %d ms" % (Time.get_ticks_msec() - from))


## The fewest turns, found the plain way: every state the rules lead to, a turn at a time, and a
## shadow step takes none. Shares nothing with the search it is held against.
func _plainly(start: RoomState) -> int:
	var seen := {start.key(): true}
	var level: Array[RoomState] = [start]
	var turns := 0
	while not level.is_empty():
		var next: Array[RoomState] = []
		var index := 0
		while index < level.size():
			for action in Solver._actions(level[index]):
				var to := Rules.perform(level[index], action)
				if to == null or to.status == RoomState.Status.DEAD or seen.has(to.key()):
					continue
				if to.status == RoomState.Status.WON:
					return turns + (0 if action.kind == HeroAction.Kind.SHADOW_STEP else 1)
				seen[to.key()] = true
				if action.kind == HeroAction.Kind.SHADOW_STEP:
					level.append(to)
				else:
					next.append(to)
			index += 1
		level = next
		turns += 1
	return Solver.NO_WAY


func test_the_search_finds_what_a_plain_one_finds(t) -> void:
	for text: String in [
		# Hitting the Bell Ringer gives the shadow step back.
		"....\n..T.\n....\n.#..\n....\nE.L.\n.^.S\n\nshadow_step 1\n",
		".E...\n.#D..\n..r..\nT...S\n\nshadow_step 1\nnoise 1\n",
		"..E..\n.>...\n...d.\nD....\n..S..\n\nnoise 1\n",
		# The Warden breaks a gate, which then no longer shuts anyone in.
		"E..#\n.W=.\n..o.\nS..U\n\nnoise 1\n",
		"..E..\n.U.x.\n.....\n.o=l.\nS....\n",
		"E....\n.B...\n...#.\n....S\n",
		"..E.\n.v..\n..d.\n.S..\n\nshadow_step 2\n",
		"...E\n.##.\n.r..\nS..D\n\ndivider 1 3 right wall\n",
	]:
		var room := RoomParser.parse(text)
		t.check(room != null, "a room to try")
		var plain := _plainly(room)
		t.check(Solver.fewest_turns(room, 0) == plain, "%s: %d, plainly %d" % [text.get_slice("\n\n", 0).replace("\n", "/"), Solver.fewest_turns(room, 0), plain])
