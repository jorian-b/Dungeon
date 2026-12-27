extends RefCounted
## Only what the player would really miss: speed on a phone, and looks that would mislead.


func numbered_rooms() -> Array[RoomState]:
	var rooms: Array[RoomState] = []
	for file in DirAccess.get_files_at("res://rooms"):
		if file.ends_with(".txt"):
			rooms.append(RoomParser.parse(FileAccess.get_file_as_string("res://rooms/" + file)))
	return rooms


func triangles(model: Node) -> int:
	var count := 0
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		count += node.mesh.get_faces().size() / 3
	return count


## A phone has to draw all of this 60 times a second.
func test_rooms_are_cheap_to_draw(t) -> void:
	for room in numbered_rooms():
		var art := DungeonArt.build(room)
		t.check(triangles(art) < 50000, "%d triangles" % triangles(art))
		art.free()
	for enemy in EnemyState.Kind.values():
		var piece := PieceView.new(CharacterArt.enemy(enemy))
		t.check(triangles(piece) < 15000, "%d triangles in an enemy" % triangles(piece))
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
func test_idling_never_turns_a_body_or_a_head(t) -> void:
	var pieces: Array[PieceView] = [PieceView.make_hero()]
	for kind: EnemyState.Kind in EnemyState.Kind.values():
		var enemy := EnemyState.new()
		enemy.kind = kind
		pieces.append(PieceView.make_enemy(enemy))
	for piece in pieces:
		piece.face(Vector2i.RIGHT)
		var facing := piece.rotation.y
		var turned := false
		for i in 600:
			piece.idle(0.05)
			turned = turned or piece.rotation.y != facing or piece._idle.rotation.y != 0.0 or piece._head.rotation.y != 0.0
		t.check(not turned, "keeps facing the same way")
		piece.free()


## The exit tile has to look like no other tile, without anything in the way on its open sides.
func test_the_exit_has_a_light_in_each_front_corner(t) -> void:
	for room in numbered_rooms():
		for down: bool in [false, true]:
			var built := DungeonArt.build(room, down)
			var lights := built.get_node("DoorLights")
			t.check(lights.get_child_count() == 2, "two flames")
			for light: Node3D in lights.get_children():
				var from := light.position - CritterPlan.tile_center(room.exit, room.size)
				t.check(absf(from.x) > 0.3 and absf(from.x) < 0.5 and from.z > 0.2 and from.z < 0.5, "in a front corner: %s" % from)
			built.free()


func test_the_lights_of_the_exit_stand_clear_of_the_bars(t) -> void:
	for text: String in ["#E#\n.W.\nS..", "E..\n#W.\nS..", "..E\n.W#\nS.."]:
		var room := RoomParser.parse(text)
		t.check(room != null, RoomParser.last_error)
		var side := DungeonArt.gate_side(room, room.exit)
		for post in DungeonArt.exit_posts(room):
			for bar in DungeonArt.bar_offsets(side):
				# As RoomView stands them: on the line between the two tiles.
				var at := bar + Vector3(side.x, 0, side.y) * (0.5 - DungeonArt.BARS_OUT)
				var apart := (at - post).abs()
				t.check(maxf(apart.x, apart.z) > 0.125 + 0.085, "clear of the bars: %s %s" % [side, post])


func test_the_open_gate_of_a_boss_is_gone_under_the_floor(t) -> void:
	var room := RoomParser.parse(FileAccess.get_file_as_string("res://rooms/102.txt"))
	room.enemies.clear()
	var bars := DungeonArt.make_bars(Vector2i.DOWN) as MeshInstance3D
	var top := bars.mesh.get_aabb().end.y
	t.check(top > 0.6, "it stands well above the timed spikes: %.2f" % top)
	t.check(top + RoomView._lid_height(room, room.exit) < 0.0, "and nothing of it sticks out once it is open")
	bars.free()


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
	t.check(_points(room) == _points(room.copy()), "a room is built the same each time")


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
	t.check(hero._wisps.emitting, "with wisps under it")
	for i in 30:
		hero.idle(0.1)
	# The bob takes it down to half its height at the lowest.
	t.check(hero._idle.position.y > PieceView.FLOAT * 0.45, "and it floats")
	var eye := hero._eye_meshes[0]
	hero.set_faded(false)
	for i in 30:
		hero.idle(0.1)
	t.check(body.mesh == CharacterArt.hero().body and hero._skin.albedo_color == Color.WHITE
		and not hero._wisps.emitting and hero._idle.position.y < 0.03, "its feet on the floor again out of stealth")
	t.check(eye.material_override.albedo_color.is_equal_approx(hero._art.eye_color), "and its own eyes")
	hero.free()


func test_the_rogue_thrusts_its_dagger_out_in_front(t) -> void:
	var hero := PieceView.make_hero()
	t.root.add_child(hero)
	var rest := hero._weapon.transform
	hero.stab(0.0)
	# Stepped by hand: the first frame can take longer than the drawing back does.
	var tween: Tween = t.get_processed_tweens().back()
	var back := rest.origin.z
	var landed := false
	while tween.custom_step(1.0 / 60):
		back = minf(back, hero._weapon.position.z)
		# Where it lands, the point is ahead.
		if hero._weapon.position.is_equal_approx(PieceView.THRUST):
			landed = landed or (hero._weapon.transform.basis * Vector3.DOWN).z > 0.9
	t.check(back < rest.origin.z - 0.2, "it is drawn back first")
	t.check(landed, "then thrust out in front, point first")
	t.check(hero._weapon.transform.is_equal_approx(rest), "and goes back to rest")
	hero.free()


func test_a_horn_is_one_smooth_shape(t) -> void:
	var kit := MeshKit.new()
	kit.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, 0.2, 0), Vector3(0, 0.4, 0)]),
		PackedFloat32Array([0.1, 0.07, 0.02]), Color.BLACK, Color.WHITE, 8)
	var arrays := kit.build().surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var outward := true
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var out := (points[indices[i + 2]] - a).cross(points[indices[i + 1]] - a)
		var middle := (a + points[indices[i + 1]] + points[indices[i + 2]]) / 3
		# Away from the line through the middle of the rod.
		outward = outward and out.dot(Vector3(middle.x, 0, middle.z)) > 0.0
	t.check(outward, "every triangle is seen from outside")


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


func test_a_sound_shows_through_the_walls(t) -> void:
	var wave := AirArt.sound_wave()
	var material: StandardMaterial3D = wave.material_override
	t.check(material.no_depth_test and material.render_priority == MeshKit.DRAWN_LAST, "the ring is drawn over the terrain")
	t.check(material.stencil_compare == BaseMaterial3D.STENCIL_COMPARE_NOT_EQUAL and material.stencil_reference == MeshKit.IN_FRONT,
		"but not where a character is")
	var body := MeshKit.piece_material()
	t.check(body.stencil_flags == BaseMaterial3D.STENCIL_FLAG_WRITE and body.stencil_reference == MeshKit.IN_FRONT,
		"a character marks where it is")
	t.check(MeshKit.solid_material().stencil_mode == BaseMaterial3D.STENCIL_MODE_DISABLED, "the terrain doesn't")
	wave.free()


## The dagger goes in where the enemy stands. In a room the streak was hidden inside that enemy.
func test_the_streak_of_a_stab_shows_over_the_enemy(t) -> void:
	var hero := PieceView.make_hero()
	var material: StandardMaterial3D = hero._streak.material_override
	t.check(material.no_depth_test and material.render_priority == MeshKit.DRAWN_LAST, "drawn over whoever is struck")
	hero.free()


## While it fades away in a doorway the hero is black, and only colour: with its shape it kept
## the dark of the doorway from being drawn over it, and showed up as a grey figure.
func test_the_hero_fades_into_a_doorway_without_its_shape(t) -> void:
	var hero := PieceView.make_hero()
	t.root.add_child(hero)
	var tween := hero.create_tween().set_parallel()
	hero.swallow(tween, 0.0, 0.1)
	t.check(hero._meshes[0].material_override is ShaderMaterial, "it has its shape while it turns black")
	await tween.finished
	t.check(hero._meshes.all(func(mesh: MeshInstance3D) -> bool: return mesh.material_override == hero._skin),
		"and none while it fades away")
	t.check(is_zero_approx(hero._skin.albedo_color.a), "until nothing is left")
	hero.set_faded(true)
	t.check(hero._meshes[0].material_override is ShaderMaterial, "shown again, it has its shape back")
	hero.free()


func test_scenery_in_pieces_keeps_what_did_not_change(t) -> void:
	var room := RoomParser.parse(".....E\n......\n......\n......\n......\nS.....\n")
	var pieces := {}
	var first := DungeonArt.build(room, false, 7, pieces)
	t.check(pieces.size() == 36 and not pieces.has(room.exit) and pieces.has("around"),
		"a piece for every tile, and one for all that is around them: %d" % pieces.size())
	var before := {}
	for tile in pieces:
		before[tile] = pieces[tile].mesh
	room.walls[Vector2i(2, 2)] = true
	var second := DungeonArt.build(room, false, 7, pieces)
	var changed := pieces.keys().filter(func(tile: Variant) -> bool: return pieces[tile].mesh != before[tile])
	t.check(changed == [Vector2i(2, 2)], "a wall more makes one piece anew: %s" % [changed])
	var shown := second.find_children("*", "MeshInstance3D", true, false).map(func(node: MeshInstance3D) -> Mesh: return node.mesh)
	t.check(shown.has(before[Vector2i(4, 4)]) and shown.has(pieces[Vector2i(2, 2)].mesh), "and the room shows them all")
	room.size = Vector2i(6, 5)
	room.hero = Vector2i(0, 4)
	var third := DungeonArt.build(room, false, 7, pieces)
	t.check(pieces.size() == 30 and pieces["around"].mesh != before["around"], "a smaller room drops what fell off: %d" % pieces.size())
	for made: Node in [first, second, third]:
		made.free()


func test_scenery_in_pieces_looks_like_the_whole(t) -> void:
	var room := RoomParser.parse("..#.E\n.#x..\n.o=#.\nS....\n")
	var whole := DungeonArt.build(room)
	var apart := DungeonArt.build(room, false, null, {})
	var count := func(root: Node) -> int:
		var points := 0
		for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", false, false):
			if node.material_override is ShaderMaterial and node.material_override.shader == DungeonArt.STONE_SHADER:
				points += node.mesh.surface_get_array_len(0)
		return points
	t.check(count.call(whole) > 1000 and count.call(apart) == count.call(whole),
		"as much stone in pieces as in one: %d %d" % [count.call(apart), count.call(whole)])
	whole.free()
	apart.free()


func test_scenery_in_pieces_is_what_a_fresh_build_makes(t) -> void:
	var room := RoomParser.parse("..B.E\n.....\n.....\nS....\n")
	var kept := {}
	var changes: Array[Callable] = [
		func() -> void: room.walls[Vector2i(1, 1)] = true,
		func() -> void: room.walls[Vector2i(1, 0)] = true,
		func() -> void: room.gates[Vector2i(3, 2)] = true,
		func() -> void: room.walls[Vector2i(3, 3)] = true,
		# Next to it: the two become one wall.
		func() -> void: room.walls[Vector2i(2, 3)] = true,
		func() -> void: room.walls[Vector2i(2, 2)] = true,
		func() -> void: room.plates[Vector2i(0, 1)] = true,
		func() -> void: room.spikes[Vector2i(4, 2)] = true,
		func() -> void: room.walls.erase(Vector2i(1, 1)),
		func() -> void: room.hero = Vector2i(0, 2),
	]
	for i in changes.size():
		changes[i].call()
		var fresh := {}
		for made: Node in [DungeonArt.build(room, false, 3, kept), DungeonArt.build(room, false, 3, fresh)]:
			made.free()
		var wrong := fresh.keys().filter(func(tile: Variant) -> bool:
			return kept[tile].mesh.surface_get_arrays(0) != fresh[tile].mesh.surface_get_arrays(0))
		t.check(wrong.is_empty() and kept.size() == fresh.size(), "after change %d nothing old is left: %s" % [i, wrong])


func test_a_wall_tile_at_the_edge_runs_into_the_outer_wall(t) -> void:
	var reach := func(map: String, tile: Vector2i) -> Rect2:
		var art := DungeonArt.new()
		art._room = RoomParser.parse(map)
		return art._wall_reach(tile, Vector2(0.99, 0.98))
	var inside: Rect2 = reach.call("S...E\n.....\n..#..\n.....\n.....\n", Vector2i(2, 2))
	var at_side: Rect2 = reach.call("S...E\n.....\n#....\n.....\n.....\n", Vector2i(0, 2))
	var in_front: Rect2 = reach.call("S...E\n.....\n.....\n.....\n..#..\n", Vector2i(2, 4))
	t.check(inside.end.x < 0.5 and inside.position.x > -0.5, "the capstone of a wall tile inside the room keeps to its tile")
	t.check(at_side.position.x < -0.5 - DungeonArt.RIM_IN and is_equal_approx(at_side.end.x, inside.end.x),
		"at the side it reaches into the outer wall")
	# The front wall fades out towards its top, from above a low wall tile.
	t.check(in_front.end.y > 0.5 + DungeonArt.RIM_IN and is_equal_approx(in_front.position.y, inside.position.y),
		"and in the last row too")
	var walls := RoomParser.parse("S#.#E\n.#...\n...#.\n.##..\n.....\n")
	t.check(DungeonArt.wall_top(walls, Vector2i(1, 0)) == DungeonArt.BACK_TOP and DungeonArt.wall_top(walls, Vector2i(1, 1)) == DungeonArt.BACK_TOP,
		"a line of wall tiles that hangs from the back wall is as high as it")
	t.check(DungeonArt.wall_top(walls, Vector2i(3, 2)) == DungeonArt.LOW_TOP and DungeonArt.wall_top(walls, Vector2i(2, 3)) == DungeonArt.LOW_TOP,
		"any other wall tile is low, so that you see over it")
	var room := RoomParser.parse(".....\n....E\nS....\n.....\n.....\n")
	var built := DungeonArt.build(room)
	var stone: MeshInstance3D = built.find_children("*", "MeshInstance3D", false, false)[0]
	t.check(stone.mesh.get_aabb().size.x > room.size.x + 0.4, "the outer wall stands round the room")
	built.free()


func test_low_walls_between_tiles_join_up(t) -> void:
	var room := RoomParser.parse("S....\n.....\n..#..\n....E\n\n" \
		+ "divider 0 0 down wall\ndivider 1 0 down wall\ndivider 1 0 right wall\n" \
		+ "divider 2 1 down wall\ndivider 3 2 down wall\ndivider 4 2 down wall\n")
	var runs := DungeonArt.fence_runs(room)
	var run_with := func(edge: Vector3i) -> DungeonArt.FenceRun:
		return runs.filter(func(run: DungeonArt.FenceRun) -> bool: return run.edges.has(edge))[0]
	var across: DungeonArt.FenceRun = run_with.call(Vector3i(0, 0, 1))
	t.check(across.edges.size() == 2 and not across.down and across.from == Vector2i(0, 1), "two in a row are one wall")
	t.check(across.start == DungeonArt.FenceEnd.BUTTED, "that runs into the edge of the room")
	t.check(across.end == DungeonArt.FenceEnd.JOINED, "and closes the corner with the one it meets")
	var down: DungeonArt.FenceRun = run_with.call(Vector3i(1, 0, 0))
	t.check(down.down and down.edges.size() == 1 and down.end == DungeonArt.FenceEnd.JOINED and down.start == DungeonArt.FenceEnd.BUTTED,
		"which closes it too")
	t.check(runs.size() == 3, "one along a wall tile is not drawn")
	var beside: DungeonArt.FenceRun = run_with.call(Vector3i(3, 2, 1))
	t.check(beside.edges.size() == 2 and beside.start == DungeonArt.FenceEnd.CORNER_BACK,
		"one that ends at its corner knows which side the wall tile is on")
	t.check(is_equal_approx(beside.shift, -DungeonArt.FENCE_SHIFT) and is_zero_approx(across.shift),
		"and moves aside to line up with that tile's edge")
	t.check(DungeonArt.fence_runs(RoomParser.parse("S...E\n.....\n.....\n\ndivider 2 1 right wall\n"))[0].start == DungeonArt.FenceEnd.FREE,
		"one in the open stands free")
	var wide := func(node: Node3D) -> float:
		var size := (node as MeshInstance3D).get_aabb().size.x
		node.free()
		return size
	t.check(wide.call(DungeonArt.make_fence_wall(1, DungeonArt.FenceEnd.JOINED)) > wide.call(DungeonArt.make_fence_wall()) + 0.1,
		"a wall reaches on into the corner it shares")


## The next room is built ahead, bit by bit, and has to come out the same.
func test_a_room_built_bit_by_bit_is_the_same_room(t) -> void:
	var room := RoomParser.parse("S#.#E\n.#...\n...#.\n.##..\n.....\n")
	var ahead := DungeonArt.begin(room)
	for i in 9:
		ahead.step()
	var roots: Array[Node3D] = [ahead.finish(), DungeonArt.build(room)]
	var stones := roots.map(func(root: Node3D) -> Array:
		return (root.find_children("*", "MeshInstance3D", false, false)[0] as MeshInstance3D).mesh.surface_get_arrays(0))
	t.check(stones[0][Mesh.ARRAY_VERTEX] == stones[1][Mesh.ARRAY_VERTEX] and stones[0][Mesh.ARRAY_COLOR] == stones[1][Mesh.ARRAY_COLOR],
		"the stone is the same")
	t.check(stones[0][Mesh.ARRAY_VERTEX].size() > 1000, "and there is stone")
	for root in roots:
		root.free()
