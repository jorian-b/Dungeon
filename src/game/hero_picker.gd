class_name HeroPicker
extends ColorRect
## The screen to choose a character: a square for each on the left, what the chosen one can do on
## the right.

signal picked(hero_id: String)

const CHOSEN := preload("res://scenes/chosen_button.tres")
const SQUARES := 8
const GOLD := Color("ffc63d")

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
		if i >= Heroes.ALL.size():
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
		badge.text = Heroes.ALL.values()[i].badge
		var icons := HBoxContainer.new()
		icons.position = Vector2(12, 138)
		square.add_child(icons)
		for ability: String in Heroes.ALL.values()[i].abilities:
			icons.add_child(_icon(ability, 46))
		badge.position = Vector2(18, 8)
		badge.add_theme_font_size_override("font_size", 44)
		square.add_child(badge)
		squares.append(square)
	%HeroPortrait.texture = _portrait.get_texture()
	play_button.pressed.connect(pick)
	visibility_changed.connect(_rest)
	_rest()


## Shows the screen, with the character that is playing now chosen.
func open(hero_id: String) -> void:
	_show_hero(Heroes.ALL.keys().find(hero_id))
	show()


## Goes on with the character that is shown.
func pick() -> void:
	hide()
	picked.emit(Heroes.ALL.keys()[_index])


func _show_hero(index: int) -> void:
	_index = index
	for i in squares.size():
		squares[i].set_pressed_no_signal(i == index)
	var hero: Dictionary = Heroes.ALL.values()[index]
	%HeroName.text = hero.name
	%HeroText.text = hero.text
	for old in %HeroAbilities.get_children():
		%HeroAbilities.remove_child(old)
		old.queue_free()
	for ability: String in hero.abilities:
		_add_ability(ability)
	if hero.abilities.is_empty():
		%HeroAbilities.add_child(_text("None."))


func _icon(ability: String, wide: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = load("res://src/art/icons/%s.svg" % ability)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(wide, wide)
	return icon


func _text(words: String) -> Label:
	var text := Label.new()
	text.text = words
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 38)
	return text


func _add_ability(ability: String) -> void:
	var about: Dictionary = Tutorial.LEARNED.values().filter(
		func(one: Dictionary) -> bool: return one.name.to_snake_case() == ability)[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(_icon(ability, 60))
	var title := Label.new()
	title.text = about.name
	title.add_theme_font_size_override("font_size", 44)
	row.add_child(title)
	%HeroAbilities.add_child(row)
	%HeroAbilities.add_child(_text(about.short))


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
