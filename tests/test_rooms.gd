extends "res://tests/helper.gd"
## Whether every room file of the game is a valid room: it reads, it can be won, and the game can
## get to it. Nothing here knows a room's number, its place on a floor or what is in it. What a room
## asks of the player, and whether that is any good, is for tools/check_rooms.gd to tell.

const FOLDERS: Array[String] = ["res://rooms", "res://rooms/two_tiles"]
## The files are dealt over this many tests, so that several processes can share the work.
const SHARES := 4


func test_solver(t) -> void:
	var one := Solver.solve(RoomParser.parse("SE"))
	t.check(one.size() == 1 and one[0].direction == Vector2i.RIGHT, "one move")
	t.check(Solver.solve(RoomParser.parse("S#E")).is_empty(), "no way through")
	t.check(not Solver.can_get_stuck(RoomParser.parse("S.E")), "always a way out")


func test_every_room_is_valid_1(t) -> void:
	check_share(t, 0)


func test_every_room_is_valid_2(t) -> void:
	check_share(t, 1)


func test_every_room_is_valid_3(t) -> void:
	check_share(t, 2)


func test_every_room_is_valid_4(t) -> void:
	check_share(t, 3)


func test_the_game_gets_to_every_room(t) -> void:
	var numbered := {}
	for file in DirAccess.get_files_at(FOLDERS[0]):
		if file.ends_with(".txt"):
			numbered[Floors.path_of(file.get_basename().to_int())] = file
	for number in Floors.order():
		t.check(numbered.erase(Floors.path_of(number)), "a room the game goes to has a file: %s" % Floors.path_of(number))
	t.check(numbered.is_empty(), "and every file is a room the game goes to: %s" % [numbered.values()])


func test_every_room_has_a_hint(t) -> void:
	for number in Floors.order():
		t.check(Hints.TEXT.get(number, "") != "", "room %d has a hint, in src/game/hints.gd" % number)
	t.check(Hints.TEXT.keys().all(func(number: int) -> bool: return number in Floors.order()), "and no hint is for a room that is gone")
	for number in Stars.GOALS:
		for goal: RoomGoal.Kind in Stars.GOALS[number]:
			t.check(Hints.GOALS.get(number, {}).get(goal, "") != "", "room %d has a hint for %s" % [number, Stars.NAMES[goal]])
	for number in Hints.GOALS:
		t.check(Hints.GOALS[number].keys().all(func(goal: RoomGoal.Kind) -> bool: return goal in Stars.GOALS.get(number, [])), "and none for a goal that room %d does not have" % number)
	t.check(Hints.SHORTEST.keys().all(func(number: int) -> bool: return number in Floors.order()), "nor for the fewest turns in a room that is gone")


static func files() -> Array[String]:
	var all: Array[String] = []
	for folder in FOLDERS:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".txt"):
				all.append(folder + "/" + file)
	all.sort()
	return all


func check_share(t, share: int) -> void:
	var all := files()
	t.check(not all.is_empty(), "there are rooms")
	for i in range(share, all.size(), SHARES):
		var name := all[i].get_file() + ": "
		var room := RoomParser.parse(FileAccess.get_file_as_string(all[i]))
		t.check(room != null, name + RoomParser.last_error)
		if room == null:
			continue
		var own := room.copy()
		Heroes.enter(own, room.hero_id)
		Heroes.equip(own, room.hero_id)
		t.check(own.key() == room.key(), name + "says what its character can do")
		t.check(not Solver.solve(room).is_empty(), name + "can be won")
		# You leave every room through a side, so you come in through one too.
		t.check(DungeonArt.entrance_side(room) != Vector2i.ZERO, name + "is entered from a side")


func test_every_room_has_its_own_place_on_the_map(t) -> void:
	var map := FloorMap.new()
	for number in range(1, Floors.ROOMS.size() + 1):
		map.open(number)
		var middles := {}
		for room in Floors.stops(number):
			var tile := map.tiles[room]
			var middle := tile.position + tile.size / 2
			t.check(not middles.has(middle), "room %d of floor %d does not lie on another" % [Floors.number_on_floor(room), number])
			middles[middle] = true
	map.free()
