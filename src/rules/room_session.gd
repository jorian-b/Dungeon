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


## How many turns were used so far. A shadow step does not use one. A hit that gives it back does.
func turns() -> int:
	var used := 0
	for i in _history.size():
		var after := _history[i + 1] if i + 1 < _history.size() else state
		used += int(after.shadow_steps >= _history[i].shadow_steps)
	return used


## The room as it was at the start.
func start() -> RoomState:
	return state if _history.is_empty() else _history[0]


## Every state from the start until now. What was undone is not in it.
func run() -> Array[RoomState]:
	return _history + ([state] as Array[RoomState])


func restart() -> void:
	if not _history.is_empty():
		state = _history[0]
		_history.clear()
