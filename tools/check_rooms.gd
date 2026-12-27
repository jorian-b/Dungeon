extends SceneTree
## Tells what every numbered room asks of the player, and which rules it breaks.
## godot --headless --path . -s tools/check_rooms.gd
## Add room numbers after "--" to check only those.

const RoomCheck := preload("res://tools/room_check.gd")
const Workers := preload("res://tools/workers.gd")


func _initialize() -> void:
	var numbers := OS.get_cmdline_user_args()
	if numbers.size() == 1:
		print(report(numbers[0].to_int()))
		quit()
		return
	var jobs := Workers.rooms(numbers)
	if numbers.is_empty():
		for boss in Floors.BOSSES:
			jobs.append(PackedStringArray([str(boss)]))
	# The slowest room comes last, so start there.
	jobs.reverse()
	var reports := Workers.run("res://tools/check_rooms.gd", jobs)
	jobs.reverse()
	reports.reverse()
	var tricks: Dictionary[String, String] = {}
	for i in reports.size():
		var text := reports[i].substr(maxi(0, reports[i].find("Room "))).strip_edges()
		var trick := text.get_slice("Trick: ", 1).get_slice("\n", 0).strip_edges() if "Trick: " in text else ""
		if tricks.has(trick):
			text += "\n    ! the same trick as room " + tricks[trick]
		elif trick != "":
			tricks[trick] = jobs[i][0]
		print(text)
	quit()


static func report(number: int) -> String:
	var room := RoomParser.parse(FileAccess.get_file_as_string(Floors.path_of(number)))
	var known := {}
	var whole := RoomCheck.best(room, Callable(), RoomCheck.MOST_STATES, known)
	var needed := RoomCheck.needs(room, whole, RoomCheck.PRINCIPLES.keys(), known)
	var text := "Room %d: %d moves, %d shortest solutions, %d situations. Needs: %s" % [
		number, whole.length, whole.count, whole.states, ", ".join(needed) if needed else "nothing special"]
	var trick := RoomCheck.trick(room, whole.actions)
	if trick != "":
		text += "\n    Trick: " + trick
	for name in needed:
		if RoomCheck.taught_after(name, number):
			text += "\n    ! needs %s, which only room %d teaches" % [name, RoomCheck.TAUGHT_IN[name]]
	for problem in RoomCheck.quick_problems(room) + RoomCheck.idle_enemies(room, whole, needed) + RoomCheck.odd_guards(room):
		text += "\n    ! " + problem
	for skill: String in ["noises", "shadow_steps"]:
		if room.get(skill) > 0:
			var without := room.copy()
			without.set(skill, 0)
			if not Solver.solve(without).is_empty():
				text += "\n    ! can be won without its " + skill.trim_suffix("s").replace("_", " ")
	if not RoomCheck.can_be_doomed(room, known):
		text += "\n    Forgiving: whatever you do, you can still win"
	for spike in RoomCheck.idle_spikes(room, whole):
		text += "\n    ! spikes (%d, %d) make no difference" % [spike.x + 1, spike.y + 1]
	return text
