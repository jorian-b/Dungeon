class_name Heroes
extends RefCounted
## Everyone you can play. This is the only place a character is listed: the game, the character
## screen, room files ("hero two_tiles") and the room generator (hero=two_tiles) all read it.
## "traits" are fields of RoomState. What a character leaves out stays as it is for the others.
## "abilities" can each be used once a room. "rooms" are the ones made
## for them, though anyone can play any room.

const ALL: Dictionary[String, Dictionary] = {
	"novice": {
		"name": "Novice", "badge": "", "traits": {}, "abilities": [], 
		"rooms": [1, 2, 3, 4, 5, 6, 101, 16, 17, 18, 19, 20],
		"text": "Moves one tile at a time. Knocks out enemies from behind.",
	},
	"trickster": {
		"name": "Trickster", "badge": "", "traits": {}, "abilities": ["distract"], "rooms": [7, 8, 9, 10],
		"text": "Moves one tile at a time. Knocks out enemies from behind.",
	},
	"rogue": {
		"name": "Rogue", "badge": "", "traits": {}, "abilities": ["distract", "shadow_step"],
		"rooms": [11, 12, 13, 14, 15, 21],
		"text": "Moves one tile at a time. Knocks out enemies from behind.",
	},
	# No name or look yet.
	"two_tiles": {
		"name": "No name yet", "badge": "x2", "traits": {"stride": 2}, "abilities": [],
		"rooms": [22, 23, 24],
		"text": "Moves two tiles at once, or one if a wall is in the way. Dashes straight through enemies from behind.",
	},
}

## After the tutorial you go on as the rogue, not as whoever the next room is made for.
const AFTER_THE_TUTORIAL := {101: "rogue"}


## Who is suggested after this character wins this room. Empty to go on as the same one.
static func next_after(hero_id: String, room: int) -> String:
	if not room in ALL[hero_id].rooms or Floors.next(room) in ALL[hero_id].rooms:
		return ""
	for other in ALL:
		if Floors.next(room) in ALL[other].rooms:
			return AFTER_THE_TUTORIAL.get(room, other)
	return ""


## The first room made for this character after the given one, or their very first if none is left.
static func first_room(hero_id: String, after := 0) -> int:
	var order := Floors.order()
	for room: int in ALL[hero_id].rooms:
		if order.find(room) > order.find(after):
			return room
	return ALL[hero_id].rooms[0]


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
