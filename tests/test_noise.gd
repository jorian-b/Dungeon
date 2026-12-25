extends RefCounted
## Noise: everyone looks at the place where the pebble lands, stands still for a move, and walks there.

const CALM := EnemyState.Mode.CALM
const CALLED := EnemyState.Mode.CALLED
const CHASING := EnemyState.Mode.CHASING


func throw(map: String, direction: Vector2i) -> RoomState:
	return Rules.perform(RoomParser.parse(map + "\n\nnoise 1"), HeroAction.noise(direction))


func test_everyone_looks_then_waits_then_walks(t) -> void:
	# It lands in the bottom left corner.
	var s := throw("S...E\n.....\n....U\n.....\n..U..", Vector2i.DOWN)
	t.check(s.noises == 0 and s.turn == 1, "uses one and a turn")
	t.check(s.enemies[0].facing == Vector2i.LEFT and s.enemies[1].facing == Vector2i.LEFT, "both look at it")
	var posts := s.enemies.map(func(enemy: EnemyState) -> Vector2i: return enemy.pos)
	t.check(posts == [Vector2i(4, 2), Vector2i(2, 4)], "nobody walks yet")
	s = Rules.step(s, Vector2i.RIGHT)
	t.check(s.enemies[0].pos == posts[0] and s.enemies[1].pos == posts[1], "they stand still during your next move")
	s = Rules.step(s, Vector2i.RIGHT)
	t.check(s.enemies[0].pos != posts[0] and s.enemies[1].pos == Vector2i(1, 4), "then they walk")
	s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[1].pos == Vector2i(0, 4), "all the way to the pebble")
	for i in 12:
		s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[0].pos == posts[0] and s.enemies[1].pos == posts[1], "and go back to their posts")
	t.check(s.enemies.all(func(enemy: EnemyState) -> bool: return enemy.mode == CALM and enemy.facing == Vector2i.UP),
		"looking the way they did")


func test_where_it_lands(t) -> void:
	var room := RoomParser.parse("..E..\n.....\nS.D.#\n..#..")
	t.check(Rules.pebble_lands(room, Vector2i.RIGHT) == Vector2i(3, 2), "past an enemy, up to the wall")
	room.hero = Vector2i(2, 1)
	t.check(Rules.pebble_lands(room, Vector2i.UP) == Vector2i(2, 1), "never through the exit")


func test_when_it_is_refused(t) -> void:
	t.check(throw("S...E", Vector2i.RIGHT) == null, "with nobody there")
	t.check(throw("S.<.E", Vector2i.RIGHT) == null, "in view")
	var used := throw("S...E\n....U", Vector2i.RIGHT)
	t.check(Rules.perform(used, HeroAction.noise(Vector2i.RIGHT)) == null, "or a second time")


func test_a_listening_enemy_spots_you_but_is_too_slow(t) -> void:
	# Thrown at the wall next to the hero, so the guard looks at the hero.
	var s := throw("#SU.E\n#....", Vector2i.LEFT)
	t.check(s.status == RoomState.Status.PLAYING and s.enemies[0].mode == CHASING, "it spots you")
	t.check(Rules.step(s, Rules.WAIT).status == RoomState.Status.PLAYING, "and needs a moment")
	t.check(Rules.step(Rules.step(s, Rules.WAIT), Rules.WAIT).status == RoomState.Status.DEAD, "but no more than that")


func test_it_chases_you_when_you_cross_its_way(t) -> void:
	var s := throw("S....\n####.\nE...U", Vector2i.RIGHT)
	t.check(s.enemies[0].mode == CALLED, "it comes to the noise")
	for i in 4:
		s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[0].mode == CHASING, "and sees you from there")


func test_the_solver_and_the_key_know_it(t) -> void:
	var room := RoomParser.parse("S...E\n....U\n\nnoise 1")
	var without := room.copy()
	without.noises = 0
	t.check(room.key() != without.key(), "having it matters")
	var s := Rules.perform(room, HeroAction.noise(Vector2i.RIGHT))
	var walking := s.copy()
	walking.listening = 0
	t.check(s.listening == 1 and s.key() != walking.key(), "and so does standing still")


func test_the_bell_ringer_only_looks(t) -> void:
	var room := RoomParser.parse("..T..\n.....\nS...E\n\nnoise 1")
	var s := Rules.perform(room, HeroAction.noise(Vector2i.UP))
	t.check(s.enemies[0].facing == Vector2i.LEFT and s.enemies[0].pos == Vector2i(2, 0), "at the noise")
	s = Rules.step(s, Rules.WAIT)
	t.check(s.enemies[0].facing == s.enemies[0].post_facing, "and looks back a move later")
