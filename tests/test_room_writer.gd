extends "res://tests/helper.gd"
## Rooms as text again, and the search that stops when a room is too big for it.


func test_every_room_survives(t) -> void:
	for folder: String in ["res://rooms", "res://rooms/two_tiles"]:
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
	t.check(Solver.fewest_turns(load_room(9), 50) == Solver.TOO_BIG, "too big to tell")
	t.check(Solver.fewest_turns(load_room(9), 0) == Solver.solve(load_room(9)).size(), "no limit")


func test_a_search_can_be_called_off(t) -> void:
	var from := Time.get_ticks_msec()
	t.check(Solver.fewest_turns(load_room(9), 0, [true]) == Solver.TOO_BIG, "it gives up when told to")
	t.check(Time.get_ticks_msec() - from < 200, "at once")
	t.check(Solver.fewest_turns(RoomParser.parse("S..E"), 0, [false]) == 3, "and goes on otherwise")
