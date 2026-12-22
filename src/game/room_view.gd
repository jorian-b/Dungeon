class_name RoomView
extends Node3D
## Shows a RoomState and animates the change to the next one. Knows no rules.

const STEP_TIME := 0.12
const FLOOR_COLORS: Array[Color] = [Color("8a7ca8"), Color("7f719d")]
const WALL_COLOR := Color("4d4468")
const EXIT_COLOR := Color("ffd24a")
const SPIKE_COLOR := Color("d8dce6")
const SPIKES_DOWN := -0.3
## Red: stepping here gets you caught. Orange: stepping here gets you seen.
const CAUGHT_COLOR := Color(0.95, 0.2, 0.2, 0.5)
const SEEN_COLOR := Color(1.0, 0.65, 0.2, 0.35)

var busy := false

var _hero: PieceView
var _enemies: Dictionary[int, PieceView] = {}
var _spikes: Array[Node3D] = []
var _watched: Node3D
var _pieces := Node3D.new()
var _size: Vector2i
var _tween: Tween

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	add_child(_pieces)
	get_viewport().size_changed.connect(_fit_camera)


## Shows a state at once, without animation.
func show_room(state: RoomState) -> void:
	if _tween != null:
		_tween.kill()
	busy = false
	_size = state.size
	for child in _pieces.get_children():
		child.free()
	_enemies.clear()
	_spikes.clear()
	_build_tiles(state)
	_watched = Node3D.new()
	_pieces.add_child(_watched)
	_hero = PieceView.make_hero()
	_hero.position = _to_world(state.hero)
	_pieces.add_child(_hero)
	for enemy in state.enemies:
		var piece := PieceView.make_enemy(enemy)
		piece.position = _to_world(enemy.pos)
		piece.quaternion = PieceView.rotation_for(enemy.facing)
		piece.set_mark(enemy)
		_pieces.add_child(piece)
		_enemies[enemy.id] = piece
	_show_watched(state)
	if state.status == RoomState.Status.DEAD:
		_hero.knock_out()
	_fit_camera()


## The hero moves first, then the enemies and spikes, the same order as the rules.
func animate_to(state: RoomState) -> void:
	busy = true
	_clear_watched()
	_tween = create_tween().set_parallel()
	var target := _to_world(state.hero)
	if not target.is_equal_approx(_hero.position):
		var step := target - _hero.position
		_hero.quaternion = PieceView.rotation_for(Vector2i(roundi(step.x), roundi(step.z)))
		_tween.tween_property(_hero, "position", target, STEP_TIME)
	var left := {}
	for enemy in state.enemies:
		left[enemy.id] = true
		var piece := _enemies[enemy.id]
		var turned := PieceView.rotation_for(enemy.facing)
		_tween.tween_property(piece, "position", _to_world(enemy.pos), STEP_TIME).set_delay(STEP_TIME)
		_tween.tween_property(piece, "quaternion", turned, STEP_TIME).set_delay(STEP_TIME)
		_tween.tween_callback(piece.set_mark.bind(enemy)).set_delay(STEP_TIME * 2)
	for id: int in _enemies.keys():
		if not left.has(id):
			_beat_enemy(_enemies[id], state.beaten[id], state.hero)
			_enemies.erase(id)
	for spike in _spikes:
		var height := 0.0 if state.spikes_up() else SPIKES_DOWN
		_tween.tween_property(spike, "position:y", height, STEP_TIME).set_delay(STEP_TIME)
	_tween.chain().tween_callback(_finish.bind(state))


func hero_screen_position() -> Vector2:
	return _camera.unproject_position(_hero.position + Vector3(0, 0.4, 0))


func _finish(state: RoomState) -> void:
	if state.status == RoomState.Status.DEAD:
		_hero.knock_out()
	_show_watched(state)
	busy = false


## A backstabbed enemy drops as the hero arrives. One on spikes walks onto them first.
func _beat_enemy(piece: PieceView, tile: Vector2i, hero: Vector2i) -> void:
	if tile == hero:
		_remove_enemy(piece)
		return
	_tween.tween_property(piece, "position", _to_world(tile), STEP_TIME).set_delay(STEP_TIME)
	_tween.tween_callback(_remove_enemy.bind(piece)).set_delay(STEP_TIME * 2)


func _remove_enemy(piece: PieceView) -> void:
	piece.knock_out()
	var fade := piece.create_tween()
	fade.tween_interval(0.35)
	fade.tween_property(piece, "scale", Vector3.ONE * 0.01, 0.2)
	fade.tween_callback(piece.queue_free)


func _build_tiles(state: RoomState) -> void:
	for y in state.size.y:
		for x in state.size.x:
			var pos := Vector2i(x, y)
			var at := _to_world(pos)
			if state.walls.has(pos):
				_add_box(Vector3(0.96, 0.45, 0.96), WALL_COLOR, at + Vector3(0, 0.125, 0))
				continue
			var color := EXIT_COLOR if pos == state.exit else FLOOR_COLORS[(x + y) % 2]
			_add_box(Vector3(0.96, 0.2, 0.96), color, at + Vector3(0, -0.1, 0))
			if state.spikes.has(pos):
				_add_spikes(at, state.spikes_up())


func _add_spikes(at: Vector3, up: bool) -> void:
	_add_box(Vector3(0.8, 0.02, 0.8), WALL_COLOR, at)
	var holder := Node3D.new()
	holder.position = at + Vector3(0, 0.0 if up else SPIKES_DOWN, 0)
	_pieces.add_child(holder)
	_spikes.append(holder)
	for offset in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.1
		cone.height = 0.36
		var spike := MeshInstance3D.new()
		spike.mesh = cone
		spike.material_override = PieceView.matte(SPIKE_COLOR)
		spike.position = Vector3(offset.x * 0.23, 0.18, offset.y * 0.23)
		holder.add_child(spike)


func _add_box(size: Vector3, color: Color, at: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var box := MeshInstance3D.new()
	box.mesh = mesh
	box.material_override = PieceView.matte(color)
	box.position = at
	_pieces.add_child(box)


func _show_watched(state: RoomState) -> void:
	_clear_watched()
	if state.status != RoomState.Status.PLAYING:
		return
	var tiles := {}
	for enemy in state.enemies:
		for tile in Rules.watched_tiles(state, enemy):
			if tile == enemy.pos + enemy.facing:
				tiles[tile] = CAUGHT_COLOR
			else:
				tiles.get_or_add(tile, SEEN_COLOR)
	for tile: Vector2i in tiles:
		var mesh := PlaneMesh.new()
		mesh.size = Vector2(0.9, 0.9)
		var material := PieceView.matte(tiles[tile])
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var marker := MeshInstance3D.new()
		marker.mesh = mesh
		marker.material_override = material
		marker.position = _to_world(tile) + Vector3(0, 0.02, 0)
		_watched.add_child(marker)


func _clear_watched() -> void:
	for child in _watched.get_children():
		child.free()


func _to_world(pos: Vector2i) -> Vector3:
	return Vector3(pos.x - (_size.x - 1) / 2.0, 0, pos.y - (_size.y - 1) / 2.0)


## Keeps the whole room on screen, whatever the shape of the phone.
func _fit_camera() -> void:
	var window := get_viewport().get_visible_rect().size
	var wide := _size.x + 0.6
	# Room for the title above and the buttons below.
	var high := (_size.y * sin(deg_to_rad(55)) + 1.0) * 1.45
	_camera.size = maxf(wide, high * window.x / window.y)
