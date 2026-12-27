extends SceneTree
## Looks for side rooms with two goals, where the shortest way out and the way to each goal are different plans:
## they go over other tiles. Starts from rooms we have and changes them bit by bit, as make_rooms.gd does.
##
## godot --headless --path . -s tools/make_skull_rooms.gd -- seconds=200 kits="gate,gate noise,noise,shadow_step noise"
##
## seconds  how long to look
## kits     what the rooms have, each kit as abilities with "gate" for a plate and a gate, or "none". The searchers take turns.
## count    how many rooms to show for each kit
## from     rooms to begin with, with a / for each new line and a comma between them. It ends with the rooms that came
##          closest, so a next search can go on from those. Optional.
##
## It prints what it finds, best first. Look at a room before you use it: this finds rooms that follow the rules.

const RoomCheck := preload("res://tools/room_check.gd")
const MakeRooms := preload("res://tools/make_rooms.gd")
const Workers := preload("res://tools/workers.gd")
const PAIRS: Array[Array] = [
	[RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.KILL_NONE], [RoomGoal.Kind.ONLY_DAGGER, RoomGoal.Kind.KILL_NONE],
	[RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.NEVER_CHASED], [RoomGoal.Kind.ONLY_DAGGER, RoomGoal.Kind.NEVER_CHASED],
	[RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.NO_DAGGER], [RoomGoal.Kind.ONLY_DAGGER, RoomGoal.Kind.NO_DAGGER],
	[RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.ONLY_DAGGER],
]
const MOST_STATES := 5000
## The part of the tiles of two plans that only one of them uses.
const LEAST_APART := 0.35
const SHORTEST := 10
const LONGEST := 19
const LONGEST_GOAL := 26
## The way out may be easy here: the goals are what is hard.
const MOST_LUCK := 0.25
const PATIENCE := 220
## How many of the rooms that came closest it keeps going back to.
const MOST_CLOSE := 6
const TILES := "...###xx^>v<URDLrl"

var _random := RandomNumberGenerator.new()
var _others: Array[String] = []
var _kit := ""
var _abilities: Array[String] = []
var _gate := false
var _told := {}
## The rooms that came closest: [score, grid].
var _close: Array[Array] = []


func _initialize() -> void:
	var seconds := 200.0
	var kits: PackedStringArray = ["gate", "gate noise", "noise", "shadow_step noise"]
	var count := 3
	var worker := ""
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=")
		match parts[0]:
			"seconds": seconds = parts[1].to_float()
			"kits": kits = parts[1].split(",")
			"count": count = parts[1].to_int()
			"worker": worker = argument.trim_prefix("worker=")
			"from":
				for grid in argument.trim_prefix("from=").split(","):
					_close.append([-INF, grid.replace("/", "\n")])
	if worker != "":
		_random.randomize()
		_search(worker, seconds)
	else:
		_gather(kits, seconds, count)
	quit()


func _gather(kits: PackedStringArray, seconds: float, count: int) -> void:
	var jobs: Array[PackedStringArray] = []
	for i in Workers.how_many():
		jobs.append(PackedStringArray(["worker=" + kits[i % kits.size()], "seconds=%s" % seconds]))
		if not _close.is_empty():
			jobs[-1].append("from=" + ",".join(_close.map(func(one: Array) -> String: return one[1].replace("\n", "/"))))
	var found: Dictionary[String, Array] = {}
	for printed in Workers.run("res://tools/make_skull_rooms.gd", jobs):
		for line in printed.split("\n"):
			if line.begins_with("ROOM|"):
				var parts := line.strip_edges().split("|")
				found.get_or_add(parts[1], []).append(parts)
			elif line.begins_with("MISS") or "ERROR" in line:
				print(line)
	for kit in found:
		found[kit].sort_custom(func(a: PackedStringArray, b: PackedStringArray) -> bool: return a[2].to_float() > b[2].to_float())
		var shown: Array[String] = []
		for parts: PackedStringArray in found[kit]:
			var grid := parts[3].replace("/", "\n")
			if shown.size() == count or shown.any(func(other: String) -> bool: return MakeRooms.difference(grid, other) < MakeRooms.LEAST_DIFFERENT):
				continue
			shown.append(grid)
			print("\n== %s, score %s\n%s\n%s" % [kit, parts[2], grid, "\n".join(parts.slice(4))])


func _search(kit: String, seconds: float) -> void:
	for word in kit.split(" ", false):
		if word == "gate":
			_gate = true
		elif word != "none":
			_abilities.append(word)
	_kit = "\n" + "".join(_abilities.map(func(name: String) -> String: return "\n%s 1" % name)) + "\n"
	var starts: Array[String] = []
	for number in Floors.order():
		if Floors.is_boss(number):
			continue
		var text := FileAccess.get_file_as_string(Floors.path_of(number)).replace("\r", "")
		_others.append(text.substr(0, 41))
		var room := RoomParser.parse(text)
		if room.enemies.size() > 1 and room.gates.is_empty() != _gate:
			starts.append(text.substr(0, 41))
	for one in _close:
		var judged := _judge(one[1])
		one[0] = judged[0]
		_tell(judged)
	_close = _close.filter(func(one: Array) -> bool: return one[0] > -900.0)
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		var grid := starts[_random.randi() % starts.size()]
		if _random.randf() < 0.5:
			grid = MakeRooms._mirror(grid)
		if _random.randf() < 0.4:
			var cut := _random.randi_range(2, 5) * 6
			grid = grid.substr(0, cut) + starts[_random.randi() % starts.size()].substr(cut)
		if not _close.is_empty() and _random.randf() < 0.6:
			grid = _close[_random.randi() % _close.size()][1]
			if _random.randf() < 0.7:
				grid = _change(_change(grid))
		var now := _judge(grid)
		_tell(now)
		var stuck := 0
		while stuck < PATIENCE and Time.get_ticks_msec() < until:
			stuck += 1
			var other := _change(grid)
			if other == grid:
				continue
			var then := _judge(other)
			if then[0] > now[0]:
				stuck = 0
			if then[0] >= now[0]:
				now = then
				grid = other
			_tell(then)
		if not _close.any(func(one: Array) -> bool: return one[1] == grid):
			_close.append([now[0], grid])
			_close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
			if _close.size() > MOST_CLOSE:
				_close.resize(MOST_CLOSE)
	print("MISS %s %.1f %s" % [kit, _close[0][0], _close[0][1].replace("\n", "/")])


func _tell(judged: Array) -> void:
	if judged[1] != "" and not _told.has(judged[2]):
		_told[judged[2]] = true
		print("ROOM|%s|%.1f|%s|%s" % [_kit.strip_edges().replace("\n", ", ") + (" gate" if _gate else ""), judged[0], judged[2].replace("\n", "/"), judged[1]])


func _change(grid: String) -> String:
	var other := grid
	for i in _random.randi_range(1, 3):
		var at := _tile()
		if _random.randf() < 0.35:
			var to := _tile()
			var tile := other[at]
			other[at] = other[to]
			other[to] = tile
		elif not other[at] in "SEo=":
			other[at] = TILES[_random.randi() % TILES.length()]
	var start := other.find("S")
	if other.count("S") != 1 or other.count("E") != 1 or other.find("E") > 4 or start < 6 or (start < 36 and not start % 6 in [0, 4]):
		return grid
	return other


func _tile() -> int:
	return _random.randi() % 7 * 6 + _random.randi() % 5


## [score, what to tell, the room without spikes that do nothing]. Above 0 it keeps to every rule, and only then is there something to tell.
func _judge(grid: String) -> Array:
	var room := RoomParser.parse(grid + _kit)
	if room == null or room.enemies.size() > 4 or room.plates.size() != int(_gate) or room.gates.size() != int(_gate):
		return [-999.0, ""]
	var problems := RoomCheck.quick_problems(room).size() + maxi(0, 2 - room.enemies.size())
	if problems > 0:
		return [-300.0 - 20.0 * problems, ""]
	var known := {}
	var whole := RoomCheck.best(room, Callable(), MOST_STATES, known)
	if whole.length == 0 or whole.states > MOST_STATES:
		return [-250.0, ""]
	var alike := 0
	for other in _others:
		alike = maxi(alike, maxi(MakeRooms.LEAST_DIFFERENT - MakeRooms.difference(grid, other), 2 * (MakeRooms.shared(grid, other) - MakeRooms.MOST_SHARED)))
	var faults := 2.0 * alike + 3.0 * maxi(0, SHORTEST - whole.length) + 3.0 * maxi(0, whole.length - LONGEST)
	var pace := RoomCheck.pace(room, whole.actions)
	faults += 4.0 * maxi(0, pace.waits - 1) + 2.0 * maxi(0, pace.ending - 6) + 3.0 * maxf(0.0, log(whole.count / 40.0))
	for name in _abilities:
		if RoomCheck.needs(room, whole, [name.replace("_", " ")], known).is_empty():
			faults += 8.0
	if faults > 0.0:
		return [-100.0 - faults, ""]
	var ways := {}
	for goal: RoomGoal.Kind in Stars.NAMES:
		if PAIRS.any(func(pair: Array) -> bool: return goal in pair):
			ways[goal] = _way(room, goal, known)
	var best_pair: Array = []
	var least := INF
	var apart := 0.0
	for pair in PAIRS:
		var judged := _judge_pair(room, whole, ways, pair)
		if judged[0] < least or judged[0] == least and judged[1] > apart:
			least = judged[0]
			apart = judged[1]
			best_pair = pair
	if least > 0.0:
		return [-20.0 - least, ""]
	var needed := RoomCheck.needs(room, whole, RoomCheck.PRINCIPLES.keys(), known)
	# An enemy that makes no difference to the way out still does to whoever has to kill it, or everyone but it.
	var idle := RoomCheck.idle_enemies(room, whole, needed).filter(func(problem: String) -> bool:
		return not "makes no difference" in problem)
	faults = 3.0 * idle.size() + 3.0 * maxi(0, RoomCheck.odd_guards(room).size() - 1) + 3.0 * maxi(0, 2 - needed.size())
	var luck := RoomCheck.luck(room, known)
	if faults == 0.0 and luck > MOST_LUCK:
		faults = 0.5 + luck
	if faults > 0.0:
		return [-faults, ""]
	if _gate:
		# A wall and a floor instead should change something.
		var shut := RoomParser.parse(grid.replace("=", "#").replace("o", ".") + _kit)
		if _same(shut, whole, ways, best_pair):
			return [-1.5, "", grid]
	var spare := _idle_spikes(room, whole, ways, best_pair)
	if not spare.is_empty():
		# One at a time: without the first, the others may start to matter.
		var cleaner := grid
		cleaner[spare[0].y * 6 + spare[0].x] = "."
		return _judge(cleaner)
	var score := 30.0 * apart - log(maxf(luck, 1e-6)) - 0.5 * log(float(whole.count)) + needed.size()
	var told := "%d%% apart, luck %.4f%%, needs %s" % [roundi(100 * apart), 100 * luck, ", ".join(needed)]
	told += "|Out in %d, %d ways: %s" % [whole.length, whole.count, RoomCheck.tell(room, whole.actions)]
	for goal: RoomGoal.Kind in best_pair:
		var way: Dictionary = ways[goal]
		score -= 0.5 * log(float(way.count)) + 2.0 * RoomCheck.pace(room, way.actions).waits
		told += "|%s in %d, %d ways: %s" % [Stars.NAMES[goal], way.length, way.count, RoomCheck.tell(room, way.actions)]
	return [maxf(score, 0.1), told, grid]


## The spikes that could as well be floor, also for the goals.
func _idle_spikes(room: RoomState, whole: Dictionary, ways: Dictionary, pair: Array) -> Array[Vector2i]:
	var idle: Array[Vector2i] = []
	for spike in RoomCheck.idle_spikes(room, whole):
		var other := room.copy()
		other.spikes = room.spikes.duplicate()
		other.spikes.erase(spike)
		if _same(other, whole, ways, pair):
			idle.append(spike)
	return idle


## Whether another room plays the same: as many turns and as many ways, for getting out and for both goals.
func _same(other: RoomState, whole: Dictionary, ways: Dictionary, pair: Array) -> bool:
	var known := {}
	var less := RoomCheck.best(other, Callable(), MOST_STATES, known)
	if less.length != whole.length or less.count != whole.count:
		return false
	return pair.all(func(goal: RoomGoal.Kind) -> bool:
		var way := _way(other, goal, known)
		return way.length == ways[goal].length and way.count == ways[goal].count)


## [faults, how far the plans are apart].
func _judge_pair(room: RoomState, whole: Dictionary, ways: Dictionary, pair: Array) -> Array:
	var faults := 0.0
	var plans: Array[Dictionary] = [_tiles(room, whole.actions)]
	for goal: RoomGoal.Kind in pair:
		var way: Dictionary = ways[goal]
		if way.length == 0:
			faults += 15.0
			continue
		plans.append(_tiles(room, way.actions))
		# The shortest way must not get it by itself.
		faults += 4.0 * maxi(0, 1 - (way.length - whole.length)) + 3.0 * maxi(0, way.length - LONGEST_GOAL)
		faults += 4.0 * maxi(0, RoomCheck.pace(room, way.actions).waits - 1)
	# With only a dagger to kill with, it is the same as killing everyone.
	if RoomGoal.Kind.ONLY_DAGGER in pair and ways[RoomGoal.Kind.KILL_ALL].length >= ways[RoomGoal.Kind.ONLY_DAGGER].length:
		faults += 6.0
	var apart := 1.0
	for i in plans.size():
		for j in i:
			var both := plans[i].keys().filter(func(tile: Vector2i) -> bool: return plans[j].has(tile)).size()
			apart = minf(apart, 1.0 - float(both) / (plans[i].size() + plans[j].size() - both))
	if plans.size() == 3:
		faults += 20.0 * maxf(0.0, LEAST_APART - apart)
	return [faults, apart if plans.size() == 3 else 0.0]


func _way(room: RoomState, goal: RoomGoal.Kind, known: Dictionary) -> Dictionary:
	return RoomCheck.best(room, func(from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return RoomGoal.breaks(goal, room, from, to), MOST_STATES * 2, known)


func _tiles(room: RoomState, actions: Array[HeroAction]) -> Dictionary:
	var tiles := {room.hero: true}
	var state := room
	for action in actions:
		state = Rules.perform(state, action)
		tiles[state.hero] = true
	return tiles
