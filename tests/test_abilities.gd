extends RefCounted

const KIT := "\n\nshadow_step 1\ndistract 1"
const DEAD := RoomState.Status.DEAD


func room(map: String) -> RoomState:
	return RoomParser.parse(map + KIT)


func test_reads_kit(t) -> void:
	var s := RoomParser.parse("S.E\n\nshadow_step 2\ndistract 1")
	t.check(s != null and s.shadow_steps == 2 and s.distracts == 1, "both counts")
	t.check(RoomParser.parse("S.E").shadow_steps == 0, "none by default")
	for bad in ["S.E\n\nfireball 1", "S.E\n\ndistract", "S.E\n\ndistract x", "S.E\n\ndistract -1"]:
		t.check(RoomParser.parse(bad) == null and RoomParser.last_error != "", "rejects: " + bad)


func test_shadow_step_lands_behind(t) -> void:
	var start := room("S.L.E")
	var s := Rules.perform(start, HeroAction.shadow_step(0))
	t.check(s.hero == Vector2i(3, 0), "behind the guard")
	t.check(s.shadow_steps == 0, "one use spent")
	t.check(s.turn == 0 and s.status == RoomState.Status.PLAYING, "no turn used")
	t.check(start.hero == Vector2i(0, 0) and start.shadow_steps == 1, "original untouched")
	t.check(Rules.step(s, Vector2i.LEFT).enemies.is_empty(), "can backstab straight away")


func test_shadow_step_refused(t) -> void:
	for map in ["S.L#E", "S.LE.", "S..EL", "S.LUE", ".SR.E"]:
		var why: String = "wall, exit, edge, another enemy, already there: " + map
		t.check(Rules.perform(room(map), HeroAction.shadow_step(0)) == null, why)
	t.check(Rules.perform(room("S.L.E"), HeroAction.shadow_step(7)) == null, "no such enemy")
	t.check(Rules.perform(RoomParser.parse("S.L.E"), HeroAction.shadow_step(0)) == null, "none left")


func test_distract_turns_everyone(t) -> void:
	var s := Rules.perform(room("S.L.E\nr..<."), HeroAction.distract(Vector2i.UP))
	t.check(s.enemies.all(func(e: EnemyState) -> bool: return e.facing == Vector2i.UP), "all look up")
	t.check(s.enemies[1].pos == Vector2i(0, 1), "patrol stands still")
	t.check(s.distracts == 0 and s.turn == 1, "uses one and a turn")


func test_distract_lasts_two_turns(t) -> void:
	var s := Rules.perform(room("....E\nr..S."), HeroAction.distract(Vector2i.RIGHT))
	s = Rules.step(s, Vector2i.UP)
	t.check(s.enemies[0].pos == Vector2i(0, 1), "still there after your next step")
	s = Rules.step(s, Vector2i.LEFT)
	t.check(s.enemies[0].pos == Vector2i(1, 1), "then moves again")


func test_distract_sets_up_backstab(t) -> void:
	var s := Rules.perform(room("S.<.E\n....."), HeroAction.distract(Vector2i.RIGHT))
	s = Rules.step(s, Vector2i.RIGHT)
	s = Rules.step(s, Vector2i.RIGHT)
	t.check(s != null and s.enemies.is_empty(), "one step, then stab")


func test_distract_shakes_off_hunter(t) -> void:
	var s := Rules.step(room("S..<E"), Rules.WAIT)
	s = Rules.perform(s, HeroAction.distract(Vector2i.RIGHT))
	t.check(s.enemies[0].mode == EnemyState.Mode.CALM, "forgets the hero")


func test_distract_toward_you_is_dangerous(t) -> void:
	var s := Rules.perform(room("SU..E"), HeroAction.distract(Vector2i.LEFT))
	t.check(s.status == DEAD, "still attacks the tile in front")


func test_distract_refused(t) -> void:
	t.check(Rules.perform(room("S...E"), HeroAction.distract(Vector2i.UP)) == null, "nobody to distract")
	t.check(Rules.perform(RoomParser.parse("S.L.E"), HeroAction.distract(Vector2i.UP)) == null, "none left")


func test_distracted_hunter_watches_only_in_front(t) -> void:
	var s := Rules.perform(room("S....\n<...E"), HeroAction.distract(Vector2i.RIGHT))
	t.check(Rules.watched_tiles(s, s.enemies[0]) == [Vector2i(1, 1)], "will not chase next turn")


func test_undo_gives_the_use_back(t) -> void:
	var session := RoomSession.new(room("S.L.E"))
	t.check(session.perform(HeroAction.shadow_step(0)), "done")
	t.check(session.undo() and session.state.shadow_steps == 1, "use returned")


func test_solver_uses_abilities(t) -> void:
	var map := "S#L.E\n.#..."
	t.check(Solver.solve(RoomParser.parse(map)).is_empty(), "impossible without")
	var solution := Solver.solve(room(map))
	t.check(solution.size() == 2, "shadow step, then one move")
	t.check(solution[0].kind == HeroAction.Kind.SHADOW_STEP, "starts with the shadow step")


func test_shadow_step_needs_stealth(t) -> void:
	var chased := Rules.step(room("S..<.\n....E"), Rules.WAIT)
	t.check(Rules.perform(chased, HeroAction.shadow_step(0)) == null, "not while chased")
	var searched := Rules.step(chased, Vector2i.DOWN)
	t.check(searched.enemies[0].mode == EnemyState.Mode.LOST, "being searched for")
	t.check(Rules.perform(searched, HeroAction.shadow_step(0)) == null, "not while searched for")
	var unseen := room("S#.<.\n....E")
	t.check(Rules.perform(unseen, HeroAction.shadow_step(0)) != null, "fine while unseen")
