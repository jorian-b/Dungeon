class_name DungeonArt
extends RefCounted
## Builds the crypt around a room: floor, walls, torches and the dark doorway.

const FLOOR := Color("a3a7c4")
const FLOOR_DARK := Color("9297b8")
const WALL := Color("3f4468")
const CAP := Color("585f88")
const STONE := Color("a0a4b8")
const MOSS := Color("5fa58c")
const PIT := Color("2c2f55")
const WALL_TOP := 0.42
const BACK_TOP := 1.25
## How far the front of the doorway is behind the middle of its tile.
const DOOR_FRONT := -0.37

var _kit := MeshKit.new()
var _room: RoomState
var _random := RandomNumberGenerator.new()


## All of it is one mesh, apart from the torches.
static func build(room: RoomState) -> Node3D:
	return DungeonArt.new()._build(room)


static func make_spikes() -> Node3D:
	var kit := MeshKit.new()
	for offset in _spike_offsets():
		kit.cone(0.085, 0.0, 0.4, CharacterArt.STEEL, Vector3(offset.x, 0.18, offset.y), Vector3.ZERO, 0.35)
	return kit.build_node()


static func _spike_offsets() -> Array[Vector2]:
	return [Vector2(-0.23, -0.23), Vector2(0.23, -0.23), Vector2.ZERO,
		Vector2(-0.23, 0.23), Vector2(0.23, 0.23)]


func _build(room: RoomState) -> Node3D:
	_room = room
	var root := Node3D.new()
	_add_surroundings()
	for y in room.size.y:
		for x in room.size.x:
			var tile := Vector2i(x, y)
			_random.seed = hash(tile)
			var at := Vector3(x - (room.size.x - 1) / 2.0, 0, y - (room.size.y - 1) / 2.0)
			if room.walls.has(tile):
				_add_wall(tile, at)
			else:
				_add_floor(tile, at)
			if tile == room.exit:
				_add_doorway(at)
	root.add_child(_kit.build_node())
	_add_torches(root)
	return root


func _add_surroundings() -> void:
	var wide := float(_room.size.x)
	var deep := float(_room.size.y)
	_kit.box(Vector3(wide + 0.5, 0.3, deep + 0.5), 0.1, PIT, Vector3(0, -0.3, 0))
	for side in [-1, 1]:
		_kit.box(Vector3(0.22, 0.36, deep + 0.5), 0.07, CAP, Vector3(side * (wide / 2 + 0.14), -0.08, 0))
	_kit.box(Vector3(wide + 0.5, 0.36, 0.22), 0.07, CAP, Vector3(0, -0.08, deep / 2 + 0.14))
	var back := -deep / 2 - 0.17
	_kit.box(Vector3(wide + 0.5, BACK_TOP + 0.3, 0.3), 0.07, WALL.lightened(0.06),
		Vector3(0, (BACK_TOP - 0.3) / 2, back), Vector3.ZERO, 0.4)
	_kit.box(Vector3(wide + 0.54, 0.12, 0.36), 0.05, CAP, Vector3(0, BACK_TOP, back))
	_random.seed = 7
	_add_bricks(Vector3(0, 0, back + 0.15), wide + 0.4, BACK_TOP - 0.08)


func _add_floor(tile: Vector2i, at: Vector3) -> void:
	var color := FLOOR.lerp(FLOOR_DARK, 0.75 if (tile.x + tile.y) % 2 else 0.1)
	_kit.box(Vector3(0.95, 0.24, 0.95), 0.05, color.darkened(_random.randf() * 0.05),
		at + Vector3(0, -0.12, 0), Vector3.ZERO, 0.45)
	if _room.spikes.has(tile):
		_kit.box(Vector3(0.78, 0.03, 0.78), 0.015, PIT.lightened(0.12), at)
		for offset in _spike_offsets():
			_kit.cone(0.105, 0.105, 0.01, PIT.darkened(0.5), at + Vector3(offset.x, 0.016, offset.y))
		return
	if tile == _room.exit:
		return
	if _random.randf() < 0.25:
		_add_crack(at, color.darkened(0.25))
	if _random.randf() < 0.18:
		_add_moss(at + Vector3(_random.randf_range(-0.25, 0.25), 0, -0.36), 0.34)


func _add_crack(at: Vector3, color: Color) -> void:
	var from := at + Vector3(_random.randf_range(-0.3, 0.1), 0.0, -0.4)
	for i in 3:
		var to := from + Vector3(0.09 if i % 2 == 0 else -0.05, 0, 0.13)
		var step := to - from
		_kit.box(Vector3(0.02, 0.006, step.length() + 0.01), 0.002, color, (from + to) / 2,
			Vector3(0, atan2(step.x, step.z), 0), 0.0)
		from = to


func _add_moss(at: Vector3, width: float, clumps := 5) -> void:
	for i in clumps:
		var size := _random.randf_range(0.06, 0.09)
		_kit.ball(Vector3(size, size * 0.5, size * 0.75), MOSS.darkened(_random.randf() * 0.15),
			at + Vector3((i / (clumps - 1.0) - 0.5) * width, 0, _random.randf_range(-0.03, 0.03)))


func _add_wall(tile: Vector2i, at: Vector3) -> void:
	_kit.box(Vector3(0.98, WALL_TOP + 0.2, 0.96), 0.04, WALL,
		at + Vector3(0, (WALL_TOP - 0.2) / 2, 0), Vector3.ZERO, 0.4)
	_kit.box(Vector3(0.99, 0.12, 0.98), 0.05, CAP.darkened(_random.randf() * 0.06),
		at + Vector3(0, WALL_TOP, 0), Vector3.ZERO, 0.3)
	_kit.box(Vector3(0.82, 0.04, 0.8), 0.018, CAP.lightened(0.05 + _random.randf() * 0.05),
		at + Vector3(0, WALL_TOP + 0.06, 0), Vector3.ZERO, 0.2)
	if _room.walls.has(tile + Vector2i.DOWN):
		return
	_add_bricks(at + Vector3(0, 0, 0.48), 0.94, WALL_TOP - 0.06)
	if _random.randf() < 0.35:
		_add_moss(at + Vector3(0, WALL_TOP + 0.05, 0.42), 0.8, 9)


func _add_bricks(at: Vector3, width: float, top: float) -> void:
	var rows := roundi(top / 0.17)
	var high := top / rows
	for row in rows:
		var x := -width / 2 - (0.14 if row % 2 else 0.0)
		while x < width / 2 - 0.02:
			var left := maxf(x, -width / 2)
			var right := minf(x + 0.3, width / 2)
			x += 0.3
			if right - left < 0.08:
				continue
			_kit.box(Vector3(right - left - 0.025, high - 0.025, 0.05), 0.02,
				WALL.lightened(_random.randf_range(0.07, 0.15)),
				at + Vector3((left + right) / 2, (row + 0.5) * high, 0))


## A stone arch with nothing but darkness inside. The hero walks into it to leave.
func _add_doorway(at: Vector3) -> void:
	var spring := 0.8
	var front := at + Vector3(0, 0, DOOR_FRONT)
	var depth := 0.4
	var body := STONE.darkened(0.42)
	var middle := front + Vector3(0, 0, -depth / 2 - 0.04)
	_kit.box(Vector3(0.94, spring + 0.1, depth), 0.04, body, middle + Vector3(0, spring / 2 - 0.05, 0))
	_kit.cone(0.47, 0.47, depth, body, middle + Vector3(0, spring, 0), Vector3(PI / 2, 0, 0))
	var dark := Color.BLACK
	_kit.box(Vector3(0.56, spring, 0.03), 0.005, dark, front + Vector3(0, spring / 2, -0.02), Vector3.ZERO, 0.0)
	_kit.cone(0.28, 0.28, 0.03, dark, front + Vector3(0, spring, -0.02), Vector3(PI / 2, 0, 0), 0.0)
	for i in 7:
		var angle := PI * (i + 0.5) / 7
		var key := i == 3
		_kit.box(Vector3(0.17, 0.2 if not key else 0.25, 0.14), 0.035,
			STONE.lightened(0.18 if key else _random.randf() * 0.08),
			front + Vector3(-cos(angle) * 0.375, spring + sin(angle) * 0.375, 0),
			Vector3(0, 0, PI / 2 - angle), 0.15)
	for side in [-1, 1]:
		for i in 3:
			_kit.box(Vector3(0.19, spring / 3 - 0.015, 0.14), 0.035, STONE.lightened(_random.randf() * 0.08),
				front + Vector3(side * 0.375, spring * (i + 0.5) / 3, 0), Vector3.ZERO, 0.15)
	# Worn steps that get darker towards the inside.
	for i in 3:
		_kit.box(Vector3(0.72 - i * 0.07, 0.03, 0.13), 0.012, STONE.darkened(0.12 + i * 0.27),
			at + Vector3(0, 0.012, 0.08 - i * 0.14), Vector3.ZERO, 0.0)


## One on each side of the doorway, where there is room.
func _add_torches(root: Node3D) -> void:
	var half := (_room.size.x - 1) / 2.0
	for side in [-1, 1]:
		var x: float = _room.exit.x - half + side
		if absf(x) > half:
			continue
		var torch := Torch.new()
		torch.position = Vector3(x, 0.85, -_room.size.y / 2.0 + 0.02)
		root.add_child(torch)
