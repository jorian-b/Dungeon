class_name BestTurns
extends RefCounted
## In how few turns a character can win a room, for the counter in the game. Finding that out can
## take seconds, longer on a phone, so tools/count_turns.gd does it in advance and writes it here.

## Fingerprint of the room at its start: the fewest turns, or -1 if it can't be won.
const TURNS: Dictionary[int, int] = {
	811552297: 10, # rogue:01
	1081794138: 13, # rogue:02
	3395332943: 17, # rogue:03
	4111914138: 18, # rogue:04
	3809531578: 14, # rogue:05
	1950793777: 14, # rogue:06
	3050362166: 13, # rogue:07
	1843361502: 19, # rogue:08
	3793039961: 21, # rogue:09
	3096496077: 20, # rogue:10
	1341050879: 20, # rogue:101
	3266745924: 9, # rogue:102
	2304002219: 8, # rogue:11
	2786243886: 6, # rogue:12
	2185825587: 5, # rogue:13
	1332229282: 11, # rogue:14
	3453952584: 16, # rogue:15
	3640059653: 10, # rogue:16
	2670797257: 14, # rogue:17
	772857467: 11, # rogue:18
	1224135251: 17, # rogue:19
	138816565: 18, # rogue:20
	788304844: 17, # rogue:21
	900198282: 5, # two_tiles:01
	43276187: 7, # two_tiles:02
	3483978928: 12, # two_tiles:03
	3175904091: 5, # two_tiles:04
	3898177563: 9, # two_tiles:05
	3846118674: -1, # two_tiles:06
	2068188758: -1, # two_tiles:07
	1518836734: -1, # two_tiles:08
	3307611001: -1, # two_tiles:09
	749544685: -1, # two_tiles:10
	1060791232: 17, # two_tiles:101
	3511755299: -1, # two_tiles:102
	3933332010: 27, # two_tiles:11
	1544838989: -1, # two_tiles:12
	2261753170: -1, # two_tiles:13
	1408156865: 2, # two_tiles:14
	1327194951: 3, # two_tiles:15
	2981425894: 6, # two_tiles:16
	2012163498: 12, # two_tiles:17
	3573533852: 9, # two_tiles:18
	4272336212: 15, # two_tiles:19
	2939492950: 11, # two_tiles:20
	3718772523: -1, # two_tiles:21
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
