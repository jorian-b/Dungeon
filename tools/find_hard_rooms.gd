extends "res://tools/make_rooms.gd"
## Looks for rooms that are hard to get out of, with a goal that asks for another idea, and tells what is in a room.
## The skill generate-room uses it. It finds candidates: only following a solution turn by turn tells if there is an idea in it.
##
## godot --headless --path . -s tools/find_hard_rooms.gd -- goal=ninja seconds=300
## godot --headless --path . -s tools/find_hard_rooms.gd -- judge=build/rooms/hard-1.txt goal=ninja
##
## goal     one of RoomGoal.Kind, such as ninja or kill_none. Leave it out for a room without one.
## abilities  both (if you leave it out), noise, shadow_step or none
## gate     with a pressure plate and a gate
## gap      no way on foot from the start to the exit, so the shadow step is needed. Finds rooms much sooner.
## luck     how likely it may be to get out by luck, 0.002 if you leave it out
## events   how many things have to happen in the fastest way out, such as events=3: a stab, a lure, an enemy on spikes.
##          With one or two the room is often only a matter of timing. No rule: F2-7 is great with two.
## replace  the number of a room we have that this one is to replace
## near     a room file to start from, for a room that is nearly right
## seconds, count  how long to look, and how many rooms to keep at most
## judge    a room file to tell about. Looks for nothing.
##
## The rooms go to build/rooms/hard-N.txt. The ones that came close are kept too, and the next run with the same goal and
## abilities goes on from those. So several runs of two minutes find more than one long run.

const Plan := preload("res://tools/room_plan.gd")
const TURNED: Array[String] = ["URDL", "urdl", "^>v<"]
const WAYS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
## Bigger rooms take too long to try many of. A good one can be far bigger, so this limits only what is found.
const MOST_WAYS := 6000
const MOST_OUT := 12000
## The good rooms we have keep to these. Without them the search ends up in cramped little rooms, which are quick to try.
const MOST_WALLS := 17
const LEAST_TURNS := 10
## Of those who get out by luck, how many may meet the goal without knowing it.
const MOST_UNAWARE := 0.3
const JUDGE_MOST := 60000
const LEAST_LANDINGS := 2
## A room with fewer situations than this leaves you hardly a choice, however unlikely it is to get out by luck. Unless
## most of them are dead ends, as in F3-14. Four rooms with 117 to 407 were all too easy for the user.
const LEAST_SITUATIONS := 700
const MANY_DOOMED := 0.6
## How much of the floor you walk on, getting out or for the goal. With less, half the room is there for nothing.
const LEAST_USED := 0.55
## Without a goal: the way out of F2-7 covers 0.35, and the rest may be for a goal that you still find for the room.
const LEAST_USED_OUT := 0.35
## A start with fewer tiles to walk to is boxed in, and then needs one place more for the shadow step.
const BOXED_IN := 4

var _goal := -1
var _abilities := "both"
var _gap := false
var _near := ""
var _events := 0
var _luck_limit := 0.002
var _stages := {}
## Score and grid of the rooms that came close, best first.
var _close: Array[Array] = []
const MOST_CLOSE := 40


func _initialize() -> void:
	var judge := ""
	seconds = 300.0
	place = 1000
	for argument in OS.get_cmdline_user_args():
		var value := argument.get_slice("=", 1)
		match argument.get_slice("=", 0):
			"goal":
				_goal = RoomGoal.Kind.keys().find(value.to_upper())
				if _goal < 0:
					print("Unknown goal '%s'. Choose from: %s" % [value, ", ".join(RoomGoal.Kind.keys()).to_lower()])
					quit(1)
					return
			"abilities":
				_abilities = value
			"gate":
				gate = true
			"gap":
				_gap = true
			"luck":
				_luck_limit = value.to_float()
			"replace":
				replace = value.to_int()
			"events":
				_events = value.to_int()
			"near":
				_near = _read(value).substr(0, 41)
			"seconds":
				seconds = value.to_float()
			"count":
				count = value.to_int()
			"judge":
				judge = value
			"worker":
				worker = true
			_:
				print("Unknown argument '%s'." % argument)
				quit(1)
				return
	if not _abilities in ["both", "noise", "shadow_step", "none"]:
		print("Unknown abilities '%s'. Choose from: both, noise, shadow_step, none" % _abilities)
		quit(1)
		return
	if judge != "":
		_judge_file(judge)
		quit()
		return
	for file in DirAccess.get_files_at("res://rooms"):
		if file.ends_with(".txt") and file.to_int() != replace and file.to_int() < 100:
			var grid := _read("rooms/" + file).substr(0, 41)
			_others.append(grid)
			_starts.append(grid)
	_until = Time.get_ticks_msec() + int(seconds * 1000)
	for line in _read(_close_file()).split("\n", false) if FileAccess.file_exists("res://" + _close_file()) else PackedStringArray():
		_close.append([line.get_slice(" ", 0).to_float(), line.get_slice(" ", 1)])
	if worker:
		_look()
		for one in _close:
			print("CLOSE %.1f %s" % one)
		print("TRIED ", _tried)
		print("STAGES ", JSON.stringify(_stages))
	else:
		_look_together()
	quit()


func _close_file() -> String:
	return "build/rooms/close-%s-%s%s.txt" % [RoomGoal.Kind.keys()[_goal].to_lower() if _goal >= 0 else "out", _abilities, "-gate" if gate else ""]


## Only the best of rooms that look alike.
func _keep_close(score: float, grid: String) -> void:
	if _close.size() >= MOST_CLOSE and score <= _close[-1][0]:
		return
	for one in _close:
		if difference(one[1], grid) < 6:
			if one[0] >= score:
				return
			_close.erase(one)
			break
	_close.append([score, grid])
	_close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	_close.resize(mini(_close.size(), MOST_CLOSE))


static func _read(path: String) -> String:
	return FileAccess.get_file_as_string("res://" + path).replace("\r", "").strip_edges()


func _kit() -> String:
	return "\n" + ("\nshadow_step 1" if _abilities in ["both", "shadow_step"] else "") + ("\nnoise 1" if _abilities in ["both", "noise"] else "") + "\n"


func _look_together() -> void:
	var jobs: Array[PackedStringArray] = []
	for i in Workers.how_many():
		var arguments := OS.get_cmdline_user_args()
		arguments.append("worker")
		jobs.append(arguments)
	var stages := {}
	var found: Array[Array] = []
	for printed in Workers.run("res://tools/find_hard_rooms.gd", jobs):
		for line in printed.split("\n"):
			if line.begins_with("ROOM "):
				found.append([line.get_slice(" ", 1).to_float(), line.get_slice(" ", 2).strip_edges().replace("/", "\n")])
			elif line.begins_with("CLOSE "):
				_keep_close(line.get_slice(" ", 1).to_float(), line.get_slice(" ", 2).strip_edges())
			elif line.begins_with("TRIED "):
				_tried += line.get_slice(" ", 1).to_int()
			elif line.begins_with("STAGES "):
				var part: Dictionary = JSON.parse_string(line.trim_prefix("STAGES "))
				for name: String in part:
					stages[name] = stages.get(name, 0) + int(part[name])
			elif "SCRIPT ERROR" in line:
				print(line)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var kept: Array[String] = []
	for one in found:
		if kept.size() < count and kept.all(func(grid: String) -> bool: return difference(grid, one[1]) >= 9):
			kept.append(one[1])
	print("Tried %d rooms, found %d, of which %d different. Why the others were turned down: %s" % [_tried, found.size(), kept.size(), stages])
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var lines := _close.map(func(one: Array) -> String: return "%.1f %s" % one)
	FileAccess.open("res://" + _close_file(), FileAccess.WRITE).store_string("\n".join(lines) + "\n")
	print("Came close: %d, the best at %.1f. The next run goes on from those." % [_close.size(), _close[0][0] if not _close.is_empty() else 0.0])
	var number := 0
	for grid in kept:
		number += 1
		# Someone may be playing the ones that are there.
		while FileAccess.file_exists("%s/hard-%d.txt" % [FOLDER, number]):
			number += 1
		FileAccess.open("%s/hard-%d.txt" % [FOLDER, number], FileAccess.WRITE).store_string(grid + _kit())
		print("\nbuild/rooms/hard-%d.txt\n%s" % [number, grid])


## Changes a room bit by bit and keeps what brings it closer.
func _look() -> void:
	var random := RandomNumberGenerator.new()
	random.randomize()
	while Time.get_ticks_msec() < _until:
		var grid := _near if _near != "" else _random_grid(random) if random.randf() < 0.5 else _mixed_grid(random)
		var nearby := _near != ""
		if not nearby and not _close.is_empty() and random.randf() < 0.6:
			grid = str(_close[random.randi() % _close.size()][1]).replace("/", "\n")
			nearby = true
		for i in random.randi_range(0, 4) if nearby else 0:
			grid = _change(grid, random)
		grid = _turn_to_floor(grid, random)
		var score := _rate(grid, -INF)
		if score <= -196.0:
			continue
		var stuck := 0
		while stuck < 140 and Time.get_ticks_msec() < _until:
			var other := _turn_to_floor(_change(grid, random), random)
			if other == grid:
				continue
			var now := _rate(other, score)
			stuck = 0 if now > score else stuck + 1
			if now >= score:
				score = now
				grid = other


## An enemy that stares at a wall is turned around. Throwing those rooms away would waste more than half.
static func _turn_to_floor(grid: String, random: RandomNumberGenerator) -> String:
	for i in grid.length():
		for kind: String in TURNED:
			var way := kind.find(grid[i])
			if way < 0:
				continue
			var open: Array[int] = []
			for w in 4:
				var to: Vector2i = Vector2i(i % 6, i / 6) + WAYS[w]
				if to.x in range(5) and to.y in range(7) and not grid[to.y * 6 + to.x] in "#=":
					open.append(w)
			if not way in open and not open.is_empty():
				grid[i] = kind[open[random.randi() % open.size()]]
	return grid


func _at(stage: String, score: float) -> float:
	_stages[stage] = _stages.get(stage, 0) + 1
	return score


## Turned down, but worth going on from.
func _almost(stage: String, score: float, grid: String) -> float:
	_keep_close(score, grid.replace("\n", "/"))
	return _at(stage, score)


## Higher is closer. From quick to slow checks, and it stops at the first that fails.
func _rate(grid: String, least: float) -> float:
	_tried += 1
	var room := RoomParser.parse(grid + _kit())
	if room == null or not room.enemies.size() in [2, 3, 4] or (gate and not _gate_fits(room)):
		return -1000.0
	var problems := RoomCheck.quick_problems(room).size() + room.enemies.filter(func(enemy: EnemyState) -> bool:
		return RoomCheck.guards_a_corner(room, enemy)).size()
	if problems > 0:
		return _at("breaks a simple rule", -200.0 - 20.0 * problems)
	var walls := grid.count("#")
	if walls > MOST_WALLS:
		return _at("too many walls", -175.0 - walls)
	if _gap and RoomCheck.reachable(room, room.hero).has(room.exit):
		return _at("no gap", -170.0)
	var landings := RoomCheck.landings(room).size() if room.shadow_steps > 0 else LEAST_LANDINGS
	var boxed := room.shadow_steps > 0 and RoomCheck.reachable(room, room.hero).size() < BOXED_IN
	if _gap and landings < LEAST_LANDINGS or boxed and landings <= LEAST_LANDINGS:
		return _at("one way to begin", -160.0 + landings)
	var alike := _alike(grid)
	if alike > 0:
		return _at("looks like another room", -140.0 - alike)
	for name: String in ["shadow_steps", "noises"]:
		if room.get(name) == 0 or name == "shadow_steps" and _gap:
			continue
		var less := room.copy()
		less.set(name, 0)
		var easier := Solver.fewest_turns(less, 2500)
		if easier >= 0:
			return _at("can do without an ability", -130.0 + mini(easier, 25))
	var turns := Solver.fewest_turns(room, MOST_OUT)
	if turns < 0:
		return _at("too big or impossible", -132.0)
	if turns < LEAST_TURNS:
		return _at("too short", -104.0 + turns)
	var known := {}
	var met := {}
	if _goal >= 0:
		met = way_with(room, _goal, known, MOST_WAYS)
		if met.length == 0:
			return _almost("the goal is impossible", -80.0 - met.near, grid)
	var whole := RoomCheck.best(room, Callable(), MOST_OUT, known)
	if whole.length == 0:
		return _at("too big", -78.0)
	var wide := breadth(room, known)
	if wide.situations < LEAST_SITUATIONS and wide.doomed < MANY_DOOMED:
		return _almost("hardly a choice", -79.0 + 6.0 * wide.situations / LEAST_SITUATIONS + 6.0 * wide.doomed, grid)
	var happens := Plan.of(room, whole.actions).size()
	if happens < _events:
		return _almost("too little happens", -78.0 + 6.0 * happens, grid)
	var pace := RoomCheck.pace(room, whole.actions)
	var score: float = mini(whole.length, 18) - 2.5 * log(float(whole.count)) + 3.0 * mini(landings, 3)
	score -= 4.0 * maxi(0, pace.waits - 1) + 2.0 * maxi(0, pace.ending - 4)
	if _goal >= 0:
		var waits: int = RoomCheck.pace(room, met.actions).waits
		score -= 1.5 * log(float(met.count)) + 3.0 * maxi(0, waits - 2)
		if not has_twist(room, whole, _goal, met, known):
			return _almost("the goal has no twist", score - 60.0, grid)
	# The slowest by far, so only for what is left.
	var luck := maxf(RoomCheck.luck(room, known), 1e-5)
	score -= 6.0 * log(luck / 0.001)
	if _goal >= 0 and not _goal in RoomGoal.MUST_HAPPEN:
		var unaware := RoomCheck.luck(room, known, _goal) / luck
		score -= 15.0 * maxf(0.0, unaware - MOST_UNAWARE)
		if unaware > MOST_UNAWARE:
			return _almost("the goal comes by itself", score, grid)
	if luck > _luck_limit or whole.count > 16 or pace.waits > 2 or landings < LEAST_LANDINGS:
		return _almost("too easy", score, grid)
	if score + 20.0 < least:
		return score
	var idle := 0
	for enemy in room.enemies:
		idle += 0 if _matters(room, enemy, whole, met) else 1
	score += 20.0 - 10.0 * idle
	if gate and not _gate_matters(room, grid, whole, met):
		return _almost("the gate makes no difference", score - 20.0, grid)
	if idle > 0:
		return _almost("an enemy makes no difference", score, grid)
	var used := part_used(room, whole, met)
	var least_used := LEAST_USED if _goal >= 0 else LEAST_USED_OUT
	if used < least_used:
		return _almost("part of the room is not used", score - 20.0 * (least_used - used), grid)
	var spare := _idle_spikes(room, whole, met).size()
	if spare > (0 if _goal >= 0 else 1):
		return _almost("spikes make no difference", score - 4.0 * spare, grid)
	print("ROOM %.1f %s" % [score, grid.replace("\n", "/")])
	return _at("good", score)


## For getting out or for the goal.
func _matters(room: RoomState, enemy: EnemyState, whole: Dictionary, met: Dictionary) -> bool:
	var other := RoomCheck.without(room, enemy.id)
	var out := RoomCheck.best(other, Callable(), JUDGE_MOST)
	if out.length != whole.length or out.count >= whole.count * 2:
		return true
	if met.is_empty():
		return false
	var less := way_with(other, _goal, {}, JUDGE_MOST)
	return less.length != met.length or less.count >= met.count * 2


## How many situations a room has, counted no further than LEAST_SITUATIONS, and which part of them you can't win from.
static func breadth(room: RoomState, known: Dictionary) -> Dictionary:
	var queue: Array[String] = [room.key()]
	var states := {queue[0]: room}
	var before := {}
	var wins: Array[String] = []
	var at := 0
	while at < queue.size():
		if queue.size() >= LEAST_SITUATIONS:
			return {"situations": queue.size(), "doomed": 0.0}
		var key := queue[at]
		at += 1
		if not known.has(key):
			known[key] = Solver.ways_on(states[key])
		for way: Array in known[key]:
			var to: RoomState = way[1]
			if to.status == RoomState.Status.WON:
				wins.append(key)
			elif to.status == RoomState.Status.PLAYING:
				before.get_or_add(way[2], []).append(key)
				if not states.has(way[2]):
					states[way[2]] = to
					queue.append(way[2])
	var fine := {}
	while not wins.is_empty():
		var key: String = wins.pop_back()
		if not fine.has(key):
			fine[key] = true
			wins.append_array(before.get(key, []))
	return {"situations": queue.size(), "doomed": 1.0 - float(fine.size()) / queue.size()}


## Which part of the floor the hero or an enemy comes on, getting out or for the goal.
static func part_used(room: RoomState, whole: Dictionary, met: Dictionary) -> float:
	var used := {}
	for plan: Dictionary in [whole, met]:
		var state := room
		for action: HeroAction in plan.get("actions", []):
			state = Rules.perform(state, action)
			used[state.hero] = true
			for enemy in state.enemies:
				used[enemy.pos] = true
	return float(used.size()) / (room.size.x * room.size.y - room.walls.size())


## The spikes that could be floor without changing how you get out or meet the goal.
func _idle_spikes(room: RoomState, whole: Dictionary, met: Dictionary) -> Array[Vector2i]:
	var idle: Array[Vector2i] = []
	for tile: Vector2i in room.spikes:
		var other := room.copy()
		other.spikes = room.spikes.duplicate()
		other.spikes.erase(tile)
		var out := RoomCheck.best(other, Callable(), JUDGE_MOST)
		if out.length != whole.length or out.count >= whole.count * 2:
			continue
		if not met.is_empty():
			var less := way_with(other, _goal, {}, JUDGE_MOST)
			if less.length != met.length or less.count >= met.count * 2:
				continue
		idle.append(tile)
	return idle


## Whether the goal needs another idea than getting out: the abilities used as in the fastest solution won't do.
## Without abilities: it goes over other tiles. More moves prove nothing.
## And a goal that a fastest way out meets already is free.
static func has_twist(room: RoomState, whole: Dictionary, goal: RoomGoal.Kind, met: Dictionary, known: Dictionary) -> bool:
	if turns_of(room, met.actions) <= turns_of(room, whole.actions):
		return false
	var used := {}
	var tiles := [{}, {}]
	var plans: Array = [whole.actions, met.actions]
	for i in 2:
		var state := room
		for action: HeroAction in plans[i]:
			if i == 0 and action.kind != HeroAction.Kind.MOVE:
				used[_use(state, action)] = true
			state = Rules.perform(state, action)
			tiles[i][state.hero] = true
	if used.is_empty():
		var both: int = tiles[0].keys().filter(func(tile: Vector2i) -> bool: return tiles[1].has(tile)).size()
		return float(both) / (tiles[0].size() + tiles[1].size() - both) < 0.6
	return way_with(room, goal, known, JUDGE_MOST, func(from: RoomState, action: HeroAction) -> bool:
		return action.kind == HeroAction.Kind.MOVE or used.has(_use(from, action))).length == 0


## As the turn counter counts them: the step out is a turn too, though the enemies no longer get theirs.
static func turns_of(room: RoomState, actions: Array[HeroAction]) -> int:
	var state := room
	for action in actions:
		state = Rules.perform(state, action)
	return state.turn - room.turn + (1 if state.status == RoomState.Status.WON else 0)


## Whether a gate that never opens, or none at all, would change how you get out or meet the goal.
func _gate_matters(room: RoomState, grid: String, whole: Dictionary, met: Dictionary) -> bool:
	for instead: String in ["#", "."]:
		var other := RoomParser.parse(grid.replace("=", instead).replace("o", ".") + _kit())
		if other == null:
			continue
		var out := RoomCheck.best(other, Callable(), JUDGE_MOST)
		if out.length == whole.length and (met.is_empty() or way_with(other, _goal, {}, JUDGE_MOST).length == met.length):
			return false
	return true


static func _use(from: RoomState, action: HeroAction) -> String:
	return "%d %s %s %d" % [action.kind, from.hero, action.direction, action.enemy_id]


## The shortest ways out that meet the goal, as RoomCheck.best tells them, and "near": how close to the exit you get
## if there is none. Also for goals that have to happen. `allowed` can keep some actions out.
static func way_with(start: RoomState, goal: RoomGoal.Kind, known: Dictionary, most: int, allowed := Callable()) -> Dictionary:
	var far := Solver.steps_to_exit(start)
	var near: int = far.get(start.hero, 40)
	var waits_for := goal in RoomGoal.MUST_HAPPEN
	# Key to [state, ways to get here, whether the goal has happened, key without that].
	var level := {start.key(): [start, 1, not waits_for, start.key()]}
	var seen := {start.key(): true}
	var came := {}
	for length in range(1, 41):
		var next := {}
		var wins := 0
		var won: Array[HeroAction] = []
		for key: String in level:
			var from: RoomState = level[key][0]
			var bare: String = level[key][3]
			if not known.has(bare):
				known[bare] = Solver.ways_on(from)
			for way: Array in known[bare]:
				var to: RoomState = way[1]
				if RoomGoal.breaks(goal, start, from, to) or allowed.is_valid() and not allowed.call(from, way[0]):
					continue
				var happened: bool = level[key][2] or RoomGoal.happens(goal, start, to)
				if to.status == RoomState.Status.WON:
					if happened:
						if wins == 0:
							won = RoomCheck._way(came, key, way[0])
						wins += level[key][1]
					continue
				var to_key: String = way[2] + ("" if happened == not waits_for else " happened")
				if next.has(to_key):
					next[to_key][1] += level[key][1]
				elif not seen.has(to_key):
					seen[to_key] = true
					next[to_key] = [to, level[key][1], happened, way[2]]
					came[to_key] = [key, way[0]]
					near = mini(near, far.get(to.hero, 40))
		if wins > 0:
			return {"length": length, "count": wins, "actions": won, "states": seen.size(), "near": 0}
		if next.is_empty() or seen.size() > most:
			break
		level = next
	return {"length": 0, "count": 0, "actions": [] as Array[HeroAction], "states": seen.size(), "near": near}


## Everything there is to know about one room, with both solutions turn by turn.
func _judge_file(path: String) -> void:
	var text := _read(path)
	var room := RoomParser.parse(text)
	if room == null:
		print("%s: %s" % [path, RoomParser.last_error])
		return
	_abilities = "both" if room.shadow_steps > 0 and room.noises > 0 else ("noise" if room.noises > 0 else ("shadow_step" if room.shadow_steps > 0 else "none"))
	print(path, "\n", text, "\n")
	var known := {}
	var whole := RoomCheck.best(room, Callable(), JUDGE_MOST, known)
	if whole.length == 0:
		print("You can't get out, or it is too big to tell.")
		return
	for problem in RoomCheck.quick_problems(room):
		print("! ", problem)
	for enemy in room.enemies:
		if RoomCheck.guards_a_corner(room, enemy):
			print("! %s guards a corner nobody would go to" % RoomCheck.describe(enemy))
	for number in Floors.order():
		if not Floors.is_boss(number) and difference(text.substr(0, 41), _read("rooms/%02d.txt" % number).substr(0, 41)) < 9:
			print("! Looks like F%d-%d, or is that room" % [Floors.of(number), Floors.number_on_floor(number)])
	var luck := RoomCheck.luck(room, known)
	print(("! " if luck > _luck_limit else "") + "Out by luck: %.4f%% (the great rooms: F2-11 9%%, F2-7 4%%, the hard ones F2-14, F3-14 and F3-17 below 0.05%%)" % (100.0 * luck))
	print("Can get stuck: %s" % RoomCheck.can_be_doomed(room, known))
	for name: String in ["shadow_steps", "noises"]:
		if room.get(name) > 0:
			var less := room.copy()
			less.set(name, 0)
			var turns := Solver.fewest_turns(less, JUDGE_MOST)
			print("Without %s: %s" % [name, "impossible" if turns < 0 else "! %d turns" % turns])
	if room.shadow_steps > 0:
		print("Places the first shadow step can take you: %d" % RoomCheck.landings(room).size())
	_tell_way("THE FASTEST WAY OUT", room, whole)
	print("Rooms where the same happens from the first ability on: %s" % ", ".join(_same_plan(room, whole.actions, path)))
	var met := {}
	if _goal >= 0:
		met = way_with(room, _goal, known, JUDGE_MOST)
		if met.length == 0:
			print("! %s is %s" % [Stars.NAMES[_goal], "too big to tell" if met.states > JUDGE_MOST else "impossible"])
			met = {}
		else:
			_tell_way(Stars.NAMES[_goal].to_upper(), room, met)
			if not _goal in RoomGoal.MUST_HAPPEN:
				var unaware := RoomCheck.luck(room, known, _goal) / maxf(luck, 1e-9)
				print("%sOf those who get out by luck, %d%% meet the goal without knowing it" % ["! " if unaware > MOST_UNAWARE else "", roundi(100 * unaware)])
			print("A twist (a hint, no proof): %s" % ("yes" if has_twist(room, whole, _goal, met, known) else "! no: it is free, or the abilities used as in the fastest way out will do"))
	print("")
	for enemy in room.enemies:
		print("%s %s" % [RoomCheck.describe(enemy), "matters" if _matters(room, enemy, whole, met) else "! makes no difference, unless it is a red herring"])
	if room.gates.size() > 0 and "=" in text:
		print("the gate %s" % ("matters" if _gate_matters(room, text.substr(0, 41), whole, met) else "! makes no difference"))
	for spike in RoomCheck.idle_spikes(room, whole):
		print("spikes (%d, %d) make no difference to getting out" % [spike.x + 1, spike.y + 1])


func _tell_way(title: String, room: RoomState, way: Dictionary) -> void:
	var state := room
	print("\n%s: %d turns, %d ways" % [title, turns_of(room, way.actions), way.count])
	for action: HeroAction in way.actions:
		state = Rules.perform(state, action)
		var line := "  %-22s hero (%d, %d)" % [RoomCheck.tell(room, [action] as Array[HeroAction]), state.hero.x + 1, state.hero.y + 1]
		for enemy in state.enemies:
			line += " | %s %s" % [RoomCheck.describe(enemy), str(EnemyState.Mode.keys()[enemy.mode]).to_lower()]
		print(line, " | spikes up" if state.spikes_up() and not state.spikes.is_empty() else "")
	print("What happens: ", ", ".join(Plan.of(room, way.actions)))


func _same_plan(room: RoomState, actions: Array[HeroAction], path: String) -> Array[String]:
	var heart := Plan.heart(Plan.plain(Plan.of(room, actions)))
	var same: Array[String] = []
	for number in Floors.order():
		if Floors.is_boss(number) or path.ends_with("rooms/%02d.txt" % number) or heart.is_empty():
			continue
		var other := RoomParser.parse(_read("rooms/%02d.txt" % number))
		if other.shadow_steps + other.noises == 0 and room.shadow_steps + room.noises > 0:
			continue
		if Plan.heart(Plan.plain(Plan.of(other, RoomCheck.best(other).actions))) == heart:
			same.append("F%d-%d" % [Floors.of(number), Floors.number_on_floor(number)])
	return same if not same.is_empty() else ["none"] as Array[String]
