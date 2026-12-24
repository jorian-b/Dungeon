extends Node3D
## Turns input into actions and moves from room to room.

const UNDO_TAPS_TIME := 400
## Frames per second while nothing happens, to spare the battery. Only breathing, torches and
## dust move then. 0 is as many as the screen can show.
const IDLE_FPS := 30
## How long after the last touch or move the full speed stays on, in ms. Covers the smoke, sparks
## and falling pieces that go on after a move.
const LIVELY_TIME := 1200
const ROOM_COUNT := 24
const CHOSEN := preload("res://scenes/chosen_button.tres")
const TAP_RADIUS := 110.0
const ICONS := {
	HeroAction.Kind.SHADOW_STEP: preload("res://src/art/icons/shadow_step.svg"),
	HeroAction.Kind.DISTRACT: preload("res://src/art/icons/distract.svg"),
}
const KEYS := {
	KEY_UP: Vector2i.UP, KEY_RIGHT: Vector2i.RIGHT, KEY_DOWN: Vector2i.DOWN,
	KEY_LEFT: Vector2i.LEFT, KEY_SPACE: Rules.WAIT,
}

var session: RoomSession
## Which way the hero looked before each move, for undo.
var _facings: Array[Vector2i] = []
## One for each floor, in the settings. They open the map of that floor.
var floor_buttons: Array[Button] = []
## The screen to choose a room, floor by floor.
var floor_map := FloorMap.new()
## Whether choosing a character leaves you in the room you are in.
var _keep_room := false
## The room you had just won when the characters appeared. 0 if they appeared for another reason.
var _finished := 0
var _fewest_turns := "?"
## The abilities that still have to be explained before the room starts.
var _cards: Array[String] = []
var _room_number := 1
## The chosen character, from Heroes.
var _hero_id := "novice"
var _pressing := false
var _press_start: Vector2
## Until this moment (in ms) a tap still means undo, for whoever keeps tapping the big undo button.
var _undo_taps_until := 0
## Until this moment (in ms) the game runs at full speed.
var _lively_until := 0
## The ability waiting for a target. MOVE means none.
var _aiming := HeroAction.Kind.MOVE
## What you did while a move was still being shown. It plays right after that move.
var _next: HeroAction
## Goes up when something new is shown, so a move that waits for its animation knows it is outdated.
var _shown := 0
## Teaches what is new in this room. Null in a room that has nothing new.
var _tutorial: Tutorial

@onready var view: RoomView = $RoomView
@onready var undo_button: Button = %Undo
@onready var settings_button: Button = %Settings
@onready var menu: Control = %Menu
@onready var retry_button: Button = %Retry
@onready var hero_button: Button = %Hero
## Covers the game after you are caught, with undo and reset in the middle.
@onready var fallen: Control = %Fallen
@onready var big_undo_button: Button = %BigUndo
@onready var big_retry_button: Button = %BigRetry
@onready var play_again_button: Button = %PlayAgain
@onready var shadow_button: Button = %ShadowStep
@onready var distract_button: Button = %Distract
@onready var _abilities: Control = %Abilities
@onready var _title: Label = %Title
@onready var _message: Label = %Message
## For whoever makes the game: the turns used, and the fewest this character needs here.
@onready var turn_counter: Label = %TurnCounter
@onready var cues: TutorialCues = %Cues
## Shows the ability a room hands out, before that room starts.
@onready var learned: Control = %Learned
## Chooses the character, when the game starts and from the settings.
@onready var heroes: HeroPicker = %Heroes
@onready var _screen: MarginContainer = %Screen


func _ready() -> void:
	undo_button.pressed.connect(undo)
	settings_button.pressed.connect(menu.show)
	%CloseMenu.pressed.connect(menu.hide)
	retry_button.pressed.connect(retry)
	hero_button.pressed.connect(_switch_hero)
	heroes.picked.connect(choose_hero)
	heroes.asked.connect(_explain)
	big_undo_button.pressed.connect(undo)
	big_retry_button.pressed.connect(retry)
	fallen.gui_input.connect(_tap_outside)
	shadow_button.pressed.connect(toggle_aim.bind(HeroAction.Kind.SHADOW_STEP))
	distract_button.pressed.connect(toggle_aim.bind(HeroAction.Kind.DISTRACT))
	play_again_button.pressed.connect(func() -> void: load_room(Heroes.ALL[_hero_id].rooms[0]))
	%CloseLearned.pressed.connect(_next_card)
	cues.view = view
	cues.buttons = {
		HeroAction.Kind.SHADOW_STEP: shadow_button, HeroAction.Kind.DISTRACT: distract_button,
	}
	for button: Button in [shadow_button, distract_button]:
		_keep_icon_off_the_edge(button)
	_add_floor_buttons()
	floor_map.theme = menu.theme
	menu.add_sibling(floor_map)
	floor_map.picked.connect(load_room)
	turn_counter.visible = OS.is_debug_build()
	get_viewport().size_changed.connect(_avoid_cutout)
	_avoid_cutout()
	load_room(1)
	# Rooms 1 to 6 are the tutorial. The characters come after it.
	hero_button.visible = Progress.is_tutorial_done()
	if hero_button.visible:
		_open_heroes()


func _process(_delta: float) -> void:
	if view.busy or view.is_rewinding() or view.is_entering() or _pressing:
		_stay_lively()
	# Computers are plugged in, and the tests want to run as fast as they can.
	if OS.has_feature("mobile"):
		Engine.max_fps = wanted_fps()


## Everything that is touched wakes the game up, also buttons.
func _input(_event: InputEvent) -> void:
	_stay_lively()


func _stay_lively() -> void:
	_lively_until = Time.get_ticks_msec() + LIVELY_TIME


func wanted_fps() -> int:
	return 0 if Time.get_ticks_msec() < _lively_until else IDLE_FPS


func _keep_icon_off_the_edge(button: Button) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var box := button.get_theme_stylebox(state).duplicate()
		box.content_margin_left = 22
		box.content_margin_right = 18
		button.add_theme_stylebox_override(state, box)


## The settings only choose the floor. Its rooms are on the map.
func _add_floor_buttons() -> void:
	var group := ButtonGroup.new()
	var grid := add_floor("Floor")
	for number in range(1, Floors.LAST_ROOMS.size() + 1):
		var button := Button.new()
		button.text = str(number)
		button.custom_minimum_size = Vector2(132, 104)
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.add_theme_stylebox_override("pressed", CHOSEN)
		button.add_theme_stylebox_override("hover_pressed", CHOSEN)
		button.button_group = group
		button.pressed.connect(_open_map.bind(number))
		grid.add_child(button)
		floor_buttons.append(button)


func _open_map(number: int) -> void:
	menu.hide()
	floor_map.open(number)
	_mark_room()


## Marks the room that is being played and its floor, in the settings and on the map.
func _mark_room() -> void:
	floor_map.mark(_room_number)
	for i in floor_buttons.size():
		floor_buttons[i].set_pressed_no_signal(_room_number > 0 and i == Floors.of(_room_number) - 1)


## A heading in the settings with an empty grid for buttons under it.
func add_floor(title: String) -> GridContainer:
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 42)
	%Rooms.add_child(heading)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	%Rooms.add_child(grid)
	return grid


func load_room(number: int) -> void:
	var path := "res://rooms/%02d.txt" % number
	var room := RoomParser.parse(FileAccess.get_file_as_string(path))
	if room == null:
		push_error("%s: %s" % [path, RoomParser.last_error])
		_show_message("Room %d is broken" % number)
		return
	_room_number = number
	Heroes.equip(room, _hero_id)
	_mark_room()
	_title.text = "Boss" if Floors.is_boss(number) else "Room %d" % number
	%Floor.text = "Floor %d" % Floors.of(number)
	_begin(room)


## Starts the room with everything around it: its lesson and the walk down the stairs.
func _begin(room: RoomState) -> void:
	start_room(room)
	# The lessons are for whoever moves one tile at a time, in the rooms made for them.
	var hero := Heroes.ALL[_hero_id]
	var lessons: bool = hero.traits.is_empty() and _room_number in hero.rooms
	if lessons and Tutorial.teaches(_room_number):
		_tutorial = Tutorial.new(_room_number)
		_show_cue()
	_cards.clear()
	if lessons and _room_number == hero.rooms[0]:
		_cards.append_array(hero.abilities)
	if Tutorial.BOSSES.has(_room_number):
		_cards.append(Tutorial.BOSSES[_room_number].name.to_snake_case())
	_next_card()
	view.enter(room)


func start_room(room: RoomState) -> void:
	# Stairs only where the floor ends or begins. Its other rooms are next to each other.
	view.stairs_down = Floors.is_boss(_room_number)
	view.stairs_in = Floors.is_first(_room_number)
	Heroes.enter(room, _hero_id)
	session = RoomSession.new(room)
	_fewest_turns = BestTurns.tell(room)
	_tutorial = null
	_facings.clear()
	shadow_button.visible = room.shadow_steps > 0
	distract_button.visible = room.distracts > 0
	_refresh()


func act(direction: Vector2i) -> void:
	await perform(HeroAction.move(direction))


func perform(action: HeroAction) -> void:
	if _turn_page():
		return
	if session != null and view.busy:
		_next = action
		if session.state.status == RoomState.Status.PLAYING:
			view.hurry()
		return
	if session == null:
		return
	if _tutorial != null and not _tutorial.allows(session.state, action):
		cues.nudge()
		return
	if not session.perform(action):
		return
	if _tutorial != null:
		_tutorial.saw(action)
	_set_aim(HeroAction.Kind.MOVE)
	_facings.append(view.hero_facing)
	_count_turns()
	_shown += 1
	var showing := _shown
	view.animate_to(session.state)
	if session.state.status == RoomState.Status.PLAYING:
		_update_abilities()
	while view.busy:
		await get_tree().process_frame
	if _shown != showing:
		return
	_update_abilities()
	var next := _next
	_next = null
	match session.state.status:
		RoomState.Status.PLAYING:
			if next != null:
				perform(next)
		RoomState.Status.DEAD:
			fallen.show()
		RoomState.Status.WON:
			undo_button.disabled = true
			retry_button.disabled = true
			# A room without a number has nothing after it.
			if Floors.next(_room_number) == 0:
				_show_message("All rooms done")
				play_again_button.show()
				return
			await get_tree().create_timer(0.6).timeout
			if _shown != showing:
				return
			if _room_number == Floors.LAST_ROOMS[0]:
				# The boss can be hard, so the characters don't have to wait for it.
				Progress.set_tutorial_done(true)
				hero_button.show()
			var next_hero := Heroes.next_after(_hero_id, _room_number)
			if next_hero != "":
				_open_heroes(next_hero)
				_finished = _room_number
			else:
				load_room(Floors.next(_room_number))


## Picks an ability to aim, or cancels it when it was already picked.
func toggle_aim(kind: HeroAction.Kind) -> void:
	if session == null or session.state.status != RoomState.Status.PLAYING:
		_set_aim(_aiming)
		return
	_next = null
	_set_aim(HeroAction.Kind.MOVE if _aiming == kind else kind)


func _set_aim(kind: HeroAction.Kind) -> void:
	_aiming = kind
	shadow_button.set_pressed_no_signal(kind == HeroAction.Kind.SHADOW_STEP)
	distract_button.set_pressed_no_signal(kind == HeroAction.Kind.DISTRACT)
	var targets: Dictionary[int, Vector2i] = {}
	if kind == HeroAction.Kind.SHADOW_STEP:
		targets = _targets()
	var state := session.state if session != null else RoomState.new()
	# Onto raised spikes, or off a plate into its gate.
	var deadly := {}
	for id in targets:
		if Rules.perform(state, HeroAction.shadow_step(id)).status == RoomState.Status.DEAD:
			deadly[targets[id]] = true
	view.show_targets(targets, deadly)
	_message.text = {
		HeroAction.Kind.MOVE: "",
		HeroAction.Kind.SHADOW_STEP: "Tap an enemy",
		HeroAction.Kind.DISTRACT: "Swipe a direction",
	}[kind]
	_show_cue()


## Goes on from a step of the tutorial that only waits for a tap. True if there was one: then
## whatever the player did counts as that tap and as nothing else.
func _turn_page() -> bool:
	if _tutorial == null or session == null or not _tutorial.cue(session.state, _aiming).confirm:
		return false
	# Not before it can be seen, so a quick second swipe does not skip it.
	if cues.shown > 0.6:
		_tutorial.acknowledge()
		_show_cue()
	return true


## Shows the step of the tutorial that the player is at.
func _show_cue() -> void:
	var cue := Tutorial.Cue.new()
	if _tutorial != null and session != null:
		cue = _tutorial.cue(session.state, _aiming)
	cues.show_cue(cue)


## What an ability on the character screen does.
func _explain(ability: String) -> void:
	_cards = [ability]
	_next_card()
	%LearnedHeading.text = "Ability"


## Explains the next ability of this character, or goes on to the room after the last one.
func _next_card() -> void:
	learned.visible = not _cards.is_empty()
	if learned.visible:
		%LearnedHeading.text = "New ability"
		var ability := Tutorial.about(_cards.pop_front())
		%LearnedIcon.visible = ability.has("kind")
		if ability.has("kind"):
			%LearnedIcon.texture = ICONS[ability.kind]
		else:
			%LearnedHeading.text = "Boss"
		%LearnedName.text = ability.name
		%LearnedText.text = ability.text


## The enemies a shadow step can reach, each with the tile you would land on.
func _targets() -> Dictionary[int, Vector2i]:
	var targets: Dictionary[int, Vector2i] = {}
	for enemy in session.state.enemies:
		var tile: Variant = Rules.shadow_step_target(session.state, enemy)
		if tile != null:
			targets[enemy.id] = tile
	return targets


func _update_abilities() -> void:
	var state := session.state
	_abilities.visible = state.status == RoomState.Status.PLAYING
	shadow_button.text = "Shadow step (%d)" % state.shadow_steps
	shadow_button.disabled = (state.shadow_steps < 1 or not Rules.is_in_stealth(state)
		or _targets().is_empty())
	distract_button.text = "Distract (%d)" % state.distracts
	distract_button.disabled = (state.distracts < 1 or state.enemies.is_empty()
		or not Rules.is_in_stealth(state))


func undo() -> void:
	if fallen.visible:
		_undo_taps_until = Time.get_ticks_msec() + UNDO_TAPS_TIME
	if session != null and session.undo():
		_refresh(true)


func retry() -> void:
	if session != null:
		session.restart()
		_facings.clear()
		_refresh()


## From the settings: someone else, in the same room.
func _switch_hero() -> void:
	_open_heroes()
	_keep_room = true


func _open_heroes(chosen := _hero_id) -> void:
	_keep_room = false
	_finished = 0
	menu.hide()
	heroes.open(chosen)


## Goes to the next room made for this character, or starts the same room again if you came from
## the settings. Goes on where you were if you are halfway and kept the same character.
func choose_hero(hero_id: String) -> void:
	var playing := session != null and session.state.status == RoomState.Status.PLAYING
	if playing and hero_id == _hero_id and session.state.turn > 0:
		return
	_hero_id = hero_id
	if not playing or not _keep_room:
		load_room(Heroes.first_room(hero_id, _finished))
		return
	session.restart()
	var room := session.state.copy()
	Heroes.equip(room, hero_id)
	_begin(room)


func _refresh(undone := false) -> void:
	_shown += 1
	_next = null
	menu.hide()
	floor_map.hide()
	fallen.hide()
	learned.hide()
	heroes.hide()
	play_again_button.hide()
	_show_message("")
	undo_button.disabled = false
	retry_button.disabled = false
	if undone:
		view.rewind(session.state, _facings.pop_back())
	else:
		view.show_room(session.state)
	_set_aim(HeroAction.Kind.MOVE)
	_update_abilities()
	_count_turns()


func _count_turns() -> void:
	turn_counter.text = "Turn %d / %s" % [session.turns(), _fewest_turns]


func _show_message(text: String) -> void:
	_message.text = text


## A tap next to the options takes back the last move. A swipe does not, because that is a move that came too late.
func _tap_outside(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_press_start = event.position
	elif not event.canceled and SwipeInput.classify(_press_start, event.position) == Vector2i.ZERO:
		undo()


func _unhandled_input(event: InputEvent) -> void:
	# On a phone, Godot also sends touches as mouse events, so this covers both.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
			_press_start = event.position
			_hover(event.position)
		elif _pressing:
			_pressing = false
			if not event.canceled:
				_release(event.position)
	elif event is InputEventMouseMotion:
		# A mouse hovers. A finger does too, for as long as it is down.
		_hover(event.position)
	elif event is InputEventKey and event.pressed and not event.echo and not menu.visible \
			and not floor_map.visible:
		if learned.visible:
			if event.keycode in [KEY_SPACE, KEY_ENTER]:
				_next_card()
		elif heroes.visible:
			if event.keycode in [KEY_SPACE, KEY_ENTER]:
				heroes.pick()
		elif fallen.visible and event.keycode == KEY_SPACE:
			undo()
		elif _turn_page():
			pass
		elif KEYS.has(event.keycode):
			_use_direction(KEYS[event.keycode])
		elif event.keycode == KEY_1 and not shadow_button.disabled:
			toggle_aim(HeroAction.Kind.SHADOW_STEP)
		elif event.keycode == KEY_2 and not distract_button.disabled:
			toggle_aim(HeroAction.Kind.DISTRACT)
		elif event.keycode == KEY_Z and not undo_button.disabled:
			undo()
		elif event.keycode == KEY_R and not retry_button.disabled:
			retry()


func _release(at: Vector2) -> void:
	if Time.get_ticks_msec() < _undo_taps_until and SwipeInput.classify(_press_start, at) == Vector2i.ZERO:
		_undo_taps_until = Time.get_ticks_msec() + UNDO_TAPS_TIME
		undo()
		return
	if _turn_page():
		return
	if _aiming == HeroAction.Kind.SHADOW_STEP:
		# Wherever the finger went down: it steps to the target it is lifted from.
		var target := _target_near(at)
		view.hover_target(-1)
		if target >= 0:
			perform(HeroAction.shadow_step(target))
		return
	var direction := SwipeInput.classify(_press_start, at)
	if direction != Vector2i.ZERO:
		_use_direction(direction)
	elif _aiming == HeroAction.Kind.MOVE:
		act(Rules.WAIT)


func _use_direction(direction: Vector2i) -> void:
	match _aiming:
		HeroAction.Kind.MOVE:
			act(direction)
		HeroAction.Kind.DISTRACT:
			if direction != Vector2i.ZERO:
				perform(HeroAction.distract(direction))


func _hover(at: Vector2) -> void:
	if _aiming == HeroAction.Kind.SHADOW_STEP and not view.busy:
		view.hover_target(_target_near(at))


## The enemy a shadow step can reach that is nearest to this point on the screen, or -1.
func _target_near(at: Vector2) -> int:
	var nearest := -1
	var distance := TAP_RADIUS
	for id in _targets():
		var away := at.distance_to(view.enemy_screen_position(id))
		if away < distance:
			distance = away
			nearest = id
	return nearest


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
	for screen: MarginContainer in [_screen, %HeroScreen, floor_map.screen]:
		screen.add_theme_constant_override("margin_top", int(top) + 50)
		screen.add_theme_constant_override("margin_bottom", int(bottom) + 60)
