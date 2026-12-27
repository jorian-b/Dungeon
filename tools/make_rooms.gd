extends SceneTree
## Looks for new rooms that keep to everything docs/design.md says about levels.
##
## godot --headless --path . -s tools/make_rooms.gd -- place=14 needs="lure,spike trap" seconds=60
##
## place    which room number it is for. Sets the abilities, if the character has them, and what the player has learned by then.
## needs    principles from RoomCheck.PRINCIPLES that you must not be able to do without. Optional.
## seconds  how long to look
## count    how many rooms to show at most
## replace  the number of a room we have that this one is to replace. Optional.
## bare     without abilities.
## only     with just this ability, such as only=noise.
## hero     who it is for, by the name in Heroes, such as hero=two_tiles. The rogue if you leave it out.
## luck     how likely it may be to get out of a hard room by luck, 0.001 if you leave it out
## situations  the fewest situations a room may have, 500 if you leave it out. An easy room can do with 150.
## gate     gate=1 puts a pressure plate and a gate in the room, and you need an enemy to hold it open.
##          With needs="gate trap" you need the gate to knock out an enemy instead.
## backstabber  backstabber=1 looks for a room where killing everyone with the dagger takes longer than getting out,
##          and longer than killing them all in any way.
## hard     hard=1 looks for a difficult room without abilities, with up to six enemies
##
## The rooms go to build/rooms/. Look at them before you use one: this finds rooms that follow
## the rules, not rooms that are fun. Play one with tools/play_room.gd.

const RoomCheck := preload("res://tools/room_check.gd")
const Workers := preload("res://tools/workers.gd")
const FOLDER := "res://build/rooms"
## The rules are no stricter than the rooms we have and like.
var least_moves := 9
## In a room that teaches something new, short is fine.
const LEAST_MOVES_LESSON := 6
var most_moves := 21
const MOST_NEEDS := 7
var most_situations := 6000
## With fewer situations than this there is only one thing to try, so nothing to work out.
var least_situations := 500
## Moves before the first ability or beaten enemy. Doing that right away takes no thought.
const LEAST_OPENING := 2
## Waiting is dull, so hardly any of it.
const MOST_WAITS := 1
const MOST_SOLUTIONS := 30
const MOST_ODD_GUARDS := 1
## A hard room is one you hardly get out of by luck, see RoomCheck.luck.
var most_luck := 0.001
## Walking out after the puzzle is solved should not take long.
const MOST_ENDING := 7
## Fewer different tiles than this is the same room again.
const LEAST_DIFFERENT := 12
## With more than this many of the start, the exit and the enemies in the same places, it plays the same.
const MOST_SHARED := 2
## Enemies closer than this many steps to the start feel like an ambush.
const LEAST_DISTANCE := 2
## Try another start after this many changes in a row that did not help.
const PATIENCE := 200
## How many moves longer the way of the backstabber has to be than the way out.
const LEAST_DETOUR := 2
const ENEMIES := "URDLurdl^>v<"

var place := 42
var wanted: Array[String] = []
var seconds := 60.0
var count := 5
## One of the processes that do the searching. It prints what it finds for the first one to read.
var worker := false
var hard := false
var gate := false
var backstabber := false
var only := ""
## Without abilities.
var bare := false
var replace := 0
var most_enemies := 4
var hero := "rogue"

var _until := 0
var _others: Array[String] = []
## The ones with the same abilities.
var _starts: Array[String] = []
var _tricks: Dictionary[String, bool] = {}
## Each {grid, room, whole, needs, score}.
var _found: Array[Dictionary] = []
var _tried := 0


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.split("=")
		match parts[0]:
			"place":
				place = parts[1].to_int()
			"needs":
				for name in parts[1].split(","):
					wanted.append(name.strip_edges())
			"seconds":
				seconds = parts[1].to_float()
			"worker":
				worker = true
			"replace":
				replace = parts[1].to_int()
			"gate":
				gate = true
			"backstabber":
				backstabber = true
			"only":
				only = parts[1]
			"bare":
				bare = true
			"hard":
				hard = true
				most_enemies = 6
				least_moves = 12
				most_moves = 32
				least_situations = 300
				most_situations = 12000
			"luck":
				most_luck = parts[1].to_float()
			"situations":
				least_situations = parts[1].to_int()
			"hero":
				hero = parts[1]
			"count":
				count = parts[1].to_int()
	if not Heroes.ALL.has(hero):
		print("Unknown character '%s'. Choose from: %s" % [hero, ", ".join(Heroes.ALL.keys())])
		quit(1)
		return
	if gate and not "gate trap" in wanted:
		wanted.append("an enemy holds the gate")
	if hero != "rogue":
		# These limits come from the rogue's rooms. For someone else they are only a rough guide.
		least_moves = 8
		least_situations /= 3
	for name in wanted:
		if not RoomCheck.PRINCIPLES.has(name):
			print("Unknown principle '%s'. Choose from: %s" % [name, ", ".join(RoomCheck.PRINCIPLES.keys())])
			quit(1)
			return
	for file in DirAccess.get_files_at("res://rooms"):
		if file.ends_with(".txt") and file.to_int() != replace:
			var text := FileAccess.get_file_as_string("res://rooms/" + file).replace("\r", "").strip_edges()
			_others.append(text.substr(0, 41))
			if hard or text.substr(41).strip_edges() == _kit().strip_edges():
				_starts.append(text.substr(0, 41))
				var room := RoomParser.parse(text)
				_tricks[RoomCheck.trick(room, RoomCheck.best(room).actions)] = true
	_until = Time.get_ticks_msec() + int(seconds * 1000)
	if worker:
		_search()
		print("TRIED ", _tried)
		for one in _found:
			print("FOUND ", one.grid.replace("\n", "/"))
	else:
		_gather()
		_report()
	quit()


func _gather() -> void:
	var arguments := OS.get_cmdline_user_args()
	arguments.append("worker")
	var jobs: Array[PackedStringArray] = []
	for i in Workers.how_many():
		jobs.append(arguments)
	for printed in Workers.run("res://tools/make_rooms.gd", jobs):
		for line in printed.split("\n"):
			if line.begins_with("TRIED "):
				_tried += line.get_slice(" ", 1).to_int()
			elif line.begins_with("FOUND "):
				_keep(_judge(line.get_slice(" ", 1).strip_edges().replace("/", "\n")))
			elif "ERROR" in line:
				print(line)


func _report() -> void:
	_found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	print("Tried %d rooms, %d keep to every rule." % [_tried, _found.size()])
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var number := 0
	for i in mini(count, _found.size()):
		var one := _found[i]
		# Keep the rooms of earlier runs: someone may be playing them.
		number += 1
		var prefix: String = Heroes.ALL[hero].badge if hero != "rogue" else "%02d" % place
		if gate:
			prefix = "gate"
		while FileAccess.file_exists("%s/%s-%d.txt" % [FOLDER, prefix, number]):
			number += 1
		var path := "%s/%s-%d.txt" % [FOLDER, prefix, number]
		FileAccess.open(path, FileAccess.WRITE).store_string(one.grid + _kit())
		var room: RoomState = one.room
		print("\n%s: %d moves, %d shortest solutions, %d situations\n%s" % [
			path, one.whole.length, one.whole.count, one.whole.states, one.grid])
		print("Needs: ", ", ".join(one.needs))
		if backstabber:
			for goal: RoomGoal.Kind in [RoomGoal.Kind.KILL_ALL, RoomGoal.Kind.ONLY_DAGGER]:
				var way := _best_with(room, goal, {})
				print("%s: %d moves, %d solutions: %s" % [Stars.NAMES[goal], way.length, way.count, RoomCheck.tell(room, way.actions)])
		print("Out by luck: %.4f%%" % (100.0 * one.luck))
		print("Solution: ", RoomCheck.tell(room, one.whole.actions))
		if hero != "rogue":
			var walked := room.copy()
			Heroes.enter(walked, "rogue")
			var rogue := RoomCheck.best(walked)
			print("The rogue: ", "can't win it" if rogue.length == 0 else "%d moves, %.4f%% by luck, %s" % [
				rogue.length, 100.0 * RoomCheck.luck(walked), RoomCheck.tell(walked, rogue.actions)])
		for enemy in room.enemies:
			var less := RoomCheck.best(RoomCheck.without(room, enemy.id))
			print("Without the %s: %s" % [RoomCheck.describe(enemy),
				"can't be won" if less.length == 0 else "%d moves, %d solutions" % [less.length, less.count]])


## Changes a room bit by bit and keeps what brings it closer to the rules. Starts from random tiles,
## or from the walls of two rooms we have, with everything else in new places.
func _search() -> void:
	var random := RandomNumberGenerator.new()
	random.randomize()
	while Time.get_ticks_msec() < _until:
		var grid := _fresh_grid(random)
		var score := -INF
		var stuck := 0
		while stuck < PATIENCE and Time.get_ticks_msec() < _until:
			var other := _change(grid, random) if score > -INF else grid
			if other == grid and score > -INF:
				continue
			var judged := _judge(other, score)
			stuck += 1
			if judged.score > score:
				stuck = 0
			if judged.score >= score:
				score = judged.score
				grid = judged.get("grid", other)
			if judged.good:
				_keep(judged)


func _keep(judged: Dictionary) -> void:
	var same := -1
	for i in _found.size():
		if (difference(_found[i].grid, judged.grid) < LEAST_DIFFERENT
				or shared(_found[i].grid, judged.grid) > MOST_SHARED):
			same = i
			break
	if same < 0:
		_found.append(judged)
	elif _found[same].score < judged.score:
		_found[same] = judged


## The first of many that has no quick problems, so no time goes to solving hopeless ones.
func _fresh_grid(random: RandomNumberGenerator) -> String:
	var grid := ""
	for i in 300:
		grid = _random_grid(random) if _starts.is_empty() or random.randf() < 0.3 else _mixed_grid(random)
		var room := RoomParser.parse(grid + _kit())
		if room != null and RoomCheck.quick_problems(room).is_empty() and _alike(grid) == 0:
			break
	return grid


## The top of one room on the bottom of another, with the start, the exit and the enemies elsewhere.
func _mixed_grid(random: RandomNumberGenerator) -> String:
	var halves: Array[String] = []
	for i in 2:
		var half := _starts[random.randi() % _starts.size()]
		halves.append(_mirror(half) if random.randf() < 0.5 else half)
	var cut := random.randi_range(2, 5) * 6
	var grid := halves[0].substr(0, cut) + halves[1].substr(cut)
	for i in grid.length():
		if not grid[i] in ".#x\n":
			grid[i] = "."
	for i in random.randi_range(2, 5) if hard else random.randi_range(1, 3):
		grid[_tile(random)] = ENEMIES[random.randi() % ENEMIES.length()]
	if gate:
		grid[_tile(random)] = "o"
		grid[_tile(random)] = "="
	grid[random.randi() % 5] = "E"
	grid[random.randi_range(2, 6) * 6 + (0 if random.randf() < 0.5 else 4)] = "S"
	return grid


## How much it is like one of the rooms we have. 0 is different enough.
func _alike(grid: String) -> int:
	var alike := 0
	for other in _others:
		alike = maxi(alike, maxi(LEAST_DIFFERENT - difference(grid, other), 2 * (shared(grid, other) - MOST_SHARED)))
	return alike


static func _mirror(grid: String) -> String:
	const TURNED := {"L": "R", "R": "L", "l": "r", "r": "l", "<": ">", ">": "<"}
	var other := grid
	for y in 7:
		for x in 5:
			var tile := grid[y * 6 + 4 - x]
			other[y * 6 + x] = TURNED.get(tile, tile)
	return other


func _random_grid(random: RandomNumberGenerator) -> String:
	var grid := ".....\n.....\n.....\n.....\n.....\n.....\n....."
	for i in random.randi_range(9, 15):
		grid[_tile(random)] = "#"
	for i in random.randi_range(0, 3):
		grid[_tile(random)] = "x"
	for i in random.randi_range(1, 3):
		grid[_tile(random)] = ENEMIES[random.randi() % ENEMIES.length()]
	if gate:
		grid[_tile(random)] = "o"
		grid[_tile(random)] = "="
	grid[random.randi() % 5] = "E"
	grid[36 + random.randi() % 5] = "S"
	return grid


func _gate_fits(room: RoomState) -> bool:
	return room.plates.size() == 1 and room.gates.size() == 1


func _tile(random: RandomNumberGenerator) -> int:
	return random.randi() % 7 * 6 + random.randi() % 5


func _change(grid: String, random: RandomNumberGenerator) -> String:
	var other := grid
	for i in random.randi_range(1, 3):
		var at := _tile(random)
		var to := _tile(random)
		if random.randf() < 0.35:
			# Move something, or swap two things. The exit stays at the top, the start at an edge.
			var tile := other[at]
			other[at] = other[to]
			other[to] = tile
		elif not other[at] in "SEo=":
			var chance := random.randf()
			if other[at] in ENEMIES and chance < 0.6:
				other[at] = ENEMIES[random.randi() % ENEMIES.length()]
			elif chance < 0.45:
				other[at] = "#"
			elif chance < 0.8:
				other[at] = "."
			elif chance < 0.92:
				other[at] = "x"
			else:
				other[at] = ENEMIES[random.randi() % ENEMIES.length()]
	var start := other.find("S")
	if other.find("E") > 4 or start < 6 or (start < 36 and not start % 6 in [0, 4]):
		return grid
	return other


func _kit() -> String:
	var kit := "\n"
	if hero != "rogue":
		kit += "\nhero " + hero
	if hard or bare:
		return kit + "\n" if hero != "rogue" else kit
	var own: Array = Heroes.ALL[hero].abilities if only == "" else [only]
	if not RoomCheck.taught_after("shadow step", place) and "shadow_step" in own:
		kit += "\nshadow_step 1"
	if not RoomCheck.taught_after("noise", place) and "noise" in own:
		kit += "\nnoise 1"
	return kit + "\n"


## A higher score is closer to the rules. "good" means it keeps to all of them.
## Goes from cheap to slow checks, and gives up once the score is sure to end up below `least`.
func _judge(grid: String, least := -INF) -> Dictionary:
	_tried += 1
	var room := RoomParser.parse(grid + _kit())
	var bad := {"score": -1000.0, "good": false}
	if room == null or room.enemies.size() > most_enemies:
		return bad
	if gate and not _gate_fits(room):
		return bad
	var problems := RoomCheck.quick_problems(room).size()
	var alike := _alike(grid)
	if problems > 0:
		bad.score = -200.0 - 20.0 * problems
		return bad
	if -2.0 * alike < least:
		return bad
	var known := {}
	# The fewer abilities, the quicker the search. So first see that you can't do without them,
	# which most rooms already fail. A longer way around them is closer to none.
	for kit: Array in [[0, 0], [0, 1], [1, 0]] if not hard else []:
		if kit[0] > room.shadow_steps or kit[1] > room.noises or kit == [room.shadow_steps, room.noises]:
			continue
		var way := RoomCheck.best(room, func(_from: RoomState, action: HeroAction, _to: RoomState) -> bool:
			return (action.kind == HeroAction.Kind.SHADOW_STEP and kit[0] == 0
				or action.kind == HeroAction.Kind.NOISE and kit[1] == 0), most_situations, known)
		if way.length > 0 or way.states > most_situations:
			bad.score = (-150.0 if kit == [0, 0] else -100.0) + way.length
			return bad
	var whole := RoomCheck.best(room, Callable(), most_situations, known)
	if whole.length == 0:
		bad.score = -90.0
		return bad

	var pace := RoomCheck.pace(room, whole.actions)
	var shortest := LEAST_MOVES_LESSON if place in RoomCheck.TAUGHT_IN.values() else least_moves
	var length_off := maxi(0, shortest - whole.length) + maxi(0, whole.length - most_moves)
	var close := room.enemies.filter(func(enemy: EnemyState) -> bool:
		var way := (enemy.pos - room.hero).abs()
		return way.x + way.y < LEAST_DISTANCE).size()
	# How much each fault weighs.
	var faults := 2.0 * alike + 3.0 * length_off + 6.0 * maxi(0, pace.waits - MOST_WAITS) + 8.0 * close
	faults += 3.0 * maxi(0, pace.ending - MOST_ENDING)
	var trick := RoomCheck.trick(room, whole.actions)
	if trick != "" and _tricks.has(trick):
		faults += 10.0
	faults += 4.0 * maxf(0.0, log(float(whole.count) / MOST_SOLUTIONS))
	faults += 5.0 * maxf(0.0, log(float(least_situations) / whole.states))
	if room.noises > 0:
		faults += 3.0 * maxi(0, LEAST_OPENING - pace.opening)
	if backstabber:
		# Someone to stab, and something else that kills.
		faults += 8.0 * maxi(0, 2 - room.enemies.size()) + (8.0 if room.spikes.is_empty() and room.gates.is_empty() else 0.0)
	if -faults < least:
		return bad
	faults += 25.0 * (wanted.size() - RoomCheck.needs(room, whole, wanted, known).size())
	if faults > 0.0:
		return {"score": -faults, "good": false}
	var needed := RoomCheck.needs(room, whole, RoomCheck.PRINCIPLES.keys(), known)
	var fresh := needed.filter(func(name: String) -> bool: return RoomCheck.TAUGHT_IN[name] == place or RoomCheck.taught_after(name, place))
	# One new thing at a time, and always at least something to use.
	faults = 6.0 * maxi(0, needed.size() - MOST_NEEDS) + 6.0 * maxi(0, fresh.size() - 1) + (6.0 if needed.is_empty() else 0.0)
	if faults > 0.0:
		return {"score": -faults, "good": false}
	var luck := maxf(RoomCheck.luck(room, known), 1e-7)
	if hard and luck > most_luck:
		return {"score": -2.0 * log(luck / most_luck), "good": false}
	var idle_spikes := RoomCheck.idle_spikes(room, whole)
	if not idle_spikes.is_empty():
		# One at a time: without the first, the others may start to matter.
		var cleaner := grid
		cleaner[idle_spikes[0].y * 6 + idle_spikes[0].x] = "."
		return _judge(cleaner, least)
	var odd := RoomCheck.odd_guards(room).size()
	faults = 2.0 * RoomCheck.idle_enemies(room, whole, needed).size() + 2.0 * maxi(0, odd - MOST_ODD_GUARDS)
	if faults == 0.0 and not Floors.is_before(place, 5) and not RoomCheck.can_be_doomed(room, known):
		faults = 1.0
	var detour := 0
	if backstabber:
		var stabs := _best_with(room, RoomGoal.Kind.ONLY_DAGGER, known)
		detour = stabs.length - whole.length
		if stabs.length == 0:
			faults += 8.0
		else:
			faults += 2.0 * maxi(0, LEAST_DETOUR - detour)
			faults += 0.0 if _best_with(room, RoomGoal.Kind.KILL_ALL, known).length < stabs.length else 4.0
	if faults > 0.0:
		return {"score": -faults, "good": false, "grid": grid}
	# Among good rooms: more to combine, one clear idea instead of many ways, no waiting.
	var score: float = 5.0 * needed.size() - 2.0 * log(float(whole.count)) - 3.0 * pace.waits + 0.5 * whole.length
	score += 3.0 * log(float(whole.states) / least_situations)
	score += 4.0 * room.enemies.size() - pace.ending + 1.5 * mini(pace.opening, 4) - 4.0 * odd
	score -= (4.0 if hard else 1.0) * log(luck)
	score += 2.0 * mini(detour, 8)
	return {"score": score, "good": true, "grid": grid, "room": room, "whole": whole, "needs": needed, "luck": luck}


## The shortest way out that meets the goal.
func _best_with(room: RoomState, goal: RoomGoal.Kind, known: Dictionary) -> Dictionary:
	return RoomCheck.best(room, func(from: RoomState, _action: HeroAction, to: RoomState) -> bool:
		return RoomGoal.breaks(goal, from, to), most_situations * 2, known)


## How many of the start, the exit and the enemies are in the same place, also when one is mirrored.
static func shared(a: String, b: String) -> int:
	var turned := _mirror(b)
	var straight := 0
	var mirrored := 0
	for i in a.length():
		if not a[i] in ".#x\n":
			straight += int(a[i] == b[i])
			mirrored += int(a[i] == turned[i])
	return maxi(straight, mirrored)


## How many tiles differ, also when one of them is mirrored.
static func difference(a: String, b: String) -> int:
	var turned := _mirror(b)
	var straight := 0
	var mirrored := 0
	for y in 7:
		for x in 5:
			straight += int(a[y * 6 + x] != b[y * 6 + x])
			mirrored += int(a[y * 6 + x] != turned[y * 6 + x])
	return mini(straight, mirrored)
