class_name CrustArt
extends RefCounted
## The crust over the lava of a tile: a slab with fine glowing cracks, which breaks into chunks, which
## go under and leave a few rocks afloat. It is one mesh a tile, and the ways it can lie are its blend shapes:
## a node for every chunk would be far too many for a phone.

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
## The slab breaks into a chunk around each of these.
const CHUNKS: Array[Vector2] = [
	Vector2(-0.33, -0.35), Vector2(0.03, -0.38), Vector2(0.36, -0.29), Vector2(-0.4, 0.03), Vector2(-0.12, -0.09),
	Vector2(0.17, -0.03), Vector2(0.42, 0.09), Vector2(-0.29, 0.37), Vector2(-0.07, 0.2), Vector2(0.12, 0.41), Vector2(0.35, 0.36)]
## These stay afloat as rocks once the rest has gone under.
const AFLOAT: Array[int] = [1, 3, 10]
## What this is added to for the ring of bright lava around a rock that floats.
const RING := 100
## How far a rock that floats stands out of the lava, from its middle.
const FLOATS := 0.034
## Where the light seems to come from: the edges of a chunk that face it are lighter.
const LIGHT := Vector3(-0.45, 0.35, -0.6)
const BEVEL := 0.03
## The slab itself has a wider, darker edge, so that you see where one tile ends and the next begins.
const SLAB_EDGE := 0.055

## A mesh for each quarter turn, so that two tiles side by side don't look alike.
static var _made: Array[ArrayMesh] = [null, null, null, null]

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
## The chunk that each point belongs to, or -1 for the cracks.
var _chunk := PackedInt32Array()
## The middles of the chunks.
var _middles: Array[Vector2] = []


## Whole crust, broken crust (`stage` 1), or what is left of it on open lava (2). Give it the material of the
## stone of the room.
static func make(tile: Vector2i, stage: int, stone: Material) -> MeshInstance3D:
	var turn := posmod(tile.x + tile.y * 2, 4)
	if _made[turn] == null:
		_made[turn] = CrustArt.new()._build(turn)
	var node := MeshInstance3D.new()
	node.mesh = _made[turn]
	node.material_override = stone
	node.set_instance_shader_parameter("clean", 1.0)
	node.set(BROKEN, 1.0 if stage > 0 else 0.0)
	node.set(FIRST_UNDER, 1.0 if stage > 1 else 0.0)
	node.set(LAST_UNDER, 1.0 if stage > 1 else 0.0)
	return node


## The outlines of the chunks. Together they fill the tile.
static func outlines(turn := 0) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	for middle in CHUNKS:
		var cell := PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
		for other in CHUNKS:
			if other == middle:
				continue
			# What is nearer to the other one is cut off.
			var way := (other - middle).normalized()
			var edge := (other + middle) / 2
			var along := way.orthogonal() * 3
			cell = Geometry2D.clip_polygons(cell, PackedVector2Array([edge + along, edge - along,
				edge - along + way * 3, edge + along + way * 3]))[0]
		found.append(Transform2D(PI / 2 * turn, Vector2.ZERO) * cell)
	return found


func _build(turn: int) -> ArrayMesh:
	var cells := outlines(turn)
	for cell in cells:
		var middle := Vector2.ZERO
		for corner in cell:
			middle += corner / cell.size()
		_middles.append(middle)
	var hot := _add_cracks(cells, turn)
	for i in cells.size():
		_add_chunk(i, cells[i], hot)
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
		# The fine cracks are gone once the slab is broken.
		return Vector3(0, -0.2, 0) if shape == BROKEN else Vector3.ZERO
	if chunk >= RING:
		# It lies deep under the lava until its rock floats.
		var floating := _pose(chunk - RING, true) * Vector3(point.x, 0, point.z)
		return Vector3(floating.x, LAVA_TOP + 0.003, floating.z) - point if shape == _goes_under(chunk) else Vector3.ZERO
	var broken := _pose(chunk, false) * point
	if shape == BROKEN:
		return broken - point
	if shape != _goes_under(chunk):
		return Vector3.ZERO
	return _pose(chunk, true) * point - broken


static func _goes_under(chunk: int) -> String:
	return LAST_UNDER if chunk % 2 else FIRST_UNDER


func _pose(chunk: int, under: bool) -> Transform3D:
	var middle := Vector3(_middles[chunk].x, 0, _middles[chunk].y)
	# The middle of the tile breaks up the most.
	var size := lerpf(0.7, 0.84, clampf(middle.length() / 0.4, 0.0, 1.0)) + 0.04 * sin(chunk * 2.7)
	var turned := Vector3(sin(chunk * 2.4) * 0.05, sin(chunk * 5.1) * 0.14, cos(chunk * 3.7) * 0.05)
	var at := middle + Vector3(0, -0.008 - 0.008 * absf(sin(chunk * 1.9)), 0)
	if under:
		var stays := AFLOAT.has(chunk)
		size *= 0.68 if stays else 0.5
		turned *= 3.0
		at = middle * (0.85 if stays else 1.0) + Vector3(0, LAVA_TOP + FLOATS if stays else -0.25, 0)
	return Transform3D(Basis.from_euler(turned).scaled_local(Vector3(size, 1, size)), at) * Transform3D(Basis.IDENTITY, -middle)


## A chunk with chiselled edges. `hot` has the corners where a crack glows.
func _add_chunk(chunk: int, outline: PackedVector2Array, hot: Dictionary) -> void:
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
		var foot := edge.darkened(0.7 if _at_side(from, to) else 0.3)
		for corner: Vector2 in [from, to]:
			var inner := corner.move_toward(middle, BEVEL).clamp(Vector2.ONE * (SLAB_EDGE - 0.5), Vector2.ONE * (0.5 - SLAB_EDGE))
			top.append(Vector3(inner.x, 0.006, inner.y))
			rim.append(Vector3(corner.x, -0.022, corner.y))
			glow.append(_embers(foot, 0.35) if hot.has(_key(corner)) and not _at_side(from, to) else foot)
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
	if AFLOAT.has(chunk):
		_add_ring(chunk, outline)


## The bright edge of the lava around a rock that floats in it.
func _add_ring(chunk: int, outline: PackedVector2Array) -> void:
	var middle := _middles[chunk]
	var bright := Color(YELLOW_HOT, 0.0)
	var edge := Color(RED_HOT.lightened(0.1), 0.0)
	for i in outline.size():
		var line: Array[Vector3] = []
		for corner: Vector2 in [outline[i], outline[(i + 1) % outline.size()]]:
			for reach: float in [0.95, 1.38]:
				var point := middle + (corner - middle) * reach
				line.append(Vector3(point.x, -0.3, point.y))
		_quad(RING + chunk, [line[0], line[1], line[3], line[2]], [bright, edge, edge, bright], Vector3.UP)


## Fine glowing cracks that wander along the seams between the chunks and thin out. Returns the corners they pass.
func _add_cracks(cells: Array[PackedVector2Array], turn: int) -> Dictionary:
	var seams := _seams(cells)
	var corners := seams.keys()
	corners.sort()
	var random := RandomNumberGenerator.new()
	random.seed = 11 + turn
	var lines: Dictionary = {}
	var wide: Dictionary = {}
	# The first comes in from the edge of the tile, and the others branch off. They never close a ring.
	for walk in 3:
		var starts := corners.filter(func(corner: Vector2i) -> bool: return wide.has(corner) if walk > 0 else maxi(absi(corner.x), absi(corner.y)) > 499)
		var at: Vector2i = starts[random.randi() % starts.size()]
		for step: int in [6, 3, 3][walk]:
			var ways: Array = seams[at].filter(func(to: Vector2i) -> bool: return not wide.has(to))
			if ways.is_empty():
				break
			var to: Vector2i = ways[random.randi() % ways.size()]
			lines[[at, to]] = true
			for end: Vector2i in [at, to]:
				wide[end] = wide.get(end, 0) + 1
			at = to
	for line: Array in lines:
		var ends: Array[Vector2] = [Vector2(line[0]) / 1000.0, Vector2(line[1]) / 1000.0]
		var side := (ends[1] - ends[0]).orthogonal().normalized()
		var edge := Color(RED_HOT.darkened(0.12), 0.0)
		var core := Color(RED_HOT.lerp(YELLOW_HOT, 0.55), 0.0)
		for way: float in [-1.0, 1.0]:
			var strip: Array[Vector3] = []
			for i in 2:
				var half := 0.013 if wide[line[i]] > 1 else 0.003
				for reach: float in [0.0, half * way]:
					var point := ends[i] + side * reach
					strip.append(Vector3(point.x, 0.004, point.y))
			_quad(-1, [strip[0], strip[1], strip[3], strip[2]], [core, edge, edge, core], Vector3.UP)
	return wide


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
		_points.append(corners[i])
		_normals.append(normal)
		_colors.append(colors[i])
		_chunk.append(chunk)
