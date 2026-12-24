extends SceneTree
## Plays the game with the rooms from make_rooms.gd added to the list behind the settings button.
## godot --path . -s tools/play_room.gd
## Add a file after "--" to start there, such as build/rooms/16-1.txt.

const FOLDER := "res://build/rooms"

var _game: Node
var _buttons: Dictionary[String, Button] = {}


func _initialize() -> void:
	_game = load("res://scenes/main.tscn").instantiate()
	root.add_child(_game)
	await process_frame
	var first: Button = _game.room_buttons[0]
	var grid: GridContainer = _game.add_floor("Test rooms")
	for file in DirAccess.get_files_at(FOLDER):
		if file.ends_with(".txt"):
			var button: Button = first.duplicate(0)
			button.text = file.get_basename()
			button.button_group = first.button_group
			button.set_pressed_no_signal(false)
			button.pressed.connect(play.bind(FOLDER.path_join(file)))
			grid.add_child(button)
			_buttons[FOLDER.path_join(file)] = button
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty():
		play("res://" + arguments[0])


func play(path: String) -> void:
	var room := RoomParser.parse(FileAccess.get_file_as_string(path))
	if room == null:
		print("%s: %s" % [path, RoomParser.last_error])
		return
	# Not a numbered room, so winning does not go on to the next.
	_game._room_number = 0
	# With the character it was made for.
	_game._hero_id = room.hero_id
	_game.start_room(room)
	_game.get_node("%Floor").text = "Test room"
	_game._title.text = "Room " + path.get_file().get_basename()
	for button: Button in _game.room_buttons + _game.boss_buttons.values():
		button.set_pressed_no_signal(false)
	for other in _buttons:
		_buttons[other].set_pressed_no_signal(other == path)
