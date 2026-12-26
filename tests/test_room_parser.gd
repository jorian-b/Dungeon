extends RefCounted


func test_reads_room(t) -> void:
	var s := RoomParser.parse("S.#.\r\nxRuE\r\n..<.\r\n\r\nshadow_step 2\r\ndistract 1\r\n")
	t.check(s != null, "parses: " + RoomParser.last_error)
	t.check(s.size == Vector2i(4, 3) and s.hero == Vector2i(0, 0) and s.exit == Vector2i(3, 1), "layout")
	t.check(s.walls.has(Vector2i(2, 0)), "wall")
	t.check(s.spikes.has(Vector2i(0, 1)) and not s.spikes_up(), "spikes start down")
	var kinds := s.enemies.map(func(e: EnemyState) -> Array: return [e.id, e.kind, e.facing])
	t.check(kinds == [[0, EnemyState.Kind.GUARD, Vector2i.RIGHT], [1, EnemyState.Kind.PATROL, Vector2i.UP],
		[2, EnemyState.Kind.HUNTER, Vector2i.LEFT]], "enemies in reading order")
	t.check(s.shadow_steps == 2 and s.distracts == 1, "skills")
	t.check(RoomParser.parse("S.E").shadow_steps == 0, "no skills by default")


func test_rejects_bad_rooms(t) -> void:
	for bad in ["", "..E", "S..", "SSE", "SEE", "S.E\n..", "S?E",
			"S.E\n\nfireball 1", "S.E\n\ndistract", "S.E\n\ndistract x", "S.E\n\ndistract -1"]:
		t.check(RoomParser.parse(bad) == null and RoomParser.last_error != "", "rejects: " + bad)


func test_sizes(t) -> void:
	var wide := "S" + ".".repeat(8) + "E"
	t.check(RoomParser.parse(wide + ("\n" + ".".repeat(10)).repeat(13)) != null, "a room of your own can be twice as large")
	t.check(RoomParser.parse(wide + ".") == null and RoomParser.parse(wide + ("\n" + ".".repeat(10)).repeat(14)) == null, "but no larger")
	t.check(RoomParser.MAX_SIZE == Vector2i(5, 7), "the rooms of the game stay as they are")
