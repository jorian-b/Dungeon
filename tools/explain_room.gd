extends SceneTree
## Maps out how to get each star of a room, and what matters in it: how much longer it takes when you do one thing
## differently. For writing hints (src/game/hints.gd): what costs nothing to do differently is not worth a hint.
## godot --headless --path . -s tools/explain_room.gd -- 2-11
## Floor and room as the player sees them, or the number of the file. A boss is "1-boss". As many as you like.
## With "table" among them it prints Markdown for reading: a column for every star, with the actions under each other.

const RoomCheck := preload("res://tools/room_check.gd")
const ARROWS: Dictionary[Vector2i, String] = {
	Vector2i.UP: "up", Vector2i.RIGHT: "right", Vector2i.DOWN: "down", Vector2i.LEFT: "left", Vector2i.ZERO: "wait",
}
## The same in the table, where you read down a column of them.
const EMOJI: Dictionary[String, String] = {"up": "⬆️", "right": "➡️", "down": "⬇️", "left": "⬅️", "wait": "⏳"}
## Give up on a way that takes more actions than this.
const LONGEST := 45

var _room: RoomState
## The ways on from every situation that was looked at, for all the searches in one room.
var _known := {}
## For the table: the way to each star, and for everything that was tried differently what it costs for each star.
var _table := false
var _title := ""
var _ways: Dictionary[String, Array] = {}
var _costs: Dictionary[String, Dictionary] = {}


func _initialize() -> void:
	var asked := Array(OS.get_cmdline_user_args())
	_table = "table" in asked
	for room: String in asked:
		if room != "table":
			_explain(_number(room))
	quit()


static func _number(asked: String) -> int:
	if not "-" in asked:
		return asked.to_int()
	var number := asked.get_slice("-", 0).to_int()
	return 100 + number if asked.ends_with("boss") else Floors.rooms(number)[asked.get_slice("-", 1).to_int() - 1]


func _explain(number: int) -> void:
	var text := FileAccess.get_file_as_string(Floors.path_of(number)).strip_edges()
	_room = RoomParser.parse(text)
	_known.clear()
	_ways.clear()
	_costs.clear()
	var name := "F%d-%s" % [Floors.of(number), "boss" if Floors.is_boss(number) else str(Floors.number_on_floor(number))]
	print("\n# %s\n\n```\n%s\n```" % [name, text] if _table else "\n%s, room %d\n%s" % [name, number, text])
	_tell("Getting out" if _table else "Getting out, and the fewest turns", -1)
	for goal: RoomGoal.Kind in Stars.GOALS.get(number, []):
		_tell(Stars.NAMES[goal], goal)
	if _table:
		_print_ways()
		_print_costs()


func _print_ways() -> void:
	var rows: Array[PackedStringArray] = [PackedStringArray([""] + _ways.keys())]
	for i in _ways.values().map(func(way: Array) -> int: return way.size()).max():
		var row := PackedStringArray([str(i + 1)])
		for way: Array in _ways.values():
			row.append(way[i] if i < way.size() else "nothing found" if way.is_empty() and i == 0 else "")
		rows.append(row)
	_print_table(rows)


func _print_costs() -> void:
	if _costs.is_empty():
		return
	print("\n## What it costs to do one thing differently\n")
	var rows: Array[PackedStringArray] = [PackedStringArray([""] + _ways.keys())]
	for what: String in _costs:
		var row := PackedStringArray([what])
		for title: String in _ways:
			row.append(_costs[what].get(title, ""))
		rows.append(row)
	_print_table(rows)


## Lined up as well, so that it also reads as plain text.
static func _print_table(rows: Array[PackedStringArray]) -> void:
	for row in rows:
		for column in row.size():
			row[column] = " ".join(Array(row[column].split(" ")).map(func(word: String) -> String: return EMOJI.get(word, word)))
	var widths: Array[int] = []
	for column in rows[0].size():
		widths.append(rows.map(func(row: PackedStringArray) -> int: return row[column].length()).max())
	print()
	for i in rows.size():
		var line := "|"
		for column in widths.size():
			line += " %s |" % rows[i][column].rpad(widths[column])
		print(line)
		if i == 0:
			print("|", "|".join(widths.map(func(width: int) -> String: return "-".repeat(width + 2))), "|")


func _tell(title: String, goal: int) -> void:
	var way := _way(goal)
	_title = title
	_ways[title] = way.map(func(action: HeroAction) -> String: return RoomCheck.tell(_room, [action] as Array[HeroAction]))
	_say("\n%s: %s" % [title.to_upper(), "nothing found" if way.is_empty() else "%d actions" % way.size()])
	if way.is_empty():
		return
	var state := _room
	var killed: Array[int] = []
	for action in way:
		var next := Rules.perform(state, action)
		var line := "  %-26s hero (%d, %d)" % [RoomCheck.tell(_room, [action] as Array[HeroAction]), next.hero.x + 1, next.hero.y + 1]
		for enemy in state.enemies:
			if _is_gone(next, enemy.id):
				killed.append(enemy.id)
				line += " | %s DIES" % _name(enemy.id)
		for enemy in next.enemies:
			line += " | %s (%d, %d) %s %s" % [_name(enemy.id), enemy.pos.x + 1, enemy.pos.y + 1, ARROWS[enemy.facing],
				(EnemyState.Mode.find_key(enemy.mode) as String).to_lower()]
		_say(line + (" | spikes up" if next.spikes_up() and not next.spikes.is_empty() else ""))
		state = next
	_say("  What matters:")
	_tell_noise(goal, way.size())
	_tell_shadow_step(goal, way.size())
	for enemy in _room.enemies:
		if not enemy.is_boss():
			var dies := enemy.id in killed
			var other := func(from: RoomState, _action: HeroAction, to: RoomState) -> bool:
				return not _has(from, enemy.id) or _has(to, enemy.id)
			if dies:
				_cost("without killing the %s" % _name(enemy.id), goal, way.size(), other)
	for name: String in RoomCheck.PRINCIPLES:
		if RoomCheck.uses(_room, way, RoomCheck.PRINCIPLES[name]):
			var principle := RoomCheck.PRINCIPLES[name]
			_cost("without: %s" % name, goal, way.size(), func(from: RoomState, action: HeroAction, to: RoomState) -> bool:
				return not principle.call(from, action, to))


func _tell_noise(goal: int, best: int) -> void:
	if _room.noises == 0:
		return
	for direction: Vector2i in Solver.DIRECTIONS:
		_cost("noise only %s" % ARROWS[direction], goal, best, func(_from: RoomState, action: HeroAction, _to: RoomState) -> bool:
			return action.kind != HeroAction.Kind.NOISE or action.direction == direction)


## Where the enemy that you step behind looks decides where you land. Tells only what is possible.
func _tell_shadow_step(goal: int, best: int) -> void:
	if _room.shadow_steps == 0:
		return
	for enemy in _room.enemies:
		for direction: Vector2i in Solver.DIRECTIONS:
			_cost("shadow step only to the %s while it looks %s" % [_name(enemy.id), ARROWS[direction]], goal, best,
				func(from: RoomState, action: HeroAction, _to: RoomState) -> bool:
					return action.kind != HeroAction.Kind.SHADOW_STEP or action.enemy_id == enemy.id \
						and from.enemies.any(func(e: EnemyState) -> bool: return e.id == enemy.id and e.facing == direction), false)


func _cost(what: String, goal: int, best: int, allowed: Callable, also_impossible := true) -> void:
	var way := _way(goal, allowed)
	if way.is_empty() and not also_impossible:
		return
	var cost := "impossible" if way.is_empty() else "costs nothing" if way.size() == best else "+%d" % (way.size() - best)
	_say("    %-58s %s" % [what, cost])
	_costs.get_or_add(what, {})[_title] = cost


## Only for the full story: the table is printed once all is known.
func _say(line: String) -> void:
	if not _table:
		print(line)


func _name(id: int) -> String:
	for enemy in _room.enemies:
		if enemy.id == id:
			return RoomCheck.describe(enemy)
	return "one that came in"


static func _has(state: RoomState, id: int) -> bool:
	return state.enemies.any(func(enemy: EnemyState) -> bool: return enemy.id == id)


static func _is_gone(state: RoomState, id: int) -> bool:
	return not _has(state, id)


## The shortest way out that meets the goal (-1 is none) with only what `allowed` says yes to. Empty if there is none.
func _way(goal: int, allowed := Callable()) -> Array[HeroAction]:
	var waits_for := goal in RoomGoal.MUST_HAPPEN
	# Key to [state, whether the goal has happened, key without that].
	var level := {_room.key(): [_room, not waits_for, _room.key()]}
	var seen := {_room.key(): true}
	var came := {}
	for length in range(1, LONGEST + 1):
		var next := {}
		for key: String in level:
			var from: RoomState = level[key][0]
			var bare: String = level[key][2]
			if not _known.has(bare):
				_known[bare] = Solver.ways_on(from)
			for on: Array in _known[bare]:
				var to: RoomState = on[1]
				if allowed.is_valid() and not allowed.call(from, on[0], to) or goal >= 0 and RoomGoal.breaks(goal, _room, from, to):
					continue
				var happened: bool = level[key][1] or RoomGoal.happens(goal, _room, to)
				if to.status == RoomState.Status.WON:
					if happened:
						return RoomCheck._way(came, key, on[0])
					continue
				var to_key: String = on[2] + ("" if happened == not waits_for else " happened")
				if not seen.has(to_key):
					seen[to_key] = true
					next[to_key] = [to, happened, on[2]]
					came[to_key] = [key, on[0]]
		if next.is_empty():
			break
		level = next
	return []
