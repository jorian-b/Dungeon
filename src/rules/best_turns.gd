class_name BestTurns
extends RefCounted
## In how few turns a character can win a room, for the counter in the game. Finding that out can
## take seconds, longer on a phone, so tools/count_turns.gd does it in advance and writes it here.

## Fingerprint of the room at its start: the fewest turns, or -1 if it can't be won.
const TURNS: Dictionary[int, int] = {
	4158790049: 10, # rogue:01
	2064254098: 13, # rogue:02
	127587143: 17, # rogue:03
	461813394: 18, # rogue:04
	3161291954: 14, # rogue:05
	3703552745: 14, # rogue:06
	689867566: 13, # rogue:07
	1373429358: 13, # rogue:07:noise
	2735049430: 19, # rogue:08
	682235414: 18, # rogue:08:noise
	4047281617: 21, # rogue:09
	1258955025: 15, # rogue:09:noise
	1857634117: 20, # rogue:10
	2097016801: 20, # rogue:101
	1288222822: 9, # rogue:102
	2940336773: 19, # rogue:10:noise
	801503523: 8, # rogue:11
	1485065315: 11, # rogue:11:noise
	747460902: 6, # rogue:12
	425174118: 5, # rogue:12:noise
	4189438827: 5, # rogue:13
	2507443883: 5, # rogue:13:noise
	825905306: 11, # rogue:14
	3438877658: 8, # rogue:14:noise
	2544364544: 16, # rogue:15
	3520978752: 16, # rogue:15:noise
	1660284349: 10, # rogue:16
	2178087041: 14, # rogue:17
	733437491: 11, # rogue:18
	4139734283: 17, # rogue:19
	3108127213: 18, # rogue:20
	217836292: 17, # rogue:21
	3155524: 9, # rogue:21:noise
	1580236738: 5, # two_tiles:01
	2116266643: 7, # two_tiles:02
	1844001128: 12, # two_tiles:03
	4053967379: 5, # two_tiles:04
	582738643: 9, # two_tiles:05
	3179052170: -1, # two_tiles:06
	3374455886: -1, # two_tiles:07
	935135222: -1, # two_tiles:08
	314959601: -1, # two_tiles:09
	254735461: -1, # two_tiles:10
	4033380706: 17, # two_tiles:101
	3836944005: -1, # two_tiles:102
	4044781026: 27, # two_tiles:11
	502521477: -1, # two_tiles:12
	3744837322: -1, # two_tiles:13
	381303801: 2, # two_tiles:14
	1381412927: 3, # two_tiles:15
	3133120094: 6, # two_tiles:16
	3650922786: 12, # two_tiles:17
	1575133460: 9, # two_tiles:18
	1386327244: 15, # two_tiles:19
	3949823182: 11, # two_tiles:20
	641866147: -1, # two_tiles:21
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
