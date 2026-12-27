class_name RoomDraft
extends RefCounted
## The room that is being made in the builder: one symbol for each tile, as in the room files.
## Whatever is done to it, it keeps one start and one exit, so the game can always play it.

## What can be put on a tile, in the order of the builder. An enemy is put down facing down.
const PIECES: Array[String] = [".", "#", "x", "o", "=", "S", "E", "D", "d", "v", "B", "T", "W"]
const NAMES: Dictionary[String, String] = {
	".": "Floor", "#": "Wall", "x": "Spikes", "o": "Plate", "=": "Gate", "S": "Start", "E": "Exit",
	"D": "Guard", "d": "Patrol", "v": "Hunter", "B": "Bull", "T": "Ringer", "W": "Warden",
}
## The enemies that can be turned, each as it looks after every quarter.
const TURNS: Array[String] = ["DLUR", "dlur", "v<^>"]
const MOST_USES := 9

var size := Vector2i(1, 2)
var shadow_steps := 0
var noises := 0
## What stands between two tiles: "wall" or "gate", by edge as RoomState.between names it.
var dividers: Dictionary[Vector3i, String] = {}
## Only the tiles that are not floor.
var _tiles: Dictionary[Vector2i, String] = {}


## Null if this is not a room.
static func from_text(text: String) -> RoomDraft:
	var room := RoomParser.parse(text)
	if room == null:
		return null
	var draft := RoomDraft.new()
	draft.size = room.size
	draft.shadow_steps = mini(room.shadow_steps, MOST_USES)
	draft.noises = mini(room.noises, MOST_USES)
	var rows := text.replace("\r", "").strip_edges().split("\n\n")[0].split("\n")
	for y in room.size.y:
		for x in room.size.x:
			if rows[y][x] != ".":
				draft._tiles[Vector2i(x, y)] = rows[y][x]
	for edge: Vector3i in room.fences:
		draft.dividers[edge] = "wall"
	for edge: Vector3i in room.fence_gates:
		draft.dividers[edge] = "gate"
	draft._keep_exit_at_back()
	return draft


func to_text() -> String:
	var text := ""
	for y in size.y:
		for x in size.x:
			text += symbol_at(Vector2i(x, y))
		text += "\n"
	return text + RoomWriter.tail(Vector3i(shadow_steps, 0, noises), dividers)


func to_room() -> RoomState:
	return RoomParser.parse(to_text())


func symbol_at(tile: Vector2i) -> String:
	return _tiles.get(tile, ".")


## What stands on this edge between two tiles: "wall", "gate", or "" for nothing.
func divider_at(edge: Vector3i) -> String:
	return dividers.get(edge, "")


## Puts a wall or a gate between two tiles, or nothing with "". False if that changed nothing.
func set_divider(edge: Vector3i, kind: String) -> bool:
	if not kind in ["", "wall", "gate"] or not _is_edge(edge) or divider_at(edge) == kind:
		return false
	if kind == "":
		dividers.erase(edge)
	else:
		dividers[edge] = kind
	return true


## Whether both tiles of this edge are in the room.
func _is_edge(edge: Vector3i) -> bool:
	var tile := Vector2i(edge.x, edge.y)
	var inside := Rect2i(Vector2i.ZERO, size)
	return edge.z in [0, 1] and inside.has_point(tile) \
		and inside.has_point(tile + (Vector2i.RIGHT if edge.z == 0 else Vector2i.DOWN))


## Puts a piece on a tile. False if that changed nothing. The start and the exit only move: they
## can't be covered. The exit only goes in the back row, where its arch stands in the back wall.
## The same enemy on itself turns it a quarter.
func place(tile: Vector2i, piece: String) -> bool:
	if not Rect2i(Vector2i.ZERO, size).has_point(tile) or not piece in PIECES:
		return false
	if piece == "E" and tile.y > 0:
		return false
	var old := symbol_at(tile)
	if old in ["S", "E"]:
		return false
	var new := piece
	for turn in TURNS:
		if piece in turn and old in turn:
			new = turn[(turn.find(old) + 1) % turn.length()]
	if new == old:
		return false
	if piece in ["S", "E"]:
		_tiles.erase(_find(piece))
	_put(tile, new)
	return true


## Cuts tiles off the right and the bottom, or adds floor there. A start or exit that is cut off
## moves to the nearest tile that is left.
func resize(to: Vector2i) -> void:
	var lost: Dictionary[String, Vector2i] = {}
	for piece: String in ["S", "E"]:
		lost[piece] = _find(piece)
	size = to.clamp(Vector2i.ONE, RoomParser.LARGEST)
	if size == Vector2i.ONE:
		size.y = 2
	for tile: Vector2i in _tiles.keys():
		if not Rect2i(Vector2i.ZERO, size).has_point(tile):
			_tiles.erase(tile)
	for edge: Vector3i in dividers.keys():
		if not _is_edge(edge):
			dividers.erase(edge)
	for piece: String in lost:
		if symbol_at(lost[piece]) != piece:
			_put(_nearest(lost[piece]), piece)
	_keep_exit_at_back()


## The exit is in the back row. One that is not moves to the nearest tile there, and a start that
## has the only tile there makes room for it.
func _keep_exit_at_back() -> void:
	var exit := _find("E")
	if exit.y <= 0:
		return
	_tiles.erase(exit)
	var to := _nearest(exit, true)
	if symbol_at(to) == "S":
		_tiles.erase(to)
		_put(to, "E")
		_put(_nearest(to), "S")
	else:
		_put(to, "E")


func set_kit(shadow: int, noise: int) -> void:
	shadow_steps = clampi(shadow, 0, MOST_USES)
	noises = clampi(noise, 0, MOST_USES)


func _put(tile: Vector2i, symbol: String) -> void:
	if symbol == ".":
		_tiles.erase(tile)
	else:
		_tiles[tile] = symbol


func _find(symbol: String) -> Vector2i:
	var at: Variant = _tiles.find_key(symbol)
	return at if at != null else Vector2i(-1, -1)


## The tile in the room with the fewest steps to this one that is floor. Without any floor, one
## that holds neither the start nor the exit. The first in reading order of those equally near.
func _nearest(from: Vector2i, at_back := false) -> Vector2i:
	for floor_only: bool in [true, false]:
		var best := Vector2i(-1, -1)
		var steps := 1000
		for y in (1 if at_back else size.y):
			for x in size.x:
				var tile := Vector2i(x, y)
				var symbol := symbol_at(tile)
				var fits := symbol == "." if floor_only else not symbol in ["S", "E"]
				var away := absi(x - from.x) + absi(y - from.y)
				if fits and away < steps:
					steps = away
					best = tile
		if best.x >= 0:
			return best
	return Vector2i.ZERO
