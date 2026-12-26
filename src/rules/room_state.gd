class_name RoomState
extends RefCounted
## Everything that is true about a room at one moment.

enum Status { PLAYING, WON, DEAD }
## Only flat spikes are safe to step on. With the tips showing they rise that same turn.
enum Spikes { FLAT, TIPS, UP }

var size: Vector2i
## Used as sets, keyed by Vector2i. They never change, so copies share them.
var walls: Dictionary = {}
var spikes: Dictionary = {}
## Every gate is open while someone stands on any plate. Who stands where says it all, so whether
## a gate is open is not kept here: see Rules.is_closed.
var plates: Dictionary = {}
var gates: Dictionary = {}
## Dividers: what stands between two tiles, not on one. Sets too, keyed by `between`. A wall
## there is always shut. A gate opens and shuts with the other gates.
var fences: Dictionary = {}
var fence_gates: Dictionary = {}
var exit: Vector2i
var hero: Vector2i
## Who the hero is, from Heroes. What that changes is in the fields for its traits.
var hero_id := "rogue"
## How many tiles the hero moves at once: 1 for the rogue.
var stride: int = 1
var enemies: Array[EnemyState] = []
## Enemies beaten in the last turn: id to the tile where it happened.
var beaten: Dictionary = {}
## Enemies that took a hit in the last turn and are still up: id to the tile where it happened.
var hurt: Dictionary = {}
var turn: int = 0
## Ability uses left.
var shadow_steps: int = 0
var distracts: int = 0
var noises: int = 0
## How many shadow steps, distracts and noises the room started with. A hit on the Bell Ringer gives them
## back. It never changes within a room, so key() leaves it out.
var kit := Vector3i.ZERO
## How many more enemy turns the distraction lasts. Everyone looks back at the end of the last one.
var distracted: int = 0
var status: Status = Status.PLAYING
## The enemy that caught the hero. -1 if nobody did, or if it was the spikes.
var caught_by: int = -1


## Names the edge between two tiles that lie next to each other: the tile on the left or above,
## and 0 for the edge on its right or 1 for the one below it.
static func between(a: Vector2i, b: Vector2i) -> Vector3i:
	return Vector3i(mini(a.x, b.x), mini(a.y, b.y), 0 if a.y == b.y else 1)


func spike_phase() -> Spikes:
	return (turn % Spikes.size()) as Spikes


func spikes_up() -> bool:
	return spike_phase() == Spikes.UP


## Leaves out `beaten` and `hurt`, which only describe the turn that led here.
func copy() -> RoomState:
	var other := RoomState.new()
	other.size = size
	other.walls = walls
	other.spikes = spikes
	other.plates = plates
	other.gates = gates
	other.fences = fences
	other.fence_gates = fence_gates
	other.exit = exit
	other.hero = hero
	other.hero_id = hero_id
	other.stride = stride
	for enemy in enemies:
		other.enemies.append(enemy.copy())
	other.turn = turn
	other.shadow_steps = shadow_steps
	other.distracts = distracts
	other.noises = noises
	other.kit = kit
	other.distracted = distracted
	other.status = status
	other.caught_by = caught_by
	return other


## Two states with the same key play out the same way from here on. It leaves out what no longer
## matters, so the solver has fewer states to try.
func key() -> String:
	var parts := [hero, stride, status, shadow_steps, distracts, distracted, noises]
	if not spikes.is_empty():
		parts.append(spike_phase())
	for enemy in enemies:
		parts.append_array([enemy.id, enemy.pos, enemy.facing, enemy.mode])
		if enemy.mode != EnemyState.Mode.CALM:
			parts.append_array([enemy.target, enemy.heading])
		if enemy.is_boss():
			parts.append_array([enemy.hits, enemy.stuck, enemy.post_facing])
		if distracted > 0:
			parts.append(enemy.facing_before)
	return str(parts)
