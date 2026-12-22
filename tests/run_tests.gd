extends SceneTree
## Runs every test_* method in tests/test_*.gd. Exits 1 if anything failed.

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
	OS.add_logger(_crashes)
	Progress.path = "user://test_progress.cfg"
	Progress.set_tutorial_done(true)
	# So nobody waits for the animations.
	Engine.time_scale = 5.0
	var files := Array(DirAccess.get_files_at("res://tests"))
	files.sort()
	for file: String in files:
		if file.begins_with("test_") and file.ends_with(".gd"):
			await _run_file("res://tests/" + file)
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 or _passed == 0 else 0)


func _run_file(path: String) -> void:
	var script := load(path) as GDScript
	if script == null or not script.can_instantiate():
		_current = path
		check(false, "script does not load")
		return
	var suite: Object = script.new()
	for method in script.get_script_method_list():
		if not method.name.begins_with("test_"):
			continue
		_current = "%s:%s" % [path.get_file(), method.name]
		var before := _passed + _failed
		var crashes_before := _crashes.count
		await suite.call(method.name, self)
		check(_crashes.count == crashes_before, "script error, see above")
		if _passed + _failed == before + 1:
			check(false, "made no checks")


func check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		print("FAIL %s: %s" % [_current, message])
