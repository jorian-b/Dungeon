class_name Gait
extends RefCounted
## How a piece carries itself while it goes from tile to tile. What it wears decides that: a long coat sways, a tight
## hide leaps and a round bag squashes. `Heft` does the same for whoever rocks, `Flow` for cloth. Only for the eye: it
## leans and stretches but never turns, and it is over soon after the step.

enum Kind { NONE, SWAY, LEAP, SQUASH }

## At this many tiles a second it leans as far as it goes.
const FULL_SPEED := 5.0
## Further than this in one frame is no movement: it was put somewhere else.
const JUMP := 0.75
const STEP := 1.0 / 120.0
## Slower than this it stands still.
const STILL := 0.3
## How far a coat swings to the side, and how far it leans ahead, in radians.
const SWING := 0.17
const COAT_LEAN := 0.07
## How far a leap leans ahead, how high it goes and how long it stretches.
const LEAP_LEAN := 0.3
const LEAP_HIGH := 0.13
const LEAP_LONG := 0.1
## How much taller a round bag gets as it goes, and how hard it comes down.
const BAG_TALL := 0.1
const BAG_THUD := 4.2
const LEAP_THUD := 2.4
## How stiff the lean and the stretch are, and how fast they die out.
const LEAN_SPRING := {Kind.SWAY: Vector2(210, 13), Kind.LEAP: Vector2(700, 40), Kind.SQUASH: Vector2(400, 26)}
const TALL_SPRING := {Kind.SWAY: Vector2(400, 40), Kind.LEAP: Vector2(520, 24), Kind.SQUASH: Vector2(430, 15)}

var kind: Kind

## To its left and ahead, in radians.
var _lean := Vector2.ZERO
var _lean_speed := Vector2.ZERO
## How much taller it is than at rest, and how far off the floor.
var _tall := 0.0
var _tall_speed := 0.0
var _high := 0.0
var _side := 1.0
var _going := false
var _before := Vector3.INF


func _init(which: Kind) -> void:
	kind = which


## `at` is where it stands in the room. Returns how it holds itself there.
func advance(delta: float, at: Transform3D) -> Transform3D:
	var moved := Vector3.ZERO if _before == Vector3.INF else at.origin - _before
	_before = at.origin
	moved.y = 0.0
	var way := Vector2.ZERO
	if moved.length() < JUMP and delta > 0.0:
		var ahead := at.basis.orthonormalized().inverse() * moved / delta / FULL_SPEED
		way = Vector2(ahead.x, ahead.z).limit_length(1.0)
	var goes := way.length() > STILL
	if goes and not _going:
		# To the other side with every step.
		_side = -_side
	elif _going and not goes:
		_tall_speed -= {Kind.SWAY: 0.6, Kind.LEAP: LEAP_THUD, Kind.SQUASH: BAG_THUD}[kind]
	_going = goes
	var target := Vector2.ZERO
	var tall := 0.0
	var high := 0.0
	match kind:
		Kind.SWAY: target = way * COAT_LEAN + (Vector2(_side * SWING, 0) if goes else Vector2.ZERO)
		Kind.LEAP:
			target = way * LEAP_LEAN
			tall = LEAP_LONG * way.length()
			high = LEAP_HIGH * way.length()
		Kind.SQUASH:
			target = way * 0.1
			tall = BAG_TALL * way.length()
			high = 0.05 * way.length()
	# Small steps, or a slow frame would make the springs explode.
	var steps := clampi(ceili(delta / STEP), 1, 24)
	var step := minf(delta / steps, STEP)
	for i in steps:
		_lean_speed += ((target - _lean) * LEAN_SPRING[kind].x - _lean_speed * LEAN_SPRING[kind].y) * step
		_lean += _lean_speed * step
		_tall_speed += ((tall - _tall) * TALL_SPRING[kind].x - _tall_speed * TALL_SPRING[kind].y) * step
		_tall += _tall_speed * step
		_high = move_toward(_high, high, step * 2.2)
	if not goes and _lean.length() < 0.0005 and absf(_tall) < 0.0005 and _high == 0.0:
		return Transform3D.IDENTITY
	var up := clampf(1.0 + _tall, 0.75, 1.25)
	# As much thinner as it is taller.
	var stretched := Basis.from_scale(Vector3(1.0 / sqrt(up), up, 1.0 / sqrt(up)))
	return Transform3D(Basis.IDENTITY, Vector3(0, _high, 0)) * Heft.on_edge(_lean) * Transform3D(stretched, Vector3.ZERO)


## It turned round on the spot: the coat swings out after it, the bag wobbles.
func turned(way: float) -> void:
	match kind:
		Kind.SWAY: _lean_speed.x += 1.9 * signf(way)
		Kind.SQUASH: _tall_speed -= BAG_THUD * 0.5
