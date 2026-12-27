extends "res://tests/helper.gd"
## The room in the builder: whatever is done to it, it stays a room the game can play.


func _draft(text: String) -> RoomDraft:
	return RoomDraft.from_text(text)


func test_text_and_back(t) -> void:
	var text := FileAccess.get_file_as_string("res://rooms/14.txt")
	var draft := _draft(text)
	t.check(draft.size == Vector2i(5, 7) and draft.shadow_steps == 1 and draft.noises == 1, "size and abilities")
	t.check(draft.to_text() == RoomWriter.write(RoomParser.parse(text)), "the same room again")
	t.check(draft.to_room().key() == RoomParser.parse(text).key(), "that plays the same")
	t.check(_draft("S") == null, "not from what is no room")
	t.check(RoomDraft.PIECES.all(func(piece: String) -> bool: return RoomDraft.NAMES.has(piece)), "every piece has a name")


func test_placing(t) -> void:
	var draft := _draft("E..\n..S")
	t.check(draft.place(Vector2i(1, 0), "#") and draft.to_text() == "E#.\n..S\n", "a wall")
	t.check(not draft.place(Vector2i(1, 0), "#"), "the same again changes nothing")
	t.check(draft.place(Vector2i(1, 0), "x") and draft.symbol_at(Vector2i(1, 0)) == "x", "something else replaces it")
	t.check(draft.place(Vector2i(1, 0), ".") and draft.to_text() == "E..\n..S\n", "floor erases")
	t.check(not draft.place(Vector2i(5, 5), "#") and not draft.place(Vector2i(-1, 0), "#"), "not outside the room")
	t.check(not draft.place(Vector2i(1, 1), "?"), "not what is no piece")


func test_start_and_exit(t) -> void:
	var draft := _draft("E#.\n..S")
	t.check(not draft.place(Vector2i(0, 0), "#") and not draft.place(Vector2i(2, 1), "."), "they can't be erased")
	t.check(not draft.place(Vector2i(2, 1), "E") and not draft.place(Vector2i(0, 0), "S"), "or put on each other")
	t.check(draft.place(Vector2i(1, 0), "S") and draft.to_text() == "ES.\n...\n", "the start moves, over a wall too")
	t.check(draft.place(Vector2i(2, 0), "E") and draft.to_text() == ".SE\n...\n", "and so does the exit")
	t.check(not draft.place(Vector2i(0, 1), "E") and draft.to_text() == ".SE\n...\n", "but only along the back row, where its arch is in the wall")
	t.check(_draft("S..\n...\n..E").to_text() == "S.E\n...\n...\n", "an exit that was somewhere else moves there")


func test_turning(t) -> void:
	var draft := _draft("S...E")
	for piece: String in ["D", "d", "v"]:
		draft.place(Vector2i(2, 0), piece)
		var seen := draft.symbol_at(Vector2i(2, 0))
		for i in 4:
			draft.place(Vector2i(2, 0), piece)
			seen += draft.symbol_at(Vector2i(2, 0))
		t.check(seen == {"D": "DLURD", "d": "dlurd", "v": "v<^>v"}[piece], piece + " turns a quarter each time: " + seen)
	draft.place(Vector2i(2, 0), "D")
	draft.place(Vector2i(2, 0), "D")
	draft.place(Vector2i(2, 0), "v")
	t.check(draft.symbol_at(Vector2i(2, 0)) == "v", "another kind starts facing down")
	draft.place(Vector2i(2, 0), "B")
	t.check(not draft.place(Vector2i(2, 0), "B"), "a bull does not turn")


func test_resizing(t) -> void:
	var draft := _draft("E#...\n.....\n....S")
	draft.resize(Vector2i(3, 5))
	t.check(draft.to_text() == "E#.\n...\n..S\n...\n...\n", "cut off on the right, more floor below: " + draft.to_text())
	draft.resize(Vector2i(19, 19))
	t.check(draft.size == Vector2i(10, 14), "never larger than the largest room")
	t.check(draft.to_room() != null and draft.to_room().size == Vector2i(10, 14), "which the game can still play")
	draft = _draft("S....\n.....\n....E")
	draft.resize(Vector2i(1, 1))
	t.check(draft.to_text() == "E\nS\n", "never too small for a start and an exit: " + draft.to_text())
	draft = _draft("..#\n.#S\n..E")
	draft.resize(Vector2i(2, 3))
	t.check(draft.to_text() == ".E\nS#\n..\n", "they move to the nearest floor that is left: " + draft.to_text())
	draft = _draft("##S\n##E")
	draft.resize(Vector2i(2, 2))
	t.check(draft.to_text() == "SE\n##\n", "or onto something else when no floor is left: " + draft.to_text())
	draft = _draft("#S#E")
	draft.resize(Vector2i(2, 1))
	t.check(draft.to_text() == "ES\n", "and never onto each other: " + draft.to_text())


func test_abilities(t) -> void:
	var draft := _draft("S.E")
	draft.set_kit(12, -3)
	t.check(draft.shadow_steps == 9 and draft.noises == 0, "between 0 and 9")
	draft.set_kit(2, 1)
	t.check(draft.to_text() == "S.E\n\nshadow_step 2\nnoise 1\n", "in the text")


func test_it_stays_a_room(t) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var draft := _draft(BuiltRooms.NEW_ROOM)
	var broken := ""
	for i in 300:
		match random.randi_range(0, 9):
			0:
				draft.resize(Vector2i(random.randi_range(0, 11), random.randi_range(0, 15)))
			1:
				draft.set_kit(random.randi_range(-1, 10), random.randi_range(-1, 10))
			_:
				draft.place(Vector2i(random.randi_range(-1, 10), random.randi_range(-1, 14)),
					RoomDraft.PIECES[random.randi_range(0, RoomDraft.PIECES.size() - 1)])
		if RoomParser.parse(draft.to_text()) == null and broken == "":
			broken = "%s after %d changes: %s" % [RoomParser.last_error, i, draft.to_text()]
	t.check(broken == "", "after anything you do: " + broken)


func test_dividers(t) -> void:
	var draft := _draft("S.E\n...")
	t.check(draft.set_divider(Vector3i(0, 0, 0), "wall") and draft.divider_at(Vector3i(0, 0, 0)) == "wall", "a wall between two tiles")
	t.check(not draft.set_divider(Vector3i(0, 0, 0), "wall"), "the same again changes nothing")
	t.check(draft.set_divider(Vector3i(1, 0, 1), "gate") and draft.set_divider(Vector3i(0, 0, 0), "gate"), "a gate, also over a wall")
	t.check(draft.to_text() == "S.E\n...\n\ndivider 0 0 right gate\ndivider 1 0 down gate\n", "in the text: " + draft.to_text())
	t.check(draft.set_divider(Vector3i(0, 0, 0), "") and draft.divider_at(Vector3i(0, 0, 0)) == "" and not draft.set_divider(Vector3i(0, 0, 0), ""),
		"nothing takes it away")
	t.check(not draft.set_divider(Vector3i(2, 0, 0), "wall") and not draft.set_divider(Vector3i(0, 1, 1), "wall")
		and not draft.set_divider(Vector3i(-1, 0, 0), "wall") and not draft.set_divider(Vector3i(0, 0, 0), "door"), "only between two tiles of the room")
	draft.set_kit(1, 0)
	draft.set_divider(Vector3i(1, 0, 0), "wall")
	var again := _draft(draft.to_text())
	t.check(again.to_text() == draft.to_text() and again.to_text() == RoomWriter.write(draft.to_room()), "read back as it was written")
	t.check(draft.to_room().fences.has(Vector3i(1, 0, 0)) and draft.to_room().fence_gates.has(Vector3i(1, 0, 1)), "and the game knows them")
	draft.resize(Vector2i(2, 1))
	t.check(draft.dividers.is_empty() and draft.to_room() != null, "what no longer lies between two tiles goes with them")
