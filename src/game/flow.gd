class_name Flow
extends RefCounted
## Makes the cloth of the rogue move: the hem of its robe, the tip of its hood and the tails of its scarf. They
## breathe while it stands still, stay behind when it moves and swing on when it stops. Only for the eye.

const HEMS := 8
## At this speed, in tiles a second, the cloth is as far behind as it goes.
const FULL_SPEED := 5.0
## Further than this in one frame is no movement: it was put somewhere else.
const JUMP := 0.75
const STEP := 1.0 / 60.0
## How far the hem stays behind, and how far it waves by itself: on its feet, and as a ghost.
const HEM_DRAG := 0.085
const HEM_WAVE := Vector2(0.007, 0.022)
## Where the cloth is that feels the movement, from the feet.
const HEM_AT := Vector3(0, 0.1, 0)
const SCARF_AT := Vector3(0, 0.35, -0.33)
const TIP_AT := Vector3(0, 0.78, -0.4)


## One piece of cloth on a spring. `pull` is how far it is behind, 1 at most: to the side, up and ahead.
class Cloth:
	var at: Vector3
	var stiff: float
	var damp: float
	var pull := Vector3.ZERO
	var _speed := Vector3.ZERO
	var _before := Vector3.INF

	func _init(place: Vector3, stiffness: float, damping: float) -> void:
		at = place
		stiff = stiffness
		damp = damping

	func advance(delta: float, body: Transform3D) -> void:
		var now := body * at
		var moved := Vector3.ZERO if _before == Vector3.INF else now - _before
		_before = now
		var target := Vector3.ZERO
		if moved.length() < JUMP and delta > 0.0:
			target = (body.basis.orthonormalized().inverse() * moved / -delta / FULL_SPEED).limit_length(1.0)
		# Small steps, or a slow frame would make the spring explode.
		var steps := clampi(ceili(delta / STEP), 1, 12)
		var step := minf(delta / steps, STEP)
		for i in steps:
			_speed += ((target - pull) * stiff - _speed * damp) * step
			pull += _speed * step

	func settle() -> void:
		pull = Vector3.ZERO
		_speed = Vector3.ZERO
		_before = Vector3.INF


var _robe: Skeleton3D
var _hood: Skeleton3D
var _scarf: Skeleton3D
var _scarf_at: Vector3
var _hem := Cloth.new(HEM_AT, 130.0, 11.0)
var _tails := Cloth.new(SCARF_AT, 85.0, 6.0)
var _tip := Cloth.new(TIP_AT, 150.0, 7.0)


func _init(robe: Skeleton3D, hood: Skeleton3D, scarf: Skeleton3D) -> void:
	_robe = robe
	_hood = hood
	_scarf = scarf
	_scarf_at = scarf.position


## `body` is where the body is in the room, `floating` runs from 0 to 1 for a ghost.
func advance(delta: float, time: float, body: Transform3D, floating: float) -> void:
	for cloth: Cloth in [_hem, _tails, _tip]:
		cloth.advance(delta, body)
	_pose(time, floating)


## Everything hangs still, at once.
func settle() -> void:
	for cloth: Cloth in [_hem, _tails, _tip]:
		cloth.settle()
	for skeleton: Skeleton3D in [_robe, _hood, _scarf]:
		skeleton.reset_bone_poses()
	_scarf.position = _scarf_at


func _pose(time: float, floating: float) -> void:
	var wave := lerpf(HEM_WAVE.x, HEM_WAVE.y, floating)
	for i in HEMS:
		var angle := TAU * i / HEMS
		var out := Vector3(sin(angle), 0, cos(angle))
		# Two waves that run round the hem at their own pace, so it never quite repeats.
		var wide := wave * (sin(time * 1.9 - 2.0 * angle) + 0.6 * sin(time * 1.3 + angle))
		# Coming down, the robe opens like a bell.
		wide += 0.07 * maxf(_hem.pull.y, 0.0)
		var shift := out * wide + Vector3(_hem.pull.x, 0, _hem.pull.z) * HEM_DRAG
		# What stays behind also lifts, and never goes into the floor.
		shift.y = maxf(0.0, shift.dot(out)) * 0.35 + wave * floating * sin(time * 2.2 - 3.0 * angle)
		_shift(_robe, "hem_%d" % i, shift)
	# The scarf rides up and down round the neck.
	_scarf.position = _scarf_at + Vector3(0, 0.006 * sin(time * 2.3 - 0.5) + 0.03 * clampf(_tails.pull.y, -0.3, 1.0), 0)
	var lift := maxf(-_tails.pull.z, 0.0) + 0.6 * maxf(_tails.pull.y, 0.0) + 0.15 * floating
	# Ahead is the robe, so it goes there only a little.
	lift -= 0.12 * clampf(_tails.pull.z, 0.0, 1.0)
	for side in 2:
		for i in 3:
			var late := time * 2.1 - i * 0.9 - side * 1.4
			var up := 0.36 * lift + (0.05 + 0.035 * i) * (1.0 + floating) * sin(late)
			var aside := 0.3 * _tails.pull.x + (0.04 + 0.03 * i) * sin(late * 0.76 + 1.0)
			_turn(_scarf, "%s_%d" % [["left", "right"][side], i], Vector3(up, 0, aside))
	for i in 3:
		var bob := 0.3 * _tip.pull.y - 0.16 * _tip.pull.z + (0.03 + 0.03 * i) * sin(time * 2.3 - 0.8 - i * 0.8)
		var sway := -0.3 * _tip.pull.x + (0.02 + 0.03 * i) * sin(time * 1.5 - i * 0.7)
		_turn(_hood, "tip_%d" % i, Vector3(bob, sway, 0))


## Moves a bone from where it rests, in the space of the model.
static func _shift(skeleton: Skeleton3D, bone_name: String, by: Vector3) -> void:
	var bone := skeleton.find_bone(bone_name)
	var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone)).basis
	skeleton.set_bone_pose_position(bone, skeleton.get_bone_rest(bone).origin + parent.inverse() * by)


## Turns a bone from how it rests, round the axes of the model.
static func _turn(skeleton: Skeleton3D, bone_name: String, by: Vector3) -> void:
	var bone := skeleton.find_bone(bone_name)
	var rest := skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
	var turned := rest.inverse() * Quaternion.from_euler(by) * rest
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_rest(bone).basis.get_rotation_quaternion() * turned)
