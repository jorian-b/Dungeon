extends RefCounted
## Only what the player would really miss: speed on a phone, and looks that would mislead.


func numbered_rooms() -> Array[RoomState]:
	var rooms: Array[RoomState] = []
	for file in DirAccess.get_files_at("res://rooms"):
		if file.ends_with(".txt"):
			rooms.append(RoomParser.parse(FileAccess.get_file_as_string("res://rooms/" + file)))
	return rooms


## A phone has to draw all of this 60 times a second.
func test_rooms_are_cheap_to_draw(t) -> void:
	for room in numbered_rooms():
		var art := DungeonArt.build(room)
		var triangles := 0
		for node: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
			triangles += node.mesh.get_faces().size() / 3
		t.check(triangles < 50000, "%d triangles" % triangles)
		art.free()
	for enemy in EnemyState.Kind.values():
		var piece := PieceView.new(CharacterArt.enemy(enemy))
		var triangles := 0
		for node: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			triangles += node.mesh.get_faces().size() / 3
		t.check(triangles < 15000, "%d triangles in an enemy" % triangles)
		piece.free()
	t.check(MeshKit.solid_material().specular_mode == BaseMaterial3D.SPECULAR_DISABLED, "no shine to work out")
	t.check(MeshKit.solid_material().shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX, "no light per pixel")
	t.check(CharacterArt.hero() == CharacterArt.hero(), "models are made once")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	t.check(not main.get_node("Sun").shadow_enabled, "no shadow map")
	var camera: Camera3D = main.get_node("RoomView/Camera")
	t.check(DungeonArt.TO_CAMERA.normalized().is_equal_approx(camera.basis.z.normalized()),
		"what the rooms leave out really faces away from the camera")
	main.free()


func test_leaves_out_what_faces_away(t) -> void:
	var kit := MeshKit.new()
	kit.box(Vector3.ONE, 0.1, Color.WHITE)
	kit.drop_hidden(Vector3.UP)
	var bounds := kit.build().get_aabb()
	t.check(is_equal_approx(bounds.end.y, 0.5) and bounds.position.y > -0.45, "the top stays, the underside goes")


## Which way a piece looks matters, so standing still must never turn it.
func test_idling_never_turns_a_body(t) -> void:
	var pieces: Array[PieceView] = [PieceView.make_hero()]
	for kind: EnemyState.Kind in EnemyState.Kind.values():
		var enemy := EnemyState.new()
		enemy.kind = kind
		pieces.append(PieceView.make_enemy(enemy))
	for piece in pieces:
		piece.face(Vector2i.RIGHT)
		var facing := piece.rotation.y
		var turned := false
		for i in 400:
			piece.idle(0.05)
			turned = turned or piece.rotation.y != facing or piece._idle.rotation.y != 0.0
		t.check(not turned, "keeps facing the same way")
		piece.free()


func test_skeletons_cock_their_skulls(t) -> void:
	var hero := PieceView.make_hero()
	var tipped := {}
	var pieces: Array[PieceView] = [hero]
	for kind: EnemyState.Kind in EnemyState.Kind.values():
		var enemy := EnemyState.new()
		enemy.kind = kind
		pieces.append(PieceView.make_enemy(enemy))
	for piece in pieces:
		var most := 0.0
		var looked_aside := false
		for i in 600:
			piece.idle(0.05)
			most = maxf(most, absf(piece._head.rotation.z))
			looked_aside = looked_aside or piece._head.rotation.y != 0.0
		tipped[piece] = most
		t.check(not looked_aside, "a calm head never looks away from where it faces")
	t.check(tipped[hero] == 0.0, "the rogue holds its head straight")
	for piece in pieces.slice(1):
		t.check(tipped[piece] > 0.15, "a skeleton tips its skull to one side now and then")
		t.check(piece._dangle != null or piece._art == CharacterArt.enemy(EnemyState.Kind.HUNTER), "and has something loose")
	var guard := pieces[1]
	guard._show_crosses()
	t.check(guard._head.rotation.z == 0.0 and guard._idle.position == Vector3.ZERO, "a dead one lies still")
	for piece in pieces:
		piece.free()


## On the floor they could be taken for something in the puzzle.
func test_beetles_never_walk_on_the_floor(t) -> void:
	for room in numbered_rooms():
		for route in CritterPlan.make(room).beetle_routes:
			for point in route:
				var tile := Vector2i(roundi(point.x + (room.size.x - 1) / 2.0),
					roundi(point.z + (room.size.y - 1) / 2.0))
				var outside := not Rect2i(Vector2i.ZERO, room.size).has_point(tile)
				# The back wall stands right behind the top row, so its face counts as that row.
				var on_back_wall := point.z < -room.size.y / 2.0 + 0.05 and point.y >= 0.5
				t.check(outside or on_back_wall or room.walls.has(tile), "on a wall")


func test_every_room_has_its_own_cracks_and_moss(t) -> void:
	var seen := {}
	for room in numbered_rooms():
		seen[DungeonArt.look(room)] = true
	t.check(seen.size() == numbered_rooms().size(), "no two rooms are dressed from the same number")
	var room := numbered_rooms()[0]
	t.check(DungeonArt.look(room) == DungeonArt.look(room.copy()), "a room looks the same each time")
	t.check(_points(room) == _points(room.copy()), "and is built the same each time")
	var other := room.copy()
	other.walls = room.walls.duplicate()
	var spare: Vector2i = other.walls.keys()[0]
	other.walls.erase(spare)
	t.check(DungeonArt.look(other) != DungeonArt.look(room), "another layout gets another look")


func _points(room: RoomState) -> PackedVector3Array:
	var built := DungeonArt.build(room)
	var points := PackedVector3Array()
	for mesh: MeshInstance3D in built.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh is ArrayMesh:
			points.append_array(mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	built.free()
	return points


func test_a_mark_is_never_hidden_by_a_see_through_hero(t) -> void:
	var piece := PieceView.new(CharacterArt.enemy(EnemyState.Kind.GUARD))
	var hero := MeshKit.ghost_material().render_priority
	t.check(piece._mark.outline_render_priority > hero and piece._mark.render_priority > piece._mark.outline_render_priority,
		"its edge and then the mark itself are drawn after the hero")
	piece.free()


func test_the_rogue_is_a_ghost_in_stealth(t) -> void:
	var hero := PieceView.make_hero()
	t.root.add_child(hero)
	var body := hero._robe
	hero.set_faded(true)
	t.check(body.mesh == CharacterArt.hero().ghost, "another body")
	var arrays := body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var thin := true
	var solid := true
	for i in points.size():
		thin = thin and (points[i].y > 0.05 or colors[i].a < 0.4)
		solid = solid and (points[i].y < 0.36 or colors[i].a > 0.95)
	t.check(thin and solid, "that thins out towards the floor")
	var tint := hero._skin.albedo_color
	t.check(tint.g > 0.9 and tint.g > tint.r and tint.a > 0.5 and tint.a < 0.8, "still green, but clearly see-through")
	t.check(hero._wisps.emitting, "with wisps under it")
	for i in 30:
		hero.idle(0.1)
	# The bob takes it down to half its height at the lowest.
	t.check(hero._idle.position.y > PieceView.FLOAT * 0.45, "and it floats")
	var eye := hero._eye_meshes[0]
	t.check(eye.material_override.albedo_color.is_equal_approx(PieceView.STEALTH_EYES), "with glowing eyes")
	t.check(eye.scale.x > hero._art.eye_size.x * 1.2 and eye.scale.y < hero._art.eye_size.y * 0.6, "narrowed")
	hero.set_faded(false)
	for i in 30:
		hero.idle(0.1)
	t.check(body.mesh == CharacterArt.hero().body and hero._skin.albedo_color == Color.WHITE
		and not hero._wisps.emitting and hero._idle.position.y < 0.03, "its feet on the floor again out of stealth")
	t.check(eye.material_override.albedo_color.is_equal_approx(hero._art.eye_color), "and its own eyes")
	hero.free()


func test_the_rogue_stabs_down_with_its_dagger(t) -> void:
	var hero := PieceView.make_hero()
	t.root.add_child(hero)
	var rest := hero._weapon.transform
	# The fist is in front of the body, and the blade lies along the arm with its point out to the side.
	t.check(rest.origin.z > 0.2 and (rest.basis * Vector3.DOWN).x > 0.9, "a reverse grip")
	t.check(not hero._streak.visible, "no streak at rest")
	# At the speed of the game: the tests run faster, and then a frame can skip the stab.
	var speed := Engine.time_scale
	Engine.time_scale = 1.0
	hero.stab(0.0)
	var top := 0.0
	var landed := false
	var streak := false
	var until := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < until:
		await t.process_frame
		top = maxf(top, hero._weapon.position.y)
		# Where it lands, the point is down.
		if hero._weapon.position.is_equal_approx(PieceView.STRUCK):
			landed = landed or (hero._weapon.transform.basis * Vector3.DOWN).y < -0.9
		streak = streak or hero._streak.visible
		if landed and hero._weapon.transform.is_equal_approx(rest) and not hero._streak.visible:
			break
	Engine.time_scale = speed
	t.check(top > rest.origin.y + 0.4, "it goes up over its head")
	t.check(landed, "the blade comes down in front, point first")
	t.check(streak and not hero._streak.visible, "with a streak that fades")
	t.check(hero._weapon.transform.is_equal_approx(rest), "and goes back to rest")
	var guard := PieceView.new(CharacterArt.enemy(EnemyState.Kind.GUARD))
	guard.stab(0.0)
	t.check(guard._weapon == null and guard._streak == null, "whoever has no dagger does nothing")
	guard.free()
	hero.free()


func test_a_horn_is_one_smooth_shape(t) -> void:
	var kit := MeshKit.new()
	kit.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 0.2, 0), Vector3(0, 0.4, 0)]),
		PackedFloat32Array([0.1, 0.07, 0.02]), Color.BLACK, Color.WHITE, 8)
	var arrays := kit.build().surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	t.check(indices.size() / 3 == 2 * 2 * 8 + 8, "two triangles a side for each stretch, and a tip")
	var outward := true
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var out := (points[indices[i + 2]] - a).cross(points[indices[i + 1]] - a)
		var middle := (a + points[indices[i + 1]] + points[indices[i + 2]]) / 3
		# Away from the line through the middle of the rod.
		outward = outward and out.dot(Vector3(middle.x, 0, middle.z)) > 0.0
	t.check(outward, "every triangle is seen from outside")
	var bull := PieceView.new(CharacterArt.enemy(EnemyState.Kind.BULL))
	var triangles := 0
	for node: MeshInstance3D in bull.find_children("*", "MeshInstance3D", true, false):
		triangles += node.mesh.get_faces().size() / 3
	t.check(triangles < 9000, "%d triangles in the bull" % triangles)
	bull.free()


func test_a_box_with_square_corners_is_twelve_triangles(t) -> void:
	var kit := MeshKit.new()
	kit.box(Vector3(0.3, 0.15, 0.05), 0.0, Color.WHITE)
	var arrays := kit.build().surface_get_arrays(0)
	t.check(arrays[Mesh.ARRAY_INDEX].size() == 36, "two triangles a side")
	var straight := true
	for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		# Stored normals are packed, so they come back a hair off.
		straight = straight and absf(normal.abs().dot(Vector3.ONE) - 1.0) < 0.001
	t.check(straight, "every side faces straight out")


func test_no_icon_is_cut_off(t) -> void:
	for file in DirAccess.get_files_at("res://src/art/icons"):
		if file.ends_with(".svg"):
			var image := (load("res://src/art/icons/" + file) as Texture2D).get_image()
			var inside := Rect2i(Vector2i.ZERO, image.get_size()).grow(-2)
			t.check(inside.encloses(image.get_used_rect()), "%s stays clear of its edges: %s of %s" % [
				file, image.get_used_rect(), image.get_size()])


func test_the_dark_takes_the_eyes_of_the_hero_too(t) -> void:
	for hidden: bool in [false, true]:
		var hero := PieceView.make_hero()
		t.root.add_child(hero)
		hero.set_faded(hidden)
		for i in 10:
			hero.idle(0.1)
		var tween := hero.create_tween().set_parallel()
		hero.swallow(tween, 0.0, 1.0)
		tween.custom_step(2.0)
		# It keeps breathing and blinking as it goes.
		for i in 10:
			hero.idle(0.1)
		t.check(hero._eye_meshes[0].material_override.albedo_color.is_equal_approx(Color.BLACK),
			"black eyes, %s" % ("as a ghost" if hidden else "on its feet"))
		hero.free()
