extends SceneTree
## Plays one room file, such as one from make_rooms.gd.
## godot --path . -s tools/play_room.gd -- build/rooms/16-1.txt


func _initialize() -> void:
	var path := "res://" + OS.get_cmdline_user_args()[0]
	var room := RoomParser.parse(FileAccess.get_file_as_string(path))
	if room == null:
		print("%s: %s" % [path, RoomParser.last_error])
		quit(1)
		return
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	# As if it is the last room, so winning does not go on to a numbered one.
	game._room_number = game.ROOM_COUNT
	game.start_room(room)
	game.find_child("Title", true, false).text = path.get_file().get_basename()
