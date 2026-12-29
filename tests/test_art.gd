extends RefCounted
## Only what the player would really miss: speed on a phone, and looks that would mislead.


func numbered_rooms() -> Array[RoomState]:
	var rooms: Array[RoomState] = []
	for file in DirAccess.get_files_at(Floors.FOLDER):
		if file.ends_with(".txt"):
			rooms.append(RoomParser.parse(FileAccess.get_file_as_string(Floors.FOLDER + "/" + file)))
	return rooms


func triangles(model: Node) -> int:
	var count := 0
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		count += node.mesh.get_faces().size() / 3
	return count


## A phone has to draw all of this 60 times a second. A room check: it looks at every room of the game.
func test_rooms_are_cheap_to_draw(t) -> void:
	for room in numbered_rooms():
		# As hot as a room can be: that has the most in it.
		var art := DungeonArt.build(room, false, null, null, false, [], 1.0)
		t.check(triangles(art) < 50000, "%d triangles" % triangles(art))
		art.free()


func test_enemies_are_cheap_to_draw(t) -> void:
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


## How far a piece that faces down reaches ahead, or behind it, for every tenth of a tile of height. Over a while of standing still.
func reach(piece: PieceView, ahead: bool) -> Dictionary[int, float]:
	var furthest: Dictionary[int, float] = {}
	for i in 25:
		piece.idle(0.17)
		for node: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			if node == piece._weapon or node == piece._streak or not node.mesh is ArrayMesh or piece._stars.is_ancestor_of(node):
				continue
			var at := Transform3D.IDENTITY
			var part: Node3D = node
			while part != piece:
				at = part.transform * at
				part = part.get_parent()
			for point: Vector3 in at * (node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var height := floori(point.y * 10)
				furthest[height] = maxf(furthest.get(height, 0.0), point.z if ahead else -point.z)
	return furthest


## The hero stands on the tile behind an enemy to stab it, so nothing on its back may stick into them there.
func test_the_hero_fits_behind_every_enemy(t) -> void:
	var hero := PieceView.make_hero()
	var ahead := reach(hero, true)
	hero.free()
	for kind: EnemyState.Kind in EnemyState.Kind.values():
		var enemy := EnemyState.new()
		enemy.kind = kind
		enemy.hits = 3
		var piece := PieceView.make_enemy(enemy)
		var behind := reach(piece, false)
		piece.free()
		var overlap := -1.0
		for height in behind:
			if ahead.has(height):
				overlap = maxf(overlap, ahead[height] + behind[height] - 1.0)
		t.check(overlap < 0.03, "%s sticks %.2f tiles into the hero" % [EnemyState.Kind.keys()[kind], overlap])


## On the floor they could be taken for something in the puzzle.
func test_beetles_never_walk_on_the_floor(t) -> void:
	for room in numbered_rooms():
		var by_lava := CritterPlan.make(room, {}, true)
		var routes := CritterPlan.make(room).beetle_routes + by_lava.beetle_routes
		routes.append_array([by_lava.salamander_route, by_lava.slug_route])
		for route in routes:
			for point in route:
				var tile := Vector2i(roundi(point.x + (room.size.x - 1) / 2.0),
					roundi(point.z + (room.size.y - 1) / 2.0))
				var outside := not Rect2i(Vector2i.ZERO, room.size).has_point(tile)
				# The back wall stands right behind the top row, so its face counts as that row.
				var on_back_wall := point.z < -room.size.y / 2.0 + 0.05 and point.y >= 0.5
				t.check(outside or on_back_wall or room.walls.has(tile), "on a wall")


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


## Where a bone is now, in its model. Added up here: without a screen the skeleton itself keeps telling where it rests.
func bone_at(skeleton: Skeleton3D, bone: int) -> Vector3:
	var at := Transform3D.IDENTITY
	while bone >= 0:
		at = skeleton.get_bone_pose(bone) * at
		bone = skeleton.get_bone_parent(bone)
	return at.origin


## How far the last bone of a tail of the scarf is behind the hero, who faces +z.
func tail_behind(hero: PieceView) -> float:
	var scarf := hero._dangle as Skeleton3D
	return -bone_at(scarf, scarf.find_bone("left_2")).z


func test_the_cloth_of_the_rogue_stays_behind_and_comes_to_rest(t) -> void:
	var hero := PieceView.make_hero()
	for i in 60:
		hero.idle(1.0 / 60)
	var resting := tail_behind(hero)
	for i in 12:
		hero.position.z += 0.08
		hero.idle(1.0 / 60)
	t.check(tail_behind(hero) > resting + 0.02, "the scarf streams out behind it")
	for i in 240:
		hero.idle(1.0 / 60)
	t.check(hero._flow._tails.pull.length() < 0.01, "and hangs again when it stands still")
	hero.position.z += 3.0
	hero.idle(1.0 / 60)
	t.check(hero._flow._tails.pull.length() < 0.01, "being put somewhere else is no wind")
	# One very slow frame must not make it fly apart.
	hero.position.z += 0.7
	hero.idle(0.5)
	t.check(hero._flow._tails.pull.length() < 1.5, "nor does a slow frame shake it loose")
	hero.free()


func test_the_hem_never_goes_into_the_floor(t) -> void:
	var hero := PieceView.make_hero()
	var robe := hero._robe.get_parent() as Skeleton3D
	var lowest := INF
	var highest := 0.0
	for i in 120:
		hero.position += Vector3(0.1 * sin(i * 0.3), 0, 0.1 * cos(i * 0.2))
		hero.idle(1.0 / 30)
		for bone in range(1, robe.get_bone_count()):
			var lifted := bone_at(robe, bone).y - robe.get_bone_global_rest(bone).origin.y
			lowest = minf(lowest, lifted)
			highest = maxf(highest, lifted)
	t.check(highest > 0.005 and lowest > -0.001, "it only ever lifts: %.3f to %.3f" % [lowest, highest])
	hero.free()


func test_a_heavy_piece_tips_as_it_goes_and_then_stands_dead_still(t) -> void:
	var guard := PieceView.make_enemy(EnemyState.new())
	for i in 30:
		guard.idle(1.0 / 60)
	t.check(guard._idle.transform.is_equal_approx(Transform3D.IDENTITY), "it does not sway while it stands")
	for i in 7:
		guard.position.z += 1.0 / 7
		guard.idle(1.0 / 60)
	t.check(guard._idle.basis.y.z > 0.1, "it tips the way it goes")
	var back := 0.0
	var jolted := 0.0
	for i in 60:
		guard.idle(1.0 / 60)
		back = minf(back, guard._idle.basis.y.z)
		jolted = maxf(jolted, absf(guard._shield.position.y - guard._art.shield_at.y))
	t.check(back < -0.01, "comes down and rocks back once")
	t.check(jolted > 0.004, "which jolts its shield")
	t.check(guard._idle.basis.y.y > 0.99999, "and stands still again within a second")
	guard.free()


func test_what_a_piece_wears_decides_how_it_goes_and_then_it_is_still(t) -> void:
	for kind: Gait.Kind in [Gait.Kind.SWAY, Gait.Kind.LEAP, Gait.Kind.SQUASH]:
		var name: String = Gait.Kind.keys()[kind]
		var gait := Gait.new(kind)
		var at := Transform3D.IDENTITY
		t.check(gait.advance(1.0 / 60, at) == Transform3D.IDENTITY, "%s: nothing happens while it stands" % name)
		var most := 0.0
		var lowest := 0.0
		var sides: Array[float] = []
		for step in 2:
			var aside := 0.0
			for i in 60:
				if i < 7:
					at.origin.z += 1.0 / 7
				var pose := gait.advance(1.0 / 60, at)
				most = maxf(most, (pose.basis.y - Vector3.UP).length() + pose.origin.y)
				lowest = minf(lowest, pose.origin.y)
				if absf(pose.basis.y.x) > absf(aside):
					aside = pose.basis.y.x
			sides.append(aside)
			t.check(gait.advance(1.0 / 60, at) == Transform3D.IDENTITY, "%s: still again within a second" % name)
		t.check(most > 0.08, "%s: you see it go" % name)
		t.check(lowest > -0.001, "%s: never into the floor" % name)
		if kind == Gait.Kind.SWAY:
			t.check(sides[0] * sides[1] < 0.0, "a coat swings to the other side with every step")
		at.origin.x += 3.0
		t.check(gait.advance(1.0 / 60, at) == Transform3D.IDENTITY, "%s: being put elsewhere is no step" % name)


func test_what_is_left_of_his_armour_sinks_and_comes_back(t) -> void:
	var enemy := EnemyState.new()
	enemy.kind = EnemyState.Kind.WARDEN
	enemy.hits = 3
	var piece := PieceView.make_enemy(enemy)
	var shell := piece._armour[0]
	var before: Array = [shell.transform, piece._pads[0].transform, piece._pads[1].transform]
	piece.show_hits(2)
	t.check(shell.visible and shell.position.y < -0.2, "without the band under it the shell drops")
	t.check(is_equal_approx(piece._pads[0].position.y - before[1].origin.y, shell.position.y), "and the pads go down with it")
	piece.show_hits(1)
	t.check(piece._pads.all(func(pad: Node3D) -> bool: return pad.visible and pad.position.z < 0.0 and absf(pad.position.x) < 0.1),
		"without the shell both pads hang over his back")
	piece.show_hits(3)
	t.check([shell.transform, piece._pads[0].transform, piece._pads[1].transform] == before, "undo puts everything back")
	piece.free()


func test_a_rocking_foot_never_goes_into_the_floor(t) -> void:
	for lean: Vector2 in [Vector2(0.25, 0), Vector2(0, -0.25), Vector2(-0.15, 0.2)]:
		var on_edge := Heft.on_edge(lean)
		var lowest := INF
		for i in 32:
			lowest = minf(lowest, (on_edge * (Vector3(Heft.FOOT, 0, 0).rotated(Vector3.UP, TAU * i / 32))).y)
		t.check(absf(lowest) < 0.003, "the lowest edge stays on the floor: %.3f" % lowest)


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


func test_a_room_of_another_size_keeps_its_tiles(t) -> void:
	var room := RoomParser.parse("#E....\n......\n..##..\nS....#\n......\n...#..\n")
	var kept := {}
	DungeonArt.build(room, false, 3, kept).free()
	for size: Vector2i in [Vector2i(7, 6), Vector2i(7, 7), Vector2i(8, 8), Vector2i(6, 6)]:
		var was := room.size
		var before := {}
		for tile: Variant in kept:
			before[tile] = kept[tile].mesh
		room.size = size
		var fresh := {}
		var mine := DungeonArt.build(room, false, 3, kept)
		var theirs := DungeonArt.build(room, false, 3, fresh)
		# Only a tile that was or is at the edge can look different: it runs into the outer wall.
		# And a wall, when what lives in the room chose another one for its hole.
		var edge := func(tile: Vector2i, of: Vector2i) -> bool:
			return tile.x == 0 or tile.y == 0 or tile.x >= of.x - 1 or tile.y >= of.y - 1
		var anew := kept.keys().filter(func(tile: Variant) -> bool:
			return tile is Vector2i and before.get(tile) != kept[tile].mesh and not room.walls.has(tile) \
					and not edge.call(tile, was) and not edge.call(tile, size))
		t.check(anew.is_empty(), "to %s no floor inside the room is made anew: %s" % [size, anew])
		var wrong := fresh.keys().filter(func(tile: Variant) -> bool:
			return not _same_stone(_stone_of(mine, kept[tile].mesh), _stone_of(theirs, fresh[tile].mesh)))
		t.check(wrong.is_empty() and kept.size() == fresh.size(), "to %s it is the room a fresh build makes: %s" % [size, wrong])
		mine.free()
		theirs.free()


## Where every point of this mesh is in the room, and its colour.
func _stone_of(root: Node, mesh: Mesh) -> Array:
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", false, false):
		if node.mesh == mesh:
			var arrays := mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in points.size():
				points[i] += node.position
			return [points, arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX]]
	return []


func _same_stone(a: Array, b: Array) -> bool:
	if a.is_empty() or b.is_empty() or a[0].size() != b[0].size() or a[1] != b[1] or a[2] != b[2]:
		return false
	for i in a[0].size():
		if not a[0][i].is_equal_approx(b[0][i]):
			return false
	return true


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


func test_an_engraving_shows_the_icon_it_is_given(t) -> void:
	var words := Engraving.new({"at": Vector2.ZERO, "size": Vector2(2, 1), "lines": [["Noise", true]], "letters": 0.38, "spacing": 0.42})
	t.check(words.icon == null, "words have no icon")
	var icon := Engraving.new({"at": Vector2.ZERO, "size": Vector2(0.9, 0.9), "icon": "noise"})
	t.check(icon.icon != null and icon.lines.is_empty(), "the icon of an ability is cut in on its own")
	words.free()
	icon.free()


## Fire shows in the floor: more of it on a hotter one, and none on a cool one.
func test_heat_shows_in_the_stone(t) -> void:
	var room := RoomParser.parse("....E\n.....\n.....\n.....\n.....\n.....\nS....")
	var glowing: Array[int] = []
	var fires: Array[float] = []
	for heat: float in [0.0, 0.5, 1.0]:
		var art := DungeonArt.build(room, false, null, null, false, [], heat)
		var stone := DungeonArt.stone_material(DungeonArt.look(room), room.size)
		t.check(is_equal_approx(stone.get_shader_parameter("fire"), heat), "the stone knows how hot it is")
		var count := 0
		for node: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
			if node.material_override == stone:
				for color in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray:
					count += 1 if color.a < 0.99 else 0
		glowing.append(count)
		var fire := 0.0
		for x in 20:
			for z in 20:
				fire += DungeonArt.fire_at(Vector3(x, 0, z) * 0.4, DungeonArt.look(room), heat)
		fires.append(fire)
		art.free()
	t.check(glowing[0] == 0 and glowing[2] > 0, "cracks glow in a room that burns, not in a cool one: %s" % [glowing])
	t.check(fires[0] == 0.0 and fires[1] > 0.0 and fires[2] > fires[1], "the hotter, the more fire: %s" % [fires])


## A gap would show lava before the crust breaks, and a chunk that is missing would leave a hole.
func test_the_chunks_of_crust_fill_the_tile(t) -> void:
	for pattern in CrustArt.PATTERNS.size():
		for turn in 4:
			var area := 0.0
			for outline in CrustArt.outlines(pattern, turn):
				var chunk := CrustArt._roughened(outline)
				t.check(chunk.size() > 2, "every chunk of pattern %d is there" % pattern)
				for i in chunk.size():
					area += chunk[i].cross(chunk[(i + 1) % chunk.size()]) / 2.0
			t.check(absf(absf(area) - 1.0) < 0.001, "the chunks of pattern %d, turned %d, fill the tile: %f" % [pattern, turn, area])


## Cracks that stuck out of their tile once showed as artifacts.
func test_crust_stays_inside_its_tile(t) -> void:
	for pattern in CrustArt.PATTERNS.size():
		for turn in 4:
			var far := 0.0
			for point in CrustArt.new()._build(pattern, turn).get_faces():
				far = maxf(far, maxf(absf(point.x), absf(point.z)))
			t.check(far < 0.501, "pattern %d, turned %d, reaches %f" % [pattern, turn, far])


## A room has dozens of these. Each triangle has to be seen from outside: one that is wound the wrong way is a hole.
func test_a_slab_is_whole_and_cheap(t) -> void:
	var kit := MeshKit.new()
	kit.slab(Vector3(0.95, 0.24, 0.95), 0.05, Color.WHITE)
	var faces := kit.build().get_faces()
	t.check(faces.size() / 3 < 50, "%d triangles" % (faces.size() / 3))
	var inward := 0
	var sides := {}
	for i in range(0, faces.size(), 3):
		var out := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		if out.dot((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0) <= 0.0:
			inward += 1
		for j in 3:
			var edge := [faces[i + j].snappedf(0.001), faces[i + (j + 1) % 3].snappedf(0.001)]
			sides[edge] = true
	t.check(inward == 0, "%d triangles face inward" % inward)
	var open := sides.keys().filter(func(edge: Array) -> bool: return not sides.has([edge[1], edge[0]]))
	t.check(open.all(func(edge: Array) -> bool: return edge[0].y < -0.11 and edge[1].y < -0.11), "it is only open at the bottom")


## Whoever is on broken crust stands in the middle of it.
func test_broken_crust_holds_in_the_middle(t) -> void:
	for pattern in CrustArt.PATTERNS.size():
		var holds := 0
		var chunks := CrustArt.outlines(pattern)
		for i in chunks.size():
			if CrustArt.PATTERNS[pattern].sinks.has(i):
				continue
			var feet := range(8).filter(func(way: int) -> bool:
				return Geometry2D.is_point_in_polygon(Vector2.from_angle(way * TAU / 8) * 0.1, chunks[i]))
			holds = maxi(holds, feet.size())
		t.check(holds == 8, "one chunk of pattern %d is under your feet: %d of 8" % [pattern, holds])


## You come in over stone and go on over lava that has hardened, first in a room that it only half covers.
func test_lava_hardens_over_the_floor(t) -> void:
	var room := RoomParser.parse("S......E")
	var hard := func(heat: float) -> Array:
		var art := DungeonArt.new()
		art._room = room
		art._heat = heat
		return range(8).filter(func(x: int) -> bool: return art._is_hardened(Vector2i(x, 0)))
	t.check(hard.call(0.7) == [], "no lava has come where it is only warm")
	t.check(hard.call(0.9) == [4, 5, 6, 7], "at first the tiles by the entrance are still of stone: %s" % [hard.call(0.9)])
	t.check(hard.call(1.0).size() == 8, "where it burns it covers all of them")


## Lava lies under all of the floor: a tile that breaks only shows it.
func test_lava_runs_on_under_the_floor(t) -> void:
	var lava := DungeonArt.make_magma()
	var gap := 1.0 - CrustArt.SLAB_SIZE
	t.check((lava.mesh as PlaneMesh).size.x >= 1.0 + gap - 0.001, "the lava of a tile reaches the tiles around it")
	var sheet := DungeonArt.make_lava_sheet(Vector2i(5, 7))
	var over := (sheet.mesh as PlaneMesh).size - Vector2(5, 7)
	t.check(over.x >= 0.0 and over.x < CaveRock.RIM * 4 and over.is_equal_approx(Vector2(over.x, over.x)),
		"and there is lava under the rest, but not outside the walls: %s" % over)
	t.check(sheet.position.y < lava.position.y, "just under that of the tile")
	lava.free()
	sheet.free()


## A room that was built cool first is made anew where the lava changes it, and no spider lives there.
func test_walls_near_lava_are_of_another_rock(t) -> void:
	var room := RoomParser.parse("....E\n.#...\n.....\nS....\n")
	var kept := {}
	DungeonArt.build(room, false, 3, kept).free()
	var cool: Mesh = kept[Vector2i.ONE].mesh
	var fresh := {}
	for pieces: Dictionary in [kept, fresh]:
		DungeonArt.build(room, false, 3, pieces, false, [], 1.0).free()
	t.check(kept[Vector2i.ONE].mesh != cool, "the wall is made anew")
	var wrong := fresh.keys().filter(func(tile: Variant) -> bool:
		return kept[tile].mesh.surface_get_arrays(0) != fresh[tile].mesh.surface_get_arrays(0))
	t.check(wrong.is_empty(), "nothing of the cool room is left: %s" % [wrong])
	t.check(CritterPlan.make(room).spider.is_finite() and not CritterPlan.make(room, {}, true).spider.is_finite(),
		"a spider in the cool room only")


## The walls of a cave are made apart, tile by tile: where two meet, their edges have to be the same.
func test_cave_walls_fit_together(t) -> void:
	var room := RoomParser.parse("....E\n.....\n.##..\nS....\n")
	var edge := func(tile: Vector2i) -> Array[Vector3]:
		var kit := MeshKit.new()
		CaveRock.new(kit, room, 3).add_wall(tile)
		var found: Array[Vector3] = []
		for point in kit._points:
			# The seam between the two walls, on top.
			if absf(point.x + 0.5) < 0.08 and point.y > DungeonArt.LOW_TOP - 0.035 and not found.has(point):
				found.append(point)
		return found
	var left: Array[Vector3] = edge.call(Vector2i(1, 2))
	var right: Array[Vector3] = edge.call(Vector2i(2, 2))
	t.check(left.size() == CaveRock.CELLS + 1 and left.all(func(point: Vector3) -> bool: return right.has(point)),
		"%d and %d points at the seam" % [left.size(), right.size()])


## The slug's trail lies where it came from, round the corners of its way too: it never hangs over the edge of a wall.
func test_the_trail_of_the_slug_follows_its_way(t) -> void:
	var route := PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)])
	var walker := {route = route, leg = 1, along = 0.25, back = false}
	t.check(Critters.behind(walker, 0.5).is_equal_approx(Vector3(0.75, 0, 0)), "%s after a corner" % Critters.behind(walker, 0.5))
	walker.back = true
	t.check(Critters.behind(walker, 1.0).is_equal_approx(Vector3(0.75, 0, 1)), "%s the other way round" % Critters.behind(walker, 1.0))


func test_a_pod_is_closed_and_costs_little(t) -> void:
	var kit := MeshKit.new()
	kit.pod(Vector3(1, 1, 2), Color.WHITE, Vector3.ZERO, 0.0, 6, 3)
	var faces := kit.build().get_faces()
	t.check(faces.size() / 3 == 36, "%d triangles" % (faces.size() / 3))
	var inward := 0
	for i in range(0, faces.size(), 3):
		# Seen from the front the corners go round with the clock.
		if (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).dot(faces[i] + faces[i + 1] + faces[i + 2]) <= 0.0:
			inward += 1
	t.check(inward == 0, "%d triangles face inward" % inward)


## Stone behind other stone costs a phone nothing if it comes after it.
func test_stone_is_drawn_nearest_first(t) -> void:
	var under := MeshKit.new()
	under.box(Vector3(4, 0.1, 4), 0.0, Color.RED, Vector3(0, -0.5, 0))
	var over := MeshKit.new()
	over.box(Vector3(1, 0.1, 1), 0.0, Color.GREEN, Vector3(0, 0, -1))
	var both := MeshKit.new()
	both.add_visible(under, DungeonArt.TO_CAMERA)
	both.add_visible(over, DungeonArt.TO_CAMERA)
	var count := 0
	for kit: MeshKit in [under, over]:
		kit.drop_hidden(DungeonArt.TO_CAMERA)
		count += kit._indices.size()
	both.put_nearest_first()
	t.check(both._indices.size() == count, "no triangle is lost: %d of %d" % [both._indices.size(), count])
	var last_over := 0
	var first_under := count
	for i in count:
		var point := both._indices[i]
		if both._colors[point].g > 0.0:
			last_over = i
		elif both._normals[point].y > 0.9:
			first_under = mini(first_under, i)
	t.check(last_over < first_under, "the top of the slab under it comes after all of it: %d, %d" % [last_over, first_under])
