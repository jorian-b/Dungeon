extends RefCounted


func test_undo_at_start_does_nothing(t) -> void:
	var session := RoomSession.new(RoomParser.parse("S..E"))
	var before := session.state.key()
	t.check(not session.undo(), "nothing to undo")
	t.check(session.state.key() == before, "unchanged")


func test_undo_after_being_caught(t) -> void:
	var session := RoomSession.new(RoomParser.parse("S.LE"))
	var before := session.state.key()
	t.check(session.act(Vector2i.RIGHT), "moved")
	t.check(session.state.status == RoomState.Status.DEAD, "caught")
	t.check(session.undo(), "undone")
	t.check(session.state.key() == before, "back to before the move")


func test_restart(t) -> void:
	var session := RoomSession.new(RoomParser.parse("S..E"))
	var before := session.state.key()
	session.act(Vector2i.RIGHT)
	session.act(Vector2i.RIGHT)
	session.restart()
	t.check(session.state.key() == before, "back to the start")
	t.check(not session.undo(), "nothing to undo after a restart")


func test_refused_action(t) -> void:
	var session := RoomSession.new(RoomParser.parse("S#E"))
	t.check(not session.act(Vector2i.RIGHT), "refused")
	t.check(not session.undo(), "not recorded")
