extends SceneTree
## Everything to look at before a release, in one go: the numbers the game keeps about its rooms, every test, and
## what every room and goal is like. Takes about six minutes. Not for every commit or merge.
## godot --headless --path . -s tools/release_check.gd
##
## Ends with what is wrong and exits 1 if there is anything. What the rooms and goals could do better comes above
## it, as remarks: that is for a person to judge.

const CountTurns := preload("res://tools/count_turns.gd")

var _wrong: Array[String] = []


func _initialize() -> void:
	_title("The turn counter, and when to point out an ability")
	var files: Array[String] = [CountTurns.FILE, CountTurns.MOMENTS_FILE]
	var before := files.map(FileAccess.get_md5)
	if _run("res://tools/count_turns.gd").code != 0:
		_wrong.append("count_turns.gd did not finish")
	for i in files.size():
		if FileAccess.get_md5(files[i]) == before[i]:
			print("Up to date: ", files[i])
		else:
			print("Was out of date, and is written anew: ", files[i])
			_wrong.append("%s was out of date. It is right now: look at it and commit it" % files[i])
	for which: Array in [["all", "The tests"], ["rooms", "The rooms: can be won, need their tricks, goals and turns are right"]]:
		_title(which[1])
		var tests := _run("res://tests/run_tests.gd", which[0])
		# Godot's own remarks are only worth reading if something is wrong.
		print(tests.text if tests.code != 0 else tests.text.get_slice("\n", tests.text.count("\n")))
		if tests.code != 0:
			_wrong.append("%s: something failed" % which[1].get_slice(":", 0))
	for tool: Array in [["check_rooms", "What could be better about the rooms", "Room "], ["check_goals", "Goals you get without trying", "Floor "]]:
		_title(tool[1])
		var found := _run("res://tools/%s.gd" % tool[0])
		var remarks := _remarks(found.text, tool[2])
		if tool[2] == "Room ":
			remarks.assign(remarks.map(_as_on_screen))
		print("Nothing" if remarks.is_empty() else "\n".join(remarks))
		if found.code != 0 or not tool[2] in found.text or "did not run" in found.text:
			_wrong.append("%s.gd did not finish" % tool[0])
	_title("Result")
	print("Ready for a release." if _wrong.is_empty() else "Not ready:\n- " + "\n- ".join(_wrong))
	quit(0 if _wrong.is_empty() else 1)


func _title(text: String) -> void:
	print("\n== %s ==" % text)


## Runs another script and gives what it printed and its exit code.
func _run(script: String, argument := "") -> Dictionary:
	var arguments := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", script])
	if argument != "":
		arguments.append_array(["--", argument])
	var output := []
	var code := OS.execute(OS.get_executable_path(), arguments, output, true)
	var text := "".join(output).replace("\r", "")
	return {code = code, text = text.substr(text.find("\n") + 1).strip_edges()}


## Only the lines with a "!", each after the room it is about.
static func _remarks(text: String, about: String) -> Array[String]:
	var remarks: Array[String] = []
	var room := ""
	for line in text.split("\n"):
		if line.begins_with(about):
			room = line.get_slice(":", 0)
		elif line.strip_edges().begins_with("!"):
			remarks.append("%s: %s" % [room, line.strip_edges().trim_prefix("! ")])
	return remarks


## check_rooms.gd counts rooms by their file, but the player sees floors that each start again at 1.
static func _as_on_screen(remark: String) -> String:
	var number := RegEx.create_from_string("[Rr]oom (\\d+)")
	var found := number.search_all(remark)
	found.reverse()
	for one in found:
		var room := one.get_string(1).to_int()
		if room in Floors.order():
			remark = remark.substr(0, one.get_start()) + "floor %d room %d (file %02d)" % [
				Floors.of(room), Floors.number_on_floor(room), room] + remark.substr(one.get_end())
	return remark.left(1).to_upper() + remark.substr(1)
