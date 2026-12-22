class_name DoorFog
extends Node3D
## The dark in the doorway. Its layers thicken and thin a little, each at its own pace.

const DARK := 0.22

var _time := 0.0


func add_layer(layer: MeshInstance3D) -> void:
	layer.material_override = MeshKit.flat_material(Color(0.0, 0.0, 0.0, DARK))
	add_child(layer)


func _process(delta: float) -> void:
	_time += delta
	for i in get_child_count():
		var layer: MeshInstance3D = get_child(i)
		layer.material_override.albedo_color.a = DARK + 0.07 * sin(_time * 0.7 + i * 1.9)
