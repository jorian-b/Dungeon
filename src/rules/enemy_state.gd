class_name EnemyState
extends RefCounted
## One enemy in a room. Plain data: the behaviour lives in Rules.

enum Kind { GUARD, PATROL, HUNTER }
enum Mode { CALM, CHASING, LOST }

var id: int
var kind: Kind
var pos: Vector2i
var facing: Vector2i
var mode: Mode = Mode.CALM
## Where a hunter last saw the hero.
var target: Vector2i


func copy() -> EnemyState:
	var other := EnemyState.new()
	other.id = id
	other.kind = kind
	other.pos = pos
	other.facing = facing
	other.mode = mode
	other.target = target
	return other
