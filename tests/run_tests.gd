extends SceneTree
## Runs the test_* methods in tests/test_*.gd. Exits 1 if anything failed.
##
## - No arguments: all but the SLOW ones and the ROOM_CHECKS. This is the run for while you work and before a merge.
## - `-- all`: the slow ones too. tools/release_check.gd runs them.
## - `-- rooms`: only the ROOM_CHECKS, which the others leave out. The release check runs these as well.
## - `-- file.gd` or `-- file.gd:test_name`, as many as you like: just those, slow or not.
##
## With TEST_TIMES set in the environment it prints how long each test took, to see which
## belong in SLOW. Several processes share the work.

const Workers := preload("res://tools/workers.gd")
## These look at the rooms that are in the game, not at the code, and solve them one by one. They can only start to
## fail when a room or a rule changes, so they are part of the release check.
const ROOM_CHECKS: Array[String] = [
	"test_stars.gd:test_goals", "test_rooms.gd:test_what_the_last_room_needs", "test_rooms.gd:test_floor_3", "test_rooms.gd:test_floor_4",
	"test_rooms.gd:test_the_bell_ringer", "test_room_writer.gd:test_fewest_turns_counts_as_the_game_does",
	"test_rooms.gd:test_floor_2_first_half", "test_rooms.gd:test_what_the_rooms_of_floor_2_need",
	"test_rooms.gd:test_floor_2_second_half", "test_rooms.gd:test_what_the_rooms_of_floor_3_need",
	"test_rooms.gd:test_the_warden", "test_rooms.gd:test_floor_1", "test_rooms.gd:test_what_the_rooms_of_floor_1_need",
	"test_rooms.gd:test_the_bone_bull", "test_tutorial.gd:test_the_moments_to_point_out_an_ability_are_up_to_date",
]
## Each of these takes seconds, so they are part of the release check too. Run one by name after a change to what it
## covers. They are dealt out first, each to another process.
const SLOW: Array[String] = [
	# The rules, the solver and the turn search.
	"test_room_writer.gd:test_the_quick_search_finds_what_the_rules_find",
	"test_rules.gd:test_the_turn_without_the_hero_is_the_turn_wherever_nobody_asked", "test_room_writer.gd:test_fewest_turns",
	# The goals and the skulls they give.
	"test_stars.gd:test_two_goals",
	# How the rooms are drawn.
	"test_art.gd:test_rooms_are_cheap_to_draw",
	# Going from room to room, and the stairs.
	"test_main.gd:test_stairs_only_after_a_boss",
	# The boss of floor 3 and gates.
	"test_main.gd:test_a_gate_breaks_on_the_warden",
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
	if asked.is_empty() or asked[0] in ["all", "rooms"]:
		_share_out("" if asked.is_empty() else asked[0])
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


func _share_out(which: String) -> void:
	var work: Array[String] = []
	for file in DirAccess.get_files_at("res://tests"):
		if file.begins_with("test_") and file.ends_with(".gd"):
			var methods := _tests_in(load("res://tests/" + file))
			# Without any, the file itself: whoever gets it reports what is wrong with it.
			work.append_array([file] if methods.is_empty() else methods.map(func(method: String) -> String: return file + ":" + method))
	check((SLOW + ROOM_CHECKS).all(func(one: String) -> bool: return one in work), "a test in SLOW or ROOM_CHECKS no longer exists")
	work = work.filter(func(one: String) -> bool: return not one in SLOW and not one in ROOM_CHECKS)
	if which == "rooms":
		work = ROOM_CHECKS.duplicate()
	elif which == "all":
		work = SLOW + work
	else:
		print("%d slow tests left out. The release check runs them" % SLOW.size())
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
		var from := Time.get_ticks_msec()
		await suite.call(method, self)
		if OS.has_environment("TEST_TIMES"):
			print("TIME %6d ms  %s" % [Time.get_ticks_msec() - from, _current])
		check(_crashes.count == crashes_before, "script error, see above")
		if _passed + _failed == before + 1:
			check(false, "made no checks")


func check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		print("FAIL %s: %s" % [_current, message])
