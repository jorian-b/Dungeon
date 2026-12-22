class_name Heroes
extends RefCounted
## Everyone you can play. This is the only place a character is listed: the game, the character
## screen, room files ("hero two_tiles") and the room generator (hero=two_tiles) all read it.
## "traits" are fields of RoomState. What a character leaves out stays as it is for the others.
## "abilities" can each be used once a room. "rooms" are the ones they play, in order.

const ALL: Dictionary[String, Dictionary] = {
	"novice": {
		"name": "Novice", "badge": "", "traits": {}, "abilities": [], "rooms": [1, 2, 3, 4, 5, 6],
		"text": "Moves one tile at a time. Knocks out enemies from behind.",
	},
	"trickster": {
		"name": "Trickster", "badge": "", "traits": {}, "abilities": ["distract"], "rooms": [7, 8, 9, 10],
		"text": "Moves one tile at a time. Knocks out enemies from behind.",
	},
	"rogue": {
		"name": "Rogue", "badge": "", "traits": {}, "abilities": ["distract", "shadow_step"],
		"rooms": [11, 12, 13, 14, 15],
		"text": "Moves one tile at a time. Knocks out enemies from behind.",
	},
	# No name or look yet. No rooms of its own yet either, so it tries everyone's.
	"two_tiles": {
		"name": "No name yet", "badge": "x2", "traits": {"stride": 2}, "abilities": ["distract", "shadow_step"],
		"rooms": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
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


## Gives the room the abilities of this character, instead of those in its file.
static func equip(room: RoomState, hero_id: String) -> void:
	room.distracts = int("distract" in ALL[hero_id].abilities)
	room.shadow_steps = int("shadow_step" in ALL[hero_id].abilities)


## The first character who plays this room.
static func who_plays(number: int) -> String:
	for id in ALL:
		if number in ALL[id].rooms:
			return id
	return "rogue"


## The character after this one, or "" after the last.
static func after(hero_id: String) -> String:
	var ids := ALL.keys()
	var next := ids.find(hero_id) + 1
	return ids[next] if next < ids.size() else ""
