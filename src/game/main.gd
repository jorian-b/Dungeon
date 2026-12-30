extends Node3D
## Turns input into actions and moves from room to room.

const UNDO_TAPS_TIME := 400
## Frames per second while nothing happens, to spare the battery. Only breathing, torches and
## dust move then. 0 is as many as the screen can show.
const IDLE_FPS := 30
## How long after the last touch or move the full speed stays on, in ms. Covers the smoke, sparks
## and falling pieces that go on after a move.
const LIVELY_TIME := 1200
const TAP_RADIUS := 110.0
## How long after a hit on the Bell Ringer the abilities start coming back: when the dagger lands.
const ICONS := {
	HeroAction.Kind.SHADOW_STEP: preload("res://src/art/icons/shadow_step.svg"),
	HeroAction.Kind.DISTRACT: preload("res://src/art/icons/distract.svg"),
	HeroAction.Kind.NOISE: preload("res://src/art/icons/noise.svg"),
}
const KEYS := {
	KEY_UP: Vector2i.UP, KEY_RIGHT: Vector2i.RIGHT, KEY_DOWN: Vector2i.DOWN,
	KEY_LEFT: Vector2i.LEFT, KEY_SPACE: Rules.WAIT,
}

var session: RoomSession
## Which way the hero looked before each move, for undo.
var _facings: Array[Vector2i] = []
## The screen to choose a room, floor by floor.
var floor_map := FloorMap.new()
var boss_intro := BossIntro.new()
## The stars of this room, above the menu.
var menu_stars := StarBanner.new()
## What comes up at the top of the screen when you tap a skull in the menu, or when you are out: how
## to get it.
var tip := MarginContainer.new()
var _tip_text := Label.new()
var _tip_fade: Tween
var _under_ribbon := Control.new()
## The hint of this room, in the menu and on the screen you get when you are caught.
var hint_button := Button.new()
var fallen_hint := Button.new()
## Between the title and the turns: the goals of this room that you still miss.
var goals_row := HBoxContainer.new()
## In the menu: turns the sound on and off.
var sound_button := Button.new()
var sounds := Sounds.new()
## Whether you did something since the last failed try, so that going back to the start is another one.
var _trying := false
var licences := Licences.new()
## Only for testing: how many frames per second, tiny at the bottom right of every screen.
var fps_screen := MarginContainer.new()
var fps_counter := Label.new()
## What you see when you are out: the turns, and the stars it gave.
var result := ColorRect.new()
var result_stars := StarBanner.new()
var _result_turns := Label.new()
var again_button := Button.new()
var continue_button := Button.new()
var _go_on := false
## The stars from before this room. Kept over a reset, so the map still shows what opened.
var _stars_before: Dictionary[int, int] = {}
## The screen to make rooms of your own.
var builder := Builder.new()
var _fewest_turns := "?"
var _room_number := 1
## The chosen character, from Heroes.
var _hero_id := "rogue"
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
## What back does on the start screen. The tests put something else here.
var leave_game := func() -> void: get_tree().quit()
## The button of each ability.
var _buttons: Dictionary[HeroAction.Kind, AbilityButton] = {}

@onready var view: RoomView = $RoomView
@onready var undo_button: Button = %Undo
@onready var settings_button: Button = %Settings
@onready var menu: Control = %Menu
@onready var retry_button: Button = %Retry
@onready var hero_button: Button = %Hero
@onready var map_button: Button = %ToMap
## Only in a room from the builder that is tried out: back to building it.
@onready var edit_option: Button = %ToEdit
## Covers the game after you are caught, with undo and reset in the middle.
@onready var fallen: Control = %Fallen
@onready var big_undo_button: Button = %BigUndo
@onready var big_retry_button: Button = %BigRetry
@onready var play_again_button: Button = %PlayAgain
@onready var shadow_button: AbilityButton = %ShadowStep
@onready var distract_button: AbilityButton = %Distract
@onready var noise_button: AbilityButton = %Noise
@onready var _abilities: Control = %Abilities
@onready var _title: Label = %Title
@onready var _message: Label = %Message
## The turns used so far.
@onready var turn_counter: Label = %TurnCounter
@onready var cues: TutorialCues = %Cues
## Tells what an ability does.
@onready var learned: Control = %Learned
## The start menu, where you choose a character.
@onready var heroes: HeroPicker = %Heroes
@onready var _screen: MarginContainer = %Screen


func _ready() -> void:
	undo_button.pressed.connect(undo)
	settings_button.pressed.connect(menu.show)
	%CloseMenu.pressed.connect(menu.hide)
	for box: Control in [menu, learned]:
		TouchGuard.on(box)
	retry_button.pressed.connect(retry)
	hero_button.pressed.connect(_open_heroes)
	heroes.picked.connect(choose_hero)
	heroes.asked.connect(_explain)
	heroes.wiped.connect(_start_over)
	licences.theme = menu.theme
	heroes.add_sibling(licences)
	heroes.licences_button.pressed.connect(licences.open)
	big_undo_button.pressed.connect(undo)
	big_retry_button.pressed.connect(retry)
	fallen.gui_input.connect(_tap_outside.bind(undo))
	menu.gui_input.connect(_tap_outside.bind(menu.hide))
	play_again_button.pressed.connect(func() -> void:
		if _is_one_off():
			retry()
		else:
			load_room(1))
	%CloseLearned.pressed.connect(learned.hide)
	learned.gui_input.connect(_tap_outside.bind(learned.hide))
	_buttons = {
		HeroAction.Kind.SHADOW_STEP: shadow_button, HeroAction.Kind.DISTRACT: distract_button,
		HeroAction.Kind.NOISE: noise_button,
	}
	for kind in _buttons:
		_buttons[kind].pressed.connect(toggle_aim.bind(kind))
		# By the name it has in the room files, such as "shadow_step".
		_buttons[kind].held.connect(_explain.bind((HeroAction.Kind.find_key(kind) as String).to_lower()))
	cues.view = view
	cues.buttons = _buttons
	map_button.pressed.connect(func() -> void: _open_map(Floors.of(_room_number)))
	boss_intro.theme = menu.theme
	_screen.add_sibling(boss_intro)
	view.introduced.connect(boss_intro.stop)
	# Its skulls come with the boss: they pop up when it has landed, or are there when the show
	# is cut short.
	view.boss_shown.connect(%BossIcon.pop_in)
	view.introduced.connect(func() -> void:
		if %BossIcon.is_held():
			%BossIcon.release())
	# The dark bar of the show lies over the top of the screen: the skulls are drawn over it
	# until it is gone, and not over a dialog after that.
	boss_intro.visibility_changed.connect(func() -> void:
		%BossIcon.z_index = boss_intro.z_index - _screen.z_index + 1 if boss_intro.visible else 0)
	floor_map.theme = menu.theme
	menu.add_sibling(floor_map)
	floor_map.picked.connect(load_room)
	floor_map.closed.connect(_stay_in_room)
	floor_map.quit_button.pressed.connect(_open_heroes)
	menu_stars.taps_on = Control.new()
	menu_stars.taps_on.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(menu_stars.taps_on)
	menu_stars.asked.connect(_show_tip)
	_make_tip()
	# Just missing a skull does not close the menu.
	menu_stars.mouse_filter = Control.MOUSE_FILTER_STOP
	%Column.add_child(menu_stars)
	%Column.move_child(menu_stars, 0)
	# The menu hangs from the ribbon, so its first button starts lower.
	_under_ribbon.custom_minimum_size.y = StarBanner.BELOW - 60
	_under_ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%CloseMenu.get_parent().add_child(_under_ribbon)
	%CloseMenu.get_parent().move_child(_under_ribbon, 0)
	menu.visibility_changed.connect(_show_menu_stars)
	_make_goals_row()
	_make_sound_button()
	_make_hint_buttons()
	_make_result()
	builder.theme = menu.theme
	builder.view = view
	floor_map.add_sibling(builder)
	heroes.build.connect(_open_builder)
	builder.closed.connect(_open_heroes)
	builder.test_asked.connect(play_built)
	builder.edit_button.pressed.connect(_leave_test)
	edit_option.pressed.connect(_leave_test)
	_make_fps_counter()
	# Every screen lies wholly over the ones before it, also over a ribbon, which has two layers of its own.
	var screens := menu.get_parent().get_children()
	for i in screens.size():
		if screens[i] is CanvasItem:
			screens[i].z_index = i * 3
	for cover: CanvasItem in [heroes, floor_map, builder.picker]:
		cover.visibility_changed.connect(_rest_room)
	get_viewport().size_changed.connect(_avoid_cutout)
	_avoid_cutout()
	_open_heroes()


func _process(_delta: float) -> void:
	if view.busy or view.is_rewinding() or view.is_entering() or _pressing or floor_map.is_rolling() \
			or result.visible and result_stars.is_processing():
		_stay_lively()
	# Computers are plugged in, and the tests want to run as fast as they can.
	if OS.has_feature("mobile"):
		Engine.max_fps = wanted_fps()


## Everything that is touched wakes the game up, also buttons.
func _input(event: InputEvent) -> void:
	_stay_lively()
	if result.visible and event is InputEventKey and event.pressed:
		_go_on = true
		get_viewport().set_input_as_handled()


## Nobody sees the room behind a screen that covers all of it, so it need not be drawn. That spares the battery.
func _rest_room() -> void:
	if is_inside_tree():
		get_viewport().disable_3d = [heroes, floor_map, builder.picker].any(func(cover: CanvasItem) -> bool: return cover.is_visible_in_tree())


func _stay_lively() -> void:
	_lively_until = Time.get_ticks_msec() + LIVELY_TIME


func wanted_fps() -> int:
	return 0 if Time.get_ticks_msec() < _lively_until else IDLE_FPS


func _open_map(number: int) -> void:
	menu.hide()
	floor_map.close_button.show()
	_show_progress()
	floor_map.open(number)
	floor_map.mark(_room_number)


## The stars on the map, and the rooms they open.
func _show_progress() -> void:
	floor_map.show_stars(Progress.stars(_hero_id), Progress.all_open())


## The map after a room, where what it opened lights up. `before` are the stars from before it.
func _open_map_after(before: Dictionary[int, int]) -> void:
	var stars := Progress.stars(_hero_id)
	var here := Floors.of(_room_number)
	var next := Floors.onward(_room_number, stars)
	var fresh: Array[int] = []
	for room in Floors.of_hero(_hero_id):
		if room == _room_number:
			continue
		if (Floors.of(room) == here or room == next) and Floors.is_open(room, stars) and not Floors.is_open(room, before):
			fresh.append(room)
	# After a room you had finished before, you go on where you had got to.
	if before.has(_room_number) or stars.has(next):
		next = Floors.reached(stars)
	# When the boss is still shut, a side room is the way on. With none left you need more stars from rooms you
	# finished, and which ones is up to you.
	if next != 0 and not Progress.all_open() and not Floors.is_open(next, stars):
		next = 0
		for room: int in Floors.rooms(here):
			if Floors.SIDE.has(room) and Floors.is_open(room, stars) and not stars.has(room):
				next = room
				break
	# Closing the game here goes on in the next room.
	if next != 0 and (Progress.all_open() or Floors.is_open(next, stars)):
		Progress.set_room(_hero_id, next)
	_open_map(here)
	# There is no room to go back to.
	floor_map.close_button.hide()
	# Only point at what this run opened, or at the way on after a room you finished for the first time. The map
	# never leaves the floor for a room that was open already.
	if not next in fresh and (before.has(_room_number) or Floors.of(next) != here):
		next = 0 if fresh.is_empty() else fresh[0]
	if next != 0:
		# The room that is over is no longer the one you are in.
		floor_map.mark(0)
	floor_map.reveal(_room_number, fresh, next)


## Closing the map when the last room is done: that room starts again.
func _stay_in_room() -> void:
	if session != null and session.state.status == RoomState.Status.WON:
		load_room(_room_number)


func _make_fps_counter() -> void:
	fps_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	fps_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_screen.theme = menu.theme
	fps_screen.add_theme_constant_override("margin_right", 24)
	fps_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_counter.size_flags_horizontal = Control.SIZE_SHRINK_END
	fps_counter.size_flags_vertical = Control.SIZE_SHRINK_END
	fps_counter.add_theme_font_size_override("font_size", 20)
	fps_counter.modulate.a = 0.6
	fps_screen.add_child(fps_counter)
	fps_screen.visible = OS.is_debug_build()
	menu.get_parent().add_child(fps_screen)
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	timer.timeout.connect(func() -> void: fps_counter.text = "%d FPS" % Engine.get_frames_per_second())
	add_child(timer)


func _make_tip() -> void:
	tip.set_anchors_preset(Control.PRESET_FULL_RECT)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_tip_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_tip_text.theme_type_variation = &"Prose"
	_tip_text.custom_minimum_size.x = 780
	_tip_text.add_theme_font_size_override("font_size", 44)
	panel.add_child(_tip_text)
	tip.add_child(panel)
	tip.hide()
	menu.add_child(tip)


## How to get a skull, for a few seconds.
func _show_tip(how: String) -> void:
	# Over the screen whose skull was tapped.
	var over: Control = result if result.visible else menu if menu.visible else _screen
	if tip.get_parent() != over:
		tip.reparent(over, false)
	_tip_text.text = how
	tip.show()
	tip.modulate.a = 0.0
	if _tip_fade != null:
		_tip_fade.kill()
	_tip_fade = create_tween()
	_tip_fade.tween_property(tip, "modulate:a", 1.0, 0.12)
	_tip_fade.tween_property(tip, "modulate:a", 0.0, 0.4).set_delay(3.5)
	_tip_fade.tween_callback(tip.hide)


func _show_menu_stars() -> void:
	tip.hide()
	menu_stars.visible = _has_stars()
	_under_ribbon.visible = _has_stars()
	map_button.visible = _has_stars()
	edit_option.visible = builder.is_testing()
	if menu.visible and _has_stars():
		var got: int = Progress.stars(_hero_id).get(_room_number, 0)
		# In how few turns it can be done is for whoever got out before.
		menu_stars.fill(Stars.of(_room_number, _fewest_turns if got > 0 else Stars.UNKNOWN), got)


func _make_goals_row() -> void:
	goals_row.alignment = BoxContainer.ALIGNMENT_CENTER
	goals_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goals_row.add_theme_constant_override("separation", 36)
	turn_counter.add_sibling(goals_row)
	turn_counter.get_parent().move_child(goals_row, turn_counter.get_index())
	# A higher title does not stretch the buttons next to it.
	for button: Button in [undo_button, settings_button]:
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


## A small skull and a name for each goal that you still miss here. A tap tells how to get it.
func _show_goals() -> void:
	for old in goals_row.get_children():
		goals_row.remove_child(old)
		old.queue_free()
	if _has_stars():
		var got: int = Progress.stars(_hero_id).get(_room_number, 0)
		var missing := Stars.of(_room_number, _fewest_turns).filter(func(star: Array) -> bool:
			return star[0] != Stars.FINISH and not got & star[0])
		# In how few turns it can be done is for whoever got out before, as in the menu. Next to two goals it is too much.
		if got == 0 or _fewest_turns == Stars.UNKNOWN or missing.size() > 2:
			missing = missing.filter(func(star: Array) -> bool: return star[0] != Stars.SHORTEST)
		for star: Array in missing:
			var goal := Buttons.unseen()
			goal.text = star[1]
			Buttons.picture(goal, StarBanner.PICTURE, 40)
			goal.expand_icon = false
			goal.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			goal.custom_minimum_size.y = 64
			goal.add_theme_font_size_override("font_size", 38)
			for look: String in ["normal", "hover", "pressed", "hover_pressed"]:
				var color := turn_counter.get_theme_color("font_color")
				goal.add_theme_color_override("font_color" if look == "normal" else "font_%s_color" % look, color)
				goal.add_theme_color_override("icon_%s_color" % look, color)
			goal.pressed.connect(_show_tip.bind(star[2]))
			goals_row.add_child(goal)
	goals_row.visible = goals_row.get_child_count() > 0


func _make_sound_button() -> void:
	add_child(sounds)
	result_stars.falling.connect(sounds.skull)
	Buttons.plain(sound_button, "", retry_button.custom_minimum_size)
	retry_button.add_sibling(sound_button)
	sound_button.pressed.connect(func() -> void:
		Progress.set_sound(not sounds.on)
		_update_sound())
	_update_sound()


func _update_sound() -> void:
	sounds.on = Progress.sound()
	sound_button.text = "Sound: on" if sounds.on else "Sound: off"


func _make_hint_buttons() -> void:
	Buttons.plain(hint_button, "Hint", retry_button.custom_minimum_size)
	retry_button.add_sibling(hint_button)
	Buttons.plain(fallen_hint, "Hint", big_undo_button.custom_minimum_size)
	big_undo_button.get_parent().add_sibling(fallen_hint)
	for button: Button in [hint_button, fallen_hint]:
		button.pressed.connect(_show_hint)
	for screen: Control in [menu, fallen]:
		screen.visibility_changed.connect(_update_hint_buttons)


## The menu also tells how many failed tries it still takes. When you are caught, only a hint you can read shows up.
func _update_hint_buttons() -> void:
	var star := _hinted_star()
	var has_hint := star != 0
	var left := Hints.left(_hero_id, _room_number, star)
	hint_button.visible = has_hint
	hint_button.disabled = left > 0
	hint_button.text = "Hint" if left == 0 else "Hint after 1 more try" if left == 1 else "Hint after %d more tries" % left
	# The longer text has to fit in the same button.
	if left == 0:
		hint_button.remove_theme_font_size_override("font_size")
	else:
		hint_button.add_theme_font_size_override("font_size", 36)
	fallen_hint.visible = has_hint and left == 0


## The star that the hint is for: the next one you lack here. 0 if there is no hint.
func _hinted_star() -> int:
	return Hints.star(_room_number, Progress.stars(_hero_id).get(_room_number, 0)) if _has_stars() else 0


func _show_hint() -> void:
	var star := _hinted_star()
	%LearnedHeading.text = "Hint"
	%LearnedIcon.hide()
	# Getting out goes without saying.
	%LearnedName.visible = star != Stars.FINISH
	for one in Stars.of(_room_number, _fewest_turns):
		if one[0] == star:
			%LearnedName.text = one[1]
	var text := Hints.text(_room_number, star)
	# Whoever got out before it opened never saw the hint for that.
	if star == Stars.SHORTEST and Hints.TEXT.has(_room_number) and text != Hints.TEXT[_room_number]:
		text += "\n\nGetting out: " + Hints.TEXT[_room_number]
	%LearnedText.text = text
	learned.show()


## You were caught, or went back to the start. Both after each other are one failed try.
func _fail() -> void:
	if _trying:
		Hints.fail(_hero_id, _room_number, _hinted_star())
	_trying = false


## Not in a room from the builder.
func _has_stars() -> bool:
	return _room_number in Floors.of_hero(_hero_id)


## A room by itself, without a number, such as tools/play_room.gd plays. One from the builder goes back there.
func _is_one_off() -> bool:
	return _room_number == 0 and not builder.is_testing()


func _make_result() -> void:
	result.color = Color(0.04, 0.04, 0.1, 0.6)
	result.theme = menu.theme
	# A tap next to the buttons goes on too.
	result.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_go_on = true)
	result.set_anchors_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	result.add_child(middle)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_turns.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_turns.add_theme_font_size_override("font_size", 72)
	column.add_child(_result_turns)
	column.add_child(result_stars)
	var gap := Control.new()
	gap.custom_minimum_size.y = StarBanner.BELOW + 40
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_theme_constant_override("separation", 40)
	column.add_child(buttons)
	for button: Button in [again_button, continue_button]:
		Buttons.plain(button, "Restart" if button == again_button else "Continue", Vector2(380, 140))
		buttons.add_child(button)
	again_button.pressed.connect(retry)
	continue_button.pressed.connect(func() -> void: _go_on = true)
	middle.add_child(column)
	# A tap on a skull tells how to get it, and does not go on.
	result_stars.taps_on = Control.new()
	result_stars.taps_on.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_child(result_stars.taps_on)
	result_stars.asked.connect(_show_tip)
	result.hide()
	_screen.add_sibling(result)


## Keeps the stars this run earned and shows them, until you go on or start the room again.
func _show_result() -> void:
	var had: int = Progress.stars(_hero_id).get(_room_number, 0)
	var got := Stars.earned(_room_number, session)
	# Getting out without the star that you still lack is a failed try at that one.
	var wanted := _hinted_star()
	if not got & wanted:
		Hints.fail(_hero_id, _room_number, wanted)
	Progress.add_stars(_hero_id, _room_number, got)
	var turns := session.turns()
	_result_turns.text = "1 turn" if turns == 1 else "%d turns" % turns
	result.show()
	result_stars.fill(Stars.of(_room_number, _fewest_turns), had | got, got & ~had)
	_go_on = false
	var showing := _shown
	while not _go_on and _shown == showing:
		await get_tree().process_frame
	tip.hide()
	result.hide()


## Shows the builder. Whatever was being played is over: the builder shows its own room.
func _open_builder() -> void:
	_stop_playing()
	view.engravings = []
	view.heat = 0.0
	builder.open()


## Plays a room from the builder, as the rogue would any room, but with nothing before or after it.
func play_built(room: RoomState, title: String) -> void:
	_room_number = 0
	view.gates_shown = false
	view.start = null
	# The look stays the builder's: the same cracks as while building, and no scenery to make anew.
	_screen.show()
	_title.text = title
	_title.visible = true
	%BossIcon.visible = false
	%Floor.text = "Your room"
	%TitleLine.vertical = true
	_begin(room)


## Back to the builder, from a room that is tried out.
func _leave_test() -> void:
	_stop_playing()
	builder.resume()


## Ends the room that is played and takes the buttons of the game away.
func _stop_playing() -> void:
	_shown += 1
	_next = null
	_tutorial = null
	session = null
	_aiming = HeroAction.Kind.MOVE
	cues.show_cue(Tutorial.Cue.new())
	_screen.hide()
	_close_screens()


## Everything that can lie over the game, but for the builder.
func _close_screens() -> void:
	for part: Control in [menu, floor_map, result, fallen, learned, heroes, play_again_button]:
		part.hide()


func load_room(number: int) -> void:
	view.gates_shown = false
	view.start = null
	view.look = null
	view.engravings = _engravings_of(number)
	view.heat = Floors.heat(number)
	var path := Floors.path_of(number)
	var room := RoomParser.parse(FileAccess.get_file_as_string(path))
	if room == null:
		push_error("%s: %s" % [path, RoomParser.last_error])
		_show_message("Room %d is broken" % number)
		return
	_room_number = number
	builder.hide()
	_screen.show()
	Heroes.equip(room, _hero_id)
	if number in Floors.of_hero(_hero_id):
		Progress.set_room(_hero_id, number)
	_title.text = "Room %d" % Floors.number_on_floor(number)
	_title.visible = not Floors.is_boss(number)
	%BossIcon.visible = Floors.is_boss(number)
	# A boss has its skulls for a title, under the floor.
	%Floor.text = ("Floor %d" if Floors.is_boss(number) else "F%d ·") % Floors.of(number)
	%TitleLine.vertical = false
	_begin(room)
	var next := Floors.onward(number, Progress.stars(_hero_id))
	if next != 0:
		view.prepare(RoomParser.parse(FileAccess.get_file_as_string(Floors.path_of(next))),
			Floors.is_boss(next), _starts_floor(next), _engravings_of(next), Floors.heat(next))


## Whether you come down into this room from another floor, or from outside.
static func _starts_floor(number: int) -> bool:
	return not Floors.is_boss(number) and Floors.number_on_floor(number) == 1


func _engravings_of(number: int) -> Array:
	return Tutorial.ENGRAVINGS.get(number, []) if number in Floors.of_hero(_hero_id) else []


## Starts the room with everything around it: its lesson and the walk down the stairs.
func _begin(room: RoomState) -> void:
	start_room(room)
	if _has_stars() and Tutorial.teaches(_room_number):
		_tutorial = Tutorial.new(_room_number)
		_show_cue()
	view.enter(room)
	if Floors.is_boss(_room_number):
		view.introduce(room)
		if view.is_introducing():
			boss_intro.play()
			%BossIcon.hold()


func start_room(room: RoomState) -> void:
	# Stairs only where the floor ends. Its other rooms are next to each other.
	view.stairs_down = Floors.is_boss(_room_number)
	# And you come down stairs only into the first room of a floor.
	view.stairs_in = _starts_floor(_room_number)
	Heroes.enter(room, _hero_id)
	session = RoomSession.new(room)
	_trying = false
	_stars_before = Progress.stars(_hero_id)
	_fewest_turns = BestTurns.tell(room)
	_tutorial = null
	_facings.clear()
	for kind in _buttons:
		_buttons[kind].visible = room.uses(kind) > 0
	# A skull for every hit the boss takes, in a room somebody built too.
	%BossIcon.start(_boss_hits())
	%BossIcon.visible = Floors.is_boss(_room_number) or _boss_hits() > 0
	_refresh()


func act(direction: Vector2i) -> void:
	await perform(HeroAction.move(direction))


func perform(action: HeroAction) -> void:
	# The first touch while a boss is shown only ends the show.
	if view.is_introducing():
		view.skip_intro()
		return
	if result.visible:
		_go_on = true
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
	var before := session.state
	if not session.perform(action):
		return
	_trying = session.state.status != RoomState.Status.WON
	if session.state.status == RoomState.Status.DEAD:
		_fail()
	if _tutorial != null:
		_tutorial.saw(action)
	_set_aim(HeroAction.Kind.MOVE)
	_facings.append(view.hero_facing)
	_count_turns()
	_shown += 1
	var showing := _shown
	var throws := action.kind in [HeroAction.Kind.DISTRACT, HeroAction.Kind.NOISE]
	view.animate_to(session.state, action.direction if throws else Vector2i.ZERO)
	# The skull over the room comes off when the blow lands.
	%BossIcon.show_hits(_boss_hits(), RoomView.HIT_TIME)
	# Out: what comes next opens by itself.
	settings_button.disabled = session.state.status == RoomState.Status.WON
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
			if builder.is_testing():
				await get_tree().create_timer(0.6).timeout
				if _shown == showing:
					_leave_test()
				return
			if _has_stars():
				await _show_result()
			else:
				await get_tree().create_timer(0.6).timeout
			if _shown != showing:
				return
			# After the last boss, or a room without a number.
			if Floors.onward(_room_number, Progress.stars(_hero_id)) == 0:
				settings_button.disabled = false
				_show_message("Room done" if _is_one_off() else "All rooms done")
				play_again_button.text = "Restart" if _is_one_off() else "Play again"
				play_again_button.show()
				return
			_open_map_after(_stars_before)


## Picks an ability to aim, or cancels it when it was already picked.
func toggle_aim(kind: HeroAction.Kind) -> void:
	if session == null or session.state.status != RoomState.Status.PLAYING:
		_set_aim(_aiming)
		return
	_next = null
	_set_aim(HeroAction.Kind.MOVE if _aiming == kind else kind)


func _set_aim(kind: HeroAction.Kind) -> void:
	_aiming = kind
	for other in _buttons:
		_buttons[other].set_pressed_no_signal(other == kind)
	var targets: Dictionary[int, Vector2i] = {}
	if kind == HeroAction.Kind.SHADOW_STEP:
		targets = _targets()
	var state := session.state if session != null else RoomState.new()
	# Onto raised spikes, or off a plate into its gate.
	var deadly := {}
	for id in targets:
		if Rules.perform(state, HeroAction.shadow_step(id)).status == RoomState.Status.DEAD:
			deadly[targets[id]] = true
	if kind == HeroAction.Kind.NOISE:
		view.show_throws(state)
	else:
		view.show_targets(targets, deadly)
	_message.text = {
		HeroAction.Kind.MOVE: "",
		HeroAction.Kind.SHADOW_STEP: "Tap an enemy",
		HeroAction.Kind.DISTRACT: "Swipe a direction",
		HeroAction.Kind.NOISE: "Tap a square or swipe",
	}[kind]
	_show_cue()


## Shows the step of the tutorial that the player is at.
func _show_cue() -> void:
	var cue := Tutorial.Cue.new()
	if _tutorial != null and session != null:
		cue = _tutorial.cue(session.state, _aiming)
	cues.show_cue(cue)


## What an ability in the start menu does.
func _explain(ability: String) -> void:
	var about := Tutorial.about(ability)
	if about.is_empty():
		return
	%LearnedHeading.text = "Ability"
	%LearnedIcon.show()
	%LearnedName.show()
	%LearnedIcon.texture = ICONS[about.kind]
	%LearnedName.text = about.name
	%LearnedText.text = about.text
	learned.show()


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
	for kind in _buttons:
		_buttons[kind].show_uses(state.uses(kind), Rules.can_use(state, kind))


func undo() -> void:
	if fallen.visible:
		_undo_taps_until = Time.get_ticks_msec() + UNDO_TAPS_TIME
	if _tutorial != null and session != null and not _tutorial.allows_undo(session.state):
		cues.nudge()
		return
	if session != null and session.undo():
		if session.state == session.start():
			_fail()
		_refresh(true)


func retry() -> void:
	if session != null:
		_fail()
		session.restart()
		_facings.clear()
		_refresh()


func _open_heroes() -> void:
	if builder.is_testing():
		_stop_playing()
	builder.hide()
	menu.hide()
	floor_map.hide()
	heroes.open(_hero_id)


## Nothing is left of what this character did, so it is back in its first room.
func _start_over(hero_id: String) -> void:
	_hero_id = hero_id
	load_room(Progress.room(hero_id))
	_open_heroes()


## Goes on in the room where this character was. A room you had not finished is still as you left it.
func choose_hero(hero_id: String) -> void:
	if hero_id == _hero_id and session != null and session.state.status == RoomState.Status.PLAYING:
		return
	_hero_id = hero_id
	load_room(Progress.room(hero_id))


func _refresh(undone := false) -> void:
	_shown += 1
	_next = null
	_close_screens()
	undo_button.disabled = false
	retry_button.disabled = false
	settings_button.disabled = false
	if undone:
		view.rewind(session.state, _facings.pop_back())
	else:
		# As it came in.
		var side := DungeonArt.entrance_side(session.state)
		view.show_room(session.state, -side if side != Vector2i.ZERO else Vector2i.DOWN)
	_set_aim(HeroAction.Kind.MOVE)
	for kind in _buttons:
		_buttons[kind].settle()
	_update_abilities()
	_count_turns()
	_show_goals()
	%BossIcon.show_hits(_boss_hits())


## How many hits the boss of this room still takes. None if there is no boss, or no more.
func _boss_hits() -> int:
	for enemy in session.state.enemies:
		if enemy.is_boss():
			return enemy.hits
	return 0


func _count_turns() -> void:
	turn_counter.text = "Turn %d" % session.turns()


func _show_message(text: String) -> void:
	_message.text = text


## A tap next to the options takes back the last move, or closes the menu. A swipe does not, because that is a move
## that came too late.
func _tap_outside(event: InputEvent, then: Callable) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_press_start = event.position
	elif not event.canceled and SwipeInput.classify(_press_start, event.position) == Vector2i.ZERO:
		then.call()


## The back button of a phone, or its back gesture.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_stay_lively()
		back()


## The same on a computer.
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back()


## Closes what lies on top, one thing at a time, as its own button or a tap next to it does. In a room with nothing over
## it, it opens the menu. It leaves the game only from the start screen.
func back() -> void:
	if learned.visible:
		learned.hide()
	elif licences.visible:
		licences.close_button.pressed.emit()
	elif heroes.visible:
		leave_game.call()
	elif floor_map.visible:
		# After a room there is no room to go back to.
		var out := floor_map.close_button if floor_map.close_button.visible else floor_map.quit_button
		out.pressed.emit()
	elif builder.visible and not builder.is_testing():
		builder.back()
	elif result.visible:
		_go_on = true
	elif fallen.visible:
		undo()
	elif menu.visible:
		menu.hide()
	elif builder.is_testing():
		_leave_test()
	elif view.is_introducing():
		view.skip_intro()
	elif _aiming != HeroAction.Kind.MOVE:
		_set_aim(HeroAction.Kind.MOVE)
	elif not settings_button.disabled:
		menu.show()


func _unhandled_input(event: InputEvent) -> void:
	# On a phone, Godot also sends touches as mouse events, so this covers both.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			tip.hide()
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
		if _pressing:
			_swipe(event.position)
	elif event is InputEventKey and event.pressed and not event.echo and not menu.visible \
			and not floor_map.visible and not licences.visible and not _building():
		if learned.visible:
			if event.keycode in [KEY_SPACE, KEY_ENTER]:
				learned.hide()
		elif heroes.visible:
			if event.keycode in [KEY_SPACE, KEY_ENTER]:
				heroes.pick()
		elif fallen.visible and event.keycode == KEY_SPACE:
			undo()
		elif KEYS.has(event.keycode):
			_use_direction(KEYS[event.keycode])
		elif event.keycode == KEY_1 and not shadow_button.disabled:
			toggle_aim(HeroAction.Kind.SHADOW_STEP)
		elif event.keycode == KEY_2 and not distract_button.disabled:
			toggle_aim(HeroAction.Kind.DISTRACT)
		elif event.keycode == KEY_2 and not noise_button.disabled:
			toggle_aim(HeroAction.Kind.NOISE)
		elif event.keycode == KEY_Z and not undo_button.disabled:
			undo()
		elif event.keycode == KEY_R and not retry_button.disabled:
			retry()


## True while a room is being made, not while it is tried out.
func _building() -> bool:
	return builder.visible and not builder.is_testing()


## A move starts as soon as the swipe is clear, and lifting the finger then does nothing more. An ability waits until you
## lift it: until then you see what it would do.
func _swipe(at: Vector2) -> void:
	if _aiming != HeroAction.Kind.MOVE:
		return
	var direction := SwipeInput.sure(_press_start, at, get_viewport().get_visible_rect())
	if direction != Vector2i.ZERO:
		_pressing = false
		act(direction)


func _release(at: Vector2) -> void:
	view.hover_throw(Vector2i.ZERO)
	if Time.get_ticks_msec() < _undo_taps_until and SwipeInput.classify(_press_start, at) == Vector2i.ZERO:
		_undo_taps_until = Time.get_ticks_msec() + UNDO_TAPS_TIME
		undo()
		return
	if _aiming == HeroAction.Kind.SHADOW_STEP:
		# Wherever the finger went down: it steps to the target it is lifted from.
		var target := _target_near(at)
		view.hover_target(-1)
		if target >= 0:
			perform(HeroAction.shadow_step(target))
		return
	var direction := SwipeInput.classify(_press_start, at)
	if _aiming == HeroAction.Kind.NOISE and direction == Vector2i.ZERO:
		direction = _throw_way(at)
	if direction != Vector2i.ZERO:
		_use_direction(direction)
	elif _aiming == HeroAction.Kind.MOVE and view.is_in_dungeon(_press_start) and view.is_in_dungeon(at):
		# Next to the dungeon it was more likely meant for a button.
		act(Rules.WAIT)


func _use_direction(direction: Vector2i) -> void:
	match _aiming:
		HeroAction.Kind.MOVE:
			act(direction)
		HeroAction.Kind.DISTRACT:
			if direction != Vector2i.ZERO:
				perform(HeroAction.distract(direction))
		HeroAction.Kind.NOISE:
			if direction != Vector2i.ZERO:
				perform(HeroAction.noise(direction))


func _hover(at: Vector2) -> void:
	if _aiming == HeroAction.Kind.SHADOW_STEP and not view.busy:
		view.hover_target(_target_near(at))
	elif _aiming == HeroAction.Kind.NOISE and not view.busy:
		view.hover_throw(_throw_way(at))


## Which way a noise goes when the finger is lifted here: the way of the swipe, or to the marked tile you tap.
## ZERO is neither.
func _throw_way(at: Vector2) -> Vector2i:
	var way := SwipeInput.classify(_press_start, at) if _pressing else Vector2i.ZERO
	if way != Vector2i.ZERO:
		return way
	var distance := TAP_RADIUS
	var tiles := view.throw_screen_positions()
	for other in tiles:
		var away := at.distance_to(tiles[other])
		if away < distance:
			distance = away
			way = other
	return way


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
	for screen: MarginContainer in [_screen, %HeroScreen, floor_map.screen, builder.screen, licences.screen, tip]:
		screen.add_theme_constant_override("margin_top", int(top) + 20)
		screen.add_theme_constant_override("margin_bottom", int(bottom) + 60)
	fps_screen.add_theme_constant_override("margin_bottom", int(bottom) + 8)
