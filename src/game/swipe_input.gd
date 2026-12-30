class_name SwipeInput
extends RefCounted
## Tells swipes and taps apart.

const MIN_SWIPE := 40.0
## While the finger is still down it takes a little more to be sure: this far, and this much more one way than the other.
const SURE_SWIPE := 60.0
const SURE_RATIO := 1.6
## A touch that begins this close to the edge of the screen may be a gesture of the phone, such as going back.
const EDGE := 70.0


## The direction of the swipe, or ZERO if the finger barely moved (a tap).
static func classify(from: Vector2, to: Vector2) -> Vector2i:
	var moved := to - from
	if moved.length() < MIN_SWIPE:
		return Vector2i.ZERO
	if absf(moved.x) > absf(moved.y):
		return Vector2i.RIGHT if moved.x > 0 else Vector2i.LEFT
	return Vector2i.DOWN if moved.y > 0 else Vector2i.UP


## The direction of a swipe that is still going on, or ZERO as long as it is not clear yet.
static func sure(from: Vector2, to: Vector2, screen: Rect2) -> Vector2i:
	var moved := (to - from).abs()
	if moved.length() < SURE_SWIPE or not screen.grow(-EDGE).has_point(from):
		return Vector2i.ZERO
	if maxf(moved.x, moved.y) < SURE_RATIO * minf(moved.x, moved.y):
		return Vector2i.ZERO
	return classify(from, to)
