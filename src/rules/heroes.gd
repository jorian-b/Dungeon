class_name Heroes
extends RefCounted
## Everyone you can play. This is the only place a character is listed: the game, the character
## screen, room files ("hero two_tiles") and the room generator (hero=two_tiles) all read it.
## "traits" are fields of RoomState. What a character leaves out stays as it is for the rogue.

const ALL: Dictionary[String, Dictionary] = {
	"rogue": {
		"name": "Rogue", "badge": "", "traits": {},
		"text": "Moves one tile at a time. Knocks out enemies from behind.",
	},
	# No name or look yet, so it borrows the rogue's looks.
	"two_tiles": {
		"name": "No name yet", "badge": "x2", "traits": {"stride": 2},
		"text": "Moves two tiles at once, or one if a wall is in the way. Dashes straight through enemies from behind.",
	},
}


## Changes the room to be played by this character.
static func enter(room: RoomState, hero_id: String) -> void:
	var usual := RoomState.new()
	for other in ALL:
		for name: String in ALL[other].traits:
			room.set(name, usual.get(name))
	for name: String in ALL[hero_id].traits:
		room.set(name, ALL[hero_id].traits[name])
	room.hero_id = hero_id
