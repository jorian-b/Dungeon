class_name Engraving
extends MeshInstance3D
## Words, or a dagger, cut into the stone of a room, as Tutorial.ENGRAVINGS lists them. It is real
## text, that goes through the translations: when it comes on screen it is written once, a shader
## turns that into a carving, and the picture of it is laid just over the stone. All of that stays on
## the graphics chip: fetching the picture from there held up a phone for a tenth of a second.

const FONT := preload("res://src/art/fonts/Cinzel-wght.ttf")
const ENGRAVE := preload("res://src/art/engrave.gdshader")
const LAY := preload("res://src/art/engraving.gdshader")
## Pixels of the picture for each tile, and how many times larger the words are written.
const TILE := 320
const FINER := 2
const WEIGHT := 540
## The camera looks down at a slant, which squashes what lies flat. This makes up for it.
const TALL := 1.2
const GOLD := Color(1, 0, 0)
const STONE := Color(0, 1, 0)
## In 256ths of a tile.
const DAGGER: Array[Array] = [
	[104, 100, 184, 107, 246, 130, 184, 153, 104, 160],
	[84, 64, 98, 72, 98, 188, 84, 196, 76, 188, 82, 172, 82, 88, 76, 72],
	[36, 113, 46, 111, 46, 149, 36, 147], [51, 113, 61, 111, 61, 149, 51, 147], [66, 113, 76, 111, 76, 149, 66, 147],
	[8, 130, 20, 114, 31, 130, 20, 146],
]

## How large the icon before the first line is, and how far from the words, in letters.
const ICON_SIZE := 1.55
const ICON_GAP := 0.15

## Lines of text, each with whether gold is laid in. None for the dagger.
var lines: Array = []
## The icon of an ability, cut in before the first line, or null.
var icon: Texture2D
var _letters: float
var _spacing: float
## How many tiles the picture is.
var _tiles: Vector2
## The picture that is laid over the stone.
var _carved: SubViewport


func _init(engraving: Dictionary) -> void:
	lines = engraving.get("lines", [])
	_letters = engraving.get("letters", 0.0)
	_spacing = engraving.get("spacing", 0.0)
	_tiles = Vector2.ONE if lines.is_empty() else engraving.size
	if engraving.has("icon"):
		icon = load("res://src/art/icons/%s.svg" % engraving.icon)
	mesh = PlaneMesh.new()
	mesh.size = engraving.size
	var material := ShaderMaterial.new()
	material.shader = LAY
	# Under the red of a watched tile and everything else that is see-through.
	material.render_priority = -10
	material_override = material


func _notification(what: int) -> void:
	# Also sent as it comes on screen, so this is the only place that carves. Not at once: while the
	# news goes round, no node can be added.
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_inside_tree():
		_carve.call_deferred()


## The lines in the language of the player.
func words() -> Array[String]:
	var found: Array[String] = []
	for line: Array in lines:
		found.append(tr(line[0]))
	return found


func _carve() -> void:
	if not is_inside_tree():
		return
	if _carved != null:
		_carved.queue_free()
	_carved = _viewport(1)
	# Inside the other one, so it is drawn first.
	var written := _viewport(FINER)
	_carved.add_child(written)
	var writing := Control.new()
	writing.draw.connect(_draw_dagger.bind(writing) if lines.is_empty() else _draw_lines.bind(writing))
	written.add_child(writing)
	var stone := ColorRect.new()
	stone.size = _carved.size
	stone.material = ShaderMaterial.new()
	stone.material.shader = ENGRAVE
	stone.material.set_shader_parameter("written", written.get_texture())
	stone.material.set_shader_parameter("tiles", _tiles)
	if lines.is_empty():
		# Wide shapes can have wider walls.
		stone.material.set_shader_parameter("wall", 0.014)
		stone.material.set_shader_parameter("drop", Vector2(0.0125, 0.022))
	_carved.add_child(stone)
	add_child(_carved)
	material_override.set_shader_parameter("picture", _carved.get_texture())


func _viewport(finer: int) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(_tiles * TILE * finer)
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	return viewport


func _draw_lines(on: Control) -> void:
	var font := FontVariation.new()
	font.base_font = FONT
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): WEIGHT}
	var unit := float(TILE * FINER)
	var size := int(_letters * unit)
	var written := words()
	for i in lines.size():
		var before := size * (ICON_SIZE + ICON_GAP) if i == 0 and icon != null else 0.0
		var wide := before + font.get_string_size(written[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		# Never wider than the stone.
		var fits := minf(1.0, (_tiles.x - 0.14) * unit / wide)
		# The middle of a capital, which is about 0.7 of the size of the letters.
		var middle := _tiles.y / 2 + (i - (lines.size() - 1) / 2.0) * _spacing
		on.draw_set_transform(Vector2(_tiles.x * unit / 2 - wide * fits / 2, middle * unit + size * 0.35 * TALL * fits),
			0.0, Vector2(fits, fits * TALL))
		var color := GOLD if lines[i][1] else STONE
		if before > 0:
			# Its middle at the middle of the capitals.
			on.draw_texture_rect(icon, Rect2(0, -size * (0.35 + ICON_SIZE / 2), size * ICON_SIZE, size * ICON_SIZE), false, color)
		on.draw_string(font, Vector2(before, 0), written[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_dagger(on: Control) -> void:
	for shape in DAGGER:
		var points := PackedVector2Array()
		for i in range(0, shape.size(), 2):
			points.append(Vector2(shape[i], shape[i + 1]) / 256.0 * TILE * FINER)
		on.draw_colored_polygon(points, GOLD)
