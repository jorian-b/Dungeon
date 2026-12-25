class_name Tutorial
extends RefCounted
## What one room teaches, a step at a time. Each step stays until the player has done it.
## Works from the rules alone, so it needs no screen.

## What the cue on screen points at.
enum Point { NOTHING, SWIPE, TAP_HERO, TILES, AREA, ENEMIES, BUTTON }

class Cue:
	## What to do. Only shown while the screen is darkened.
	var text := ""
	## A step that is new darkens the screen, apart from what it points at.
	var dim := false
	## Just something to read: it stays until the player taps, and nothing else happens meanwhile.
	var confirm := false
	## Puts the text at the bottom of the screen instead of next to what is lit.
	var low := false
	var point := Point.NOTHING
	## For SWIPE.
	var direction := Vector2i.ZERO
	## For TILES, each with an arrow above it, and for AREA, lit together as one spot.
	var tiles: Array[Vector2i] = []
	var enemies: Array[int] = []
	## For BUTTON: the ability whose button it is.
	var button := HeroAction.Kind.MOVE
	## Nothing but waiting a turn is allowed until this step is done.
	var must_wait := false


## The ability a room hands out, with what its card says.
const LEARNED := {
	7: {
		"kind": HeroAction.Kind.DISTRACT,
		"name": "Distract",
		"text": "Every enemy looks the way you swipe, for three turns. Meanwhile they can't catch you.",
	},
	11: {
		"kind": HeroAction.Kind.SHADOW_STEP,
		"name": "Shadow step",
		"text": "Appear right behind an enemy. It takes no turn, so you can backstab at once.",
	},
}

## Stands in for distract during the trial, see Heroes.NOISE_FOR_DISTRACT.
const NOISE := {
	"kind": HeroAction.Kind.NOISE,
	"name": "Noise",
	"text": "Throw a pebble the way you swipe. Every enemy looks where it lands. Those close by walk over to check.",
}

var room: int
var _moves := 0
var _waited := false
## How many steps that only wait for a tap are behind us.
var _page := 0
## Remembers _best_start for each state it was asked about.
var _best_starts: Dictionary[String, HeroAction.Kind] = {}
var _used: Dictionary[HeroAction.Kind, bool] = {}


func _init(number: int) -> void:
	room = number


## What there is to say about an ability, such as "shadow_step".
static func about(ability: String) -> Dictionary:
	if ability == "noise":
		return NOISE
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


## The player tapped to go on from a step that waits for that.
func acknowledge() -> void:
	_page += 1


## Whether the current step lets the player do this.
func allows(state: RoomState, action: HeroAction) -> bool:
	if not cue(state, HeroAction.Kind.MOVE).must_wait:
		return true
	return action.kind == HeroAction.Kind.MOVE and action.direction == Rules.WAIT


func cue(state: RoomState, aiming: HeroAction.Kind) -> Cue:
	var now := Cue.new()
	if state.status != RoomState.Status.PLAYING:
		return now
	match room:
		1:
			_move_and_hide(now, state)
		2:
			_backstab(now, state)
		3:
			_wait(now)
		7:
			_distract(now, state, aiming)
		11:
			_shadow_step(now, state, aiming)
	return now


func _move_and_hide(now: Cue, state: RoomState) -> void:
	if _moves == 0:
		now.point = Point.SWIPE
		now.direction = Vector2i.UP
		now.dim = true
		now.text = "Swipe to move"
	elif _page == 0:
		now.point = Point.AREA
		for enemy in state.enemies:
			now.tiles.append(enemy.pos)
			now.tiles.append_array(Rules.watched_tiles(state, enemy))
		now.dim = true
		now.confirm = true
		now.low = true
		now.text = "Skeletons only see the red squares.\nStay off them and you stay hidden."
	elif _page == 1:
		now.point = Point.TILES
		now.tiles = [state.exit]
		now.dim = true
		now.confirm = true
		now.text = "Reach the arch to leave the room."


func _backstab(now: Cue, state: RoomState) -> void:
	if state.enemies.is_empty() or _swipe_into_back(now, state):
		return
	now.point = Point.TILES
	now.tiles = [state.enemies[0].pos - state.enemies[0].facing]
	now.dim = _moves == 0
	now.text = "A skeleton strikes whoever stands in front of it.\nSneak up behind this one."


func _wait(now: Cue) -> void:
	if _waited:
		return
	now.point = Point.TAP_HERO
	now.must_wait = true
	now.dim = true
	now.text = "Enemies only move when you do.\nTap to wait a turn."


func _distract(now: Cue, state: RoomState, aiming: HeroAction.Kind) -> void:
	# Once it is pressed the game asks for a direction itself, and swiping was taught in room 1.
	var kind := HeroAction.Kind.NOISE if state.noises > 0 else HeroAction.Kind.DISTRACT
	if _used.has(HeroAction.Kind.DISTRACT) or _used.has(HeroAction.Kind.NOISE) or aiming == kind:
		return
	if _best_start(state) == kind:
		now.point = Point.BUTTON
		now.button = kind
		now.dim = true
		now.text = "No way past?\n" + ("Press Noise, then swipe to throw a pebble that way."
			if kind == HeroAction.Kind.NOISE else "Press Distract, then swipe the way they should look.")


func _shadow_step(now: Cue, state: RoomState, aiming: HeroAction.Kind) -> void:
	# After the step comes a backstab, which room 2 taught.
	if _used.has(HeroAction.Kind.SHADOW_STEP):
		return
	if aiming == HeroAction.Kind.SHADOW_STEP:
		now.point = Point.ENEMIES
		for enemy in state.enemies:
			if Rules.shadow_step_target(state, enemy) != null:
				now.enemies.append(enemy.id)
	elif _best_start(state) == HeroAction.Kind.SHADOW_STEP:
		now.point = Point.BUTTON
		now.button = HeroAction.Kind.SHADOW_STEP
		now.dim = true
		now.text = "Press Shadow step, then tap a skeleton to appear behind it."


## What the shortest way out from here starts with. An ability is only pointed out when this
## says it is time for it: used too early it is wasted, and the room can no longer be won.
func _best_start(state: RoomState) -> HeroAction.Kind:
	var key := state.key()
	if not _best_starts.has(key):
		var solution := Solver.solve(state)
		_best_starts[key] = HeroAction.Kind.MOVE if solution.is_empty() else solution[0].kind
	return _best_starts[key]


## Points into the enemy the hero stands right behind, if there is one.
func _swipe_into_back(now: Cue, state: RoomState) -> bool:
	for enemy in state.enemies:
		if enemy.pos - enemy.facing == state.hero:
			now.point = Point.SWIPE
			now.direction = enemy.facing
			now.dim = true
			now.text = "Swipe into its back to knock it out"
			return true
	return false
