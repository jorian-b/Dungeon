extends RefCounted
## Noise: everyone looks at the place where the pebble lands, and those close to it walk there.

const CALM := EnemyState.Mode.CALM
const CALLED := EnemyState.Mode.CALLED
const CHASING := EnemyState.Mode.CHASING


func throw(map: String, direction: Vector2i) -> RoomState:
	return Rules.perform(RoomParser.parse(map + "\n\nnoise 1"), HeroAction.noise(direction))


func wait(s: RoomState, turns := 1) -> RoomState:
	for i in turns:
		s = Rules.step(s, Rules.WAIT)
	return s


func test_those_close_by_walk_and_the_others_look(t) -> void:
	# It lands in the bottom left corner: two steps from one guard, six from the other.
	var s := throw("S...E\n.....\n....U\n.....\n..U..", Vector2i.DOWN)
	var far := s.enemies[0]
	var near := s.enemies[1]
	t.check(s.noises == 0 and s.turn == 1, "uses one and a turn")
	t.check(far.facing == Vector2i.LEFT and near.facing == Vector2i.LEFT, "both look at it")
	t.check(far.mode == CALM and near.mode == CALLED, "only the near one is called")
	# Out of sight of whoever comes to check.
	s = Rules.step(s, Vector2i.RIGHT)
	t.check(s.enemies[1].pos == Vector2i(2, 4), "which stands still during your next move")
	s = wait(s)
	t.check(s.enemies[1].pos == Vector2i(1, 4), "and then walks")
	t.check(s.enemies[0].pos == Vector2i(4, 2) and s.enemies[0].facing == Vector2i.LEFT, "while the other still looks")
	s = wait(s)
	t.check(s.enemies[1].pos == Vector2i(0, 4), "all the way to the pebble")
	t.check(s.enemies[0].facing == Vector2i.UP, "when the other has looked back")
	s = wait(s, 8)
	t.check(s.enemies[1].pos == Vector2i(2, 4) and s.enemies[1].facing == Vector2i.UP, "it goes back to its post")


func test_close_is_counted_in_steps(t) -> void:
	var s := throw("S....\n..#..\n.U#.E\n..#..\n.....", Vector2i.DOWN)
	t.check(s.enemies[0].mode == CALM, "three steps is too far")
	s = throw("S#U.E\n.#...\n.....", Vector2i.UP)
	t.check(s.enemies[0].mode == CALM and s.enemies[0].facing == Vector2i.LEFT, "behind a wall it only looks")


func test_right_behind_it(t) -> void:
	var s := throw("S...\n...D\nE...", Vector2i.RIGHT)
	t.check(s.enemies[0].facing == Vector2i.UP, "it looks round")
	# From out of its sight, against the wall at its back.
	s = throw("S..LE", Vector2i.RIGHT)
	t.check(s.enemies[0].facing == Vector2i.RIGHT and s.enemies[0].mode == CALM, "also on its own tile")
	s = wait(s, 3)
	t.check(s.enemies[0].facing == Vector2i.LEFT, "and then looks back")


## Someone else is in the way, so it never leaves its post.
func test_it_looks_back_if_it_could_not_leave(t) -> void:
	var s := throw("S....\n.###.\nRU..E", Vector2i.DOWN)
	s = wait(Rules.step(s, Vector2i.RIGHT), 9)
	t.check(s.enemies[1].pos == Vector2i(1, 2) and s.enemies[1].facing == Vector2i.UP, "but it does look up again")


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


func test_an_enemy_that_turns_to_you_spots_you_but_is_too_slow(t) -> void:
	# Thrown at the wall next to the hero, so the guard looks at the hero.
	var s := throw("#SU.E\n#....", Vector2i.LEFT)
	t.check(s.status == RoomState.Status.PLAYING and s.enemies[0].mode == CHASING, "it spots you")
	s = wait(s)
	t.check(s.status == RoomState.Status.PLAYING, "and needs a moment")
	t.check(wait(s).status == RoomState.Status.DEAD, "but no more than that")


func test_one_that_comes_to_check_chases_you(t) -> void:
	var s := wait(throw("S....\n####.\nE...U", Vector2i.RIGHT), 4)
	t.check(s.enemies[0].mode == CHASING, "it sees you from there")


## Wherever the hero stands as it arrives: on a yellow tile it is spotted, on any other it is not.
func test_the_tiles_it_looks_at_on_arrival_are_yellow(t) -> void:
	var room := "S....\n.....\n.#...\n.....\n..U.E"
	var s := throw(room, Vector2i.DOWN)
	s = wait(s, 2)
	var guard := s.enemies[0]
	t.check(guard.mode == CALLED and guard.pos != guard.target, "it is one step away")
	var watched := Rules.next_watch(s, guard)
	var seen := 0
	for y in s.size.y:
		for x in s.size.x:
			var tile := Vector2i(x, y)
			if s.walls.has(tile) or tile in [s.exit, guard.pos, guard.target]:
				continue
			var here := s.copy()
			here.hero = tile
			here = Rules.step(here, Rules.WAIT)
			var spotted := here.status == RoomState.Status.DEAD or here.enemies[0].mode == CHASING
			seen += int(spotted)
			t.check(spotted == (tile in watched), "%s" % tile)
	t.check(seen > 3, "in more than one direction")


func test_the_bell_ringer_only_looks(t) -> void:
	var s := throw("..T..\n.....\nS...E", Vector2i.UP)
	t.check(s.enemies[0].facing == Vector2i.LEFT, "at the noise")
	s = wait(s, 3)
	t.check(s.enemies[0].pos == Vector2i(2, 0) and s.enemies[0].facing == s.enemies[0].post_facing, "and looks back")
