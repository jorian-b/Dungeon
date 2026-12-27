extends SceneTree
## Plays a room that make_rooms.gd found, in the game itself.
## godot --path . -s tools/play_room.gd -- build/rooms/16-1.txt
## Without a file it lists the rooms there are.

const FOLDER := "res://build/rooms"


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.is_empty():
		print("Add one of these after \"--\":")
		for file in DirAccess.get_files_at(FOLDER):
			if file.ends_with(".txt"):
				print("build/rooms/", file)
		quit()
		return
	var room := RoomParser.parse(FileAccess.get_file_as_string("res://" + arguments[0]))
	if room == null:
		print("%s: %s" % [arguments[0], RoomParser.last_error])
		quit(1)
		return
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	# Not a numbered room, so winning does not go on to the next.
	game._room_number = 0
	# With the character it was made for.
	game._hero_id = room.hero_id
	game.start_room(room)
	game.get_node("%Floor").text = "Test room"
	game._title.text = "Room " + arguments[0].get_file().get_basename()
