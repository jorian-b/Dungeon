extends SceneTree
## Runs every test_* method in tests/test_*.gd. Exits 1 if anything failed.
## Several processes share the work. Each is started with the "file:method"s it has to do.

const Workers := preload("res://tools/workers.gd")
## These take the longest, so they are dealt out first, each to another process.
const SLOWEST: Array[String] = [
	"test_rooms.gd:test_floor_2_first_half", "test_rooms.gd:test_floor_2_second_half",
	"test_rooms.gd:test_floor_3", "test_rooms.gd:test_the_bell_ringer",
	"test_rooms.gd:test_what_the_last_room_needs", "test_rooms.gd:test_what_the_rooms_of_floor_2_need",
]

## Notices script errors, so a test that crashes halfway counts as failed.
class CrashCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1


var _crashes := CrashCounter.new()
var _passed := 0
var _failed := 0
var _current := ""


func _initialize() -> void:
	var asked := OS.get_cmdline_user_args()
	if asked.is_empty():
		_share_out()
	else:
		OS.add_logger(_crashes)
		# Each process has its own, or they would change each other's.
		Progress.path = "user://test_progress_%d.cfg" % OS.get_process_id()
		BuiltRooms.path = "user://test_built_rooms_%d.cfg" % OS.get_process_id()
		# Nothing is in the tree before the first frame.
		await process_frame
		for one in asked:
			await _run(one.get_slice(":", 0), one.get_slice(":", 1) if ":" in one else "")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.path))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BuiltRooms.path))
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 or _passed == 0 else 0)


func _share_out() -> void:
	var work: Array[String] = []
	for file in DirAccess.get_files_at("res://tests"):
		if file.begins_with("test_") and file.ends_with(".gd"):
			var methods := _tests_in(load("res://tests/" + file))
			# Without any, the file itself: whoever gets it reports what is wrong with it.
			work.append_array([file] if methods.is_empty() else methods.map(func(method: String) -> String: return file + ":" + method))
	check(SLOWEST.all(func(one: String) -> bool: return one in work), "a test in SLOWEST no longer exists")
	work = SLOWEST + work.filter(func(one: String) -> bool: return not one in SLOWEST)
	var jobs: Array[PackedStringArray] = []
	for i in mini(Workers.how_many(), work.size()):
		jobs.append(PackedStringArray())
	for i in work.size():
		jobs[i % jobs.size()].append(work[i])
	var results := Workers.run("res://tests/run_tests.gd", jobs)
	for i in results.size():
		var finished := false
		for line in results[i].replace("\r", "").split("\n"):
			var words := line.split(" ")
			if words.size() == 4 and words[1] == "passed," and words[3] == "failed":
				finished = true
				_passed += words[0].to_int()
				_failed += words[2].to_int()
			elif line != "" and not line.begins_with("Godot Engine"):
				print(line)
		if not finished:
			_current = ", ".join(jobs[i])
			check(false, "this process stopped halfway")


static func _tests_in(script: GDScript) -> Array[String]:
	var names: Array[String] = []
	if script != null:
		for method in script.get_script_method_list():
			if method.name.begins_with("test_"):
				names.append(method.name)
	return names


## Runs one test, or all tests in the file.
func _run(file: String, only: String) -> void:
	var script := load("res://tests/" + file) as GDScript
	if script == null or not script.can_instantiate():
		_current = file
		check(false, "script does not load")
		return
	var suite: Object = script.new()
	for method in _tests_in(script):
		if only != "" and method != only:
			continue
		_current = "%s:%s" % [file, method]
		var before := _passed + _failed
		var crashes_before := _crashes.count
		await suite.call(method, self)
		check(_crashes.count == crashes_before, "script error, see above")
		if _passed + _failed == before + 1:
			check(false, "made no checks")


func check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		print("FAIL %s: %s" % [_current, message])
