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
	if numbers.is_empty():
		while FileAccess.file_exists(path_of(numbers.size() + 1)):
			numbers.append(str(numbers.size() + 1))
	var jobs: Array[PackedStringArray] = []
	for number in numbers:
		jobs.append(PackedStringArray([number]))
	# The slow rooms come last, so start with those.
	jobs.reverse()
	var reports: Array[String] = []
	while not jobs.is_empty():
		var batch := jobs.slice(0, Workers.how_many())
		jobs = jobs.slice(batch.size())
		reports.append_array(Workers.run("res://tools/check_rooms.gd", batch))
	reports.reverse()
	var tricks: Dictionary[String, String] = {}
	for i in reports.size():
		var text := reports[i].substr(maxi(0, reports[i].find("Room "))).strip_edges()
		var trick := text.get_slice("Trick: ", 1).get_slice("\n", 0).strip_edges() if "Trick: " in text else ""
		if tricks.has(trick):
			text += "\n    ! the same trick as room " + tricks[trick]
		elif trick != "":
			tricks[trick] = numbers[i]
		print(text)
	quit()


static func path_of(number: int) -> String:
	return "res://rooms/%02d.txt" % number


static func report(number: int) -> String:
	var room := RoomParser.parse(FileAccess.get_file_as_string(path_of(number)))
	var whole := RoomCheck.best(room)
	var needed := RoomCheck.needs(room, whole)
	var text := "Room %d: %d moves, %d shortest solutions, %d situations. Needs: %s" % [
		number, whole.length, whole.count, whole.states, ", ".join(needed) if needed else "nothing special"]
	var trick := RoomCheck.trick(room, whole.actions)
	if trick != "":
		text += "\n    Trick: " + trick
	for name in needed:
		if Floors.is_before(number, RoomCheck.TAUGHT_IN[name]):
			text += "\n    ! needs %s, which only room %d teaches" % [name, RoomCheck.TAUGHT_IN[name]]
	for problem in RoomCheck.quick_problems(room) + RoomCheck.idle_enemies(room, whole, needed) + RoomCheck.odd_guards(room):
		text += "\n    ! " + problem
	for spike in RoomCheck.idle_spikes(room, whole):
		text += "\n    ! spikes (%d, %d) make no difference" % [spike.x + 1, spike.y + 1]
	return text
