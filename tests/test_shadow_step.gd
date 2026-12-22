extends RefCounted
## How shadow step looks and is aimed: the arrows, the hover, the smoke and the icon.

## A guard you can step behind (id 0) and one with a wall behind it (id 1).
const ROOM := "S.L.E\n..L#.\n.....\n\nshadow_step 1"


func open(t, map := ROOM) -> Node:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	t.root.add_child(game)
	await t.process_frame
	game.start_room(RoomParser.parse(map))
	await t.process_frame
	await t.process_frame
	return game


func mouse(t, at: Vector2, pressed: Variant = null) -> void:
	var event: InputEventMouse
	if pressed == null:
		event = InputEventMouseMotion.new()
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
	event.position = at
	event.global_position = at
	t.root.push_input(event, true)


func tap(t, at: Vector2) -> void:
	mouse(t, at, true)
	mouse(t, at, false)


func arrows(game: Node) -> Array[Node]:
	return game.view._landings.find_children("*", "MeshInstance3D", true, false).filter(
		func(node: Node) -> bool: return node.get_parent() != game.view._landings)


func landings_shown(game: Node) -> Array:
	var shown := []
	for id: int in game.view._targets:
		if game.view._targets[id].landing.visible:
			shown.append(id)
	return shown


func test_the_button_has_an_icon(t) -> void:
	var game := await open(t)
	t.check(game.shadow_button.icon != null, "an icon")
	t.check(game.shadow_button.text == "Shadow step (1)", "next to the words")
	game.free()


func test_four_arrows_point_in_at_every_target_you_can_reach(t) -> void:
	var game := await open(t)
	t.check(arrows(game).is_empty(), "none before aiming")
	tap(t, game.shadow_button.get_global_rect().get_center())
	t.check(game.view._targets.keys() == [0], "only the guard with room behind it")
	t.check(arrows(game).size() == 4, "four arrows")
	var middle: Vector3 = game.view._enemies[0].position
	var corners := {}
	for arrow: Node3D in arrows(game):
		var tail := arrow.global_position - middle
		var point := arrow.global_transform * Vector3(0, 0, 0.21) - middle
		t.check(point.length() < tail.length(), "points inwards")
		t.check(is_equal_approx(absf(tail.x), absf(tail.z)), "from a diagonal")
		t.check(maxf(absf(tail.x), absf(tail.z)) < 0.5, "stays on the tile")
		corners[Vector2i(signf(tail.x), signf(tail.z))] = true
	t.check(corners.size() == 4, "one from each corner")
	t.check(landings_shown(game).is_empty(), "no green square until you hover")
	tap(t, game.shadow_button.get_global_rect().get_center())
	t.check(arrows(game).is_empty(), "gone when you stop aiming")
	game.free()


func test_hovering_opens_the_arrows_and_lights_the_landing(t) -> void:
	var game := await open(t)
	tap(t, game.shadow_button.get_global_rect().get_center())
	var view: RoomView = game.view
	var at: Vector2 = view.enemy_screen_position(0)
	var before: float = arrows(game)[0].position.length()
	mouse(t, at)
	t.check(view.hovered_target() == 0, "the guard is hovered")
	t.check(landings_shown(game) == [0], "its landing lights up")
	var landing: Node3D = view._targets[0].landing
	t.check(landing.position.is_equal_approx(view._to_world(Vector2i(3, 0)) + Vector3(0, 0.045, 0)),
		"on the square behind the guard")
	t.check(landing.material_override == RoomView._mark_material(RoomView.Mark.LANDING), "in green")
	for i in 30:
		await t.process_frame
	var after: float = arrows(game)[0].position.length()
	t.check(after > before + 0.08, "the arrows move out, from %.2f to %.2f" % [before, after])
	mouse(t, view.enemy_screen_position(1))
	t.check(view.hovered_target() == -1 and landings_shown(game).is_empty(),
		"nothing for a guard you cannot step behind")
	mouse(t, Vector2(40, 900))
	for i in 30:
		await t.process_frame
	t.check(arrows(game)[0].position.length() < after - 0.08, "and back in when you move away")
	game.free()


func test_a_finger_hovers_while_it_is_down(t) -> void:
	var game := await open(t)
	tap(t, game.shadow_button.get_global_rect().get_center())
	var view: RoomView = game.view
	var at: Vector2 = view.enemy_screen_position(0)
	mouse(t, at + Vector2(0, 400), true)
	t.check(view.hovered_target() == -1, "down next to it: nothing yet")
	mouse(t, at)
	t.check(landings_shown(game) == [0], "slid onto the guard: the landing shows")
	mouse(t, at, false)
	t.check(game.session.state.hero == Vector2i(3, 0), "lifted there: the step is taken")
	t.check(arrows(game).is_empty(), "and the arrows are gone")
	while view.busy:
		await t.process_frame
	game.free()


func test_lifting_the_finger_elsewhere_does_nothing(t) -> void:
	var game := await open(t)
	tap(t, game.shadow_button.get_global_rect().get_center())
	var at: Vector2 = game.view.enemy_screen_position(0)
	mouse(t, at, true)
	mouse(t, at + Vector2(0, 400))
	mouse(t, at + Vector2(0, 400), false)
	t.check(game.session.state.turn == 0 and game.session.state.shadow_steps == 1, "nothing used")
	t.check(arrows(game).size() == 4, "still aiming")
	game.free()


func test_the_rogue_goes_up_in_smoke_and_comes_out_of_it(t) -> void:
	var game := await open(t)
	var view: RoomView = game.view
	var from: Vector3 = view._hero.position
	var to: Vector3 = view._to_world(Vector2i(3, 0))
	tap(t, game.shadow_button.get_global_rect().get_center())
	tap(t, view.enemy_screen_position(0))
	var clouds := {}
	var smallest := 1.0
	while view.busy:
		await t.process_frame
		for cloud: Node3D in view._pieces.find_children("*", "CPUParticles3D", false, false):
			if cloud.one_shot and cloud.amount > 10:
				clouds[cloud.get_instance_id()] = cloud.position
		smallest = minf(smallest, view._hero.scale.x)
	var places := clouds.values()
	t.check(places.size() == 2, "two puffs of smoke, saw %d" % places.size())
	t.check(places.any(func(place: Vector3) -> bool: return Vector2(place.x - from.x, place.z - from.z).length() < 0.15),
		"one where it stood")
	t.check(places.any(func(place: Vector3) -> bool: return Vector2(place.x - to.x, place.z - to.z).length() < 0.15),
		"one where it lands")
	t.check(smallest < 0.2, "it shrinks away into the first")
	t.check(view._hero.scale.is_equal_approx(Vector3.ONE), "and is whole again after the second")
	t.check(view._hero.position.is_equal_approx(to), "behind the guard")
	t.check(is_zero_approx(angle_difference(view._hero.rotation.y, atan2(-1.0, 0.0))), "facing its back")
	game.free()
