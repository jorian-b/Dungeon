class_name Torch
extends Node3D
## A wall torch with a flickering flame and warm light.

## Made once: every torch shows the same.
static var _holder_mesh: Mesh
static var _flame_mesh: Mesh

var _flame: MeshInstance3D
var _light := OmniLight3D.new()
var _time := randf() * 10.0


func _init() -> void:
	if _holder_mesh == null:
		var kit := MeshKit.new()
		kit.cone(0.03, 0.045, 0.26, CharacterArt.WOOD, Vector3(0, -0.1, 0.03), Vector3(0.25, 0, 0))
		kit.cone(0.05, 0.065, 0.06, CharacterArt.ARMOR, Vector3(0, 0.03, 0.06), Vector3(0.25, 0, 0))
		_holder_mesh = kit.build()
	add_child(MeshKit.node_of(_holder_mesh))
	_flame = make_flame()
	_flame.position = Vector3(0, 0.06, 0.07)
	add_child(_flame)
	_light.light_color = Color("ffb45e")
	_light.omni_range = 3.4
	_light.position = Vector3(0, 0.35, 0.5)
	_light.add_to_group(StoneLight.GROUP)
	add_child(_light)
	var embers := AirArt.embers()
	embers.position = _flame.position + Vector3(0, 0.2, 0)
	add_child(embers)


## Only the flame. It glows, but gives no light.
static func make_flame() -> MeshInstance3D:
	var flame := MeshInstance3D.new()
	if _flame_mesh == null:
		var kit := MeshKit.new()
		kit.ball(Vector3(0.085, 0.09, 0.085), Color("ff8a2a"), Vector3(0, 0.07, 0), Vector3.ZERO, 0.0)
		kit.cone(0.08, 0.0, 0.2, Color("ff9d35"), Vector3(0, 0.19, 0), Vector3.ZERO, 0.0)
		kit.ball(Vector3(0.05, 0.07, 0.05), Color("ffe9a0"), Vector3(0, 0.08, 0.06), Vector3.ZERO, 0.0)
		_flame_mesh = kit.build()
	flame.mesh = _flame_mesh
	var material := MeshKit.flat_material(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	flame.material_override = material
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return flame


## How bright the torch burns. Never quite repeats, and now and then a draught pulls it down.
static func energy_at(time: float) -> float:
	var flicker := sin(time * 9.0) * 0.35 + sin(time * 14.3) * 0.3 + sin(time * 23.7) * 0.2
	var draught := pow(maxf(0.0, sin(time * 0.83) * sin(time * 1.31 + 1.0)), 6.0)
	return 1.05 + flicker * 0.14 - draught * 0.12


func _process(delta: float) -> void:
	_time += delta
	_light.light_energy = energy_at(_time)
	dance(_flame, _time)


## Makes a flame dance, as large as `size`.
static func dance(flame: MeshInstance3D, time: float, size := 1.0) -> void:
	var up := (energy_at(time) - 1.05) / 0.14
	flame.scale = Vector3(1.0 - up * 0.05, 1.0 + up * 0.12, 1.0) * size
	flame.rotation.z = sin(time * 3.1) * 0.06
