class_name HeroPicker
extends ColorRect
## The start of the game: its name, a column with a square for each character, and next to it what
## the chosen one can do.

signal picked(hero_id: String)
## Someone wants to know what this ability does.
signal asked(ability: String)
## Someone wants to make rooms instead of playing them.
signal build
## All progress of this character is gone.
signal wiped(hero_id: String)

## How the hammer is held between blows: leaning towards the stone, with its head up.
const HAMMER_LEAN := -0.55
## And how far back it goes before a blow.
const HAMMER_RAISED := 0.25
## A blow in seconds: the dip and the way up together, the moment at the top, the way down.
const RAISE_TIME := 0.42
const DIP_TIME := 0.12
const HANG_TIME := 0.08
## How long the head stays on the stone before it bounces.
const HOLD_TIME := 0.1
const STRIKE_TIME := 0.14
## From the hand to the middle of the head.
const HAMMER_REACH := 0.68
const STONE_TOP := 0.26
## The render layer of the stone alone, so one camera can leave it out.
const STONE_LAYER := 2
const BENCH_AT := Vector3(0.22, 0.02, 0)
const SPARKS := 8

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
## The last square: no character, but the way to the builder.
var build_square: Button
## Only for testing, under the character.
var unlock_button := Button.new()
var wipe_button := Button.new()
var _testing := HBoxContainer.new()
var _building := false
var _index := 0
var _portrait := SubViewport.new()
var _model: PieceView
## The stage of the builder's square: a hammer that hits a stone now and then.
var _workshop := SubViewport.new()
## The hand that holds the hammer. What swings is in it.
var hammer := Node3D.new()
## The stone it hits.
var block := Node3D.new()
## The arm, which goes up and comes down with every blow, and the wrist the hammer turns in.
var arm := Node3D.new()
## What flies off when the hammer lands, for as long as it flies.
var sparks := Node3D.new()
var swing := Node3D.new()
## The same stage seen without the stone, for the small square.
var _workshop_icon := SubViewport.new()
var _blow: Tween

@onready var play_button: Button = %PlayHero


func _ready() -> void:
	_make_portrait()
	var group := ButtonGroup.new()
	for i in SQUARES:
		var square := Button.new()
		square.custom_minimum_size = Vector2(200, 200)
		square.focus_mode = Control.FOCUS_NONE
		%HeroSquares.add_child(square)
		if i == SQUARES - 1:
			build_square = square
			square.icon = _workshop_icon.get_texture()
			square.expand_icon = true
			square.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_make_choosable(square, group)
			square.pressed.connect(_show_builder)
			continue
		if i >= Heroes.playable().size():
			square.text = "?"
			square.add_theme_font_size_override("font_size", 90)
			square.disabled = true
			continue
		square.icon = _portrait.get_texture()
		square.expand_icon = true
		square.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_make_choosable(square, group)
		square.pressed.connect(_show_hero.bind(i))
		squares.append(square)
	%HeroPortrait.texture = _portrait.get_texture()
	play_button.pressed.connect(pick)
	_make_testing()
	visibility_changed.connect(_rest)
	_rest()


static func _make_choosable(square: Button, group: ButtonGroup) -> void:
	square.toggle_mode = true
	square.button_group = group
	square.add_theme_stylebox_override("pressed", CHOSEN)
	square.add_theme_stylebox_override("hover_pressed", CHOSEN)


## Two buttons at the bottom, to open every room or to start all over. Not in the released game.
func _make_testing() -> void:
	_testing.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	_testing.add_theme_constant_override("separation", 24)
	%HeroAbilities.add_sibling(_testing)
	for button: Button in [unlock_button, wipe_button]:
		button.custom_minimum_size = Vector2(0, 110)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 36)
		_testing.add_child(button)
	unlock_button.text = "Unlock all"
	wipe_button.text = "Wipe progress"
	unlock_button.pressed.connect(func() -> void:
		Progress.set_all_open(true)
		_show_testing())
	wipe_button.pressed.connect(func() -> void:
		var hero_id: String = Heroes.playable()[_index]
		Progress.wipe(hero_id)
		_show_testing()
		wiped.emit(hero_id))


## Each button is grey when it would change nothing.
func _show_testing() -> void:
	_testing.visible = OS.is_debug_build() and not _building
	unlock_button.disabled = Progress.all_open()
	wipe_button.disabled = not Progress.all_open() and Progress.stars(Heroes.playable()[_index]).is_empty()


## Shows the screen, with the character that is playing now chosen.
func open(hero_id: String) -> void:
	_show_hero(Heroes.playable().find(hero_id))
	show()


## Goes on with the character that is shown, or to the builder.
func pick() -> void:
	hide()
	if _building:
		build.emit()
	else:
		picked.emit(Heroes.playable()[_index])


func _show_hero(index: int) -> void:
	_index = index
	_set_building(false)
	for i in squares.size():
		squares[i].set_pressed_no_signal(i == index)
	var hero: Dictionary = Heroes.ALL[Heroes.playable()[index]]
	%HeroName.text = hero.name
	%HeroText.text = hero.text
	for old in %HeroAbilities.get_children():
		%HeroAbilities.remove_child(old)
		old.queue_free()
	for ability: String in hero.abilities:
		_add_ability(ability)
	if hero.abilities.is_empty():
		var none := Label.new()
		none.text = "None"
		none.add_theme_font_size_override("font_size", 38)
		%HeroAbilities.add_child(none)


## The builder is no character: it has a hammer for a face, and nothing about stealth or abilities.
func _show_builder() -> void:
	_set_building(true)
	for square in squares:
		square.set_pressed_no_signal(false)
	%HeroName.text = "Builder"
	%HeroText.text = "Build your own rooms and play them."


func _set_building(on: bool) -> void:
	_building = on
	build_square.set_pressed_no_signal(on)
	play_button.text = "Build" if on else "Play"
	%HeroPortrait.texture = (_workshop if on else _portrait).get_texture()
	_rest()
	_show_testing()
	for part: Control in [%StealthHeading, %StealthText, %AbilitiesHeading, %HeroAbilities]:
		part.visible = not on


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


## Two small stages, shown in the squares and in the big picture: one with the rogue on it, one
## with the hammer.
func _make_portrait() -> void:
	_model = PieceView.make_hero()
	_model.rotation.y = REST_TURN
	_make_stage(_portrait, _model)
	_show_off()
	# The bench: a stone on the ground, and the mallet held by the end of its handle beside it.
	var bench := Node3D.new()
	bench.rotation.y = 0.45
	bench.scale = Vector3.ONE * 0.72
	bench.position = BENCH_AT
	var stone := MeshKit.new()
	stone.box(Vector3(0.56, STONE_TOP, 0.42), 0.05, Color("7d82a0"), Vector3(0, STONE_TOP / 2, 0), Vector3.ZERO, 0.4)
	stone.box(Vector3(0.9, 0.05, 0.7), 0.02, Color("4a4f72"), Vector3(0, -0.02, 0), Vector3.ZERO, 0.3)
	var stone_mesh := stone.build_node()
	stone_mesh.layers = STONE_LAYER
	block.add_child(stone_mesh)
	block.position = Vector3(0.2, 0, 0)
	bench.add_child(block)
	sparks.position = block.position + Vector3(0.05, STONE_TOP, 0)
	bench.add_child(sparks)
	_make_sparks()
	var mallet := _make_hammer()
	# It turns around the hand that holds it.
	mallet.position.y = 0.08
	swing.add_child(mallet)
	swing.rotation.z = HAMMER_LEAN
	hammer.position = Vector3(block.position.x - HAMMER_REACH, STONE_TOP + 0.26, 0)
	arm.add_child(swing)
	hammer.add_child(arm)
	bench.add_child(hammer)
	_make_stage(_workshop, bench)
	# The small square looks at the same bench, closer on the hammer and blind to the stone.
	_workshop_icon.size = Vector2i(256, 256)
	_workshop_icon.transparent_bg = true
	add_child(_workshop_icon)
	_workshop_icon.world_3d = _workshop.find_world_3d()
	var close: Camera3D = _workshop.get_camera_3d().duplicate()
	var from := Vector3(-0.08, 1.4, 2.6)
	close.transform = Transform3D(Basis.looking_at(Vector3(-0.08, 0.6, 0) - from), from)
	close.cull_mask = ~STONE_LAYER
	close.fov = 26
	_workshop_icon.add_child(close)
	# The hand that holds it is never quite still.
	var breathe := hammer.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	breathe.tween_property(hammer, "position:y", hammer.position.y + 0.025, 1.1)
	breathe.tween_property(hammer, "position:y", hammer.position.y, 1.1)
	_wait_and_strike()


func _make_stage(stage: SubViewport, model: Node3D) -> void:
	stage.size = Vector2i(400, 400)
	stage.own_world_3d = true
	stage.transparent_bg = true
	add_child(stage)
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
	stage.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 0.75
	stage.add_child(sun)
	stage.add_child(model)


## A mallet: a wooden handle with a heavy head of stone, bound with iron.
static func _make_hammer() -> Node3D:
	var kit := MeshKit.new()
	kit.cone(0.05, 0.042, 0.66, CharacterArt.WOOD, Vector3(0, 0.25, 0))
	kit.ball(Vector3(0.06, 0.05, 0.06), CharacterArt.WOOD.darkened(0.2), Vector3(0, -0.08, 0))
	kit.box(Vector3(0.52, 0.27, 0.27), 0.05, Color("a9aec4"), Vector3(0, 0.6, 0))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, 0.3, 0.3), 0.03, Color("5b6078"), Vector3(side * 0.17, 0.6, 0))
	return kit.build_node()


## Now and then it hits the stone, once or a few times in a row. The tweens belong to the hammer,
## so it rests with the screen.
func _wait_and_strike() -> void:
	var wait := hammer.create_tween()
	wait.tween_interval(randf_range(1.6, 3.2))
	wait.tween_callback(strike.bind(randi_range(1, 3)))


## One blow, with the whole arm: a small dip, up and back over the shoulder, a moment at the top,
## then the hand leads down and the head whips after it onto the stone. It bounces, and comes back
## to rest. The stone gives a little.
func strike(blows := 1) -> void:
	if _blow != null:
		_blow.kill()
	_blow = hammer.create_tween()
	_blow.tween_property(swing, "rotation:z", HAMMER_LEAN - 0.14, DIP_TIME).set_trans(Tween.TRANS_SINE)
	_blow.parallel().tween_property(arm, "position", Vector3(0.03, -0.03, 0), DIP_TIME).set_trans(Tween.TRANS_SINE)
	var lift := RAISE_TIME - DIP_TIME
	_blow.tween_property(swing, "rotation:z", HAMMER_RAISED, lift).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_blow.parallel().tween_property(arm, "position", Vector3(-0.1, 0.17, 0), lift).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_blow.tween_property(swing, "rotation:z", HAMMER_RAISED + 0.08, HANG_TIME).set_trans(Tween.TRANS_SINE)
	# The hand is down before the head is: that is the whip in it.
	_blow.tween_property(arm, "position", Vector3(0.05, 0, 0), STRIKE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_blow.parallel().tween_property(swing, "rotation:z", -PI / 2, STRIKE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_blow.tween_callback(_land)
	# It stays on the stone and leans into it: without that the eye never sees it land.
	_blow.tween_property(swing, "rotation:z", -PI / 2 - 0.05, HOLD_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_blow.parallel().tween_property(arm, "position", Vector3(0.05, -0.03, 0), HOLD_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_blow.tween_property(swing, "rotation:z", -PI / 2 + 0.12, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_blow.parallel().tween_property(arm, "position", Vector3(0.03, 0.03, 0), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_blow.tween_property(swing, "rotation:z", -PI / 2 + 0.04, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_blow.parallel().tween_property(arm, "position", Vector3(0.03, 0.0, 0), 0.12)
	if blows > 1:
		_blow.tween_callback(strike.bind(blows - 1))
		return
	_blow.tween_property(swing, "rotation:z", HAMMER_LEAN, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_blow.parallel().tween_property(arm, "position", Vector3.ZERO, 0.45).set_trans(Tween.TRANS_SINE)
	_blow.tween_callback(_wait_and_strike)


## The moment the head lands: the stone gives, the head flattens for an instant, the whole bench
## jolts, and sparks and chips of stone fly from under it.
func _land() -> void:
	var hit := block.create_tween()
	hit.tween_property(block, "scale", Vector3(1.08, 0.8, 1.08), 0.04)
	hit.tween_interval(HOLD_TIME - 0.04)
	hit.tween_property(block, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var flat := swing.create_tween()
	flat.tween_property(swing, "scale", Vector3(0.8, 1.1, 1.1), 0.04)
	flat.tween_interval(HOLD_TIME - 0.04)
	flat.tween_property(swing, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var bench: Node3D = block.get_parent()
	var level := BENCH_AT.y
	var jolt := bench.create_tween()
	jolt.tween_property(bench, "position:y", level - 0.05, 0.04)
	jolt.tween_property(bench, "position:y", level, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in SPARKS:
		var spark: Node3D = sparks.get_child(i)
		spark.position = Vector3.ZERO
		spark.scale = Vector3.ONE
		spark.rotation = Vector3(randf(), randf(), randf()) * TAU
		spark.show()
		# Out to every side and up, then down again as it dies.
		var angle := TAU * (i + randf() * 0.7) / SPARKS
		var out := Vector3(cos(angle), 0, sin(angle) * 0.6) * randf_range(0.3, 0.55)
		var time := randf_range(0.35, 0.55)
		var fly := spark.create_tween().set_parallel()
		fly.tween_property(spark, "position:x", out.x, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fly.tween_property(spark, "position:z", out.z, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fly.tween_property(spark, "position:y", randf_range(0.22, 0.45), time * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fly.tween_property(spark, "position:y", -0.1, time * 0.55).set_delay(time * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly.tween_property(spark, "scale", Vector3.ONE * 0.05, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fly.chain().tween_callback(spark.hide)


## The sparks and chips of every blow, made once: making them as the hammer lands held the game
## up for a moment on a phone.
func _make_sparks() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("ffd27a")
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var grit := StandardMaterial3D.new()
	grit.albedo_color = Color("8f94b0")
	grit.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	for i in SPARKS:
		var chip := i % 3 == 2
		var spark := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE * (0.07 if chip else 0.05)
		spark.mesh = mesh
		spark.material_override = grit if chip else glow
		# Shown once, far too small to see, so its shader is ready before the first blow.
		spark.scale = Vector3.ONE * 0.001
		sparks.add_child(spark)
		get_tree().create_timer(0.5).timeout.connect(spark.hide)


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
	for stage: SubViewport in [_portrait, _workshop, _workshop_icon]:
		stage.render_target_update_mode = (SubViewport.UPDATE_ALWAYS if visible
			else SubViewport.UPDATE_DISABLED)
		stage.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
	# The big picture of the bench is only drawn while it is the one that shows.
	if not _building:
		_workshop.render_target_update_mode = SubViewport.UPDATE_DISABLED
