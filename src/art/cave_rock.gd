class_name CaveRock
extends RefCounted
## The walls of a room where the lava has hardened: nothing is cut or stacked there, all of it is one rough rock.
## It is a net over the tops of the walls, the outer wall round the room and all the faces between them. Where a
## point of the net lies goes by the look of the room and its place only, so that tiles made apart fit together.

const FACE := Color("4d4a63")
const TOP := Color("6b6880")
## Four cells to a tile, and two narrow ones over the outer wall.
const CELLS := 4
const RIM := 0.13
## Where the net lies over the height of a wall, and how far a wall's edge draws back from the edge of its tile.
const OVER := 0.045
const BACK_OFF := 0.05
## The gap in the outer wall for whoever comes in.
const GAP := 0.36
## The mouth of the way out: half as wide as this at its foot, and this high.
const MOUTH_HALF := 0.33
const MOUTH_HIGH := 1.02

var _kit: MeshKit
var _room: RoomState
var _look: int
var _far: Vector2i


func _init(kit: MeshKit, room: RoomState, look: int) -> void:
	_kit = kit
	_room = room
	_look = look
	_far = room.size * CELLS


## A wall tile: its top, and a face at every side where it stands free.
func add_wall(tile: Vector2i) -> void:
	var top := DungeonArt.wall_top(_room, tile)
	var first := tile * CELLS
	for x in CELLS:
		for z in CELLS:
			var at := first + Vector2i(x, z)
			_cell([_on_top(at, top), _on_top(at + Vector2i.RIGHT, top), _on_top(at + Vector2i.ONE, top), _on_top(at + Vector2i.DOWN, top)], TOP, at)
	# What is under the net, or the lava would shine through between it and the outer wall.
	var from := Vector2.ONE * -0.4
	var to := Vector2.ONE * 0.4
	for side: Vector2i in DungeonArt.SIDES:
		# On into the outer wall, but not into another tile: at an inner corner it would stick out there.
		var reach := 0.0 if not _solid(tile + side, top) else 0.5
		if not Rect2i(Vector2i.ZERO, _room.size).has_point(tile + side):
			reach = 0.6
		from = from.min(Vector2(side) * reach)
		to = to.max(Vector2(side) * reach)
	var middle := (from + to) / 2
	_kit.box(Vector3(to.x - from.x, top - 0.02, to.y - from.y), 0.0, FACE.darkened(0.2),
		CritterPlan.tile_center(tile, _room.size) + Vector3(middle.x, (top - 0.02) / 2 - 0.02, middle.y), Vector3.ZERO, 0.0)
	for side: Vector2i in DungeonArt.SIDES:
		if _solid(tile + side, top):
			continue
		var along := Vector2i(absi(side.y), absi(side.x))
		var start := first + (Vector2i(maxi(side.x, 0), maxi(side.y, 0)) * CELLS)
		for i in CELLS:
			_face(start + along * i, start + along * (i + 1), top, top)


## The outer wall, as one ring round the room.
func add_ring() -> void:
	var way_in := DungeonArt.entrance_side(_room)
	for x in range(-2, _far.x + 2):
		for z in range(-2, _far.y + 2):
			var inside := Rect2i(Vector2i.ZERO, _far).has_point(Vector2i(x, z))
			if inside or _in_gap(Vector2i(x, z), way_in):
				continue
			var at := Vector2i(x, z)
			_cell([_on_ring(at), _on_ring(at + Vector2i.RIGHT), _on_ring(at + Vector2i.ONE), _on_ring(at + Vector2i.DOWN)], TOP, at)
	for x in _far.x:
		if not _is_mouth(floori(x / float(CELLS))):
			_face(Vector2i(x, 0), Vector2i(x + 1, 0), DungeonArt.BACK_TOP, DungeonArt.BACK_TOP)
		if not _in_gap(Vector2i(x, _far.y), way_in):
			_face(Vector2i(x, _far.y), Vector2i(x + 1, _far.y), DungeonArt.WALL_TOP, DungeonArt.WALL_TOP)
	for x in range(-2, _far.x + 2):
		# What you see of it from outside.
		if not _in_gap(Vector2i(x, _far.y), way_in):
			_face(Vector2i(x, _far.y + 2), Vector2i(x + 1, _far.y + 2), DungeonArt.WALL_TOP, DungeonArt.WALL_TOP)
	for z in _far.y:
		for x: int in [0, _far.x]:
			if not _in_gap(Vector2i(x if x > 0 else -1, z), way_in):
				_face(Vector2i(x, z), Vector2i(x, z + 1), _ring_top(Vector2i(x, z)), _ring_top(Vector2i(x, z + 1)))
	if way_in != Vector2i.ZERO and way_in != Vector2i.UP:
		# Both ends at the gap.
		for end: int in [1, CELLS - 1]:
			var foot := _room.hero * CELLS + Vector2i(end, end)
			for i in 2:
				var a := Vector2i(foot.x, _far.y + i) if way_in == Vector2i.DOWN else Vector2i(_far.x + i if way_in.x > 0 else -1 - i, foot.y)
				var b := a + (Vector2i.DOWN if way_in == Vector2i.DOWN else Vector2i.RIGHT)
				var high: Array[Vector3] = [_on_ring(a), _on_ring(b)]
				_cell([high[0], high[1], Vector3(high[1].x, -0.1, high[1].z), Vector3(high[0].x, -0.1, high[0].z)], FACE, a + Vector2i(end, 77))


## The way out, or the way in through the back wall: a hole in the rock with a thick lip.
func add_mouth(tile: Vector2i) -> void:
	var rows := _rows(DungeonArt.BACK_TOP)
	var first := Vector2i(tile.x * CELLS, 0)
	var outer: Array[Vector3] = []
	for row in range(rows, 0, -1):
		outer.append(_on_face(first, row, DungeonArt.BACK_TOP))
	for x in CELLS + 1:
		outer.append(_on_face(first + Vector2i(x, 0), 0, DungeonArt.BACK_TOP))
	for row in range(1, rows + 1):
		outer.append(_on_face(first + Vector2i(CELLS, 0), row, DungeonArt.BACK_TOP))
	var middle := CritterPlan.tile_center(tile, _room.size) + Vector3(0, 0, -0.5)
	var lip: Array[Vector3] = []
	var throat: Array[Vector3] = []
	var end: Array[Vector3] = []
	var last := outer.size() - 1
	for i in outer.size():
		var part := i / float(last)
		var angle := PI * part
		# Upright at its foot, round at its top, and nowhere quite regular.
		var hole := Vector2(-signf(cos(angle)) * pow(absf(cos(angle)), 0.55) * MOUTH_HALF, pow(sin(angle), 0.75) * MOUTH_HIGH)
		var dice := _dice([tile, "mouth", i])
		var wild := 0.0 if i == 0 or i == last else 1.0
		hole += Vector2(dice.x * 0.06, dice.y * 0.09) * wild
		var wide := 1.24 + 0.16 * dice.z
		lip.append(middle + Vector3(hole.x * wide, maxf(hole.y * (1.09 + 0.05 * dice.z), -0.02), 0.085 + dice.x * 0.05))
		throat.append(middle + Vector3(hole.x, hole.y, -0.03))
		end.append(middle + Vector3(hole.x * 0.97, hole.y * 0.96, DungeonArt.DOOR_BACK + 0.5))
	for i in last:
		_cell([outer[i], outer[i + 1], lip[i + 1], lip[i]], FACE.lightened(0.05), Vector2i(i, 101))
		_cell([lip[i], lip[i + 1], throat[i + 1], throat[i]], FACE.darkened(0.25), Vector2i(i, 102), true)
		_cell([throat[i], throat[i + 1], end[i + 1], end[i]], Color.BLACK, Vector2i(i, 103), true)


## A rock that has grown up from the floor, in the place of a post with a light.
func add_spire(at: Vector3, high: float) -> void:
	var rings: Array[Array] = []
	for layer: Vector2 in [Vector2(0.115, 0.0), Vector2(0.085, 0.3), Vector2(0.062, 0.7), Vector2(0.05, 1.0)]:
		var ring: Array[Vector3] = []
		for i in 7:
			var dice := _dice([at.snappedf(0.01), layer, i])
			ring.append(at + Vector3.UP * high * layer.y + Vector3(sin(TAU * i / 7), 0, cos(TAU * i / 7)) * layer.x * (1.0 + 0.4 * dice.x))
		rings.append(ring)
	for i in rings.size() - 1:
		for k in 7:
			_cell([rings[i][k], rings[i][(k + 1) % 7], rings[i + 1][(k + 1) % 7], rings[i + 1][k]], TOP.lerp(FACE, 0.4), Vector2i(k, i), false, at + Vector3.UP * high * 0.5)
	for k in 7:
		_facet([rings[-1][k], rings[-1][(k + 1) % 7], at + Vector3.UP * (high + 0.005)], TOP, Vector3.UP, 0.0)


## Whether rock of this height goes on in this tile. Round the room it does.
func _solid(tile: Vector2i, top: float) -> bool:
	if tile.y >= _room.size.y:
		return top <= DungeonArt.WALL_TOP
	if not Rect2i(Vector2i.ZERO, _room.size).has_point(tile):
		return true
	return _room.walls.has(tile) and is_equal_approx(DungeonArt.wall_top(_room, tile), top)


func _is_mouth(column: int) -> bool:
	return _room.exit == Vector2i(column, 0) or (DungeonArt.entrance_side(_room) == Vector2i.UP and _room.hero.x == column)


## Whether this cell of the ring is where the hero comes in.
func _in_gap(at: Vector2i, way_in: Vector2i) -> bool:
	var from := _room.hero * CELLS
	if way_in == Vector2i.DOWN:
		return at.y >= _far.y and at.x > from.x and at.x < from.x + CELLS - 1
	if way_in == Vector2i.LEFT:
		return at.x < 0 and at.y > from.y and at.y < from.y + CELLS - 1
	if way_in == Vector2i.RIGHT:
		return at.x >= _far.x and at.y > from.y and at.y < from.y + CELLS - 1
	return false


## Three numbers from -0.5 to 0.5 that belong to this.
func _dice(of: Array) -> Vector3:
	var lot := hash([_look, of])
	return Vector3(lot & 1023, (lot >> 10) & 1023, (lot >> 20) & 1023) / 1023.0 - Vector3.ONE * 0.5


## Where a point of the net would lie if it were regular.
func _plain(at: Vector2i) -> Vector3:
	var place := Vector2.ZERO
	for axis in 2:
		var on := at[axis]
		var inside := clampi(on, 0, _far[axis])
		place[axis] = inside / float(CELLS) - _room.size[axis] / 2.0 + (on - inside) * RIM
	# Round the gap the net closes in on it.
	var way_in := DungeonArt.entrance_side(_room)
	var axis := 0 if way_in == Vector2i.DOWN else 1
	var out := at.y >= _far.y if way_in == Vector2i.DOWN else (at.x <= 0 if way_in == Vector2i.LEFT else at.x >= _far.x)
	if out and way_in != Vector2i.ZERO and way_in != Vector2i.UP:
		var spot := at[axis] - _room.hero[axis] * CELLS
		if spot == 1 or spot == CELLS - 1:
			place[axis] += (GAP - 0.25) * (-1.0 if spot == 1 else 1.0)
	return Vector3(place.x, 0, place.y)


## Which way the open side is at this point of an edge, or ZERO in the middle of rock.
func _open_side(at: Vector2i, top: float) -> Vector3:
	var open := Vector2.ZERO
	var is_open := false
	for x: int in ([at.x / CELLS - 1, at.x / CELLS] if posmod(at.x, CELLS) == 0 else [floori(at.x / float(CELLS))]):
		for z: int in ([at.y / CELLS - 1, at.y / CELLS] if posmod(at.y, CELLS) == 0 else [floori(at.y / float(CELLS))]):
			var way := Vector2(x + 0.5, z + 0.5) - Vector2(at) / CELLS
			if _solid(Vector2i(x, z), top):
				open -= way
			else:
				open += way
				is_open = true
	return Vector3(open.x, 0, open.y).normalized() if is_open else Vector3.ZERO


func _on_top(at: Vector2i, top: float) -> Vector3:
	var dice := _dice([at])
	var open := _open_side(at, top)
	var place := _plain(at) + Vector3(dice.x, 0, dice.y) * (0.05 if open != Vector3.ZERO else 0.14) - open * BACK_OFF
	place.y = top + OVER + dice.z * 0.04 - (0.05 if open != Vector3.ZERO else 0.0)
	return place


## How high the outer wall is here: it comes down from the back wall to the front one.
func _ring_top(at: Vector2i) -> float:
	if at.y <= 0:
		return DungeonArt.BACK_TOP
	if at.y >= _far.y:
		return DungeonArt.WALL_TOP
	var stays := DungeonArt.high_at_side(_room, -1 if at.x <= 0 else 1)
	var part := (at.y / float(CELLS) - stays) / maxf(_room.size.y - stays, 1.0)
	return lerpf(DungeonArt.BACK_TOP, DungeonArt.WALL_TOP, clampf(part, 0.0, 1.0))


func _on_ring(at: Vector2i) -> Vector3:
	var top := _ring_top(at)
	var place := _on_top(at.clamp(Vector2i.ZERO, _far), top) if at == at.clamp(Vector2i.ZERO, _far) else Vector3.INF
	if place.is_finite():
		return place
	var dice := _dice([at])
	place = _plain(at) + Vector3(dice.x, 0, dice.y) * 0.05
	place.y = top + OVER + dice.z * 0.04 - (0.04 if at.x in [-2, _far.x + 2] or at.y in [-2, _far.y + 2] else 0.0)
	return place


func _rows(top: float) -> int:
	return 5 if top > 0.9 else 2


## A point on the face under this point of an edge: row 0 is the edge itself, the last one the foot.
func _on_face(at: Vector2i, row: int, top: float) -> Vector3:
	var outside := at.y > _far.y
	var edge := _on_ring(at) if outside or at.x == 0 or at.x == _far.x or at.y == 0 or at.y == _far.y else _on_top(at, top)
	if row == 0:
		if at.y != 0 and not outside:
			edge = _on_top(at, top)
		return edge
	var rows := _rows(top)
	var open := Vector3.BACK if outside else _open_side(at, top)
	var dice := _dice([at, row])
	var place := _plain(at) + Vector3(dice.x, 0, 0) * (0.09 if open.x == 0.0 else 0.0) - open * (0.022 + dice.y * 0.045)
	var part := row / float(rows)
	place.y = -0.03 if row == rows else top * (1.0 - part) + dice.z * 0.07
	return place


func _face(a: Vector2i, b: Vector2i, top_a: float, top_b: float) -> void:
	var rows := _rows(maxf(top_a, top_b))
	for row in rows:
		# Darker towards its foot.
		_cell([_on_face(a, row, top_a), _on_face(b, row, top_b), _on_face(b, row + 1, top_b), _on_face(a, row + 1, top_a)],
			FACE.darkened(0.28 * row / rows), a * 3 + b + Vector2i(row, row * 7))


## A cell of the net, as two flat triangles. They are seen from the side of the camera, or `inward`, from inside a hole.
func _cell(corners: Array, color: Color, lot: Vector2i, inward := false, away_from := Vector3.INF) -> void:
	var middle: Vector3 = (corners[0] + corners[1] + corners[2] + corners[3]) / 4.0
	var out := Vector3(0, 0.75, 0.66)
	if away_from.is_finite():
		out = middle - away_from
		out.y = 0.05
	var dice := _dice([lot, "cell"])
	var turned := 1 if dice.x > 0.0 else 0
	for half in 2:
		var pick: Array = [[0, 1, 2], [0, 2, 3]][half] if turned == 0 else [[0, 1, 3], [1, 2, 3]][half]
		_facet([corners[pick[0]], corners[pick[1]], corners[pick[2]]], color, out, dice.y if half == 0 else dice.z, inward)


func _facet(corners: Array, color: Color, out: Vector3, lot: float, both := false) -> void:
	var normal: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	if normal == Vector3.ZERO:
		return
	if normal.dot(out) < 0.0:
		normal = -normal
	# Worn smooth: what is rough about it is its outline. You only just see that it goes up and down.
	var bright := 1.0 + 0.09 * (normal.dot(Vector3(-0.42, 0.62, 0.66)) - 0.62) + lot * 0.012
	var shade := Color(color.r * bright, color.g * bright, color.b * bright)
	var calm := out.normalized()
	_kit.facet(corners, normal, shade, calm)
	if both:
		_kit.facet(corners, -normal, shade, calm)
