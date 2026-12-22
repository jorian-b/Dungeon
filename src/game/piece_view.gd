class_name PieceView
extends Node3D
## The hero or an enemy, built from simple shapes. Its front points along +Z.

const EYE_COLOR := Color("1d1b26")

## See-through, to show the hero is in stealth.
var faded := false:
	set(value):
		faded = value
		var material: StandardMaterial3D = _shape.material_override
		material.transparency = (BaseMaterial3D.TRANSPARENCY_ALPHA if value
			else BaseMaterial3D.TRANSPARENCY_DISABLED)
		material.albedo_color.a = 0.45 if value else 1.0

var _shape: MeshInstance3D
var _body := Node3D.new()
var _eyes := Node3D.new()
var _crosses := Node3D.new()
var _mark := Label3D.new()


static func make_hero() -> PieceView:
	var piece := PieceView.new()
	var shape := CapsuleMesh.new()
	shape.radius = 0.28
	shape.height = 0.85
	piece._build(shape, Color("4fb477"), 0.43, 0.28)
	return piece


static func make_enemy(enemy: EnemyState) -> PieceView:
	var piece := PieceView.new()
	var color: Color = {
		EnemyState.Kind.GUARD: Color("e8e0cf"),
		EnemyState.Kind.PATROL: Color("6f9fe0"),
		EnemyState.Kind.HUNTER: Color("e0574f"),
	}[enemy.kind]
	var shape := BoxMesh.new()
	shape.size = Vector3(0.56, 0.7, 0.5)
	piece._build(shape, color, 0.35, 0.25)
	piece._add_nose(color.darkened(0.35))
	return piece


static func rotation_for(direction: Vector2i) -> Quaternion:
	return Quaternion(Vector3.UP, atan2(direction.x, direction.y))


static func matte(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.metallic_specular = 0.0
	return material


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


func _build(mesh: Mesh, color: Color, height: float, front: float) -> void:
	add_child(_body)
	_shape = _add_mesh(_body, mesh, color, Vector3(0, height, 0))
	_body.add_child(_eyes)
	_body.add_child(_crosses)
	_crosses.hide()
	for side in [-1, 1]:
		var at := Vector3(side * 0.12, height + 0.16, front)
		var eye := SphereMesh.new()
		eye.radius = 0.055
		eye.height = 0.11
		_add_mesh(_eyes, eye, EYE_COLOR, at)
		for tilt in [-1, 1]:
			var bar := BoxMesh.new()
			bar.size = Vector3(0.2, 0.05, 0.05)
			_add_mesh(_crosses, bar, EYE_COLOR, at + Vector3(0, 0, 0.03)).rotation.z = tilt * PI / 4
	_mark.position.y = 1.15
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.font_size = 160
	_mark.outline_size = 40
	_mark.pixel_size = 0.004
	_mark.modulate = Color("ffd24a")
	add_child(_mark)


func _add_nose(color: Color) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.12
	cone.height = 0.24
	_add_mesh(_body, cone, color, Vector3(0, 0.36, 0.35)).rotation.x = PI / 2


func _add_mesh(parent: Node3D, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = matte(color)
	instance.position = at
	parent.add_child(instance)
	return instance
