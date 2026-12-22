class_name HeroPicker
extends ColorRect
## The screen to choose a character: a square for each on the left, what the chosen one can do on
## the right.

signal picked(stride: int)

const CHOSEN := preload("res://scenes/chosen_button.tres")
const SQUARES := 8
const GOLD := Color("ffc63d")
## The second one has no name or look yet, so it borrows the rogue's looks.
const HEROES: Array[Dictionary] = [
	{
		"name": "Rogue", "stride": 1, "badge": "",
		"text": "Moves one tile at a time. Knocks out enemies from behind.",
	},
	{
		"name": "No name yet", "stride": 2, "badge": "x2",
		"text": "Moves two tiles at once, or one if a wall is in the way. "
			+ "Dashes straight through enemies from behind.",
	},
]

## Only the characters that can be played. The question marks are not in here.
var squares: Array[Button] = []
var _index := 0
var _portrait := SubViewport.new()

@onready var play_button: Button = %PlayHero


func _ready() -> void:
	_make_portrait()
	var group := ButtonGroup.new()
	for i in SQUARES:
		var square := Button.new()
		square.custom_minimum_size = Vector2(200, 200)
		square.focus_mode = Control.FOCUS_NONE
		%HeroSquares.add_child(square)
		if i >= HEROES.size():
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
		var badge := Label.new()
		badge.text = HEROES[i].badge
		badge.position = Vector2(18, 8)
		badge.add_theme_font_size_override("font_size", 44)
		square.add_child(badge)
		squares.append(square)
	%HeroPortrait.texture = _portrait.get_texture()
	for ability: Dictionary in Tutorial.LEARNED.values():
		_add_ability(ability)
	play_button.pressed.connect(pick)
	visibility_changed.connect(_rest)
	_rest()


## Shows the screen, with the character that is playing now chosen.
func open(stride: int) -> void:
	for i in HEROES.size():
		if HEROES[i].stride == stride:
			_show_hero(i)
	show()


## Goes on with the character that is shown.
func pick() -> void:
	hide()
	picked.emit(HEROES[_index].stride)


func _show_hero(index: int) -> void:
	_index = index
	for i in squares.size():
		squares[i].set_pressed_no_signal(i == index)
	%HeroName.text = HEROES[index].name
	%HeroText.text = HEROES[index].text


func _add_ability(ability: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var icon := TextureRect.new()
	icon.texture = load("res://src/art/icons/%s.svg" % ability.name.to_snake_case())
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(60, 60)
	row.add_child(icon)
	var title := Label.new()
	title.text = ability.name
	title.add_theme_font_size_override("font_size", 44)
	row.add_child(title)
	%HeroAbilities.add_child(row)
	var text := Label.new()
	text.text = ability.short
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 38)
	%HeroAbilities.add_child(text)


## One small stage with the rogue on it, shown in the squares and in the big picture.
func _make_portrait() -> void:
	_portrait.size = Vector2i(400, 400)
	_portrait.own_world_3d = true
	_portrait.transparent_bg = true
	add_child(_portrait)
	var camera := Camera3D.new()
	camera.fov = 26
	var from := Vector3(0, 1.3, 2.6)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, 0.5, 0) - from), from)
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
	var hero := PieceView.make_hero()
	hero.rotation.y = 0.35
	_portrait.add_child(hero)


## Draws nothing while the screen is hidden.
func _rest() -> void:
	_portrait.render_target_update_mode = (SubViewport.UPDATE_ALWAYS if visible
		else SubViewport.UPDATE_DISABLED)
	_portrait.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
