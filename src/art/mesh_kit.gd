class_name MeshKit
extends RefCounted
## Builds one mesh out of many soft, rounded shapes. The colours and a gentle darkening
## towards the bottom are stored in the mesh, so everything shares one matte material.

## See-through things are drawn back to front, judged by their middles. That goes wrong between
## a piece and what lies flat under or behind it, and between the parts of one piece. So those
## get a fixed order instead: what lies on the floor, then the shape of each see-through piece,
## then its colours, then what floats in the air.
const DRAWN_FIRST := -1
const DRAWN_AS_SHAPE := 0
const DRAWN_AS_COLOUR := 1
const DRAWN_LAST := 2
## What a character writes in the stencil, see `stay_in_front`.
const IN_FRONT := 1
const DEPTH_ONLY := preload("res://src/art/depth_only.gdshader")

## Edges rounded less than this are a few pixels wide, so they get fewer triangles.
const SMALL_EDGE := 0.04
## How thick the layers are in which `put_nearest_first` sorts.
const LAYER := 0.05

static var _solid: StandardMaterial3D
static var _piece: StandardMaterial3D

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
## The triangles that `add_visible` added, by how near to the camera they are.
var _layers: Dictionary[int, PackedInt32Array] = {}


static func solid_material() -> StandardMaterial3D:
	if _solid == null:
		_solid = _make_material()
	return _solid


## The solid material for a character. It looks the same, but stays in front of sounds.
static func piece_material() -> StandardMaterial3D:
	if _piece == null:
		_piece = stay_in_front(_make_material())
	return _piece


## Marks every pixel this material draws, so that `drawn_over_terrain` leaves it alone.
static func stay_in_front(material: StandardMaterial3D) -> StandardMaterial3D:
	material.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	material.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	material.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	material.stencil_reference = IN_FRONT
	return material


## Shows through whatever is in front of it.
static func drawn_over_everything(material: StandardMaterial3D) -> StandardMaterial3D:
	material.no_depth_test = true
	material.render_priority = DRAWN_LAST
	return material


## Shows through walls and floor, but not through a character: for the rings of a sound.
static func drawn_over_terrain(material: StandardMaterial3D) -> StandardMaterial3D:
	drawn_over_everything(material)
	material.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	material.stencil_flags = BaseMaterial3D.STENCIL_FLAG_READ
	material.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_NOT_EQUAL
	material.stencil_reference = IN_FRONT
	return material


## A new material whose tint can be see-through, for the hero in stealth. Put it on a model with
## `see_through`, or the parts of the model show through each other.
static func ghost_material() -> StandardMaterial3D:
	var material := _make_material()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.render_priority = DRAWN_AS_COLOUR
	return stay_in_front(material)


## What to put on a mesh to show it with a ghost material: its shape first, its colours after.
static func see_through(ghost: StandardMaterial3D) -> ShaderMaterial:
	var shape := ShaderMaterial.new()
	shape.shader = DEPTH_ONLY
	shape.render_priority = DRAWN_AS_SHAPE
	shape.next_pass = ghost
	return shape


## Unlit, for things that glow or lie flat on the floor.
static func flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func box(size: Vector3, radius: float, color: Color, at := Vector3.ZERO, turn := Vector3.ZERO,
		shade := 0.25) -> void:
	var half := size / 2.0
	var r := minf(radius, minf(half.x, minf(half.y, half.z)))
	var inner := half - Vector3.ONE * r
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for axis in 3:
		for side in [-1.0, 1.0]:
			var u := (axis + 1) % 3
			var v := (axis + 2) % 3
			var steps_u := _steps(half[u], r)
			var steps_v := _steps(half[v], r)
			var first := points.size()
			for a in steps_u:
				for b in steps_v:
					var on_cube := Vector3.ZERO
					on_cube[axis] = half[axis] * side
					on_cube[u] = a
					on_cube[v] = b
					var center := on_cube.clamp(-inner, inner)
					var normal := (on_cube - center).normalized()
					if r <= 0.0:
						normal = Vector3.ZERO
						normal[axis] = side
					points.append(center + normal * r)
					normals.append(normal)
			var row := steps_v.size()
			for i in steps_u.size() - 1:
				for j in row - 1:
					var c := first + i * row + j
					if side > 0:
						indices.append_array([c, c + 1, c + row, c + 1, c + row + 1, c + row])
					else:
						indices.append_array([c, c + row, c + 1, c + 1, c + row, c + row + 1])
	_add(points, normals, indices, color, at, turn, shade)


## The same as a box that lies in the floor, for what a room has many of: made of a few large triangles, and without
## the underside. The rounded edge is one slope, which is lit as if it were round.
func slab(size: Vector3, radius: float, color: Color, at := Vector3.ZERO, shade := 0.25) -> void:
	var half := size / 2.0
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for corner in 4:
		var turn := Basis(Vector3.UP, -corner * PI / 2)
		# The corner itself, on the flat top.
		var flat := Vector3(1 if corner in [0, 3] else -1, 0, 1 if corner < 2 else -1) * (half - Vector3.ONE * radius)
		points.append(flat + Vector3(0, half.y, 0))
		normals.append(Vector3.UP)
		# Around it, at the foot of the slope and at the bottom.
		for low: float in [half.y - radius, -half.y]:
			for i in 3:
				var out := turn * Vector3(cos(i * PI / 4), 0, sin(i * PI / 4))
				points.append(flat + out * radius + Vector3(0, low, 0))
				normals.append(out)
		var here := corner * 7
		var next := (corner + 1) % 4 * 7
		indices.append_array([here, here + 1, here + 2, here, here + 2, here + 3, here, here + 3, next + 1, here, next + 1, next])
		for side: Array in [[here + 1, here + 2], [here + 2, here + 3], [here + 3, next + 1]]:
			indices.append_array([side[0], side[0] + 3, side[1] + 3, side[0], side[1] + 3, side[1]])
	indices.append_array([0, 7, 14, 0, 14, 21])
	_add(points, normals, indices, color, at, Vector3.ZERO, shade)


func ball(radii: Vector3, color: Color, at := Vector3.ZERO, turn := Vector3.ZERO,
		shade := 0.25, segments := 20) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = segments
	mesh.rings = segments / 2
	_add_primitive(mesh, color, at, turn, shade, radii)


## A long round shape of as few triangles as it can do with, two for every side of every ring: for a body so small
## that a `ball` is a waste. It lies along z, with a point at both ends.
func pod(radii: Vector3, color: Color, at := Vector3.ZERO, shade := 0.25, sides := 6, rings := 3) -> void:
	var points := PackedVector3Array([Vector3(0, 0, -radii.z)])
	var normals := PackedVector3Array([Vector3.FORWARD])
	var indices := PackedInt32Array()
	for i in rings:
		var along := PI * (i + 1) / (rings + 1)
		for side in sides:
			var round_it := Vector2.from_angle(TAU * side / sides) * sin(along)
			var out := Vector3(round_it.x, round_it.y, -cos(along))
			points.append(out * radii)
			normals.append((out / radii).normalized())
	points.append(Vector3(0, 0, radii.z))
	normals.append(Vector3.BACK)
	var last := points.size() - 1
	for side in sides:
		var next := (side + 1) % sides
		indices.append_array([0, 1 + side, 1 + next])
		for i in rings - 1:
			var here := 1 + i * sides
			indices.append_array([here + side, here + sides + side, here + sides + next, here + side, here + sides + next, here + next])
		indices.append_array([last, last - sides + next, last - sides + side])
	_add(points, normals, indices, color, at, Vector3.ZERO, shade)


func cone(bottom: float, top: float, height: float, color: Color, at := Vector3.ZERO,
		turn := Vector3.ZERO, shade := 0.25) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 18
	mesh.rings = 1
	_add_primitive(mesh, color, at, turn, shade, Vector3.ONE)


## A round rod along a bent line, as thick at each point as its radius there, ending in a point.
## It is one smooth shape, for a horn or a tail: a row of balls would show as beads and cost far
## more. The colour runs from `from` at the start to `to` at the tip. The start is left open, so
## sink it into something.
func tube(path: PackedVector3Array, radii: PackedFloat32Array, from: Color, to: Color, sides := 8) -> void:
	var first := _points.size()
	var across := Vector3.UP
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		# Carried from ring to ring, so the rod never twists.
		if absf(across.dot(along)) > 0.99:
			across = Vector3.RIGHT
		across = (across - along * across.dot(along)).normalized()
		var other := along.cross(across)
		for side in sides:
			var out := across * cos(TAU * side / sides) + other * sin(TAU * side / sides)
			_points.append(path[i] + out * radii[i])
			_normals.append(out)
			_colors.append(from.lerp(to, i / (path.size() - 1.0)))
	var tip := _points.size()
	var end := (path[-1] - path[-2]).normalized()
	_points.append(path[-1] + end * radii[-1])
	_normals.append(end)
	_colors.append(to)
	for i in path.size():
		for side in sides:
			var a := first + i * sides + side
			var b := first + i * sides + (side + 1) % sides
			if i == path.size() - 1:
				_wind(a, b, tip)
			else:
				_wind(a, b, b + sides)
				_wind(a, b + sides, a + sides)


## Adds a triangle of points that are already there, wound so that it is seen from outside.
func _wind(a: int, b: int, c: int) -> void:
	var out := (_points[c] - _points[a]).cross(_points[b] - _points[a])
	var faces := _normals[a] + _normals[b] + _normals[c]
	_indices.append_array([a, b, c] if out.dot(faces) > 0.0 else [a, c, b])


## Makes everything built so far thin out towards the bottom: solid from `high` up, gone at
## `low`. Only shows with a see-through material.
func fade_out(low: float, high: float) -> void:
	for i in _points.size():
		_colors[i].a *= clampf(inverse_lerp(low, high, _points[i].y), 0.0, 1.0)


## Leaves out every triangle that faces away from a camera in this direction, for models that
## never turn. Judged by the triangle itself, because the normals are rounded off.
func drop_hidden(to_camera: Vector3) -> void:
	var seen := MeshKit.new()
	# In the order they were made, so that a piece is the same wherever in the room it was made.
	seen.add_visible(self, to_camera, false)
	seen.put_nearest_first()
	_points = seen._points
	_normals = seen._normals
	_colors = seen._colors
	_indices = seen._indices


## Adds what another kit has built, without what `drop_hidden` would leave out. Call `put_nearest_first` after the last.
func add_visible(other: MeshKit, to_camera: Vector3, by_depth := true) -> void:
	var points := other._points
	var corners := other._indices
	# Where each point went, or -1.
	var moved := PackedInt32Array()
	moved.resize(points.size())
	moved.fill(-1)
	for i in range(0, corners.size(), 3):
		var a := points[corners[i]]
		var b := points[corners[i + 1]]
		var c := points[corners[i + 2]]
		# Godot's front faces run clockwise, so this points out of the model.
		if (c - a).cross(b - a).dot(to_camera) <= 0.0:
			continue
		# By its farthest corner: a large slab under everything goes last.
		var layer := floori(minf(minf(a.dot(to_camera), b.dot(to_camera)), c.dot(to_camera)) / LAYER) if by_depth else 0
		if not _layers.has(layer):
			_layers[layer] = PackedInt32Array()
		for j in 3:
			var old := corners[i + j]
			if moved[old] < 0:
				moved[old] = _points.size()
				_points.append(points[old])
				_normals.append(other._normals[old])
				_colors.append(other._colors[old])
			_layers[layer].append(moved[old])


## What `add_visible` added is drawn from the camera backwards. The phone then skips all stone that lies behind other
## stone, instead of working out its colour first: that made a whole room a quarter faster.
func put_nearest_first() -> void:
	var depths := _layers.keys()
	depths.sort()
	depths.reverse()
	for depth: int in depths:
		_indices.append_array(_layers[depth])
	_layers.clear()


## A flat-topped block with any outline, given as points in x and z. For shapes a box cannot
## make, such as the wedge-shaped steps of a stair that turns.
func prism(outline: PackedVector2Array, top: float, bottom: float, color: Color, at := Vector3.ZERO,
		shade := 0.25) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var corners := Geometry2D.triangulate_polygon(outline)
	for i in range(0, corners.size(), 3):
		var face: Array[Vector3] = []
		for j in 3:
			var corner := outline[corners[i + j]]
			face.append(Vector3(corner.x, top, corner.y))
		_face(points, normals, indices, face, Vector3.UP)
	var middle := Vector2.ZERO
	for corner in outline:
		middle += corner / outline.size()
	for i in outline.size():
		var from := outline[i]
		var to := outline[(i + 1) % outline.size()]
		var out := (to - from).orthogonal().normalized()
		if out.dot((from + to) / 2 - middle) < 0:
			out = -out
		var side: Array[Vector3] = [Vector3(from.x, top, from.y), Vector3(to.x, top, to.y),
			Vector3(to.x, bottom, to.y), Vector3(from.x, bottom, from.y)]
		_face(points, normals, indices, [side[0], side[1], side[2]], Vector3(out.x, 0, out.y))
		_face(points, normals, indices, [side[0], side[2], side[3]], Vector3(out.x, 0, out.y))
	_add(points, normals, indices, color, at, Vector3.ZERO, shade)


## One flat triangle, seen from the side its normal points to. The light falls on it as if it faced `lit_as`.
func facet(corners: Array, normal: Vector3, color: Color, lit_as: Vector3) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var face: Array[Vector3] = [corners[0], corners[1], corners[2]]
	_face(points, normals, indices, face, normal)
	normals.fill(lit_as)
	_add(points, normals, indices, color, Vector3.ZERO, Vector3.ZERO, 0.0)


## Like `tube`, but open at both ends and standing straight: for a shape that is seen from inside too.
func sleeve(path: PackedVector3Array, radii: PackedFloat32Array, color: Color, sides: int) -> void:
	var first := _points.size()
	for i in path.size():
		for side in sides:
			var out := Vector3(sin(TAU * side / sides), 0, cos(TAU * side / sides))
			_points.append(path[i] + out * radii[i])
			_normals.append(out)
			_colors.append(color)
	for i in path.size() - 1:
		for side in sides:
			var a := first + i * sides + side
			var b := first + i * sides + (side + 1) % sides
			_wind(a, b, b + sides)
			_wind(a, b + sides, a + sides)


## A flat strip along a bent line, which lies on what `up` points away from. Half as wide at each point as its
## number there, so with 0 at the end it runs out in a point. It has a colour at each point, and another along its edges.
func ribbon(path: PackedVector3Array, halves: PackedFloat32Array, up: Vector3, middle: PackedColorArray, edge: PackedColorArray) -> void:
	var first := _points.size()
	for i in path.size():
		var before := (path[i] - path[maxi(i - 1, 0)]).normalized()
		var after := (path[mini(i + 1, path.size() - 1)] - path[i]).normalized()
		var side := up.cross(before + after).normalized()
		for way: float in [-1.0, 0.0, 1.0]:
			_points.append(path[i] + side * halves[i] * way)
			_normals.append(up)
			_colors.append(middle[i] if way == 0.0 else edge[i])
	for i in range(first, first + path.size() * 3 - 3, 3):
		for j: int in [i, i + 1]:
			_wind(j, j + 1, j + 3)
			_wind(j + 1, j + 4, j + 3)


## One flat triangle, wound so that it is seen from the side its normal points to.
static func _face(points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		corners: Array[Vector3], normal: Vector3) -> void:
	if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0:
		corners = [corners[0], corners[2], corners[1]]
	for corner in corners:
		indices.append(points.size())
		points.append(corner)
		normals.append(normal)


func build() -> ArrayMesh:
	if _points.is_empty():
		return ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func build_node() -> MeshInstance3D:
	return node_of(build())


## A mesh that was built here, as it is shown.
static func node_of(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = solid_material()
	return node


static func _make_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	# Lit at the corners of the triangles, which are small. Doing it per pixel looks the same here,
	# but is far too slow on a phone.
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.roughness = 1.0
	# Everything is matt. Without this a phone still works out a shine for every pixel.
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	return material


static func _steps(half: float, r: float) -> PackedFloat32Array:
	if r <= 0.0:
		# Square corners: one flat face a side.
		return PackedFloat32Array([-half, half])
	if r < SMALL_EDGE:
		return PackedFloat32Array([-half, -half + r, half - r, half])
	return PackedFloat32Array([-half, -half + r * 0.4, -half + r, half - r, half - r * 0.4, half])


func _add_primitive(mesh: PrimitiveMesh, color: Color, at: Vector3, turn: Vector3, shade: float,
		size: Vector3) -> void:
	var arrays := mesh.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		points[i] *= size
		normals[i] = (normals[i] / size).normalized()
	_add(points, normals, arrays[Mesh.ARRAY_INDEX], color, at, turn, shade)


func _add(points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		color: Color, at: Vector3, turn: Vector3, shade: float) -> void:
	var basis := Basis.from_euler(turn)
	var first := _points.size()
	var low := INF
	var high := -INF
	for i in points.size():
		var point := basis * points[i] + at
		low = minf(low, point.y)
		high = maxf(high, point.y)
		_points.append(point)
		_normals.append(basis * normals[i])
	for i in points.size():
		var height := inverse_lerp(low, high, _points[first + i].y) if high > low else 1.0
		_colors.append(color.darkened(shade * (1.0 - height)))
	for index in indices:
		_indices.append(first + index)
