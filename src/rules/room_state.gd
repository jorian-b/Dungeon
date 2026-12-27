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
## The gates that broke on the Warden's armour, which never shut again. A set that does change, so
## whoever adds to it makes a new one.
var broken: Dictionary = {}
## Tiles of crust over lava, with how many times someone can step off them before they melt away: 1 or 2. `cracked` has
## the ones of 2 that were stepped off once. `molten` has the ones that are open lava: nobody can go there, but
## everyone sees across. Those two sets change, so whoever adds to one makes a new one.
var crust: Dictionary = {}
var cracked: Dictionary = {}
var molten: Dictionary = {}
## Dividers: what stands between two tiles, not on one. Sets too, keyed by `between`. A wall
## there is always shut. A gate opens and shuts with the other gates.
var fences: Dictionary = {}
var fence_gates: Dictionary = {}
var exit: Vector2i
## The tile the hero came in on, by the door. Others can come in there too.
var entry: Vector2i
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
## Enemies that looked to all sides in the last turn: id to the way they faced when they began.
var looked: Dictionary = {}
## Set by Rules.turn_without_hero: 1 for every tile on which the hero would have been part of
## the last turn. Like the three above it tells of that turn only, so a copy does not have it.
var asked := PackedByteArray()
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


## How often an ability can still be used.
func uses(kind: HeroAction.Kind) -> int:
	match kind:
		HeroAction.Kind.SHADOW_STEP:
			return shadow_steps
		HeroAction.Kind.DISTRACT:
			return distracts
		HeroAction.Kind.NOISE:
			return noises
	return 0


## Leaves out `beaten`, `hurt` and `looked`, which only describe the turn that led here.
func copy() -> RoomState:
	var other := with_hero(hero)
	other.enemies = []
	for enemy in enemies:
		other.enemies.append(enemy.copy())
	return other


## The same state with the hero on another tile, for a search that keeps states apart from where
## the hero is. The enemies are not copied: like every state, it is not to be changed.
func with_hero(tile: Vector2i) -> RoomState:
	var other := RoomState.new()
	other.size = size
	other.walls = walls
	other.spikes = spikes
	other.plates = plates
	other.gates = gates
	other.broken = broken
	other.crust = crust
	other.cracked = cracked
	other.molten = molten
	other.fences = fences
	other.fence_gates = fence_gates
	other.exit = exit
	other.entry = entry
	other.hero = tile
	other.hero_id = hero_id
	other.stride = stride
	other.enemies = enemies
	other.turn = turn
	other.shadow_steps = shadow_steps
	other.distracts = distracts
	other.noises = noises
	other.kit = kit
	other.distracted = distracted
	other.status = status
	other.caught_by = caught_by
	return other


## What key() tells, as numbers. Much quicker to make, for a search that makes it for every state
## it tries. Not for keeping: nothing promises it stays the same.
func code() -> PackedInt32Array:
	return PackedInt32Array([hero.x, hero.y]) + code_of_world()


## The code without where the hero is.
func code_of_world() -> PackedInt32Array:
	var parts := PackedInt32Array([stride, status, shadow_steps, distracts, distracted, noises,
		spike_phase() if not spikes.is_empty() else 0, _broken_code()])
	parts.append_array(_crust_code())


	for enemy in enemies:
		parts.append(enemy.id)
		parts.append(enemy.pos.x)
		parts.append(enemy.pos.y)
		# A way to look is one step, or none: -4 to 4.
		parts.append(enemy.facing.x * 3 + enemy.facing.y)
		parts.append(enemy.mode)
		if enemy.mode != EnemyState.Mode.CALM:
			parts.append(enemy.target.x)
			parts.append(enemy.target.y)
			parts.append(enemy.heading.x * 3 + enemy.heading.y)
		if enemy.is_boss():
			parts.append(enemy.hits)
			parts.append(enemy.stuck)
			parts.append(enemy.post_facing.x * 3 + enemy.post_facing.y)
		if distracted > 0:
			parts.append(enemy.facing_before.x * 3 + enemy.facing_before.y)
	return parts


## Which gates are broken, as one number, in whatever order they broke.
func _broken_code() -> int:
	var code := 0
	if not broken.is_empty():
		var bit := 1
		for gate: Vector2i in gates:
			if broken.has(gate):
				code += bit
			bit *= 2
	return code


## How far gone the crust is, as numbers that each tell of 15 tiles of it. A large room can have more
## than fit in one.
func _crust_code() -> PackedInt32Array:
	var code := PackedInt32Array()
	var index := 0
	for tile: Vector2i in crust:
		if index % 15 == 0:
			code.append(0)
		code[-1] |= (2 if molten.has(tile) else 1 if cracked.has(tile) else 0) << (index % 15 * 2)
		index += 1
	return code


## Two states with the same key play out the same way from here on. It leaves out what no longer
## matters, so the solver has fewer states to try.
func key() -> String:
	var parts := [hero, stride, status, shadow_steps, distracts, distracted, noises]
	if not spikes.is_empty():
		parts.append(spike_phase())
	if not broken.is_empty():
		parts.append([_broken_code()])
	if not crust.is_empty():
		parts.append(_crust_code())
	for enemy in enemies:
		parts.append_array([enemy.id, enemy.pos, enemy.facing, enemy.mode])
		if enemy.mode != EnemyState.Mode.CALM:
			parts.append_array([enemy.target, enemy.heading])
		if enemy.is_boss():
			parts.append_array([enemy.hits, enemy.stuck, enemy.post_facing])
		if distracted > 0:
			parts.append(enemy.facing_before)
	return str(parts)
