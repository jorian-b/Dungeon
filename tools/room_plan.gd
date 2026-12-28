extends RefCounted
## What happens in a solution, without the plain steps. Two rooms where the same happens may feel the same, but that is
## only a hint: it does not see how each thing is set up, or what you do on foot.
const RoomCheck := preload("res://tools/room_check.gd")

static func of(room: RoomState, actions: Array[HeroAction]) -> Array[String]:
	var told: Array[String] = []
	var state := room
	var heard := {}
	for action: HeroAction in actions:
		var next := Rules.perform(state, action)
		var kinds := {}
		var calm := {}
		var modes := {}
		for enemy in state.enemies:
			kinds[enemy.id] = str(EnemyState.Kind.keys()[enemy.kind]).to_lower()
			calm[enemy.id] = enemy.mode == EnemyState.Mode.CALM
			modes[enemy.id] = ["calm", "chasing", "chasing", "called"][enemy.mode]
		if action.kind == HeroAction.Kind.NOISE:
			told.append("noise")
			for enemy in state.enemies:
				heard[enemy.id] = enemy.pos
		elif action.kind == HeroAction.Kind.SHADOW_STEP:
			told.append("shadow " + str(kinds.get(action.enemy_id, "?")) + (" moved" if heard.has(action.enemy_id) and _pos(state, action.enemy_id) != heard[action.enemy_id] else "") + (" onto spikes" if next.spikes.has(next.hero) else ""))
		for id: int in next.beaten:
			if not state.beaten.has(id):
				var by := "stab " if next.beaten[id] == next.hero else ("spiked " if next.spikes.has(next.beaten[id]) else "gated ")
				told.append(by + str(kinds.get(id, "?")) + ("" if by == "stab " else " " + str(modes.get(id, "?"))))
		if RoomCheck.hides_behind_an_enemy(next) and (told.is_empty() or told[-1] != "hide"):
			told.append("hide")
		for enemy in next.enemies:
			if enemy.mode != EnemyState.Mode.CALM and calm.get(enemy.id, false) and action.kind == HeroAction.Kind.MOVE:
				told.append("lure " + str(kinds[enemy.id]))
		state = next
	return told


static func _pos(state: RoomState, id: int) -> Vector2i:
	for enemy in state.enemies:
		if enemy.id == id:
			return enemy.pos
	return Vector2i(-1, -1)


## The plan without which kind of enemy it is: a hunter instead of a guard is no new idea.
static func plain(told: Array) -> Array[String]:
	var verbs: Array[String] = []
	for one: String in told:
		# Everything but the kind of enemy, which is the second word.
		var words := Array(one.split(" "))
		if words.size() > 1:
			words.remove_at(1)
		var verb := " ".join(words)
		# Luring two in a row is one thing you do.
		if verb != "lure" or verbs.is_empty() or verbs[-1] != "lure":
			verbs.append(verb)
	return verbs


## From the first ability on: the heart of a room. What comes before is only the way there.
static func heart(verbs: Array[String]) -> Array[String]:
	for i in verbs.size():
		if verbs[i] == "noise" or verbs[i].begins_with("shadow"):
			return verbs.slice(i)
	return verbs
