class_name EnemyState
extends RefCounted
## One enemy in a room. Plain data: the behaviour lives in Rules.

enum Kind { GUARD, PATROL, HUNTER, BULL, RINGER, WARDEN }
## For the bull, CHASING means that its head is down: it charges next turn.
## For the Bell Ringer, that he sees the hero and rings. CALLED is on the way to where a noise sent it.
enum Mode { CALM, CHASING, LOST, CALLED }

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
## How many hits it still takes. Only a boss takes more than one.
var hits: int = 1
## How many more turns the bull is stuck after running into something. For the Bell Ringer, how
## many turns until his bell tolls.
var stuck: int = 0
## The Bell Ringer walks every other turn: whether he stood still in his last one.
var rested := false


## A boss takes several hits, and the gate without a plate opens when it is beaten.
func is_boss() -> bool:
	return kind == Kind.BULL or kind == Kind.RINGER or kind == Kind.WARDEN


## No dagger and no spike gets through the Warden's armour. Only a gate does, and with his last hit
## left there is none of it on him.
func is_armoured() -> bool:
	return kind == Kind.WARDEN and hits > 1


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
	other.hits = hits
	other.stuck = stuck
	other.rested = rested
	return other
