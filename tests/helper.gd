extends RefCounted
## What several test files need.

const MOVES: Dictionary[String, Vector2i] = {
	"u": Vector2i.UP, "r": Vector2i.RIGHT, "d": Vector2i.DOWN, "l": Vector2i.LEFT, "w": Vector2i.ZERO,
}


func load_room(number: int) -> RoomState:
	return RoomParser.parse(FileAccess.get_file_as_string("res://rooms/%02d.txt" % number))


## Null as soon as a move is refused.
func play(room: String, moves: String) -> RoomState:
	var state := RoomParser.parse(room)
	for move in moves:
		state = Rules.step(state, MOVES[move]) if state != null else null
	return state
