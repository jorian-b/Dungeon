class_name SwipeInput
extends RefCounted
## Tells swipes and taps apart.

const MIN_SWIPE := 40.0


## The direction of the swipe, or ZERO if the finger barely moved (a tap).
static func classify(from: Vector2, to: Vector2) -> Vector2i:
	var moved := to - from
	if moved.length() < MIN_SWIPE:
		return Vector2i.ZERO
	if absf(moved.x) > absf(moved.y):
		return Vector2i.RIGHT if moved.x > 0 else Vector2i.LEFT
	return Vector2i.DOWN if moved.y > 0 else Vector2i.UP
