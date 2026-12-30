class_name Progress
extends RefCounted
## What the game remembers after you close it.

## The tests use another file, to leave the progress of whoever plays alone.
static var path := "user://progress.cfg"


static func _load() -> ConfigFile:
	var file := ConfigFile.new()
	file.load(path)
	return file


## Under what name the stars of a room are kept.
static func _key(hero_id: String, number: int) -> String:
	return "%s_%d" % [hero_id, number]


## The room this character was in last. The first one if it has not played yet.
static func room(hero_id: String) -> int:
	var file := _load()
	var rooms := Floors.of_hero(hero_id)
	var last: Variant = file.get_value("rooms", hero_id, rooms[0])
	return last if last in rooms else rooms[0]


static func set_room(hero_id: String, number: int) -> void:
	var file := _load()
	file.set_value("rooms", hero_id, number)
	file.save(path)


## The stars this character has: for every room it finished, which ones, as Stars keeps them.
static func stars(hero_id: String) -> Dictionary[int, int]:
	var file := _load()
	var all: Dictionary[int, int] = {}
	for number in Floors.of_hero(hero_id):
		var got: Variant = file.get_value("stars", _key(hero_id, number), 0)
		if got is int and got > 0:
			# A room may have had more stars before.
			all[number] = got & Stars.possible(number)
	return all


## Adds what a run earned to what it had. Stars can come from different runs.
static func add_stars(hero_id: String, number: int, got: int) -> void:
	var file := _load()
	var key := _key(hero_id, number)
	file.set_value("stars", key, file.get_value("stars", key, 0) | got)
	file.save(path)


## Under what name the failed tries at a star of a room are kept.
static func _try_key(hero_id: String, number: int, star: int) -> String:
	return "%s_%d" % [_key(hero_id, number), star]


## How often this character failed to get a star of a room. Not counted on once that opened the hint.
static func tries(hero_id: String, number: int, star := Stars.FINISH) -> int:
	return _load().get_value("tries", _try_key(hero_id, number, star), 0)


static func add_try(hero_id: String, number: int, star := Stars.FINISH) -> void:
	var failed := tries(hero_id, number, star)
	if failed < Hints.TRIES:
		var file := _load()
		file.set_value("tries", _try_key(hero_id, number, star), failed + 1)
		file.save(path)


## This character starts all over: no stars, no hints, every room shut but the first.
static func wipe(hero_id: String) -> void:
	var file := _load()
	for number in Floors.of_hero(hero_id):
		var key := _key(hero_id, number)
		if file.has_section_key("stars", key):
			file.erase_section_key("stars", key)
		for star in Stars.of(number):
			var failed := _try_key(hero_id, number, star[0])
			if file.has_section_key("tries", failed):
				file.erase_section_key("tries", failed)
	if file.has_section_key("rooms", hero_id):
		file.erase_section_key("rooms", hero_id)
	file.set_value("testing", "all_open", false)
	file.save(path)


## Whether the player wants to hear the game. Wiping the progress leaves this alone.
static func sound() -> bool:
	return _load().get_value("settings", "sound", true)


static func set_sound(value: bool) -> void:
	var file := _load()
	file.set_value("settings", "sound", value)
	file.save(path)


## For whoever tests the game: every room is open.
static func all_open() -> bool:
	var file := _load()
	return file.get_value("testing", "all_open", false)


static func set_all_open(value: bool) -> void:
	var file := _load()
	file.set_value("testing", "all_open", value)
	file.save(path)
