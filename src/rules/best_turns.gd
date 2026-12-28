class_name BestTurns
extends RefCounted
## In how few turns a character can win a room, for the counter in the game. Finding that out can
## take seconds, longer on a phone, so tools/count_turns.gd does it in advance and writes it here.

## Fingerprint of the room at its start: the fewest turns, or -1 if it can't be won.
## A variable only so that the tests can bring rooms of their own.
static var TURNS: Dictionary[int, int] = {
	4075276099: 10, # rogue:01
	209514550: 13, # rogue:02
	3289953291: 17, # rogue:03
	721898070: 18, # rogue:04
	604720758: 14, # rogue:05
	3993276493: 14, # rogue:06
	3861868594: 13, # rogue:07
	1055893722: 19, # rogue:08
	1090589717: 21, # rogue:09
	4212363582: 20, # rogue:10
	797189830: 21, # rogue:101
	4224201087: 36, # rogue:102
	2640831353: 38, # rogue:103
	3477701593: 14, # rogue:11
	847864439: 4, # rogue:12
	1707932239: 5, # rogue:13
	1720551935: 8, # rogue:14
	3340419529: 15, # rogue:15
	1540931557: 14, # rogue:16
	3688406305: 10, # rogue:17
	716208407: 11, # rogue:18
	928743889: 18, # rogue:20
	2337780880: 16, # rogue:21
	2393478320: 16, # rogue:25
	3385269486: 18, # rogue:26
	502491998: 12, # rogue:27
	1558166765: 16, # rogue:28
	96449643: 8, # rogue:29
	1175344606: 11, # rogue:31
	1783863087: 10, # rogue:32
	3174581671: 15, # rogue:33
	1911259296: 14, # rogue:34
	2097318197: 9, # rogue:35
	807728304: 8, # rogue:36
	3867996479: 9, # rogue:37
	3885281784: 10, # rogue:38
	823935550: 10, # rogue:39
	2637713901: 9, # rogue:40
	3137499615: 11, # rogue:41
	1405676754: 16, # rogue:42
	2113001371: 10, # rogue:43
	1266291696: 9, # rogue:44
	3732068271: 13, # rogue:45
	2780022692: 11, # rogue:46
	2096642474: 14, # rogue:49
	2865589260: 12, # rogue:50
	2716580291: 12, # rogue:51
	3594850833: 14, # rogue:52
	2784338056: 15, # rogue:53
	4002987042: 16, # rogue:54
	16071404: 21, # rogue:55
	2072107729: 17, # rogue:56
	38754080: 15, # rogue:57
	1902111814: 16, # rogue:58
	3482624717: 27, # rogue:59
	3992890766: 15, # rogue:60
	2880305412: 8, # two_tiles:01
	2255711703: 7, # two_tiles:02
	2094982604: 12, # two_tiles:03
	1512701303: 5, # two_tiles:04
	3704717367: 9, # two_tiles:05
	2397752718: -1, # two_tiles:06
	770341394: -1, # two_tiles:07
	3056920250: -1, # two_tiles:08
	2709497333: -1, # two_tiles:09
	976213790: -1, # two_tiles:10
	3221700583: 18, # two_tiles:101
	2910935006: -1, # two_tiles:102
	3512089080: -1, # two_tiles:103
	646251960: 25, # two_tiles:11
	1719122166: -1, # two_tiles:12
	2291791566: -1, # two_tiles:13
	2304411262: 5, # two_tiles:14
	2027153448: -1, # two_tiles:15
	1784302630: 12, # two_tiles:16
	3931777378: 6, # two_tiles:17
	359841688: 9, # two_tiles:18
	572377170: 11, # two_tiles:20
	674854127: -1, # two_tiles:21
	4288803217: -1, # two_tiles:25
	2272592463: 10, # two_tiles:26
	1861431327: 9, # two_tiles:27
	3982677518: 18, # two_tiles:28
	1805904171: -1, # two_tiles:29
	4041584445: -1, # two_tiles:31
	470597006: -1, # two_tiles:32
	3231632648: 7, # two_tiles:33
	1968310273: 9, # two_tiles:34
	1206643477: -1, # two_tiles:35
	187043472: -1, # two_tiles:36
	2361355775: -1, # two_tiles:37
	184118232: -1, # two_tiles:38
	3393965405: -1, # two_tiles:39
	1838002125: -1, # two_tiles:40
	1581334718: -1, # two_tiles:41
	2759348563: 12, # two_tiles:42
	4114027899: -1, # two_tiles:43
	878183983: -1, # two_tiles:44
	790772784: 9, # two_tiles:45
	2423655973: 8, # two_tiles:46
	4058666602: 7, # two_tiles:49
	1513692299: -1, # two_tiles:50
	40520611: -1, # two_tiles:51
	3075977554: -1, # two_tiles:52
	3751458120: -1, # two_tiles:53
	2345950531: -1, # two_tiles:54
	990888877: -1, # two_tiles:55
	3046925202: 12, # two_tiles:56
	3760628513: -1, # two_tiles:57
	685101318: 25, # two_tiles:58
	2113175437: -1, # two_tiles:59
	2679624685: -1, # two_tiles:60
}


## The same for the same room with the same character.
static func fingerprint(room: RoomState) -> int:
	var plates := [room.plates.keys(), room.gates.keys()] if not room.gates.is_empty() else []
	if not room.crust.is_empty():
		plates.append(room.crust)
	return hash(str([room.size, room.walls.keys(), room.spikes.keys(), room.exit, room.key(),
		room.enemies.map(func(enemy: EnemyState) -> int: return enemy.kind)] + plates))


## The fewest turns as text. "?" for a room that was never worked out.
static func tell(room: RoomState) -> String:
	var turns: int = TURNS.get(fingerprint(room), -2)
	return {-2: "?", -1: "∞"}.get(turns, str(turns))
