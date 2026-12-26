class_name BuiltRooms
extends RefCounted
## The rooms a player made in the builder, kept on the device. A room is a name and the same text
## as the files in rooms/.

const NAME_LENGTH := 24
## Empty, with the way in at the bottom and the way out at the top.
const NEW_ROOM := "....E\n.....\n.....\n.....\n.....\n.....\n..S..\n"
const _NOTES := "builder"

## The tests use another file, to leave the rooms of whoever plays alone.
static var path := "user://built_rooms.cfg"


## Every room as {id, name, text}, oldest first. A room the game can no longer read is left out.
static func all() -> Array[Dictionary]:
	var file := _load()
	var ids: Array[int] = []
	for section in file.get_sections():
		if section != _NOTES and RoomParser.parse(str(file.get_value(section, "text", ""))) != null:
			ids.append(section.to_int())
	ids.sort()
	var rooms: Array[Dictionary] = []
	for id in ids:
		rooms.append({"id": id, "name": str(file.get_value(str(id), "name", "")),
			"text": str(file.get_value(str(id), "text", ""))})
	return rooms


## Keeps a new room and returns its id. An id is never used twice.
static func add(text := NEW_ROOM) -> int:
	var names := all().map(func(room: Dictionary) -> String: return room.name)
	var number := 1
	while "My room %d" % number in names:
		number += 1
	var file := _load()
	var id: int = file.get_value(_NOTES, "next", 1)
	file.set_value(_NOTES, "next", id + 1)
	file.set_value(str(id), "name", "My room %d" % number)
	file.set_value(str(id), "text", text)
	_store(file)
	return id


static func save(id: int, text: String) -> void:
	_change(id, "text", text)


## An empty name changes nothing. A long one is cut.
static func rename(id: int, name: String) -> void:
	var clean := name.strip_edges().left(NAME_LENGTH).strip_edges()
	if clean != "":
		_change(id, "name", clean)


static func remove(id: int) -> void:
	var file := _load()
	if file.has_section(str(id)):
		file.erase_section(str(id))
		_store(file)


## The room that was open last, or -1 if there is none or it is gone.
static func last() -> int:
	var id: int = _load().get_value(_NOTES, "last", -1)
	return id if all().any(func(room: Dictionary) -> bool: return room.id == id) else -1


static func set_last(id: int) -> void:
	var file := _load()
	file.set_value(_NOTES, "last", id)
	_store(file)


static func _change(id: int, what: String, value: String) -> void:
	var file := _load()
	if file.has_section(str(id)):
		file.set_value(str(id), what, value)
		_store(file)


## Empty if there is no file yet. A file that can't be read is set aside under another name, so
## the rooms in it are not written over.
static func _load() -> ConfigFile:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		file.clear()
		if FileAccess.file_exists(path):
			DirAccess.rename_absolute(ProjectSettings.globalize_path(path),
				ProjectSettings.globalize_path(path + ".broken"))
	return file


## Written next to the file first, so a game that is closed halfway leaves the old file whole.
static func _store(file: ConfigFile) -> void:
	var spare := path + ".tmp"
	if file.save(spare) != OK or DirAccess.rename_absolute(
			ProjectSettings.globalize_path(spare), ProjectSettings.globalize_path(path)) != OK:
		file.save(path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(spare))
