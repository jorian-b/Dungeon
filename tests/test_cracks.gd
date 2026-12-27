extends "res://tests/helper.gd"
## Cracked tiles, which fall once someone steps off them: "c" in a room. "C" is one that holds once more.

const PLAYING := RoomState.Status.PLAYING
const CALM := EnemyState.Mode.CALM
const CHASING := EnemyState.Mode.CHASING


func test_a_cracked_tile_falls_behind_you(t) -> void:
	t.check(play("Sc.E", "rww").fallen.is_empty(), "it holds for as long as you stand on it")
	var s := play("Sc.E", "rr")
	t.check(s.fallen.has(Vector2i(1, 0)), "it falls when you step off")
	t.check(Rules.step(s, Vector2i.LEFT) == null, "nobody walks into the hole")
	t.check(not RoomParser.parse("Sc.E").fallen.has(Vector2i(1, 0)), "it is whole at the start")


func test_enemies_break_it_too(t) -> void:
	var s := play("rc.#\nS..E", "ww")
	t.check(s.fallen.has(Vector2i(1, 0)) and s.enemies[0].pos == Vector2i(2, 0), "under a patrol that walks on")
	s = play("rc.#\nS..E", "wwww")
	t.check(s.enemies[0].pos == Vector2i(2, 0), "and it can't go back")


func test_a_slightly_broken_tile_holds_twice(t) -> void:
	var once := play("SC.E", "rr")
	t.check(once.fallen.is_empty() and once.worn.has(Vector2i(1, 0)), "the first step off it only breaks it further")
	var back := play("SC.E", "rrll")
	t.check(back.fallen.has(Vector2i(1, 0)) and back.hero == Vector2i(0, 0), "the second one makes it fall")
	var shared := play("rC.#\nS..E", "wwww")
	t.check(shared.enemies[0].pos == Vector2i(1, 0) and shared.fallen.is_empty(), "an enemy wears it too, and can go back over it")
	t.check(play("rC.#\nS..E", "wwwww").fallen.has(Vector2i(1, 0)), "once")


func test_worn_is_part_of_the_state(t) -> void:
	var worn := play("SC.\n..E", "rdl")
	var whole := play("SC.\n..E", "dww")
	t.check(worn.hero == whole.hero and worn.key() != whole.key() and worn.code() != whole.code(), "two states apart")
	t.check(worn.copy().worn == worn.worn, "a copy has it")
	t.check(RoomWriter.write(RoomParser.parse("SCc\n..E")) == "SCc\n..E\n", "a room is written with both kinds")
	t.check(BestTurns.fingerprint(RoomParser.parse("SCc\n..E")) != BestTurns.fingerprint(RoomParser.parse("ScC\n..E")),
		"and the turn counter tells them apart")


func test_you_are_seen_across_a_hole(t) -> void:
	var s := play("Sc....<\n.#####E", "rlwww")
	t.check(s.status == PLAYING, "the hunter can't reach you")
	t.check(s.enemies[0].pos == Vector2i(2, 0) and s.enemies[0].mode == CHASING, "it stands at the edge and still sees you")
	var divided := play("Sc....<\n.#####E\n\ndivider 0 1 right wall", "rlwww")
	t.check(divided.enemies[0].mode == CHASING, "also in a room with a wall between two tiles")
	var watched := Rules.watched_tiles(s, s.enemies[0])
	t.check(watched == ([Vector2i(0, 0)] as Array[Vector2i]), "the tile behind the hole is marked, the hole is not")


func test_a_hunter_at_the_edge_gives_up(t) -> void:
	var s := play("Sc....<\n.#####E", "rlwwdwwwwwwww")
	t.check(s.enemies[0].pos == Vector2i(6, 0) and s.enemies[0].mode == CALM, "it walks back once it has lost you")


func test_no_way_back_to_its_post(t) -> void:
	var room := RoomParser.parse("Uc..\n##.#\n##S.\n##.E\n\nnoise 1")
	var s := Rules.step(Rules.perform(room, HeroAction.noise(Vector2i.UP)), Vector2i.RIGHT)
	for i in 10:
		s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[0].pos == Vector2i(2, 0) and s.enemies[0].mode == CALM, "a guard that broke the way stays where it is")


func test_shadow_step_goes_over_a_hole(t) -> void:
	var room := RoomParser.parse("Sc..R.E\n\nshadow_step 1")
	var next := Rules.perform(Rules.step(room, Vector2i.RIGHT), HeroAction.shadow_step(0))
	t.check(next.hero == Vector2i(3, 0) and next.fallen.has(Vector2i(1, 0)), "the tile you vanish from falls")
	var by_hole := play("Sc.E\n.D.#", "rr")
	t.check(Rules.shadow_step_target(by_hole, by_hole.enemies[0]) == null, "not into a hole")


func test_a_stab_onto_a_cracked_tile(t) -> void:
	var room := RoomParser.parse("Sc.E")
	var guard := RoomParser.parse("SR.E").enemies[0]
	room.enemies.append(guard)
	var s := Rules.step(room, Vector2i.RIGHT)
	t.check(s.enemies.is_empty() and s.fallen.is_empty(), "it holds you, and falls when you go on")
	t.check(Rules.step(s, Vector2i.RIGHT).fallen.size() == 1, "then it falls")


func test_a_hole_is_part_of_the_state(t) -> void:
	var whole := play("Sc.\n..E", "rdl")
	var other := play("Sc.\n..E", "dww")
	other.hero = whole.hero
	t.check(whole.hero == other.hero and whole.key() != other.key() and whole.code() != other.code(), "two states apart")
	t.check(whole.copy().fallen == whole.fallen, "a copy has it")
	t.check(RoomWriter.write(RoomParser.parse("Sc.\n..E")) == "Sc.\n..E\n", "a room is written with it")


func test_the_quick_search_knows_holes(t) -> void:
	for text: String in ["S.cE\n.c..", "Scc#\n.#cE\n.cc.", "Sc..<\n.#c#.\nE.c..", "S.c.l\nc#.#c\n..c.E", "#Sc.\n>.co\n.c#.\nE=c.",
			"Sc..R\n.c#c.\nE=co.\n\nshadow_step 1", "Sc..U\n.cc..\n.<c.E\n\nnoise 1", "S..c<\n.##c#\n..c.E", "SC.C<\n.#C#.\nE.C.v", "S.C.R\nC#.#C\n..<.E\n\nshadow_step 1"]:
		var room := RoomParser.parse(text)
		var won := Solver.fewest_turns(room, 0)
		t.check(won == TurnSearch.fewest(room, 0, [], false), "as many turns as by the rules: " + text)
