class_name RoomView
extends Node3D
## Shows a RoomState and animates the change to the next one. Knows no rules.

const STEP_TIME := 0.12
## How long the lava takes that a slab pushes out, to run over its tile.
const FLOOD_TIME := 0.45
## How long the lava in a vent takes to come to the boil, to burst out and to cool.
const SWELL_TIME := 0.5
const BURST_TIME := 0.25
const COOL_TIME := 0.6
## How long after a move begins a blow on a boss lands.
const HIT_TIME := STEP_TIME * 2.2
## A thrown pebble: how long it flies, how high, and the colour of its clatter.
const PEBBLE_TIME := 0.22
const PEBBLE_ARC := 0.7
const PEBBLE_SOUND := Color("fff5de")
const LEAVE_TIME := 0.55
## How long an enemy takes to strike and stand up straight again.
const STRIKE_TIME := 0.42
## How long a gate that only stabs stays up before it sinks back.
const GATE_STAB := 0.4
## From the middle of the star of a stab to a tip, in tiles.
const FLASH_SIZE := 0.5
## How far the hero steps back before it lunges, in tiles.
const LUNGE_STEP := 0.28
## How much faster the rest of a move plays when the next one is already waiting.
const HURRY := 2.5
const ENTER_TIME := 0.5
## Showing a boss: how far the camera goes in, and how long it takes to get there, stays and
## comes back.
const INTRO_ZOOM := 0.58
const INTRO_IN := 0.55
## Then the wait before the boss drops, the drop itself and from how high, and the time it has
## to show off.
const INTRO_DREAD := 0.9
const INTRO_DROP := 0.2
const INTRO_HEIGHT := 7.0
const INTRO_HOLD := 1.25
const INTRO_OUT := 0.5
const INTRO_GROUP := "boss_intro"
## How long after arriving a piece squashes.
const LAND_DELAY := 0.08
## How big the frame round a shadow step's target is, against its tile: at rest, and hovered.
const FRAME_REST := 1.0
const FRAME_HOVERED := 1.14
## How strongly the square you would land on shows until its target is hovered.
const LANDING_REST := 0.45
## While a noise is aimed: how clearly the tile shows where each way lands, before the finger points there.
const THROW_REST := 0.5
## How far apart the dots of the throw are, in tiles, and how wide the rings where it lands grow.
const THROW_DOTS := 0.28
## How clear those dots are.
const THROW_DOTS_CLEAR := 0.55
const THROW_WIDE := 1.5
## Rings a second, and how many there are at once.
const THROW_PACE := 0.35
const THROW_WAVES := 2
## How clear a ring is when it starts.
const THROW_CLEAR := 0.5
## How high over an enemy it says that it would come: about where its marks are, clear of its helmet.
const FORESEEN_HIGH := 1.86
const SPIKE_HEIGHTS := {
	RoomState.Spikes.FLAT: -0.42, RoomState.Spikes.TIPS: -0.2, RoomState.Spikes.UP: 0.06,
}
## How far a plate stands out of the floor until someone steps on it.
const PLATE_UP := 0.14
## Pressed, it lies just above the dark slot under it.
const PLATE_DOWN := 0.012
## Where a gate is when it is open: under the floor.
const GATE_DOWN := -0.05 - DungeonArt.GATE_TOP
## How brightly the lava of a tile shines on the floor around it: under whole crust, cracked crust, and none.
const SHINE: Array[float] = [0.05, 0.2, 0.4]
const PRESSED_COLOR := Color(0.74, 0.74, 0.8)
## How much more of the screen the room takes at the back than at the front, in tiles.
const BACK_WALL := 0.7
const MARKER := preload("res://src/art/marker.gdshader")
const SKULL := preload("res://src/art/icons/boss.svg")

enum Mark {CAUGHT, WARNING, SEEN, LANDING, TARGET, SOUND}

static var _mark_materials: Dictionary[Mark, ShaderMaterial] = {}

var busy := false
## The showing of a boss is over, or was cut short.
signal introduced
## The boss that is being shown has landed and does what it is known for.
signal boss_shown
## Which way the hero looks, or will once it has finished moving.
var hero_facing := Vector2i.DOWN

var _hero: PieceView
var _enemies: Dictionary[int, PieceView] = {}
var _spikes: Array[Node3D] = []
## The plates and gates, by tile. They go up and down.
var _lids: Dictionary[Vector2i, Node3D] = {}
var _plates: Dictionary = {}
## The crust on the lava, by tile, the light of the lava under it, and which tiles are shown cracked or molten.
var _crust: Dictionary[Vector2i, MeshInstance3D] = {}
var _shine: Dictionary[Vector2i, ShaderMaterial] = {}
var _cracked: Dictionary = {}
var _molten: Dictionary = {}
## The gates that are shown broken.
var _broken: Dictionary = {}
## What stands between two tiles, by edge. The gates among them sink away when they open.
var _fences: Dictionary[Vector3i, Node3D] = {}
var _fence_gates: Array[Node3D] = []
## While you build a room, the gates between tiles stand up whatever the room says, so you see
## where they are.
var gates_shown := false
## The builder gives the room it draws a look of its own, that no wall you add changes. Its
## scenery is then kept in pieces, so a change only makes anew what changed.
var look: Variant = null
var _dungeon_pieces := {}
## What is cut into the stone of the room, as in Tutorial.ENGRAVINGS. Set it before showing the room.
var engravings: Array = []
## How close the lava is, as in Floors.heat. Set it before showing the room.
var heat := 0.0
## Where the hero starts in the room that is shown, for whoever moves that tile about: the way
## in is built there. Leave it alone in a game, where the hero walks on and the way in stays.
var start: Variant = null
var _watched: Node3D
var _markers: Dictionary[Vector3i, MeshInstance3D] = {}
var _landings: Node3D
## What a shadow step can reach: for each enemy id, the frame round it and where you would land.
var _targets: Dictionary[int, Dictionary] = {}
var _hovered := -1
## Where a noise can land: for each direction what lies there while you choose, what shows when the finger points
## that way, the rings in that, and the marks over the enemies that would come.
var _throws: Dictionary[Vector2i, Dictionary] = {}
var _time := 0.0
var _pieces := Node3D.new()
## Whether this room's way out goes down a floor. Set it before showing the room.
var stairs_down := false
## Whether the hero came into this room from another floor, down stairs. Set it before showing the room.
var stairs_in := false
## The part of the screen the room has to fit in, for a screen that covers more than the game
## does: where it starts and ends, from 0 at the top to 1 at the bottom. Zero is the whole screen,
## with the room where the game has it.
var band := Vector2.ZERO
var _dungeon: Node3D
var _dungeon_plan: Array
## The dungeon of the room after this one, being built.
var _coming: DungeonArt
var _coming_plan: Array
var _size: Vector2i
var _shadow_steps: int
var _tween: Tween
var _rewinding := false
## The hero's walk down the entrance stairs. Only for show: a move cuts it short.
var _entry: Tween
var _intro: Tween
## The boss that is being shown, which is out of the room until it drops.
var _intro_piece: PieceView
var _entry_end: Vector3

var _camera_home: Vector3

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	_camera_home = _camera.position
	add_child(_pieces)
	get_viewport().size_changed.connect(_fit_camera)


## Shows a state at once, without animation.
func show_room(state: RoomState, facing := Vector2i.DOWN) -> void:
	if _tween != null:
		_tween.kill()
	if _entry != null:
		_entry.kill()
	_stop_intro()
	busy = false
	_rewinding = false
	hero_facing = facing
	_camera.h_offset = 0.0
	_size = state.size
	_shadow_steps = state.shadow_steps
	for child in _pieces.get_children():
		child.free()
	_enemies.clear()
	_markers.clear()
	_targets.clear()
	_hovered = -1
	_spikes.clear()
	_lids.clear()
	_fences.clear()
	_fence_gates.clear()
	_crust.clear()
	_shine.clear()
	_cracked = state.cracked
	_molten = state.molten
	_plates = state.plates
	_broken = state.broken
	_build_dungeon(state)
	_build_fences(state)
	_watched = Node3D.new()
	_pieces.add_child(_watched)
	_landings = Node3D.new()
	_pieces.add_child(_landings)
	_hero = PieceView.make_hero()
	_hero.position = to_world(state.hero)
	_hero.face(facing)
	_pieces.add_child(_hero)
	for enemy in state.enemies:
		var piece := PieceView.make_enemy(enemy)
		piece.position = to_world(enemy.pos)
		piece.face(enemy.facing)
		piece.set_mark(enemy, state.distracted)
		_pieces.add_child(piece)
		_enemies[enemy.id] = piece
	_show_watched(state, false)
	_hero.set_faded(_is_hidden(state))
	if state.status == RoomState.Status.DEAD:
		_hero.knock_out()
	_tell_critters(state)
	_fit_camera()
	if not WarmUp.is_done():
		add_child(WarmUp.new())


## The hero moves first, then the enemies and spikes, the same order as the rules.
## `thrown` is the way a pebble was thrown this turn, if one was.
func animate_to(state: RoomState, thrown := Vector2i.ZERO) -> void:
	_finish_rewind()
	busy = true
	_stop_entering()
	_stop_intro()
	_tween = create_tween().set_parallel()
	_wear_crust(state)
	_show_watched(state, true)
	_tell_critters(state)
	var target := to_world(state.hero)
	if state.status == RoomState.Status.WON and stairs_down:
		# The first step down is already a little lower than the floor. Where the stairs turn,
		# the hero comes in from the side and is on the middle one of the turning steps.
		target += Vector3(0, -0.05, 0.12) if DungeonArt.exit_turn(state) == 0 else Vector3(0, -0.22, 0.05)
	if thrown != Vector2i.ZERO:
		_throw(state, thrown)
	if state.shadow_steps < _shadow_steps:
		_vanish_and_appear(target)
		for enemy in state.enemies:
			if enemy.pos - enemy.facing == state.hero:
				hero_facing = enemy.facing
		_tween.tween_callback(_hero.face.bind(hero_facing)).set_delay(STEP_TIME)
	elif not target.is_equal_approx(_hero.position):
		var step := target - _hero.position
		hero_facing = Vector2i(roundi(step.x), roundi(step.z)).sign()
		_hero.turn(hero_facing, _tween)
		var arrives := STEP_TIME
		# `beaten` only holds this turn's enemies: one on the hero's tile was stabbed.
		if state.beaten.values().has(state.hero):
			# A small step back, then a dash onto the enemy.
			arrives = PieceView.STAB_LANDS
			var back := _hero.position - step.normalized() * LUNGE_STEP
			_tween.tween_property(_hero, "position", back, PieceView.LUNGE_BACK_TIME) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_tween.tween_property(_hero, "position", target, PieceView.LUNGE_DASH_TIME) \
				.set_delay(PieceView.LUNGE_BACK_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		else:
			_tween.tween_property(_hero, "position", target, STEP_TIME)
		if state.status == RoomState.Status.PLAYING:
			_touch_down(_hero, arrives)
	var middle := (_hero.position + target) / 2.0
	var left := {}
	for enemy in state.enemies:
		left[enemy.id] = true
		if not _enemies.has(enemy.id):
			_come_in(enemy)
		var piece := _enemies[enemy.id]
		if state.hurt.has(enemy.id):
			_hurt(state, enemy, piece)
			continue
		if enemy.kind == EnemyState.Kind.BULL and enemy.stuck == Rules.STUCK:
			_shake(STEP_TIME * 2, 0.7)
		if enemy.kind == EnemyState.Kind.RINGER and enemy.mode == EnemyState.Mode.CHASING:
			_ring(piece, STEP_TIME)
		if not piece.position.is_equal_approx(to_world(enemy.pos)):
			_touch_down(piece, STEP_TIME * 2)
		_tween.tween_property(piece, "position", to_world(enemy.pos), STEP_TIME).set_delay(STEP_TIME)
		var done := STEP_TIME * 2
		if state.looked.has(enemy.id):
			# It walks up first, and what it sees changes its mark only once it has seen it.
			var first: Vector2i = state.looked[enemy.id]
			piece.turn(first, _tween, STEP_TIME)
			piece.look_round(first, enemy, _tween, done)
			done += PieceView.look_time(first, enemy)
		else:
			piece.turn(enemy.facing, _tween, STEP_TIME)
		_tween.tween_callback(piece.set_mark.bind(enemy, state.distracted)).set_delay(done)
	# Two that are in each other's way squabble about it, once they have turned to each other.
	for pair: Array in Rules.blocking_each_other(state):
		for enemy: EnemyState in pair:
			_enemies[enemy.id].quibble(STEP_TIME * 2)
	# It may fall on spikes in the same turn that it strikes, so it is not always in the new state.
	var striker: PieceView = _enemies.get(state.caught_by)
	for id: int in _enemies.keys():
		if not left.has(id):
			if id == state.caught_by:
				_enemies[id].turn(state.hero - state.beaten[id], _tween, STEP_TIME)
			# A dash also beats an enemy halfway.
			var stabbed: bool = (state.beaten[id] == state.hero
				or to_world(state.beaten[id]).is_equal_approx(Vector3(middle.x, 0, middle.z)))
			_beat_enemy(_enemies[id], state.beaten[id], stabbed, STRIKE_TIME if id == state.caught_by else 0.0)
			_enemies.erase(id)
	for spike in _spikes:
		var height: float = SPIKE_HEIGHTS[state.spike_phase()]
		if DungeonArt.is_geyser(spike):
			_press(spike, height, STEP_TIME if state.spikes_up() else 0.0)
			continue
		var move := _tween.tween_property(spike, "position:y", height, STEP_TIME).set_delay(STEP_TIME)
		if state.spikes_up():
			move.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Nothing else knocks the hero out on a gate without anyone catching it. The gate may be open
	# again by now: one enemy stepped off the plate and another onto it in the same turn.
	var crushed := (state.status == RoomState.Status.DEAD and state.gates.has(state.hero)
		and state.caught_by < 0)
	var struck := {}
	if crushed:
		struck[state.hero] = true
	for tile: Vector2i in state.beaten.values():
		if state.gates.has(tile) and tile != state.hero:
			struck[tile] = true
	_move_lids(state, struck)
	_broken = state.broken
	# After a shadow step, the hero first has to appear again.
	var arrival := STEP_TIME * 3.5 if state.shadow_steps < _shadow_steps else STEP_TIME
	if crushed:
		arrival = maxf(arrival, STEP_TIME * 2)
		_lift(_hero, arrival)
		if not Rules.is_closed(state, state.hero):
			# The spikes are gone again, so it drops back onto the floor.
			_tween.tween_property(_hero, "position:y", 0.0, STEP_TIME).set_delay(arrival + GATE_STAB) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_shadow_steps = state.shadow_steps
	match state.status:
		RoomState.Status.PLAYING:
			_hero.set_faded(_is_hidden(state), _tween)
		RoomState.Status.DEAD:
			_hero.set_faded(false, _tween)
			_fall(state, striker, arrival)
		RoomState.Status.WON:
			_leave(to_world(state.hero))
	_tween.chain().tween_callback(func() -> void: busy = false)


## Goes back to an earlier state by playing the last move backwards: the enemies and spikes first,
## then the hero, which ends up facing the way it did. Only for show, like walking in: the state
## counts at once and the next move cuts this short.
func rewind(state: RoomState, facing: Vector2i) -> void:
	# Undoing quickly: finish the last one first, so everyone goes back tile by tile.
	var hurried := _rewinding
	_finish_rewind()
	var hero_at := _hero.position
	var hero_turn := _hero.rotation.y
	var shadow_step := state.shadow_steps > _shadow_steps
	var before: Dictionary[int, Transform3D] = {}
	for id in _enemies:
		before[id] = Transform3D(Basis(Vector3.UP, _enemies[id].rotation.y), _enemies[id].position)
	var molten := _molten
	var heights: Array[float] = []
	for thing in _things_that_rise():
		heights.append(thing.position.y)
	show_room(state, facing)
	_rewinding = true
	_tween = create_tween().set_parallel()
	for tile: Vector2i in molten:
		if not state.molten.has(tile):
			for part: String in [CrustArt.FIRST_UNDER, CrustArt.LAST_UNDER]:
				_tween.tween_property(_crust[tile], part, 0.0, STEP_TIME).from(1.0)
	var others_time := 0.0
	for enemy in state.enemies:
		var piece := _enemies[enemy.id]
		var home := piece.transform
		if not before.has(enemy.id):
			piece.scale = Vector3.ONE * 0.01
			_tween.tween_property(piece, "scale", Vector3.ONE, STEP_TIME)
			others_time = STEP_TIME
		elif not before[enemy.id].is_equal_approx(home):
			piece.transform = before[enemy.id]
			_tween.tween_property(piece, "position", home.origin, STEP_TIME)
			piece.turn(enemy.facing, _tween)
			others_time = STEP_TIME
	var things := _things_that_rise()
	for i in mini(heights.size(), things.size()):
		var height := things[i].position.y
		things[i].position.y = heights[i]
		_tween.tween_property(things[i], "position:y", height, STEP_TIME)
	if hurried:
		others_time = 0.0
		_tween.set_speed_scale(HURRY)
	var target := _hero.position
	_hero.position = hero_at
	_hero.rotation.y = hero_turn
	if shadow_step:
		_vanish_and_appear(target)
		_tween.tween_callback(_hero.face.bind(facing)).set_delay(STEP_TIME)
	else:
		_tween.tween_property(_hero, "position", target, STEP_TIME).set_delay(others_time)
		_hero.turn(facing, _tween, others_time + STEP_TIME)
	_tween.chain().tween_callback(func() -> void: _rewinding = false)


func is_rewinding() -> bool:
	return _rewinding


func _finish_rewind() -> void:
	if _rewinding:
		_tween.custom_step(10.0)
		_tween.kill()
		_rewinding = false


## Plays the rest of the current move faster, so the next one flows on from it.
func hurry() -> void:
	if busy:
		_tween.set_speed_scale(HURRY)


## Shows the hero coming in out of the dark: down the stairs, where the room has them. Call it after show_room, with
## the room at its start. It never holds up the game: whoever moves first just cuts it short.
func enter(state: RoomState) -> void:
	var side := DungeonArt.entrance_side(state)
	if side == Vector2i.ZERO:
		return
	_entry_end = _hero.position
	_hero.position += Vector3(side.x, 0, side.y) * (0.5 + 0.17 * DungeonArt.ENTRANCE_STEPS)
	_hero.position.y += DungeonArt.SILL + (DungeonArt.ENTRANCE_RISE * DungeonArt.ENTRANCE_STEPS if stairs_in else 0.0)
	hero_facing = -side
	_hero.face(hero_facing)
	_entry = create_tween().set_parallel()
	_entry.tween_property(_hero, "position", _entry_end, ENTER_TIME)
	_hero.emerge(_entry, ENTER_TIME * 0.6)
	_hero.land(_entry, ENTER_TIME)


## Shows off the boss of the room, if it has one. The camera goes to its tile as the hero comes
## in, and the tile is empty: grit trickles down, the floor trembles and a shadow grows. Then the
## boss drops in from above, lands hard and does what it is known for, and the camera comes back.
## Call it after `enter`. Anything that happens in the room cuts it short.
func introduce(state: RoomState) -> void:
	for enemy in state.enemies:
		if not enemy.is_boss():
			continue
		var piece := _enemies[enemy.id]
		var tile := piece.position
		var at := _camera.global_transform.affine_inverse() * (piece.global_position + Vector3(0, 0.55, 0))
		var wide := _camera.size
		var start := ENTER_TIME * 0.6
		var dread := start + INTRO_IN
		var drop := dread + INTRO_DREAD
		var impact := drop + INTRO_DROP
		var back := impact + INTRO_HOLD
		_intro = create_tween().set_parallel()
		for move: Array in [["h_offset", at.x, 0.0], ["v_offset", at.y, 0.0], ["size", wide * INTRO_ZOOM, wide]]:
			_intro.tween_property(_camera, move[0], move[1], INTRO_IN).set_delay(start) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			_intro.tween_property(_camera, move[0], move[2], INTRO_OUT).set_delay(back) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		# Nobody there yet, and nothing that gives it away.
		_intro_piece = piece
		piece.hide()
		_watched.hide()
		var grit := AirArt.grit()
		var shadow := AirArt.shadow()
		for part: Node3D in [grit, shadow]:
			part.position += tile
			part.add_to_group(INTRO_GROUP)
			_pieces.add_child(part)
		grit.emitting = false
		_intro.tween_callback(grit.set_emitting.bind(true)).set_delay(start + INTRO_IN * 0.5)
		_intro.tween_callback(grit.set_emitting.bind(false)).set_delay(drop)
		shadow.scale = Vector3(0.15, 1, 0.15)
		_intro.tween_property(shadow, "scale", Vector3.ONE * 1.15, INTRO_DREAD + INTRO_DROP).set_delay(dread) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_intro.tween_property(shadow, "material_override:albedo_color:a", 0.5, INTRO_DREAD + INTRO_DROP).set_delay(dread)
		_intro.tween_callback(shadow.queue_free).set_delay(impact)
		# The floor trembles more and more, and the camera creeps closer.
		_intro.tween_method(func(along: float) -> void:
			_camera.h_offset = at.x + 0.035 * along * sin(along * 70.0)
			_camera.size = wide * INTRO_ZOOM * (1.0 - 0.06 * along), 0.0, 1.0, INTRO_DREAD + INTRO_DROP).set_delay(dread)
		# It comes down.
		_intro.tween_callback(func() -> void:
			piece.position.y = INTRO_HEIGHT
			piece.show()).set_delay(drop)
		_intro.tween_property(piece, "position:y", 0.0, INTRO_DROP).set_delay(drop) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		piece.land(_intro, impact)
		_intro.tween_callback(func() -> void:
			_watched.show()
			for i in 2:
				var puff := AirArt.puff()
				puff.position = tile + Vector3(0, 0.06, 0)
				puff.scale = Vector3.ONE * (1.5 + i)
				_pieces.add_child(puff)).set_delay(impact)
		_sound(_pieces, tile, impact, DungeonArt.FLOOR.lightened(0.5), 3.4, _intro)
		# The whole room jumps.
		_intro.tween_method(func(along: float) -> void:
			_camera.h_offset = at.x + 0.16 * (1.0 - along) * sin(along * 38.0)
			_camera.v_offset = at.y + 0.2 * (1.0 - along) * cos(along * 31.0)
			_camera.size = wide * INTRO_ZOOM * (0.94 + 0.06 * along), 0.0, 1.0, 0.35).set_delay(impact)
		var show_off := impact + 0.45
		_intro.tween_callback(boss_shown.emit).set_delay(show_off)
		if enemy.kind == EnemyState.Kind.RINGER:
			_intro.tween_callback(piece.ring).set_delay(show_off)
			_sound(piece, Vector3.ZERO, show_off, CharacterArt.GLOW, 4.5, _intro)
		else:
			_intro.tween_callback(piece.rear).set_delay(show_off)
		_intro.tween_callback(_stop_intro).set_delay(back + INTRO_OUT)
		return


func is_introducing() -> bool:
	return _intro != null and _intro.is_running()


## Ends the showing of a boss at once.
func skip_intro() -> void:
	_stop_intro()


func _stop_intro() -> void:
	if _intro == null:
		return
	_intro.kill()
	_intro = null
	for left in get_tree().get_nodes_in_group(INTRO_GROUP):
		left.queue_free()
	if is_instance_valid(_intro_piece):
		_intro_piece.position.y = 0.0
		_intro_piece.show()
	_intro_piece = null
	_watched.show()
	_camera.h_offset = 0.0
	_camera.v_offset = 0.0
	_fit_camera()
	introduced.emit()


func is_entering() -> bool:
	return _entry != null and _entry.is_running()


func _stop_entering() -> void:
	if not is_entering():
		return
	_entry.kill()
	_hero.position = _entry_end
	_hero.face(hero_facing)
	_hero.stop_emerging()
	_hero.land(create_tween().set_parallel(), 0.0)


func hero_screen_position() -> Vector2:
	if is_entering():
		return _camera.unproject_position(_entry_end + Vector3(0, 0.4, 0))
	return _camera.unproject_position(_hero.position + Vector3(0, 0.4, 0))


func tile_screen_position(tile: Vector2i) -> Vector2:
	return _camera.unproject_position(to_world(tile))


## The tile under this point on the screen, or null next to the room.
func tile_at(at: Vector2) -> Variant:
	var on_floor: Variant = _floor_point(at)
	if on_floor == null:
		return null
	var tile := Vector2i((Vector2(on_floor.x, on_floor.z) + Vector2(_size) / 2).floor())
	return tile if Rect2i(Vector2i.ZERO, _size).has_point(tile) else null


## The edge between two tiles that is nearest to this point on the screen, as RoomState.between
## names it. Null next to the room, and where the nearest edge is the side of the room.
func edge_at(at: Vector2) -> Variant:
	var tile: Variant = tile_at(at)
	if tile == null:
		return null
	var on_floor: Vector3 = _floor_point(at)
	var from_middle := Vector2(on_floor.x, on_floor.z) - Vector2(to_world(tile).x, to_world(tile).z)
	var way := Vector2i(int(signf(from_middle.x)), 0) if absf(from_middle.x) > absf(from_middle.y) \
		else Vector2i(0, int(signf(from_middle.y)))
	var other: Vector2i = tile + way
	if way == Vector2i.ZERO or not Rect2i(Vector2i.ZERO, _size).has_point(other):
		return null
	return RoomState.between(tile, other)


## Where on the floor this point on the screen is, or null if it looks past the floor.
func _floor_point(at: Vector2) -> Variant:
	return Plane.PLANE_XZ.intersects_ray(_camera.project_ray_origin(at), _camera.project_ray_normal(at))


## Whether this point on the screen lies on the floor of the room or the blocks around it.
func is_in_dungeon(at: Vector2) -> bool:
	var on_floor: Vector3 = _floor_point(at)
	return Rect2(-Vector2(_size) / 2, _size).grow(0.3).has_point(Vector2(on_floor.x, on_floor.z))


func enemy_position(id: int) -> Vector3:
	return _enemies[id].position if _enemies.has(id) else Vector3.ZERO


func enemy_screen_position(id: int) -> Vector2:
	return _camera.unproject_position(_enemies[id].position + Vector3(0, 0.35, 0))


## Marks the enemies a shadow step can reach, in the way the floor marks everything else: the four
## corners of a frame on the tile of each, and faintly the square you would land on behind it.
## Give that tile for each enemy id. Landing on one of the deadly tiles shows the skull.
func show_targets(landings: Dictionary[int, Vector2i], deadly: Dictionary = {}) -> void:
	if not landings.is_empty():
		_finish_rewind()
	for child in _landings.get_children():
		child.free()
	_targets.clear()
	_throws.clear()
	_hovered = -1
	for id in landings:
		var frame := _add_frame(id)
		var landing := _make_marker(landings[id],
			Mark.CAUGHT if deadly.has(landings[id]) else Mark.LANDING, 0.045)
		landing.set_instance_shader_parameter("strength", LANDING_REST)
		_landings.add_child(landing)
		_targets[id] = {frame = frame, landing = landing, reach = FRAME_REST}
	_move_frames(0.0)


## The target under the finger or the mouse, or -1 for none. Its frame opens up and the square
## you would land on lights up in full: green, or red if it is deadly.
func hover_target(id: int) -> void:
	_hovered = id if _targets.has(id) else -1
	for target: int in _targets:
		_targets[target].landing.set_instance_shader_parameter("strength", 1.0 if target == _hovered else LANDING_REST)


func hovered_target() -> int:
	return _hovered


## The corners of a frame on the tile of an enemy.
func _add_frame(id: int) -> MeshInstance3D:
	var frame := _make_marker(Vector2i.ZERO, Mark.TARGET, 0.05)
	frame.position = Vector3(_enemies[id].position.x, frame.position.y, _enemies[id].position.z)
	_landings.add_child(frame)
	return frame


## Shows where a noise lands for each direction you can throw it. Takes the place of what show_targets shows.
func show_throws(state: RoomState) -> void:
	show_targets({})
	_finish_rewind()
	for way: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var tile := Rules.pebble_lands(state, way)
		var spot := _pebble_spot(tile, way)
		var rest := Node3D.new()
		var held := Node3D.new()
		_landings.add_child(rest)
		_landings.add_child(held)
		# Right next to you there is nothing to find out, and a tile under the hero says nothing.
		if tile != state.hero:
			rest.add_child(_tint(tile, THROW_REST))
		held.add_child(_tint(tile, 1.0))
		_add_arc(held, to_world(state.hero) + Vector3(0, 0.5, 0), spot)
		var pebble := AirArt.pebble()
		pebble.position = spot
		pebble.scale = Vector3.ONE * 1.6
		# As light as on its button, or it gets lost against the stone.
		pebble.material_override = MeshKit.drawn_over_terrain(MeshKit.flat_material(PEBBLE_SOUND))
		held.add_child(pebble)
		var waves: Array[MeshInstance3D] = []
		for i in THROW_WAVES:
			var wave := AirArt.sound_wave(PEBBLE_SOUND)
			wave.position = spot
			held.add_child(wave)
			waves.append(wave)
		var coming: Array[MeshInstance3D] = []
		for id in Rules.called_to(state, tile):
			coming.append(AirArt.faint_question())
			coming[-1].position = _enemies[id].position + Vector3(0, FORESEEN_HIGH, 0)
			held.add_child(coming[-1])
		_throws[way] = {tile = tile, rest = rest, held = held, waves = waves, coming = coming}
	hover_throw(Vector2i.ZERO)


## The direction the finger points in, or ZERO for none yet. Only that throw shows then: its way through the air, the
## sound where it lands, and a mark over everyone who would walk to it.
func hover_throw(way: Vector2i) -> void:
	for other in _throws:
		_throws[other].rest.visible = way == Vector2i.ZERO
		if other == way and not _throws[other].held.visible:
			_spread(_throws[other].waves)
		_throws[other].held.visible = other == way


## Where on the screen the marked tile of each throw is. One that lands on the hero's own tile has none.
func throw_screen_positions() -> Dictionary[Vector2i, Vector2]:
	var at: Dictionary[Vector2i, Vector2] = {}
	for way in _throws:
		if _throws[way].rest.get_child_count() > 0:
			at[way] = _camera.unproject_position(to_world(_throws[way].tile))
	return at


## Marks a tile where a noise lands.
func _tint(tile: Vector2i, strength: float) -> MeshInstance3D:
	var marker := _make_marker(tile, Mark.SOUND, 0.04)
	marker.set_instance_shader_parameter("strength", strength)
	return marker


## The way of a pebble through the air, in dots that get smaller towards the hand.
func _add_arc(on: Node3D, from: Vector3, to: Vector3) -> void:
	var count := maxi(2, roundi(from.distance_to(to) / THROW_DOTS))
	var ball := SphereMesh.new()
	ball.radius = 0.06
	ball.height = 0.12
	ball.radial_segments = 10
	ball.rings = 5
	var material := MeshKit.drawn_over_terrain(MeshKit.flat_material(Color(PEBBLE_SOUND, THROW_DOTS_CLEAR)))
	for i in range(1, count):
		var along := float(i) / count
		var dot := MeshInstance3D.new()
		dot.mesh = ball
		dot.material_override = material
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.position = _in_the_air(from, to, along)
		dot.scale = Vector3.ONE * lerpf(0.55, 1.0, along)
		on.add_child(dot)


## Where a pebble is on its way.
static func _in_the_air(from: Vector3, to: Vector3, along: float) -> Vector3:
	return from.lerp(to, along) + Vector3(0, PEBBLE_ARC * 4.0 * along * (1.0 - along), 0)


## The rings go out from where it lands, one after the other, and fade.
func _spread(waves: Array[MeshInstance3D]) -> void:
	for i in waves.size():
		var gone := fposmod(_time * THROW_PACE + float(i) / waves.size(), 1.0)
		var wide := THROW_WIDE * lerpf(0.2, 1.0, 1.0 - pow(1.0 - gone, 2.0))
		waves[i].scale = Vector3(wide, 1, wide)
		waves[i].material_override.albedo_color.a = THROW_CLEAR * (1.0 - gone)


## Where a pebble comes to lie: at the foot of the wall it hit.
func _pebble_spot(tile: Vector2i, thrown: Vector2i) -> Vector3:
	return to_world(tile) + Vector3(thrown.x, 0, thrown.y) * 0.42 + Vector3(0, 0.07, 0)


func _process(delta: float) -> void:
	_time += delta
	if not _targets.is_empty():
		_move_frames(delta)
	for way in _throws:
		if _throws[way].held.visible:
			_spread(_throws[way].waves)
	if _coming != null and not (busy or _rewinding or is_entering() or is_introducing()):
		_coming.step()


## The frames breathe in and out a little, and open up when their target is hovered.
func _move_frames(delta: float) -> void:
	for id: int in _targets:
		var target := _targets[id]
		var goal := FRAME_HOVERED if id == _hovered else FRAME_REST + 0.04 * sin(_time * 5.0)
		target.reach = goal if delta == 0.0 else move_toward(target.reach, goal, delta * 1.2)
		target.frame.scale = Vector3.ONE * target.reach


## The mice want to know who is standing in front of their hole.
func _tell_critters(state: RoomState) -> void:
	var taken: Array[Vector2i] = [state.hero]
	for enemy in state.enemies:
		taken.append(enemy.pos)
	var critters: Critters = _dungeon.get_node("Critters")
	critters.set_occupied(taken)


## A step: a faint ring of dust on the tile it leaves, as it sets off, and a small squash once it
## has arrived and the hop of a turn is over. The dust is left behind where nothing covers it.
## The rogue in stealth floats over the floor and leaves none.
func _touch_down(piece: PieceView, delay: float) -> void:
	var from := piece.position
	piece.land(_tween, delay + LAND_DELAY)
	if piece.faded:
		return
	_tween.tween_callback(func() -> void:
		var puff := AirArt.puff()
		puff.position = from + Vector3(0, 0.06, 0)
		_pieces.add_child(puff)).set_delay(delay - STEP_TIME * 0.6)


func _vanish_and_appear(target: Vector3) -> void:
	# Gone in a puff of smoke, and out of another one behind the enemy.
	_smoke(_hero.position, 0.0)
	_tween.tween_property(_hero, "scale", Vector3(0.3, 1.3, 0.3) * 0.2, STEP_TIME * 0.7) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_hero, "position", target, 0.0).set_delay(STEP_TIME)
	# The second puff is there first, and the rogue grows out of the middle of it.
	_smoke(target, STEP_TIME * 0.8)
	_tween.tween_property(_hero, "scale", Vector3.ONE, STEP_TIME * 1.5).set_delay(STEP_TIME * 2.0) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _smoke(at: Vector3, delay: float) -> void:
	_tween.tween_callback(func() -> void:
		var cloud := AirArt.smoke()
		cloud.position = at + Vector3(0, 0.45, 0.1)
		_pieces.add_child(cloud)).set_delay(delay)


## In a room with enemies, the hero is see-through whenever nobody is after it or looking at it.
func _is_hidden(state: RoomState) -> bool:
	return Rules.is_in_stealth(state) and not state.enemies.is_empty()


func _fall(state: RoomState, striker: PieceView, arrival: float) -> void:
	var impact := arrival
	if striker != null:
		# A patrol that turned around to strike needs time to finish turning.
		impact = striker.strike(STEP_TIME * 1.6)
		var from: Vector2i = state.beaten.get(state.caught_by, Vector2i.ZERO)
		for enemy in state.enemies:
			if enemy.id == state.caught_by:
				from = enemy.pos
		var away := state.hero - from
		_fly_back.call_deferred(_hero, Vector3(away.x, 0, away.y) * 0.2, impact - 0.02)
	else:
		_hero.impale(impact)
	_burst(to_world(state.hero), impact)
	_shake(impact)
	_tween.tween_interval(impact + 0.55)


## Starts once the hero has arrived, because it is thrown from where it stands then.
func _fly_back(piece: PieceView, away: Vector3, delay: float) -> void:
	var tween := piece.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void: piece.fly_back(away, 0.0))


## Sparks at the moment of impact.
func _burst(at: Vector3, delay: float) -> void:
	var burst := Node3D.new()
	burst.position = at + Vector3(0, 0.55, 0.2)
	burst.hide()
	_pieces.add_child(burst)
	var tween := burst.create_tween().set_parallel()
	tween.tween_callback(burst.show).set_delay(delay)
	for i in 9:
		var spark := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.05, 0.05, 0.2)
		spark.mesh = mesh
		spark.material_override = MeshKit.flat_material(Color("ffe9a0") if i % 2 else Color("ff9d35"))
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle := TAU * i / 9
		var out := Vector3(cos(angle), 0.75 * sin(angle), -0.5 * sin(angle))
		spark.basis = Basis.looking_at(out)
		burst.add_child(spark)
		tween.tween_property(spark, "position", out * (0.75 if i % 2 else 0.55), 0.3).set_delay(delay) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "scale", Vector3.ONE * 0.01, 0.3).set_delay(delay)
	tween.chain().tween_callback(burst.queue_free)


## One clean star where the dagger goes in: it snaps open, turns a little and thins away.
func _flash(at: Vector3, delay: float) -> void:
	var flash := AirArt.flash()
	flash.position = at + Vector3(0, 0.6, 0.15)
	flash.basis = _camera.global_basis * Basis(Vector3.RIGHT, PI / 2)
	flash.scale = Vector3.ONE * 0.15
	flash.hide()
	_pieces.add_child(flash)
	var tween := flash.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(flash.show)
	tween.tween_property(flash, "scale", Vector3.ONE * FLASH_SIZE, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(flash, "scale", Vector3(FLASH_SIZE * 1.25, 1, 0.02), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(flash.material_override, "albedo_color:a", 0.0, 0.16).set_ease(Tween.EASE_IN)
	tween.tween_callback(flash.queue_free)


func _shake(delay: float, strength := 1.0) -> void:
	for i in 4:
		var side := 0.0 if i == 3 else 0.07 * strength * (1 - i % 2 * 2) / (i + 1)
		_tween.tween_property(_camera, "h_offset", side, 0.04).set_delay(delay + i * 0.04)


## A backstabbed enemy is thrown forward. One on spikes walks onto them first, and finishes what
## it is doing for `extra` seconds before it falls.
func _beat_enemy(piece: PieceView, tile: Vector2i, stabbed: bool, extra := 0.0) -> void:
	if stabbed:
		# The enemy is thrown when the dagger is in, far enough to land clear of the hero.
		_hero.stab(0.0)
		piece.fly_back(piece.basis.z * 0.7, PieceView.STAB_LANDS)
		# On the enemy, just ahead of the hero.
		_flash(to_world(tile) + piece.basis.z * 0.35, PieceView.STAB_LANDS)
		_vanish(piece, PieceView.STAB_LANDS + 0.5)
		return
	_tween.tween_property(piece, "position", to_world(tile), STEP_TIME).set_delay(STEP_TIME)
	var impact := STEP_TIME * 1.6 + extra
	var step := to_world(tile) - piece.position
	if extra > 0.0:
		# Turned to the hero, to strike.
		step = _hero.position - to_world(tile)
	elif step.length() > 0.01:
		# It has to face that way before the spikes hit it.
		var turned := piece.rotation.y + angle_difference(piece.rotation.y, atan2(step.x, step.z))
		_tween.tween_property(piece, "rotation:y", turned, STEP_TIME * 0.5).set_delay(STEP_TIME)
	else:
		step = piece.basis.z
	if _lids.has(tile):
		impact = STEP_TIME * 2
		_lift(piece, impact)
	piece.impale(impact, Vector2(step.x, step.z))
	_vanish(piece, impact + 0.6)


## Someone the bell called comes in by the door: there from nothing, a moment after the bell.
func _come_in(enemy: EnemyState) -> void:
	var piece := PieceView.make_enemy(enemy)
	piece.position = to_world(enemy.post)
	piece.face(enemy.post_facing)
	piece.scale = Vector3.ONE * 0.01
	_pieces.add_child(piece)
	_enemies[enemy.id] = piece
	_tween.tween_property(piece, "scale", Vector3.ONE, STEP_TIME).set_delay(STEP_TIME * 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_touch_down(piece, STEP_TIME * 1.5)


## The bell swings and its sound spreads over the floor.
func _ring(piece: PieceView, delay: float) -> void:
	_tween.tween_callback(piece.ring).set_delay(delay)
	_sound(piece, Vector3.ZERO, delay, CharacterArt.GLOW, 4.5)


## A sound spreads over the floor in two rings, `size` tiles wide.
func _sound(on: Node3D, at: Vector3, delay: float, color: Color, size: float, tween: Tween = null) -> void:
	if tween == null:
		tween = _tween
	for i in 2:
		var wave := AirArt.sound_wave(color)
		wave.position += at
		wave.scale = Vector3.ONE * 0.01
		on.add_child(wave)
		# Rings of a show that is cut short have nobody left to take them away.
		if tween == _intro:
			wave.add_to_group(INTRO_GROUP)
		var start := delay + 0.16 * i
		tween.tween_property(wave, "scale", Vector3(size, 1, size), 0.6).set_delay(start) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(wave, "material_override:albedo_color:a", 0.0, 0.6).set_delay(start)
		tween.tween_callback(wave.queue_free).set_delay(start + 0.6)


## A distraction or a noise: the hero throws a pebble, which clatters against the wall that way. That is the
## sound everyone turns to.
func _throw(state: RoomState, thrown: Vector2i) -> void:
	var from := _hero.position + Vector3(0, 0.5, 0)
	var to := _pebble_spot(Rules.pebble_lands(state, thrown), thrown)
	var pebble := AirArt.pebble()
	pebble.position = from
	_pieces.add_child(pebble)
	hero_facing = thrown
	_hero.toss(thrown)
	_tween.tween_method(func(along: float) -> void:
		pebble.position = _in_the_air(from, to, along)
		pebble.rotation.x = along * 9.0, 0.0, 1.0, PEBBLE_TIME)
	_shake(PEBBLE_TIME, 0.4)
	_sound(_pieces, to, PEBBLE_TIME, PEBBLE_SOUND, 3.2)
	_tween.tween_callback(func() -> void:
		var puff := AirArt.puff()
		puff.position = to
		_pieces.add_child(puff)).set_delay(PEBBLE_TIME)
	# It bounces once and lies there for a moment.
	_tween.tween_property(pebble, "position:y", to.y + 0.16, 0.07).set_delay(PEBBLE_TIME).set_ease(Tween.EASE_OUT)
	_tween.tween_property(pebble, "position:y", to.y, 0.07).set_delay(PEBBLE_TIME + 0.07).set_ease(Tween.EASE_IN)
	_tween.tween_property(pebble, "scale", Vector3.ONE * 0.01, 0.2).set_delay(PEBBLE_TIME + 0.7)
	_tween.tween_callback(pebble.queue_free).set_delay(PEBBLE_TIME + 0.9)


## A boss takes a hit and loses a piece of what it wears. The bull stays and turns to whoever did
## that; the Bell Ringer stumbles away to the next wall. A gate breaks on the Warden, and a stab only
## makes him turn round.
func _hurt(state: RoomState, enemy: EnemyState, piece: PieceView) -> void:
	var away: Vector2i = state.hurt[enemy.id] - state.hero
	var impact := HIT_TIME
	var by_gate := state.broken.size() > _broken.size()
	if by_gate:
		_hop_on(piece, impact)
	elif absi(away.x) + absi(away.y) == 1:
		hero_facing = away
		_hero.turn(hero_facing, _tween)
		var run_up := STEP_TIME if not _hero.position.is_equal_approx(to_world(state.hero)) else 0.0
		impact = _hero.strike(run_up)
		_hero.stab(run_up)
	_tween.tween_property(piece, "position", to_world(enemy.pos), STEP_TIME).set_delay(STEP_TIME)
	if enemy.kind == EnemyState.Kind.RINGER:
		_ring(piece, impact + STEP_TIME * 1.5)
	_burst(to_world(state.hurt[enemy.id]), impact)
	_shake(impact, 1.6 if by_gate else 1.0)
	piece.room = Vector2(_size) / 2.0
	_tween.tween_callback(piece.show_hits.bind(enemy.hits, true)).set_delay(impact)
	piece.turn(enemy.facing, _tween, impact + STEP_TIME * 1.5)
	_tween.tween_callback(piece.set_mark.bind(enemy, state.distracted)).set_delay(impact + STEP_TIME * 2)


## Thrown up a little by the gate that comes up under him, and down on what is left of it.
func _hop_on(piece: PieceView, delay: float) -> void:
	_tween.tween_property(piece, "position:y", 0.3, STEP_TIME * 0.6).set_delay(delay) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(piece, "position:y", 0.0, STEP_TIME * 0.7).set_delay(delay + STEP_TIME * 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	piece.land(_tween, delay + STEP_TIME * 1.3)


## Speared by the gate that rises under it, and left hanging near the tips.
func _lift(piece: PieceView, delay: float) -> void:
	_tween.tween_property(piece, "position:y", DungeonArt.GATE_TOP * 0.55, STEP_TIME).set_delay(delay) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _vanish(piece: PieceView, delay: float) -> void:
	var fade := piece.create_tween()
	fade.tween_interval(delay)
	fade.tween_property(piece, "scale", Vector3.ONE * 0.01, 0.2)
	fade.tween_callback(piece.queue_free)


## Everything the look of a dungeon depends on.
static func _plan_of(state: RoomState, down: bool, up: bool, from: Variant, own_look: Variant, cut: Array, hot: float) -> Array:
	return [state.size, state.walls.duplicate(), state.spikes.duplicate(), state.plates.duplicate(),
		state.gates.duplicate(), state.crust.duplicate(), state.exit, down, up, from, own_look, cut, hot]


## Tells which room comes after this one. It is built bit by bit while nothing moves, so that it is
## there when it is needed.
func prepare(state: RoomState, down: bool, up: bool, cut: Array, hot := 0.0) -> void:
	_coming_plan = _plan_of(state, down, up, null, null, cut, hot)
	_coming = DungeonArt.begin(state, down, null, null, up, cut, hot)


## Building it takes a moment, so undo and retry keep the one that is there.
func _build_dungeon(state: RoomState) -> void:
	var plan := _plan_of(state, stairs_down, stairs_in, start, look, engravings, heat)
	if _dungeon == null or plan != _dungeon_plan:
		if _dungeon != null:
			_dungeon.free()
		if look == null:
			_dungeon_pieces.clear()
		if _coming == null or plan != _coming_plan:
			_coming = DungeonArt.begin(state, stairs_down, look, null if look == null else _dungeon_pieces, stairs_in, engravings, heat)
		_dungeon = _coming.finish()
		_coming = null
		_dungeon_plan = plan
		add_child(_dungeon)
	for tile: Vector2i in state.spikes:
		var spike := DungeonArt.make_spikes(heat > 0.75)
		spike.position = to_world(tile) + Vector3(0, SPIKE_HEIGHTS[state.spike_phase()], 0)
		_pieces.add_child(spike)
		_spikes.append(spike)
	if heat > 0.75:
		_pieces.add_child(DungeonArt.make_lava_sheet(state.size))
	for tile: Vector2i in state.crust:
		var stage := 2 if state.molten.has(tile) else 1 if state.crust[tile] == 1 or state.cracked.has(tile) else 0
		var lava := DungeonArt.make_magma()
		lava.position += to_world(tile)
		_pieces.add_child(lava)
		_shine[tile] = lava.get_child(0).material_override
		_shine[tile].set_shader_parameter("strength", SHINE[stage])
		var crust := CrustArt.make(tile, stage, _stone(state))
		crust.position = to_world(tile)
		_pieces.add_child(crust)
		_crust[tile] = crust
	for tile: Vector2i in state.plates.keys() + state.gates.keys():
		var lid: Node3D
		if state.plates.has(tile):
			lid = DungeonArt.make_plate(heat > 0.75)
		elif state.plates.is_empty():
			# No plate opens it: it waits for the boss to fall, and looks like nothing else.
			lid = _boss_gate(DungeonArt.gate_side(state, tile))
		elif state.broken.has(tile):
			lid = DungeonArt.make_broken_gate()
		else:
			lid = DungeonArt.make_gate(heat > 0.75)
		lid.position = to_world(tile) + Vector3(0, _lid_height(state, tile), 0)
		_pieces.add_child(lid)
		if state.plates.has(tile):
			(lid as MeshInstance3D).material_override.albedo_color = _plate_color(lid.position.y)
			if heat > 0.75:
				var flood := DungeonArt.make_flood()
				flood.position += to_world(tile)
				flood.material_override.set_shader_parameter("spread", _flood_spread(lid.position.y))
				_pieces.add_child(flood)
				lid.set_meta("flood", flood)
		_lids[tile] = lid
	if Rules.is_exit_shut(state):
		# The bars stand on the line between the exit and the tile before it, clear of the stairs.
		var side := DungeonArt.gate_side(state, state.exit)
		var line := to_world(state.exit) + Vector3(side.x, 0, side.y) * 0.5
		var bars := _boss_gate(side)
		bars.position = line - Vector3(side.x, 0, side.y) * DungeonArt.BARS_OUT + Vector3(0, _lid_height(state, state.exit), 0)
		var slot := DungeonArt.make_bars_slot()
		slot.position = line
		slot.rotation.y = 0.0 if side.x == 0 else PI / 2
		slot.visible = not bars is MoltenGate
		for part: Node3D in [bars, slot]:
			_pieces.add_child(part)
		_lids[state.exit] = bars


func _boss_gate(side: Vector2i) -> Node3D:
	return MoltenGate.make(side) if heat > 0.75 else DungeonArt.make_bars(side)


func _stone(state: RoomState) -> ShaderMaterial:
	return DungeonArt.stone_material(DungeonArt.look(state) if look == null else look, state.size)


## Up, down to a little under where it began, and still.
static func _rocking(done: float) -> float:
	return sin(TAU * done) * (1.0 - done) * 1.3 if done < 1.0 else 0.0


## Crust breaks or melts away as soon as whoever stood on it is off it.
func _wear_crust(state: RoomState) -> void:
	for tile: Vector2i in state.cracked:
		if _cracked.has(tile):
			continue
		var delay := _steps_off(tile)
		var crust := _crust[tile]
		_tween.tween_property(crust, CrustArt.LOOSE, 1.0, 0.01).set_delay(delay)
		_tween.tween_property(crust, CrustArt.BROKEN, 1.0, 0.35).set_delay(delay) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		# The pieces rock on the lava, one lot a little after the other, but for those that fall in.
		for part: String in [CrustArt.FIRST_HEAVE, CrustArt.LAST_HEAVE]:
			_tween.tween_method(func(done: float) -> void: crust.set(part, _rocking(done)), 0.0, 1.0, 0.42) \
				.set_delay(delay + (0.08 if part == CrustArt.LAST_HEAVE else 0.0))
		_tween.tween_property(crust, CrustArt.SUNK, 1.0, 0.45).set_delay(delay) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_property(_shine[tile], "shader_parameter/strength", SHINE[1], 0.4).set_delay(delay)
	for tile: Vector2i in state.molten:
		if _molten.has(tile):
			continue
		var delay := _steps_off(tile)
		_tween.tween_property(_crust[tile], CrustArt.FIRST_UNDER, 1.0, 0.4).set_delay(delay) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_property(_crust[tile], CrustArt.LAST_UNDER, 1.0, 0.45).set_delay(delay + 0.15) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_property(_shine[tile], "shader_parameter/strength", SHINE[2], 0.4).set_delay(delay)
		_tween.tween_callback(_splash.bind(to_world(tile))).set_delay(delay + 0.15)
	_molten = state.molten
	_cracked = state.cracked


func _splash(at: Vector3) -> void:
	var drops := AirArt.splash()
	drops.position = at
	_pieces.add_child(drops)
	drops.emitting = true


## When whoever stands on this tile is off it: the hero moves first.
func _steps_off(tile: Vector2i) -> float:
	var by_hero := to_world(tile).is_equal_approx(Vector3(_hero.position.x, 0, _hero.position.z))
	return STEP_TIME * (0.8 if by_hero else 1.8)


static func _plate_color(height: float) -> Color:
	return PRESSED_COLOR if is_equal_approx(height, PLATE_DOWN) else Color.WHITE


## How far the lava has run that a slab at this height pushes out.
static func _flood_spread(height: float) -> float:
	return 1.0 if is_equal_approx(height, PLATE_DOWN) else 0.0


func _things_that_rise() -> Array[Node3D]:
	return _spikes + _lids.values() + _fence_gates


## A divider lies on the line between its two tiles. The low walls are built as whole runs, so
## they go round corners and end against the walls; every edge of a run names the same node.
func _build_fences(state: RoomState) -> void:
	var corner := to_world(Vector2i.ZERO) - Vector3(0.5, 0, 0.5)
	for run in DungeonArt.fence_runs(state):
		var length := run.edges.size()
		var wall := DungeonArt.make_fence_wall(length, run.start, run.end, run.shift != 0.0, run.start_more, run.end_more)
		(wall as MeshInstance3D).material_override = _stone(state)
		# Turned so that its left end is still the start of the run.
		wall.rotation.y = -PI / 2 if run.down else 0.0
		wall.position = corner + Vector3(run.from.x, 0, run.from.y) + wall.basis.x * length / 2.0 \
			+ wall.basis.z * run.shift
		_pieces.add_child(wall)
		for edge: Vector3i in run.edges:
			_fences[edge] = wall
	for edge: Vector3i in state.fence_gates:
		var fence := DungeonArt.make_fence_gate()
		var tile := Vector2i(edge.x, edge.y)
		var other := tile + (Vector2i.RIGHT if edge.z == 0 else Vector2i.DOWN)
		fence.position = (to_world(tile) + to_world(other)) / 2
		fence.rotation.y = PI / 2 if edge.z == 0 else 0.0
		_pieces.add_child(fence)
		_fences[edge] = fence
		# The slot it sinks into stays, so an open gate still shows where it is.
		var slot := DungeonArt.make_fence_slot()
		slot.position = fence.position
		slot.rotation = fence.rotation
		_pieces.add_child(slot)
		fence.position.y = _fence_height(state)
		_fence_gates.append(fence)


func _fence_height(state: RoomState) -> float:
	return 0.0 if gates_shown or Rules.gates_closed(state) else GATE_DOWN


## A plate goes down under whoever stands on it. A gate sinks away into the floor.
static func _lid_height(state: RoomState, tile: Vector2i) -> float:
	if tile == state.exit:
		return 0.0 if Rules.is_exit_shut(state) else GATE_DOWN
	if state.broken.has(tile):
		return 0.0
	if state.gates.has(tile):
		return 0.0 if Rules.is_closed(state, tile) else GATE_DOWN
	var pressed := state.hero == tile or state.enemies.any(
		func(enemy: EnemyState) -> bool: return enemy.pos == tile)
	return PLATE_DOWN if pressed else PLATE_UP


## A gate opens as soon as someone reaches the plate, and closes when everybody has moved.
## A gate that knocked someone out on a `struck` tile and is open again by the end of the turn
## still shows it: it stabs up and sinks back.
func _move_lids(state: RoomState, struck := {}) -> void:
	var by_hero := state.plates.has(state.hero)
	for gate in _fence_gates:
		_slide(gate, _fence_height(state), by_hero)
	for tile in _lids:
		var height := _lid_height(state, tile)
		var lid := _lids[tile]
		if state.broken.has(tile):
			if not _broken.has(tile):
				# It comes up under him and snaps.
				_tween.tween_property(lid, "position:y", -DungeonArt.GATE_TOP * 0.5, STEP_TIME * 0.4).set_delay(STEP_TIME * 1.8)
				_tween.tween_callback(func() -> void:
					var stumps := DungeonArt.make_broken_gate() as MeshInstance3D
					(lid as MeshInstance3D).mesh = stumps.mesh
					lid.position.y = 0.0
					stumps.free()).set_delay(STEP_TIME * 2.2)
			continue
		if struck.has(tile) and height < 0.0:
			_tween.tween_property(lid, "position:y", 0.0, STEP_TIME).set_delay(STEP_TIME * 2) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_tween.tween_property(lid, "position:y", height, STEP_TIME).set_delay(STEP_TIME * 2 + GATE_STAB) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			continue
		_slide(lid, height, by_hero, _plates.has(tile))


## Moves a gate or a plate up or down to this height, once whoever makes it move has got there.
func _slide(thing: Node3D, height: float, by_hero: bool, is_plate := false) -> void:
	if is_equal_approx(thing.position.y, height):
		return
	var delay := STEP_TIME * (2.0 if height > thing.position.y else 0.7 if by_hero else 1.6)
	if thing is MoltenGate:
		(thing as MoltenGate).crumble(_tween, delay)
		_tween.tween_property(thing, "position:y", height, 0.0).set_delay(delay + MoltenGate.TIME * 1.8)
		return
	if is_plate:
		_tween.tween_property(thing, "material_override:albedo_color", _plate_color(height), STEP_TIME).set_delay(delay)
		if thing.has_meta("flood"):
			_run(thing.get_meta("flood"), _flood_spread(height), delay)
	if DungeonArt.is_geyser(thing):
		_press(thing, height, delay)
		return
	_tween.tween_property(thing, "position:y", height, STEP_TIME).set_delay(delay) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## The lava that a slab pushes out runs over its tile, or back into the hole. Nobody waits for that either.
func _run(flood: MeshInstance3D, spread: float, delay: float) -> void:
	if flood.has_meta("run"):
		(flood.get_meta("run") as Tween).kill()
	var run := flood.create_tween()
	run.tween_property(flood, "material_override:shader_parameter/spread", spread, FLOOD_TIME).set_delay(delay) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	flood.set_meta("run", run)


## Lava swells, bursts out or cools down in its own time. Nobody waits for it: on the next turn it goes on from where it is.
func _press(geyser: Node3D, height: float, delay: float) -> void:
	if geyser.has_meta("press"):
		(geyser.get_meta("press") as Tween).kill()
	var time := COOL_TIME if height < geyser.position.y else BURST_TIME if height >= 0.0 else SWELL_TIME
	var press := geyser.create_tween()
	press.tween_property(geyser, "position:y", height, time).set_delay(delay) \
		.set_trans(Tween.TRANS_SINE if height >= 0.0 else Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	geyser.set_meta("press", press)



## The hero walks through the doorway, down the stairs if there are any, and the dark closes
## around it.
func _leave(door: Vector3) -> void:
	_tween.chain().tween_callback(func() -> void: _hero.turn(Vector2i.UP))
	_tween.tween_property(_hero, "position:z", door.z - 0.72, LEAVE_TIME)
	if stairs_down:
		_tween.tween_property(_hero, "position:y", -0.72, LEAVE_TIME)
	_hero.swallow(_tween, LEAVE_TIME * 0.15, LEAVE_TIME * 0.8)
	_tween.chain().tween_callback(_hero.hide)


## Markings that stay the same are left alone. The others fade in or out as the enemies move.
func _show_watched(state: RoomState, fade: bool) -> void:
	var marks := _marks(state)
	for key: Vector3i in _markers.keys():
		if marks.has(key):
			continue
		var marker := _markers[key]
		_markers.erase(key)
		if fade:
			var wait := _look_wait(state, key)
			_fade(marker, 1.0, 0.0, wait)
			_tween.tween_callback(marker.free).set_delay(STEP_TIME * 2 + wait)
		else:
			marker.free()
	for key: Vector3i in marks:
		if _markers.has(key):
			continue
		var marker := _make_marker(Vector2i(key.x, key.y), key.z as Mark, 0.03)
		_watched.add_child(marker)
		_markers[key] = marker
		if fade:
			_fade(marker, 0.0, 1.0, _look_wait(state, key))


## The markings around an enemy that looks to all sides change only once it has looked. Red ones never wait.
func _look_wait(state: RoomState, key: Vector3i) -> float:
	var wait := 0.0
	for enemy in state.enemies:
		if state.looked.has(enemy.id) and key.z != Mark.CAUGHT and (enemy.pos.x == key.x or enemy.pos.y == key.y):
			wait = maxf(wait, PieceView.look_time(state.looked[enemy.id], enemy))
	return wait


func _fade(marker: MeshInstance3D, from: float, to: float, wait := 0.0) -> void:
	var set_strength := func(strength: float) -> void:
		marker.set_instance_shader_parameter("strength", strength)
	set_strength.call(from)
	_tween.tween_method(set_strength, from, to, STEP_TIME).set_delay(STEP_TIME + wait)


## Which markings to show, as a set of tile x, tile y and Mark.
static func _marks(state: RoomState) -> Dictionary[Vector3i, bool]:
	var tiles: Dictionary[Vector2i, Mark] = {}
	var marks: Dictionary[Vector3i, bool] = {}
	if state.status != RoomState.Status.PLAYING:
		return marks
	for enemy in state.enemies:
		for tile in Rules.watched_tiles(state, enemy):
			if enemy.kind == EnemyState.Kind.BULL:
				if tiles.get(tile) != Mark.CAUGHT:
					tiles[tile] = Mark.WARNING if enemy.mode == EnemyState.Mode.CHASING else Mark.SEEN
			elif tile == enemy.pos + enemy.facing and not Rules.is_dazed(state, enemy):
				# A boss that was hit this turn has only just spun round and can't strike yet:
				# like everyone who turns, it warns a turn before its tile is deadly.
				if state.hurt.has(enemy.id):
					if tiles.get(tile) != Mark.CAUGHT:
						tiles[tile] = Mark.WARNING
				elif not Rules.is_away(enemy):
					tiles[tile] = Mark.CAUGHT
				elif tiles.get(tile) != Mark.CAUGHT:
					tiles[tile] = Mark.WARNING
			else:
				tiles.get_or_add(tile, Mark.SEEN)
		# What it will watch once it has walked on or turned this coming turn: yellow, no skull.
		for tile in Rules.next_watch(state, enemy):
			tiles.get_or_add(tile, Mark.SEEN)
		var danger: Variant = Rules.next_danger(state, enemy)
		if danger != null and tiles.get(danger) != Mark.CAUGHT:
			tiles[danger] = Mark.WARNING
	for gate in Rules.deadly_gates(state):
		if tiles.get(gate) != Mark.CAUGHT:
			tiles[gate] = Mark.WARNING
	for tile in tiles:
		marks[Vector3i(tile.x, tile.y, tiles[tile])] = true
	return marks


func _make_marker(tile: Vector2i, mark: Mark, height: float) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(0.92, 0.92)
	var marker := MeshInstance3D.new()
	marker.mesh = mesh
	marker.material_override = _mark_material(mark)
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.set_instance_shader_parameter("backing", 0.8 if _crust.has(tile) else 0.0)
	marker.set_instance_shader_parameter("window", 1.0 if _plates.has(tile) else 0.0)
	# On top of a plate, not hidden under it.
	marker.position = to_world(tile) + Vector3(0, height + (PLATE_UP if _plates.has(tile) else 0.0), 0)
	return marker


## Cream: a noise you aim lands here. Red with a cross: you get caught here. Dashed orange: you get seen here.
## Dashed orange with a skull: an enemy looks back, turns around or walks up to here this turn,
## or stands before you while it chases you or walks back. Or a gate comes up here this turn. Move away, or it catches you.
static func _mark_material(mark: Mark) -> ShaderMaterial:
	if not _mark_materials.has(mark):
		var material := ShaderMaterial.new()
		material.shader = MARKER
		# Always before the see-through hero, or the marking would be missing behind it.
		material.render_priority = MeshKit.DRAWN_FIRST
		var colors: Array = {
			Mark.CAUGHT: [Color("e8433f", 0.55), Color("ffd3c6")],
			Mark.WARNING: [Color("f0a13a", 0.35), Color("ffd08a")],
			Mark.SEEN: [Color("f0a13a", 0.35), Color("ffd08a")],
			Mark.LANDING: [Color("48d19a", 0.6), Color("c4ffe4")],
			Mark.TARGET: [Color("48d19a", 0.0), Color("c4ffe4")],
			Mark.SOUND: [Color("fff5de", 0.25), Color("fff5de")],
		}[mark]
		material.set_shader_parameter("corners", mark == Mark.TARGET)
		material.set_shader_parameter("width", 0.075 if mark == Mark.TARGET else 0.045)
		material.set_shader_parameter("fill", colors[0])
		material.set_shader_parameter("edge", colors[1])
		material.set_shader_parameter("skull", mark in [Mark.CAUGHT, Mark.WARNING])
		material.set_shader_parameter("skull_picture", SKULL)
		material.set_shader_parameter("dashed", mark in [Mark.SEEN, Mark.WARNING])
		material.set_shader_parameter("throb", 0.12 if mark == Mark.CAUGHT else 0.0)
		_mark_materials[mark] = material
	return _mark_materials[mark]


## Where a place counted in tiles is, also one between tiles.
func to_world(pos: Vector2) -> Vector3:
	return Vector3(pos.x - (_size.x - 1) / 2.0, 0, pos.y - (_size.y - 1) / 2.0)


## Shows the room in another part of the screen.
func fit(to: Vector2) -> void:
	band = to
	_fit_camera()


## Keeps the whole room on screen, whatever the shape of the phone.
func _fit_camera() -> void:
	var window := get_viewport().get_visible_rect().size
	var wide := _size.x + 0.6
	var high := _size.y * sin(deg_to_rad(55)) + 1.0
	if band == Vector2.ZERO:
		# Room for the title above and the buttons below.
		_camera.size = maxf(wide, high * 1.45 * window.x / window.y)
		_camera.position = _camera_home
		return
	# The wall at the back stands higher than anything at the front, so the room lies a little low.
	_camera.size = maxf(wide, (high + BACK_WALL) / (band.y - band.x) * window.x / window.y)
	# The camera goes down as far as the middle of the band lies above the middle of the screen.
	var up := (0.5 - (band.x + band.y) / 2) * _camera.size * window.y / window.x - BACK_WALL / 2
	_camera.position = _camera_home - _camera.basis.y * up
