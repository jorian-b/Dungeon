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


## What is cut into the stone of a room, for good. Each lies with its middle `at` a place counted in
## tiles, and is so many tiles in `size`: on top of the wall tiles there, or on the floor. A line
## that is true has gold laid in. `letters` and `spacing` are in tiles too. One with an `icon` is the
## icon of the ability that the room hands out, on the wall tile next to the words. With neither it is a
## dagger that points to the right. Engraving draws them.
const ENGRAVINGS := {
	1: [{"at": Vector2(0.5, 4), "size": Vector2(2, 1),
		"lines": [["Swipe", true], ["to move", false]], "letters": 0.38, "spacing": 0.42}],
	2: [{"at": Vector2(1, 3), "size": Vector2(3, 1),
			"lines": [["Strike from", false], ["behind", true]], "letters": 0.39, "spacing": 0.42},
		{"at": Vector2(1, 4), "size": Vector2(0.9, 0.9)}],
	3: [{"at": Vector2(1.5, 3), "size": Vector2(2, 1),
		"lines": [["Tap", true], ["to wait", false]], "letters": 0.38, "spacing": 0.42}],
	7: [{"at": Vector2(2.5, 5), "size": Vector2(2, 1),
			"lines": [["Noise", true], ["distracts", false]], "letters": 0.38, "spacing": 0.42},
		{"at": Vector2(2, 4), "size": Vector2(1, 1), "icon": "noise"}],
	11: [{"at": Vector2(1.5, 3.5), "size": Vector2(4, 2),
			"lines": [["Shadow step", true], ["behind an enemy", false]], "letters": 0.52, "spacing": 0.62},
		{"at": Vector2(2, 5), "size": Vector2(1, 1), "icon": "shadow_step"}],
}

## Where a finger can tap next to the hero, best first, and what the hand covers around that point.
const SPOTS: Array[Vector2] = [Vector2(1.35, -0.38), Vector2(-1.35, -0.38), Vector2(-0.1, 0.95), Vector2(-0.1, -2.0)]
const HAND := Rect2(-0.15, -0.2, 0.95, 0.95)

## The ability a room hands out, with what the main menu says about it.
const LEARNED := {
	7: {
		"kind": HeroAction.Kind.NOISE,
		"name": "Noise",
		"text": "Throw a pebble. All enemies look at it, and those nearby walk over to check.",
	},
	11: {
		"kind": HeroAction.Kind.SHADOW_STEP,
		"name": "Shadow step",
		"text": "Instantly appear right behind an enemy, ready to strike.",
	},
}

## The rooms that teach what every character can do: to move, to strike from behind and to wait.
const MOVE_ROOM := 1
const BACKSTAB_ROOM := 2
const WAIT_ROOM := 3

var room: int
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
	return number in [MOVE_ROOM, BACKSTAB_ROOM, WAIT_ROOM] or LEARNED.has(number)


## Tell it everything the player does. Undo does not take a lesson back.
func saw(action: HeroAction) -> void:
	_used[action.kind] = true
	if action.kind == HeroAction.Kind.MOVE and action.direction == Rules.WAIT:
		_waited = true


## Whether the current step lets the player do this.
func allows(state: RoomState, action: HeroAction) -> bool:
	var now := cue(state, HeroAction.Kind.MOVE)
	return now.point != Point.BUTTON or action.kind == now.button


## While a button is pointed out, nothing else works.
func allows_undo(state: RoomState) -> bool:
	return cue(state, HeroAction.Kind.MOVE).point != Point.BUTTON


func cue(state: RoomState, aiming: HeroAction.Kind) -> Cue:
	var now := Cue.new()
	if state.status != RoomState.Status.PLAYING:
		return now
	match room:
		MOVE_ROOM:
			_move(now)
		BACKSTAB_ROOM:
			_backstab(now, state)
		WAIT_ROOM:
			_wait(now, state)
		_:
			match LEARNED.get(room, {}).get("kind"):
				HeroAction.Kind.NOISE:
					_noise(now, state, aiming)
				HeroAction.Kind.SHADOW_STEP:
					_shadow_step(now, state, aiming)
	return now


func _move(now: Cue) -> void:
	if _used.is_empty():
		_swipe(now, Vector2(3.3, 5.75), Vector2i.UP)


## Until you stand behind the guard, the dagger in the floor shows the place.
func _backstab(now: Cue, state: RoomState) -> void:
	for enemy in state.enemies:
		if enemy.pos - enemy.facing == state.hero:
			_swipe(now, Vector2(0.95, 5.2), enemy.facing)
			now.over_walls = true


## The hand goes along with the hero until the player has tapped once.
func _wait(now: Cue, state: RoomState) -> void:
	if not _waited:
		now.point = Point.TAP
		now.from = _beside(state)
		now.over_walls = true


## Where a tapping finger comes down next to the hero: the first of SPOTS where the hand stays in
## the room and off the words.
func _beside(state: RoomState) -> Vector2:
	for spot in SPOTS:
		var tip := Vector2(state.hero) + spot
		var hand := Rect2(tip + HAND.position, HAND.size)
		var covers := func(engraving: Dictionary) -> bool:
			return hand.intersects(Rect2(engraving.at - engraving.size / 2, engraving.size))
		if Rect2(Vector2(-0.6, -0.6), Vector2(state.size) + Vector2(0.2, 0.2)).encloses(hand) \
				and not ENGRAVINGS.get(room, []).any(covers):
			return tip
	return Vector2(state.hero) + SPOTS[0]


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
