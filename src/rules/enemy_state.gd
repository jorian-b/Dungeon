class_name EnemyState
extends RefCounted
## One enemy in a room. Plain data: the behaviour lives in Rules.

enum Kind { GUARD, PATROL, HUNTER }
enum Mode { CALM, CHASING, LOST }

var id: int
var kind: Kind
var pos: Vector2i
var facing: Vector2i
## The way it looked before a distraction, and looks again when that wears off.
var facing_before: Vector2i
var mode: Mode = Mode.CALM
## Where a hunter last saw the hero.
var target: Vector2i
## The way a hunter saw the hero leave that tile, or ZERO if it did not see.
var heading: Vector2i
## Where a hunter belongs, and which way it looks there.
var post: Vector2i
var post_facing: Vector2i


func copy() -> EnemyState:
	var other := EnemyState.new()
	other.id = id
	other.kind = kind
	other.pos = pos
	other.facing = facing
	other.facing_before = facing_before
	other.mode = mode
	other.target = target
	other.heading = heading
	other.post = post
	other.post_facing = post_facing
	return other
