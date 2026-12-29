class_name StoneLight
extends Node
## Tells the stone of a room where its torches and lanterns are, which move and flicker. The stone
## works out its own light, see stone.gdshader.

## Every OmniLight3D that has to shine on the stone goes in this group.
const GROUP := "lamps"
## As many as the shader has room for.
const MOST := 12
## The light of the main scene.
const AMBIENT := Color(0.86, 0.86, 1)
const AMBIENT_ENERGY := 0.62
const SUN := Color(1, 0.96, 0.9)
const SUN_ENERGY := 0.75
const SUN_TURN := Vector3(-55, -35, 0)
## The stone gets less of both than whoever stands on it, so that everyone stands out against the floor. The torches
## stay as bright, and warm it more. Not near lava: the stone is dark enough there.
const DIM_AMBIENT := 0.84
const DIM_SUN := 0.74

var _stone: Array[ShaderMaterial]


## Every material here is of the stone shader, or of one made from it.
func _init(stone: Array[ShaderMaterial], dim := true) -> void:
	_stone = stone
	_tell("ambient", _bright(AMBIENT, AMBIENT_ENERGY * (DIM_AMBIENT if dim else 1.0)))
	_tell("sun", _bright(SUN, SUN_ENERGY * (DIM_SUN if dim else 1.0)))
	var turn := Basis.from_euler(SUN_TURN * PI / 180.0)
	_tell("sun_way", turn.z)


func _tell(what: String, value: Variant) -> void:
	for material in _stone:
		material.set_shader_parameter(what, value)


func _process(_delta: float) -> void:
	var places := PackedVector4Array()
	var colors := PackedVector3Array()
	var world := get_viewport().find_world_3d()
	for lamp: OmniLight3D in get_tree().get_nodes_in_group(GROUP):
		if places.size() == MOST:
			break
		if not lamp.is_visible_in_tree() or lamp.get_world_3d() != world:
			continue
		var at := lamp.global_position
		places.append(Vector4(at.x, at.y, at.z, 1.0 / (lamp.omni_range * lamp.omni_range)))
		colors.append(_bright(lamp.light_color, lamp.light_energy))
	_tell("lamps", places.size())
	places.resize(MOST)
	colors.resize(MOST)
	_tell("lamp_at", places)
	_tell("lamp_color", colors)


static func _bright(color: Color, energy: float) -> Vector3:
	var linear := color.srgb_to_linear() * energy
	return Vector3(linear.r, linear.g, linear.b)
