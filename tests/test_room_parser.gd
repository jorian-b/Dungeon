extends RefCounted


func test_reads_room(t) -> void:
	var s := RoomParser.parse("S.#\nxRE")
	t.check(s != null, "parses: " + RoomParser.last_error)
	t.check(s.size == Vector2i(3, 2), "size")
	t.check(s.hero == Vector2i(0, 0), "hero")
	t.check(s.exit == Vector2i(2, 1), "exit")
	t.check(s.walls.has(Vector2i(2, 0)), "wall")
	t.check(s.spikes.has(Vector2i(0, 1)) and not s.spikes_up(), "spikes start down")
	t.check(s.enemies[0].kind == EnemyState.Kind.GUARD, "guard")
	t.check(s.enemies[0].facing == Vector2i(1, 0), "guard faces right")


func test_reads_patrol_and_hunter(t) -> void:
	var s := RoomParser.parse("S.uE\n..<.")
	t.check(s.enemies[0].kind == EnemyState.Kind.PATROL, "patrol")
	t.check(s.enemies[0].facing == Vector2i(0, -1), "patrol faces up")
	t.check(s.enemies[1].kind == EnemyState.Kind.HUNTER, "hunter")
	t.check(s.enemies[1].facing == Vector2i(-1, 0), "hunter faces left")
	t.check(s.enemies[0].id != s.enemies[1].id, "separate ids")


func test_accepts_windows_line_endings(t) -> void:
	var s := RoomParser.parse("S.\r\n.E\r\n")
	t.check(s != null and s.size == Vector2i(2, 2), "size without the line endings")


func test_rejects_bad_rooms(t) -> void:
	for bad in ["", "..E", "S..", "SSE", "SEE", "S.E\n..", "S?E", "S....E", "S\n.\n.\n.\n.\n.\n.\nE"]:
		t.check(RoomParser.parse(bad) == null, "rejects: " + bad)
		t.check(RoomParser.last_error != "", "explains: " + bad)
