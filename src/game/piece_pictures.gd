class_name PiecePictures
extends Node
## A small picture of everything that can be put in a room, for the builder: the piece on its own,
## seen from a corner. Each is drawn once, the first time it is asked for.

const SIZE := Vector2i(192, 192)
## How much of the world the picture of a piece shows, and how high above the floor its middle
## is. Without a line here: as for someone who stands on a tile.
const FRAMES: Dictionary[String, Vector2] = {
	".": Vector2(1.4, 0.0), "x": Vector2(1.4, 0.08), "o": Vector2(1.4, 0.0), "=": Vector2(1.5, 0.2),
	"#": Vector2(1.6, 0.15), "wall_between": Vector2(1.4, 0.2), "gate_between": Vector2(1.4, 0.3), "E": Vector2(2.0, 0.6), "B": Vector2(1.65, 0.42), "T": Vector2(1.65, 0.45),
}
## How far every piece is turned away from you, to show two of its sides.
const TURN := 0.6

var _stages: Dictionary[String, SubViewport] = {}


## The picture of a piece, by its symbol in the room files.
func texture(symbol: String) -> Texture2D:
	if not _stages.has(symbol):
		_stages[symbol] = _make_stage(symbol)
	return _stages[symbol].get_texture()


func _make_stage(symbol: String) -> SubViewport:
	var stage := SubViewport.new()
	stage.size = SIZE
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
	stage.add_child(_make_tile(symbol))
	return stage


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
			tile.add_child(DungeonArt.make_sample(symbol))
			tile.add_child(DungeonArt.make_spikes())
		"o":
			tile.add_child(DungeonArt.make_sample(symbol))
			var plate := DungeonArt.make_plate()
			plate.position.y = 0.14
			tile.add_child(plate)
		"=":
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
