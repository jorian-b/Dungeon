extends RefCounted
## The rooms a player made, kept on the device.


func _fresh() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BuiltRooms.path))


func test_adding(t) -> void:
	_fresh()
	t.check(BuiltRooms.all().is_empty() and BuiltRooms.last() == -1, "nothing yet")
	var first := BuiltRooms.add()
	var second := BuiltRooms.add("S.E\n")
	var all := BuiltRooms.all()
	t.check(all.size() == 2 and all[0].id == first and all[1].id == second, "oldest first")
	t.check(all[0].name == "My room 1" and all[1].name == "My room 2", "named in turn")
	t.check(all[0].text == BuiltRooms.NEW_ROOM and all[1].text == "S.E\n", "with their text")
	t.check(RoomParser.parse(BuiltRooms.NEW_ROOM).size == Vector2i(5, 7), "a new room is 5 by 7")


func test_changing(t) -> void:
	_fresh()
	var id := BuiltRooms.add()
	BuiltRooms.save(id, "S#E\n")
	t.check(BuiltRooms.all()[0].text == "S#E\n", "saved")
	BuiltRooms.rename(id, "  ")
	t.check(BuiltRooms.all()[0].name == "My room 1", "an empty name changes nothing")
	BuiltRooms.rename(id, " " + "ab".repeat(20))
	t.check(BuiltRooms.all()[0].name == "ab".repeat(12), "a long name is cut")
	BuiltRooms.save(999, "S.E\n")
	t.check(BuiltRooms.all().size() == 1, "a room that is gone is not saved back")


func test_removing(t) -> void:
	_fresh()
	var first := BuiltRooms.add()
	var second := BuiltRooms.add()
	BuiltRooms.set_last(first)
	t.check(BuiltRooms.last() == first, "the room that was open")
	BuiltRooms.remove(first)
	t.check(BuiltRooms.last() == -1, "is gone with the room")
	t.check(BuiltRooms.all().size() == 1 and BuiltRooms.all()[0].id == second, "the other stays")
	var third := BuiltRooms.add()
	t.check(third != first and third != second, "an id is never used twice")
	t.check(BuiltRooms.all()[1].name == "My room 1", "the free name is used again")


func test_broken_room(t) -> void:
	_fresh()
	var id := BuiltRooms.add()
	BuiltRooms.add()
	BuiltRooms.save(id, "S")
	BuiltRooms.set_last(id)
	t.check(BuiltRooms.all().size() == 1, "a room the game can't read is left out")
	t.check(BuiltRooms.last() == -1, "and is not opened")


func test_damaged_file(t) -> void:
	_fresh()
	var kept := ProjectSettings.globalize_path(BuiltRooms.path + ".broken")
	DirAccess.remove_absolute(kept)
	var id := BuiltRooms.add()
	BuiltRooms.rename(id, "Cellar")
	var whole := FileAccess.get_file_as_string(BuiltRooms.path)
	var damaged := whole.left(whole.length() - 6)
	var file := FileAccess.open(BuiltRooms.path, FileAccess.WRITE)
	file.store_string(damaged)
	file.close()
	t.check(BuiltRooms.all().is_empty(), "a file that broke off halfway holds no rooms")
	BuiltRooms.add()
	t.check(BuiltRooms.all().size() == 1, "you can go on building")
	t.check(FileAccess.get_file_as_string(BuiltRooms.path + ".broken") == damaged, "and what was there is set aside, not thrown away")
	t.check(not FileAccess.file_exists(BuiltRooms.path + ".tmp"), "nothing is left lying around")
	DirAccess.remove_absolute(kept)
