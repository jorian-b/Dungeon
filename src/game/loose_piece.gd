class_name LoosePiece
extends Node3D
## Something that was knocked off and flies through the room: it falls, bounces on the floor and
## off the walls round the room, rolls out, lies there a moment and is gone. Not real physics,
## and only for show: nothing in the game knows it is there.

const GRAVITY := 9.0
const BOUNCE := 0.45
const WALL_BOUNCE := 0.6
## How long it is there, and how much of that it takes to shrink away at the end.
const LIFE := 2.1
const SHRINK := 0.25

var velocity := Vector3.ZERO
## Round which line it tumbles, and how fast.
var spin := Vector3.ZERO
## How far the room reaches from its middle to each side. Zero: no walls to bounce off.
var room := Vector2.ZERO
## How high its middle is when it lies on the floor, and how far it stays from a wall.
var radius := 0.1
var _age := 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
		return
	velocity.y -= GRAVITY * delta
	position += velocity * delta
	if position.y < radius:
		position.y = radius
		if velocity.y < -0.8:
			# A bounce takes speed out of everything.
			velocity = Vector3(velocity.x * 0.7, -velocity.y * BOUNCE, velocity.z * 0.7)
			spin *= 0.65
		else:
			# It slides and rolls out.
			velocity = Vector3(velocity.x, 0, velocity.z).lerp(Vector3.ZERO, minf(5.0 * delta, 1.0))
			spin = spin.lerp(Vector3.ZERO, minf(6.0 * delta, 1.0))
	if room != Vector2.ZERO:
		if absf(position.x) > room.x - radius:
			position.x = signf(position.x) * (room.x - radius)
			velocity.x *= -WALL_BOUNCE
		if absf(position.z) > room.y - radius:
			position.z = signf(position.z) * (room.y - radius)
			velocity.z *= -WALL_BOUNCE
	if spin.length() > 0.01:
		rotate(spin.normalized(), spin.length() * delta)
	scale = Vector3.ONE * clampf((LIFE - _age) / SHRINK, 0.01, 1.0)
