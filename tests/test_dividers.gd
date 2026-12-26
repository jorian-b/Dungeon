extends "res://tests/helper.gd"
## Dividers: a wall or a gate between two tiles, not on one.

const WALL := "\n\ndivider 0 0 right wall"


func test_a_wall_between_tiles(t) -> void:
	t.check(play("S.E" + WALL, "r") == null, "you can't walk through it")
	t.check(play("S.E\n..." + WALL, "drur").status == RoomState.Status.WON, "but around it")
	t.check(play(".S.E\n\ndivider 0 0 right wall", "l") == null, "from either side")
	t.check(play("S.\n.E\n\ndivider 0 0 down wall", "d") == null and play("S.\n.E\n\ndivider 0 0 down wall", "rd").status == RoomState.Status.WON,
		"and it can lie under a tile too")
	var room := RoomParser.parse("S...E" + WALL)
	t.check(room.walls.is_empty() and room.size == Vector2i(5, 1), "it takes no tile")


func test_nobody_sees_through_it(t) -> void:
	var open := RoomParser.parse("S..<\n...E")
	var shut := RoomParser.parse("S..<\n...E\n\ndivider 1 0 right wall")
	t.check(Rules.watched_tiles(open, open.enemies[0]).size() == 3, "a hunter watches the whole row")
	t.check(Rules.watched_tiles(shut, shut.enemies[0]) == [Vector2i(2, 0)], "up to the divider")
	t.check(play("S..<\n...E", "w").enemies[0].mode == EnemyState.Mode.CHASING, "so it sees you")
	t.check(play("S..<\n...E\n\ndivider 1 0 right wall", "ww").enemies[0].mode == EnemyState.Mode.CALM, "or not")
	var bull := RoomParser.parse("S.B\n..E\n\ndivider 0 0 right wall")
	t.check(not Vector2i(0, 0) in Rules.watched_tiles(bull, bull.enemies[0]), "nor does a bull")


func test_nobody_walks_through_it(t) -> void:
	var after := play("S....\n.r..E\n\ndivider 2 1 right wall", "w")
	t.check(after.enemies[0].pos == Vector2i(2, 1), "a patrol walks up to it")
	after = Rules.step(after, Vector2i.ZERO)
	t.check(after.enemies[0].pos == Vector2i(2, 1) and after.enemies[0].facing == Vector2i.LEFT, "and turns around")
	var room := RoomParser.parse("S...E\n.....\n\ndivider 1 0 right wall\nnoise 1")
	t.check(Rules.pebble_lands(room, Vector2i.RIGHT) == Vector2i(1, 0), "a pebble stops against it")
	var behind := RoomParser.parse("S..L.\n....E\n\ndivider 3 0 right wall\nshadow_step 1")
	t.check(Rules.shadow_step_target(behind, behind.enemies[0]) == null, "and there is no stepping behind someone with their back to it")


func test_a_gate_between_tiles(t) -> void:
	var gate := "\n\ndivider 1 0 right gate"
	t.check(play("S.E" + gate, "rr").status == RoomState.Status.WON, "open where nothing keeps it shut")
	t.check(play("S.E\n.o." + gate, "rr") == null, "shut while nobody stands on the plate")
	t.check(play("SoE" + gate, "rr").status == RoomState.Status.WON, "open while you do")
	t.check(play("S.E\n..B" + "\n\ndivider 0 0 right gate", "r") == null, "shut while a boss is up, in a room without plates")
	var room := RoomParser.parse("S.E\n.o." + gate)
	t.check(Rules.gates_closed(room) and not Rules.gates_closed(RoomParser.parse("S.E" + gate)), "all gates open and shut together")
	t.check(play("So.<.E\n\ndivider 1 0 right gate", "r").enemies[0].mode == EnemyState.Mode.CHASING, "an open one is seen through")
	t.check(Rules.watched_tiles(RoomParser.parse("S.o<.E\n\ndivider 0 0 right gate"), RoomParser.parse("S.o<.E\n\ndivider 0 0 right gate").enemies[0]).size() == 2,
		"a shut one is not")
	t.check(play("S.E\n.o." + gate, "drur") == null, "it shuts behind you, without hurting anyone")


func test_as_text(t) -> void:
	var text := "S..\n..E\n\nnoise 1\ndivider 1 0 down gate\ndivider 0 0 right wall\n"
	var room := RoomParser.parse(text)
	t.check(room != null and room.fences.size() == 1 and room.fence_gates.size() == 1, "read from the room's text")
	t.check(RoomWriter.write(room) == "S..\n..E\n\nnoise 1\ndivider 0 0 right wall\ndivider 1 0 down gate\n", "and written back in order: " + RoomWriter.write(room))
	t.check(RoomParser.parse(RoomWriter.write(room)).fence_gates == room.fence_gates, "the same again")
	for bad: String in ["divider 2 0 right wall", "divider 0 1 down wall", "divider 0 0 up wall", "divider 0 0 right door",
			"divider 0 0 right", "divider a 0 right wall", "divider -1 0 right wall"]:
		t.check(RoomParser.parse("S..\n..E\n\n" + bad) == null and RoomParser.last_error != "", "rejects: " + bad)
	var copy := room.copy()
	t.check(copy.fences == room.fences and copy.fence_gates == room.fence_gates, "a copy keeps them")
