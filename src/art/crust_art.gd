class_name CrustArt
extends RefCounted
## The crust over the lava of a tile: a dark slab with fine cracks, which breaks into chunks, which go under and leave a rock
## or two afloat. It breaks in one of four patterns. It is one mesh a tile, and the ways it can lie are its blend
## shapes: a node for every chunk would be far too many for a phone.

## The blend shapes. `LOOSE` swaps the slab for the chunks, which then still fill the tile, `BROKEN` draws them apart, and
## `SUNK` takes those down that fall in at once. The others heave as it breaks, in two lots, and go under in two lots.
const LOOSE := "blend_shapes/loose"
const BROKEN := "blend_shapes/broken"
const SUNK := "blend_shapes/sunk"
const FIRST_HEAVE := "blend_shapes/first_heave"
const LAST_HEAVE := "blend_shapes/last_heave"
const FIRST_UNDER := "blend_shapes/first_under"
const LAST_UNDER := "blend_shapes/last_under"

const STONE := Color("5a5f74")
## Red-hot rock: the foot of the chunks, and what glows in the cracks.
const RED_HOT := Color("e04a16")
const YELLOW_HOT := Color("f08c36")
## How high the lava stands under the crust.
const LAVA_TOP := -0.07
## The ways to break. Each has where its `chunks` lie, with a third number that makes a chunk larger or smaller than
## its neighbours. `sinks` are the chunks that go under as soon as it breaks and leave a pool of lava, `core` those
## that stay together until it melts, and `afloat` those that are left as rocks in the end.
## Whoever stands on it stands in the middle, so one chunk that stays lies there.
const PATTERNS: Array[Dictionary] = [
	# Falls in at two sides of a large piece in the middle.
	{chunks = [Vector3(0.0, 0.0, 0.05), Vector3(0.3, -0.18, 0.0), Vector3(-0.3, 0.2, 0.0), Vector3(-0.33, -0.33, 0.02),
		Vector3(0.05, -0.42, 0.0), Vector3(0.4, -0.42, 0.0), Vector3(-0.42, -0.04, 0.0), Vector3(0.4, 0.1, 0.0),
		Vector3(-0.32, 0.45, 0.0), Vector3(0.03, 0.43, 0.0), Vector3(0.35, 0.39, 0.02)], sinks = [1, 2], core = [], afloat = [10]},
	# Splits off a large piece from one corner to the middle, with small ones at the other side.
	{chunks = [Vector3(-0.15, 0.15, 0.13), Vector3(0.34, 0.36, 0.02), Vector3(-0.36, -0.35, 0.01), Vector3(-0.08, -0.33, -0.01),
		Vector3(0.1, -0.45, 0.0), Vector3(0.2, -0.21, 0.0), Vector3(0.3, 0.06, -0.01), Vector3(0.4, -0.36, 0.01),
		Vector3(0.45, -0.08, 0.0)], sinks = [3, 6], core = [], afloat = [2, 8]},
	# Comes loose around the middle, which stays whole.
	{chunks = [Vector3(0.0, 0.0, 0.02), Vector3(0.17, -0.13, 0.0), Vector3(-0.17, -0.12, 0.0), Vector3(-0.12, 0.18, 0.0),
		Vector3(0.14, 0.16, 0.0), Vector3(-0.42, -0.42, 0.0), Vector3(-0.02, -0.46, 0.0), Vector3(0.42, -0.4, 0.0),
		Vector3(0.47, 0.02, 0.0), Vector3(0.4, 0.42, 0.0), Vector3(0.03, 0.47, 0.0), Vector3(-0.42, 0.4, 0.0),
		Vector3(-0.46, -0.03, 0.0)], sinks = [], core = [0, 1, 2, 3, 4], afloat = [7]},
	# Splits right through next to the middle, with splinters at both ends.
	{chunks = [Vector3(-0.33, 0.04, 0.05), Vector3(0.12, -0.03, 0.09), Vector3(-0.4, -0.42, 0.0), Vector3(-0.14, -0.42, 0.0),
		Vector3(0.13, -0.45, 0.0), Vector3(0.38, -0.44, 0.0), Vector3(-0.42, 0.44, 0.0), Vector3(-0.2, 0.45, 0.0),
		Vector3(0.06, 0.41, 0.0), Vector3(0.36, 0.41, 0.01)], sinks = [3], core = [], afloat = [5, 6]}]
## How far the broken chunks draw back from the seams between them.
const GAP := 0.034
## The chunks lie this far down and this much closer together at first, so that whole crust hides them.
const HIDDEN := Vector3(0.9, 0.06, 0.9)
## How far a rock that floats stands out of the lava, from its middle.
const FLOATS := 0.034
## Where the light seems to come from: the edges of a chunk that face it are lighter.
const LIGHT := Vector3(-0.45, 0.35, -0.6)
const BEVEL := 0.03
## The slab is as large and as rounded as any floor tile (DungeonArt._add_floor).
const SLAB_SIZE := 0.95
const SLAB_ROUND := 0.05

## The meshes made so far, by pattern and quarter turn.
static var _made: Dictionary[Vector2i, ArrayMesh] = {}

var _pattern: Dictionary
var _random := RandomNumberGenerator.new()

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
## The chunk that each point belongs to, or -1 for the slab over them.
var _chunk := PackedInt32Array()
## The middles of the chunks.
var _middles: Array[Vector2] = []
## About how far it is from there to their edges.
var _reaches: Array[float] = []
## The seams between two chunks of the core, by the middle of the seam: no lava shows there.
var _closed: Dictionary[Vector2i, bool] = {}


## Whole crust, broken crust (`stage` 1), or what is left of it on open lava (2). Give it the material of the
## stone of the room.
static func make(tile: Vector2i, stage: int, stone: Material) -> MeshInstance3D:
	# Two tiles side by side never break in the same way.
	var way := Vector2i(posmod(tile.x + tile.y * 2, PATTERNS.size()), posmod(hash(tile), 4))
	if not _made.has(way):
		_made[way] = CrustArt.new()._build(way.x, way.y)
	var node := MeshInstance3D.new()
	node.mesh = _made[way]
	node.material_override = stone
	for part: String in [LOOSE, BROKEN, SUNK]:
		node.set(part, 1.0 if stage > 0 else 0.0)
	node.set(FIRST_UNDER, 1.0 if stage > 1 else 0.0)
	node.set(LAST_UNDER, 1.0 if stage > 1 else 0.0)
	return node


## The outlines of the chunks of a pattern. Together they fill the tile.
static func outlines(pattern: int, turn := 0) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	var chunks: Array = PATTERNS[pattern].chunks
	for chunk: Vector3 in chunks:
		var cell := PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
		for other: Vector3 in chunks:
			if other == chunk:
				continue
			# What is nearer to the other one is cut off.
			var from := Vector2(chunk.x, chunk.y)
			var to := Vector2(other.x, other.y)
			var way := from.direction_to(to)
			var edge := (from + to) / 2 + way * (chunk.z - other.z) / (2 * from.distance_to(to))
			var along := way.orthogonal() * 3
			cell = Geometry2D.clip_polygons(cell, PackedVector2Array([edge + along, edge - along,
				edge - along + way * 3, edge + along + way * 3]))[0]
		found.append(Transform2D(PI / 2 * turn, Vector2.ZERO) * cell)
	return found


func _build(pattern: int, turn: int) -> ArrayMesh:
	_pattern = PATTERNS[pattern]
	_random.seed = 11 + pattern * 4 + turn
	var cells := outlines(pattern, turn)
	for i in cells.size():
		cells[i] = _roughened(cells[i])
	for cell in cells:
		var middle := Vector2.ZERO
		for corner in cell:
			middle += corner / cell.size()
		_middles.append(middle)
		var area := 0.0
		for i in cell.size():
			area += cell[i].cross(cell[(i + 1) % cell.size()]) / 2
		_reaches.append(sqrt(absf(area) / PI))
	var passed: Dictionary[Vector2i, bool] = {}
	for i: int in _pattern.core:
		for j in cells[i].size():
			var seam := _key((cells[i][j] + cells[i][(j + 1) % cells[i].size()]) / 2)
			if passed.has(seam):
				_closed[seam] = true
			passed[seam] = true
	for i in cells.size():
		_add_chunk(i, cells[i])
	_add_slab()
	_add_slab_cracks(cells)
	var arrays := _arrays(_points)
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var shapes: Array[Array] = []
	for shape: String in [LOOSE, BROKEN, SUNK, FIRST_HEAVE, LAST_HEAVE, FIRST_UNDER, LAST_UNDER]:
		mesh.add_blend_shape(shape.get_file())
		var moves := PackedVector3Array()
		for i in _points.size():
			moves.append(_move(_chunk[i], _points[i], shape))
		shapes.append(_arrays(moves))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	return mesh


## The normals go into every shape as they are: adding them up does not turn them.
func _arrays(points: PackedVector3Array) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	return arrays


## How far this shape moves a point of a chunk. Each starts from where the one before it left the chunk.
func _move(chunk: int, point: Vector3, shape: String) -> Vector3:
	if chunk < 0:
		return Vector3(0, -0.25, 0) if shape == LOOSE else Vector3.ZERO
	var whole := point / Vector3(HIDDEN.x, 1, HIDDEN.z) + Vector3(0, HIDDEN.y, 0)
	# As large as the slab was, and no higher.
	var lies := whole * Vector3(SLAB_SIZE, 1, SLAB_SIZE) - Vector3(0, 0.008, 0)
	if shape == LOOSE:
		return lies - point
	var sinks: bool = _pattern.sinks.has(chunk)
	var broken := _pose(chunk, false) * whole
	if shape == BROKEN:
		return broken - lies
	if sinks != (shape == SUNK):
		return Vector3.ZERO
	if shape in [FIRST_HEAVE, LAST_HEAVE]:
		# The middle always goes with the first: the others answer to it.
		var last: bool = chunk % 2 == 1 and _middles[chunk].length() > 0.2 and not _pattern.core.has(chunk)
		return _heave(chunk) * broken - broken if last == (shape == LAST_HEAVE) else Vector3.ZERO
	if not sinks and shape != (LAST_UNDER if chunk % 2 else FIRST_UNDER):
		return Vector3.ZERO
	return _pose(chunk, true) * whole - broken


## How a chunk moves at the height of the break: the middle gives way, which pushes up the ones around it, most of all at
## their outer edge.
func _heave(chunk: int) -> Transform3D:
	var middle := Vector3(_middles[chunk].x, 0, _middles[chunk].y)
	if _pattern.core.has(chunk) or middle.length() < 0.2:
		return Transform3D(Basis.IDENTITY, Vector3(0, -0.022, 0))
	var axis := middle.cross(Vector3.UP).normalized()
	var tilt := minf(0.2, 0.022 / _reaches[chunk])
	var up := Vector3(0, 0.028 + 0.012 * sin(chunk * 2.7), 0)
	return Transform3D(Basis(axis, tilt), middle + up) * Transform3D(Basis.IDENTITY, -middle)


func _pose(chunk: int, under: bool) -> Transform3D:
	var middle := Vector3(_middles[chunk].x, 0, _middles[chunk].y)
	var reach := _reaches[chunk]
	# A large chunk tilts less, or its edge would stick out.
	var tilt := minf(0.05, 0.007 / reach)
	var turned := Vector3(sin(chunk * 2.4) * tilt, sin(chunk * 5.1) * tilt * 1.5, cos(chunk * 3.7) * tilt)
	var size := 1.0 - GAP / reach
	var at := middle + Vector3(0, -0.008 - 0.008 * absf(sin(chunk * 1.9)), 0)
	if under:
		var stays: bool = _pattern.afloat.has(chunk)
		size = 0.11 / reach if stays else 0.5
		turned *= 3.0
		at = middle * (0.85 if stays else 1.0) + Vector3(0, LAVA_TOP + FLOATS if stays else -0.25, 0)
	elif _pattern.core.has(chunk):
		# These draw back together, as if they were one chunk.
		turned = Vector3.ZERO
		size = 0.87
		at = middle * size + Vector3(0, -0.01, 0)
	return Transform3D(Basis.from_euler(turned).scaled_local(Vector3(size, 1, size)), at) * Transform3D(Basis.IDENTITY, -middle)


## The slab that whole crust is.
func _add_slab() -> void:
	var kit := MeshKit.new()
	kit.slab(Vector3(SLAB_SIZE, 0.24, SLAB_SIZE), SLAB_ROUND, STONE, Vector3(0, -0.12, 0), 0.45)
	for i in kit._indices:
		_points.append(kit._points[i])
		_normals.append(kit._normals[i])
		_colors.append(kit._colors[i])
		_chunk.append(-1)


## A chunk with chiselled edges.
func _add_chunk(chunk: int, outline: PackedVector2Array) -> void:
	var middle := _middles[chunk]
	var color := STONE.lightened(0.035 * posmod(chunk * 3, 4)).darkened(0.05 * posmod(chunk, 2))
	var peak := Vector3(middle.x + 0.02 * sin(chunk * 4.0), 0.012, middle.y + 0.02 * cos(chunk * 3.0))
	for i in outline.size():
		var from := outline[i]
		var to := outline[(i + 1) % outline.size()]
		var out2 := (to - from).orthogonal().normalized()
		if out2.dot((from + to) / 2 - middle) < 0:
			out2 = -out2
		var out := Vector3(out2.x, 0, out2.y)
		var top: Array[Vector3] = []
		var rim: Array[Vector3] = []
		var glow: Array[Color] = []
		var edge := color.darkened(0.22) if out.dot(LIGHT) < 0 else color.lightened(0.1)
		edge = edge.lerp(color, 0.4 * (1.0 - absf(out.dot(LIGHT))))
		var foot := edge.darkened(0.3)
		for corner: Vector2 in [from, to]:
			var inner := corner.move_toward(middle, BEVEL)
			top.append(Vector3(inner.x, 0.006, inner.y))
			rim.append(Vector3(corner.x, -0.022, corner.y))
			glow.append(foot if _closed.has(_key((from + to) / 2)) else _embers(foot, 0.35))
		# The top is not quite flat: every side of it catches the light a little differently.
		var facet := color.lightened(0.035) if out.dot(LIGHT) > 0.2 else color.darkened(0.05) if out.dot(LIGHT) < -0.2 else color
		_triangle(chunk, [peak, top[0], top[1]], [facet.lightened(0.03), facet.darkened(0.07), facet.darkened(0.07)], Vector3.UP)
		_quad(chunk, [top[0], top[1], rim[1], rim[0]], [edge, edge, glow[1], glow[0]], (out + Vector3.UP).normalized())
		if out.z < -0.5:
			# Its back is never seen.
			continue
		# Dark rock that is red-hot where it stands in the lava.
		var down := Vector3(0, LAVA_TOP + 0.018, 0)
		var dark := color.darkened(0.5)
		var ember := Color(RED_HOT.darkened(0.15), 0.0)
		_quad(chunk, [rim[0], rim[1], rim[1] + down, rim[0] + down], [dark, dark, ember, ember], out)
	_add_chunk_crack(chunk, outline)


## The same outline with a bend in its longer edges, or the chunks would look cut. The chunk at the other side of an
## edge gets the same bend.
static func _roughened(outline: PackedVector2Array) -> PackedVector2Array:
	var rough := PackedVector2Array()
	for i in outline.size():
		var from := outline[i]
		var to := outline[(i + 1) % outline.size()]
		rough.append(from)
		if _at_side(from, to) or from.distance_to(to) < 0.12:
			continue
		var middle := (from + to) / 2
		# Not from rounded numbers: the chunk at the other side may just round the other way.
		var chance := middle.dot(Vector2(71, 113))
		var ends := [from, to] if (to - from).dot(Vector2(1, 0.37)) > 0 else [to, from]
		var along: Vector2 = ends[1] - ends[0]
		rough.append(middle + along * (0.15 * sin(chance)) + along.orthogonal().normalized() * (0.02 if sin(chance * 1.7) > 0 else -0.02))
	return rough


## Fine cracks where the slab is going to break, so that you can tell that it will. A few seams do not show
## yet. They glow red, wide enough to see on a phone, and at up to four places brighter, where they come in from the edge.
func _add_slab_cracks(cells: Array[PackedVector2Array]) -> void:
	var seams := _seams(cells)
	var hot: Array[Vector2] = []
	var ends := PackedVector2Array()
	for seam in seams:
		for end: Vector2 in [seam[0], seam[-1]]:
			ends.append(end)
			if _is_at_side(end) and hot.size() < 4 and hot.all(func(other: Vector2) -> bool: return other.distance_to(end) > 0.45):
				hot.append(end)
	# Where no other crack goes on, a crack runs out in a point.
	var loose := PackedVector2Array()
	for i in ends.size():
		if not _is_at_side(ends[i]) and not range(ends.size()).any(func(j: int) -> bool: return j != i and _same(ends[i], ends[j])):
			loose.append(ends[i])
	for seam in seams:
		for i in seam.size() - 1:
			_add_slab_crack(seam[i], seam[i + 1], hot, loose)


## The seams between the chunks that show as cracks in whole crust, each as a line with its bend.
func _seams(cells: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	for a in cells.size():
		for b in range(a + 1, cells.size()):
			if _pattern.core.has(a) and _pattern.core.has(b):
				continue
			var line := PackedVector2Array()
			for corner in cells[a]:
				for other in cells[b]:
					if _same(corner, other):
						line.append(corner)
						break
			# Where a chunk begins says nothing about where its seam does.
			if line.size() == 3:
				var ends := [0, 1, 2]
				ends.sort_custom(func(m: int, n: int) -> bool: return _to_others(line, m) < _to_others(line, n))
				line = PackedVector2Array([line[ends[1]], line[ends[0]], line[ends[2]]])
			if line.size() < 2 or (a * 3 + b * 5) % 7 == 0:
				continue
			found.append(line)
	return found


static func _to_others(line: PackedVector2Array, i: int) -> float:
	var far := 0.0
	for other in line:
		far += line[i].distance_to(other)
	return far


## Points that are the same but for a rounding.
static func _same(point: Vector2, other: Vector2) -> bool:
	return point.distance_to(other) < 0.002


static func _is_at_side(point: Vector2) -> bool:
	return maxf(absf(point.x), absf(point.y)) > 0.499


## A straight piece of a crack. Where it reaches the edge of the slab it bends down over it.
func _add_slab_crack(from: Vector2, to: Vector2, hot: Array[Vector2], loose: PackedVector2Array) -> void:
	var line := PackedVector2Array([from, to])
	# From here on the edge of the slab slopes down.
	var far := 0.5 - SLAB_ROUND / SLAB_SIZE
	if maxf(absf(from.x), absf(from.y)) > maxf(absf(to.x), absf(to.y)):
		line = PackedVector2Array([to, from])
	var out := _side_of(line[1])
	if line[1].dot(out) > far and line[0].dot(out) < far:
		line.insert(1, line[0].lerp(line[1], (far - line[0].dot(out)) / (line[1] - line[0]).dot(out)))
	if _is_at_side(line[-1]):
		line[-1] -= out * 0.006
	var side := (line[-1] - line[0]).orthogonal().normalized()
	var strips: Array[Array] = []
	for point in line:
		var heat := 0.5
		for start in hot:
			heat = maxf(heat, 0.95 * (1.0 - point.distance_to(start) / 0.6))
		var wide := lerpf(0.007, 0.018, heat)
		if loose.has(point):
			wide = 0.0
		var lit := minf(1.0, heat * 1.5)
		var core := Color(STONE.darkened(0.7).lerp(RED_HOT.lerp(YELLOW_HOT, 0.6 * heat), lit), 1.0 - lit)
		var rim := Color(STONE.darkened(0.55).lerp(RED_HOT.darkened(0.25), heat), 1.0 - heat)
		var over := maxf(absf(point.x), absf(point.y)) - far
		var high := 0.002 - SLAB_SIZE * maxf(over, 0.0)
		var ends: Array[Vector3] = []
		for way: float in [-1.0, 0.0, 1.0]:
			var at := (point + side * wide * way).clampf(-0.499, 0.499)
			ends.append(Vector3(at.x * SLAB_SIZE, high, at.y * SLAB_SIZE))
		strips.append([ends[0], ends[1], ends[2], core, rim])
	_add_strips(-1, strips)


## The way from the middle of the tile to the side that this point lies on.
static func _side_of(point: Vector2) -> Vector2:
	return Vector2(signf(point.x), 0) if absf(point.x) > absf(point.y) else Vector2(0, signf(point.y))


## A large chunk has one fine, cold crack.
func _add_chunk_crack(chunk: int, outline: PackedVector2Array) -> void:
	var reach := _reaches[chunk]
	if reach < 0.16:
		return
	var start := outline[_random.randi() % outline.size()].move_toward(_middles[chunk], BEVEL)
	var way := start.direction_to(_middles[chunk]).rotated(_random.randf_range(-0.5, 0.5))
	_add_crack(chunk, _wander(start, way * reach * 0.4, 2), 0.011, 0.007)


## A cold crack that runs out in a point.
func _add_crack(chunk: int, line: PackedVector2Array, high: float, half: float) -> void:
	var strips: Array[Array] = []
	for i in line.size():
		var side := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).orthogonal().normalized()
		var far := i / (line.size() - 1.0)
		var ends: Array[Vector3] = []
		for way: float in [-1.0, 0.0, 1.0]:
			var at := line[i] + side * half * (1.0 - far * far) * way
			ends.append(Vector3(at.x, high + 0.0015, at.y))
		strips.append([ends[0], ends[1], ends[2], STONE.darkened(0.5), STONE.darkened(0.4)])
	_add_strips(chunk, strips)


## Joins cuts through a crack, each with its left side, middle and right side, and the colours of its middle and sides.
func _add_strips(chunk: int, strips: Array[Array]) -> void:
	for i in strips.size() - 1:
		var from := strips[i]
		var to := strips[i + 1]
		_quad(chunk, [from[0], from[1], to[1], to[0]], [from[4], from[3], to[3], to[4]], Vector3.UP)
		_quad(chunk, [from[1], from[2], to[2], to[1]], [from[3], from[4], to[4], to[3]], Vector3.UP)


## A jagged line of this many steps, each roughly `step` long.
func _wander(from: Vector2, step: Vector2, steps: int) -> PackedVector2Array:
	var line := PackedVector2Array([from])
	for i in steps:
		var jag := step.orthogonal() * ((0.45 if i % 2 == 0 else -0.45) + _random.randf_range(-0.2, 0.2))
		line.append(line[-1] + step * _random.randf_range(0.8, 1.2) + jag)
	return line


## Whether this edge of a chunk lies on the edge of the tile.
static func _at_side(from: Vector2, to: Vector2) -> bool:
	return (absf(from.x) > 0.499 and absf(from.x - to.x) < 0.001) or (absf(from.y) > 0.499 and absf(from.y - to.y) < 0.001)


## The same corner of two chunks may differ by a rounding.
static func _key(corner: Vector2) -> Vector2i:
	return Vector2i((corner * 1000.0).round())


## A colour that partly glows by itself.
static func _embers(color: Color, much: float) -> Color:
	return Color(color.lerp(RED_HOT, much), 1.0 - much)


func _quad(chunk: int, corners: Array[Vector3], colors: Array[Color], normal: Vector3) -> void:
	_triangle(chunk, [corners[0], corners[1], corners[2]], [colors[0], colors[1], colors[2]], normal)
	_triangle(chunk, [corners[0], corners[2], corners[3]], [colors[0], colors[2], colors[3]], normal)


## Wound so that it is seen from the side its normal points to.
func _triangle(chunk: int, corners: Array[Vector3], colors: Array[Color], normal: Vector3) -> void:
	var order := [0, 1, 2]
	if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0:
		order = [0, 2, 1]
	for i: int in order:
		_points.append(corners[i] * Vector3(HIDDEN.x, 1, HIDDEN.z) - Vector3(0, HIDDEN.y, 0) if chunk >= 0 else corners[i])
		_normals.append(normal)
		_colors.append(colors[i])
		_chunk.append(chunk)
