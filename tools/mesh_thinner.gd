extends RefCounted
## Thins out a mesh to any number of triangles. It merges points into a neighbour, each time where
## that changes the skin the least. The order of the merges is found once, so any amount is quick
## to show after that. Points only disappear and never move: normals, colours and blend shapes stay
## right.

var full := 0
var _mesh: ArrayMesh
## Per surface: the arrays, the blend shapes, the merges as [from, to], and the triangles left after each.
var _surfaces: Array[Dictionary] = []


func _init(mesh: ArrayMesh) -> void:
	_mesh = mesh
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var surface := {"arrays": arrays, "shapes": mesh.surface_get_blend_shape_arrays(i), "merges": [], "left": PackedInt32Array()}
		if mesh.surface_get_primitive_type(i) == Mesh.PRIMITIVE_TRIANGLES:
			if arrays[Mesh.ARRAY_INDEX] == null:
				arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(range(arrays[Mesh.ARRAY_VERTEX].size()))
			_plan(surface)
			full += arrays[Mesh.ARRAY_INDEX].size() / 3
		_surfaces.append(surface)


## The mesh with about this part of its triangles, from 0 to 1.
func thinned(part: float) -> ArrayMesh:
	var made := ArrayMesh.new()
	made.blend_shape_mode = _mesh.blend_shape_mode
	for i in _mesh.get_blend_shape_count():
		made.add_blend_shape(_mesh.get_blend_shape_name(i))
	for i in _surfaces.size():
		var surface := _surfaces[i]
		var arrays: Array = surface.arrays.duplicate()
		var primitive := _mesh.surface_get_primitive_type(i)
		if primitive == Mesh.PRIMITIVE_TRIANGLES:
			arrays[Mesh.ARRAY_INDEX] = _order(surface, int(round(arrays[Mesh.ARRAY_INDEX].size() / 3 * part)))
		made.add_surface_from_arrays(primitive, arrays, surface.shapes)
		made.surface_set_material(i, _mesh.surface_get_material(i))
	for key in _mesh.get_meta_list():
		made.set_meta(key, _mesh.get_meta(key))
	return made


func _order(surface: Dictionary, wanted: int) -> PackedInt32Array:
	var order: PackedInt32Array = surface.arrays[Mesh.ARRAY_INDEX]
	var group: PackedInt32Array = surface.group
	var members: Array = surface.members
	var normals: Variant = surface.arrays[Mesh.ARRAY_NORMAL]
	var goes := PackedInt32Array(range(members.size()))
	for i in surface.merges.size():
		if surface.left[i] < wanted:
			break
		goes[surface.merges[i][0]] = surface.merges[i][1]
	var made := PackedInt32Array()
	for t in range(0, order.size(), 3):
		var corners := []
		for c in 3:
			var g := group[order[t + c]]
			while goes[g] != g:
				g = goes[g]
			corners.append(g)
		if corners[0] == corners[1] or corners[1] == corners[2] or corners[0] == corners[2]:
			continue
		for c in 3:
			var from := order[t + c]
			var best: int = from if group[from] == corners[c] else members[corners[c]][0]
			# Where a spot has several points, at a hard edge, take the one that faces the same way.
			if group[from] != corners[c] and normals != null:
				for other: int in members[corners[c]]:
					if normals[other].dot(normals[from]) > normals[best].dot(normals[from]):
						best = other
			made.append(best)
	return made


func _plan(surface: Dictionary) -> void:
	var points: PackedVector3Array = surface.arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = surface.arrays[Mesh.ARRAY_INDEX]
	# Points on the same spot count as one.
	var spots := {}
	var group := PackedInt32Array()
	var members := []
	var at := PackedVector3Array()
	for i in points.size():
		var spot := points[i].snappedf(0.00001)
		if not spots.has(spot):
			spots[spot] = members.size()
			members.append([])
			at.append(points[i])
		group.append(spots[spot])
		members[spots[spot]].append(i)
	surface.group = group
	surface.members = members
	var faces := []
	var faces_of := []
	var bend := []
	for i in at.size():
		faces_of.append({})
		bend.append(PackedFloat64Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0]))
	var uses := {}
	var left := 0
	for t in range(0, order.size(), 3):
		var face := [group[order[t]], group[order[t + 1]], group[order[t + 2]]]
		faces.append(face)
		if face[0] == face[1] or face[1] == face[2] or face[0] == face[2]:
			continue
		left += 1
		var across := (at[face[1]] - at[face[0]]).cross(at[face[2]] - at[face[0]])
		for c in 3:
			faces_of[face[c]][faces.size() - 1] = true
			_add_plane(bend[face[c]], across.normalized(), at[face[0]], across.length())
			var edge := Vector2i(mini(face[c], face[(c + 1) % 3]), maxi(face[c], face[(c + 1) % 3]))
			uses[edge] = [] if not uses.has(edge) else uses[edge]
			uses[edge].append(across.normalized())
	var heap := []
	var version := PackedInt32Array()
	version.resize(at.size())
	for edge: Vector2i in uses:
		# An open rim holds its place.
		if uses[edge].size() == 1:
			var along := at[edge.y] - at[edge.x]
			var side := along.cross(uses[edge][0]).normalized()
			for end in [edge.x, edge.y]:
				_add_plane(bend[end], side, at[edge.x], along.length_squared() * 10.0)
	for edge: Vector2i in uses:
		_push(heap, _best(edge.x, edge.y, bend, at, version))
	while not heap.is_empty():
		var next := _pop(heap)
		var from: int = next[1]
		var to: int = next[2]
		if version[from] != next[3] or version[to] != next[4]:
			continue
		if not _may_merge(from, to, faces, faces_of, at):
			if next[5]:
				_push(heap, [_cost(bend[from], bend[to], at[from]), to, from, version[to], version[from], false])
			continue
		for f: int in faces_of[from].keys():
			var face: Array = faces[f]
			if to in face:
				left -= 1
				for corner: int in face:
					faces_of[corner].erase(f)
			else:
				face[face.find(from)] = to
				faces_of[to][f] = true
		for i in 10:
			bend[to][i] += bend[from][i]
		version[from] += 1
		version[to] += 1
		surface.merges.append([from, to])
		surface.left.append(left)
		for near: int in _around(to, faces, faces_of):
			_push(heap, _best(to, near, bend, at, version))


func _around(point: int, faces: Array, faces_of: Array) -> Dictionary:
	var near := {}
	for f: int in faces_of[point]:
		for corner: int in faces[f]:
			if corner != point:
				near[corner] = true
	return near


## Not if it folds the skin over, or pinches it together.
func _may_merge(from: int, to: int, faces: Array, faces_of: Array, at: PackedVector3Array) -> bool:
	var shared := 0
	var near := _around(to, faces, faces_of)
	for each: int in _around(from, faces, faces_of):
		if near.has(each):
			shared += 1
	var both := 0
	for f: int in faces_of[from]:
		var face: Array = faces[f]
		if to in face:
			both += 1
			continue
		var i: int = face.find(from)
		var b := at[face[(i + 1) % 3]]
		var c := at[face[(i + 2) % 3]]
		var before := (b - at[from]).cross(c - at[from]).normalized()
		var after := (b - at[to]).cross(c - at[to]).normalized()
		if before.dot(after) < 0.3:
			return false
	return both > 0 and shared == both


func _best(a: int, b: int, bend: Array, at: PackedVector3Array, version: PackedInt32Array) -> Array:
	var to_b := _cost(bend[a], bend[b], at[b])
	var to_a := _cost(bend[a], bend[b], at[a])
	return [to_b, a, b, version[a], version[b], true] if to_b <= to_a else [to_a, b, a, version[b], version[a], true]


## How far a point is from the planes that met at a spot, squared and by their size, in ten numbers.
static func _add_plane(sum: PackedFloat64Array, n: Vector3, on: Vector3, weight: float) -> void:
	var d := -n.dot(on)
	var plane := [n.x, n.y, n.z, d]
	var i := 0
	for a in 4:
		for b in range(a, 4):
			sum[i] += plane[a] * plane[b] * weight
			i += 1


static func _cost(p: PackedFloat64Array, q: PackedFloat64Array, v: Vector3) -> float:
	return (p[0] + q[0]) * v.x * v.x + (p[4] + q[4]) * v.y * v.y + (p[7] + q[7]) * v.z * v.z + p[9] + q[9] \
		+ 2.0 * ((p[1] + q[1]) * v.x * v.y + (p[2] + q[2]) * v.x * v.z + (p[5] + q[5]) * v.y * v.z \
		+ (p[3] + q[3]) * v.x + (p[6] + q[6]) * v.y + (p[8] + q[8]) * v.z)


static func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0 and heap[(i - 1) / 2][0] > item[0]:
		heap[i] = heap[(i - 1) / 2]
		i = (i - 1) / 2
	heap[i] = item


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	var i := 0
	while true:
		var child := i * 2 + 1
		if child >= heap.size():
			break
		if child + 1 < heap.size() and heap[child + 1][0] < heap[child][0]:
			child += 1
		if heap[child][0] >= last[0]:
			break
		heap[i] = heap[child]
		i = child
	heap[i] = last
	return top
