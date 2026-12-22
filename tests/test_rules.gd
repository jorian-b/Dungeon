extends RefCounted

const MOVES := {
	"u": Vector2i.UP, "r": Vector2i.RIGHT, "d": Vector2i.DOWN, "l": Vector2i.LEFT, "w": Vector2i.ZERO,
}
const PLAYING := RoomState.Status.PLAYING
const WON := RoomState.Status.WON
const DEAD := RoomState.Status.DEAD


func play(t, room: String, moves: String) -> RoomState:
	var state := RoomParser.parse(room)
	for move in moves:
		var next := Rules.step(state, MOVES[move])
		t.check(next != null, "move '%s' of '%s' is allowed" % [move, moves])
		if next == null:
			return state
		state = next
	return state


func refused(t, room: String, move: String) -> void:
	t.check(Rules.step(RoomParser.parse(room), MOVES[move]) == null, "refuses '%s'" % move)


func test_exit_wins(t) -> void:
	t.check(play(t, "SE", "r").status == WON, "won")


func test_exit_beats_guard(t) -> void:
	t.check(play(t, "SEL", "r").status == WON, "won")


func test_wall_refused(t) -> void:
	refused(t, "S#E", "r")


func test_edge_refused(t) -> void:
	refused(t, "S.E", "u")
	refused(t, "S.E", "l")


func test_backstab(t) -> void:
	var s := play(t, "SR.E", "r")
	t.check(s.enemies.is_empty(), "enemy gone")
	t.check(s.hero == Vector2i(1, 0), "hero took its tile")
	t.check(s.status == PLAYING, "still playing")


func test_no_front_stab(t) -> void:
	refused(t, "SLE", "r")


func test_no_side_stab(t) -> void:
	refused(t, "SU.E", "r")


func test_guard_catches(t) -> void:
	t.check(play(t, "S.LE", "r").status == DEAD, "caught")


func test_guard_ignores_side(t) -> void:
	t.check(play(t, "S.UE", "r").status == PLAYING, "safe beside a guard")


func test_patrol_walks(t) -> void:
	t.check(play(t, "r..#\nS..E", "w").enemies[0].pos == Vector2i(1, 0), "one tile on")


func test_patrol_turns(t) -> void:
	var s := play(t, "r#\nSE", "w")
	t.check(s.enemies[0].pos == Vector2i(0, 0), "stays")
	t.check(s.enemies[0].facing == Vector2i.LEFT, "faces back")


func test_patrol_catches(t) -> void:
	t.check(play(t, "S.l.E", "w").status == DEAD, "walks up and strikes in one go")
	t.check(play(t, "S..lE", "w").status == PLAYING, "not from further away")


func test_a_distracted_patrol_chases_instead(t) -> void:
	var s := play(t, "S.l.E\n\ndistract 1", "")
	s = Rules.perform(s, HeroAction.distract(Vector2i.LEFT))
	s = Rules.step(s, Vector2i.RIGHT)
	t.check(s.status == PLAYING, "no knock-out while distracted")
	t.check(s.enemies[0].mode == EnemyState.Mode.CHASING, "but it is after you")


func test_patrol_turning_around_attacks(t) -> void:
	var s := play(t, "S.r#E", "r")
	t.check(s.status == DEAD, "turns around and strikes in one go")
	t.check(play(t, "S.r#E", "w").status == PLAYING, "not from further away")


func test_remembers_who_caught_the_hero(t) -> void:
	t.check(play(t, "S.LE", "r").get("caught_by") == 0, "the guard")
	t.check(play(t, "Sx.E", "wwr").get("caught_by") == -1, "nobody, it was the spikes")


func test_spikes_catch(t) -> void:
	t.check(play(t, "Sx.E", "rw").status == DEAD, "they rise under you if you stay")
	t.check(play(t, "Sx.E", "wr").status == DEAD, "with the tips showing they are about to rise")
	var s := play(t, "Sx.E", "wwr")
	t.check(s.status == DEAD, "never walk onto raised spikes")
	t.check(s.spikes_up(), "still up, so you can see why")


func test_spikes_timed(t) -> void:
	var s := play(t, "Sx.E", "rr")
	t.check(s.status == PLAYING and s.hero == Vector2i(2, 0), "safe to cross while flat")
	s = play(t, "Sx.E", "wwwrr")
	t.check(s.status == PLAYING and s.hero == Vector2i(2, 0), "flat again after three turns")


func test_spikes_catch_enemy(t) -> void:
	t.check(play(t, "r.x.\nS..E", "ww").enemies.is_empty(), "they rose under the patrol")
	t.check(play(t, "r..x\nS..E", "www").enemies.is_empty(), "patrol walked onto raised spikes")


func test_hunter_chases(t) -> void:
	var s := play(t, "S..<E", "w")
	t.check(s.enemies[0].pos == Vector2i(2, 0), "one tile closer")
	t.check(s.enemies[0].mode == EnemyState.Mode.CHASING, "chasing")


func test_hunter_catches(t) -> void:
	t.check(play(t, "S.<E", "ww").status == DEAD, "caught")


func test_hunter_wall(t) -> void:
	var s := play(t, "S#<E", "w")
	t.check(s.enemies[0].pos == Vector2i(2, 0), "stays")
	t.check(s.enemies[0].mode == EnemyState.Mode.CALM, "calm")


func test_hunter_view_blocked_by_enemy(t) -> void:
	t.check(play(t, "S.U<E", "w").enemies[1].mode == EnemyState.Mode.CALM, "calm")


func test_hunter_blind_behind(t) -> void:
	var s := play(t, "S.>.E", "w")
	t.check(s.enemies[0].pos == Vector2i(2, 0), "stays")
	t.check(s.enemies[0].mode == EnemyState.Mode.CALM, "calm")


func test_hunter_turns_the_corner_with_you(t) -> void:
	t.check(play(t, "S..<\n.##E", "wd").enemies[0].mode == EnemyState.Mode.LOST, "lost sight")
	var s := play(t, "S..<\n.##E", "wdw")
	t.check(s.enemies[0].pos == Vector2i(0, 0), "at the corner")
	t.check(s.enemies[0].facing == Vector2i.DOWN, "already turned")
	t.check(s.enemies[0].mode == EnemyState.Mode.CHASING, "chasing again")
	t.check(play(t, "S..<\n.##E", "wdww").status == DEAD, "no turn lost")


func test_hunter_follows_two_corners(t) -> void:
	var s := play(t, ".S.<.\n....E", "wdl")
	t.check(s.enemies[0].pos == Vector2i(1, 1), "right behind the hero")
	t.check(s.enemies[0].facing == Vector2i.LEFT, "facing the hero")


func test_hunter_looks_around_when_it_did_not_see(t) -> void:
	var s := play(t, "S...<\n.####\n...E#", "wddr")
	t.check(s.enemies[0].pos == Vector2i(0, 0), "at the corner")
	t.check(s.enemies[0].mode == EnemyState.Mode.LOST, "does not know where next")
	s = play(t, "S...<\n.####\n...E#", "wddrr")
	t.check(s.enemies[0].pos == Vector2i(0, 0), "spends a turn looking")
	t.check(s.enemies[0].mode == EnemyState.Mode.CALM, "gives up")


func test_hunter_lured(t) -> void:
	var s := play(t, "Sx.<E", "ww")
	t.check(s.enemies.is_empty() and s.status == PLAYING, "walked onto spikes")


func test_finished_room(t) -> void:
	t.check(Rules.step(play(t, "SE", "r"), Vector2i.LEFT) == null, "nothing after winning")
	t.check(Rules.step(play(t, "S.LE", "r"), Vector2i.LEFT) == null, "nothing after being caught")


func test_input_unchanged(t) -> void:
	var s := RoomParser.parse("S..<E")
	var before := s.key()
	Rules.step(s, Vector2i.RIGHT)
	t.check(s.key() == before and s.turn == 0, "original state untouched")


func test_watched_tiles(t) -> void:
	var guard := RoomParser.parse("S..LE")
	t.check(Rules.watched_tiles(guard, guard.enemies[0]) == [Vector2i(2, 0)], "guard: the tile in front")
	var hunter := RoomParser.parse("S#..<\n....E")
	t.check(Rules.watched_tiles(hunter, hunter.enemies[0]) == [Vector2i(3, 0), Vector2i(2, 0)],
		"hunter: up to the wall")
	var edge := RoomParser.parse("LSE")
	t.check(Rules.watched_tiles(edge, edge.enemies[0]).is_empty(), "nothing past the edge")


func test_exit_is_never_watched(t) -> void:
	var room := RoomParser.parse("S.RE")
	t.check(Rules.watched_tiles(room, room.enemies[0]).is_empty(), "reaching the exit always wins")


func test_reports_where_enemies_were_beaten(t) -> void:
	t.check(play(t, "Sx.<E", "ww").get("beaten") == {0: Vector2i(1, 0)}, "on the spikes")
	t.check(play(t, "SR.E", "r").get("beaten") == {0: Vector2i(1, 0)}, "where it was stabbed")
	t.check(play(t, "SR.E", "rw").get("beaten") == {}, "only for that turn")


func test_hunter_returns_to_its_post(t) -> void:
	var s := play(t, "S...<\n.####\n...E#", "wddrr")
	t.check(s.enemies[0].pos == Vector2i(0, 0) and s.enemies[0].mode == EnemyState.Mode.CALM, "gave up")
	for x in [1, 2, 3, 4]:
		s = Rules.step(s, Rules.WAIT)
		t.check(s.enemies[0].pos == Vector2i(x, 0), "walks back")
	t.check(s.enemies[0].facing == Vector2i.LEFT, "looks the way it did")


func test_distracted_hunter_at_its_post_looks_back(t) -> void:
	var s := RoomParser.parse("S#..<\n....E\n\ndistract 1")
	s = Rules.perform(s, HeroAction.distract(Vector2i.UP))
	for i in 3:
		s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[0].facing == Vector2i.LEFT, "looks the way it did")
