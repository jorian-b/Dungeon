class_name PieceView
extends Node3D
## The hero or an enemy. Its front points along +Z.

## How far from the camera someone on spikes can face.
const MOST_ASIDE := 1.1
const CROSS_COLOR := Color("fff0c8")
const STAR_COLOR := Color("ffd24a")
## How far the stars of a stun circle from the middle.
const STAR_RING := 0.26
## The camera looks down, so heads look up a little to show their faces.
const HEAD_TILT := -0.35
## How long a skeleton holds its skull to one side, and how much of that its bones rattle.
const COCK_TIME := 1.3
const RATTLE_TIME := 0.3

## How the hero looks in stealth: its own green, but cooler and see-through. Its shape
## changes too: it becomes a ghost that floats, with a hem that thins out into wisps.
const STEALTH_TINT := Color(0.7, 1.0, 0.95, 0.66)
## Its eyes narrow and glow in stealth.
const STEALTH_EYES := Color("7dffd2")
const STEALTH_SQUINT := Vector3(1.3, 0.55, 1)
## How high the ghost floats.
const FLOAT := 0.15
## Where the fist is when the dagger is drawn back, and when it is thrust out in front.
const DRAWN := Vector3(0.2, 0.5, -0.05)
const THRUST := Vector3(0.06, 0.5, 0.5)
## A stab is a lunge: a small step back while the dagger is drawn, then a dash with it out in front.
const LUNGE_BACK_TIME := 0.11
const LUNGE_DASH_TIME := 0.08
## How long after a stab starts the dagger is in. Whoever is struck reacts then, not before.
const STAB_LANDS := LUNGE_BACK_TIME + LUNGE_DASH_TIME
const REAR_TIME := 0.45
## A quarter turn of one that looks to all sides, and how long it looks that way.
const LOOK_TURN := 0.1
const LOOK_PAUSE := 0.05
## How long one belly bump of a squabble takes.
const BUMP_TIME := 0.42
## Where the anger mark of a squabble is, from the feet and in the room: on the side of the head.
## And how wide: a small detail.
const ANGER_AT := Vector3(0.13, 1.3, 0.1)
const ANGER_SIZE := 0.15
## The faint round shadow under everyone: how wide, and how dark in the middle.
const BLOB := 0.43
const BLOB_COLOR := Color(0.07, 0.05, 0.2, 0.34)
const STREAK_COLOR := Color(1, 1, 1, 0.95)
## The blade points straight ahead.
const STAB_TURN := Vector3(-PI / 2, 0, 0)

var faded := false

var _art: CharacterArt
var _meshes: Array[MeshInstance3D] = []
## How it carries itself as it goes: see `Gait`. Everything it is made of is inside this one.
var _carried := Node3D.new()
## Standing still moves this one. The tweens for turning, striking and falling move the body
## inside it, so the two never fight.
var _idle := Node3D.new()
var _body := Node3D.new()
var _head := Node3D.new()
var _dangle: Node3D
## Moves the parts that bend, or null.
var _flow: Flow
## Rocks a heavy piece, or null.
var _heft: Heft
## Sways, leaps or squashes, or null.
var _gait: Gait
var _shield: MeshInstance3D
var _weapon: MeshInstance3D
## The body, which a ghost swaps for another.
var _robe: MeshInstance3D
## The white streak a stab leaves in the air.
var _streak: MeshInstance3D
var _blob := MeshInstance3D.new()

static var _blob_mesh: ArrayMesh
static var _blob_material: StandardMaterial3D

var _floating := 0.0
## How far its eyes have gone from open to those of stealth, from 0 to 1.
var _sly := 0.0
## Wisps that drift from the hem of the hero in stealth. Made the first time they are needed.
var _wisps: CPUParticles3D
var _mode := EnemyState.Mode.CALM
var _armour: Array[MeshInstance3D] = []
## The bull lowers its head before it charges, and hangs it while it is stuck.
var _bow := 0.0
var _leaning := 0.0
## How hard the bell still swings.
var _swing := 0.0
var _out := false
var _time := randf() * 20.0
var _speed := randf_range(0.8, 1.2)
var _blink_in := randf_range(1.0, 5.0)
## Counts down to the next time a skeleton cocks its skull; below zero while it holds it there.
var _cock_in := randf_range(1.0, 6.0)
var _cock_side := 1.0
var _eyes := Node3D.new()
var _eye_meshes: Array[MeshInstance3D] = []
var _crosses := Node3D.new()
var _mark := Label3D.new()
## Stars that circle over the head of whoever is stunned: one for each move it still lasts.
var _stars := Node3D.new()
## Only made when the piece needs a tint of its own.
var _skin: StandardMaterial3D
## What shows `_skin` with its shape, see `MeshKit.see_through`.
var _shape: ShaderMaterial


static func make_hero() -> PieceView:
	return PieceView.new(CharacterArt.hero())


static func make_enemy(enemy: EnemyState) -> PieceView:
	var piece := PieceView.new(CharacterArt.enemy(enemy.kind))
	piece.show_hits(enemy.hits)
	return piece


## How far the room reaches from its middle to each side, for what flies off this one.
var room := Vector2.ZERO


## One piece of armour for every hit it can take before the last. A piece that it loses is
## `flung` off it, when it is hit: otherwise it is just gone.
func show_hits(hits: int, flung := false) -> void:
	for i in _armour.size():
		var stays := i < hits - 1
		if flung and _armour[i].visible and not stays and is_inside_tree():
			_fling(_armour[i])
		_armour[i].visible = stays


## A copy of a piece of armour flies off, bounces through the room and is gone.
func _fling(part: MeshInstance3D) -> void:
	# It turns round its own middle, not round the feet of the one that wore it.
	var box := part.mesh.get_aabb()
	var middle := box.get_center()
	var holder := LoosePiece.new()
	holder.name = "LooseArmour"
	get_parent().add_child(holder)
	holder.global_transform = part.global_transform.translated_local(middle)
	var loose := part.duplicate() as MeshInstance3D
	loose.position = -middle
	loose.show()
	holder.add_child(loose)
	# Away from the one that wore it, to the side it sat on, and up.
	var out := (holder.position - position) * Vector3(1, 0, 1)
	var way := (out.normalized() if out.length() > 0.01 else Vector3.BACK).rotated(Vector3.UP, randf_range(-0.9, 0.9))
	holder.velocity = way * randf_range(1.8, 2.8) + Vector3.UP * randf_range(2.6, 3.4)
	holder.spin = Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4), randf_range(-1.0, 1.0)).normalized() * randf_range(9.0, 14.0)
	holder.room = room
	holder.radius = minf(box.size.x, minf(box.size.y, box.size.z)) / 2.0 + 0.03


func face(direction: Vector2i) -> void:
	rotation = Vector3(0, atan2(direction.x, direction.y), 0)


## Turns the short way round with a little hop, instead of spinning like a turntable.
func turn(direction: Vector2i, tween: Tween = null, delay := 0.0) -> void:
	var angle := angle_difference(rotation.y, atan2(direction.x, direction.y))
	if absf(angle) < 0.01:
		return
	if tween == null:
		tween = create_tween().set_parallel()
	var time := 0.14 if absf(angle) < 2.0 else 0.2
	tween.tween_property(self, "rotation:y", rotation.y + angle, time).set_delay(delay) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _heft != null:
		# Too heavy to hop: it leans back onto the edge of its foot and drops flat again.
		tween.tween_callback(_heft.rock).set_delay(delay)
		return
	if _gait != null:
		tween.tween_callback(_gait.turned.bind(angle)).set_delay(delay)
		if _gait.kind == Gait.Kind.SWAY:
			# The coat is too long to hop in.
			return
	tween.tween_property(_body, "position:y", 0.09, time / 2).set_delay(delay).set_ease(Tween.EASE_OUT) \
		.set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_body, "position:y", 0.0, time / 2).set_delay(delay + time / 2) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## Looks to all sides, a quarter turn at a time, from the way `first` until it has gone all the way
## round, or until it faces the hero it spotted.
func look_round(first: Vector2i, enemy: EnemyState, tween: Tween, delay: float) -> void:
	var angle := rotation.y + angle_difference(rotation.y, atan2(first.x, first.y))
	for i in _quarters(first, enemy):
		angle -= PI / 2
		tween.tween_property(self, "rotation:y", angle, LOOK_TURN).set_delay(delay + i * (LOOK_TURN + LOOK_PAUSE)) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## How long that takes.
static func look_time(first: Vector2i, enemy: EnemyState) -> float:
	return _quarters(first, enemy) * (LOOK_TURN + LOOK_PAUSE)


static func _quarters(first: Vector2i, enemy: EnemyState) -> int:
	var quarters := posmod(Rules.LOOK_ORDER.find(enemy.facing) - Rules.LOOK_ORDER.find(first), 4)
	return 4 if quarters == 0 and enemy.mode != EnemyState.Mode.CHASING else quarters


func set_faded(value: bool, tween: Tween = null) -> void:
	if value == faded:
		return
	faded = value
	_tint(STEALTH_TINT if value else Color.WHITE, 0.15, tween)
	if _art.ghost != null:
		_robe.mesh = _art.ghost if value else _art.body
	if _wisps == null:
		_wisps = AirArt.wisps()
		add_child(_wisps)
	_wisps.emitting = value


## The dark takes the hero in, from the outline to the eyes.
func swallow(tween: Tween, delay: float, time: float) -> void:
	_tint(Color.BLACK, time * 0.7, tween, delay)
	tween.tween_callback(_blob.hide).set_delay(delay)
	# Once it is all black its parts can show through each other unseen. Its shape must go by
	# then: that keeps the dark of the doorway from being drawn where it stands, which showed
	# the lit stone behind it as a grey figure while it faded.
	tween.tween_callback(_show_shape.bind(false)).set_delay(delay + time * 0.7)
	_tint(Color(0, 0, 0, 0), time * 0.3, tween, delay + time * 0.7)
	for eye: MeshInstance3D in _eyes.get_children():
		tween.tween_property(eye.material_override, "albedo_color", Color.BLACK, time * 0.7).set_delay(delay)


## Squashes for a moment, as its feet touch the floor.
func land(tween: Tween, delay: float) -> void:
	var squash := Vector3(1.02, 0.96, 1.02) if _heft != null or _gait != null else Vector3(1.1, 0.86, 1.1)
	tween.tween_property(_body, "scale", squash, 0.04).set_delay(delay)
	tween.tween_property(_body, "scale", Vector3.ONE, 0.1).set_delay(delay + 0.04)


func _process(delta: float) -> void:
	idle(delta)


## One frame of standing still: breathing, blinking and whatever hangs loose. It never turns the
## body, because where a piece faces is part of the puzzle.
func idle(delta: float) -> void:
	if _out:
		return
	_time += delta * _speed
	var sway := _art.sway
	# A ghost floats, and bobs more slowly.
	_floating = move_toward(_floating, FLOAT if faded else 0.0, delta * 0.6)
	_idle.position.y = 0.015 * sway * (0.5 + 0.5 * sin(_time * 2.3)) + _floating * (0.75 + 0.25 * sin(_time * 1.4))
	_idle.rotation.z = 0.03 * sway * sin(_time * 1.3)
	var lean := 0.18 if _mode == EnemyState.Mode.CHASING else 0.0
	_idle.rotation.x = move_toward(_idle.rotation.x, lean + 0.02 * sway * sin(_time * 1.7), delta * 1.5)
	# A hunter that lost you looks left and right. Its body stays as it was.
	var look := 0.6 * sin(_time * 1.9) if _mode == EnemyState.Mode.LOST else 0.0
	_head.rotation.y = move_toward(_head.rotation.y, look, delta * 3.0)
	_leaning = move_toward(_leaning, _bow, delta * 5.0)
	_stars.rotation.y -= delta * 3.5
	for star: Node3D in _stars.get_children():
		star.rotation.y += delta * 6.0
	_head.rotation.x = HEAD_TILT + _leaning + 0.03 * sway * sin(_time * 2.3 - 0.8)
	if _art.rattles:
		_cock_in -= delta
		if _cock_in < -COCK_TIME:
			_cock_in = randf_range(3.0, 8.0)
			_cock_side = -1.0 if randf() < 0.5 else 1.0
		# The skull tips to one side, never round: where it looks stays plain to see.
		var cocked := 0.24 * _cock_side if _cock_in < 0.0 else 0.0
		_head.rotation.z = move_toward(_head.rotation.z, cocked, delta * 2.2)
		# Its bones rattle as it does.
		var rattling := _cock_in < 0.0 and _cock_in > -RATTLE_TIME
		_idle.position.x = 0.008 * sin(_time * 55.0) if rattling else 0.0
		_head.position.y = _art.neck + (0.008 * absf(sin(_time * 40.0)) if rattling else 0.0)
	if _flow != null:
		_head.position.y = _art.neck + 0.008 * sin(_time * 2.3 - 0.9)
		_flow.advance(delta, _time, (global_transform if is_inside_tree() else transform) * _idle.transform * _body.transform, _floating / FLOAT)
	elif _dangle != null:
		_dangle.rotation = Vector3(_art.dangle_lean + 0.22 * sin(_time * 2.1), 0, 0.14 * sin(_time * 1.6 + 1.0)) * sway
		_swing = move_toward(_swing, 0.0, delta * 0.9)
		# The bell swings out behind him, and hardly to the front: his head is there.
		_dangle.rotation.x += _swing * (0.35 + 0.5 * sin(_time * 16.0))
	if _heft != null:
		var rattle := _idle.position.x
		_idle.transform = _heft.advance(delta, global_transform if is_inside_tree() else transform)
		_idle.position.x += rattle
		if _shield != null:
			_shield.position = _art.shield_at - Vector3(0, _heft.jolt, 0)
			_shield.rotation.x = _art.shield_turn.x + _heft.jolt * 3.0
		if _dangle != null:
			_dangle.position = _art.dangle_at - Vector3(0, _heft.jolt * 0.6, 0)
			_dangle.rotation.x += _heft.jolt * 5.0
	if _gait != null:
		_carried.transform = _gait.advance(delta, global_transform if is_inside_tree() else transform)
	if _art.blinks:
		_blink_in -= delta
		if _blink_in < -0.1:
			_blink_in = randf_range(2.0, 6.0)
		# Only while it changes: the eyes are also darkened by `swallow`, which this must not undo.
		var sly := move_toward(_sly, 1.0 if faded else 0.0, delta * 6.0)
		if sly != _sly:
			_sly = sly
			for eye in _eye_meshes:
				eye.material_override.albedo_color = _art.eye_color.lerp(STEALTH_EYES, _sly)
		_squint(0.1 if _blink_in < 0.0 else 1.0)
	else:
		var bright := 0.5 + 0.5 * sin(_time * 3.1)
		for eye in _eye_meshes:
			eye.material_override.albedo_color = _art.eye_color.lightened(0.4 * bright)
		_squint(1.0 + 0.12 * bright)


func _squint(open: float) -> void:
	for eye in _eye_meshes:
		eye.scale = _art.eye_size * Vector3(1, open, 1) * Vector3.ONE.lerp(STEALTH_SQUINT, _sly)


## The other way round: comes out of the dark, into its usual colours.
func emerge(tween: Tween, time: float) -> void:
	_tint(Color.BLACK, 0.0, null)
	_tint(_usual_tint(), time, tween)
	_blob.show()


## Its usual colours at once, for when coming out of the dark is cut short.
func stop_emerging() -> void:
	if _skin != null:
		_tint(_usual_tint(), 0.0, null)


## Swings the bell of the Bell Ringer.
func ring() -> void:
	_swing = 1.0


func _usual_tint() -> Color:
	return STEALTH_TINT if faded else Color.WHITE


## `distracted` is how many turns the distraction still lasts. The marks count it down.
func set_mark(enemy: EnemyState, distracted: int) -> void:
	_mode = enemy.mode
	_mark.text = {
		EnemyState.Mode.CALM: ["", "...", "!", "!!!"][mini(distracted, 3)],
		EnemyState.Mode.CHASING: "!", EnemyState.Mode.LOST: "?", EnemyState.Mode.CALLED: "?",
	}[enemy.mode]
	if enemy.kind == EnemyState.Kind.BULL:
		_bow = 0.75 if enemy.mode == EnemyState.Mode.CHASING else (0.45 if enemy.stuck > 0 else 0.0)
		# Stuck is stunned, not alarmed: stars, not the marks of a distraction.
		_show_stars(enemy.stuck)
	# A chase has the same mark as a fading distraction, so it gets the colour of danger.
	_mark.modulate = Color("ff5a4a") if enemy.mode == EnemyState.Mode.CHASING else Color("ffd24a")


## Shows this many stars, spread evenly round the ring.
func _show_stars(count: int) -> void:
	for i in _stars.get_child_count():
		var star: Node3D = _stars.get_child(i)
		star.visible = i < count
		if star.visible:
			star.position = Vector3(STAR_RING, 0, 0).rotated(Vector3.UP, TAU * i / count)


## How many stars circle over its head.
func stars() -> int:
	return _stars.get_children().filter(func(star: Node3D) -> bool: return star.visible).size()


## Crosses for eyes, turned to the camera and leaning back.
func knock_out() -> void:
	_show_crosses()
	rotation = Vector3.ZERO
	_body.rotation.x = -0.5


## Pulls back, then strikes forward. Returns the time until it hits.
func strike(delay: float) -> float:
	var tween := create_tween().set_parallel()
	var steps := [[-0.12, -0.25, 0.1], [0.36, 0.4, 0.06], [0.36, 0.4, 0.06], [0.0, 0.0, 0.2]]
	var at := delay
	for step: Array in steps:
		tween.tween_property(_body, "position:z", step[0], step[2]).set_delay(at)
		tween.tween_property(_body, "rotation:x", step[1], step[2]).set_delay(at)
		if _heft != null:
			# Over the edge of its foot, which stays on the floor.
			tween.tween_property(_body, "position:y", _heft.lifted(step[1]), step[2]).set_delay(at)
		at += step[2]
	return delay + 0.15


## Shows off: rises up with its head back, and comes down hard after REAR_TIME.
func rear() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(_body, "rotation:x", -0.32, REAR_TIME * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_body, "rotation:x", 0.0, REAR_TIME * 0.3).set_delay(REAR_TIME * 0.7)
	_hop(tween, 0.0, 0.3, 0.0, REAR_TIME)


## Throws something: whips round that way with a quick lean, and straightens up again.
func toss(direction: Vector2i) -> void:
	var tween := create_tween()
	var angle := angle_difference(rotation.y, atan2(direction.x, direction.y))
	tween.tween_property(self, "rotation:y", rotation.y + angle, 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(_body, "position", Vector3(0, 0.05, 0.14), 0.09).set_ease(Tween.EASE_OUT)
	tween.tween_property(_body, "position", Vector3.ZERO, 0.16).set_ease(Tween.EASE_IN_OUT)


## Draws the dagger back, then thrusts it out in front, point first, leaving a white streak.
## The body leans into it. Whoever moves this piece steps it back and dashes it in meanwhile.
func stab(delay: float) -> void:
	if _weapon == null:
		return
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(_weapon, "position", DRAWN, LUNGE_BACK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_weapon, "rotation", STAB_TURN, LUNGE_BACK_TIME * 0.6)
	tween.parallel().tween_property(_body, "rotation:x", -0.18, LUNGE_BACK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_show_streak)
	tween.tween_property(_weapon, "position", THRUST, LUNGE_DASH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(_body, "rotation:x", 0.3, LUNGE_DASH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Held for a moment, so you see where it went in.
	tween.tween_interval(0.22)
	tween.tween_property(_weapon, "position", _art.weapon_at, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(_weapon, "rotation", _art.weapon_turn, 0.25)
	tween.parallel().tween_property(_body, "rotation:x", 0.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## The streak flashes up along the thrust and fades as it thins.
func _show_streak() -> void:
	_streak.show()
	_streak.scale = Vector3.ONE
	_streak.material_override.albedo_color = STREAK_COLOR
	var tween := create_tween().set_parallel()
	tween.tween_property(_streak, "scale", Vector3(0.2, 1.0, 0.2), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_streak.material_override, "albedo_color", Color(1, 1, 1, 0), 0.16).set_delay(0.08)
	tween.chain().tween_callback(_streak.hide)


## Struck: thrown back while spinning, and lands facing the camera.
func fly_back(away: Vector3, delay: float) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_callback(_show_crosses).set_delay(delay)
	tween.tween_property(self, "position", position + away, 0.3).set_delay(delay) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation:y", TAU * signf(away.x + away.z), 0.3).set_delay(delay)
	tween.tween_property(_body, "rotation:x", -0.4, 0.3).set_delay(delay)
	_hop(tween, delay, 0.4, 0.0, 0.3)


## Squabbles with whoever is in its way: `bumps` times it ducks, jumps at the other belly first
## and bounces back off it. Both do it at the same moment, so their bellies meet in the middle.
func quibble(delay: float, bumps := 2) -> void:
	_fume(delay, bumps * BUMP_TIME)
	var tween := create_tween()
	tween.tween_interval(delay)
	for i in bumps:
		# Ducks and draws back.
		_bump(tween, BUMP_TIME * 0.28, Vector3(0, 0, -0.09), 0.14, Vector3(1.1, 0.86, 1.1), Tween.EASE_OUT)
		# Jumps, leaning back so the belly leads.
		_bump(tween, BUMP_TIME * 0.18, Vector3(0, 0.12, 0.27), -0.2, Vector3(0.94, 1.1, 0.94), Tween.EASE_IN)
		# Bellies meet: flattened against each other.
		_bump(tween, BUMP_TIME * 0.16, Vector3(0, 0.1, 0.27), -0.16, Vector3(1.2, 1.04, 0.72), Tween.EASE_OUT)
		# Bounces back and lands.
		_bump(tween, BUMP_TIME * 0.22, Vector3(0, 0, -0.13), 0.1, Vector3(1.08, 0.9, 1.08), Tween.EASE_OUT)
		_bump(tween, BUMP_TIME * 0.16, Vector3.ZERO, 0.0, Vector3.ONE, Tween.EASE_IN_OUT)


## One pose of the body on the way through a belly bump: where it is, how far it leans forward
## and how it is squashed.
func _bump(tween: Tween, time: float, at: Vector3, lean: float, squash: Vector3, ease: Tween.EaseType) -> void:
	tween.tween_property(_body, "position", at, time).set_trans(Tween.TRANS_QUAD).set_ease(ease)
	tween.parallel().tween_property(_body, "rotation:x", lean, time).set_trans(Tween.TRANS_QUAD).set_ease(ease)
	tween.parallel().tween_property(_body, "scale", squash, time).set_trans(Tween.TRANS_QUAD).set_ease(ease)


## A small anger mark pops up on its head, throbs for `time` seconds and is gone.
func _fume(delay: float, time: float) -> void:
	var mark := AirArt.anger()
	mark.hide()
	add_child(mark)
	var tween := mark.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		# It lies flat: stood up and turned to the camera, whichever way the piece faces.
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			mark.global_basis = camera.global_basis * Basis(Vector3.RIGHT, PI / 2)
		# On the same side of the head on the screen, whichever way the piece faces.
		mark.global_position = global_position + ANGER_AT
		mark.scale = Vector3.ONE * 0.01
		mark.show())
	tween.tween_property(mark, "scale", Vector3.ONE * ANGER_SIZE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var throbs := maxi(1, roundi((time - 0.2) / 0.16))
	for i in throbs:
		tween.tween_property(mark, "scale", Vector3.ONE * ANGER_SIZE * 0.78, 0.08)
		tween.tween_property(mark, "scale", Vector3.ONE * ANGER_SIZE, 0.08)
	tween.tween_property(mark, "scale", Vector3.ONE * 0.01, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(mark.queue_free)


## Speared from below: jolts up, then sinks and stays stuck. It ends up facing `way`, but always far enough to the
## camera to see the crosses.
func impale(delay: float, way := Vector2.DOWN) -> void:
	var facing := clampf(atan2(way.x, way.y), -MOST_ASIDE, MOST_ASIDE)
	var tween := create_tween().set_parallel()
	tween.tween_callback(_show_crosses).set_delay(delay)
	tween.tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, facing), 0.08).set_delay(delay)
	tween.tween_property(_body, "rotation:x", -0.4, 0.1).set_delay(delay)
	_hop(tween, delay, 0.6, 0.16, 0.24)
	for i in 5:
		var lean := 0.0 if i == 4 else 0.16 * (1 - i % 2 * 2) * (1.0 - i * 0.2)
		tween.tween_property(_body, "rotation:z", lean, 0.05).set_delay(delay + 0.1 + i * 0.05)


## Up and down again, ending with a squash.
func _hop(tween: Tween, delay: float, high: float, end: float, time: float) -> void:
	tween.tween_property(_body, "position:y", high, time * 0.4).set_delay(delay) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_body, "position:y", end, time * 0.6).set_delay(delay + time * 0.4) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_body, "scale", Vector3(1.15, 0.78, 1.15), 0.05).set_delay(delay + time)
	tween.tween_property(_body, "scale", Vector3.ONE, 0.14).set_delay(delay + time + 0.05)


func _show_crosses() -> void:
	_out = true
	set_process(false)
	_idle.transform = Transform3D.IDENTITY
	_carried.transform = Transform3D.IDENTITY
	_head.rotation = Vector3(HEAD_TILT, 0, 0)
	_head.position.y = _art.neck
	_eyes.hide()
	_crosses.show()
	_mark.text = ""
	_show_stars(0)
	if _flow != null:
		_flow.settle()


## With its shape, the parts of a see-through piece hide each other. Without, it is only colour.
func _show_shape(value: bool) -> void:
	for mesh in _meshes:
		mesh.material_override = _shape if value else _skin


## Without a tween, the tint changes at once.
func _tint(color: Color, time: float, tween: Tween, delay := 0.0) -> void:
	if _skin == null:
		_skin = MeshKit.ghost_material()
		_shape = MeshKit.see_through(_skin)
	_show_shape(true)
	if tween == null:
		_skin.albedo_color = color
	else:
		tween.tween_property(_skin, "albedo_color", color, time).set_delay(delay)


func _init(art: CharacterArt) -> void:
	_art = art
	_add_blob()
	add_child(_carried)
	_carried.add_child(_idle)
	_idle.add_child(_body)
	_add_mesh(_body, art.body)
	_robe = _meshes.back()
	for part in art.armour:
		_add_mesh(_body, part)
		_armour.append(_meshes.back())
	if art.dangle != null:
		_add_mesh(_head if art.dangle_on_head else _body, art.dangle)
		# One that bends goes where its bones go.
		_dangle = _meshes.back().get_parent() if art.rigs.has(art.dangle) else _meshes.back()
		_dangle.position = art.dangle_at
		if art.armour_on_dangle:
			for part in _armour:
				part.get_parent().remove_child(part)
				_dangle.add_child(part)
		if art.glow.a > 0.0:
			var light := OmniLight3D.new()
			light.light_color = art.glow
			light.light_energy = 0.6
			light.omni_range = 1.6
			light.position = art.glow_at
			light.add_to_group(StoneLight.GROUP)
			_dangle.add_child(light)
	if art.weight > 0.0:
		_heft = Heft.new(art.weight)
	if art.gait != Gait.Kind.NONE:
		_gait = Gait.new(art.gait)
	if art.shield != null:
		_add_mesh(_body, art.shield)
		_shield = _meshes.back()
		_shield.position = art.shield_at
		_shield.rotation = art.shield_turn
	if art.weapon != null:
		_add_mesh(_body, art.weapon)
		_weapon = _meshes.back()
		_weapon.position = art.weapon_at
		_weapon.rotation = art.weapon_turn
		# A thin spike of white along the thrust, with its point at the tip of the blade.
		var streak := CylinderMesh.new()
		streak.top_radius = 0.06
		streak.bottom_radius = 0.0
		streak.height = 0.9
		streak.radial_segments = 6
		streak.rings = 1
		# It goes in where the enemy stands, so it is drawn over that enemy and not hidden in it.
		# Its middle is at the fist, so its point is a blade's length ahead.
		_streak = _add_flat(_body, streak, STREAK_COLOR, THRUST)
		# It is no part of the body, so it doesn't stay in front of sounds.
		_streak.material_override = MeshKit.drawn_over_everything(MeshKit.flat_material(STREAK_COLOR))
		_streak.rotation = STAB_TURN
		_streak.hide()
	var head := _head
	head.position.y = art.neck
	head.rotation.x = HEAD_TILT
	_body.add_child(head)
	_add_mesh(head, art.head)
	if not art.rigs.is_empty():
		_flow = Flow.new(_robe.get_parent(), _meshes.back().get_parent(), _dangle)
	head.add_child(_eyes)
	head.add_child(_crosses)
	_crosses.hide()
	for side in [-1, 1]:
		var at := Vector3(side * art.eye.x, art.eye.y, art.eye.z)
		var eye := SphereMesh.new()
		eye.radius = 1.0
		eye.height = 2.0
		# An eye is only some 15 pixels wide. The usual 64 by 32 made two eyes heavier than the body.
		eye.radial_segments = 16
		eye.rings = 8
		_eye_meshes.append(_add_flat(_eyes, eye, art.eye_color, at))
		_eye_meshes.back().scale = art.eye_size
		for tilt in [-1, 1]:
			var bar := BoxMesh.new()
			bar.size = Vector3(0.13, 0.035, 0.03)
			_add_flat(_crosses, bar, CROSS_COLOR, at + Vector3(0, 0, 0.02)).rotation.z = tilt * PI / 4
	var ring := Node3D.new()
	ring.position.y = 1.48
	# Tipped towards the camera, so it reads as a ring and not as a line.
	ring.rotation.x = 0.25
	add_child(ring)
	ring.add_child(_stars)
	var points := PackedVector2Array()
	for i in 10:
		points.append(Vector2.from_angle(TAU * i / 10) * (0.085 if i % 2 == 0 else 0.038))
	var kit := MeshKit.new()
	kit.prism(points, 0.012, -0.012, STAR_COLOR)
	var star := kit.build()
	for i in 3:
		_add_flat(_stars, star, STAR_COLOR, Vector3.ZERO).hide()
	_mark.position.y = 1.72
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	# Over everything, also a see-through hero standing right behind it, which is drawn late.
	_mark.outline_render_priority = MeshKit.DRAWN_LAST + 1
	_mark.render_priority = MeshKit.DRAWN_LAST + 2
	_mark.font_size = 160
	_mark.outline_size = 48
	_mark.outline_modulate = Color("2a1c14")
	_mark.pixel_size = 0.004
	_mark.modulate = Color("ffd24a")
	add_child(_mark)


## A round shadow right under it that fades out to its edge. Not one that falls to a side: the user found that it took
## more than it gave. It stays on the floor while the rest hops, and only shows close to it.
func _add_blob() -> void:
	const SIDES := 20
	if _blob_mesh == null:
		var points := PackedVector3Array([Vector3.ZERO])
		var colors := PackedColorArray([BLOB_COLOR])
		var order := PackedInt32Array()
		for ring: Array in [[0.62, 0.85], [0.82, 0.35], [1.0, 0.0]]:
			for i in SIDES:
				points.append(Vector3(0, 0, BLOB * ring[0]).rotated(Vector3.UP, TAU * i / SIDES))
				colors.append(Color(BLOB_COLOR, BLOB_COLOR.a * ring[1]))
		for i in SIDES:
			var next := (i + 1) % SIDES
			order.append_array([0, 1 + next, 1 + i])
			for ring in 2:
				var a := 1 + ring * SIDES
				order.append_array([a + i, a + next, a + SIDES + i, a + next, a + SIDES + next, a + SIDES + i])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = order
		_blob_mesh = ArrayMesh.new()
		_blob_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_blob_material = MeshKit.flat_material(Color(1, 1, 1, 0.999))
		_blob_material.vertex_color_use_as_albedo = true
		_blob_material.vertex_color_is_srgb = true
		_blob_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_blob.name = "Blob"
	_blob.mesh = _blob_mesh
	_blob.material_override = _blob_material
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blob.position.y = 0.012
	add_child(_blob)


func _add_mesh(parent: Node3D, mesh: ArrayMesh) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = MeshKit.piece_material()
	if _art.rigs.has(mesh):
		var rig := _art.rigs[mesh]
		var skeleton := rig.make_skeleton()
		parent.add_child(skeleton)
		parent = skeleton
		instance.skin = rig.skin
		instance.skeleton = ^".."
	parent.add_child(instance)
	_meshes.append(instance)


func _add_flat(parent: Node3D, mesh: Mesh, color: Color, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = MeshKit.stay_in_front(MeshKit.flat_material(color))
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = at
	parent.add_child(instance)
	return instance
