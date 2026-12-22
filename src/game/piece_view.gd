class_name PieceView
extends Node3D
## The hero or an enemy. Its front points along +Z.

const CROSS_COLOR := Color("fff0c8")
## The camera looks down, so heads look up a little to show their faces.
const HEAD_TILT := -0.35

## How the hero looks in stealth: a bit see-through and bluish.
const STEALTH_TINT := Color(0.75, 0.9, 1.0, 0.7)

var faded := false

var _meshes: Array[MeshInstance3D] = []
var _body := Node3D.new()
var _eyes := Node3D.new()
var _crosses := Node3D.new()
var _mark := Label3D.new()
## Only made when the piece needs a tint of its own.
var _skin: StandardMaterial3D


static func make_hero() -> PieceView:
	return PieceView.new(CharacterArt.hero())


static func make_enemy(enemy: EnemyState) -> PieceView:
	return PieceView.new(CharacterArt.enemy(enemy.kind))


func face(direction: Vector2i) -> void:
	rotation = Vector3(0, atan2(direction.x, direction.y), 0)


## Turns the short way round with a little hop, instead of spinning like a turntable.
func turn(direction: Vector2i, tween: Tween = null, delay := 0.0) -> void:
	var angle := angle_difference(rotation.y, atan2(direction.x, direction.y))
	if absf(angle) < 0.01:
		return
	if tween == null:
		tween = create_tween().set_parallel()
	var time := 0.14 if absf(angle) < 2.0 else 0.2
	tween.tween_property(self, "rotation:y", rotation.y + angle, time).set_delay(delay) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_body, "position:y", 0.09, time / 2).set_delay(delay).set_ease(Tween.EASE_OUT) \
		.set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_body, "position:y", 0.0, time / 2).set_delay(delay + time / 2) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func set_faded(value: bool, tween: Tween = null) -> void:
	if value == faded:
		return
	faded = value
	_tint(STEALTH_TINT if value else Color.WHITE, 0.15, tween)


## The dark takes the hero in, from the outline to the eyes.
func swallow(tween: Tween, delay: float, time: float) -> void:
	_tint(Color.BLACK, time * 0.7, tween, delay)
	_tint(Color(0, 0, 0, 0), time * 0.3, tween, delay + time * 0.7)
	for eye: MeshInstance3D in _eyes.get_children():
		tween.tween_property(eye.material_override, "albedo_color", Color.BLACK, time * 0.7).set_delay(delay)


func set_mark(enemy: EnemyState, distracted: bool) -> void:
	_mark.text = "..." if distracted and enemy.mode == EnemyState.Mode.CALM else {
		EnemyState.Mode.CALM: "", EnemyState.Mode.CHASING: "!", EnemyState.Mode.LOST: "?",
	}[enemy.mode]


## Crosses for eyes, turned to the camera and leaning back.
func knock_out() -> void:
	_show_crosses()
	rotation = Vector3.ZERO
	_body.rotation.x = -0.5


## Pulls back, then strikes forward. Returns the time until it hits.
func strike(delay: float) -> float:
	var tween := create_tween().set_parallel()
	var steps := [[-0.12, -0.25, 0.1], [0.36, 0.4, 0.06], [0.36, 0.4, 0.06], [0.0, 0.0, 0.2]]
	var at := delay
	for step: Array in steps:
		tween.tween_property(_body, "position:z", step[0], step[2]).set_delay(at)
		tween.tween_property(_body, "rotation:x", step[1], step[2]).set_delay(at)
		at += step[2]
	return delay + 0.15


## Struck: thrown back while spinning, and lands facing the camera.
func fly_back(away: Vector3, delay: float) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_callback(_show_crosses).set_delay(delay)
	tween.tween_property(self, "position", position + away, 0.3).set_delay(delay) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation:y", TAU * signf(away.x + away.z), 0.3).set_delay(delay)
	tween.tween_property(_body, "rotation:x", -0.4, 0.3).set_delay(delay)
	_hop(tween, delay, 0.4, 0.0, 0.3)


## Speared from below: jolts up, then sinks and stays stuck.
func impale(delay: float) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_callback(_show_crosses).set_delay(delay)
	tween.tween_property(self, "rotation:y", 0.0, 0.08).set_delay(delay)
	tween.tween_property(_body, "rotation:x", -0.4, 0.1).set_delay(delay)
	_hop(tween, delay, 0.6, 0.16, 0.24)
	for i in 5:
		var lean := 0.0 if i == 4 else 0.16 * (1 - i % 2 * 2) * (1.0 - i * 0.2)
		tween.tween_property(_body, "rotation:z", lean, 0.05).set_delay(delay + 0.1 + i * 0.05)


## Up and down again, ending with a squash.
func _hop(tween: Tween, delay: float, high: float, end: float, time: float) -> void:
	tween.tween_property(_body, "position:y", high, time * 0.4).set_delay(delay) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_body, "position:y", end, time * 0.6).set_delay(delay + time * 0.4) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_body, "scale", Vector3(1.15, 0.78, 1.15), 0.05).set_delay(delay + time)
	tween.tween_property(_body, "scale", Vector3.ONE, 0.14).set_delay(delay + time + 0.05)


func _show_crosses() -> void:
	_eyes.hide()
	_crosses.show()
	_mark.text = ""


## Without a tween, the tint changes at once.
func _tint(color: Color, time: float, tween: Tween, delay := 0.0) -> void:
	if _skin == null:
		_skin = MeshKit.ghost_material()
		for mesh in _meshes:
			mesh.material_override = _skin
	if tween == null:
		_skin.albedo_color = color
	else:
		tween.tween_property(_skin, "albedo_color", color, time).set_delay(delay)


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
