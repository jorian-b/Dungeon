extends RefCounted

const KIT := "\n\nshadow_step 1\ndistract 1"
const DEAD := RoomState.Status.DEAD
const PLAYING := RoomState.Status.PLAYING


func room(map: String) -> RoomState:
	return RoomParser.parse(map + KIT)


func test_shadow_step_lands_behind(t) -> void:
	var s := Rules.perform(room("S.L.E"), HeroAction.shadow_step(0))
	t.check(s.hero == Vector2i(3, 0), "behind the guard")
	t.check(s.shadow_steps == 0 and s.turn == 0, "one use spent, but no turn")
	t.check(Rules.step(s, Vector2i.LEFT).enemies.is_empty(), "can backstab straight away")


func test_shadow_step_onto_a_red_square_is_deadly(t) -> void:
	# Behind the second enemy is the square in front of the first.
	for first: String in ["R", "r", ">"]:
		var s := Rules.perform(room("%s.R.E\n....S" % first), HeroAction.shadow_step(1))
		t.check(s != null and s.status == RoomState.Status.DEAD and s.caught_by == 0, first + " knocks you out")
	var further := Rules.perform(room(">..RE\n....S"), HeroAction.shadow_step(1))
	t.check(further.status == RoomState.Status.PLAYING, "an orange square is not deadly yet")
	var dazed := Rules.perform(room("R.R.E\n....S"), HeroAction.distract(Vector2i.RIGHT))
	t.check(Rules.perform(dazed, HeroAction.shadow_step(1)).status == RoomState.Status.PLAYING, "nor is one while they are distracted")


func test_a_distraction_does_not_shorten_anyones_sight(t) -> void:
	var hunter := Rules.perform(room("v...E\n.....\n....S"), HeroAction.distract(Vector2i.RIGHT))
	t.check(Rules.watched_tiles(hunter, hunter.enemies[0]).size() == 3, "a hunter still sees its whole row")
	var guard := Rules.perform(room("D...E\n.....\n....S"), HeroAction.distract(Vector2i.RIGHT))
	t.check(Rules.watched_tiles(guard, guard.enemies[0]).size() == 1, "a guard only the next tile, as always")
	var seen := Rules.perform(room("v...E\n..S.."), HeroAction.distract(Vector2i.RIGHT))
	seen = Rules.step(seen, Vector2i.UP)
	t.check(seen.status == PLAYING and seen.enemies[0].mode == EnemyState.Mode.CHASING, "a hunter spots you down its row")
	t.check(seen.enemies[0].pos == Vector2i.ZERO, "but is too slow to follow yet")


func test_shadow_step_refused(t) -> void:
	for case: Array in [["S.L#E", "wall"], ["S.LE.", "exit"], ["S..EL", "edge"], ["S.LUE", "another enemy"],
			[".SR.E", "already there"]]:
		t.check(Rules.perform(room(case[0]), HeroAction.shadow_step(0)) == null, case[1])
	t.check(Rules.perform(room("S.L.E"), HeroAction.shadow_step(7)) == null, "no such enemy")
	t.check(Rules.perform(RoomParser.parse("S.L.E"), HeroAction.shadow_step(0)) == null, "none left")
	var spikes := room("S...E\n..Lx.")
	t.check(Rules.perform(spikes, HeroAction.shadow_step(0)) != null, "fine onto flat spikes")
	spikes = Rules.step(Rules.step(spikes, Rules.WAIT), Rules.WAIT)
	var spiked := Rules.perform(spikes, HeroAction.shadow_step(0))
	t.check(spiked != null and spiked.status == RoomState.Status.DEAD, "onto raised spikes is allowed, and deadly")
	t.check(spiked != null and spiked.hero == Vector2i(3, 1) and spiked.caught_by == -1, "nobody caught it")


func test_skills_only_from_stealth(t) -> void:
	var s := Rules.step(room("S..<.\n....E"), Rules.WAIT)
	t.check(Rules.perform(s, HeroAction.shadow_step(0)) == null, "no shadow step in view")
	t.check(Rules.perform(s, HeroAction.distract(Vector2i.UP)) == null, "no distract in view")
	s = Rules.step(s, Vector2i.DOWN)
	t.check(s.enemies[0].mode == EnemyState.Mode.LOST, "around the corner it has lost you")
	t.check(Rules.perform(s, HeroAction.shadow_step(0)) != null, "so now you can")
	s = Rules.step(s, Rules.WAIT)
	t.check(Rules.perform(s, HeroAction.shadow_step(0)) == null, "seen again a turn later")


func test_no_skills_in_front_of_an_enemy(t) -> void:
	# As when a guard turns to walk back to its post and finds the hero in its way.
	var s := room(".SL.E")
	t.check(not Rules.is_in_stealth(s), "it looks straight at the hero")
	t.check(Rules.perform(s, HeroAction.shadow_step(0)) == null, "no shadow step")
	t.check(Rules.perform(s, HeroAction.distract(Vector2i.UP)) == null, "no distract")
	t.check(Rules.is_in_stealth(room("S.L.E")), "a tile further away it does not see the hero")


func test_distract_turns_everyone_for_three_turns(t) -> void:
	var s := Rules.perform(room("S...E\n..#..\nR.#.l\n.....\n.#..<"), HeroAction.distract(Vector2i.UP))
	t.check(s.distracts == 0 and s.turn == 1, "uses one and a turn")
	for left in [3, 2, 1]:
		t.check(s.distracted == left, "%d turns to go" % left)
		t.check(s.enemies.all(func(e: EnemyState) -> bool: return e.facing == Vector2i.UP), "all look up")
		t.check(s.enemies[1].pos == Vector2i(4, 2), "the patrol stands still")
		s = Rules.step(s, Rules.WAIT)
	var facings := s.enemies.map(func(e: EnemyState) -> Vector2i: return e.facing)
	t.check(facings == [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.LEFT], "then they look back")
	t.check(Rules.step(s, Rules.WAIT).enemies[1].pos == Vector2i(3, 2), "and the patrol walks again")
	t.check(Rules.perform(room("S...E"), HeroAction.distract(Vector2i.UP)) == null, "refused with nobody there")


func test_looking_back_at_the_hero_catches(t) -> void:
	var s := Rules.perform(room("S.L.E\n....."), HeroAction.distract(Vector2i.UP))
	s = Rules.step(Rules.step(s, Vector2i.RIGHT), Rules.WAIT)
	t.check(s.status == PLAYING, "harmless until then")
	t.check(Rules.next_danger(s, s.enemies[0]) == Vector2i(1, 0), "and the game can warn for it")
	t.check(Rules.step(s, Rules.WAIT).status == DEAD, "caught if you stay")
	t.check(Rules.step(s, Vector2i.DOWN).status == PLAYING, "fine if you leave")


func test_distracted_enemies_chase_instead_of_catching(t) -> void:
	for map in ["S.U.E\n.....", "S.l.E\n....."]:
		var s := Rules.perform(room(map), HeroAction.distract(Vector2i.LEFT))
		s = Rules.step(s, Vector2i.RIGHT)
		t.check(s.status == PLAYING and s.enemies[0].mode == EnemyState.Mode.CHASING, "spotted, not caught")
		t.check(Rules.step(s, Rules.WAIT).status == DEAD, "caught if you stay")
		s = Rules.step(s, Vector2i.DOWN)
		t.check(s.enemies[0].pos == Vector2i(1, 0), "comes after you")


func test_a_distracted_enemy_follows_you_with_its_eyes(t) -> void:
	# Straight up, or first away from it in full view and then up: it sees you go either way.
	for way: Array in [[Vector2i.UP, Vector2i.UP], [Vector2i.LEFT, Vector2i.UP]]:
		var s := Rules.perform(room("E....\n.....\n.....\n..SD.\n....."), HeroAction.distract(Vector2i.LEFT))
		for direction: Vector2i in way:
			s = Rules.step(s, direction)
		s = Rules.step(s, Rules.WAIT)
		t.check(s.enemies[0].mode == EnemyState.Mode.CHASING, "still after you: %s" % [way])


func test_guard_goes_back_after_a_chase(t) -> void:
	var s := RoomParser.parse("S....\n.###.\n...LE")
	s.enemies[0].pos = Vector2i(1, 2)
	s = Rules.step(Rules.step(s, Rules.WAIT), Rules.WAIT)
	t.check(s.enemies[0].pos == Vector2i(3, 2) and s.enemies[0].facing == Vector2i.LEFT, "back at its post")


func test_a_guard_on_its_way_back_chases_whoever_is_right_in_front(t) -> void:
	var s := RoomParser.parse("..S..\n.....\n...LE")
	s.enemies[0].pos = Vector2i(0, 0)
	s.enemies[0].facing = Vector2i.RIGHT
	var far := Rules.step(s, Vector2i.RIGHT)
	t.check(far.enemies[0].mode == EnemyState.Mode.CALM, "not from two steps away")
	s = Rules.step(s, Rules.WAIT)
	t.check(s.status == RoomState.Status.PLAYING and s.enemies[0].mode == EnemyState.Mode.CHASING, "it sees you, with a moment to get away")
	t.check(Rules.step(s, Rules.WAIT).status == RoomState.Status.DEAD, "but no more than that")
	s = Rules.step(s, Vector2i.DOWN)
	t.check(s.enemies[0].pos == Vector2i(2, 0) and s.enemies[0].mode == EnemyState.Mode.CHASING
		and s.enemies[0].facing == Vector2i.DOWN, "and it comes after you round the corner")
