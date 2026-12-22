extends SceneTree
## Looks for new rooms that keep to everything docs/design.md says about levels.
##
## godot --headless --path . -s tools/make_rooms.gd -- place=14 needs="lure,spike trap" seconds=60
##
## place    which room number it is for. Sets the abilities, and what the player has learned by then.
## needs    principles from RoomCheck.PRINCIPLES that you must not be able to do without. Optional.
## seconds  how long to look
## count    how many rooms to show at most
##
## The rooms go to build/rooms/. Look at them before you use one: this finds rooms that follow
## the rules, not rooms that are fun. Play one with tools/play_room.gd.

const RoomCheck := preload("res://tools/room_check.gd")
const Workers := preload("res://tools/workers.gd")
const FOLDER := "res://build/rooms"
## No harder than the hardest rooms we have.
const MOST_MOVES := 21
const MOST_NEEDS := 6
const MOST_SITUATIONS := 3000
## Waiting is dull, so hardly any of it.
const MOST_WAITS := 1
const MOST_SOLUTIONS := 12
## Walking out after the puzzle is solved should not take long.
const MOST_ENDING := 7
## Fewer different tiles than this is the same room again.
const LEAST_DIFFERENT := 12
## With more than this many of the start, the exit and the enemies in the same places, it plays the same.
const MOST_SHARED := 2
## Enemies closer than this many steps to the start feel like an ambush.
const LEAST_DISTANCE := 3
## Try another start after this many changes in a row that did not help.
const PATIENCE := 250
const ENEMIES := "URDLurdl^>v<"

var place := 16
var wanted: Array[String] = []
var seconds := 60.0
var count := 5
## One of the processes that do the searching. It prints what it finds for the first one to read.
var worker := false

var _until := 0
var _others: Array[String] = []
## The ones with the same abilities.
var _starts: Array[String] = []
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
			"count":
				count = parts[1].to_int()
	for name in wanted:
		if not RoomCheck.PRINCIPLES.has(name):
			print("Unknown principle '%s'. Choose from: %s" % [name, ", ".join(RoomCheck.PRINCIPLES.keys())])
			quit(1)
			return
	for file in DirAccess.get_files_at("res://rooms"):
		if file.ends_with(".txt"):
			var text := FileAccess.get_file_as_string("res://rooms/" + file).replace("\r", "").strip_edges()
			_others.append(text.substr(0, 41))
			if text.substr(41) == _kit().strip_edges(false):
				_starts.append(text.substr(0, 41))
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
	for i in mini(count, _found.size()):
		var one := _found[i]
		var path := "%s/%02d-%d.txt" % [FOLDER, place, i + 1]
		FileAccess.open(path, FileAccess.WRITE).store_string(one.grid + _kit())
		var room: RoomState = one.room
		print("\n%s: %d moves, %d shortest solutions, %d situations\n%s" % [
			path, one.whole.length, one.whole.count, one.whole.states, one.grid])
		print("Needs: ", ", ".join(one.needs))
		print("Solution: ", RoomCheck.tell(room, one.whole.actions))
		for enemy in room.enemies:
			var less := RoomCheck.best(RoomCheck.without(room, enemy.id))
			print("Without the %s: %s" % [RoomCheck.describe(enemy),
				"can't be won" if less.length == 0 else "%d moves, %d solutions" % [less.length, less.count]])


## Changes a room bit by bit and keeps what brings it closer to the rules. Starts from random tiles,
## or from a room we have: then it has to drift away until it is a different room that still works.
func _search() -> void:
	var random := RandomNumberGenerator.new()
	random.randomize()
	while Time.get_ticks_msec() < _until:
		var grid := _random_grid(random) if _starts.is_empty() or random.randf() < 0.25 else _known_grid(random)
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
				grid = other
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


func _known_grid(random: RandomNumberGenerator) -> String:
	var grid := _starts[random.randi() % _starts.size()]
	return _mirror(grid) if random.randf() < 0.5 else grid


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
	grid[random.randi() % 5] = "E"
	grid[36 + random.randi() % 5] = "S"
	return grid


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
		elif not other[at] in "SE":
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
	if place >= RoomCheck.TAUGHT_IN["shadow step"]:
		kit += "\nshadow_step 1"
	if place >= RoomCheck.TAUGHT_IN["distract"]:
		kit += "\ndistract 1"
	return kit + "\n"


## A higher score is closer to the rules. "good" means it keeps to all of them.
## Goes from cheap to slow checks, and gives up once the score is sure to end up below `least`.
func _judge(grid: String, least := -INF) -> Dictionary:
	_tried += 1
	var room := RoomParser.parse(grid + _kit())
	var bad := {"score": -1000.0, "good": false}
	if room == null or room.enemies.size() > 4:
		return bad
	var problems := RoomCheck.quick_problems(room).size()
	var alike := 0
	for other in _others:
		alike = maxi(alike, maxi(LEAST_DIFFERENT - difference(grid, other), 2 * (shared(grid, other) - MOST_SHARED)))
	if problems > 0:
		bad.score = -200.0 - 20.0 * problems
		return bad
	if -2.0 * alike < least:
		return bad
	# The fewer abilities, the quicker the search. So first see that you can't do without them,
	# which most rooms already fail. A longer way around them is closer to none.
	for kit: Array in [[0, 0], [0, 1], [1, 0]]:
		if kit[0] > room.shadow_steps or kit[1] > room.distracts or kit == [room.shadow_steps, room.distracts]:
			continue
		var bare := room.copy()
		bare.shadow_steps = kit[0]
		bare.distracts = kit[1]
		var way := RoomCheck.best(bare, Callable(), MOST_SITUATIONS)
		if way.length > 0 or way.states > MOST_SITUATIONS:
			bad.score = (-150.0 if kit == [0, 0] else -100.0) + way.length
			return bad
	var whole := RoomCheck.best(room, Callable(), MOST_SITUATIONS)
	if whole.length == 0:
		bad.score = -90.0
		return bad

	var pace := RoomCheck.pace(room, whole.actions)
	var least_moves := 8 if place < 7 else 10
	var length_off := maxi(0, least_moves - whole.length) + maxi(0, whole.length - MOST_MOVES)
	var close := room.enemies.filter(func(enemy: EnemyState) -> bool:
		var way := (enemy.pos - room.hero).abs()
		return way.x + way.y < LEAST_DISTANCE).size()
	# How much each fault weighs.
	var faults := 2.0 * alike + 3.0 * length_off + 6.0 * maxi(0, pace.waits - MOST_WAITS) + 8.0 * close
	faults += 3.0 * maxi(0, pace.ending - MOST_ENDING)
	faults += 4.0 * maxf(0.0, log(float(whole.count) / MOST_SOLUTIONS))
	if -faults < least:
		return bad
	faults += 25.0 * (wanted.size() - RoomCheck.needs(room, whole, wanted).size())
	if faults > 0.0:
		return {"score": -faults, "good": false}
	var needed := RoomCheck.needs(room, whole)
	var fresh := needed.filter(func(name: String) -> bool: return RoomCheck.TAUGHT_IN[name] >= place)
	# One new thing at a time, and always at least something to use.
	faults = 6.0 * maxi(0, needed.size() - MOST_NEEDS) + 6.0 * maxi(0, fresh.size() - 1) + (6.0 if needed.is_empty() else 0.0)
	if faults > 0.0:
		return {"score": -faults, "good": false}
	var idle_spikes := RoomCheck.idle_spikes(room, whole).size()
	faults = 2.0 * RoomCheck.idle_enemies(room, whole, needed).size() + idle_spikes
	if faults == 0.0 and place > 4 and not RoomCheck.can_be_doomed(room):
		faults = 1.0
	if faults > 0.0:
		return {"score": -faults, "good": false}
	# Among good rooms: more to combine, one clear idea instead of many ways, no waiting.
	var score: float = 5.0 * needed.size() - 2.0 * log(float(whole.count)) - 3.0 * pace.waits + 0.3 * whole.length
	# Beating an enemy or using an ability right away takes no thought.
	score += 4.0 * room.enemies.size() - pace.ending + 1.5 * mini(pace.opening, 4)
	return {"score": score, "good": true, "grid": grid, "room": room, "whole": whole, "needs": needed}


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
