extends RefCounted

const WITH_A_WALL := ".#.\nS.E"


func numbered_rooms() -> Array[RoomState]:
	var rooms: Array[RoomState] = []
	for file in DirAccess.get_files_at("res://rooms"):
		if file.ends_with(".txt"):
			rooms.append(RoomParser.parse(FileAccess.get_file_as_string("res://rooms/" + file)))
	return rooms


func test_the_same_room_gets_the_same_plan(t) -> void:
	for room in numbered_rooms():
		var one := CritterPlan.make(room)
		var two := CritterPlan.make(room.copy())
		t.check(one.crevices == two.crevices and one.beetle_routes == two.beetle_routes
			and one.spider == two.spider, "same both times")


func test_crevices_are_in_walls_that_face_a_floor_tile(t) -> void:
	var total := 0
	for room in numbered_rooms():
		var plan := CritterPlan.make(room)
		total += plan.crevices.size()
		t.check(plan.crevices.size() <= 3, "at most three")
		for tile in plan.crevices:
			var below := tile + Vector2i.DOWN
			t.check(room.walls.has(tile), "in a wall")
			t.check(below.y < room.size.y and not room.walls.has(below) and below != room.exit,
				"with floor in front")
	t.check(total >= 14, "about one or more a room, found %d" % total)


func test_beetles_never_walk_on_the_floor(t) -> void:
	for room in numbered_rooms():
		var plan := CritterPlan.make(room)
		t.check(plan.beetle_routes.size() <= 3, "at most three")
		t.check(plan.beetle_routes.size() == plan.beetle_ups.size(), "each knows which way is up")
		for route in plan.beetle_routes:
			for point in route:
				var tile := Vector2i(roundi(point.x + (room.size.x - 1) / 2.0),
					roundi(point.z + (room.size.y - 1) / 2.0))
				var outside := not Rect2i(Vector2i.ZERO, room.size).has_point(tile)
				# The back wall stands right behind the top row, so its face counts as that row.
				var on_back_wall := point.z < -room.size.y / 2.0 + 0.05 and point.y >= 0.5
				t.check(outside or on_back_wall or room.walls.has(tile), "on a wall")
				if room.walls.has(tile):
					t.check(point.y > DungeonArt.WALL_TOP, "on top of it")


func test_the_spider_keeps_away_from_the_doorway(t) -> void:
	for room in numbered_rooms():
		var spider := CritterPlan.make(room).spider
		if spider.is_finite():
			var exit := CritterPlan.tile_center(room.exit, room.size)
			t.check(absf(spider.x - exit.x) >= 2.0, "two tiles from the doorway")
			t.check(spider.z < -room.size.y / 2.0 + 0.2, "on the back wall")


func test_a_room_without_walls_has_no_crevices(t) -> void:
	var plan := CritterPlan.make(RoomParser.parse("S..\n...\n..E"))
	t.check(plan.crevices.is_empty(), "nowhere to live")
	t.check(plan.beetle_routes.size() <= 1, "only the back wall is left")
	var tiny := CritterPlan.make(RoomParser.parse("SE"))
	t.check(tiny.crevices.is_empty() and tiny.beetle_routes.is_empty() and not tiny.spider.is_finite(),
		"a tiny room has nothing")
	var critters := Critters.new(tiny, Vector2i(2, 1))
	critters.advance(0.1)
	critters.set_occupied([Vector2i.ZERO])
	t.check(critters.get_child_count() == 0, "and builds nothing")
	critters.free()


func test_mice_hide_from_whoever_stands_in_front(t) -> void:
	var room := RoomParser.parse(WITH_A_WALL)
	var plan := CritterPlan.make(room)
	t.check(plan.crevices == [Vector2i(1, 0)], "the only wall has the crevice")
	var critters := Critters.new(plan, room.size)
	var crevice := Vector2i(1, 0)
	var eyes: Node3D = critters._mice[crevice].eyes
	t.check(not critters.eyes_showing(crevice) and not eyes.visible, "hidden at first")
	var steps := 0
	while not critters.eyes_showing(crevice) and steps < 300:
		critters.advance(0.1)
		steps += 1
	t.check(critters.eyes_showing(crevice), "comes out after a while")
	critters.advance(0.3)
	t.check(eyes.visible, "and can be seen")
	critters.set_occupied([Vector2i(1, 1)])
	t.check(not critters.eyes_showing(crevice) and not eyes.visible, "hides at once")
	var peeked := false
	for i in 300:
		critters.advance(0.1)
		peeked = peeked or critters.eyes_showing(crevice) or eyes.visible
	t.check(not peeked, "stays hidden while someone is there")
	critters.set_occupied([Vector2i(0, 1)])
	steps = 0
	while not critters.eyes_showing(crevice) and steps < 300:
		critters.advance(0.1)
		steps += 1
	t.check(critters.eyes_showing(crevice), "comes back when they have gone")
	critters.free()


func test_beetles_stay_on_their_route(t) -> void:
	for room in numbered_rooms().slice(0, 4):
		var critters := Critters.new(CritterPlan.make(room), room.size)
		for i in 500:
			critters.advance(0.05)
			if i % 50 != 0:
				continue
			for beetle in critters._beetles:
				var route: PackedVector3Array = beetle.route
				var nearest := INF
				for leg in route.size():
					var close := Geometry3D.get_closest_point_to_segment(beetle.node.position,
						route[leg], route[(leg + 1) % route.size()])
					nearest = minf(nearest, close.distance_to(beetle.node.position))
				t.check(nearest < 0.01, "on its route")
				t.check(beetle.node.basis.y.dot(beetle.up) > 0.99, "feet on the wall")
		critters.free()


func test_critters_survive_undo(t) -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	t.root.add_child(game)
	await t.process_frame
	game.start_room(RoomParser.parse(WITH_A_WALL))
	var critters: Critters = game.view._dungeon.get_node("Critters")
	game.act(Vector2i.RIGHT)
	t.check(critters._mice[Vector2i(1, 0)].scared, "the mouse hides as soon as the hero sets off")
	while game.view.busy:
		await t.process_frame
	game.undo()
	t.check(game.view._dungeon.get_node("Critters") == critters, "the same critters after undo")
	t.check(not critters._mice[Vector2i(1, 0)].scared, "and the mouse knows the hero went back")
	game.free()
