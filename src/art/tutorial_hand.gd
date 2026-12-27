class_name TutorialHand
extends Node3D
## A pointing hand that shows a swipe or a tap on the floor, with what its finger leaves there. It
## only draws one moment of it: the time comes from outside.
##
## The mesh is made by tools/make_hand.gd. Its blend shape lets the finger hang in a loose curve,
## as it does before it presses, and it tells where the fingertip is, pressing and hanging.

const MESH := preload("res://src/art/pointing_hand.res")
const SKIN := preload("res://src/art/hand.gdshader")
const TOUCH := preload("res://src/art/touch.gdshader")
const SIZE := 1.6
const HANG := 0.4
const TOUCH_HEIGHT := 0.02

var _hand := MeshInstance3D.new()
var _dot := _flat()
var _trail := _flat()
var _shade := _flat()


func _init() -> void:
	_hand.mesh = MESH
	_hand.material_override = ShaderMaterial.new()
	_hand.material_override.shader = SKIN
	add_child(_hand)
	add_child(_dot)
	add_child(_trail)
	_trail.material_override.set_shader_parameter("trail", true)
	add_child(_shade)
	_shade.material_override.set_shader_parameter("shade", true)
	_shade.material_override.render_priority = -10


static func _flat() -> MeshInstance3D:
	var flat := MeshInstance3D.new()
	flat.mesh = PlaneMesh.new()
	flat.mesh.size = Vector2.ONE
	flat.material_override = ShaderMaterial.new()
	flat.material_override.shader = TOUCH
	flat.material_override.render_priority = -9
	return flat


## `t` goes from 0 to 1: the finger comes down, flicks from one point to the other, and swings back.
## `strength` is how much of it is seen, and `grow` makes the hand larger to ask for attention.
func swipe(from: Vector3, to: Vector3, t: float, strength := 1.0, grow := 1.0) -> void:
	var press := smoothstep(0.08, 0.2, t) * (1.0 - smoothstep(0.42, 0.54, t))
	var flick := smoothstep(0.2, 0.42, t)
	var along := flick - smoothstep(0.56, 0.97, t)
	var tip := from.lerp(to, along)
	_place(tip, lerpf(0.6, -0.1, along), press, strength, grow)
	_show_dot(tip, press * strength, 0.0)
	var end := from.lerp(to, flick)
	var way := to - from
	_trail.position = (from + end) / 2 + Vector3(0, TOUCH_HEIGHT - 0.002, 0)
	_trail.rotation.y = atan2(-way.x, -way.z)
	_trail.scale = Vector3(0.24, 1, maxf(from.distance_to(end), 0.01))
	_trail.visible = true
	_trail.material_override.set_shader_parameter("strength",
		strength * smoothstep(0.2, 0.26, t) * (1.0 - smoothstep(0.46, 0.66, t)))


## The same for a tap. `yaw` is how far the hand is turned to the left.
func tap(at: Vector3, t: float, yaw := 0.3, strength := 1.0, grow := 1.0) -> void:
	var press := smoothstep(0.16, 0.3, t) * (1.0 - smoothstep(0.4, 0.56, t))
	_place(at, yaw, press, strength, grow)
	_show_dot(at, press * strength, clampf((t - 0.3) / 0.4, 0.0, 1.0) if strength > 0.9 else 0.0)
	_trail.visible = false


func _place(tip: Vector3, yaw: float, press: float, strength: float, grow: float) -> void:
	_hand.material_override.set_shader_parameter("strength", strength)
	_hand.set_blend_shape_value(0, 1.0 - press)
	# The press comes from the wrist.
	_hand.basis = Basis.from_euler(Vector3(lerpf(-0.14, -0.34, press), yaw, 0)).scaled(Vector3.ONE * SIZE * grow)
	var fingertip: Vector3 = (MESH.get_meta("hanging") as Vector3).lerp(MESH.get_meta("pressing"), press)
	_hand.position = tip + Vector3(0, lerpf(HANG, TOUCH_HEIGHT, press), 0) - _hand.basis * fingertip
	# Under the palm, and darker as it comes down.
	_shade.position = tip + Basis(Vector3.UP, yaw) * Vector3(0.1, 0.012, 0.52)
	_shade.rotation.y = yaw
	_shade.scale = Vector3(0.62, 1, 0.8)
	_shade.material_override.set_shader_parameter("strength", lerpf(0.3, 0.45, press) * strength)


func _show_dot(at: Vector3, strength: float, wave: float) -> void:
	_dot.position = at + Vector3(0, TOUCH_HEIGHT, 0)
	_dot.material_override.set_shader_parameter("strength", strength * 0.9)
	_dot.material_override.set_shader_parameter("wave", wave)
