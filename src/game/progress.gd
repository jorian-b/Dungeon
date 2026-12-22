class_name Progress
extends RefCounted
## What the game remembers after you close it.

## The tests use another file, to leave the progress of whoever plays alone.
static var path := "user://progress.cfg"


static func is_tutorial_done() -> bool:
	var file := ConfigFile.new()
	return file.load(path) == OK and file.get_value("progress", "tutorial_done", false)


static func set_tutorial_done(done: bool) -> void:
	var file := ConfigFile.new()
	file.load(path)
	file.set_value("progress", "tutorial_done", done)
	file.save(path)
