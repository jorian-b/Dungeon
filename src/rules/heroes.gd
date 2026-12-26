class_name Heroes
extends RefCounted
## Everyone you can play. This is the only place a character is listed: the game, the character
## screen, room files ("hero two_tiles") and the room generator (hero=two_tiles) all read it.
## "traits" are fields of RoomState. What a character leaves out stays as it is for the others.
## "abilities" are what it can ever learn. Each room decides which of them it has there.
## "rooms" are the ones made for it: its own floors. "playable" says whether it can be chosen yet.

const ALL: Dictionary[String, Dictionary] = {
	"rogue": {
		"name": "Rogue", "badge": "", "traits": {}, "abilities": ["noise", "shadow_step"], "playable": true,
		"rooms": [1, 2, 3, 25, 4, 26, 5, 6, 27, 28, 101,
			7, 8, 9, 10, 11, 12, 29, 13, 14, 30, 31, 35, 15, 32, 102,
			16, 17, 18, 33, 19, 34, 20, 21],
		"text": "Moves one tile at a time. Knocks out enemies from behind.",
	},
	# Set aside for now: it has no name or look yet. Its rooms are in rooms/two_tiles.
	"two_tiles": {
		"name": "No name yet", "badge": "x2", "traits": {"stride": 2}, "abilities": [], "playable": false,
		"rooms": [],
		"text": "Moves two tiles at once, or one if a wall is in the way. Dashes straight through enemies from behind.",
	},
}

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
	if not "noise" in ALL[hero_id].abilities:
		room.noises = 0
	if not "shadow_step" in ALL[hero_id].abilities:
		room.shadow_steps = 0
	room.kit = Vector3i(room.shadow_steps, room.distracts, room.noises)
