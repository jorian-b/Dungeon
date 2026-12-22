class_name PieceView
extends Node3D
## The hero or an enemy. Its front points along +Z.

const CROSS_COLOR := Color("fff0c8")
## The camera looks down, so heads look up a little to show their faces.
const HEAD_TILT := -0.35

## See-through, to show the hero is in stealth.
var faded := false:
	set(value):
		faded = value
		for mesh in _meshes:
			mesh.material_override = MeshKit.ghost_material() if value else MeshKit.solid_material()

var _meshes: Array[MeshInstance3D] = []
var _body := Node3D.new()
var _eyes := Node3D.new()
var _crosses := Node3D.new()
var _mark := Label3D.new()


static func make_hero() -> PieceView:
	return PieceView.new(CharacterArt.hero())


static func make_enemy(enemy: EnemyState) -> PieceView:
	return PieceView.new(CharacterArt.enemy(enemy.kind))


static func rotation_for(direction: Vector2i) -> Quaternion:
	return Quaternion(Vector3.UP, atan2(direction.x, direction.y))


func set_mark(enemy: EnemyState, distracted: bool) -> void:
	_mark.text = "..." if distracted and enemy.mode == EnemyState.Mode.CALM else {
		EnemyState.Mode.CALM: "", EnemyState.Mode.CHASING: "!", EnemyState.Mode.LOST: "?",
	}[enemy.mode]


## Crosses for eyes, turned to the camera and leaning back.
func knock_out() -> void:
	_eyes.hide()
	_crosses.show()
	_mark.text = ""
	quaternion = Quaternion.IDENTITY
	_body.rotation.x = -0.5


func _init(art: CharacterArt) -> void:
	add_child(_body)
	_add_mesh(_body, art.body)
	var head := Node3D.new()
	head.position.y = art.neck
	head.rotation.x = HEAD_TILT
	_body.add_child(head)
	_add_mesh(head, art.head)
	head.add_child(_eyes)
	head.add_child(_crosses)
	_crosses.hide()
	for side in [-1, 1]:
		var at := Vector3(side * art.eye.x, art.eye.y, art.eye.z)
		var eye := SphereMesh.new()
		eye.radius = 1.0
		eye.height = 2.0
		_add_flat(_eyes, eye, art.eye_color, at).scale = art.eye_size
		for tilt in [-1, 1]:
			var bar := BoxMesh.new()
			bar.size = Vector3(0.13, 0.035, 0.03)
			_add_flat(_crosses, bar, CROSS_COLOR, at + Vector3(0, 0, 0.02)).rotation.z = tilt * PI / 4
	_mark.position.y = 1.72
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.font_size = 160
	_mark.outline_size = 48
	_mark.outline_modulate = Color("2a1c14")
	_mark.pixel_size = 0.004
	_mark.modulate = Color("ffd24a")
	add_child(_mark)


func _add_mesh(parent: Node3D, mesh: ArrayMesh) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = MeshKit.solid_material()
	parent.add_child(instance)
	_meshes.append(instance)


func _add_flat(parent: Node3D, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = MeshKit.flat_material(color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = at
	parent.add_child(instance)
	return instance
