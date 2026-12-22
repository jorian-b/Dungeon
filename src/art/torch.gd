class_name Torch
extends Node3D
## A wall torch with a flickering flame and warm light.

var _flame: MeshInstance3D
var _light := OmniLight3D.new()
var _time := randf() * 10.0


func _init() -> void:
	var kit := MeshKit.new()
	kit.cone(0.03, 0.045, 0.26, CharacterArt.WOOD, Vector3(0, -0.1, 0.03), Vector3(0.25, 0, 0))
	kit.cone(0.05, 0.065, 0.06, CharacterArt.ARMOR, Vector3(0, 0.03, 0.06), Vector3(0.25, 0, 0))
	add_child(kit.build_node())
	_flame = MeshInstance3D.new()
	kit = MeshKit.new()
	kit.ball(Vector3(0.085, 0.09, 0.085), Color("ff8a2a"), Vector3(0, 0.07, 0), Vector3.ZERO, 0.0)
	kit.cone(0.08, 0.0, 0.2, Color("ff9d35"), Vector3(0, 0.19, 0), Vector3.ZERO, 0.0)
	kit.ball(Vector3(0.05, 0.07, 0.05), Color("ffe9a0"), Vector3(0, 0.08, 0.06), Vector3.ZERO, 0.0)
	_flame.mesh = kit.build()
	var material := MeshKit.flat_material(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	_flame.material_override = material
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.position = Vector3(0, 0.06, 0.07)
	add_child(_flame)
	_light.light_color = Color("ffb45e")
	_light.omni_range = 3.4
	_light.position = Vector3(0, 0.35, 0.5)
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	var flicker := sin(_time * 9.0) * 0.5 + sin(_time * 14.3) * 0.5
	_flame.scale = Vector3(1.0 - flicker * 0.05, 1.0 + flicker * 0.12, 1.0)
	_light.light_energy = 1.05 + flicker * 0.12
