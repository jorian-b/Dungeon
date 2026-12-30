extends RefCounted
## A move starts during the swipe, not when the finger is lifted.

const Main := preload("res://tests/test_main.gd")
const FROM := Main.FROM

var m := Main.new()


func turns(game: Node) -> int:
	return game.session.state.turn


func test_a_clear_swipe_moves_before_the_finger_is_lifted(t) -> void:
	var game := await m.open(t)
	m.mouse(t, FROM, true)
	m.mouse(t, FROM + Vector2(45, 0))
	t.check(turns(game) == 0, "not sure yet")
	m.mouse(t, FROM + Vector2(65, 5))
	t.check(turns(game) == 1 and game.session.state.hero == Vector2i(1, 0), "now it is")
	await m.settle(t, game)
	m.mouse(t, FROM + Vector2(200, 5))
	m.mouse(t, FROM + Vector2(200, 5), false)
	await m.settle(t, game)
	t.check(turns(game) == 1, "one touch makes one move")
	m.drag(t, FROM, Main.RIGHT)
	await m.settle(t, game)
	t.check(turns(game) == 2, "and the next touch another")
	game.free()


func test_a_swipe_that_is_not_clear_waits_for_the_finger(t) -> void:
	for case: Array in [[FROM, FROM + Vector2(80, 70), "slanted"], [Vector2(20, 500), Vector2(150, 500), "from the edge"],
			[FROM, FROM + Vector2(50, 0), "short"]]:
		var game := await m.open(t)
		m.mouse(t, case[0], true)
		m.mouse(t, case[1])
		t.check(turns(game) == 0, "%s: it waits" % case[2])
		m.mouse(t, case[1], false)
		t.check(turns(game) == 1 and game.session.state.hero == Vector2i(1, 0), "%s: then it moves" % case[2])
		game.free()


func test_an_ability_waits_for_the_finger(t) -> void:
	var game := await m.open(t, "S...E\n....R\n\nnoise 1")
	game.toggle_aim(HeroAction.Kind.NOISE)
	m.mouse(t, FROM, true)
	m.mouse(t, Main.RIGHT)
	t.check(game.session.state.noises == 1, "only shown")
	m.mouse(t, Main.RIGHT, false)
	t.check(game.session.state.noises == 0, "thrown")
	game.free()


func test_a_finger_that_stays_down_does_not_undo_when_you_are_caught(t) -> void:
	var game := await m.open(t, "S.LE")
	m.mouse(t, FROM, true)
	m.mouse(t, Main.RIGHT)
	await m.settle(t, game)
	await t.process_frame
	t.check(game.fallen.visible, "caught")
	m.mouse(t, FROM)
	m.mouse(t, FROM, false)
	await t.process_frame
	t.check(game.fallen.visible, "still caught")
	game.free()
