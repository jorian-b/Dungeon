extends SceneTree
## Works out in how few turns every character can win every numbered room, and writes that to
## src/rules/best_turns.gd for the counter in the game. Also when the tutorial should point out an
## ability, in src/game/ability_moments.gd. Run it after changing a room, a character
## or a rule. Takes about ten seconds.
## godot --headless --path . -s tools/count_turns.gd

const RoomCheck := preload("res://tools/room_check.gd")
const Workers := preload("res://tools/workers.gd")
const FILE := "res://src/rules/best_turns.gd"
const MOMENTS_FILE := "res://src/game/ability_moments.gd"
const MOST_STATES := 1000000


func _initialize() -> void:
	var asked := OS.get_cmdline_user_args()
	if not asked.is_empty():
		for one in asked:
			var room := load_room(one.get_slice(":", 0), one.get_slice(":", 1))
			print("TURNS %s %d %d" % [one, BestTurns.fingerprint(room), fewest(room)])
		quit()
		return
	var jobs: Array[PackedStringArray] = []
	for i in Workers.how_many():
		jobs.append(PackedStringArray())
	var next := 0
	for file in DirAccess.get_files_at("res://rooms"):
		if file.ends_with(".txt"):
			for id in Heroes.ALL:
				jobs[next % jobs.size()].append("%s:%s" % [id, file.get_basename()])
				next += 1
	var lines: Array[String] = []
	for printed in Workers.run("res://tools/count_turns.gd", jobs):
		for line in printed.split("\n"):
			if line.begins_with("TURNS "):
				var parts := line.strip_edges().split(" ")
				print(line.strip_edges())
				if parts[3] != "-2":
					lines.append("\t%s: %s, # %s" % [parts[2], parts[3], parts[1]])
	lines.sort_custom(func(a: String, b: String) -> bool: return a.get_slice("#", 1) < b.get_slice("#", 1))
	var text := FileAccess.get_file_as_string(FILE)
	var start := text.find("= {\n") + 4
	text = text.substr(0, start) + "\n".join(lines) + "\n" + text.substr(text.find("}\n", start))
	FileAccess.open(FILE, FileAccess.WRITE).store_string(text)
	print("%d of %d written." % [lines.size(), next])
	write_moments()
	quit()


static func write_moments() -> void:
	var lines := ""
	for number: int in Tutorial.LEARNED:
		var room := load_room("rogue", "%02d" % number)
		var moments := RoomCheck.ability_moments(room, Tutorial.LEARNED[number].kind)
		print("room %d: %d moments to point out %s" % [number, moments.size(), Tutorial.LEARNED[number].name])
		lines += "\t%d: %s,\n" % [number, moments]
	var text := FileAccess.get_file_as_string(MOMENTS_FILE)
	var start := text.find("= {\n") + 4
	text = text.substr(0, start) + lines + text.substr(text.find("}\n", start))
	FileAccess.open(MOMENTS_FILE, FileAccess.WRITE).store_string(text)


static func load_room(hero_id: String, number: String) -> RoomState:
	var room := RoomParser.parse(FileAccess.get_file_as_string("res://rooms/%s.txt" % number))
	Heroes.enter(room, hero_id)
	Heroes.equip(room, hero_id)
	return room


## The fewest turns to win, -1 if it can't be done and -2 if that takes too long to find out.
## A shadow step does not use a turn.
static func fewest(start: RoomState) -> int:
	var seen := {start.key(): true}
	var level: Array[RoomState] = [start]
	var turns := 0
	while not level.is_empty():
		var next: Array[RoomState] = []
		var index := 0
		while index < level.size():
			for way: Array in RoomCheck._ways_on(level[index]):
				var to: RoomState = way[1]
				if to.status == RoomState.Status.WON:
					return turns + 1
				if not seen.has(way[2]):
					seen[way[2]] = true
					if way[0].kind == HeroAction.Kind.SHADOW_STEP:
						level.append(to)
					else:
						next.append(to)
			index += 1
		if seen.size() > MOST_STATES:
			return -2
		level = next
		turns += 1
	return -1
