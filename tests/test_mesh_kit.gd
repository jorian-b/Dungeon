extends RefCounted


func test_rounded_box_has_the_right_size(t) -> void:
	var kit := MeshKit.new()
	kit.box(Vector3(1, 0.5, 2), 0.1, Color.RED, Vector3(0, 1, 0))
	var bounds := kit.build().get_aabb()
	t.check(bounds.size.is_equal_approx(Vector3(1, 0.5, 2)), "size")
	t.check(bounds.get_center().is_equal_approx(Vector3(0, 1, 0)), "place")


func test_shapes_face_outwards(t) -> void:
	for shape in ["box", "ball", "cone"]:
		var kit := MeshKit.new()
		match shape:
			"box": kit.box(Vector3.ONE, 0.1, Color.RED)
			"ball": kit.ball(Vector3.ONE * 0.5, Color.RED)
			"cone": kit.cone(0.5, 0.2, 1.0, Color.RED)
		var arrays := kit.build().surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var wrong := 0
		for i in range(0, indices.size(), 3):
			var a := points[indices[i]]
			var side := (points[indices[i + 1]] - a).cross(points[indices[i + 2]] - a)
			# Godot draws the side whose corners run clockwise.
			if side.dot(a + points[indices[i + 1]] + points[indices[i + 2]]) > 0.0001:
				wrong += 1
		t.check(wrong == 0, "%s: %d triangles inside out" % [shape, wrong])


func test_everything_is_one_mesh(t) -> void:
	var kit := MeshKit.new()
	kit.ball(Vector3.ONE, Color.RED)
	kit.cone(1, 0, 1, Color.BLUE)
	t.check(kit.build().get_surface_count() == 1, "one surface, so one draw")
