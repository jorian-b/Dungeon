extends RefCounted


func test_torchlight_stays_within_bounds(t) -> void:
	var low := INF
	var high := -INF
	var repeats := 0
	for i in 6000:
		var energy := Torch.energy_at(i * 0.01)
		low = minf(low, energy)
		high = maxf(high, energy)
		if is_equal_approx(energy, Torch.energy_at(i * 0.01 + 2.0)):
			repeats += 1
	t.check(low >= 0.8, "never darker than 0.8, was %.2f" % low)
	t.check(high <= 1.3, "never brighter than 1.3, was %.2f" % high)
	t.check(high - low > 0.2, "it does flicker")
	t.check(repeats < 600, "does not repeat every two seconds")


func count(node: Node, type: String, name := "*") -> int:
	return node.find_children(name, type, true, false).size()


func test_a_room_builds_with_any_exit(t) -> void:
	var rooms := {"exit in the middle": "..E..\n.....\nS....", "exit in the corner": "E....\n.....\nS....",
		"small room": "S..\n...\n..E", "one row": "S...E"}
	for name: String in rooms:
		var dungeon := DungeonArt.build(RoomParser.parse(rooms[name]))
		t.check(count(dungeon, "CPUParticles3D", "Dust*") == 1, name + ": dust in the air")
		t.check(count(dungeon, "DoorFog") == 1, name + ": fog in the doorway")
		var torches := count(dungeon, "Torch")
		t.check(torches >= 1, name + ": at least one torch")
		t.check(count(dungeon, "CPUParticles3D", "Embers*") == torches, name + ": embers over every torch")
		dungeon.free()



func test_only_the_red_marking_throbs(t) -> void:
	t.check(RoomView._mark_material(RoomView.Mark.CAUGHT).get_shader_parameter("throb") > 0.0, "caught")
	t.check(RoomView._mark_material(RoomView.Mark.SEEN).get_shader_parameter("throb") == 0.0, "seen")
	t.check(RoomView._mark_material(RoomView.Mark.LANDING).get_shader_parameter("throb") == 0.0, "landing")


func test_a_step_kicks_up_dust(t) -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	t.root.add_child(game)
	await t.process_frame
	game.start_room(RoomParser.parse("S...E\nr...."))
	var squashed := false
	game.act(Vector2i.RIGHT)
	var puffs := 0
	while game.view.busy:
		await t.process_frame
		puffs = maxi(puffs, count(game.view._pieces, "CPUParticles3D"))
		squashed = squashed or game.view._hero._body.scale.y < 0.97
	t.check(puffs == 2, "one under the hero and one under the patrol, saw %d" % puffs)
	t.check(squashed, "the hero squashes as it lands")
	t.check(game.view._hero._body.scale == Vector3.ONE, "and ends at full size")
	game.free()


func test_stairs_lead_down_to_a_start_at_the_edge(t) -> void:
	var sides := {"bottom": ["E..\n...\n.S.", Vector2i.DOWN], "left": ["..E\nS..\n...", Vector2i.LEFT],
		"right": ["E..\n..S\n...", Vector2i.RIGHT], "bottom corner": ["E..\n...\nS..", Vector2i.DOWN],
		"middle": ["E..\n.S.\n...", Vector2i.ZERO], "top": ["S.E\n...\n...", Vector2i.ZERO]}
	for name: String in sides:
		var room := RoomParser.parse(sides[name][0])
		var side: Vector2i = sides[name][1]
		t.check(DungeonArt.entrance_side(room) == side, name + ": which side the stairs are on")
		var dungeon := DungeonArt.build(room)
		var box := AABB()
		for mesh: MeshInstance3D in dungeon.find_children("*", "MeshInstance3D", false, false):
			if mesh.mesh is ArrayMesh:
				box = box.merge(mesh.get_aabb())
		# Without stairs, nothing reaches more than 0.3 past the edge of the room.
		t.check((box.end.z > 2.2) == (side == Vector2i.DOWN), name + ": stairs in front")
		t.check((box.position.x < -2.2) == (side == Vector2i.LEFT), name + ": stairs on the left")
		t.check((box.end.x > 2.2) == (side == Vector2i.RIGHT), name + ": stairs on the right")
		dungeon.free()
	var bottom_row := 0
	for number in range(1, 16):
		var room := RoomParser.parse(FileAccess.get_file_as_string("res://rooms/%02d.txt" % number))
		if DungeonArt.entrance_side(room) != Vector2i.ZERO:
			bottom_row += 1
	t.check(bottom_row == 14, "every numbered room but 14 starts at an edge, found %d" % bottom_row)


func open_game(t) -> Node:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	t.root.add_child(game)
	await t.process_frame
	await t.process_frame
	return game


func test_the_hero_walks_in_down_the_stairs(t) -> void:
	var game := await open_game(t)
	game.load_room(1)
	var view: RoomView = game.view
	var home: Vector3 = view._to_world(game.session.state.hero)
	t.check(view.is_entering() and not view.busy, "walking in, without holding up the game")
	t.check(view._hero.position.z > home.z + 1.0 and view._hero.position.y > 0.4, "from the top of the stairs")
	t.check(view.hero_screen_position() == view._camera.unproject_position(home + Vector3(0, 0.4, 0)),
		"a tap on its tile already counts as a tap on the hero")
	var until := Time.get_ticks_msec() + 2000
	while view.is_entering() and Time.get_ticks_msec() < until:
		await t.process_frame
	t.check(not view.is_entering(), "arrives")
	t.check(view._hero.position.is_equal_approx(home), "on its tile")
	t.check(is_zero_approx(angle_difference(view._hero.rotation.y, 0.0)), "facing the camera")
	t.check(view._hero._skin.albedo_color == view._hero._usual_tint(), "in its usual colours")
	game.retry()
	t.check(not view.is_entering() and view._hero.position.is_equal_approx(home), "retry is instant")
	game.free()


func test_a_move_cuts_the_walk_in_short(t) -> void:
	var game := await open_game(t)
	game.load_room(1)
	var view: RoomView = game.view
	var start: Vector2i = game.session.state.hero
	game.act(Vector2i.UP)
	t.check(game.session.state.hero == start + Vector2i.UP, "the move counts at once")
	t.check(not view.is_entering(), "the walk-in is over")
	while view.busy:
		await t.process_frame
	t.check(view._hero.position.is_equal_approx(view._to_world(start + Vector2i.UP)), "and ends on the right tile")
	t.check(view._hero._skin.albedo_color == view._hero._usual_tint(), "in its usual colours")
	game.free()


func test_no_walk_in_without_an_entrance(t) -> void:
	var game := await open_game(t)
	game.load_room(14)
	t.check(not game.view.is_entering(), "room 14 starts in the middle")
	t.check(game.view._hero.position.is_equal_approx(game.view._to_world(game.session.state.hero)), "already there")
	game.free()


func test_cracks_stay_on_their_tile_and_differ(t) -> void:
	var art := DungeonArt.new()
	var shapes := {}
	for seed in 200:
		art._random.seed = seed
		art._kit = MeshKit.new()
		art._add_crack(Vector3.ZERO, Color.BLACK)
		var box := art._kit.build().get_aabb()
		t.check(box.position.x > -0.46 and box.end.x < 0.46 and box.position.z > -0.46 and box.end.z < 0.46,
			"crack %d stays on its tile" % seed)
		shapes[Vector3i(box.size * 20) + Vector3i(box.get_center() * 20) * 100] = true
	t.check(shapes.size() > 40, "many different cracks, found %d" % shapes.size())


func test_edges_are_smoothed(t) -> void:
	t.check(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d") > 0, "anti-aliasing is on")


## A phone has to draw all of this 60 times a second.
func test_rooms_are_cheap_to_draw(t) -> void:
	for number in range(1, 16):
		var room := RoomParser.parse(FileAccess.get_file_as_string("res://rooms/%02d.txt" % number))
		var art := DungeonArt.build(room)
		var triangles := 0
		for node: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
			triangles += node.mesh.get_faces().size() / 3
		t.check(triangles < 50000, "room %d has %d triangles" % [number, triangles])
		art.free()
	t.check(MeshKit.solid_material().specular_mode == BaseMaterial3D.SPECULAR_DISABLED, "no shine to work out")
	t.check(MeshKit.solid_material().shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX, "no light per pixel")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	t.check(not main.get_node("Sun").shadow_enabled, "no shadow map")
	main.free()


## Rooms leave out everything that faces away from the camera.
func test_rooms_are_built_for_the_camera(t) -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	var camera: Camera3D = main.get_node("RoomView/Camera")
	t.check(DungeonArt.TO_CAMERA.normalized().is_equal_approx(camera.basis.z.normalized()), "same direction")
	t.check(camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "which is the same everywhere")
	main.free()


func test_the_exit_stairs_turn_where_the_exit_opens_sideways(t) -> void:
	var cases := {"open in front": ["#E#\n...\nS..", 0], "only from the left": [".E#\n.#.\nS..", -1],
		"only from the right": ["#E.\n.#.\nS..", 1], "from both sides": [".E.\n.#.\nS..", 0],
		"in the left corner": ["E..\n#..\nS..", 1], "in the right corner": ["..E\n..#\nS..", -1],
		"corner, open in front": ["E#.\n...\nS..", 0]}
	for name: String in cases:
		t.check(DungeonArt.exit_turn(RoomParser.parse(cases[name][0])) == cases[name][1], name)
	var turning := []
	for number in range(1, 16):
		var room := RoomParser.parse(FileAccess.get_file_as_string("res://rooms/%02d.txt" % number))
		if DungeonArt.exit_turn(room) != 0:
			turning.append(number)
		DungeonArt.build(room).free()
	t.check(turning == [7, 9, 10], "rooms 7, 9 and 10 have a turning stair, found %s" % [turning])


func test_a_block_of_any_outline(t) -> void:
	var kit := MeshKit.new()
	var wedge := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(0, 2)])
	kit.prism(wedge, 0.5, -1.0, Color.WHITE, Vector3(10, 0, 0))
	var mesh := kit.build()
	t.check(mesh.get_aabb().is_equal_approx(AABB(Vector3(10, -1, 0), Vector3(1, 1.5, 2))), "fills its outline")
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	t.check(indices.size() == 3 * (1 + 3 * 2), "a top and three sides")
	var facing_out := true
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var winding := (points[indices[i + 1]] - a).cross(points[indices[i + 2]] - a)
		# Godot shows the side a triangle runs clockwise on.
		facing_out = facing_out and winding.dot(normals[indices[i]]) < 0
	t.check(facing_out, "every face is seen from outside")
	var reversed_kit := MeshKit.new()
	reversed_kit.prism(PackedVector2Array([wedge[2], wedge[1], wedge[0]]), 0.5, -1.0, Color.WHITE)
	t.check(reversed_kit.build().get_aabb().size.is_equal_approx(Vector3(1, 1.5, 2)), "whichever way round it is drawn")


func test_the_hero_leaves_down_a_turning_stair(t) -> void:
	var game := await open_game(t)
	game.start_room(RoomParser.parse("E.\n#S"))
	await game.act(Vector2i.UP)
	game.act(Vector2i.LEFT)
	var turned := false
	while game.view.busy:
		await t.process_frame
		turned = turned or is_zero_approx(angle_difference(game.view._hero.rotation.y, PI))
	t.check(turned, "it turns to go down through the arch")
	t.check(not game.view._hero.visible, "and is gone")
	game.free()
