class_name PiecePictures
extends Node
## A small picture of everything that can be put in a room, for the builder: the piece on its own,
## seen from a corner. They are made beforehand, by tools/make_piece_pictures.gd: run that after
## changing how a piece looks. One that has no file yet is drawn the first time it is asked for.

const SIZE := Vector2i(192, 192)
## How much of the world the picture of a piece shows, and how high above the floor its middle
## is. Without a line here: as for someone who stands on a tile.
const FRAMES: Dictionary[String, Vector2] = {
	".": Vector2(1.4, 0.0), "x": Vector2(1.4, 0.08), "o": Vector2(1.4, 0.0), "=": Vector2(1.5, 0.2),
	"#": Vector2(1.6, 0.15), "wall_between": Vector2(1.4, 0.2), "gate_between": Vector2(1.4, 0.3), "E": Vector2(2.0, 0.6), "B": Vector2(1.65, 0.42), "T": Vector2(1.65, 0.45), "W": Vector2(1.65, 0.45),
}
## How far every piece is turned away from you, to show two of its sides.
const TURN := 0.6

var _made: Dictionary[String, Texture2D] = {}


## Everything there is a picture of: the symbols of the room files, and what goes between tiles.
static func all() -> Array[String]:
	return RoomDraft.PIECES + (["wall_between", "gate_between"] as Array[String])


## Where the picture of a piece is kept. By name: a file can't tell "D" from "d".
static func file(symbol: String) -> String:
	return "res://src/art/pieces/%s.png" % RoomDraft.NAMES.get(symbol, symbol).to_lower()


## The picture of a piece, by its symbol in the room files.
func texture(symbol: String) -> Texture2D:
	if not _made.has(symbol):
		var path := file(symbol)
		_made[symbol] = load(path) if ResourceLoader.exists(path) else make_stage(symbol).get_texture()
	return _made[symbol]


## Draws the piece, once. The tool that makes the files draws it larger than it is kept.
func make_stage(symbol: String, times := 1) -> SubViewport:
	var stage := SubViewport.new()
	stage.size = SIZE * times
	# The setting of the project is only for the screen itself.
	stage.msaa_3d = Viewport.MSAA_4X
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(stage)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var frame: Vector2 = FRAMES.get(symbol, Vector2(1.4, 0.34))
	camera.size = frame.x
	camera.rotation_degrees = Vector3(-55, 0, 0)
	camera.position = Vector3(0, frame.y, 0) + DungeonArt.TO_CAMERA * 6.0
	light(stage, camera)
	stage.add_child(_make_tile(symbol))
	return stage


## Puts the camera in a small stage of its own, with the light that every model on a screen gets.
static func light(stage: SubViewport, camera: Camera3D) -> void:
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color(0, 0, 0, 0)
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = StoneLight.AMBIENT
	camera.environment.ambient_light_energy = StoneLight.AMBIENT_ENERGY
	stage.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 0.75
	stage.add_child(sun)


## What was drawn, cut to the piece itself with a narrow edge around it, at the size a picture is kept:
## so every piece fills its picture, whatever its frame left around it.
static func fitted(drawn: Image) -> Image:
	var used := drawn.get_used_rect()
	if used.size == Vector2i.ZERO:
		used = Rect2i(Vector2i.ZERO, drawn.get_size())
	var side := int(maxi(used.size.x, used.size.y) * 1.06)
	var cut := Image.create_empty(side, side, false, drawn.get_format())
	cut.blit_rect(drawn, used, (Vector2i(side, side) - used.size) / 2)
	# Or the see-through pixels around the piece darken its edge when it is made smaller.
	cut.fix_alpha_edges()
	cut.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	return cut


## The piece on its own, turned a little so you see it from a corner. What lies in the floor
## comes with what it lies in. Only the floor is a tile of floor.
static func _make_tile(symbol: String) -> Node3D:
	var tile := Node3D.new()
	tile.rotation.y = TURN
	match symbol:
		".", "#":
			tile.add_child(DungeonArt.make_sample(symbol))
		"E":
			var arch := DungeonArt.make_sample(symbol)
			# The game has it at the back of its tile. Here it stands in the middle.
			arch.position.z = -DungeonArt.DOOR_FRONT + 0.15
			tile.add_child(arch)
		"x":
			tile.add_child(DungeonArt.make_sample("."))
			tile.add_child(DungeonArt.make_sample(symbol))
			tile.add_child(DungeonArt.make_spikes())
		"o":
			tile.add_child(DungeonArt.make_sample(symbol))
			var plate := DungeonArt.make_plate()
			plate.position.y = 0.14
			tile.add_child(plate)
		"=":
			# On a tile of floor, as in a room: on its own the slab it sinks into is a thin dark sheet.
			tile.add_child(DungeonArt.make_sample("."))
			tile.add_child(DungeonArt.make_sample(symbol))
			tile.add_child(DungeonArt.make_gate())
		"S":
			tile.add_child(PieceView.make_hero())
		"wall_between", "gate_between":
			tile.add_child(DungeonArt.make_fence_gate() if symbol == "gate_between" else DungeonArt.make_fence_wall())
		_:
			var room := RoomParser.parse("S.E\n.%s." % symbol)
			if room != null and not room.enemies.is_empty():
				var piece := PieceView.make_enemy(room.enemies[0])
				piece.face(Vector2i.DOWN)
				tile.add_child(piece)
	if symbol == ".":
		tile.get_child(0).name = "Floor"
	return tile
