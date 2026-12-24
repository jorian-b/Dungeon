class_name BestTurns
extends RefCounted
## In how few turns a character can win a room, for the counter in the game. Finding that out can
## take seconds, longer on a phone, so tools/count_turns.gd does it in advance and writes it here.

## Fingerprint of the room at its start: the fewest turns, or -1 if it can't be won.
const TURNS: Dictionary[int, int] = {
	811552297: 10, # novice:01
	1081794138: 13, # novice:02
	3395332943: 17, # novice:03
	4111914138: 18, # novice:04
	3809531578: 14, # novice:05
	1950793777: 14, # novice:06
	2626877941: -1, # novice:07
	159897405: -1, # novice:08
	744839000: -1, # novice:09
	2006418540: -1, # novice:10
	1507361688: 16, # novice:101
	197053897: -1, # novice:11
	3278732: -1, # novice:12
	3456723857: -1, # novice:13
	2603127552: -1, # novice:14
	3726837350: -1, # novice:15
	3640059653: 10, # novice:16
	2670797257: 14, # novice:17
	772857467: 11, # novice:18
	1224135251: 17, # novice:19
	138816565: 18, # novice:20
	4075139242: -1, # novice:21
	643211309: -1, # novice:22
	1644282992: 10, # novice:23
	1932998261: 16, # novice:24
	262112011: 3, # rogue:01
	674692860: 8, # rogue:02
	2845892657: 3, # rogue:03
	3274764348: 18, # rogue:04
	3260091292: 4, # rogue:05
	1677909011: 1, # rogue:06
	438858967: 3, # rogue:07
	1583283935: 2, # rogue:08
	3850090938: 3, # rogue:09
	2816236430: 3, # rogue:10
	3682304634: 12, # rogue:101
	2304002219: 8, # rogue:11
	2786243886: 6, # rogue:12
	2185825587: 5, # rogue:13
	1332229282: 11, # rogue:14
	3453952584: 16, # rogue:15
	143540455: 10, # rogue:16
	3469245355: 5, # rogue:17
	4078159069: 2, # rogue:18
	2908122741: 11, # rogue:19
	3444118167: 4, # rogue:20
	788304844: 17, # rogue:21
	3340320335: 1, # rogue:22
	373384722: 7, # rogue:23
	1660113495: 4, # rogue:24
	1855460970: 7, # trickster:01
	2024481403: 10, # trickster:02
	144274320: 10, # trickster:03
	811011643: 18, # trickster:04
	558472955: 9, # trickster:05
	1670534130: 12, # trickster:06
	3050362166: 13, # trickster:07
	1843361502: 19, # trickster:08
	3793039961: 21, # trickster:09
	3096496077: 20, # trickster:10
	4206805209: 15, # trickster:101
	620538122: -1, # trickster:11
	4033010221: -1, # trickster:12
	1863374898: -1, # trickster:13
	1009778593: -1, # trickster:14
	3446577703: -1, # trickster:15
	2603567558: 10, # trickster:16
	1634305162: 10, # trickster:17
	1492163452: 8, # trickster:18
	1273659444: 12, # trickster:19
	858122550: 10, # trickster:20
	2366167563: -1, # trickster:21
	3859193614: 6, # trickster:22
	50934033: 10, # trickster:23
	1652738614: 8, # trickster:24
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
	3905042937: 13, # two_tiles:101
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
	70118446: 11, # two_tiles:22
	449312305: 15, # two_tiles:23
	3828323158: 17, # two_tiles:24
}


## The same for the same room with the same character.
static func fingerprint(room: RoomState) -> int:
	var plates := [room.plates.keys(), room.gates.keys()] if not room.gates.is_empty() else []
	plates += [room.leaps] if not room.leaps.is_empty() else []
	return hash(str([room.size, room.walls.keys(), room.spikes.keys(), room.exit, room.key(),
		room.enemies.map(func(enemy: EnemyState) -> int: return enemy.kind)] + plates))


## The fewest turns as text. "?" for a room that was never worked out.
static func tell(room: RoomState) -> String:
	var turns: int = TURNS.get(fingerprint(room), -2)
	return {-2: "?", -1: "∞"}.get(turns, str(turns))
