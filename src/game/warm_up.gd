class_name WarmUp
extends Node3D
## Draws one of every effect, too small to see, when the first room opens. A phone needs some
## 30 milliseconds to make the shader of an effect, which showed as a hitch at the first strike.
## The engine also throws a shader away with the last material that uses it, so it came back at
## every strike. That is why the materials are kept here for good.

const TIME := 0.4

static var _kept: Array[Material] = []


static func is_done() -> bool:
	return not _kept.is_empty()


func _ready() -> void:
	# What is shown already counts too.
	_keep(get_parent())
	scale = Vector3.ONE * 0.001
	var enemy := EnemyState.new()
	enemy.mode = EnemyState.Mode.CHASING
	var guard := PieceView.make_enemy(enemy)
	var ghost := PieceView.make_hero()
	var effects: Array[Node3D] = [AirArt.puff(), AirArt.smoke(), AirArt.grit(), AirArt.wisps(),
		AirArt.shadow(), AirArt.pebble(), AirArt.sound_wave(), AirArt.faint_question(), AirArt.flash(), AirArt.anger(),
		PieceView.make_hero(), guard, ghost]
	for effect in effects:
		add_child(effect)
	guard.set_mark(enemy, 0)
	# Every sign that can hang over an enemy: drawing a letter for the first time takes a moment too.
	guard._mark.text = "!?."
	ghost.set_faded(true)
	for part: Node3D in find_children("*", "Node3D", true, false):
		part.show()
		if part is CPUParticles3D:
			(part as CPUParticles3D).emitting = true
	_keep(self)
	create_tween().tween_callback(queue_free).set_delay(TIME)


static func _keep(node: Node3D) -> void:
	for part: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		var material := part.material_override
		if material == null and part is CPUParticles3D:
			material = (part as CPUParticles3D).mesh.surface_get_material(0)
		while material != null and not material in _kept:
			_kept.append(material)
			material = material.next_pass
