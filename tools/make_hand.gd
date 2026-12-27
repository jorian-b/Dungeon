extends SceneTree
## Models src/art/pointing_hand.res, the hand of the tutorials. The shape is our own: a rounded slab
## for the palm and tapered limbs for the thumb and the fingers. Each is told by how far a point is
## from its skin. They melt softly into the palm and only a little into each other, so that a groove
## stays between them. Run it after changing the shape, and run --import after it. It takes about
## ten seconds.
##
## The hand points to -z with its back up and the thumb on the left. The fingertip is about 0.65
## from the wrist, which TutorialHand fades out.

const TO := "res://src/art/pointing_hand.res"
## The size of the cells the skin is found in, and the box they fill.
const CELL := 0.0082
const FROM := Vector3(-0.205, -0.215, -0.478)
const TILL := Vector3(0.175, 0.1, 0.33)
## Cells are first looked at in blocks of this many each way: far from the skin, one look is enough.
const BLOCK := 4
## The most triangles the hand may have. The fine skin is thinned out by halves until it has no
## more, so with a smaller cell it can suddenly have half as many.
const MOST := 5200
## What lies behind this is never seen.
const WRIST_END := 0.31
## How far the hand is tilted when it presses.
const TILT := -0.34

## The palm is a slab with round edges. Its half width and its thickness change from the knuckles
## to the wrist.
const PALM_ROUND := 0.06
const PALM_X := 0.004
## Where the palm ends at the knuckles: further back towards the little finger, in a curve. And how
## much tighter than its other edges that end is rounded.
const PALM_FRONT := Vector3(-0.158, 0.26, 1.8)
const FRONT_TIGHT := 1.8
## How much the back of the hand drops towards the thumb and towards the little finger.
const PALM_ARCH := Vector2(0.3, 3.0)
## How much higher the back of the hand is at the knuckles, so that no knuckle stands out above it.
const PALM_LIFT := 0.007
## How much thinner the palm gets towards its sides, from below.
const PALM_THIN := 0.8

## Each limb: points with the thickness there as the fourth number.
## The thumb starts in the wrist, as the ball of the thumb.
const THUMB: Array[Vector4] = [Vector4(-0.045, -0.012, 0.33, 0.04), Vector4(-0.07, -0.03, 0.16, 0.046),
	Vector4(-0.099, -0.041, 0.111, 0.044), Vector4(-0.12, -0.05, 0.063, 0.042), Vector4(-0.136, -0.058, 0.016, 0.04),
	Vector4(-0.144, -0.064, -0.03, 0.038), Vector4(-0.146, -0.067, -0.108, 0.032), Vector4(-0.07, -0.065, -0.218, 0.026)]
const INDEX: Array[Vector4] = [Vector4(-0.098, -0.009, -0.15, 0.033), Vector4(-0.099, -0.029, -0.27, 0.031),
	Vector4(-0.1, -0.055, -0.365, 0.0285), Vector4(-0.1, -0.077, -0.432, 0.026)]
## The other fingers, from the middle finger on: down from the knuckle and back into the palm, and
## towards each other at the tips, so that they touch all the way.
const CURLED: Array[Array] = [
	[Vector4(-0.014, -0.011, -0.145, 0.031), Vector4(-0.014, -0.1, -0.19, 0.03), Vector4(-0.014, -0.158, -0.128, 0.027), Vector4(-0.014, -0.129, -0.06, 0.024)],
	[Vector4(0.051, -0.014, -0.122, 0.029), Vector4(0.048, -0.102, -0.158, 0.028), Vector4(0.042, -0.153, -0.1, 0.0255), Vector4(0.036, -0.124, -0.038, 0.023)],
	[Vector4(0.099, -0.034, -0.092, 0.026), Vector4(0.098, -0.104, -0.122, 0.025), Vector4(0.092, -0.145, -0.072, 0.023), Vector4(0.081, -0.116, -0.02, 0.02)],
]
## They are this much wider than thick.
const WIDE := 1.15
## A ridge through the knuckles, so that the back of the hand ends in one round edge.
const KNUCKLES: Array[Vector4] = [Vector4(-0.098, -0.014, -0.148, 0.029), Vector4(-0.014, -0.015, -0.145, 0.028),
	Vector4(0.051, -0.019, -0.122, 0.026), Vector4(0.099, -0.038, -0.092, 0.023)]
## The flesh between the thumb and the index finger.
const WEB: Array[Vector4] = [Vector4(-0.106, -0.022, -0.145, 0.03), Vector4(-0.112, -0.045, -0.05, 0.034),
	Vector4(-0.09, -0.04, 0.06, 0.03)]
## The flesh of the palm under the knuckles, which fills the hollow of each curled finger.
const PADS: Array[Vector4] = [Vector4(-0.03, -0.085, -0.105, 0.03), Vector4(0.05, -0.085, -0.085, 0.03),
	Vector4(0.1, -0.085, -0.066, 0.028)]

## How softly fingers run into each other, fingers into the palm at the knuckles, and the thumb into
## the palm at the wrist. A fingertip against the palm and the tip of the thumb run into it as
## little as fingers into each other. A soft join also swells where two skins lie in each other, so
## the knuckles lie a little under the back of the hand.
const SOFT_FINGERS := 0.014
const SOFT_PALM := 0.03
const SOFT_THENAR := 0.05
## On the back of the hand the join gets this hard, from so far to so far behind the palm's end.
const SOFT_BACK := 0.006
const BACK_FROM := Vector2(0.0, 0.04)
## How many degrees more than pressing each joint of the index finger bends to hang in a loose
## curve, from the knuckle on.
const BENDS: Array[float] = [2, 9, 5]


func _initialize() -> void:
	var surface := _thin_out(_find_surface())
	var points: PackedVector3Array = surface[0]
	var order: PackedInt32Array = surface[1]
	var normals: PackedVector3Array = surface[2]
	var tilt := Basis(Vector3.RIGHT, TILT)
	# The fingertip is the lowest point of the last part of the index finger.
	var touch := -1
	var lowest_other := INF
	for i in points.size():
		var height := (tilt * points[i]).y
		if points[i].z > INDEX[2].z:
			lowest_other = minf(lowest_other, height)
		elif touch < 0 or height < (tilt * points[touch]).y:
			touch = i
	var hanging := points.duplicate()
	var hanging_normals := normals.duplicate()
	for i in points.size():
		var turned := _hang(points[i])
		hanging[i] = turned * points[i]
		hanging_normals[i] = (turned.basis * normals[i]).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = _top_first(order, points, tilt)
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = hanging
	shape[Mesh.ARRAY_NORMAL] = hanging_normals
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Hanging")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [shape])
	mesh.set_meta("pressing", points[touch])
	mesh.set_meta("hanging", hanging[touch])
	print("%s, %d triangles: %s" % [TO, order.size() / 3, error_string(ResourceSaver.save(mesh, TO, ResourceSaver.FLAG_COMPRESS))])
	print("fingertip %s, the rest stays %.3f above the floor" % [points[touch], lowest_other - (tilt * points[touch]).y])
	quit()


## How far a point is from the skin: less than nothing inside.
func _away(at: Vector3) -> float:
	var fingers := _limb(at, INDEX)
	for finger: Array in CURLED:
		fingers = _melt(fingers, _limb(at, finger, WIDE), SOFT_FINGERS)
	var flesh := minf(minf(_limb(at, KNUCKLES), _limb(at, WEB)), _limb(at, PADS))
	# Behind the knuckles the back of the hand lies over the roots of the fingers, and a soft join
	# would swell there into a ridge with a shadow behind it. So there the join is hard.
	var back := smoothstep(BACK_FROM.x, BACK_FROM.y, at.z - _palm_front(at.x)) * smoothstep(-0.03, 0.0, at.y)
	var palm := _melt(_palm(at), flesh, lerpf(SOFT_PALM, SOFT_BACK, back))
	# The fingertips lie low, the knuckles high.
	var soft := lerpf(SOFT_FINGERS, SOFT_PALM, smoothstep(-0.09, -0.03, at.y))
	var hand := _melt(palm, fingers, lerpf(soft, SOFT_BACK, back))
	# The thumb is free from where it leaves the palm.
	return _melt(hand, _limb(at, THUMB), lerpf(SOFT_THENAR, SOFT_FINGERS, smoothstep(0.03, -0.06, at.z)))


## The palm and the wrist: a box with round edges, which is bent a little. So it is not quite how
## far the skin is, but near enough.
func _palm(at: Vector3) -> float:
	var half_width := lerpf(0.137, 0.097, smoothstep(-0.04, 0.22, at.z))
	var top := 0.032 + (at.z + 0.15) * 0.115 + PALM_LIFT * smoothstep(0.0, -0.12, at.z)
	var bottom := lerpf(-0.1, -0.04, smoothstep(0.02, 0.24, at.z)) - 0.012 * smoothstep(-0.12, 0.0, at.z)
	var x := at.x - PALM_X
	top -= x * x * (PALM_ARCH.y if x > 0.0 else PALM_ARCH.x)
	bottom += x * x * PALM_THIN
	var front := _palm_front(at.x)
	var out := Vector3(absf(x) - half_width, absf(at.y - (top + bottom) / 2) - (top - bottom) / 2,
		(front - at.z) * FRONT_TIGHT) + Vector3.ONE * PALM_ROUND
	return Vector3(maxf(out.x, 0.0), maxf(out.y, 0.0), maxf(out.z, 0.0)).length() \
		+ minf(maxf(out.x, maxf(out.y, out.z)), 0.0) - PALM_ROUND


## Where the palm ends at the knuckles.
func _palm_front(x: float) -> float:
	var across := clampf(x, -0.1, 0.11)
	return PALM_FRONT.x + PALM_FRONT.y * across + PALM_FRONT.z * across * across


## How far a point is from a limb: a row of round, tapered parts. `wide` makes it wider than thick.
func _limb(at: Vector3, points: Array, wide := 1.0) -> float:
	var nearest := INF
	for i in points.size() - 1:
		var from: Vector4 = points[i]
		var to: Vector4 = points[i + 1]
		var start := Vector3(from.x, from.y, from.z)
		var way := Vector3(to.x, to.y, to.z) - start
		var along := clampf((at - start).dot(way) / way.length_squared(), 0.0, 1.0)
		var off := at - (start + way * along)
		off.x /= wide
		nearest = minf(nearest, off.length() - lerpf(from.w, to.w, along))
	return nearest


## The nearest of two, rounded off where they are about as near.
static func _melt(a: float, b: float, soft: float) -> float:
	if a == INF:
		return b
	var close := maxf(soft - absf(a - b), 0.0) / soft
	return minf(a, b) - close * close * soft * 0.25


## The way in which the skin lies further: the way it faces.
func _slope(at: Vector3) -> Vector3:
	const STEP := 0.003
	return Vector3(_away(at + Vector3(STEP, 0, 0)) - _away(at - Vector3(STEP, 0, 0)),
		_away(at + Vector3(0, STEP, 0)) - _away(at - Vector3(0, STEP, 0)),
		_away(at + Vector3(0, 0, STEP)) - _away(at - Vector3(0, 0, STEP))) / (2 * STEP)


## How far the corners of all cells are from the skin. Far from it, a whole block gets the same.
func _measure(size: Vector3i) -> PackedFloat32Array:
	var found := PackedFloat32Array()
	found.resize(size.x * size.y * size.z)
	var reach := BLOCK * CELL * 0.5 * sqrt(3.0) * FRONT_TIGHT + 0.015
	for bz in range(0, size.z, BLOCK):
		for by in range(0, size.y, BLOCK):
			for bx in range(0, size.x, BLOCK):
				var middle := _away(FROM + (Vector3(bx, by, bz) + Vector3.ONE * (BLOCK - 1) * 0.5) * CELL)
				var far := absf(middle) > reach
				for z in range(bz, mini(bz + BLOCK, size.z)):
					for y in range(by, mini(by + BLOCK, size.y)):
						for x in range(bx, mini(bx + BLOCK, size.x)):
							found[x + y * size.x + z * size.x * size.y] = middle if far \
								else _away(FROM + Vector3(x, y, z) * CELL)
	return found


## The points of the skin, one in every cell that it runs through, and the triangles between them,
## two over every edge that it cuts. A point lies where the skin's slopes at those cuts meet, so
## that a groove between two fingers stays a clean line.
func _find_surface() -> Array:
	var points := PackedVector3Array()
	var order := PackedInt32Array()
	var size := Vector3i(((TILL - FROM) / CELL).ceil()) + Vector3i.ONE
	var steps := [1, size.x, size.x * size.y]
	var found := _measure(size)
	var cuts := {}
	var in_cell := {}
	for z in size.z - 1:
		for y in size.y - 1:
			for x in size.x - 1:
				var here: int = x + y * steps[1] + z * steps[2]
				var middle := Vector3.ZERO
				var mine := []
				for axis in 3:
					for side in 4:
						var corner := Vector3i(x, y, z)
						corner[(axis + 1) % 3] += side & 1
						corner[(axis + 2) % 3] += side >> 1
						var from: int = corner.x + corner.y * steps[1] + corner.z * steps[2]
						if (found[from] < 0.0) == (found[from + steps[axis]] < 0.0):
							continue
						if not cuts.has(from * 3 + axis):
							cuts[from * 3 + axis] = _cut(corner, axis, found[from], found[from + steps[axis]])
						mine.append(cuts[from * 3 + axis])
						middle += cuts[from * 3 + axis][0]
				if mine.is_empty():
					continue
				middle /= mine.size()
				var pull := Basis.from_scale(Vector3.ONE * 0.08 * mine.size())
				var to := Vector3.ZERO
				for cut: Array in mine:
					var slope: Vector3 = cut[1]
					pull.x += slope * slope.x
					pull.y += slope * slope.y
					pull.z += slope * slope.z
					to += slope * slope.dot(cut[0] - middle)
				var low := FROM + Vector3(x, y, z) * CELL
				in_cell[here] = points.size()
				points.append((middle + pull.inverse() * to).clamp(low, low + Vector3.ONE * CELL))
	for here: int in in_cell:
		for axis in 3:
			var other: int = steps[(axis + 1) % 3]
			var third: int = steps[(axis + 2) % 3]
			if (found[here] < 0.0) == (found[here + steps[axis]] < 0.0):
				continue
			var around := [here, here - other, here - other - third, here - third]
			if not around.all(func(cell: int) -> bool: return in_cell.has(cell)):
				continue
			var quad: Array = around.map(func(cell: int) -> int: return in_cell[cell])
			if quad.all(func(i: int) -> bool: return points[i].z > WRIST_END):
				continue
			var out := Vector3.ZERO
			out[axis] = 1.0 if found[here] < 0.0 else -1.0
			# Split over the shorter diagonal.
			var split := [[0, 1, 2], [0, 2, 3]]
			if points[quad[1]].distance_squared_to(points[quad[3]]) < points[quad[0]].distance_squared_to(points[quad[2]]):
				split = [[0, 1, 3], [1, 2, 3]]
			for corners: Array in split:
				var a: int = quad[corners[0]]
				var b: int = quad[corners[1]]
				var c: int = quad[corners[2]]
				# Clockwise, seen from outside.
				if (points[b] - points[a]).cross(points[c] - points[a]).dot(out) > 0.0:
					order.append_array([a, c, b])
				else:
					order.append_array([a, b, c])
	return [points, order]


## The same skin with fewer triangles, most of them where it curves, and the way it faces at each
## point that is left.
func _thin_out(surface: Array) -> Array:
	var points: PackedVector3Array = surface[0]
	var order: PackedInt32Array = surface[1]
	var normals := PackedVector3Array()
	for point in points:
		normals.append(_slope(point).normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = order
	var fine := ImporterMesh.new()
	fine.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	fine.generate_lods(60, 60, [])
	for i in fine.get_surface_lod_count(0):
		if order.size() / 3 <= MOST:
			break
		order = fine.get_surface_lod_indices(0, i)
	# Only the points that are still used.
	var new_number := {}
	var kept := PackedVector3Array()
	var kept_normals := PackedVector3Array()
	var new_order := PackedInt32Array()
	for i in order:
		if not new_number.has(i):
			new_number[i] = kept.size()
			kept.append(points[i])
			kept_normals.append(normals[i])
		new_order.append(new_number[i])
	return [kept, new_order, kept_normals]


## Where the skin cuts the edge of a cell that starts at this corner, and its slope there.
func _cut(corner: Vector3i, axis: int, from: float, to: float) -> Array:
	var along := from / (from - to)
	var step := Vector3.ZERO
	step[axis] = CELL
	var start := FROM + Vector3(corner) * CELL
	# Nearer, as the skin is not straight.
	var low := 0.0
	var high := 1.0
	for i in 3:
		var here := _away(start + step * along)
		if (here < 0.0) == (from < 0.0):
			low = along
			from = here
		else:
			high = along
			to = here
		along = low + (high - low) * from / (from - to)
	return [start + step * along, _slope(start + step * along).normalized()]


## Where a point of the pressing hand goes when the index finger hangs.
func _hang(at: Vector3) -> Transform3D:
	var others := INF
	for limb: Array in CURLED + [THUMB]:
		others = minf(others, _limb(at, limb, WIDE if limb != THUMB else 1.0))
	var part := smoothstep(-0.005, 0.015, others - _limb(at, INDEX))
	var moved := Transform3D.IDENTITY
	for i in [2, 1, 0]:
		var joint := Vector3(INDEX[i].x, INDEX[i].y, INDEX[i].z)
		var angle := deg_to_rad(-BENDS[i]) * part * smoothstep(0.035, -0.035, at.z - joint.z)
		moved = Transform3D(Basis(Vector3.RIGHT, angle), joint - Basis(Vector3.RIGHT, angle) * joint) * moved
	return moved


## The triangles from high to low. Then what lies under the see-through wrist stays hidden.
func _top_first(order: PackedInt32Array, points: PackedVector3Array, tilt: Basis) -> PackedInt32Array:
	var triangles := range(order.size() / 3)
	var heights := triangles.map(func(i: int) -> float:
		return (tilt * (points[order[i * 3]] + points[order[i * 3 + 1]] + points[order[i * 3 + 2]])).y)
	triangles.sort_custom(func(a: int, b: int) -> bool: return heights[a] > heights[b])
	var sorted := PackedInt32Array()
	for i: int in triangles:
		sorted.append_array(order.slice(i * 3, i * 3 + 3))
	return sorted
