class_name CritterPlan
extends RefCounted
## Decides where the small creatures of a room live. No nodes, so it can be tested.
## The same room always gets the same plan. Nothing here ever sets foot on the floor.

const MOST_CREVICES := 3
const MOST_WALL_BEETLES := 2

## Wall tiles with a crevice at the foot of their front face.
var crevices: Array[Vector2i] = []
## Closed loops for beetles, as points in room space (the space DungeonArt builds in).
var beetle_routes: Array[PackedVector3Array] = []
## For each route, the way up from the surface it runs over.
var beetle_ups: Array[Vector3] = []
## Where the spider's thread hangs from the back wall, or Vector3.INF if there is no room for it.
var spider := Vector3.INF
## Near lava other animals live: the beetles glow, and there is a salamander and a slug. Where these two go round, or
## empty if there is no room for them, and the way up from the surface they are on.
var on_lava := false
var salamander_route := PackedVector3Array()
var salamander_up := Vector3.UP
var slug_route := PackedVector3Array()


## No beetle runs over the wall tiles that are `taken`. Near lava other animals live.
static func make(room: RoomState, taken := {}, by_lava := false) -> CritterPlan:
	var plan := CritterPlan.new()
	plan.on_lava = by_lava
	var walls: Array[Vector2i] = []
	walls.assign(room.walls.keys())
	walls.sort()
	var random := RandomNumberGenerator.new()
	random.seed = DungeonArt.look(room)

	var facing_floor := walls.filter(func(tile: Vector2i) -> bool:
		var below := tile + Vector2i.DOWN
		return below.y < room.size.y and not room.walls.has(below) and below != room.exit)
	shuffle(facing_floor, random)
	# No mouse lives in the hot rock.
	plan.crevices.assign(facing_floor.slice(0, 0 if by_lava else clampi(ceili(facing_floor.size() / 3.0), 0, MOST_CREVICES)))
	plan.crevices.sort()

	var tops := walls.filter(func(tile: Vector2i) -> bool: return not taken.has(tile))
	shuffle(tops, random)
	for i in mini(tops.size(), MOST_WALL_BEETLES + (1 if by_lava else 0)):
		var tile: Vector2i = tops[i]
		var at := tile_center(tile, room.size) + Vector3(0, DungeonArt.wall_top(room, tile) + (0.075 if by_lava else 0.085), 0)
		if by_lava and i == 0:
			plan.slug_route = _loop(at, Vector3(0.26, 0, 0), Vector3(0, 0, 0.24))
		elif by_lava and i == 1:
			plan.salamander_route = _loop(at, Vector3(0.28, 0, 0), Vector3(0, 0, 0.26))
		else:
			plan._add_route(at, Vector3(0.3, 0, 0), Vector3(0, 0, 0.3), Vector3.UP)

	# The back wall, away from the doorway and the torches.
	var lit := DungeonArt.torch_spots(room)
	var columns: Array[int] = []
	for x in room.size.x:
		var middle := tile_center(Vector2i(x, 0), room.size).x
		var by_torch := lit.any(func(spot: Vector3) -> bool: return spot.z < -room.size.y / 2.0 + 0.1 and absf(spot.x - middle) < 0.9)
		# Tall wall tiles in the first row stand in front of it.
		var covered := room.walls.has(Vector2i(x, 0))
		if absi(x - room.exit.x) >= 2 and not by_torch and not covered:
			columns.append(x)
	shuffle(columns, random)
	var face := -room.size.y / 2.0 + 0.012
	if columns.size() > 0 and by_lava:
		# You see it best there.
		plan.salamander_route = _loop(Vector3(tile_center(Vector2i(columns[0], 0), room.size).x, 0.68, face), Vector3(0.3, 0, 0), Vector3(0, 0.14, 0))
		plan.salamander_up = Vector3.BACK
	elif columns.size() > 0:
		var x := tile_center(Vector2i(columns[0], 0), room.size).x
		plan.spider = Vector3(x, DungeonArt.BACK_TOP - 0.06, face + 0.07)
	if columns.size() > 1:
		var x := tile_center(Vector2i(columns[1], 0), room.size).x
		# Low enough to stay clear of a cobweb in the corner above.
		plan._add_route(Vector3(x, 0.64, face), Vector3(0.3, 0, 0), Vector3(0, 0.12, 0), Vector3.BACK)
	return plan


static func tile_center(tile: Vector2i, size: Vector2i) -> Vector3:
	return Vector3(tile.x - (size.x - 1) / 2.0, 0, tile.y - (size.y - 1) / 2.0)


## The middle of the hole in the front of this wall, a little left or right of centre.
static func crevice_center(tile: Vector2i, size: Vector2i) -> Vector3:
	return tile_center(tile, size) + Vector3((posmod(hash(tile), 3) - 1) * 0.2, 0.06, 0.5)


func _add_route(middle: Vector3, right: Vector3, forward: Vector3, up: Vector3) -> void:
	beetle_routes.append(_loop(middle, right, forward))
	beetle_ups.append(up)


static func _loop(middle: Vector3, right: Vector3, forward: Vector3) -> PackedVector3Array:
	return PackedVector3Array([middle - right - forward, middle + right - forward,
		middle + right + forward, middle - right + forward])


static func shuffle(items: Array, random: RandomNumberGenerator) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := random.randi_range(0, i)
		var kept: Variant = items[i]
		items[i] = items[j]
		items[j] = kept
