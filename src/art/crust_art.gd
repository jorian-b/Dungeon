class_name CrustArt
extends RefCounted
## The crust over the lava of a tile: a plain dark slab, which breaks into chunks, which go under and leave a rock
## or two afloat. It breaks in one of four patterns. It is one mesh a tile, and the ways it can lie are its blend
## shapes: a node for every chunk would be far too many for a phone.

## The blend shapes. The chunks go under in two lots.
const BROKEN := "blend_shapes/broken"
const FIRST_UNDER := "blend_shapes/first_under"
const LAST_UNDER := "blend_shapes/last_under"

const STONE := Color("5a5f74")
## Red-hot rock: the foot of the chunks, and what glows in the cracks.
const RED_HOT := Color("ff5a14")
const YELLOW_HOT := Color("ffc24a")
## How high the lava stands under the crust.
const LAVA_TOP := -0.07
## The ways to break. Each has where its `chunks` lie, with a third number that makes a chunk larger or smaller than
## its neighbours. `sinks` are the chunks that go under as soon as it breaks and leave a pool of lava, `core` those
## that stay together until it melts, and `afloat` those that are left as rocks in the end.
const PATTERNS: Array[Dictionary] = [
	# Falls in at the middle.
	{chunks = [Vector3(-0.02, -0.06, 0.02), Vector3(0.05, 0.14, 0.0), Vector3(-0.33, -0.34, 0.02), Vector3(0.05, -0.4, 0.0),
		Vector3(0.22, -0.2, -0.01), Vector3(0.4, -0.36, 0.0), Vector3(-0.36, 0.04, 0.0), Vector3(0.38, 0.03, 0.01),
		Vector3(-0.22, 0.35, 0.02), Vector3(0.3, 0.35, 0.02)], sinks = [0, 1], core = [], afloat = [9]},
	# Splits off a large piece in one corner, with small ones at the other side.
	{chunks = [Vector3(-0.24, 0.24, 0.08), Vector3(0.33, 0.32, 0.03), Vector3(-0.34, -0.33, 0.01), Vector3(-0.1, -0.2, -0.005),
		Vector3(0.03, -0.4, 0.0), Vector3(0.12, -0.12, 0.0), Vector3(0.15, 0.1, -0.02), Vector3(0.38, -0.32, 0.02),
		Vector3(0.38, 0.02, 0.0)], sinks = [3, 6], core = [], afloat = [2, 8]},
	# Comes loose around the middle, which stays whole.
	{chunks = [Vector3(-0.1, -0.12, 0.0), Vector3(0.12, -0.1, 0.0), Vector3(0.0, 0.03, -0.004), Vector3(-0.13, 0.12, 0.0),
		Vector3(0.12, 0.13, 0.0), Vector3(-0.42, -0.42, 0.0), Vector3(-0.02, -0.46, 0.0), Vector3(0.42, -0.4, 0.0),
		Vector3(0.47, 0.02, 0.0), Vector3(0.4, 0.42, 0.0), Vector3(0.03, 0.47, 0.0), Vector3(-0.42, 0.4, 0.0),
		Vector3(-0.46, -0.03, 0.0)], sinks = [], core = [0, 1, 2, 3, 4], afloat = [7]},
	# Splits right through into two large pieces, with splinters at both ends.
	{chunks = [Vector3(-0.24, 0.05, 0.07), Vector3(0.22, -0.05, 0.07), Vector3(-0.38, -0.42, 0.0), Vector3(-0.08, -0.42, 0.0),
		Vector3(0.13, -0.45, 0.0), Vector3(0.38, -0.44, 0.0), Vector3(-0.42, 0.44, 0.0), Vector3(-0.2, 0.45, 0.0),
		Vector3(0.06, 0.41, 0.0), Vector3(0.36, 0.41, 0.01)], sinks = [3], core = [], afloat = [5, 6]}]
## How far the broken chunks draw back from the seams between them.
const GAP := 0.034
## The chunks lie this far under the top of the slab, so that whole crust hides them.
const HIDDEN := 0.035
## How far a rock that floats stands out of the lava, from its middle.
const FLOATS := 0.034
## Where the light seems to come from: the edges of a chunk that face it are lighter.
const LIGHT := Vector3(-0.45, 0.35, -0.6)
const BEVEL := 0.03
## The slab itself has a wider, darker edge, so that you see where one tile ends and the next begins.
const SLAB_EDGE := 0.055
const SLAB_TOP := 0.012

## The meshes made so far, by pattern and quarter turn.
static var _made: Dictionary[Vector2i, ArrayMesh] = {}

var _pattern: Dictionary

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
	node.set_instance_shader_parameter("clean", 1.0)
	node.set(BROKEN, 1.0 if stage > 0 else 0.0)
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
	var cells := outlines(pattern, turn)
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
	_add_cracks(cells, pattern * 4 + turn)
	var arrays := _arrays(_points)
	arrays[Mesh.ARRAY_COLOR] = _colors
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
	var shapes: Array[Array] = []
	for shape: String in [BROKEN, FIRST_UNDER, LAST_UNDER]:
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


## How far this shape moves a point of a chunk. Going under starts from where the broken chunk lies.
func _move(chunk: int, point: Vector3, shape: String) -> Vector3:
	if chunk < 0:
		# The slab is gone as soon as it breaks: the chunks that lay right under it are what you see from then on.
		return Vector3(0, -0.25, 0) if shape == BROKEN else Vector3.ZERO
	var lies := point + Vector3(0, HIDDEN, 0)
	var sinks: bool = _pattern.sinks.has(chunk)
	var broken := _pose(chunk, sinks) * lies
	if shape == BROKEN:
		return broken - point
	if sinks or shape != (LAST_UNDER if chunk % 2 else FIRST_UNDER):
		return Vector3.ZERO
	return _pose(chunk, true) * lies - broken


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


## The slab that whole crust is: plain, with a chiselled edge.
func _add_slab() -> void:
	var far := 0.5 - SLAB_EDGE
	var top: Array[Vector3] = [Vector3(-far, SLAB_TOP, -far), Vector3(far, SLAB_TOP, -far), Vector3(far, SLAB_TOP, far), Vector3(-far, SLAB_TOP, far)]
	# Warmer at the back, darker at the front.
	var back := STONE.lerp(RED_HOT, 0.06)
	var front := STONE.darkened(0.12)
	_quad(-1, top, [back, back, front, front], Vector3.UP)
	for i in 4:
		var ends: Array[Vector3] = [top[i], top[(i + 1) % 4]]
		var out := ((ends[0] + ends[1]) / 2 * Vector3(1, 0, 1)).normalized()
		var edge := STONE.darkened(0.25) if out.dot(LIGHT) < 0 else STONE.lightened(0.06)
		var foot := _embers(STONE.darkened(0.65), 0.12)
		var rim: Array[Vector3] = []
		for end in ends:
			rim.append(Vector3(signf(end.x) * 0.5, -0.022, signf(end.z) * 0.5))
		_quad(-1, [ends[0], ends[1], rim[1], rim[0]], [edge, edge, foot, foot], (out + Vector3.UP).normalized())
		_quad(-1, [rim[0], rim[1], rim[1] + Vector3(0, -0.05, 0), rim[0] + Vector3(0, -0.05, 0)], [foot, foot, foot, foot], out)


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
		_triangle(chunk, [peak, top[0], top[1]], [facet, facet, facet], Vector3.UP)
		_quad(chunk, [top[0], top[1], rim[1], rim[0]], [edge, edge, glow[1], glow[0]], (out + Vector3.UP).normalized())
		if out.z < -0.5:
			# Its back is never seen.
			continue
		# Dark rock that is red-hot where it stands in the lava.
		var down := Vector3(0, LAVA_TOP + 0.018, 0)
		var dark := color.darkened(0.5)
		var ember := Color(RED_HOT.darkened(0.15), 0.0)
		_quad(chunk, [rim[0], rim[1], rim[1] + down, rim[0] + down], [dark, dark, ember, ember], out)


## Hairline cracks in the slab, dark and cold, that follow the seams where it is going to break for a bit.
func _add_cracks(cells: Array[PackedVector2Array], chance: int) -> void:
	var seams := _seams(cells)
	var corners := seams.keys()
	corners.sort()
	var random := RandomNumberGenerator.new()
	random.seed = 11 + chance
	var passed: Dictionary = {}
	for walk in 2:
		var starts := corners.filter(func(corner: Vector2i) -> bool:
			return maxi(absi(corner.x), absi(corner.y)) > 499 and not passed.has(corner))
		var at: Vector2i = starts[random.randi() % starts.size()]
		var half := 0.007
		for step in 2 - walk:
			passed[at] = true
			var ways: Array = seams[at].filter(func(to: Vector2i) -> bool: return not passed.has(to))
			if ways.is_empty():
				break
			var to: Vector2i = ways[random.randi() % ways.size()]
			var thin := half * 0.5 if step < 1 - walk else 0.0
			var limit := Vector2.ONE * (0.5 - SLAB_EDGE)
			var ends: Array[Vector2] = [(Vector2(at) / 1000.0).clamp(-limit, limit), (Vector2(to) / 1000.0).clamp(-limit, limit)]
			var side := (ends[1] - ends[0]).orthogonal().normalized()
			var strip: Array[Vector3] = []
			for point: Vector2 in [ends[0] - side * half, ends[0] + side * half, ends[1] + side * thin, ends[1] - side * thin]:
				strip.append(Vector3(point.x, SLAB_TOP + 0.001, point.y))
			var dark := STONE.darkened(0.45)
			_quad(-1, strip, [dark, dark, dark, dark], Vector3.UP)
			half = thin
			at = to


## The corners of the chunks, each with the corners that a seam runs to from there.
func _seams(cells: Array[PackedVector2Array]) -> Dictionary:
	var corners: Dictionary = {}
	for cell in cells:
		for i in cell.size():
			var to := cell[(i + 1) % cell.size()]
			if _at_side(cell[i], to):
				continue
			for pair: Array in [[_key(cell[i]), _key(to)], [_key(to), _key(cell[i])]]:
				if not corners.has(pair[0]):
					corners[pair[0]] = []
				if not corners[pair[0]].has(pair[1]):
					corners[pair[0]].append(pair[1])
	return corners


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
		_points.append(corners[i] - Vector3(0, HIDDEN if chunk >= 0 else 0.0, 0))
		_normals.append(normal)
		_colors.append(colors[i])
		_chunk.append(chunk)
