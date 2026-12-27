class_name Tutorial
extends RefCounted
## What one room teaches, a step at a time. Each step stays until the player has done it.
## Works from the rules alone, so it needs no screen.

## What the hand on screen shows.
enum Point { NOTHING, SWIPE, TAP, ENEMIES, BUTTON }

class Cue:
	var point := Point.NOTHING
	## For SWIPE and TAP: where the finger comes down, and where it swipes to, counted in tiles. Next
	## to the hero, so that the hand does not hide it.
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	## The finger passes over the low walls instead of the floor.
	var over_walls := false
	## For SWIPE: the move that the swipe stands for.
	var direction := Vector2i.ZERO
	var enemies: Array[int] = []
	## For BUTTON: the ability whose button it is. Nothing else is allowed until it is used.
	var button := HeroAction.Kind.MOVE
	## Nothing but waiting a turn is allowed until this step is done.
	var must_wait := false


## What is cut into the stone of a room, for good. Each lies with its middle `at` a place counted in
## tiles, and is so many tiles in `size`: on top of the wall tiles there, or on the floor. A line
## that is true has gold laid in. `letters` and `spacing` are in tiles too. Without lines it is a dagger
## that points to the right. Engraving draws them.
const ENGRAVINGS := {
	1: [{"at": Vector2(0.5, 4), "size": Vector2(2, 1),
		"lines": [["Swipe", true], ["to move", false]], "letters": 0.38, "spacing": 0.42}],
	2: [{"at": Vector2(1, 3), "size": Vector2(3, 1),
			"lines": [["Strike from", false], ["behind", true]], "letters": 0.39, "spacing": 0.42},
		{"at": Vector2(1, 4), "size": Vector2(0.9, 0.9)}],
	3: [{"at": Vector2(1.5, 3), "size": Vector2(2, 1),
		"lines": [["Tap", true], ["to wait", false]], "letters": 0.38, "spacing": 0.42}],
	7: [{"at": Vector2(2.5, 5), "size": Vector2(2, 1),
		"lines": [["Noise", true], ["draws eyes", false]], "letters": 0.38, "spacing": 0.42}],
	11: [{"at": Vector2(1.5, 3.5), "size": Vector2(4, 2),
		"lines": [["Shadow step", true], ["behind an enemy", false]], "letters": 0.52, "spacing": 0.62}],
}

## The ability a room hands out, with what the main menu says about it.
const LEARNED := {
	7: {
		"kind": HeroAction.Kind.NOISE,
		"name": "Noise",
		"text": "Throw a pebble. Grabs all enemies' attention, and those nearby might walk over to check.",
	},
	11: {
		"kind": HeroAction.Kind.SHADOW_STEP,
		"name": "Shadow step",
		"text": "Instantly appear right behind an enemy, ready to strike.",
	},
}

var room: int
var _moves := 0
var _waited := false
var _used: Dictionary[HeroAction.Kind, bool] = {}


func _init(number: int) -> void:
	room = number


## What there is to say about an ability, such as "shadow_step".
static func about(ability: String) -> Dictionary:
	for number in LEARNED:
		if LEARNED[number].name.to_snake_case() == ability:
			return LEARNED[number]
	return {}


static func teaches(number: int) -> bool:
	return number in [1, 2, 3, 7, 11]


## Tell it everything the player does. Undo does not take a lesson back.
func saw(action: HeroAction) -> void:
	_moves += 1
	_used[action.kind] = true
	if action.kind == HeroAction.Kind.MOVE and action.direction == Rules.WAIT:
		_waited = true


## Whether the current step lets the player do this.
func allows(state: RoomState, action: HeroAction) -> bool:
	var now := cue(state, HeroAction.Kind.MOVE)
	if now.point == Point.BUTTON:
		return action.kind == now.button
	return not now.must_wait or (action.kind == HeroAction.Kind.MOVE and action.direction == Rules.WAIT)


## While a button is pointed out, nothing else works.
func allows_undo(state: RoomState) -> bool:
	return cue(state, HeroAction.Kind.MOVE).point != Point.BUTTON


func cue(state: RoomState, aiming: HeroAction.Kind) -> Cue:
	var now := Cue.new()
	if state.status != RoomState.Status.PLAYING:
		return now
	match room:
		1:
			_move(now)
		2:
			_backstab(now, state)
		3:
			_wait(now)
		7:
			_noise(now, state, aiming)
		11:
			_shadow_step(now, state, aiming)
	return now


func _move(now: Cue) -> void:
	if _moves == 0:
		_swipe(now, Vector2(3.3, 5.75), Vector2i.UP)


## Until you stand behind the guard, the dagger in the floor shows the place.
func _backstab(now: Cue, state: RoomState) -> void:
	for enemy in state.enemies:
		if enemy.pos - enemy.facing == state.hero:
			_swipe(now, Vector2(0.95, 5.2), enemy.facing)
			now.over_walls = true


func _wait(now: Cue) -> void:
	if not _waited:
		now.point = Point.TAP
		now.from = Vector2(3.35, 5.62)
		now.must_wait = true


func _noise(now: Cue, state: RoomState, aiming: HeroAction.Kind) -> void:
	# Once it is pressed the game asks for a direction itself, and room 1 taught swiping.
	if _used.has(HeroAction.Kind.NOISE) or aiming == HeroAction.Kind.NOISE:
		return
	if AbilityMoments.is_now(room, state):
		now.point = Point.BUTTON
		now.button = HeroAction.Kind.NOISE


func _shadow_step(now: Cue, state: RoomState, aiming: HeroAction.Kind) -> void:
	# After the step comes a backstab, which room 2 taught.
	if _used.has(HeroAction.Kind.SHADOW_STEP):
		return
	if aiming == HeroAction.Kind.SHADOW_STEP:
		now.point = Point.ENEMIES
		for enemy in state.enemies:
			if Rules.shadow_step_target(state, enemy) != null:
				now.enemies.append(enemy.id)
	elif AbilityMoments.is_now(room, state):
		now.point = Point.BUTTON
		now.button = HeroAction.Kind.SHADOW_STEP


func _swipe(now: Cue, from: Vector2, direction: Vector2i) -> void:
	now.point = Point.SWIPE
	now.direction = direction
	now.from = from
	now.to = from + Vector2(direction)
