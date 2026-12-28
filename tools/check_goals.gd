extends SceneTree
## Tells for every goal a room could have whether it is worth a star, or whether you get it without trying.
## An easy goal is fine next to a second one. Takes about a minute, and is no test: run it after changing a goal, or a room that has one.
## godot --headless --path . -s tools/check_goals.gd
## Add room numbers after "--" to check only those.
##
## For that, made-up players who do not know the goals play the room many times. They mostly walk towards a way out
## but often take another way, and they take back a move that dooms them.

const CountTurns := preload("res://tools/count_turns.gd")
const Workers := preload("res://tools/workers.gd")
const RUNS := 2000
## How well they know the way: they wander, or hardly make a detour.
const PLAYERS: Array[float] = [1.0, 2.0]
## From this part of the runs on a goal is as good as free, or too easy to be proud of.
const FREE := 0.6
const EASY := 0.25
const TOO_LONG := 200
const MOST_TIME := 60000

## Every state of the room, and from each one the steps [to, turns, goals it breaks, goals it makes happen].
## `to` is OUT for the way out. A goal that has to happen counts as broken until it does.
const OUT := -1
var _states: Array[RoomState] = []
var _steps: Array[Array] = []
var _not_yet := 0


func _initialize() -> void:
	var numbers := OS.get_cmdline_user_args()
	if numbers.size() == 1:
		print(report(numbers[0].to_int()))
		quit()
		return
	var jobs := Workers.rooms(numbers)
	var texts := Workers.run("res://tools/check_goals.gd", jobs)
	for i in texts.size():
		var from := texts[i].find("Floor ")
		print(texts[i].substr(from).strip_edges() if from >= 0 else "! File %s did not run. Try it again." % jobs[i][0])
	quit()


func report(number: int) -> String:
	seed(number)
	var text := "Floor %d room %d (file %02d): " % [Floors.of(number), Floors.number_on_floor(number), number]
	if not _explore(CountTurns.load_room("rogue", "%02d" % number)):
		return text + "too big to check"
	var left := _turns_left()
	text += "%d turns" % left[0]
	var shares: Array[PackedFloat32Array] = []
	for skill in PLAYERS:
		shares.append(_play(left, skill))
	for goal: RoomGoal.Kind in Stars.NAMES:
		var goals: Array = Stars.GOALS.get(number, [])
		var has := goal in goals
		var found := _fewest(goal)
		if found[0] < 0:
			if has:
				text += "\n  ! %s: impossible" % Stars.NAMES[goal]
			continue
		if found[1] < 0:
			if has:
				text += "\n  ! %s: you can't miss it" % Stars.NAMES[goal]
			continue
		var most := maxf(shares[0][goal], shares[1][goal])
		var verdict := "nearly free" if most >= FREE else "easy" if most >= EASY else "good"
		text += "\n  %s %s: %s. %d turns with it, %d without. Without trying %d%% get it, and %d%% of those who know the way" % [
			"!" if has and verdict != "good" and goals.size() == 1 else "*" if has else " ", Stars.NAMES[goal], verdict, found[0], found[1],
			roundi(100 * shares[0][goal]), roundi(100 * shares[1][goal])]
	if not "\n" in text:
		text += "\n    no goal that you can both meet and miss"
	return text


func _explore(start: RoomState) -> bool:
	var until := Time.get_ticks_msec() + MOST_TIME
	var number := {start.key(): 0}
	_states.assign([start])
	_steps.clear()
	_not_yet = 0
	for goal: RoomGoal.Kind in RoomGoal.MUST_HAPPEN:
		_not_yet |= 1 << goal
	while _steps.size() < _states.size():
		if Time.get_ticks_msec() > until:
			return false
		var before := _states[_steps.size()]
		var steps := []
		for way in Solver.ways_on(before):
			var after: RoomState = way[1]
			var broken := 0
			var happened := 0
			for goal: RoomGoal.Kind in Stars.NAMES:
				if RoomGoal.breaks(goal, start, before, after):
					broken |= 1 << goal
				if RoomGoal.happens(goal, start, after):
					happened |= 1 << goal
			var to := OUT
			if after.status != RoomState.Status.WON:
				if not number.has(way[2]):
					number[way[2]] = _states.size()
					_states.append(after)
				to = number[way[2]]
			var action: HeroAction = way[0]
			# Only a shadow step takes no turn.
			steps.append([to, 0 if action.kind == HeroAction.Kind.SHADOW_STEP else 1, broken, happened])
		_steps.append(steps)
	return true


## For every state in how few turns you can still get out, or -1 if you can't.
func _turns_left() -> PackedInt32Array:
	var into: Array[Array] = []
	into.resize(_states.size() + 1)
	for i in into.size():
		into[i] = []
	# The way out is the last one.
	for from in _steps.size():
		for step: Array in _steps[from]:
			into[step[0]].append([from, step[1]])
	var left := PackedInt32Array()
	left.resize(into.size())
	left.fill(-1)
	_spread([into.size() - 1], func(at: int) -> Array: return into[at], func(at: int, turns: int) -> void: left[at] = turns)
	return left


## The fewest turns to get out with the goal, and without it. -1 if there is no such way.
func _fewest(goal: RoomGoal.Kind) -> Array[int]:
	var found: Array[int] = [-1, -1]
	# Every state twice: with the goal still whole, and with it broken.
	var out := _states.size() * 2
	_spread([_not_yet >> goal & 1],
		func(at: int) -> Array:
			if at >= out:
				return []
			var ways := []
			for step: Array in _steps[at >> 1]:
				var broken: int = ((at & 1) | (step[2] >> goal & 1)) & ~(step[3] >> goal & 1)
				ways.append([(out if step[0] == OUT else step[0] * 2) + broken, step[1]])
			return ways,
		func(at: int, turns: int) -> void:
			if at >= out:
				found[at - out] = turns)
	return found


## Goes over everything that can be reached, nearest first. `ways` gives [to, turns] and `reached` hears how far each is.
func _spread(from: Array, ways: Callable, reached: Callable) -> void:
	var done := {}
	var levels: Array[Array] = [from]
	var turns := 0
	while turns < levels.size():
		# Grows while it is read: a shadow step takes no turn.
		var level := levels[turns]
		var i := 0
		while i < level.size():
			var at: int = level[i]
			i += 1
			if done.has(at):
				continue
			done[at] = true
			reached.call(at, turns)
			for way: Array in ways.call(at):
				if not done.has(way[0]):
					while levels.size() <= turns + way[1]:
						levels.append([])
					levels[turns + way[1]].append(way[0])
		turns += 1


## The part of the runs that got each goal.
func _play(left: PackedInt32Array, skill: float) -> PackedFloat32Array:
	var met := PackedFloat32Array()
	met.resize(Stars.NAMES.size())
	var wins := 0
	for run in RUNS:
		var at := 0
		var broken := _not_yet
		var turns := 0
		while at != OUT and turns < TOO_LONG:
			var weights := PackedFloat32Array()
			for step: Array in _steps[at]:
				# Of the way out it is 0.
				var further := left[step[0]]
				weights.append(0.0 if further < 0 else exp(-skill * (step[1] + further - left[at])))
			var step: Array = _steps[at][_pick(weights)]
			broken = (broken | step[2]) & ~step[3]
			turns += step[1]
			at = step[0]
		if at != OUT:
			continue
		wins += 1
		for goal in met.size():
			if broken >> goal & 1 == 0:
				met[goal] += 1
	for goal in met.size():
		met[goal] /= maxi(1, wins)
	return met


func _pick(weights: PackedFloat32Array) -> int:
	var sum := 0.0
	for weight in weights:
		sum += weight
	var at := randf() * sum
	var last := 0
	for i in weights.size():
		if weights[i] > 0.0:
			last = i
			at -= weights[i]
			if at <= 0.0:
				break
	return last
