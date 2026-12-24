class_name Progress
extends RefCounted
## What the game remembers after you close it.

## The tests use another file, to leave the progress of whoever plays alone.
static var path := "user://progress.cfg"


## The room this character was in last. The first one if it has not played yet.
static func room(hero_id: String) -> int:
	var file := ConfigFile.new()
	file.load(path)
	var rooms: Array = Heroes.ALL[hero_id].rooms
	var last: Variant = file.get_value("rooms", hero_id, rooms[0])
	return last if last in rooms else rooms[0]


static func set_room(hero_id: String, number: int) -> void:
	var file := ConfigFile.new()
	file.load(path)
	file.set_value("rooms", hero_id, number)
	file.save(path)
