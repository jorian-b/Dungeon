class_name BestTurns
extends RefCounted
## In how few turns a character can win a room, for the counter in the game. Finding that out can
## take seconds, longer on a phone, so tools/count_turns.gd does it in advance and writes it here.

## Fingerprint of the room at its start: the fewest turns, or -1 if it can't be won.
const TURNS: Dictionary[int, int] = {
	2519569573: 10, # rogue:01
	209514550: 13, # rogue:02
	3289953291: 17, # rogue:03
	721898070: 18, # rogue:04
	604720758: 14, # rogue:05
	3993276493: 14, # rogue:06
	1094866162: 13, # rogue:07
	3861868594: 13, # rogue:07:noise
	372331930: 19, # rogue:08
	1055893722: 19, # rogue:08:noise
	1412876501: 21, # rogue:09
	1090589717: 21, # rogue:09:noise
	1670104137: 20, # rogue:10
	1321690405: 20, # rogue:101
	4221731658: 9, # rogue:102
	1432233610: 24, # rogue:102:noise
	2786871177: 20, # rogue:10:noise
	2513701287: 8, # rogue:11
	985736423: 15, # rogue:11:noise
	611933162: 6, # rogue:12
	3493162794: 5, # rogue:12:noise
	986474255: 5, # rogue:13
	1707932239: 5, # rogue:13:noise
	3980089182: 11, # rogue:14
	406579870: 8, # rogue:14:noise
	2740449764: 16, # rogue:15
	3823152420: 16, # rogue:15:noise
	3688406305: 10, # rogue:16
	1540931557: 14, # rogue:17
	716208407: 11, # rogue:18
	4134774383: 17, # rogue:19
	928743889: 18, # rogue:20
	3483608616: 17, # rogue:21
	1485810024: 15, # rogue:21:noise
	1324598886: 5, # two_tiles:01
	2255711703: 7, # two_tiles:02
	2094982604: 12, # two_tiles:03
	1512701303: 5, # two_tiles:04
	3704717367: 9, # two_tiles:05
	2397752718: -1, # two_tiles:06
	770341394: -1, # two_tiles:07
	3056920250: -1, # two_tiles:08
	2709497333: -1, # two_tiles:09
	3845688681: -1, # two_tiles:10
	3746201158: 17, # two_tiles:101
	1034847689: -1, # two_tiles:102
	2449254086: 27, # two_tiles:11
	69453225: -1, # two_tiles:12
	2291791566: -1, # two_tiles:13
	990439197: 2, # two_tiles:14
	2394424963: 3, # two_tiles:15
	3931777378: 6, # two_tiles:16
	1784302630: 12, # two_tiles:17
	359841688: 9, # two_tiles:18
	4191825360: 15, # two_tiles:19
	572377170: 11, # two_tiles:20
	3102490919: -1, # two_tiles:21
}


## The same for the same room with the same character.
static func fingerprint(room: RoomState) -> int:
	var plates := [room.plates.keys(), room.gates.keys()] if not room.gates.is_empty() else []
	return hash(str([room.size, room.walls.keys(), room.spikes.keys(), room.exit, room.key(),
		room.enemies.map(func(enemy: EnemyState) -> int: return enemy.kind)] + plates))


## The fewest turns as text. "?" for a room that was never worked out.
static func tell(room: RoomState) -> String:
	var turns: int = TURNS.get(fingerprint(room), -2)
	return {-2: "?", -1: "∞"}.get(turns, str(turns))
