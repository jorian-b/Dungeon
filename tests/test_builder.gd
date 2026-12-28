extends RefCounted
## The builder: the screen where a player makes rooms.

const Main := preload("res://tests/test_main.gd")

var m := Main.new()


## The game with the builder open on a fresh device.
func _open(t) -> Node:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BuiltRooms.path))
	var game: Node = await m.start(t)
	game.heroes.hide()
	game.builder.open()
	await t.process_frame
	await t.process_frame
	return game


func _use(t, game: Node, text: String) -> void:
	BuiltRooms.save(game.builder.room_id, text)
	game.builder.open()
	await t.process_frame


func _tile(game: Node, x: int, y: int) -> Vector2:
	return game.view.tile_screen_position(Vector2i(x, y))


## Takes a piece in hand: from the tile that holds it, or by filling the last tile with it.
func _pick(t, game: Node, symbol: String) -> void:
	var builder: Builder = game.builder
	for slot in builder.slots:
		if slot.piece == symbol:
			m.tap(t, m.center_of(slot.tile))
			await t.process_frame
			return
	m.tap(t, m.center_of(builder.slots[-1].arrow))
	await t.process_frame
	m.tap(t, m.center_of(builder.picker_buttons[symbol]))
	await t.process_frame


## Waits until the builder has made up its mind about the room.
func _verdict(t, game: Node) -> String:
	var until := Time.get_ticks_msec() + 15000
	while game.builder.is_checking() and Time.get_ticks_msec() < until:
		await t.process_frame
	return game.builder.verdict.text


func test_first_time(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	t.check(builder.is_visible_in_tree() and builder.draft.size == Vector2i(5, 7), "a room of 5 by 7 to start with")
	var all := BuiltRooms.all()
	t.check(all.size() == 1 and all[0].name == "My room 1" and all[0].id == builder.room_id, "that is kept at once")
	t.check(builder.title.text == "My room 1" and BuiltRooms.last() == builder.room_id, "under its name")
	t.check(builder.piece == "#" and builder.slots[1].tile.button_pressed, "the wall is in your hand")
	game.free()


func test_tap_places(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	m.tap(t, _tile(game, 1, 1))
	await t.process_frame
	t.check(builder.draft.symbol_at(Vector2i(1, 1)) == "#", "a tap on a tile puts a wall there")
	t.check(BuiltRooms.all()[0].text == builder.draft.to_text() and "#" in BuiltRooms.all()[0].text, "and that is kept")
	t.check(game.session == null and game.view._size == Vector2i(5, 7), "nobody played meanwhile")
	await _pick(t, game, "x")
	m.tap(t, _tile(game, 1, 1))
	await t.process_frame
	t.check(builder.piece == "x" and builder.draft.symbol_at(Vector2i(1, 1)) == "x", "another piece from the strip")
	m.press_key(t, KEY_UP)
	await t.process_frame
	t.check(game.session == null, "keys do nothing here")
	game.free()


func test_paint_and_turn(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	m.mouse(t, _tile(game, 0, 2), true)
	m.mouse(t, _tile(game, 1, 2))
	m.mouse(t, _tile(game, 2, 2))
	m.mouse(t, _tile(game, 2, 2), false)
	await t.process_frame
	t.check(builder.draft.to_text().split("\n")[2] == "###..", "a finger that moves on paints")
	await _pick(t, game, "D")
	m.tap(t, _tile(game, 3, 3))
	t.check(builder.draft.symbol_at(Vector2i(3, 3)) == "D", "a guard, facing down")
	m.mouse(t, _tile(game, 3, 4), true)
	m.mouse(t, _tile(game, 3, 3))
	m.mouse(t, _tile(game, 3, 3), false)
	t.check(builder.draft.symbol_at(Vector2i(3, 3)) == "D" and builder.draft.symbol_at(Vector2i(3, 4)) == "D",
		"painting over it does not turn it")
	m.tap(t, _tile(game, 3, 3))
	t.check(builder.draft.symbol_at(Vector2i(3, 3)) == "L", "a tap does")
	game.free()


func test_size_and_abilities(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	m.tap(t, m.center_of(builder.steppers["wide"].less))
	m.tap(t, m.center_of(builder.steppers["high"].less))
	await t.process_frame
	t.check(not builder.steppers["shadow"].more.is_visible_in_tree() and not builder.start_options.visible,
		"the abilities are not among the controls of the room")
	var start := Vector2i(2, 5)
	var before := builder.draft.to_text()
	t.check(builder.draft.symbol_at(start) == "S", "the start is here")
	m.tap(t, _tile(game, start.x, start.y))
	await t.process_frame
	t.check(builder.start_options.visible and builder.steppers["shadow"].more.is_visible_in_tree() and builder.draft.to_text() == before,
		"a touch on the start shows what whoever starts there has")
	m.tap(t, m.center_of(builder.steppers["shadow"].more))
	m.tap(t, m.center_of(builder.steppers["noise"].more))
	m.tap(t, m.center_of(builder.steppers["noise"].more))
	m.tap(t, _tile(game, 0, 0))
	t.check(builder.draft.symbol_at(Vector2i.ZERO) == ".", "nothing is painted behind it")
	m.tap(t, m.center_of(builder.start_close))
	await t.process_frame
	t.check(not builder.start_options.visible, "and it closes again")
	m.mouse(t, _tile(game, 1, 5), true)
	m.mouse(t, _tile(game, start.x, start.y))
	m.mouse(t, _tile(game, start.x, start.y), false)
	t.check(not builder.start_options.visible, "a finger that only passes over the start does not open it")
	t.check(builder.draft.size == Vector2i(4, 6) and game.view._size == Vector2i(4, 6), "smaller, and shown so")
	t.check(builder.draft.shadow_steps == 1 and builder.draft.noises == 2, "with abilities")
	t.check(builder.steppers["wide"].value.text == "4" and builder.steppers["noise"].value.text == "2", "that you can read")
	t.check(BuiltRooms.all()[0].text == builder.draft.to_text(), "all kept")
	t.check(builder.steppers["wide"].more.disabled == false and builder.steppers["shadow"].less.disabled == false, "back is possible")
	for i in 12:
		m.tap(t, m.center_of(builder.steppers["wide"].more))
		m.tap(t, m.center_of(builder.steppers["high"].more))
	await t.process_frame
	t.check(builder.draft.size == Vector2i(10, 14) and builder.steppers["wide"].more.disabled
		and builder.steppers["high"].more.disabled, "no larger than 10 by 14")
	t.check(game.view._size == Vector2i(10, 14) and game.view.tile_at(_tile(game, 9, 13)) == Vector2i(9, 13), "which is shown whole")
	t.check(_tile(game, 5, 0).y > builder.top.get_global_rect().end.y and _tile(game, 5, 13).y < builder.panel.get_global_rect().position.y,
		"between the top row and the pieces")
	game.free()


## Some rooms take seconds to check on a phone. That is spent once for each room, not again on
## every undo, and not at all on a room of the game, whose answer is known.
func test_an_answer_is_remembered(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	await _use(t, game, "S.E\n...\n")
	t.check(await _verdict(t, game) == "Can be won in 2 turns", "worked out once: " + builder.verdict.text)
	m.tap(t, _tile(game, 1, 0))
	m.tap(t, _tile(game, 1, 1))
	t.check(await _verdict(t, game) == "Can't be won", "and the next: " + builder.verdict.text)
	builder.undo()
	builder.undo()
	t.check(builder.verdict.text == "Can be won in 2 turns" and not builder.is_checking(), "known at once after undo: " + builder.verdict.text)
	builder._copy_floor_room(21)
	var room := RoomParser.parse(FileAccess.get_file_as_string(Floors.path_of(21)))
	t.check(builder.verdict.text == "Can be won in %s turns" % BestTurns.tell(room) and not builder.is_checking(),
		"a room of the game is known at once: " + builder.verdict.text)
	game.free()


func test_verdict(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	await _use(t, game, "S.E\n...\n")
	t.check(builder.verdict.text == "Checking…", "it thinks first")
	t.check(await _verdict(t, game) == "Can be won in 2 turns", "then says in how few turns")
	m.tap(t, _tile(game, 1, 0))
	m.tap(t, _tile(game, 1, 1))
	t.check(await _verdict(t, game) == "Can't be won", "walled off: " + builder.verdict.text)
	await _pick(t, game, ".")
	m.tap(t, _tile(game, 1, 0))
	m.tap(t, _tile(game, 1, 0))
	await _pick(t, game, "#")
	m.tap(t, _tile(game, 1, 0))
	await _pick(t, game, ".")
	m.tap(t, _tile(game, 1, 1))
	t.check(await _verdict(t, game) == "Can be won in 4 turns", "only the last change counts: " + builder.verdict.text)
	game.free()


func test_rooms_list(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	var first := builder.room_id
	builder.rooms_button.pressed.emit()
	await t.process_frame
	t.check(builder.list.is_visible_in_tree() and builder.list_rows.size() == 1, "your rooms")
	m.tap(t, m.center_of(builder.new_button))
	await t.process_frame
	var second := builder.room_id
	t.check(second != first and builder.title.text == "My room 2" and not builder.list.visible, "a new one opens")
	m.tap(t, _tile(game, 0, 0))
	builder.rename_room(second, "Cellar")
	t.check(builder.title.text == "Cellar" and BuiltRooms.all()[1].name == "Cellar", "with a name of your own")
	builder.rooms_button.pressed.emit()
	await t.process_frame
	m.tap(t, m.center_of(builder.list_rows[0].open))
	await t.process_frame
	t.check(builder.room_id == first and builder.draft.symbol_at(Vector2i.ZERO) == ".", "the first one again")
	builder.rooms_button.pressed.emit()
	await t.process_frame
	m.tap(t, m.center_of(builder.list_rows[0].delete))
	await t.process_frame
	t.check(BuiltRooms.all().size() == 2 and builder.list_rows[0].delete.text == "Sure?", "deleting asks first")
	m.tap(t, m.center_of(builder.list_rows[0].delete))
	await t.process_frame
	t.check(BuiltRooms.all().size() == 1 and builder.room_id == second, "then the other room is open")
	t.check(builder.draft.symbol_at(Vector2i.ZERO) == "#" and builder.list_rows.size() == 1, "as it was")
	m.tap(t, m.center_of(builder.list_rows[0].delete))
	m.tap(t, m.center_of(builder.list_rows[0].delete))
	await t.process_frame
	t.check(BuiltRooms.all().size() == 1 and builder.title.text == "My room 1" and builder.room_id != second,
		"after the last one a fresh room")
	game.free()


func test_fits(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	var wanted: Vector2 = builder.screen.get_combined_minimum_size()
	t.check(wanted.x <= 1080 and wanted.y <= 1920, "fits on a phone: %s" % wanted)
	t.check(_tile(game, 2, 0).y > builder.top.get_global_rect().end.y + 60, "the room starts under the top row")
	t.check(_tile(game, 2, 6).y < builder.panel.get_global_rect().position.y - 60, "and ends above the pieces")
	var wide: float = game.get_viewport().get_visible_rect().size.x
	t.check(_tile(game, 0, 3).x > 60 and _tile(game, 4, 3).x < wide - 60, "between the sides")
	game.free()


func test_a_change_stops_the_search(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	# Too much to search through in a few seconds.
	await _use(t, game, "....E\n.d...\n...d.\n.....\n...d.\n.d...\n..S..\n\nnoise 9\n")
	var until := Time.get_ticks_msec() + 3000
	while builder._task < 0 and Time.get_ticks_msec() < until:
		await t.process_frame
	t.check(builder._task >= 0, "the search is on")
	await t.process_frame
	var from := Time.get_ticks_msec()
	await _use(t, game, "S.E\n")
	t.check(await _verdict(t, game) == "Can be won in 2 turns", "a change gets its own answer: " + builder.verdict.text)
	t.check(Time.get_ticks_msec() - from < 2500, "without waiting for the old search: %d ms" % (Time.get_ticks_msec() - from))
	await _use(t, game, "....E\n.d...\n...d.\n.....\n...d.\n.d...\n..S..\n\nnoise 9\n")
	while builder._task < 0 and Time.get_ticks_msec() < from + 6000:
		await t.process_frame
	from = Time.get_ticks_msec()
	game.free()
	t.check(Time.get_ticks_msec() - from < 1500, "and leaving does not wait for it either")


func test_renaming_in_the_list(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	BuiltRooms.add()
	builder.rooms_button.pressed.emit()
	await t.process_frame
	m.tap(t, m.center_of(builder.list_rows[1].rename))
	await t.process_frame
	var field: LineEdit = builder.list_rows[1].field
	t.check(field.is_visible_in_tree() and field.has_focus() and field.text == "My room 2", "the name can be typed over")
	field.text = "Attic"
	field.text_submitted.emit("Attic")
	await t.process_frame
	await t.process_frame
	t.check(BuiltRooms.all()[1].name == "Attic" and builder.list_rows[1].name.text == "Attic", "Enter keeps it")
	t.check(builder._list_box.get_child_count() == 2 and builder.list_rows.size() == 2, "and the list is made once")
	m.tap(t, m.center_of(builder.list_rows[0].rename))
	await t.process_frame
	builder.list_rows[0].field.text = "Hall"
	m.tap(t, Vector2(20, 20))
	await t.process_frame
	await t.process_frame
	t.check(BuiltRooms.all()[0].name == "Hall" and builder.title.text == "Hall", "a touch elsewhere keeps it too")
	t.check(builder._list_box.get_child_count() == 2 and builder.list.visible, "in the same list")
	game.free()


func test_painter_tiles(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	t.check(builder.slots.size() == 4 and builder.slots.map(func(slot: Builder.Slot) -> String: return slot.piece) == [".", "#", "D", "x"],
		"four tiles: the eraser, a wall, a guard and spikes")
	var neat := true
	for slot in builder.slots:
		neat = neat and slot.tile.icon != null and slot.arrow.icon != null \
			and slot.arrow.get_global_rect().end.y <= slot.tile.get_global_rect().position.y + 1 \
			and absf(m.center_of(slot.arrow).x - m.center_of(slot.tile).x) < 2
	t.check(neat, "each a picture with an arrow above it")
	m.tap(t, _tile(game, 1, 1))
	t.check(builder.slots[0].tile.icon == Builder.ERASER and builder.slots[0].arrow.disabled and not builder.slots[1].arrow.disabled,
		"the first is the eraser, which stays what it is")
	m.tap(t, m.center_of(builder.slots[0].tile))
	await t.process_frame
	t.check(builder.painter == 0 and builder.piece == "." and builder.slots[0].tile.button_pressed
		and not builder.slots[1].tile.button_pressed, "a touch on a tile makes it your painter")
	m.tap(t, _tile(game, 1, 1))
	t.check(builder.draft.symbol_at(Vector2i(1, 1)) == ".", "and the eraser makes a tile floor again")
	m.tap(t, m.center_of(builder.slots[2].arrow))
	await t.process_frame
	t.check(builder.picker.is_visible_in_tree() and builder.painter == 0, "the arrow opens the pieces, and changes nothing yet")
	t.check(builder.picker.get_global_rect().encloses(game.get_viewport().get_visible_rect()), "over the whole screen")
	var before := builder.draft.to_text()
	m.tap(t, _tile(game, 2, 2))
	t.check(builder.draft.to_text() == before, "so nothing is painted through it")
	m.tap(t, m.center_of(builder.picker_buttons["T"]))
	await t.process_frame
	t.check(not builder.picker.visible and builder.slots[2].piece == "T" and builder.painter == 2 and builder.piece == "T",
		"a piece fills the tile under that arrow, and is in your hand")
	t.check(builder.slots[2].tile.button_pressed and builder.slots[2].tile.icon == builder.pictures.texture("T")
		and builder.slots[1].piece == "#" and builder.slots[0].piece == ".", "the others keep theirs")
	m.tap(t, _tile(game, 2, 2))
	t.check(builder.draft.symbol_at(Vector2i(2, 2)) == "T", "and it paints")
	m.tap(t, m.center_of(builder.slots[1].arrow))
	await t.process_frame
	m.tap(t, m.center_of(builder.picker_close))
	await t.process_frame
	t.check(not builder.picker.visible and builder.slots[1].piece == "#" and builder.painter == 2, "closing changes nothing")
	game.free()


func test_the_pieces_to_choose_from(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	var sorted: Array[String] = []
	for category: Array in Builder.CATEGORIES:
		sorted.append_array(category[1])
	t.check(sorted.size() == RoomDraft.PIECES.size() - 1 and "." not in sorted
		and RoomDraft.PIECES.all(func(piece: String) -> bool: return piece == "." or piece in sorted),
		"every piece is in one category, but floor: that is what the eraser leaves")
	t.check(Builder.CATEGORIES.map(func(category: Array) -> String: return category[0]).slice(0, 3) == ["Floor", "Doors", "Enemies"], "by kind")
	m.tap(t, m.center_of(builder.slots[1].arrow))
	await t.process_frame
	await t.process_frame
	var seen := game.get_viewport().get_visible_rect()
	var wrong := ""
	for piece in RoomDraft.PIECES:
		if piece == ".":
			continue
		var button: Button = builder.picker_buttons[piece]
		if button.icon != builder.pictures.texture(piece) or button.text != RoomDraft.NAMES[piece] \
				or not seen.encloses(button.get_global_rect()):
			wrong += piece
	t.check(wrong == "", "each with its picture and its name, on the screen: " + wrong)
	t.check(builder.pictures.texture("D") != builder.pictures.texture("d") and builder.pictures.texture("#") == builder.pictures.texture("#"),
		"a picture of its own")
	t.check(builder.picker_headings.map(func(heading: Label) -> String: return heading.text).has("Enemies"), "under the name of its kind")
	game.free()


func test_between_the_tiles(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	var across := (_tile(game, 1, 1) + _tile(game, 2, 1)) / 2
	var down := (_tile(game, 1, 1) + _tile(game, 1, 2)) / 2
	t.check(not builder.between and builder.slots[0].tile.is_visible_in_tree() and not builder.divider_slots[0].tile.is_visible_in_tree(),
		"you start with the tiles")
	var size_row := builder.steppers["wide"].less.get_parent().get_parent()
	t.check(builder.divider_button.get_parent() == size_row and builder.steppers["high"].less.get_parent().get_parent() == size_row
		and builder.divider_button.global_position.x > builder.steppers["high"].more.global_position.x
		and builder.steppers["high"].less.global_position.x > builder.steppers["wide"].more.global_position.x,
		"the switch is under the room, after wide and high")
	t.check(builder.divider_button.icon != null and builder.divider_button.text == "",
		"a picture you switch on and off")
	t.check(builder.divider_button.get_global_rect().end.x <= builder.panel.get_global_rect().end.x
		and builder.steppers["wide"].less.global_position.x >= builder.panel.global_position.x, "and the row fits")
	var tile_icon := builder.divider_button.icon
	m.tap(t, m.center_of(builder.divider_button))
	await t.process_frame
	t.check(builder.divider_button.icon != tile_icon and builder.divider_button.icon != null, "its picture shows which of the two you are in")
	t.check(builder.between and not builder.slots[0].tile.is_visible_in_tree()
		and builder.divider_slots[0].tile.is_visible_in_tree(), "the switch shows the tiles for in between")
	t.check(builder.divider_slots.map(func(slot: Builder.Slot) -> String: return slot.piece) == ["", "wall", "gate"]
		and builder.divider_painter == 0 and builder.divider_slots[0].tile.button_pressed, "nothing, a wall and a gate: nothing first")
	t.check(builder.divider_slots[0].tile.icon == Builder.ERASER and builder.divider_slots[0].tile.text == "" and builder.divider_slots[1].tile.icon != null
		and builder.divider_slots[2].tile.icon != builder.divider_slots[1].tile.icon, "with their pictures: nothing is the eraser")
	var before := builder.draft.to_text()
	m.tap(t, across)
	t.check(builder.draft.to_text() == before, "nothing puts nothing")
	m.tap(t, m.center_of(builder.divider_slots[1].tile))
	await t.process_frame
	m.tap(t, across)
	await t.process_frame
	t.check(builder.draft.divider_at(Vector3i(1, 1, 0)) == "wall" and builder.draft.symbol_at(Vector2i(1, 1)) == "."
		and builder.draft.symbol_at(Vector2i(2, 1)) == ".", "a wall between two tiles, and none on them")
	t.check("divider 1 1 right wall" in BuiltRooms.all()[0].text and game.view._fences.has(Vector3i(1, 1, 0)), "kept and shown")
	m.tap(t, m.center_of(builder.divider_slots[2].tile))
	m.mouse(t, down, true)
	m.mouse(t, down + (_tile(game, 2, 1) - _tile(game, 1, 1)))
	m.mouse(t, down + (_tile(game, 2, 1) - _tile(game, 1, 1)), false)
	await t.process_frame
	t.check(builder.draft.divider_at(Vector3i(1, 1, 1)) == "gate" and builder.draft.divider_at(Vector3i(2, 1, 1)) == "gate", "gates, painted along a row")
	t.check(not Rules.gates_closed(builder.draft.to_room()) and game.view._fences[Vector3i(1, 1, 1)].position.y >= 0.0,
		"while you build, a gate stands up even where nothing keeps it shut")
	m.tap(t, m.center_of(builder.divider_slots[0].tile))
	m.tap(t, across)
	t.check(builder.draft.divider_at(Vector3i(1, 1, 0)) == "", "nothing takes a divider away")
	m.tap(t, m.center_of(builder.divider_button))
	await t.process_frame
	m.tap(t, _tile(game, 3, 3))
	t.check(builder.divider_button.icon == tile_icon, "and back to the first picture")
	t.check(not builder.between and builder.draft.symbol_at(Vector2i(3, 3)) == "#" and builder.draft.dividers.size() == 2, "the switch leads back to the tiles")
	game.free()


func test_a_way_in_at_every_edge(t) -> void:
	var sides := {"S..\n...\n..E": Vector2i.LEFT, "..S\n...\nE..": Vector2i.RIGHT, ".S.\n...\n..E": Vector2i.UP,
		"...\nS..\n..E": Vector2i.LEFT, "...\n..S\nE..": Vector2i.RIGHT, "..E\n...\n.S.": Vector2i.DOWN, "..E\n...\nS..": Vector2i.DOWN,
		"..E\n.S.\n...": Vector2i.ZERO}
	for text: String in sides:
		var room := RoomParser.parse(text)
		t.check(DungeonArt.entrance_side(room) == sides[text], "the way in for\n" + text)
		var built := DungeonArt.build(room)
		t.check(built != null, "and it can be built")
		built.free()


func test_the_way_in_follows_the_start(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	var before: Node3D = game.view._dungeon
	builder.slots[1].piece = "S"
	builder.tap(Vector2i(0, 3))
	await t.process_frame
	t.check(builder.draft.symbol_at(Vector2i(0, 3)) == "S" and game.view._dungeon != before,
		"the room is built again around the new start")
	game.free()


func test_the_list_scrolls_under_your_finger(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	for i in 14:
		BuiltRooms.add()
	var open_before := builder.room_id
	builder.rooms_button.pressed.emit()
	await t.process_frame
	await t.process_frame
	var row: Button = builder.list_rows[3].open
	var from := m.center_of(row)
	m.mouse(t, from, true)
	m.mouse(t, from - Vector2(0, 150))
	m.mouse(t, from - Vector2(0, 300))
	await t.process_frame
	t.check(builder.list_scroll.scroll_vertical >= 250, "a finger on a room drags the list along: %d" % builder.list_scroll.scroll_vertical)
	m.mouse(t, from - Vector2(0, 300), false)
	await t.process_frame
	t.check(builder.list.visible and builder.room_id == open_before, "and letting go opens nothing")
	var seen: Dictionary = builder.list_rows.filter(func(r: Dictionary) -> bool:
		return builder.list_scroll.get_global_rect().has_point(m.center_of(r.open)))[0]
	m.tap(t, m.center_of(seen.open))
	await t.process_frame
	t.check(not builder.list.visible and builder.room_id == seen.id, "a plain touch still opens a room")
	game.free()


func test_a_room_from_a_floor(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	Progress.set_room("rogue", 3)
	builder.rooms_button.pressed.emit()
	await t.process_frame
	m.tap(t, m.center_of(builder.floors_button))
	await t.process_frame
	await t.process_frame
	t.check(builder.floor_buttons.has(1) and builder.floor_buttons.has(3) and builder.floor_buttons[2].is_visible_in_tree()
		and builder.list_rows.is_empty(), "the rooms of the floors, in place of your own")
	t.check(not builder.floor_buttons.has(25) and not builder.floor_buttons.has(101), "only the ones you have been in")
	var before := BuiltRooms.all().size()
	m.tap(t, m.center_of(builder.floor_buttons[2]))
	await t.process_frame
	var made: Dictionary = BuiltRooms.all()[-1]
	var theirs := RoomParser.parse(FileAccess.get_file_as_string(Floors.path_of(2)))
	t.check(BuiltRooms.all().size() == before + 1 and builder.room_id == made.id and not builder.list.visible, "a touch makes a room of your own of it")
	t.check(made.name == "F1-2 copy" and builder.title.text == made.name, "named after where it came from: " + made.name)
	var mine := builder.draft.to_room()
	t.check(mine.size == theirs.size and mine.walls == theirs.walls and mine.hero == theirs.hero and mine.exit == theirs.exit
		and mine.enemies.size() == theirs.enemies.size(), "the same room")
	builder.rooms_button.pressed.emit()
	await t.process_frame
	t.check(builder.list_rows.size() == before + 1, "the list starts with your own rooms again")
	Progress.set_room("rogue", Floors.order()[-1])
	m.tap(t, m.center_of(builder.floors_button))
	await t.process_frame
	t.check(builder.floor_buttons.size() == Floors.order().size(), "all of them once you have been everywhere")
	game.free()


## A room check: it looks at every room of the game.
func test_every_room_of_the_game_can_be_built_on(t) -> void:
	for number in Floors.order():
		var draft := RoomDraft.from_text(FileAccess.get_file_as_string(Floors.path_of(number)))
		t.check(draft != null and draft.to_room() != null, "%s can be built on" % Floors.path_of(number).get_file())


func test_long_names_can_be_read(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	var long := "W".repeat(BuiltRooms.NAME_LENGTH)
	await t.process_frame
	t.check(builder.title is SlidingText and builder.title.overflow() <= 0.0 and is_zero_approx(builder.title.slid()), "a short name stands still")
	var middle := builder.title.get_global_rect().get_center().x
	t.check(absf(builder.title.shown_rect().get_center().x - middle) < 2.0, "in the middle")
	builder.rename_room(builder.room_id, long)
	await t.process_frame
	await t.process_frame
	t.check(builder.title.text == long and builder.title.clip_contents
		and builder.title.get_global_rect().end.x <= builder.top.get_global_rect().end.x + 1.0
		and builder.undo_button.get_global_rect().end.x <= builder.title.global_position.x + 1.0, "a long one stays in its place")
	builder.rooms_button.pressed.emit()
	await t.process_frame
	await t.process_frame
	var row: Dictionary = builder.list_rows[0]
	t.check(row.name is SlidingText and row.name.text == long and row.open.text == ""
		and row.open.get_global_rect().encloses(row.name.get_global_rect()), "in the list the name is inside its button")
	m.tap(t, m.center_of(row.open))
	await t.process_frame
	t.check(not builder.list.visible, "which you can still press")
	game.free()


func test_text_that_slides(t) -> void:
	var line := SlidingText.new(40)
	line.size = Vector2(200, 60)
	t.root.add_child(line)
	line.text = "W".repeat(30)
	await t.process_frame
	t.check(line.overflow() > 50.0 and is_zero_approx(line.slid()), "what does not fit starts at its beginning")
	line.pass_time(SlidingText.WAIT * 0.9)
	t.check(is_zero_approx(line.slid()), "and waits there")
	var most := 0.0
	var steps := int(line.round_time() / 0.1)
	for i in steps / 2:
		line.pass_time(0.1)
		most = maxf(most, line.slid())
	t.check(is_equal_approx(most, line.overflow()), "then slides until its end has been shown")
	var least := most
	for i in steps:
		line.pass_time(0.1)
		least = minf(least, line.slid())
		most = maxf(most, line.slid())
	t.check(is_zero_approx(least) and is_equal_approx(most, line.overflow()), "back and forth, never further")
	line.text = "W"
	t.check(line.overflow() < 0.0 and is_zero_approx(line.slid()) and is_zero_approx(line.shown_rect().position.x - line.global_position.x),
		"what fits stands still at the left")
	line.centered = true
	line.pass_time(0.0)
	t.check(absf(line.shown_rect().get_center().x - line.get_global_rect().get_center().x) < 1.0, "or in the middle")
	line.free()


func test_the_top_is_as_in_a_room(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	t.check(builder.undo_button.is_visible_in_tree() and builder.settings_button.is_visible_in_tree()
		and builder.undo_button.icon == game.undo_button.icon and builder.settings_button.icon == game.settings_button.icon
		and builder.undo_button.custom_minimum_size == game.undo_button.custom_minimum_size
		and builder.undo_button.size.x >= 140.0, "undo and settings, as in a room: %s %s" % [builder.undo_button.icon == game.undo_button.icon, builder.settings_button.icon == game.settings_button.icon])
	t.check(builder.undo_button.global_position.x < builder.title.global_position.x
		and builder.settings_button.global_position.x > builder.title.get_global_rect().end.x - 1.0, "on either side of the name")
	t.check(not builder.test_button.is_visible_in_tree() and not builder.rooms_button.is_visible_in_tree()
		and not builder.back_button.is_visible_in_tree(), "the rest is not on the screen")
	m.tap(t, m.center_of(builder.settings_button))
	await t.process_frame
	await t.process_frame
	t.check(builder.settings.visible and builder.test_button.text == "Test room" and builder.rooms_button.text == "Rooms"
		and builder.back_button.text == "Main menu", "but under settings")
	m.tap(t, m.center_of(builder.rooms_button))
	await t.process_frame
	t.check(builder.list.visible and not builder.settings.visible, "Rooms shows your rooms")
	builder.list.hide()
	m.tap(t, m.center_of(builder.settings_button))
	await t.process_frame
	await t.process_frame
	m.tap(t, m.center_of(builder.test_button))
	await t.process_frame
	t.check(not builder.settings.visible and game.session != null and builder.is_testing(), "Test room starts the room")
	builder.edit_button.pressed.emit()
	await t.process_frame
	m.tap(t, m.center_of(builder.settings_button))
	await t.process_frame
	await t.process_frame
	m.tap(t, m.center_of(builder.back_button))
	await t.process_frame
	t.check(not builder.visible and not builder.settings.visible and game.heroes.visible, "Main menu leads back")
	game.free()


func test_the_settings_of_a_try_out_lead_back(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	builder._test()
	await t.process_frame
	m.tap(t, m.center_of(game.settings_button))
	await t.process_frame
	await t.process_frame
	t.check(game.menu.visible and game.edit_option.is_visible_in_tree() and game.edit_option.text == "Back to edit"
		and not game.map_button.is_visible_in_tree(), "the settings of a try-out offer the way back")
	m.tap(t, m.center_of(game.edit_option))
	await t.process_frame
	t.check(not game.menu.visible and game.session == null and builder.visible and not builder.is_testing(),
		"and it leads back to the room you are building")
	builder._close()
	game.load_room(1)
	game.menu.show()
	await t.process_frame
	t.check(not game.edit_option.is_visible_in_tree(), "a room of the game has no such way back")
	game.free()


func test_the_touch_that_opens_a_box_does_not_press_what_is_in_it(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	builder.start_options.show()
	await t.process_frame
	await t.process_frame
	var at := m.center_of(builder.start_close)
	builder.start_options.hide()
	# A room in which the start lies right where Back comes up.
	var under: Variant = game.view.tile_at(at)
	t.check(under != null and under != Vector2i.ZERO, "Back comes up over a tile: %s" % [under])
	var rows: Array[String] = []
	for y in builder.draft.size.y:
		rows.append(".".repeat(builder.draft.size.x))
	rows[0] = "E" + rows[0].substr(1)
	rows[under.y] = rows[under.y].substr(0, under.x) + "S" + rows[under.y].substr(under.x + 1)
	await _use(t, game, "\n".join(rows) + "\n")
	await t.process_frame
	m.mouse(t, at, true)
	await t.process_frame
	t.check(not builder.start_options.visible, "a finger that goes down on the start opens nothing yet")
	m.mouse(t, _tile(game, 0, 1))
	m.mouse(t, _tile(game, 0, 1), false)
	await t.process_frame
	t.check(not builder.start_options.visible and builder.draft.symbol_at(Vector2i(0, 1)) == ".",
		"nor does one that lets go somewhere else")
	TouchGuard.wait = 0.3
	m.tap(t, at)
	await t.process_frame
	t.check(builder.start_options.visible, "letting go on the start opens its box")
	m.tap(t, at)
	await t.process_frame
	t.check(builder.start_options.visible, "a touch right after that is not for Back, which came up under the finger")
	await t.create_timer(0.4).timeout
	m.tap(t, at)
	await t.process_frame
	t.check(not builder.start_options.visible, "a touch a moment later is")
	TouchGuard.wait = 0.0
	game.free()


func test_undo(t) -> void:
	var game := await _open(t)
	var builder: Builder = game.builder
	var first := builder.draft.to_text()
	t.check(builder.undo_button.disabled, "nothing to undo in a room you have just opened")
	m.tap(t, _tile(game, 1, 1))
	var one := builder.draft.to_text()
	m.mouse(t, _tile(game, 0, 3), true)
	m.mouse(t, _tile(game, 1, 3))
	m.mouse(t, _tile(game, 2, 3))
	m.mouse(t, _tile(game, 2, 3), false)
	var two := builder.draft.to_text()
	m.tap(t, m.center_of(builder.steppers["wide"].less))
	await t.process_frame
	t.check(not builder.undo_button.disabled and builder.draft.size.x == 4, "after three changes")
	m.tap(t, m.center_of(builder.undo_button))
	await t.process_frame
	t.check(builder.draft.to_text() == two and game.view._size.x == 5 and BuiltRooms.all()[0].text == two, "undo takes the last one back, and keeps that")
	m.tap(t, m.center_of(builder.undo_button))
	t.check(builder.draft.to_text() == one, "a line you drew goes in one go")
	m.tap(t, m.center_of(builder.undo_button))
	await t.process_frame
	t.check(builder.draft.to_text() == first and builder.undo_button.disabled, "back to how it was")
	m.tap(t, _tile(game, 1, 1))
	builder.rooms_button.pressed.emit()
	await t.process_frame
	m.tap(t, m.center_of(builder.new_button))
	await t.process_frame
	t.check(builder.undo_button.disabled, "another room has nothing to undo")
	game.free()


func test_pictures_are_made_beforehand(t) -> void:
	var pictures := PiecePictures.new()
	t.root.add_child(pictures)
	for symbol: String in PiecePictures.all():
		t.check(not pictures.texture(symbol) is ViewportTexture and pictures.texture(symbol).get_size() == Vector2(PiecePictures.SIZE),
			"%s has a picture that is ready: run tools/make_piece_pictures.gd" % symbol)
	t.check(pictures.get_child_count() == 0 and PiecePictures.all().size() == 15, "so nothing is drawn for them")
	for category: Array in Builder.CATEGORIES:
		for symbol: String in category[1]:
			t.check(PiecePictures.all().has(symbol), "%s is among them" % symbol)
	pictures.free()
