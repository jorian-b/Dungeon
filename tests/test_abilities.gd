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


func test_distract_wears_off(t) -> void:
	var s := Rules.perform(room("....E\nr..S."), HeroAction.distract(Vector2i.RIGHT))
	for left in [3, 2, 1]:
		t.check(s.distracted == left, "%d turns to go" % left)
		t.check(s.enemies[0].pos == Vector2i(0, 1), "stands still")
		s = Rules.step(s, Rules.WAIT if left < 3 else Vector2i.UP)
	t.check(s.distracted == 0 and s.enemies[0].pos == Vector2i(0, 1), "comes to its senses")
	t.check(Rules.step(s, Rules.WAIT).enemies[0].pos == Vector2i(1, 1), "then walks again")


func test_everyone_looks_back_after_a_distraction(t) -> void:
	var s := Rules.perform(room("S...E\n..#..\nR.#.l\n....."), HeroAction.distract(Vector2i.UP))
	for i in 2:
		s = Rules.step(s, Rules.WAIT)
		t.check(s.enemies.all(func(e: EnemyState) -> bool: return e.facing == Vector2i.UP), "still turned")
	s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[0].facing == Vector2i.RIGHT and s.enemies[1].facing == Vector2i.LEFT, "as before")


func test_looking_back_at_the_hero_catches(t) -> void:
	var s := Rules.perform(room("S.L.E\n....."), HeroAction.distract(Vector2i.UP))
	s = Rules.step(Rules.step(s, Vector2i.RIGHT), Rules.WAIT)
	t.check(s.status == RoomState.Status.PLAYING, "harmless until then")
	t.check(Rules.next_danger(s, s.enemies[0]) == Vector2i(1, 0), "and the game can warn for it")
	t.check(Rules.step(s, Rules.WAIT).status == DEAD, "caught if you stay")
	t.check(Rules.step(s, Vector2i.DOWN).status == RoomState.Status.PLAYING, "fine if you leave")


func test_a_chaser_does_not_look_back(t) -> void:
	var s := Rules.perform(room("S.U.E\n....."), HeroAction.distract(Vector2i.LEFT))
	s = Rules.step(Rules.step(s, Vector2i.RIGHT), Vector2i.LEFT)
	t.check(s.enemies[0].pos == Vector2i(1, 0), "comes after you while the others are still dazed")
	t.check(s.enemies[0].facing == Vector2i.LEFT, "and keeps looking at you")


func test_distract_sets_up_backstab(t) -> void:
	var s := Rules.perform(room("S.<.E\n....."), HeroAction.distract(Vector2i.RIGHT))
	s = Rules.step(s, Vector2i.RIGHT)
	s = Rules.step(s, Vector2i.RIGHT)
	t.check(s != null and s.enemies.is_empty(), "one step, then stab")


func test_distract_only_from_stealth(t) -> void:
	var chased := Rules.step(room("S..<E"), Rules.WAIT)
	t.check(Rules.perform(chased, HeroAction.distract(Vector2i.RIGHT)) == null, "not while chased")


func test_shadow_step_not_onto_raised_spikes(t) -> void:
	var down := room("S...E\n..Lx.")
	t.check(Rules.perform(down, HeroAction.shadow_step(0)) != null, "fine while they are down")
	var up := Rules.step(Rules.step(down, Rules.WAIT), Rules.WAIT)
	t.check(up.spikes_up() and Rules.perform(up, HeroAction.shadow_step(0)) == null, "not while they are up")


func test_distracted_guard_chases_instead_of_catching(t) -> void:
	var s := Rules.perform(room("S.U.E\n....."), HeroAction.distract(Vector2i.LEFT))
	s = Rules.step(s, Vector2i.RIGHT)
	t.check(s.status == RoomState.Status.PLAYING, "spotted, not caught")
	t.check(s.enemies[0].mode == EnemyState.Mode.CHASING, "starts chasing")
	t.check(Rules.step(s, Rules.WAIT).status == DEAD, "caught if you stay")
	s = Rules.step(s, Vector2i.DOWN)
	t.check(s.enemies[0].pos == Vector2i(1, 0), "comes after you")


func test_guard_is_deadly_again_after_the_distraction(t) -> void:
	var s := Rules.perform(room("S..L.\n....E"), HeroAction.distract(Vector2i.UP))
	for i in 3:
		s = Rules.step(s, Rules.WAIT)
	s = Rules.step(Rules.step(s, Vector2i.RIGHT), Vector2i.RIGHT)
	t.check(s.status == DEAD, "caught as in room 1")


func test_guard_goes_back_after_a_chase(t) -> void:
	var s := RoomParser.parse("S....\n.###.\n...LE")
	var guard := s.enemies[0]
	guard.pos = Vector2i(1, 2)
	for i in 2:
		s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[0].pos == Vector2i(3, 2), "back at its post")
	t.check(s.enemies[0].facing == Vector2i.LEFT, "facing the way it did")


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


func test_turning_a_corner_is_stealth(t) -> void:
	var s := Rules.step(room("S..<.\n....E"), Rules.WAIT)
	t.check(Rules.perform(s, HeroAction.shadow_step(0)) == null, "not while in view")
	s = Rules.step(s, Vector2i.DOWN)
	t.check(s.enemies[0].mode == EnemyState.Mode.LOST, "out of view, but it knows which way")
	t.check(Rules.perform(s, HeroAction.shadow_step(0)) != null, "now you can")
	s = Rules.step(s, Rules.WAIT)
	t.check(Rules.perform(s, HeroAction.shadow_step(0)) == null, "seen again a turn later")
