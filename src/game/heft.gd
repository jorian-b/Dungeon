class_name Heft
extends RefCounted
## Makes the guard and the Warden move like heavy chess pieces. They tip onto the edge of their foot as they go, come
## down flat, rock back once and stand still. What they carry jolts a moment later. Only for the eye.

## How wide the foot is that he rocks on.
const FOOT := 0.3
## How far he tips at full speed, in radians, and at how many tiles a second that is.
const TIP := 0.24
const FULL_SPEED := 5.0
## Further than this in one frame is no movement: he was put somewhere else.
const JUMP := 0.75
const STEP := 1.0 / 120.0
## He falls back fast and is still again after about a third of a second.
const STIFF := 520.0
const DAMP := 19.0
const JOLT_STIFF := 420.0
const JOLT_DAMP := 13.0
## How hard he has to come down to jolt what he carries, and how much of that it takes over.
const THUD := 1.2
const JOLT := 0.12

## How far what he carries hangs below its place, in tiles. Above it when below zero.
var jolt := 0.0

## How far he leans: to his left and ahead, in radians.
var _lean := Vector2.ZERO
var _foot := FOOT
var _tip := TIP
var _speed := Vector2.ZERO
var _jolt_speed := 0.0
var _before := Vector3.INF


## `weight` is 1 for the guard. The heavier, the wider his foot and the less he tips.
func _init(weight := 1.0) -> void:
	_foot = FOOT * weight
	_tip = TIP / weight


## `at` is where he stands in the room. Returns how he leans there.
func advance(delta: float, at: Transform3D) -> Transform3D:
	var moved := Vector3.ZERO if _before == Vector3.INF else at.origin - _before
	_before = at.origin
	var target := Vector2.ZERO
	moved.y = 0.0
	if moved.length() < JUMP and delta > 0.0:
		var way := at.basis.orthonormalized().inverse() * moved / delta / FULL_SPEED
		target = Vector2(way.x, way.z).limit_length(1.0) * _tip
	# Small steps, or a slow frame would make the spring explode.
	var steps := clampi(ceili(delta / STEP), 1, 24)
	var step := minf(delta / steps, STEP)
	for i in steps:
		var was := _lean
		_speed += ((target - _lean) * STIFF - _speed * DAMP) * step
		_lean += _speed * step
		# Through the middle: that is when the foot comes down flat.
		if was.dot(_lean) < 0.0 and _speed.length() > THUD:
			_jolt_speed += _speed.length() * JOLT
		_jolt_speed += (-jolt * JOLT_STIFF - _jolt_speed * JOLT_DAMP) * step
		jolt += _jolt_speed * step
	return on_edge(_lean, _foot)


## How far his middle comes up when he leans this far over that edge.
func lifted(lean: float) -> float:
	return _foot * sin(absf(lean))


## Leans back onto the edge of his foot and drops again, as when he turns on the spot.
func rock() -> void:
	_speed.y -= 6.5


## Leaning that way over the edge of the foot, so that nothing of him goes into the floor.
static func on_edge(lean: Vector2, foot := FOOT) -> Transform3D:
	if lean.length() < 0.0005:
		return Transform3D.IDENTITY
	var way := Vector3(lean.x, 0, lean.y).normalized()
	var turned := Basis(Vector3.UP.cross(way), lean.length())
	return Transform3D(turned, way * foot - turned * (way * foot))
