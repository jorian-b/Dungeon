class_name RoomWriter
extends RefCounted
## Turns a room at its start back into the text that RoomParser reads.

const ABILITIES: Array[String] = ["shadow_step", "distract", "noise"]


static func write(room: RoomState) -> String:
	var enemies: Dictionary[Vector2i, String] = {}
	for enemy in room.enemies:
		enemies[enemy.pos] = _symbol(enemy)
	var text := ""
	for y in room.size.y:
		for x in room.size.x:
			var pos := Vector2i(x, y)
			if pos == room.hero:
				text += "S"
			elif pos == room.exit:
				text += "E"
			elif enemies.has(pos):
				text += enemies[pos]
			elif room.walls.has(pos):
				text += "#"
			elif room.spikes.has(pos):
				text += "x"
			elif room.plates.has(pos):
				text += "o"
			elif room.gates.has(pos):
				text += "="
			else:
				text += "."
		text += "\n"
	var lines: Array[String] = []
	for i in ABILITIES.size():
		if room.kit[i] > 0:
			lines.append("%s %d" % [ABILITIES[i], room.kit[i]])
	var edges: Array = room.fences.keys() + room.fence_gates.keys()
	edges.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return [a.y, a.x, a.z] < [b.y, b.x, b.z])
	for edge: Vector3i in edges:
		lines.append("divider %d %d %s %s" % [edge.x, edge.y, "right" if edge.z == 0 else "down",
			"wall" if room.fences.has(edge) else "gate"])
	if room.hero_id != "rogue":
		lines.append("hero " + room.hero_id)
	if not lines.is_empty():
		text += "\n" + "\n".join(lines) + "\n"
	return text


## A boss has one symbol, whichever way it looks.
static func _symbol(enemy: EnemyState) -> String:
	for symbol: String in RoomParser.ENEMIES:
		var known: Array = RoomParser.ENEMIES[symbol]
		if known[0] == enemy.kind and (enemy.is_boss() or known[1] == enemy.post_facing):
			return symbol
	return "."
