extends RefCounted
## Undo plays the last move backwards, without holding up the game.


func open(t, map: String) -> Node:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	t.root.add_child(game)
	await t.process_frame
	game.start_room(RoomParser.parse(map))
	await t.process_frame
	return game


func looks(piece: PieceView, direction: Vector2i) -> bool:
	return absf(angle_difference(piece.rotation.y, atan2(direction.x, direction.y))) < 0.05


func finish(t, view: RoomView) -> void:
	var until := Time.get_ticks_msec() + 2000
	while view.is_rewinding() and Time.get_ticks_msec() < until:
		await t.process_frame


func test_the_hero_walks_backwards(t) -> void:
	var game := await open(t, "S...E\n.....")
	var view: RoomView = game.view
	await game.act(Vector2i.DOWN)
	await game.act(Vector2i.RIGHT)
	game.undo()
	t.check(game.session.state.hero == Vector2i(0, 1) and not view.busy, "undone at once")
	t.check(view._hero.position.is_equal_approx(view._to_world(Vector2i(1, 1))), "still where it was")
	t.check(looks(view._hero, Vector2i.RIGHT), "looking the way it walked")
	await finish(t, view)
	t.check(view._hero.position.is_equal_approx(view._to_world(Vector2i(0, 1))), "walked back")
	t.check(looks(view._hero, Vector2i.DOWN), "and looks as it did before")
	await game.act(Vector2i.RIGHT)
	await game.act(Rules.WAIT)
	game.undo()
	await finish(t, view)
	t.check(looks(view._hero, Vector2i.RIGHT), "a wait does not turn it")
	game.free()


func test_enemies_go_back_too(t) -> void:
	var game := await open(t, "S...E\n.....\nr....")
	var view: RoomView = game.view
	await game.act(Vector2i.RIGHT)
	game.undo()
	t.check(view._enemies[0].position.is_equal_approx(view._to_world(Vector2i(1, 2))), "starts where it was")
	await finish(t, view)
	t.check(view._enemies[0].position.is_equal_approx(view._to_world(Vector2i(0, 2))), "walked back")
	game.free()


func test_a_move_cuts_the_undo_short(t) -> void:
	var game := await open(t, "S...E\n.....")
	var view: RoomView = game.view
	await game.act(Vector2i.RIGHT)
	await game.act(Vector2i.RIGHT)
	game.undo()
	game.undo()
	game.act(Vector2i.DOWN)
	t.check(game.session.state.hero == Vector2i(0, 1), "the move counts at once")
	while view.busy:
		await t.process_frame
	t.check(view._hero.position.is_equal_approx(view._to_world(Vector2i(0, 1))), "and ends on its tile")
	t.check(looks(view._hero, Vector2i.DOWN), "looking the way it walked")
	game.free()


func test_undoing_a_backstab_brings_the_enemy_back(t) -> void:
	var game := await open(t, "SR..E")
	var view: RoomView = game.view
	await game.act(Vector2i.RIGHT)
	game.undo()
	await finish(t, view)
	t.check(view._enemies.size() == 1 and view._enemies[0].scale.is_equal_approx(Vector3.ONE), "whole again")
	game.free()


func test_undoing_a_shadow_step_goes_through_smoke(t) -> void:
	var game := await open(t, "S.L.E\n\nshadow_step 1")
	var view: RoomView = game.view
	await game.perform(HeroAction.shadow_step(0))
	game.undo()
	var smallest := 1.0
	var middle := false
	while view.is_rewinding():
		await t.process_frame
		smallest = minf(smallest, view._hero.scale.x)
		var x := view._hero.position.x
		middle = middle or (x > view._to_world(Vector2i.ZERO).x + 0.1 and x < view._to_world(Vector2i(3, 0)).x - 0.1)
	t.check(smallest < 0.3 and not middle, "vanishes instead of sliding back")
	t.check(view._hero.position.is_equal_approx(view._to_world(Vector2i.ZERO)), "back at the start")
	t.check(view._hero.scale.is_equal_approx(Vector3.ONE) and looks(view._hero, Vector2i.DOWN), "as it stood there")
	game.free()


func test_reset_faces_the_camera_again(t) -> void:
	var game := await open(t, "S...E\n.....")
	await game.act(Vector2i.RIGHT)
	game.retry()
	t.check(looks(game.view._hero, Vector2i.DOWN) and not game.view.is_rewinding(), "at once")
	game.free()
