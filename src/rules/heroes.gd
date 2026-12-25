class_name Heroes
extends RefCounted
## Everyone you can play. This is the only place a character is listed: the game, the character
## screen, room files ("hero two_tiles") and the room generator (hero=two_tiles) all read it.
## "traits" are fields of RoomState. What a character leaves out stays as it is for the others.
## "abilities" are what it can ever learn. Each room decides which of them it has there.
## "rooms" are the ones made for it: its own floors. "playable" says whether it can be chosen yet.

const ALL: Dictionary[String, Dictionary] = {
	"rogue": {
		"name": "Rogue", "badge": "", "traits": {}, "abilities": ["distract", "shadow_step"], "playable": true,
		"rooms": [1, 2, 3, 4, 5, 6, 101, 7, 8, 9, 10, 11, 12, 13, 14, 15, 102, 16, 17, 18, 19, 20, 21],
		"text": "Moves one tile at a time. Knocks out enemies from behind.",
	},
	# Set aside for now: it has no name or look yet. Its rooms are in rooms/two_tiles.
	"two_tiles": {
		"name": "No name yet", "badge": "x2", "traits": {"stride": 2}, "abilities": [], "playable": false,
		"rooms": [],
		"text": "Moves two tiles at once, or one if a wall is in the way. Dashes straight through enemies from behind.",
	},
}

## A trial: the game hands out noise wherever a room has distract. The rooms themselves still say
## distract, so setting this to false brings the old ability back everywhere.
const NOISE_FOR_DISTRACT := true
## These can't be won with noise, so they keep distract until they are changed.
const KEEP_DISTRACT: Array[int] = [10, 102]


## The characters you can choose.
static func playable() -> Array:
	return ALL.keys().filter(func(id: String) -> bool: return ALL[id].playable)


## Changes the room to be played by this character.
static func enter(room: RoomState, hero_id: String) -> void:
	var usual := RoomState.new()
	for other in ALL:
		for name: String in ALL[other].traits:
			room.set(name, usual.get(name))
	for name: String in ALL[hero_id].traits:
		room.set(name, ALL[hero_id].traits[name])
	room.hero_id = hero_id


## Takes away the abilities in the room that this character does not have.
static func equip(room: RoomState, hero_id: String) -> void:
	if not "distract" in ALL[hero_id].abilities:
		room.distracts = 0
		room.noises = 0
	if not "shadow_step" in ALL[hero_id].abilities:
		room.shadow_steps = 0
	_fill_kit(room)


## The ability the game uses for this one, such as "noise" for "distract" during the trial.
static func in_use(ability: String) -> String:
	return "noise" if NOISE_FOR_DISTRACT and ability == "distract" else ability


## Hands out noise instead of distract.
static func swap_distract(room: RoomState, number: int) -> void:
	if number in KEEP_DISTRACT:
		return
	room.noises += room.distracts
	room.distracts = 0
	_fill_kit(room)


static func _fill_kit(room: RoomState) -> void:
	room.kit = Vector3i(room.shadow_steps, room.distracts, room.noises)
