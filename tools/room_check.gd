extends RefCounted
## Judges a room by what docs/design.md says about levels ("Placing enemies" and "What a room
## teaches"). Used by the generator and the tests. Not part of the game.

const DIRECTIONS := Solver.DIRECTIONS
## Turns to watch the enemies while nobody moves. Patrols repeat themselves well within this.
const WATCH_TURNS := 48
## Give up on a room with more different situations than this: too open to be a puzzle.
const MOST_STATES := 60000
const LUCK_MOVES := 60

## What a room can ask of the player. A room needs a principle if it can't be won without it.
## Each is a question about one action: the state before, the action, the state after.
## A new ability gets its own line here.
static var PRINCIPLES: Dictionary[String, Callable] = {
	"wait": func(_from: RoomState, action: HeroAction, _to: RoomState) -> bool:
		return action.kind == HeroAction.Kind.MOVE and action.direction == Rules.WAIT,
	"backstab": func(_from: RoomState, action: HeroAction, to: RoomState) -> bool:
		return action.kind == HeroAction.Kind.MOVE and (to.beaten.values().has(to.hero)
			or to.stride > 1 and to.beaten.values().has(to.hero - action.direction)),
	"cross spikes": func(_from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return to.spikes.has(to.hero),
	"lure": func(_from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return to.enemies.any(func(e: EnemyState) -> bool: return e.mode != EnemyState.Mode.CALM),
	"spike trap": func(_from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return to.beaten.values().any(func(at: Vector2i) -> bool: return to.spikes.has(at) and at != to.hero),
	"noise trap": func(from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return from.enemies.any(func(e: EnemyState) -> bool:
			var at: Vector2i = to.beaten.get(e.id, to.hero)
			return e.mode == EnemyState.Mode.CALLED and at != to.hero and to.spikes.has(at)),
	"gate trap": func(_from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return to.beaten.values().any(func(at: Vector2i) -> bool: return to.gates.has(at) and at != to.hero),
	"noise": func(_from: RoomState, action: HeroAction, _to: RoomState) -> bool:
		return action.kind == HeroAction.Kind.NOISE,
	"shadow step": func(_from: RoomState, action: HeroAction, _to: RoomState) -> bool:
		return action.kind == HeroAction.Kind.SHADOW_STEP,
	"shadow step while distracted": func(from: RoomState, action: HeroAction, _to: RoomState) -> bool:
		return action.kind == HeroAction.Kind.SHADOW_STEP and from.distracted > 0,
	"shadow step first": func(from: RoomState, action: HeroAction, _to: RoomState) -> bool:
		return action.kind == HeroAction.Kind.SHADOW_STEP and from.noises > 0,
	"shadow step onto spikes": func(_from: RoomState, action: HeroAction, to: RoomState) -> bool:
		return action.kind == HeroAction.Kind.SHADOW_STEP and to.spikes.has(to.hero),
	"run through an enemy": func(from: RoomState, action: HeroAction, to: RoomState) -> bool:
		return (from.stride > 1 and action.kind == HeroAction.Kind.MOVE
			and to.beaten.values().has(from.hero + action.direction) and to.hero != from.hero + action.direction),
	"stop at an enemy": func(from: RoomState, action: HeroAction, to: RoomState) -> bool:
		return (from.stride > 1 and action.kind == HeroAction.Kind.MOVE and action.direction != Rules.WAIT
			and to.hero == from.hero + action.direction and to.status == RoomState.Status.PLAYING
			and is_open(from, to.hero + action.direction)),
	"run over spikes": func(from: RoomState, action: HeroAction, to: RoomState) -> bool:
		return (from.stride > 1 and action.kind == HeroAction.Kind.MOVE
			and from.spikes.has(from.hero + action.direction) and to.hero != from.hero + action.direction),
	"go through a gate": func(from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return to.gates.has(to.hero) and to.hero != from.hero,
	"an enemy holds the gate": func(from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return (to.gates.has(to.hero) and to.hero != from.hero
			and from.enemies.any(func(e: EnemyState) -> bool: return from.plates.has(e.pos))),
	"noise holds the gate": func(from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return (to.gates.has(to.hero) and to.hero != from.hero and to.noises == 0
			and from.enemies.any(func(e: EnemyState) -> bool:
				return (from.plates.has(e.pos) and e.pos != e.post and e.kind != EnemyState.Kind.PATROL
					and e.mode in [EnemyState.Mode.CALLED, EnemyState.Mode.CALM]))),
	"chased by a lured guard": func(from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return from.enemies.any(func(e: EnemyState) -> bool:
			return (e.kind == EnemyState.Kind.GUARD and e.mode == EnemyState.Mode.CALLED
				and to.enemies.any(func(after: EnemyState) -> bool:
					return (after.id == e.id and after.pos != after.post
						and after.mode in [EnemyState.Mode.CHASING, EnemyState.Mode.LOST])))),
	"shadow step into a gate": func(_from: RoomState, action: HeroAction, to: RoomState) -> bool:
		return action.kind == HeroAction.Kind.SHADOW_STEP and to.gates.has(to.hero),
	"enemies block each other": func(from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return block_each_other(to) and block_each_other(from),
	"hide behind an enemy": func(_from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return hides_behind_an_enemy(to),
	"lava stops a chase": func(_from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return to.enemies.any(func(e: EnemyState) -> bool:
			return e.mode == EnemyState.Mode.CHASING and to.molten.has(e.pos + e.facing)),
	"strand an enemy": func(from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return (to.molten.size() > from.molten.size()
			and to.enemies.any(func(e: EnemyState) -> bool: return is_stranded(to, e))),
	"shadow step behind whoever is about to open the gate": func(from: RoomState, action: HeroAction, _to: RoomState) -> bool:
		return (action.kind == HeroAction.Kind.SHADOW_STEP
			and from.enemies.any(func(e: EnemyState) -> bool:
				return (e.id == action.enemy_id and e.mode == EnemyState.Mode.LOST
					and (from.plates.has(e.pos + e.facing) or from.plates.has(e.pos + 2 * e.facing))))),
	"shadow step to a lured enemy": func(from: RoomState, action: HeroAction, _to: RoomState) -> bool:
		if action.kind != HeroAction.Kind.SHADOW_STEP:
			return false
		return from.enemies.any(func(e: EnemyState) -> bool:
			return e.id == action.enemy_id and e.kind != EnemyState.Kind.PATROL and e.pos != e.post),
}


## The room that teaches each principle. Room 3 has its lesson in the tutorial, and in
## room 6 the shortest way shows it: in both you could do without. Rooms 12 and 16 show theirs the
## same way. 0 is for the character who moves two tiles, so new rooms for him may need several at once.
const TAUGHT_IN: Dictionary[String, int] = {
	"backstab": 2, "wait": 3, "cross spikes": 4, "lure": 5, "spike trap": 6, "noise": 7,
	"shadow step": 11, "shadow step while distracted": 12, "shadow step onto spikes": 29,
	"shadow step to a lured enemy": 14, "shadow step first": 31,
	"run through an enemy": 0, "stop at an enemy": 0, "run over spikes": 0,
	"go through a gate": 17, "an enemy holds the gate": 17, "gate trap": 16, "enemies block each other": 33,
	"hide behind an enemy": 45, "noise trap": 35, "noise holds the gate": 36, "shadow step into a gate": 37,
	"chased by a lured guard": 40, "shadow step behind whoever is about to open the gate": 58, "lava stops a chase": 51, "strand an enemy": 51,
}


## Whether this principle is only taught in a room you play later.
static func taught_after(name: String, room: int) -> bool:
	return TAUGHT_IN[name] > 0 and Floors.is_before(room, TAUGHT_IN[name])


## An enemy that sees far looks the hero's way, but another one stands in between.
static func hides_behind_an_enemy(room: RoomState) -> bool:
	for enemy in room.enemies:
		if not Rules._sees_far(room, enemy) or Rules.is_dazed(room, enemy):
			continue
		var hidden := false
		var tile := enemy.pos + enemy.facing
		while tile != room.hero and not Rules._is_wall(room, tile, tile - enemy.facing):
			hidden = hidden or Rules._enemy_at(room, tile) != null
			tile += enemy.facing
		if hidden and tile == room.hero:
			return true
	return false


## Away from its post, with no way back on foot.
static func is_stranded(room: RoomState, enemy: EnemyState) -> bool:
	return enemy.pos != enemy.post and not Rules._steps_to(room, enemy.post, enemy.pos, false).has(enemy.pos)


## Two enemies on their way back stand nose to nose, so neither ever gets home.
static func block_each_other(room: RoomState) -> bool:
	return not Rules.blocking_each_other(room).is_empty()


## The shortest way out: "length" (0 if there is none), "count" (how many are that short),
## "actions" (one of them) and "states" (how many situations it went through).
## Anything `forbidden` says yes to is not allowed. Pass the same `known` to every search in one
## room, and each situation is worked out only once.
static func best(start: RoomState, forbidden := Callable(), most_states := MOST_STATES, known := {}) -> Dictionary:
	var seen := {start.key(): true}
	# Key to [state, ways to get here, key before, action].
	var level := {start.key(): [start, 1]}
	var came := {}
	for length in range(1, 41):
		var next := {}
		var wins := 0
		var won: Array[HeroAction] = []
		for key: String in level:
			var from: RoomState = level[key][0]
			if not known.has(key):
				known[key] = Solver.ways_on(from)
			for way: Array in known[key]:
				var action: HeroAction = way[0]
				var to: RoomState = way[1]
				if forbidden.is_valid() and forbidden.call(from, action, to):
					continue
				if to.status == RoomState.Status.WON:
					if wins == 0:
						won = _way(came, key, action)
					wins += level[key][1]
					continue
				var to_key: String = way[2]
				if next.has(to_key):
					next[to_key][1] += level[key][1]
				elif not seen.has(to_key):
					seen[to_key] = true
					next[to_key] = [to, level[key][1]]
					came[to_key] = [key, action]
		if wins > 0:
			return {"length": length, "count": wins, "actions": won, "states": seen.size()}
		if next.is_empty() or seen.size() > most_states:
			break
		level = next
	return {"length": 0, "count": 0, "actions": [] as Array[HeroAction], "states": seen.size()}


## The hashes of the keys of every situation you can get into where all the shortest ways out start
## with this ability. For AbilityMoments.
static func ability_moments(room: RoomState, kind: HeroAction.Kind) -> Array[int]:
	var known := {}
	var before := {}
	var won: Array[String] = []
	var queue: Array[RoomState] = [room]
	var seen := {room.key(): true}
	while not queue.is_empty():
		var from: RoomState = queue.pop_back()
		var key := from.key()
		known[key] = Solver.ways_on(from)
		for way: Array in known[key]:
			before.get_or_add(way[2], []).append(key)
			if way[1].status == RoomState.Status.WON:
				if not seen.has(way[2]):
					won.append(way[2])
			elif not seen.has(way[2]):
				queue.append(way[1])
			seen[way[2]] = true
	# How many actions it takes to win from everywhere, counted back from the exit.
	var left := {}
	for key in won:
		left[key] = 0
	var index := 0
	while index < won.size():
		for key: String in before[won[index]]:
			if not left.has(key):
				left[key] = left[won[index]] + 1
				won.append(key)
		index += 1
	var moments: Array[int] = []
	for key: String in known:
		var shortest: Array = known[key].filter(func(way: Array) -> bool:
			return left.has(way[2]) and left[way[2]] == left[key] - 1)
		if not shortest.is_empty() and shortest.all(func(way: Array) -> bool: return way[0].kind == kind):
			moments.append(key.hash())
	moments.sort()
	return moments


## The chance to get out within LUCK_MOVES for someone who wanders about, never dies and leans
## towards the exit. This matches how hard rooms feel far better than the number of moves does:
## rooms that were called easy are above 1 in 100, the hard ones below 1 in 10000.
## With a goal it is the chance to get out and meet that too. Not for goals that have to happen.
static func luck(room: RoomState, known := {}, goal := -1) -> float:
	var far := Solver.steps_to_exit(room)
	var chances := {room.key(): 1.0}
	var states := {room.key(): room}
	var out := 0.0
	for i in LUCK_MOVES:
		var next := {}
		for key: String in chances:
			# So unlikely that it no longer matters.
			if chances[key] < 1e-8:
				continue
			var from: RoomState = states[key]
			if not known.has(key):
				known[key] = Solver.ways_on(from)
			var total := 0.0
			var weights: Array[float] = []
			for way: Array in known[key]:
				var hero: Vector2i = way[1].hero
				var weight := 1.0
				if hero == from.hero:
					weight = 0.3
				elif far.get(hero, 99) < far.get(from.hero, 99):
					weight = 1.5
				weights.append(weight)
				total += weight
			for j in weights.size():
				var to: RoomState = known[key][j][1]
				if goal >= 0 and RoomGoal.breaks(goal, room, from, to):
					continue
				var chance: float = chances[key] * weights[j] / total
				if to.status == RoomState.Status.WON:
					out += chance
				else:
					var to_key: String = known[key][j][2]
					next[to_key] = next.get(to_key, 0.0) + chance
					states[to_key] = to
		chances = next
	return out


## What a solution does with the abilities, in order. Two rooms with the same trick feel the same,
## however different they look. Empty in rooms without both abilities: those differ in other ways.
static func trick(room: RoomState, actions: Array[HeroAction]) -> String:
	if room.shadow_steps == 0 or room.noises == 0:
		return ""
	var steps: Array[String] = []
	var state := room
	for action in actions:
		var next := Rules.perform(state, action)
		if action.kind == HeroAction.Kind.NOISE:
			steps.append("noise")
		elif action.kind == HeroAction.Kind.SHADOW_STEP:
			steps.append("shadow step onto spikes" if next.spikes.has(next.hero) else "shadow step")
		state = next
	return ", ".join(steps)


static func _way(came: Dictionary, key: String, last: HeroAction) -> Array[HeroAction]:
	var way: Array[HeroAction] = [last]
	while came.has(key):
		way.push_front(came[key][1])
		key = came[key][0]
	return way


## Rules that are quick to check, before solving anything. Empty if the room keeps to all of them.
static func quick_problems(room: RoomState) -> Array[String]:
	var problems: Array[String] = []
	if room.size != RoomParser.MAX_SIZE:
		problems.append("not 5 by 7")
	if room.exit.y != 0:
		problems.append("the exit is not in the top row")
	# A shadow step can cross a gap.
	if room.shadow_steps == 0 and not reachable(room, room.hero).has(room.exit):
		problems.append("no path to the exit")
	for enemy in room.enemies:
		# The bull looks every way.
		if (enemy.kind != EnemyState.Kind.BULL
				and (not is_open(room, enemy.pos + enemy.facing) or Rules.is_closed(room, enemy.pos + enemy.facing))):
			problems.append("%s stares at a wall" % describe(enemy))
		if room.hero in Rules.watched_tiles(room, enemy):
			problems.append("%s sees you at the start" % describe(enemy))
	if room.plates.is_empty() != room.gates.is_empty() \
			and not room.enemies.any(func(enemy: EnemyState) -> bool: return enemy.is_boss()):
		problems.append("a plate and a gate need each other")
	var later := room
	for i in WATCH_TURNS:
		later = Rules.step(later, Rules.WAIT) if later != null else null
	if later == null or later.status != RoomState.Status.PLAYING:
		problems.append("you get caught standing still at the start")
	elif later.enemies.size() < room.enemies.size():
		problems.append("an enemy walks into spikes or a closing gate by itself")
	return problems


## An enemy leaves you no step, and starting with a skill is no use either.
static func has_to_wait_first(room: RoomState, whole: Dictionary) -> bool:
	if whole.length == 0 or can_move(room):
		return false
	var first: HeroAction = whole.actions[0]
	return first.kind == HeroAction.Kind.MOVE and first.direction == Vector2i.ZERO


## Whether you can take a step right away, without an enemy standing in the way or killing you.
static func can_move(room: RoomState) -> bool:
	for direction: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		if is_open(room, room.hero + direction):
			var to := Rules.perform(room, HeroAction.move(direction))
			if to != null and to.status != RoomState.Status.DEAD:
				return true
	return false


## Enemies that guard nothing, or that make no difference. `whole` is best(room), `needed` is needs(room).
static func idle_enemies(room: RoomState, whole: Dictionary, needed: Array[String]) -> Array[String]:
	var problems: Array[String] = []
	if has_to_wait_first(room, whole):
		problems.append("all you can do at the start is wait")
	var route := tiles_on_a_route(room)
	for enemy in room.enemies:
		var seen := beat(room, enemy.id)
		if not seen.watched.keys().any(func(tile: Vector2i) -> bool: return route.has(tile)):
			problems.append("%s guards nothing on the way" % describe(enemy))
		elif enemy.kind == EnemyState.Kind.PATROL and seen.walked.size() < 3:
			problems.append("%s bounces about in a corner" % describe(enemy))
		elif not matters(whole, needed, without(room, enemy.id)):
			problems.append("%s makes no difference" % describe(enemy))
	return problems


## Guards that only stand in the way. One of those can still be a good idea: rooms 12 and 15 have one.
static func odd_guards(room: RoomState) -> Array[String]:
	var problems: Array[String] = []
	for enemy in room.enemies:
		if enemy.kind == EnemyState.Kind.GUARD and not watches_the_way(room, enemy, beat(room, enemy.id).watched):
			problems.append("%s watches a square you never need" % describe(enemy))
	return problems


## A guard that only stands in the way could as well be a wall. With it gone, you should want to
## walk where it was looking.
static func watches_the_way(room: RoomState, enemy: EnemyState, watched: Dictionary) -> bool:
	var other := without(room, enemy.id)
	var known := {}
	var free := best(other, Callable(), MOST_STATES, known)
	if free.length == 0:
		return true
	var around := best(other, func(_from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return watched.has(to.hero), MOST_STATES, known)
	return around.length != free.length or around.count != free.count


## Without it the room gets shorter, has clearly more shortest solutions, can't be won, or asks less.
static func matters(whole: Dictionary, needed: Array[String], less_room: RoomState) -> bool:
	var known := {}
	var less := best(less_room, Callable(), MOST_STATES, known)
	if less.length != whole.length or less.count >= whole.count * 2:
		return true
	return needs(less_room, less, needed, known).size() < needed.size()


## An enemy that only looks into a small corner behind itself, where nobody would go, and that does not block the way
## out either. Not the same as making no difference: a red herring may stand anywhere you could want to go.
static func guards_a_corner(room: RoomState, enemy: EnemyState) -> bool:
	if enemy.is_boss():
		return false
	if reachable(room, room.hero).has(room.exit) and not reachable(room, room.hero, enemy.pos).has(room.exit):
		return false
	# What it sees with nobody in its way: the others can walk off.
	var alone := room
	for other in room.enemies:
		if other.id != enemy.id:
			alone = without(alone, other.id)
	for tile: Vector2i in beat(alone, enemy.id).watched:
		var area := reachable(room, tile, enemy.pos)
		if area.has(room.hero) or area.has(room.exit) or area.size() >= 4:
			return false
	return true


## Where the shadow step can take you in the first turns, also after a noise. With only one such place the start is
## no choice, and the ability is only there to be used up.
static func landings(room: RoomState) -> Dictionary:
	const TURNS := 6
	var found := {}
	var seen := {room.key(): true}
	var level: Array[RoomState] = [room]
	for turn in TURNS:
		var next: Array[RoomState] = []
		for from in level:
			for enemy in from.enemies:
				var there := Rules.perform(from, HeroAction.shadow_step(enemy.id))
				if there != null and there.status == RoomState.Status.PLAYING:
					found[there.hero] = true
			var actions: Array[HeroAction] = []
			for direction: Vector2i in Solver.DIRECTIONS:
				actions.append(HeroAction.move(direction))
				if from.noises > 0:
					actions.append(HeroAction.noise(direction))
			for action in actions:
				var to := Rules.perform(from, action)
				if to != null and to.status == RoomState.Status.PLAYING and not seen.has(to.key()):
					seen[to.key()] = true
					next.append(to)
		level = next
	return found


## The names of the principles without which the room can't be won, out of `names`.
static func needs(room: RoomState, whole: Dictionary, names: Array = PRINCIPLES.keys(), known := {}) -> Array[String]:
	var needed: Array[String] = []
	for name: String in names:
		# If the shortest solution does without it, so can you.
		if uses(room, whole.actions, PRINCIPLES[name]) and best(room, PRINCIPLES[name], MOST_STATES, known).length == 0:
			needed.append(name)
	return needed


static func uses(room: RoomState, actions: Array[HeroAction], principle: Callable) -> bool:
	var state := room
	for action in actions:
		var next := Rules.perform(state, action)
		if principle.call(state, action, next):
			return true
		state = next
	return false


## How a solution plays:
## "waits": turns spent waiting, also by stepping away and back while nobody is after you.
## "opening": moves before the first backstab or ability.
## "ending": moves left after the last thing that takes any thought.
static func pace(room: RoomState, actions: Array[HeroAction]) -> Dictionary:
	var waits := 0
	var opening := -1
	var ending := 0
	var state := room
	var before := Vector2i(-1, -1)
	for i in actions.size():
		var next := Rules.perform(state, actions[i])
		var calm := next.enemies.all(func(e: EnemyState) -> bool: return e.mode == EnemyState.Mode.CALM)
		var moved := actions[i].kind == HeroAction.Kind.MOVE
		if moved and (actions[i].direction == Rules.WAIT or (next.hero == before and calm)):
			waits += 1
		if (not moved or not next.beaten.is_empty()) and opening < 0:
			opening = i
		ending += 1
		# Next to a watched square, on spikes or with someone after you, you still have to think.
		if (not moved or not next.beaten.is_empty() or not calm or next.spikes.has(next.hero)
				or _near_danger(next)):
			ending = 0
		before = state.hero
		state = next
	return {"waits": waits, "opening": opening if opening >= 0 else actions.size(), "ending": ending}


static func _near_danger(room: RoomState) -> bool:
	for enemy in room.enemies:
		for tile in Rules.watched_tiles(room, enemy):
			var away := (tile - room.hero).abs()
			if away.x + away.y <= 1:
				return true
	return false


## Spikes that could as well be floor.
static func idle_spikes(room: RoomState, whole: Dictionary) -> Array[Vector2i]:
	var idle: Array[Vector2i] = []
	for spike: Vector2i in room.spikes:
		var other := room.copy()
		other.spikes = room.spikes.duplicate()
		other.spikes.erase(spike)
		var less := best(other)
		if less.length == whole.length and less.count == whole.count:
			idle.append(spike)
	return idle


## Whether a bad plan can leave you alive but without a way out. Searching every way to play is
## slow, so in rooms with noise it looks for a direction to waste it in.
static func can_be_doomed(room: RoomState, known := {}) -> bool:
	if room.noises == 0:
		return Solver.can_get_stuck(room, MOST_STATES)
	for direction in DIRECTIONS:
		var wasted := Rules.perform(room, HeroAction.noise(direction))
		if (wasted != null and wasted.status == RoomState.Status.PLAYING
				and best(wasted, Callable(), MOST_STATES, known).length == 0):
			return true
	# The first throw may happen to be the right one. Then: can you get stuck some other way?
	return Solver.can_get_stuck(room, MOST_STATES)


static func without(room: RoomState, id: int) -> RoomState:
	var other := room.copy()
	other.enemies = other.enemies.filter(func(e: EnemyState) -> bool: return e.id != id)
	return other


## What an enemy does while nobody disturbs it: the tiles it has "walked" and "watched".
static func beat(room: RoomState, id: int) -> Dictionary:
	var state := room.copy()
	state.hero = Vector2i(-9, -9)
	var walked := {}
	var watched := {}
	for i in WATCH_TURNS / 2:
		for enemy in state.enemies:
			if enemy.id == id:
				walked[enemy.pos] = true
				for tile in Rules.watched_tiles(state, enemy):
					watched[tile] = true
		state = Rules.step(state, Rules.WAIT)
	return {"walked": walked, "watched": watched}


static func is_open(room: RoomState, tile: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, room.size).has_point(tile) and not room.walls.has(tile)


static func open_tiles(room: RoomState) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for y in room.size.y:
		for x in room.size.x:
			if not room.walls.has(Vector2i(x, y)):
				tiles.append(Vector2i(x, y))
	return tiles


static func reachable(room: RoomState, from: Vector2i, blocked := Vector2i(-1, -1)) -> Dictionary:
	var reached := {}
	if not is_open(room, from) or from == blocked:
		return reached
	reached[from] = true
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_back()
		for direction in DIRECTIONS:
			var to := tile + direction
			if to != blocked and is_open(room, to) and not reached.has(to):
				reached[to] = true
				queue.append(to)
	return reached


## Tiles you can pass on the way to the exit without having to turn back: no dead ends.
static func tiles_on_a_route(room: RoomState) -> Dictionary:
	var route := reachable(room, room.hero)
	if not route.has(room.exit):
		# The way leads over a gap, so any tile can matter.
		route.merge(reachable(room, room.exit))
		return route
	for cut in open_tiles(room):
		# What this one tile shuts off from both the start and the exit is a dead end behind it.
		var from_start := reachable(room, room.hero, cut)
		var from_exit := reachable(room, room.exit, cut)
		for tile: Vector2i in route.keys():
			if tile != cut and not from_start.has(tile) and not from_exit.has(tile):
				route.erase(tile)
	return route


static func describe(enemy: EnemyState) -> String:
	return "%s (%d, %d)" % [["guard", "patrol", "hunter", "bull", "bell ringer", "warden"][enemy.kind], enemy.pos.x + 1, enemy.pos.y + 1]


## A solution to read, such as "up up distract left shadow step to guard (3, 4)".
static func tell(room: RoomState, actions: Array[HeroAction]) -> String:
	const NAMES := {Vector2i.UP: "up", Vector2i.RIGHT: "right", Vector2i.DOWN: "down", Vector2i.LEFT: "left",
		Vector2i.ZERO: "wait"}
	var words: Array[String] = []
	for action in actions:
		match action.kind:
			HeroAction.Kind.DISTRACT:
				words.append("DISTRACT %s" % NAMES[action.direction])
			HeroAction.Kind.NOISE:
				words.append("NOISE %s" % NAMES[action.direction])
			HeroAction.Kind.SHADOW_STEP:
				for enemy in room.enemies:
					if enemy.id == action.enemy_id:
						words.append("SHADOW STEP to the %s" % describe(enemy))
			_:
				words.append(NAMES[action.direction])
	return ", ".join(words)
