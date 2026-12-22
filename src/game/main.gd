extends Node3D
## Turns input into actions and moves from room to room.

const ROOM_COUNT := 6
const TAP_RADIUS := 110.0
const KEYS := {
	KEY_UP: Vector2i.UP, KEY_RIGHT: Vector2i.RIGHT, KEY_DOWN: Vector2i.DOWN,
	KEY_LEFT: Vector2i.LEFT, KEY_SPACE: Rules.WAIT,
}

var session: RoomSession
var _room_number := 1
var _pressing := false
var _press_start: Vector2

@onready var view: RoomView = $RoomView
@onready var undo_button: Button = %Undo
@onready var retry_button: Button = %Retry
@onready var big_retry_button: Button = %BigRetry
@onready var play_again_button: Button = %PlayAgain
@onready var _title: Label = %Title
@onready var _message: Label = %Message
@onready var _screen: MarginContainer = %Screen


func _ready() -> void:
	undo_button.pressed.connect(undo)
	retry_button.pressed.connect(retry)
	big_retry_button.pressed.connect(retry)
	play_again_button.pressed.connect(load_room.bind(1))
	get_viewport().size_changed.connect(_avoid_cutout)
	_avoid_cutout()
	load_room(1)


func load_room(number: int) -> void:
	var path := "res://rooms/%02d.txt" % number
	var room := RoomParser.parse(FileAccess.get_file_as_string(path))
	if room == null:
		push_error("%s: %s" % [path, RoomParser.last_error])
		_show_message("Room %d is broken" % number)
		return
	_room_number = number
	_title.text = "Room %d" % number
	start_room(room)


func start_room(room: RoomState) -> void:
	session = RoomSession.new(room)
	_refresh()


func act(action: Vector2i) -> void:
	if session == null or view.busy or not session.act(action):
		return
	var played := session
	view.animate_to(session.state)
	while view.busy:
		await get_tree().process_frame
	if session != played:
		return
	match session.state.status:
		RoomState.Status.DEAD:
			_show_message("Caught!", big_retry_button)
		RoomState.Status.WON:
			undo_button.disabled = true
			retry_button.disabled = true
			if _room_number == ROOM_COUNT:
				_show_message("All rooms done", play_again_button)
				return
			await get_tree().create_timer(0.6).timeout
			if session == played:
				load_room(_room_number + 1)


func undo() -> void:
	if session != null and not view.busy and session.undo():
		_refresh()


func retry() -> void:
	if session != null and not view.busy:
		session.restart()
		_refresh()


func _refresh() -> void:
	_show_message("")
	undo_button.disabled = false
	retry_button.disabled = false
	view.show_room(session.state)


func _show_message(text: String, button: Button = null) -> void:
	_message.text = text
	for option: Button in [big_retry_button, play_again_button]:
		option.visible = option == button


func _unhandled_input(event: InputEvent) -> void:
	# On a phone, Godot also sends touches as mouse events, so this covers both.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
			_press_start = event.position
		elif _pressing:
			_pressing = false
			if not event.canceled:
				_release(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if KEYS.has(event.keycode):
			act(KEYS[event.keycode])
		elif event.keycode == KEY_Z and not undo_button.disabled:
			undo()
		elif event.keycode == KEY_R and not retry_button.disabled:
			retry()


func _release(at: Vector2) -> void:
	var direction := SwipeInput.classify(_press_start, at)
	if direction != Vector2i.ZERO:
		act(direction)
	elif at.distance_to(view.hero_screen_position()) < TAP_RADIUS:
		act(Rules.WAIT)


## Keeps the buttons and title clear of camera cutouts and rounded corners.
func _avoid_cutout() -> void:
	var top := 0.0
	var bottom := 0.0
	if OS.has_feature("mobile"):
		var window := Vector2(DisplayServer.window_get_size())
		var safe := DisplayServer.get_display_safe_area()
		var scale_y := get_viewport().get_visible_rect().size.y / window.y
		top = safe.position.y * scale_y
		bottom = maxf(0.0, window.y - safe.end.y) * scale_y
	_screen.add_theme_constant_override("margin_top", int(top) + 50)
	_screen.add_theme_constant_override("margin_bottom", int(bottom) + 60)
