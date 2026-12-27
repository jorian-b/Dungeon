class_name Progress
extends RefCounted
## What the game remembers after you close it.

## The tests use another file, to leave the progress of whoever plays alone.
static var path := "user://progress.cfg"


## The room this character was in last. The first one if it has not played yet.
static func room(hero_id: String) -> int:
	var file := ConfigFile.new()
	file.load(path)
	var rooms := Floors.of_hero(hero_id)
	var last: Variant = file.get_value("rooms", hero_id, rooms[0])
	return last if last in rooms else rooms[0]


static func set_room(hero_id: String, number: int) -> void:
	var file := ConfigFile.new()
	file.load(path)
	file.set_value("rooms", hero_id, number)
	file.save(path)


## The stars this character has: for every room it finished, which ones, as Stars keeps them.
static func stars(hero_id: String) -> Dictionary[int, int]:
	var file := ConfigFile.new()
	file.load(path)
	var all: Dictionary[int, int] = {}
	for number in Floors.of_hero(hero_id):
		var got: Variant = file.get_value("stars", "%s_%d" % [hero_id, number], 0)
		if got is int and got > 0:
			# A room may have had more stars before.
			all[number] = got & Stars.possible(number)
	return all


## Adds what a run earned to what it had. Stars can come from different runs.
static func add_stars(hero_id: String, number: int, got: int) -> void:
	var file := ConfigFile.new()
	file.load(path)
	var key := "%s_%d" % [hero_id, number]
	file.set_value("stars", key, file.get_value("stars", key, 0) | got)
	file.save(path)


## This character starts all over: no stars, every room shut but the first.
static func wipe(hero_id: String) -> void:
	var file := ConfigFile.new()
	file.load(path)
	for number in Floors.of_hero(hero_id):
		var key := "%s_%d" % [hero_id, number]
		if file.has_section_key("stars", key):
			file.erase_section_key("stars", key)
	if file.has_section_key("rooms", hero_id):
		file.erase_section_key("rooms", hero_id)
	file.set_value("testing", "all_open", false)
	file.save(path)


## For whoever tests the game: every room is open.
static func all_open() -> bool:
	var file := ConfigFile.new()
	file.load(path)
	return file.get_value("testing", "all_open", false)


static func set_all_open(value: bool) -> void:
	var file := ConfigFile.new()
	file.load(path)
	file.set_value("testing", "all_open", value)
	file.save(path)
