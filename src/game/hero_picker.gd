class_name HeroPicker
extends ColorRect
## The start of the game: its name, a column with a square for each character, and next to it what
## the chosen one can do.

signal picked(hero_id: String)
## Someone wants to know what this ability does.
signal asked(ability: String)

const CHOSEN := preload("res://scenes/chosen_button.tres")
const SQUARES := 6
const GOLD := Color("ffc63d")
## How far the rogue in the picture is turned, at rest and for a stab: straight at you.
const REST_TURN := 0.35
const STAB_TURN := 0.0
## It steps back first, or the lunge would leave the picture.
const RUN_UP := -0.4

## Only the characters that can be played. The question marks are not in here.
var squares: Array[Button] = []
var _index := 0
var _portrait := SubViewport.new()
var _model: PieceView

@onready var play_button: Button = %PlayHero


func _ready() -> void:
	_make_portrait()
	var group := ButtonGroup.new()
	for i in SQUARES:
		var square := Button.new()
		square.custom_minimum_size = Vector2(200, 200)
		square.focus_mode = Control.FOCUS_NONE
		%HeroSquares.add_child(square)
		if i >= Heroes.playable().size():
			square.text = "?"
			square.add_theme_font_size_override("font_size", 90)
			square.disabled = true
			continue
		square.icon = _portrait.get_texture()
		square.expand_icon = true
		square.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		square.toggle_mode = true
		square.button_group = group
		square.add_theme_stylebox_override("pressed", CHOSEN)
		square.add_theme_stylebox_override("hover_pressed", CHOSEN)
		square.pressed.connect(_show_hero.bind(i))
		squares.append(square)
	%HeroPortrait.texture = _portrait.get_texture()
	play_button.pressed.connect(pick)
	visibility_changed.connect(_rest)
	_rest()


## Shows the screen, with the character that is playing now chosen.
func open(hero_id: String) -> void:
	_show_hero(Heroes.playable().find(hero_id))
	show()


## Goes on with the character that is shown.
func pick() -> void:
	hide()
	picked.emit(Heroes.playable()[_index])


func _show_hero(index: int) -> void:
	_index = index
	for i in squares.size():
		squares[i].set_pressed_no_signal(i == index)
	var hero: Dictionary = Heroes.ALL[Heroes.playable()[index]]
	%HeroName.text = hero.name
	%HeroText.text = hero.text
	for old in %HeroAbilities.get_children():
		%HeroAbilities.remove_child(old)
		old.queue_free()
	for ability: String in hero.abilities:
		_add_ability(Heroes.in_use(ability))
	if hero.abilities.is_empty():
		var none := Label.new()
		none.text = "None"
		none.add_theme_font_size_override("font_size", 38)
		%HeroAbilities.add_child(none)


func _add_ability(ability: String) -> void:
	var button := Button.new()
	button.icon = load("res://src/art/icons/%s.svg" % ability)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 104)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(140, 140)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(asked.emit.bind(ability))
	%HeroAbilities.add_child(button)


## One small stage with the rogue on it, shown in the squares and in the big picture.
func _make_portrait() -> void:
	_portrait.size = Vector2i(400, 400)
	_portrait.own_world_3d = true
	_portrait.transparent_bg = true
	add_child(_portrait)
	var camera := Camera3D.new()
	camera.fov = 31
	var from := Vector3(0, 1.3, 2.6)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, 0.53, 0) - from), from)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color(0, 0, 0, 0)
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color(0.86, 0.86, 1)
	camera.environment.ambient_light_energy = 0.62
	_portrait.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 0.75
	_portrait.add_child(sun)
	_model = PieceView.make_hero()
	_model.rotation.y = REST_TURN
	_portrait.add_child(_model)
	_show_off()


## Now and then the rogue slips into stealth, and comes out of it with a stab. The tween belongs to
## the model, so it stands still while the screen is hidden.
func _show_off() -> void:
	var show := _model.create_tween()
	show.tween_interval(randf_range(5.0, 8.0))
	show.tween_callback(_fade_model.bind(true))
	show.tween_interval(randf_range(2.0, 3.0))
	show.tween_property(_model, "rotation:y", STAB_TURN, 0.25).set_trans(Tween.TRANS_SINE)
	show.parallel().tween_property(_model, "position:z", RUN_UP, 0.25).set_trans(Tween.TRANS_SINE)
	show.tween_callback(func() -> void:
		_fade_model(false)
		_model.strike(0.0)
		_model.stab(0.0))
	show.tween_interval(0.9)
	show.tween_property(_model, "rotation:y", REST_TURN, 0.35).set_trans(Tween.TRANS_SINE)
	show.parallel().tween_property(_model, "position:z", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	show.tween_callback(_show_off)


func _fade_model(faded: bool) -> void:
	_model.set_faded(faded, _model.create_tween().set_parallel())


## Draws nothing while the screen is hidden.
func _rest() -> void:
	_portrait.render_target_update_mode = (SubViewport.UPDATE_ALWAYS if visible
		else SubViewport.UPDATE_DISABLED)
	_portrait.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
