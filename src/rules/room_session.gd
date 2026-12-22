class_name RoomSession
extends RefCounted
## One attempt at a room: the current state plus the history needed for undo.

var state: RoomState
var _history: Array[RoomState] = []


func _init(start: RoomState) -> void:
	state = start


## Returns false if the action is not allowed.
func act(direction: Vector2i) -> bool:
	return perform(HeroAction.move(direction))


## Returns false if the action is not allowed.
func perform(action: HeroAction) -> bool:
	var next := Rules.perform(state, action)
	if next == null:
		return false
	_history.append(state)
	state = next
	return true


## Returns false if there is nothing to undo.
func undo() -> bool:
	if _history.is_empty():
		return false
	state = _history.pop_back()
	return true


func restart() -> void:
	if not _history.is_empty():
		state = _history[0]
		_history.clear()
