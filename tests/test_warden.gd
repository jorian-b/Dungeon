extends "res://tests/helper.gd"
## The Warden, the boss of the third floor. See "Bosses" in docs/design.md.

const CHASING := EnemyState.Mode.CHASING
## You hold the gate open, he stands in it, and you step off.
const IN_THE_GATE := "#.##E\n#W=oS\n#.##."


## Moved into the gate, which the hero on the plate holds open.
func in_the_gate() -> RoomState:
	var state := Rules.step(RoomParser.parse(IN_THE_GATE), Vector2i.LEFT)
	state.enemies[0].pos = Vector2i(2, 1)
	state.enemies[0].facing = Vector2i.LEFT
	state.enemies[0].mode = EnemyState.Mode.CALM
	return state


func test_a_stab_only_turns_him_round(t) -> void:
	var start := RoomParser.parse("E....\nSW...\n.....")
	start.enemies[0].facing = Vector2i.RIGHT
	var state := Rules.step(start, Vector2i.RIGHT)
	var warden := state.enemies[0]
	t.check(warden.hits == Rules.WARDEN_HITS and state.hero == Vector2i(0, 1), "it does nothing to him")
	t.check(warden.facing == Vector2i.LEFT and warden.mode == CHASING, "but now he is after you")
	t.check(state.status == RoomState.Status.PLAYING, "with a turn to get away")
	t.check(Rules.step(state, Rules.WAIT).status == RoomState.Status.DEAD, "and not two")


func test_a_gate_takes_his_armour_and_breaks(t) -> void:
	var before := in_the_gate()
	var state := Rules.step(before, Vector2i.RIGHT)
	var warden := state.enemies[0]
	t.check(warden.hits == Rules.WARDEN_HITS - 1 and state.hurt == {0: Vector2i(2, 1)}, "one hit less")
	t.check(warden.pos == Vector2i(2, 1), "he stays where he is")
	t.check(warden.facing == Vector2i.RIGHT and warden.mode == CHASING, "and looks round for you")
	t.check(state.broken.has(Vector2i(2, 1)) and not Rules.is_closed(state, Vector2i(2, 1)), "the gate never shuts again")
	t.check(before.broken.is_empty() and before.enemies[0].hits == Rules.WARDEN_HITS, "the state before is as it was")
	var whole := state.copy()
	t.check(whole.key() == state.key() and whole.code() == state.code(), "a copy knows of the broken gate")
	whole.broken = {}
	t.check(whole.key() != state.key() and whole.code() != state.code(), "and it makes another state")


func test_his_last_hit_is_a_gate_too(t) -> void:
	var start := RoomParser.parse("E....\nSW...\n.....")
	t.check(Rules.step(start, Vector2i.UP) == null, "the way out is shut while he is up")
	start.enemies[0].facing = Vector2i.RIGHT
	start.enemies[0].hits = 1
	var stabbed := Rules.step(start, Vector2i.RIGHT)
	t.check(stabbed.enemies.size() == 1 and stabbed.enemies[0].hits == 1 and stabbed.enemies[0].mode == CHASING,
		"a stab does nothing to him, however few hits he has left")
	var before := in_the_gate()
	before.enemies[0].hits = 1
	var state := Rules.step(before, Vector2i.RIGHT)
	t.check(state.enemies.is_empty() and state.beaten.has(0), "the last gate fells him")
	t.check(Rules.step(state, Vector2i.UP).status == RoomState.Status.WON, "and the way out is open")


func test_spikes_do_not_get_through(t) -> void:
	for hits: int in [3, 1]:
		var state := RoomParser.parse("S#E\n###\nx..")
		var warden := RoomParser._make_enemy("W", Vector2i(0, 2), 0)
		warden.hits = hits
		warden.facing = Vector2i.RIGHT
		state.enemies.append(warden)
		for i in 4:
			state = Rules.step(state, Rules.WAIT)
		t.check(state.enemies.size() == 1 and state.enemies[0].hits == hits, "with %d hits left" % hits)


func test_he_walks_to_a_noise(t) -> void:
	var start := RoomParser.parse("E#..W\n##...\nS....\n\nnoise 1")
	start.enemies[0].facing = Vector2i.UP
	start.enemies[0].post_facing = Vector2i.UP
	var state := Rules.perform(start, HeroAction.noise(Vector2i.RIGHT))
	t.check(state != null and state.enemies[0].mode == EnemyState.Mode.CALLED, "like a guard")


func test_the_search_knows_a_broken_gate(t) -> void:
	# Room 103, played until the first gate breaks.
	var state := load_room(103)
	for action: HeroAction in Solver.solve(state):
		state = Rules.perform(state, action)
		if not state.broken.is_empty():
			break
	t.check(state.broken.size() == 1, "one broke")
	t.check(Solver.fewest_turns(state, 0) == TurnSearch.fewest(state, 0, [], false), "with and without its shortcut")
	t.check(Solver.fewest_turns(state, 0) >= 0, "and it can be won")
