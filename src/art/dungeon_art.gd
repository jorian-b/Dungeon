class_name DungeonArt
extends RefCounted
## Builds the crypt around a room: floor, walls, torches and the dark doorway.

const FLOOR := Color("a3a7c4")
## In a room that the lava only half covers, the tiles this close to the entrance are still of stone.
const STONE_STEPS := 3
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const FLOOR_DARK := Color("9297b8")
const WALL := Color("3f4468")
const CAP := Color("585f88")
const STONE := Color("a0a4b8")
## The floor of the exit tile and the posts on it, paler than any other floor.
const DOORSTEP := Color("b4b7c6")
## How high the round doorstep of a level exit lies, and how far it reaches from the doorway.
const DOORSTEP_TOP := 0.066
const DOORSTEP_REACH := 0.46
## The second step lies on the first and reaches less far.
const DOORSTEP_UPPER_REACH := 0.33
## How far the posts of the exit stand from the middle of its tile: in its two front corners.
const POST_OUT := Vector2(0.41, 0.4)
const POST_TOP := 0.415
const MOSS := Color("5fa58c")
const PIT := Color("2c2f55")
## The lighter slab that lies on every capstone.
const SLAB := Color(CAP.r * 0.925 + 0.075, CAP.g * 0.925 + 0.075, CAP.b * 0.925 + 0.075)
## The outer wall at the sides and the front: how far it stands from the tiles and how thick it
## is. And how far a wall tile next to an outer wall reaches into it.
const RIM_IN := 0.03
const RIM_WIDE := 0.22
const WALL_INTO := 0.06
## How far the lighter slab on the outer wall stays from its edges.
const RIM_EDGE := 0.05
const STONE_SHADER := preload("res://src/art/stone.gdshader")
const GEYSER_GLOW_SHADER := preload("res://src/art/geyser_glow.gdshader")
const GEYSER_SMOKE_SHADER := preload("res://src/art/geyser_smoke.gdshader")
const GEYSER_SHADER := preload("res://src/art/geyser.gdshader")
const MAGMA_SHADER := preload("res://src/art/magma.gdshader")
const FLOOD_SHADER := preload("res://src/art/flood.gdshader")
const SCORCH_SHADER := preload("res://src/art/scorch.gdshader")
const STONE_PATCHES := preload("res://src/art/stone_patches.png")
## Pixels of the picture of the scorch for each tile.
const SCORCH_FINE := 96
const GLOW_SHADER := preload("res://src/art/heat_glow.gdshader")
## What the light of the lava does to the colour of the stone, by how hot the room is.
const HEAT_TINT := Vector3(0.78, 0.55, 0.46)
## How high the outer wall at the sides and the front is: low, as a wall inside the room.
const WALL_TOP := LOW_TOP
## How high a wall inside the room is, and a low wall between tiles: you see over it.
const LOW_TOP := 0.42
## How high the spikes of a gate reach. Well above the timed ones, so you see that they shut the way.
const GATE_TOP := 0.72
## How far under the floor the lava is, that stands for spikes on the floor of hardened lava, while its vent is black.
const BURST_TALL := 0.42
## How high it bursts: a small spurt, because a step on lava is deadly anyway. The big one is the gate.
const BURST_HIGH := 0.55
const GUSH_HIGH := 1.15
const DROP := 0.034
const BUBBLE := 0.05
## How wide its vent is, from the middle.
const VENT := 0.14
## And that of the geyser that is a gate.
const GATE_VENT := 0.32
## How far above the floor the lava lies in a vent.
const VENT_LEVEL := 0.02
const IRON := Color("6f7694")
## The slab of volcanic stone that is a plate where the lava has hardened: lighter than the floor, so that it stands out.
const SLAB_STONE := Color("7d6d72")
## How far it lies above a plate of cut stone, so that lava never covers it, not even when it is pressed.
const SLAB_FLOATS := 0.05
## How high the lava stands that it pushes out.
const FLOOD_TOP := 0.02
## Its outline.
const PLATE_OUTLINE: Array[Vector2] = [Vector2(-0.31, -0.30), Vector2(-0.10, -0.36), Vector2(0.14, -0.33), Vector2(0.33, -0.29),
	Vector2(0.37, -0.05), Vector2(0.33, 0.21), Vector2(0.20, 0.35), Vector2(-0.04, 0.32), Vector2(-0.27, 0.34),
	Vector2(-0.36, 0.12), Vector2(-0.33, -0.09)]
## How far from the middle of its tile the gate of a boss stands: at the edge you come from.
const BARS_OUT := 0.36
const BACK_TOP := 1.25
## How far the front of the doorway is behind the middle of its tile.
const DOOR_FRONT := -0.37
const DOOR_BACK := -0.95
## Half the width of the stairs, and where the arch starts to curve.
const STAIR_HALF := 0.3
## Half the gap in the outer wall where the hero comes in: the path has no walls of its own, so the
## outer wall ends right beside it. Its capstone reaches a little past this.
const WAY_IN_HALF := STAIR_HALF + 0.11
const SPRING := 0.8
const STEPS := 7
## What the entrance stairs fade into as they climb out of the light.
const VOID := Color("1a1830")
const ENTRANCE_STEPS := 5
## How much of the way in is seen before it is as dark as what lies around the room.
const ENTRANCE_SHOWN := 0.4
## How much higher each step of entrance stairs is than the one before it, away from the room.
const ENTRANCE_RISE := 0.07
## The flagstones of a level way out.
const PASSAGE_FLAGS := 16
## How high the way in lies: just over the rim around the room.
const SILL := 0.11

## The camera never turns, so what faces away from it is left out of the room.
const TO_CAMERA := Vector3(0, 0.8191520, 0.5735764)

var _kit := MeshKit.new()
## What is still to be built, in order, and the stone that is there already.
var _to_do: Array[Callable] = []
var _stonework := MeshKit.new()
var _room: RoomState
var _critters: CritterPlan
## Moss is a few pixels wide, so it is rounded off roughly: a room with a lot of moss
## stays cheap to draw.
const MOSS_SEGMENTS := 10

var _random := RandomNumberGenerator.new()
## The colour of the floor tile that was added last.
var _tile_color := FLOOR
## How many steps every tile is from the entrance, once that is needed.
var _from_entrance: Dictionary[Vector2i, int] = {}
var _look := 0
## Whether the way out goes down to the next floor. Otherwise the next room is on the same floor,
## and the way out is level.
var _stairs_down := false
var _stairs_in := false
## Null, or the meshes of an earlier build of this room: {key, mesh} by tile, and "around".
var _pieces: Variant = null
var _heat := 0.0
## Where the stone glows on the floor: smoke and sparks rise there.
var _vents := PackedVector3Array()
## Where the first tile of the room is. A room of another size has it somewhere else, and what does
## not go by the size is laid out from here, so that it stays the same.
var _corner := Vector3.ZERO
var _engravings: Array = []
## The tiles they lie on.
var _engraved := {}
static var _stone: ShaderMaterial
static var _fading_stone: ShaderMaterial
static var _stone_look := 0
static var _stone_size := Vector2i.ZERO


## Which way out of the room the entrance leads from the hero's tile, or ZERO if the hero does
## not start at an edge. In a corner it is the front or a side: the back wall, where the way out
## usually is, comes last, and the way in there is an arch of its own.
static func entrance_side(room: RoomState) -> Vector2i:
	if room.hero.y == room.size.y - 1:
		return Vector2i.DOWN
	if room.hero.x == 0:
		return Vector2i.LEFT
	if room.hero.x == room.size.x - 1:
		return Vector2i.RIGHT
	if room.hero.y == 0:
		return Vector2i.UP
	return Vector2i.ZERO


## Which way the exit stairs turn: 0 when they run straight down from the room. When the tile in
## front of the exit is shut and only one side is open, the hero comes in from that side, so the
## stairs start there and turn a quarter to go down through the arch: -1 from the left, 1 from
## the right.
static func exit_turn(room: RoomState) -> int:
	if _is_open(room, room.exit + Vector2i.DOWN):
		return 0
	var left := _is_open(room, room.exit + Vector2i.LEFT)
	var right := _is_open(room, room.exit + Vector2i.RIGHT)
	if left == right:
		return 0
	return -1 if left else 1


## All of it is one mesh, apart from the torches. Give it the room as it is at the start, because
## the entrance is built where the hero stands. Only the last room of a floor, its boss, has
## stairs down.
## With `pieces`, every tile is a mesh of its own, kept there between calls: a room that is built
## again after a small change only makes anew what changed. For a room that is being drawn. Give
## such a room a `look` of its own too, or every wall you add shuffles the cracks of all the rest.
## With `stairs_in` the hero came down from another floor, or from outside: stairs lead down to
## where it stands. Otherwise the way in is level.
## `engravings` is what is cut into the stone, as in Tutorial.ENGRAVINGS. Nothing lies or grows on that.
## `heat` is how close the lava is, from 0 for a cool crypt to 1 for a room that burns. In between, the stone is a
## little warmer, there is less moss, and fire shows in a few joints of the floor.
static func build(room: RoomState, stairs_down := false, own_look: Variant = null, pieces: Variant = null,
		stairs_in := false, engravings: Array = [], heat := 0.0) -> Node3D:
	return begin(room, stairs_down, own_look, pieces, stairs_in, engravings, heat).finish()


## The same, but bit by bit: call `step` when there is time for it, and `finish` when the room is
## needed. A phone takes a tenth of a second for a whole room.
static func begin(room: RoomState, stairs_down := false, own_look: Variant = null, pieces: Variant = null,
		stairs_in := false, engravings: Array = [], heat := 0.0) -> DungeonArt:
	var art := DungeonArt.new()
	art._heat = heat
	art._engravings = engravings
	for engraving: Dictionary in engravings:
		for tile in engraved_tiles(engraving):
			art._engraved[tile] = true
	art._stairs_down = stairs_down
	art._stairs_in = stairs_in
	art._look = look(room) if own_look == null else own_look
	art._pieces = pieces
	art._room = room
	art._corner = CritterPlan.tile_center(Vector2i.ZERO, room.size)
	art._critters = CritterPlan.make(room, art._engraved, art._on_lava())
	if pieces == null:
		art._to_do.append_array(art._surroundings())
		for y in room.size.y:
			for x in room.size.x:
				art._to_do.append(art._add_tile.bind(Vector2i(x, y)))
		art._to_do.append(art._add_entrance)
	return art


## Builds one more bit of the stone, if there is any left to do.
func step() -> void:
	if _to_do.is_empty():
		return
	_kit = MeshKit.new()
	(_to_do.pop_front() as Callable).call()
	_stonework.add_visible(_kit, TO_CAMERA)


## One part of a room on its own, as the room would show it, for a picture: "." a tile of floor,
## "#" a wall, "E" the way out, "x" "=" and "o" what lies in the floor under spikes, a gate and a
## plate.
static func make_sample(symbol: String) -> Node3D:
	var art := DungeonArt.new()
	art._room = RoomState.new()
	# A tile in the middle of a room: at an edge a wall is as high as the back wall and has no front.
	art._room.size = Vector2i(3, 3)
	art._critters = CritterPlan.new()
	art._random.seed = hash(["sample", symbol])
	match symbol:
		"#":
			art._room.walls[Vector2i.ONE] = true
			art._add_wall(Vector2i.ONE, Vector3.ZERO)
		"E":
			art._add_doorway(Vector3.ZERO, false)
		"x":
			art._add_spike_plate(Vector3.ZERO)
		"=":
			art._add_gate_slab(Vector3.ZERO, FLOOR)
		"o":
			art._add_plate_slot(Vector3.ZERO, FLOOR)
		_:
			art._add_floor(Vector2i.ZERO, Vector3.ZERO)
	return art._kit.build_node()


## Half the thickness of a low wall between tiles, and of its capstone.
const FENCE_HALF := 0.08
const FENCE_CAP_HALF := 0.13
## How far a low wall reaches into a wall tile or the edge of the room that it ends against.
const FENCE_BUTT := 0.03
## How far the slab of a low wall reaches into a wall it ends at, to meet the slab there.
const FENCE_INTO := 0.14
## How far a low wall moves aside to line up with a wall tile it ends against: until the edges
## of their capstones are one line.
const FENCE_SHIFT := FENCE_CAP_HALF + 0.005
## How an end of a low wall finishes: on its own, round a corner with another one, or against stone.
enum FenceEnd { FREE, JOINED, BUTTED, CORNER_FRONT, CORNER_BACK }


## The meshes of what a room has several of. They never change, so every room shows the same ones.
static var _made: Dictionary[Array, Mesh] = {}


static func _made_once(key: Array, kit: MeshKit) -> Mesh:
	_made[key] = kit.build()
	return _made[key]


## The dark slot in the floor that a gate between two tiles comes out of.
static func make_fence_slot() -> Node3D:
	if _made.has(["fence slot"]):
		return MeshKit.node_of(_made[["fence slot"]])
	var kit := MeshKit.new()
	kit.box(Vector3(0.96, 0.02, 0.16), 0.01, PIT, Vector3(0, 0.012, 0), Vector3.ZERO, 0.0)
	return MeshKit.node_of(_made_once(["fence slot"], kit))


## A straight row of low walls between tiles, drawn as one wall.
class FenceRun:
	## Its edges in order, as RoomState.between names them.
	var edges: Array[Vector3i] = []
	## True if it runs from top to bottom, false from left to right.
	var down := false
	## Its first corner, counted in tiles from the top left of the room.
	var from := Vector2i.ZERO
	## How it finishes at its first and its last corner.
	var start := FenceEnd.FREE
	var end := FenceEnd.FREE
	## How far it stands from the line between the tiles, to the front as it is built: it moves
	## aside so that its edge runs on from the edge of a wall tile it ends against.
	var shift := 0.0
	## How much further it runs at its first and its last corner, to meet a low wall across it that
	## has moved aside. Less than nothing if that one came closer.
	var start_more := 0.0
	var end_more := 0.0


## The low walls between tiles, as straight runs. A low wall along a wall tile is left out: the
## tile already stands there.
static func fence_runs(room: RoomState) -> Array[FenceRun]:
	var shown := {}
	for edge: Vector3i in room.fences:
		var tile := Vector2i(edge.x, edge.y)
		if not room.walls.has(tile) and not room.walls.has(tile + (Vector2i.RIGHT if edge.z == 0 else Vector2i.DOWN)):
			shown[edge] = true
	var runs: Array[FenceRun] = []
	for edge: Vector3i in shown:
		var run := FenceRun.new()
		run.down = edge.z == 0
		var along := Vector2i.DOWN if run.down else Vector2i.RIGHT
		var step := Vector3i(along.x, along.y, 0)
		if shown.has(edge - step):
			continue
		while shown.has(edge + step * run.edges.size()):
			run.edges.append(edge + step * run.edges.size())
		run.from = Vector2i(edge.x, edge.y) + Vector2i(along.y, along.x)
		run.start = _fence_end(room, shown, run.from, -along)
		run.end = _fence_end(room, shown, run.from + along * run.edges.size(), along)
		for finish: FenceEnd in [run.start, run.end]:
			if finish == FenceEnd.CORNER_FRONT:
				run.shift += FENCE_SHIFT
			elif finish == FenceEnd.CORNER_BACK:
				run.shift -= FENCE_SHIFT
		# With a wall tile on either side, one at each end, it stays in the middle.
		run.shift = clampf(run.shift, -FENCE_SHIFT, FENCE_SHIFT)
		runs.append(run)
	# One that ends at a low wall across it goes as far as where that one stands.
	var by_edge := {}
	for run in runs:
		for edge in run.edges:
			by_edge[edge] = run
	for run in runs:
		var along := Vector2i.DOWN if run.down else Vector2i.RIGHT
		for at_end in [false, true]:
			if (run.end if at_end else run.start) != FenceEnd.JOINED:
				continue
			var corner := run.from + (along * run.edges.size() if at_end else Vector2i.ZERO)
			var before := corner - Vector2i.ONE
			var more := -INF
			for edge: Vector3i in [Vector3i(before.x, before.y, 1 if run.down else 0),
					Vector3i(before.x + along.y, before.y + along.x, 1 if run.down else 0)]:
				if by_edge.has(edge):
					# A run from left to right moves to the front, one that runs down to the left.
					var across: FenceRun = by_edge[edge]
					var moved := across.shift if run.down else -across.shift
					more = maxf(more, moved if at_end else -moved)
			if at_end:
				run.end_more = more
			else:
				run.start_more = more
	return runs


## How a low wall that runs `along` finishes at this corner between the tiles.
static func _fence_end(room: RoomState, shown: Dictionary, corner: Vector2i, along: Vector2i) -> FenceEnd:
	# The tile up and to the left of the corner, and the two edges that cross the wall here: the
	# ones under that tile and its neighbour for a wall that runs down, else the ones to their right.
	var before := corner - Vector2i.ONE
	var side := Vector2i(along.y, along.x).abs()
	var crossing := 1 if along.x == 0 else 0
	if shown.has(Vector3i(before.x, before.y, crossing)) or shown.has(Vector3i(before.x + side.x, before.y + side.y, crossing)):
		return FenceEnd.JOINED
	# The two tiles past the end. A corner is the top left of the tile down and to the right of
	# it, so heading left or up they lie one back.
	var ahead := corner + Vector2i(mini(along.x, 0), mini(along.y, 0))
	var closed := int(not _is_open(room, ahead)) + int(not _is_open(room, ahead - side))
	if closed == 2:
		return FenceEnd.BUTTED
	if closed == 0:
		return FenceEnd.FREE
	# Half against the corner of a wall tile and half past it. The tile `ahead` lies below a wall
	# that runs across and to the right of one that runs down: in front of it as it is built, or
	# behind it.
	var in_front := _is_open(room, ahead) == (along.x == 0)
	return FenceEnd.CORNER_FRONT if in_front else FenceEnd.CORNER_BACK


## Floor or anything else you could stand on: inside the room and not a wall.
static func _is_open(room: RoomState, tile: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, room.size).has_point(tile) and not room.walls.has(tile)


## A low wall between tiles, `length` tiles long from left to right around the middle. Built like
## the walls of the room and as high: bricks on both faces, under a capstone. Where two meet they
## run through each other, so every layer has one colour and a corner closes by itself.
## `lined` says that the run is moved aside to line up with the wall tile at its corner, and
## `start_more` and `end_more` how much further it runs to meet a low wall across it.
static func make_fence_wall(length := 1, start := FenceEnd.FREE, end := FenceEnd.FREE, lined := false,
		start_more := 0.0, end_more := 0.0) -> Node3D:
	var key := ["fence", length, start, end, lined, start_more, end_more]
	if _made.has(key):
		return MeshKit.node_of(_made[key])
	var art := DungeonArt.new()
	# Where a layer lies along the wall, as its width and its middle: `half` as thick, and `short`
	# of a free end.
	var corners := [FenceEnd.CORNER_FRONT, FenceEnd.CORNER_BACK]
	var span := func(half: float, short: float, deep := FENCE_BUTT) -> Vector2:
		var reach := func(finish: FenceEnd, more: float) -> float:
			if finish == FenceEnd.JOINED:
				return half + more
			# Moved aside it stands wholly against the wall tile, and goes into it.
			if finish == FenceEnd.BUTTED or (lined and finish in corners):
				return deep
			return -short if finish == FenceEnd.FREE else FENCE_BUTT
		var left: float = length / 2.0 + reach.call(start, start_more)
		var right: float = length / 2.0 + reach.call(end, end_more)
		return Vector2(left + right, (right - left) / 2)
	var body: Vector2 = span.call(FENCE_HALF, 0.0)
	art._kit.box(Vector3(body.x, LOW_TOP, FENCE_HALF * 2), 0.02, WALL, Vector3(body.y, LOW_TOP / 2, 0), Vector3.ZERO, 0.4)
	for face: float in [-FENCE_HALF, FENCE_HALF]:
		art._add_bricks(Vector3(body.y, 0, face), body.x, LOW_TOP - 0.06)
	var color := CAP.darkened(0.03)
	var cap: Vector2 = span.call(FENCE_CAP_HALF, -0.01, 0.1)
	art._kit.box(Vector3(cap.x, 0.12, FENCE_CAP_HALF * 2), 0.03, color, Vector3(cap.y, LOW_TOP, 0), Vector3.ZERO, 0.3)
	# The slab runs on into that of the wall it ends at: the two are as high, and one stone.
	var slab: Vector2 = span.call(FENCE_HALF, 0.05, FENCE_INTO)
	art._kit.box(Vector3(slab.x, 0.04, FENCE_HALF * 2), 0.018, SLAB, Vector3(slab.y, LOW_TOP + 0.06, 0), Vector3.ZERO, 0.2)
	if not lined:
		# Half past the corner of a wall tile, it turns in over that tile's rim.
		var ends: Array[FenceEnd] = [start, end]
		for i in 2:
			if ends[i] in corners:
				var x := (i * 2 - 1) * (length / 2.0 + FENCE_INTO / 2)
				var z := 0.065 if ends[i] == FenceEnd.CORNER_FRONT else -0.065
				art._kit.box(Vector3(FENCE_INTO + 0.04, 0.04, 0.13), 0.018, SLAB, Vector3(x, LOW_TOP + 0.06, z), Vector3.ZERO, 0.2)
	return MeshKit.node_of(_made_once(key, art._kit))


## A row of spikes between two tiles, that sinks away like a gate. It runs from left to right, for
## the edge between a tile and the one below it.
static func make_fence_gate() -> Node3D:
	if _made.has(["fence gate"]):
		return MeshKit.node_of(_made[["fence gate"]])
	var kit := MeshKit.new()
	for i in 4:
		var along := -0.36 + i * 0.24
		kit.cone(0.07, 0.055, GATE_TOP - 0.24, IRON, Vector3(along, (GATE_TOP - 0.24) / 2, 0), Vector3.ZERO, 0.45)
		kit.cone(0.055, 0.0, 0.2, CharacterArt.STEEL, Vector3(along, GATE_TOP - 0.14, 0), Vector3.ZERO, 0.2)
	return MeshKit.node_of(_made_once(["fence gate"], kit))


## With `lava`, as on the floor where the lava has hardened: a vent that lava bursts out of.
static func make_spikes(lava := false) -> Node3D:
	if lava:
		return _make_geyser(false, BURST_TALL, BURST_HIGH, 0.115)
	if _made.has(["spikes"]):
		return MeshKit.node_of(_made[["spikes"]])
	var kit := MeshKit.new()
	for offset in _spike_offsets():
		kit.cone(0.085, 0.0, 0.4, CharacterArt.STEEL, Vector3(offset.x, 0.18, offset.y), Vector3.ZERO, 0.35)
	return MeshKit.node_of(_made_once(["spikes"], kit))


## What the lava of a geyser is made of: the shader tells the parts apart by their blue, and moves them.
static func _geyser_parts(big: bool, high: float, wide: float) -> MeshKit:
	var kit := MeshKit.new()
	var vent := GATE_VENT if big else VENT
	kit.cone(vent, vent, 0.01, Color(0, 0, 0.5), Vector3(0, VENT_LEVEL, 0), Vector3.ZERO, 0.0)
	if not big:
		for i in 5:
			kit.ball(Vector3.ONE * BUBBLE, Color(i / 5.0, fposmod(i * 0.382, 1.0), 0.7), Vector3(0, VENT_LEVEL, 0), Vector3.ZERO, 0.0, 12)
		# Cracks in the tile around it, out from under the rocks to the edge.
		for i in 8:
			var way := Vector2.from_angle(TAU * (i + 0.5 + 0.25 * sin(i * 2.3)) / 8)
			var far := (0.45 - 0.09 * (i % 2)) / maxf(absf(way.x), absf(way.y))
			var path := PackedVector3Array()
			for k in 5:
				var at := way * lerpf(0.16, far * 0.85, k / 4.0) + way.orthogonal() * 0.035 * sin(i * 3.1 + k * 2.4)
				path.append(Vector3(at.x, 0.006, at.y))
			var tint := PackedColorArray()
			tint.resize(5)
			tint.fill(Color(0, 0, 0.3))
			kit.ribbon(path, PackedFloat32Array([0.017, 0.016, 0.012, 0.009, 0.0]), Vector3.UP, tint, tint)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 10:
		var part := i / 9.0
		path.append(Vector3(0, high * part, 0))
		radii.append(wide * lerpf(1.08, 0.85, part))
	kit.sleeve(path, radii, Color(0, 0, 0), 32)
	var drops := 26 if big else 12
	for i in drops:
		kit.ball(Vector3.ONE * DROP, Color(i / float(drops), fposmod(i * 0.382, 1.0), 1.0), Vector3.ZERO, Vector3.ZERO, 0.0, 8)
	return kit


static func _make_geyser(big: bool, tall: float, high: float, wide: float) -> MeshInstance3D:
	var key := ["geyser", big]
	var node := MeshKit.node_of(_made[key] if _made.has(key) else _made_once(key, _geyser_parts(big, high, wide)))
	var material := ShaderMaterial.new()
	material.shader = GEYSER_SHADER
	for part: Array in [["tall", tall], ["high", high], ["wide", wide], ["level", VENT_LEVEL], ["vent", GATE_VENT if big else VENT], ["drop", DROP], ["bubble", BUBBLE], ["spread", 0.45 if big else 0.26]]:
		material.set_shader_parameter(part[0], part[1])
	node.material_override = material
	# The shader moves it away from where the mesh is.
	node.custom_aabb = AABB(Vector3(-0.9, -0.2, -0.9), Vector3(1.8, 3.0, 1.8))
	var light := ShaderMaterial.new()
	light.shader = GEYSER_GLOW_SHADER
	light.set_shader_parameter("tall", tall)
	# Under the signs on the floor.
	light.render_priority = MeshKit.DRAWN_FIRST - 1
	var glow := _flat_square(2.4 if big else 1.5, light)
	glow.custom_aabb = AABB(Vector3(-1.2, -0.2, -1.2), Vector3(2.4, 1.4, 2.4))
	node.add_child(glow)
	node.add_child(_make_smoke(tall, high))
	return node


## Whether this is lava that shoots up, and so has a pace of its own.
static func is_geyser(thing: Node3D) -> bool:
	var material := (thing as MeshInstance3D).material_override as ShaderMaterial if thing is MeshInstance3D else null
	return material != null and material.shader == GEYSER_SHADER


static func _make_smoke(tall: float, high: float) -> MeshInstance3D:
	if not _made.has(["smoke"]):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 3:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				tool.set_color(Color(i / 3.0, 0, 0))
				tool.set_uv(corner)
				tool.add_vertex(Vector3.ZERO)
		_made[["smoke"]] = tool.commit()
	var smoke := MeshInstance3D.new()
	smoke.mesh = _made[["smoke"]]
	var material := ShaderMaterial.new()
	material.shader = GEYSER_SMOKE_SHADER
	material.set_shader_parameter("tall", tall)
	material.set_shader_parameter("high", high)
	smoke.material_override = material
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.custom_aabb = AABB(Vector3(-0.5, -0.2, -0.5), Vector3(1, 2.6, 1))
	return smoke


## A stone panel that stands a little above the floor, until someone steps on it.
## With `lava`, a cracked slab of volcanic stone.
static func make_plate(lava := false) -> Node3D:
	var kit := MeshKit.new()
	if lava:
		_add_plate_slab(kit)
	else:
		kit.box(Vector3(0.68, 0.12, 0.68), 0.025, FLOOR.lightened(0.12), Vector3(0, -0.06, 0), Vector3.ZERO, 0.45)
	var node := kit.build_node()
	# Its own, because it goes darker when it is pressed.
	node.material_override = MeshKit.solid_material().duplicate()
	return node


## A heavy slab of volcanic stone, rough at its edge and cracked right through: three pieces that no longer lie quite level.
static func _add_plate_slab(kit: MeshKit) -> void:
	kit.prism(PackedVector2Array(PLATE_OUTLINE), SLAB_FLOATS - 0.035, -0.12, SLAB_STONE.darkened(0.55), Vector3.ZERO, 0.3)
	var crack: Array[Vector2] = [Vector2(-0.09, -0.17), Vector2(0.03, -0.02), Vector2(0.10, 0.16)]
	var branch := Vector2(-0.16, 0.05)
	var pieces: Array[PackedVector2Array] = [
		PackedVector2Array([PLATE_OUTLINE[1], PLATE_OUTLINE[2], PLATE_OUTLINE[3], PLATE_OUTLINE[4], PLATE_OUTLINE[5], PLATE_OUTLINE[6], crack[2], crack[1], crack[0]]),
		PackedVector2Array([PLATE_OUTLINE[6], PLATE_OUTLINE[7], PLATE_OUTLINE[8], PLATE_OUTLINE[9], branch, crack[1], crack[2]]),
		PackedVector2Array([PLATE_OUTLINE[9], PLATE_OUTLINE[10], PLATE_OUTLINE[0], PLATE_OUTLINE[1], crack[0], crack[1], branch]),
	]
	var tops := [SLAB_FLOATS, SLAB_FLOATS - 0.012, SLAB_FLOATS - 0.004]
	for i in pieces.size():
		var middle := Vector2.ZERO
		for corner in pieces[i]:
			middle += corner / pieces[i].size()
		var color := SLAB_STONE.lightened(0.05 * i)
		# A worn edge: the top is a little smaller and lighter than what is under it.
		for layer: Array in [[0.955, -0.016, color.darkened(0.2)], [0.89, 0.0, color]]:
			var outline := PackedVector2Array()
			for corner in pieces[i]:
				outline.append(middle + (corner - middle) * float(layer[0]))
			kit.prism(outline, tops[i] + layer[1], tops[i] + layer[1] - 0.05, layer[2], Vector3.ZERO, 0.3)
	# The holes that gas left in it.
	for hole: Vector3 in [Vector3(0.17, -0.2, 0.024), Vector3(0.23, -0.13, 0.014), Vector3(0.21, 0.04, 0.02), Vector3(-0.23, -0.1, 0.022),
			Vector3(-0.17, -0.17, 0.013), Vector3(-0.1, 0.2, 0.022), Vector3(-0.19, 0.16, 0.014), Vector3(0.09, -0.12, 0.013)]:
		kit.cone(hole.z, hole.z, 0.004, SLAB_STONE.darkened(0.45), Vector3(hole.x, SLAB_FLOATS, hole.y), Vector3.ZERO, 0.0)


static var _magma: ShaderMaterial
static var _cool_magma: ShaderMaterial


## The lava in a tile, which the crust lies on, and the light it throws on the floor around it. That is its only
## child: how strong it is, is the "strength" of its material.
static func make_magma() -> MeshInstance3D:
	if _magma == null:
		_magma = ShaderMaterial.new()
		_magma.shader = MAGMA_SHADER
	# As far as the tiles around it, so that it runs on under them and has no edge of its own.
	var lava := _flat_square(1.05, _magma)
	lava.position.y = CrustArt.LAVA_TOP
	var light := ShaderMaterial.new()
	light.shader = GLOW_SHADER
	# Under the signs on the floor.
	light.render_priority = MeshKit.DRAWN_FIRST - 1
	var glow := _flat_square(2.0, light)
	glow.position.y = 0.022 - CrustArt.LAVA_TOP
	lava.add_child(glow)
	return lava


## The lava under all of the floor, of a room this many tiles wide and high. It shows in the joints. Under
## solid tiles it is cooler than round those that can break: they have to stand out.
static func make_lava_sheet(size: Vector2i) -> MeshInstance3D:
	if _cool_magma == null:
		_cool_magma = ShaderMaterial.new()
		_cool_magma.shader = MAGMA_SHADER
		for part: Array in [["deep", Color(0.36, 0.09, 0.06)], ["plain", Color(0.52, 0.16, 0.07)], ["hot", Color(0.70, 0.27, 0.09)]]:
			_cool_magma.set_shader_parameter(part[0], part[1])
	var sheet := _flat_square(1.0, _cool_magma)
	sheet.mesh.size = Vector2(size)
	sheet.position.y = CrustArt.LAVA_TOP - 0.002
	return sheet


## The lava that a slab pushes out over its tile. How far it has run is the "spread" of its material.
static func make_flood() -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = FLOOD_SHADER
	# Under the signs on the floor.
	material.render_priority = MeshKit.DRAWN_FIRST - 1
	var flood := _flat_square(1.0, material)
	flood.position.y = FLOOD_TOP
	return flood


static func _flat_square(wide: float, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * wide
	node.mesh = plane
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Tall spikes, close together, that shut the tile until they sink into the floor.
## With `lava`, a geyser.
static func make_gate(lava := false) -> Node3D:
	if lava:
		return _make_geyser(true, GATE_TOP, GUSH_HIGH, 0.27)
	if _made.has(["gate"]):
		return MeshKit.node_of(_made[["gate"]])
	var kit := MeshKit.new()
	for offset in _gate_offsets():
		kit.cone(0.1, 0.075, GATE_TOP - 0.24, IRON, Vector3(offset.x, (GATE_TOP - 0.24) / 2, offset.y), Vector3.ZERO, 0.45)
		kit.cone(0.075, 0.0, 0.24, CharacterArt.STEEL, Vector3(offset.x, GATE_TOP - 0.12, offset.y), Vector3.ZERO, 0.2)
	return MeshKit.node_of(_made_once(["gate"], kit))


## What is left of a gate that came up under the Warden: stumps, bent and snapped, too low to stop
## anyone.
static func make_broken_gate() -> Node3D:
	if _made.has(["broken gate"]):
		return MeshKit.node_of(_made[["broken gate"]])
	var kit := MeshKit.new()
	var offsets := _gate_offsets()
	for i in offsets.size():
		var high: float = [0.2, 0.09, 0.27, 0.13][i % 4]
		var lean := Vector3(0.5 * sin(i * 2.4), 0, 0.5 * cos(i * 1.7))
		kit.cone(0.1, 0.06, high, IRON, Vector3(offsets[i].x, high / 2, offsets[i].y), lean, 0.3)
	for tip: Array in [[Vector3(-0.17, 0.06, 0.4), 0.6], [Vector3(0.38, 0.06, -0.16), 2.2], [Vector3(0.24, 0.06, 0.38), -1.1], [Vector3(-0.4, 0.06, -0.1), 0.2]]:
		kit.cone(0.07, 0.0, 0.24, CharacterArt.STEEL, tip[0], Vector3(PI / 2, tip[1], 0), 0.2)
	return MeshKit.node_of(_made_once(["broken gate"], kit))


## The holes that the bars before the way out sink into, on the line between two tiles.
static func make_bars_slot() -> Node3D:
	var kit := MeshKit.new()
	kit.box(Vector3(0.9, 0.012, 0.28), 0.004, FLOOR_DARK.darkened(0.3), Vector3(0, 0.004, 0), Vector3.ZERO, 0.0)
	for i: int in [-1, 0, 1]:
		kit.cone(0.13, 0.13, 0.01, PIT.darkened(0.5), Vector3(i * 0.3, 0.012, 0))
	return kit.build_node()


## The side of this gate that you come from: towards the floor next to it, not the exit.
static func gate_side(room: RoomState, gate: Vector2i) -> Vector2i:
	for side: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		var tile := gate + side
		if _is_open(room, tile) \
				and not room.gates.has(tile) and tile != room.exit:
			return side
	return Vector2i.DOWN


## Where the three spikes of a boss's gate stand on its tile.
static func bar_offsets(side: Vector2i) -> Array[Vector3]:
	var offsets: Array[Vector3] = []
	for i: int in [-1, 0, 1]:
		offsets.append(Vector3(side.x, 0, side.y) * BARS_OUT + Vector3(side.y, 0, side.x) * i * 0.3)
	return offsets


## The gate a boss keeps shut: one row of three iron spears with wide steel blades across the way in, on the edge of
## its tile that lies towards `side`. Not the block of nine, so nobody looks for a plate.
static func make_bars(side: Vector2i) -> Node3D:
	var kit := MeshKit.new()
	for at in bar_offsets(side):
		# The shaft, a ring, and the blade: it widens a little and then runs to its point.
		kit.cone(0.06, 0.05, GATE_TOP - 0.31, IRON.darkened(0.25), at + Vector3(0, (GATE_TOP - 0.31) / 2, 0), Vector3.ZERO, 0.4)
		kit.cone(0.065, 0.065, 0.05, IRON.lightened(0.1), at + Vector3(0, GATE_TOP - 0.36, 0), Vector3.ZERO, 0.1)
		kit.cone(0.045, 0.115, 0.09, CharacterArt.STEEL.darkened(0.1), at + Vector3(0, GATE_TOP - 0.29, 0), Vector3.ZERO, 0.2)
		kit.cone(0.115, 0.0, 0.27, CharacterArt.STEEL, at + Vector3(0, GATE_TOP - 0.11, 0), Vector3.ZERO, 0.15)
	return kit.build_node()


static func _gate_offsets() -> Array[Vector2]:
	var offsets: Array[Vector2] = []
	for y in 3:
		for x in 3:
			offsets.append(Vector2(x - 1, y - 1) * 0.29)
	return offsets


static func _spike_offsets() -> Array[Vector2]:
	return [Vector2(-0.23, -0.23), Vector2(0.23, -0.23), Vector2.ZERO,
		Vector2(-0.23, 0.23), Vector2(0.23, 0.23)]


## The material of the room's stone: its walls vary a little in colour by where they stand, in
## patches that lie differently in every room.
func _stone_material() -> ShaderMaterial:
	return stone_material(_look, _room.size)


## How many wall tiles stand in a line from the back wall down the first (-1) or the last (1)
## column: high ones, right next to the outer wall at that side.
static func high_at_side(room: RoomState, side: int) -> int:
	var x := 0 if side < 0 else room.size.x - 1
	var count := 0
	while count < room.size.y and room.walls.has(Vector2i(x, count)):
		count += 1
	return count


## How high the wall on a tile is. Low, so that you see what stands behind it, unless it hangs
## from the back wall in one line of wall tiles: that hides nothing but wall, and stays as high
## as the back wall.
static func wall_top(room: RoomState, tile: Vector2i) -> float:
	for y in tile.y + 1:
		if not room.walls.has(Vector2i(tile.x, y)):
			return LOW_TOP
	return BACK_TOP


static func _shift(room_look: int) -> Vector2:
	return Vector2(room_look % 97, room_look / 97 % 89)


## The same for anything else of stone that stands in a room with this `look`, such as the low
## walls between its tiles: one material, so the patches run on from one into the other.
static func stone_material(room_look: int, size: Vector2i) -> ShaderMaterial:
	if _stone == null or _stone_look != room_look or _stone_size != size:
		_stone = ShaderMaterial.new()
		_stone.shader = STONE_SHADER
		_stone.set_shader_parameter("shift", _shift(room_look))
		_stone.set_shader_parameter("wall_patches", STONE_PATCHES)
		_stone.set_shader_parameter("room", Vector2(size) / 2.0 + Vector2.ONE * 0.1)
		_stone_look = room_look
		_stone_size = size
	return _stone


## The stone of the room where it fades away: the same shader, but as see-through as the colours
## in the mesh say. What is solid in it still hides what lies behind it, so its own inner faces
## never show through. Only for something small: the stone itself has to stay cheap.
static func fading_stone_material() -> ShaderMaterial:
	if _fading_stone == null:
		var shader := Shader.new()
		var code := STONE_SHADER.code.replace("shadows_disabled;", "shadows_disabled, depth_prepass_alpha;")
		var end := code.rfind("}")
		shader.code = code.left(end) + "\tALPHA = COLOR.a;\n}\n"
		_fading_stone = ShaderMaterial.new()
		_fading_stone.shader = shader
		_fading_stone.set_shader_parameter("glowing", 0.0)
		_fading_stone.set_shader_parameter("wall_patches", STONE_PATCHES)
	return _fading_stone


## A number that belongs to this room's layout. Everything that is scattered by chance (cracks,
## moss, litter, shades of stone, critters) starts from it, so each room looks different and a
## room looks the same every time you come back to it.
static func look(room: RoomState) -> int:
	var walls: Array[Vector2i] = []
	walls.assign(room.walls.keys())
	walls.sort()
	return hash([room.size, walls, room.exit])


func finish() -> Node3D:
	while not _to_do.is_empty():
		step()
	var root := Node3D.new()
	for stone: ShaderMaterial in [_stone_material(), fading_stone_material()]:
		stone.set_shader_parameter("heat", Vector3.ONE.lerp(HEAT_TINT, _heat))
		stone.set_shader_parameter("fire", _heat)
	var burns: Texture2D = null
	if _heat > 0.0:
		var picture := _picture_of_scorch()
		root.add_child(picture)
		burns = picture.get_texture()
	_stone_material().set_shader_parameter("burns", burns)
	_add_fog(root, CritterPlan.tile_center(_room.exit, _room.size))
	var lights := DoorLights.new()
	lights.name = "DoorLights"
	for post in exit_posts(_room):
		lights.add_flame(CritterPlan.tile_center(_room.exit, _room.size) + post + Vector3(0, POST_TOP + 0.01, 0))
	root.add_child(lights)
	if _pieces == null:
		var stone := _stonework.build_node()
		stone.material_override = _stone_material()
		root.add_child(stone)
	else:
		_add_pieces(root)
	var way_in := _make_way_in()
	if way_in != null:
		root.add_child(way_in)
	_add_torches(root)
	root.add_child(StoneLight.new([_stone_material(), fading_stone_material()]))
	for engraving: Dictionary in _engravings:
		root.add_child(_make_engraving(engraving))
	root.add_child(AirArt.dust(_room.size))
	if not _vents.is_empty():
		root.add_child(AirArt.fumes(_vents, _heat))
		root.add_child(AirArt.sparks(_vents, _heat))
	var critters := Critters.new(_critters, _room.size)
	critters.name = "Critters"
	root.add_child(critters)
	return root


## What the fire has done to the floor, drawn once: see scorch.gdshader.
func _picture_of_scorch() -> SubViewport:
	var half := Vector2(_room.size) / 2.0 + Vector2.ONE * 0.1
	var picture := SubViewport.new()
	picture.name = "Scorch"
	picture.size = Vector2i(half * 2.0 * SCORCH_FINE)
	picture.transparent_bg = true
	picture.disable_3d = true
	picture.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sheet := ColorRect.new()
	sheet.size = picture.size
	var material := ShaderMaterial.new()
	material.shader = SCORCH_SHADER
	material.set_shader_parameter("shift", _shift(_look))
	material.set_shader_parameter("room", half)
	material.set_shader_parameter("fire", _heat)
	material.set_shader_parameter("lava", _lava_map())
	sheet.material = material
	picture.add_child(sheet)
	return picture


## A picture of the room from above, with a white dot for every tile that has lava under it.
func _lava_map() -> ImageTexture:
	if _room.crust.is_empty():
		return null
	var map := Image.create_empty(_room.size.x, _room.size.y, false, Image.FORMAT_L8)
	for tile: Vector2i in _room.crust:
		map.set_pixelv(tile, Color.WHITE)
	return ImageTexture.create_from_image(map)


## The tiles under something that is cut into the stone.
static func engraved_tiles(engraving: Dictionary) -> Array[Vector2i]:
	var half: Vector2 = engraving.size / 2
	var from := Vector2i((engraving.at - half + Vector2(0.5, 0.5)).round())
	var to := Vector2i((engraving.at + half - Vector2(0.5, 0.5)).round())
	var tiles: Array[Vector2i] = []
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			tiles.append(Vector2i(x, y))
	return tiles


func _make_engraving(engraving: Dictionary) -> Engraving:
	var tile := engraved_tiles(engraving)[0]
	# Just over the stone it seems to be cut into.
	var top := wall_top(_room, tile) + 0.086 if _room.walls.has(tile) else 0.01
	var cut := Engraving.new(engraving)
	cut.position = Vector3(engraving.at.x - (_room.size.x - 1) / 2.0, top, engraving.at.y - (_room.size.y - 1) / 2.0)
	return cut


func _add_tile(tile: Vector2i) -> void:
	_random.seed = hash([_look, tile])
	var at := CritterPlan.tile_center(tile, _room.size)
	if tile == _room.exit:
		_add_stairs(at)
		_add_doorway(at)
	elif _room.walls.has(tile):
		_add_wall(tile, at)
	else:
		_add_floor(tile, at)
	if _heat > 0 and tile != _room.exit and not _engraved.has(tile):
		# Dice of its own, so that the cracks and the moss stay where they were.
		_random.seed = hash([_look, tile, "heat"])
		if not _room.walls.has(tile) and _is_plain(tile):
			_add_heat(at)


## Whether this is floor with nothing else in it.
func _is_plain(tile: Vector2i) -> bool:
	return not (_room.spikes.has(tile) or _room.plates.has(tile) or _room.gates.has(tile) or _room.crust.has(tile))


## The same room as one mesh would show, but a mesh for each tile and one for the rest.
func _add_pieces(root: Node3D) -> void:
	for known: Variant in _pieces.keys():
		if known is Vector2i and (known == _room.exit or not Rect2i(Vector2i.ZERO, _room.size).has_point(known)):
			_pieces.erase(known)
	_add_piece(root, "around", [_look, _room.size, _room.exit, _room.hero, _stairs_down, _stairs_in, exit_turn(_room), exit_posts(_room), cobweb_spots(_room, _look),
			high_at_side(_room, -1), high_at_side(_room, 1), _on_lava(), _heat < 1.0], func() -> void:
		_add_surroundings()
		_add_tile(_room.exit)
		_add_entrance())
	for y in _room.size.y:
		for x in _room.size.x:
			var tile := Vector2i(x, y)
			if tile != _room.exit:
				_add_piece(root, tile, _tile_key(tile), _add_tile.bind(tile))


## Everything the look of this tile depends on.
func _tile_key(tile: Vector2i) -> Array:
	var wall := _room.walls.has(tile)
	# Not the size of the room: only whether the tile is at an edge, where it runs into the outer wall.
	var key := [_look, wall, tile.x == 0, tile.y == 0, tile.x == _room.size.x - 1, tile.y == _room.size.y - 1]
	if wall:
		# It runs on into the walls to its right and below it, and its bricks into those beside it.
		return key + [_on_lava(), _room.walls.has(tile + Vector2i.DOWN), _critters.crevices.has(tile),
			_room.walls.has(tile + Vector2i.RIGHT), _room.walls.has(tile + Vector2i.ONE),
			wall_top(_room, tile), wall_top(_room, tile + Vector2i.RIGHT),
			_shows_face(tile + Vector2i.LEFT), _shows_face(tile + Vector2i.RIGHT)]
	key += [_room.spikes.has(tile), _room.plates.has(tile), _room.gates.has(tile), _room.crust.has(tile), _heat, _is_hardened(tile)]
	if _heat > 0.75:
		key.append_array(SIDES.map(func(side: Vector2i) -> bool: return _is_hardened(tile + side)))
	if _room.gates.has(tile):
		key += [_room.plates.is_empty(), gate_side(_room, tile)]
	return key


func _add_piece(root: Node3D, name: Variant, key: Array, add: Callable) -> void:
	var known: Variant = _pieces.get(name)
	if known == null or known.key != key:
		_kit = MeshKit.new()
		add.call()
		_kit.drop_hidden(TO_CAMERA)
		known = {key = key, mesh = _kit.build(), corner = _corner}
		_pieces[name] = known
	var stone := MeshKit.node_of(known.mesh)
	# Made for a room of another size, it lies as far from the first tile as it did there.
	stone.position = _corner - known.corner
	stone.material_override = _stone_material()
	root.add_child(stone)


func _add_surroundings() -> void:
	for part in _surroundings():
		part.call()


## What stands around the tiles, in parts that each take about as long as a few tiles.
func _surroundings() -> Array[Callable]:
	return [_add_base, _add_side_wall.bind(-1), _add_side_wall.bind(1), _add_front_wall, _add_back]


## How far the base reaches from the middle of the room.
func _base_edge() -> Vector2:
	return Vector2(_room.size) / 2.0 + Vector2.ONE * 0.25


func _add_base() -> void:
	# What is drawn around the room from here on is shaded the same every time.
	_random.seed = hash([_look, "back wall"])
	var exit := CritterPlan.tile_center(_room.exit, _room.size)
	# The base has a hole for the stairs, which reach under the tile behind the exit.
	var edge := _base_edge()
	var hole_back := maxf(-edge.y, exit.z - 1.0)
	_add_slab(-edge, Vector2(edge.x, hole_back))
	_add_slab(Vector2(-edge.x, hole_back), Vector2(exit.x - 0.36, exit.z + 0.5))
	_add_slab(Vector2(exit.x + 0.36, hole_back), Vector2(edge.x, exit.z + 0.5))
	_add_slab(Vector2(-edge.x, exit.z + 0.5), edge)


## The outer wall at the sides and the front is as high as the wall tiles, under the same
## capstone, so a wall tile next to it is one with it. It leaves a gap where the hero came in.
func _add_side_wall(side: int) -> void:
	var hero := CritterPlan.tile_center(_room.hero, _room.size)
	var x := side * (_room.size.x / 2.0 + RIM_IN + RIM_WIDE / 2)
	var start := -_base_edge().y
	# It ends inside the front one, so that the two don't cross at the corner.
	var corner := _room.size.y / 2.0 + RIM_IN
	if entrance_side(_room).x == side:
		_add_outer_wall(Vector2(x, start), Vector2(x, hero.z - WAY_IN_HALF))
		_add_outer_wall(Vector2(x, hero.z + WAY_IN_HALF), Vector2(x, corner))
	else:
		_add_outer_wall(Vector2(x, start), Vector2(x, corner))


func _add_front_wall() -> void:
	var hero := CritterPlan.tile_center(_room.hero, _room.size)
	var z := _room.size.y / 2.0 + RIM_IN + RIM_WIDE / 2
	var inner := _base_edge().x - RIM_WIDE / 2
	if entrance_side(_room) == Vector2i.DOWN:
		_add_outer_wall(Vector2(-inner, z), Vector2(hero.x - WAY_IN_HALF, z))
		_add_outer_wall(Vector2(hero.x + WAY_IN_HALF, z), Vector2(inner, z))
	else:
		_add_outer_wall(Vector2(-inner, z), Vector2(inner, z))


func _add_back() -> void:
	var wide := float(_room.size.x)
	var exit := CritterPlan.tile_center(_room.exit, _room.size)
	var back := -_room.size.y / 2.0 - 0.17
	if _room.exit.y == 0:
		# Leaves a hole for the doorway, with a lintel above it.
		_add_back_wall(-wide / 2 - 0.25, exit.x - STAIR_HALF, exit.x - 0.46, back)
		_add_back_wall(exit.x + STAIR_HALF, wide / 2 + 0.25, exit.x + 0.46, back)
		_kit.box(Vector3(0.7, BACK_TOP - SPRING - 0.3, 0.3), 0.01, WALL,
			Vector3(exit.x, (BACK_TOP + SPRING + 0.3) / 2, back))
	else:
		_add_back_wall(-wide / 2 - 0.25, wide / 2 + 0.25, wide / 2 + 0.25, back)
	_kit.box(Vector3(wide + 0.54, 0.12, 0.36), 0.05, CAP.darkened(0.03), Vector3(0, BACK_TOP, back))
	# The same lighter slab as on the other walls, with a dark rim only towards the room.
	_kit.box(Vector3(wide + 0.56, 0.04, 0.36 - RIM_EDGE + 0.02), 0.018, SLAB,
		Vector3(0, BACK_TOP + 0.06, back - RIM_EDGE / 2 - 0.01), Vector3.ZERO, 0.2)
	# Near lava no spider spins.
	for web in [] if _on_lava() else cobweb_spots(_room, _look):
		_add_cobweb(Vector3(web.x, web.y, web.z), web.w)


## Where the cobwebs of a room hang, each as the corner it is spun in and, in `w`, which way it
## opens: 1 to the right, -1 to the left. A few, in the upper corners of the back wall and of the
## faces of high wall tiles, picked by the look of the room: away from the doorway and the torches.
static func cobweb_spots(room: RoomState, room_look: Variant = null) -> Array[Vector4]:
	var corners: Array[Vector4] = []
	var hidden := func(tile: Vector2i) -> bool:
		return room.walls.has(tile)
	var half := room.size.x / 2.0
	for x in room.size.x:
		var tile := Vector2i(x, 0)
		if tile == room.exit or hidden.call(tile):
			continue
		# A stretch of the back wall ends at the side wall, or at a wall tile that stands before it.
		for side: int in [-1, 1]:
			var next := tile + Vector2i(side, 0)
			var at_end := x + side < 0 or x + side >= room.size.x
			if (at_end or hidden.call(next)) and absi(x - room.exit.x) > 1:
				var edge := x - half + 0.5 + side * (0.5 + (RIM_IN if at_end else 0.0))
				corners.append(Vector4(edge, BACK_TOP - 0.07, -room.size.y / 2.0 + 0.02, -side))
	for tile: Vector2i in room.walls:
		var below := tile + Vector2i.DOWN
		if below.y >= room.size.y or room.walls.has(below) or wall_top(room, tile) < BACK_TOP:
			continue
		# Where the face of a high wall tile meets a high wall that stands further forward.
		for side: int in [-1, 1]:
			var beside := below + Vector2i(side, 0)
			if room.walls.has(beside) and wall_top(room, beside) >= BACK_TOP:
				var at := CritterPlan.tile_center(tile, room.size)
				corners.append(Vector4(at.x + side * 0.5, BACK_TOP - 0.07, at.z + 0.51, -side))
	# Each corner has its own lot, so that a wall more in the builder leaves the others be.
	var seed: int = look(room) if room_look == null else room_look
	corners.sort_custom(func(a: Vector4, b: Vector4) -> bool: return hash([seed, a]) < hash([seed, b]))
	var most := 1 + absi(hash([seed, "cobwebs"])) % 3
	var lit := torch_spots(room, room_look)
	var spots: Array[Vector4] = []
	for corner in corners:
		var place := Vector3(corner.x, corner.y, corner.z)
		var apart := func(other: Vector4) -> bool: return Vector3(other.x, other.y, other.z).distance_to(place) >= 1.5
		var burnt := lit.any(func(torch: Vector3) -> bool: return torch.distance_to(place) < 1.1)
		if spots.size() < most and not burnt and spots.all(apart):
			spots.append(corner)
	return spots


## Each is its own: bigger or smaller, with more or fewer spokes and rings.
## A quarter web in a top corner of the back wall, opening towards the middle of the room.
func _add_cobweb(corner: Vector3, inward: float) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([_look, corner, "cobweb"])
	var silk := STONE.lightened(0.35)
	var spokes := dice.randi_range(3, 5)
	var big := dice.randf_range(0.65, 1.2)
	var ends: Array[Vector3] = []
	for i in spokes:
		var angle := (PI / 2) * i / (spokes - 1.0)
		var reach := Vector3(inward * cos(angle), -sin(angle), 0) * dice.randf_range(0.42, 0.55) * big
		ends.append(reach)
		_add_strand(corner, corner + reach, silk)
	var rings: Array[float] = [0.45, 0.8]
	if big > 0.95:
		rings = [0.3, 0.55, 0.82]
	for ring in rings:
		for i in spokes - 1:
			# The threads between the spokes sag towards the corner.
			var from: Vector3 = corner + ends[i] * ring
			var to: Vector3 = corner + ends[i + 1] * ring
			var middle: Vector3 = (from + to) / 2
			middle = middle.lerp(corner, 0.12)
			_add_strand(from, middle, silk)
			_add_strand(middle, to, silk)


func _add_strand(from: Vector3, to: Vector3, color: Color) -> void:
	var step := to - from
	_kit.box(Vector3(step.length(), 0.008, 0.004), 0.0, color, (from + to) / 2,
		Vector3(0, 0, atan2(step.y, step.x)), 0.0)


## One straight stretch of the outer wall at a side or the front, between the middles of its ends.
func _add_outer_wall(from: Vector2, to: Vector2) -> void:
	var long := (to - from).abs() + Vector2(RIM_WIDE, RIM_WIDE)
	var middle := (from + to) / 2
	if long.x < RIM_WIDE + 0.05 and long.y < RIM_WIDE + 0.05:
		return
	var front := long.x > long.y
	# A side wall is as high as the back wall where it meets it and comes down to the height of
	# the front wall where it meets that: from above it is one frame with both.
	var out := RIM_EDGE / 2 + 0.015
	if front:
		_kit.box(Vector3(long.x, WALL_TOP + 0.2, long.y), 0.03, WALL, Vector3(middle.x, (WALL_TOP - 0.2) / 2, middle.y), Vector3.ZERO, 0.4)
		_kit.box(Vector3(long.x + 0.02, 0.12, long.y + 0.02), 0.05, CAP.darkened(0.03), Vector3(middle.x, WALL_TOP, middle.y), Vector3.ZERO, 0.3)
		# The lighter slab on top, as on the wall tiles, whose own slab runs on into it. It lies
		# out over the outer edge, with a dark rim only towards the room.
		_kit.box(Vector3(long.x + 0.06, 0.04, long.y - RIM_EDGE + 0.03), 0.018, SLAB,
			Vector3(middle.x, WALL_TOP + 0.06, middle.y + out), Vector3.ZERO, 0.2)
		# It shows its face. In the room where the lava begins, this end is still of cut stone.
		_add_face(Vector3(middle.x, 0, middle.y + RIM_WIDE / 2), long.x, WALL_TOP - 0.06, _heat >= 1.0)
		return
	# The slope runs from the face of the back wall to the front wall. Past either end the slab
	# lies flat, in the slab of that wall: so the frame is closed at the corners, with no rim
	# of the back or the front wall across it.
	# Next to high wall tiles that hang from the back wall it stays as high as they are, to be
	# one with them, and comes down from the last of them.
	var to_z := _room.size.y / 2.0 + RIM_IN
	var from_z := minf(-_room.size.y / 2.0 + 0.01 + high_at_side(_room, signi(int(signf(middle.x)))), to_z - 1.0)
	var slope := (BACK_TOP - WALL_TOP) / (to_z - from_z)
	var start := middle.y - long.y / 2
	var end := middle.y + long.y / 2
	var slab_x := middle.x + signf(middle.x) * out
	var slab_wide := long.x - RIM_EDGE + 0.03
	if start < from_z:
		# Only where the two slabs meet, and with sharp edges: their own rounded ends leave a
		# notch in the outer edge, and a rounded piece over it would show as a line.
		_kit.box(Vector3(slab_wide, 0.04, 0.12), 0.0, SLAB,
			Vector3(slab_x, BACK_TOP + 0.06, from_z - 0.03), Vector3.ZERO, 0.0)
		var flat := from_z - 0.03 - start
		if flat > 0.4:
			_kit.box(Vector3(long.x + 0.02, 0.12, flat + 0.02), 0.05, CAP.darkened(0.03), Vector3(middle.x, BACK_TOP, start + flat / 2), Vector3.ZERO, 0.3)
			_kit.box(Vector3(slab_wide, 0.04, flat), 0.018, SLAB, Vector3(slab_x, BACK_TOP + 0.06, start + flat / 2), Vector3.ZERO, 0.2)
	if end > to_z:
		_kit.box(Vector3(slab_wide, 0.04, end - to_z + 0.03), 0.018, SLAB,
			Vector3(slab_x, WALL_TOP + 0.06, (end + to_z - 0.03) / 2), Vector3.ZERO, 0.2)
	var foot := start
	start = maxf(start, from_z - 0.04)
	end = minf(end, to_z + 0.04)
	var z := (start + end) / 2
	var top := BACK_TOP - (z - from_z) * slope
	var turn := Vector3(atan(slope), 0, 0)
	# Its body goes down in steps too small to see under the sloping capstone, so that its foot
	# stays level.
	var steps := ceili((end - foot) / 0.4)
	var step := (end - foot) / steps
	for i in steps:
		var at := foot + (i + 0.5) * step
		var high := minf(top - (at - z) * slope, BACK_TOP) - 0.03
		_kit.box(Vector3(long.x, high + 0.2, step + 0.08), 0.03, WALL, Vector3(middle.x, (high - 0.2) / 2, at), Vector3.ZERO, 0.4)
	var along := (end - start) / cos(turn.x)
	# Not darker towards their foot, as a box is: on a slope that is its whole lower end.
	_kit.box(Vector3(long.x + 0.02, 0.12, along + 0.02), 0.05, CAP.darkened(0.03), Vector3(middle.x, top, z), turn, 0.0)
	_kit.box(Vector3(slab_wide, 0.04, along), 0.018, SLAB, Vector3(slab_x, top + 0.06, z), turn, 0.0)


## One stretch of the back wall. The bricks stop at the arch.
func _add_back_wall(left: float, right: float, arch: float, back: float) -> void:
	_kit.box(Vector3(right - left, BACK_TOP + 0.3, 0.3), 0.02, WALL.lightened(0.06),
		Vector3((left + right) / 2, (BACK_TOP - 0.3) / 2, back), Vector3.ZERO, 0.4)
	var from := maxf(left, arch) if arch < right and right - arch > arch - left else left
	var to := minf(right, arch) if from == left else right
	_add_face(Vector3((from + to) / 2, 0, back + 0.15), to - from, BACK_TOP - 0.08, _on_lava())


func _add_slab(from: Vector2, to: Vector2) -> void:
	if to.x - from.x > 0.01 and to.y - from.y > 0.01:
		_kit.box(Vector3(to.x - from.x, 0.3, to.y - from.y), 0.01, PIT,
			Vector3((from.x + to.x) / 2, -0.3, (from.y + to.y) / 2))


## The floors down to the lava are cut from stone. Where it burns you walk on lava that has hardened, of the same dark
## rock as the crust. Just before that the lava came as far as the entrance: the tiles there are still of stone.
func _is_hardened(tile: Vector2i) -> bool:
	if _heat <= 0.75 or not Rect2i(Vector2i.ZERO, _room.size).has_point(tile) or _room.walls.has(tile):
		return false
	if _heat >= 1.0:
		return true
	if _from_entrance.is_empty():
		_from_entrance[_room.hero] = 0
		var reached: Array[Vector2i] = [_room.hero]
		while not reached.is_empty():
			var from: Vector2i = reached.pop_front()
			for way: Vector2i in SIDES:
				var to := from + way
				if Rect2i(Vector2i.ZERO, _room.size).has_point(to) and not _room.walls.has(to) and not _from_entrance.has(to):
					_from_entrance[to] = _from_entrance[from] + 1
					reached.append(to)
	return _room.crust.has(tile) or _from_entrance.get(tile, 99) > STONE_STEPS


## Lava that ran over the edge of a stone tile from the one next to it, and set there in a thin layer.
func _add_spill(tile: Vector2i, side: Vector2i, at: Vector3) -> void:
	var out := Vector2(side)
	var along := out.orthogonal()
	# Over the joint, up to the tile it came from. The joint around crust stays open: there is lava in it.
	var rim := 0.47 if _room.crust.has(tile + side) else 0.53
	var outline := PackedVector2Array([along * -0.46 + out * rim, along * 0.46 + out * rim])
	var shift := _random.randf() * TAU
	for i in 13:
		var part := 1.0 - i / 6.0
		# Tongues that reach further in here than there.
		var reach := 0.17 + 0.07 * sin(part * 4.6 + shift) + 0.05 * sin(part * 9.0 + shift * 2.3)
		outline.append(along * 0.46 * part + out * (0.47 - reach * sqrt(1.0 - 0.75 * pow(absf(part), 4.0))))
	_kit.prism(outline, 0.012, -0.03, CrustArt.STONE, at, 0.3)


func _add_floor(tile: Vector2i, at: Vector3) -> void:
	if _room.crust.has(tile):
		# Lava with crust on it, which is no part of the stone: see make_magma.
		return
	var color := FLOOR.lerp(FLOOR_DARK, 0.75 if (tile.x + tile.y) % 2 else 0.1)
	if _is_hardened(tile):
		color = CrustArt.STONE
	_tile_color = color.darkened(_random.randf() * 0.05)
	# Closer together where there is lava in the joints: it only has to peep through.
	var wide := CrustArt.SLAB_SIZE if _is_hardened(tile) else 0.95
	_kit.slab(Vector3(wide, 0.24, wide), 0.05, _tile_color, at + Vector3(0, -0.12, 0), 0.45)
	if _room.spikes.has(tile):
		_add_spike_plate(at)
		return
	if _room.gates.has(tile) and _room.plates.is_empty() and _on_lava():
		# Rock lies on it, and leaves nothing behind.
		return
	if _room.gates.has(tile) and _room.plates.is_empty():
		# The gate of a boss leaves a strip with three holes at the edge you come from.
		var side := gate_side(_room, tile)
		_kit.box(Vector3(0.9 if side.x == 0 else 0.3, 0.012, 0.3 if side.x == 0 else 0.9), 0.004, color.darkened(0.3),
			at + Vector3(side.x, 0, side.y) * BARS_OUT, Vector3.ZERO, 0.0)
		for offset in bar_offsets(side):
			_kit.cone(0.135, 0.135, 0.01, PIT.darkened(0.5), at + offset + Vector3(0, 0.006, 0))
		return
	if _room.gates.has(tile):
		_add_gate_slab(at, color)
		return
	if _room.plates.has(tile):
		_add_plate_slot(at, color)
		return
	if _engraved.has(tile):
		return
	if _heat > 0.75 and not _is_hardened(tile):
		for side: Vector2i in SIDES:
			if _is_hardened(tile + side):
				_add_spill(tile, side, at)
	if _random.randf() < 0.25:
		_add_crack(at, color.darkened(0.25))
	if _random.randf() < 0.18 * _damp():
		# In a corner or along an edge, where feet do not wear it away.
		var spot := Vector3(_random.randf_range(-0.34, 0.34), 0, -0.36)
		_add_moss(at + spot.rotated(Vector3.UP, (_random.randi() % 4) * PI / 2), Vector3(0.14, 0, 0.07))


## Whether what stands in this room is of hardened lava too.
func _on_lava() -> bool:
	return _heat > 0.75


## How much moss there is: less where it is warm, and none near lava.
func _damp() -> float:
	return 0.0 if _on_lava() else 1.0 - _heat


## What you see down a hole in the floor: the dark, or a dull glow.
func _deep() -> Color:
	return Color(CrustArt.RED_HOT.darkened(0.25), 0.25) if _on_lava() else PIT.darkened(0.5)


## A ring of low rocks round a vent.
func _add_crater(at: Vector3, vent: float, rocks: int) -> void:
	_kit.cone(vent + 0.09, vent + 0.06, 0.02, CrustArt.STONE.darkened(0.25), at + Vector3(0, 0.008, 0), Vector3.ZERO, 0.3)
	for i in rocks:
		var angle := TAU * (i + 0.5 + 0.12 * sin(i * 3.7)) / rocks
		var long := TAU * (vent + 0.04) / rocks * (0.98 + 0.1 * sin(i * 1.9))
		_kit.box(Vector3(long, 0.07 + 0.014 * sin(i * 2.9), 0.08), 0.02, CrustArt.STONE.lightened(0.05 + 0.06 * (i * 2 % 3)),
			at + Vector3(sin(angle), 0, cos(angle)) * (vent + 0.035) + Vector3(0, 0.015, 0),
			Vector3(-0.3, angle, 0.06 * sin(i * 1.7)), 0.5)


## The dark plate with a hole for every spike.
func _add_spike_plate(at: Vector3) -> void:
	if _on_lava():
		_add_crater(at, VENT, 8)
		return
	_kit.box(Vector3(0.78, 0.03, 0.78), 0.015, PIT.lightened(0.12), at)
	for offset in _spike_offsets():
		_kit.cone(0.105, 0.105, 0.01, PIT.darkened(0.5), at + Vector3(offset.x, 0.016, offset.y))


## What you see of an open gate: a slab with holes.
func _add_gate_slab(at: Vector3, color: Color) -> void:
	if _on_lava():
		# A crater far wider than that of a small vent, but as low, so that you can stand in it while it is quiet.
		_add_crater(at, GATE_VENT, 13)
		return
	_kit.box(Vector3(0.88, 0.012, 0.88), 0.004, color.darkened(0.3), at, Vector3.ZERO, 0.0)
	for offset in _gate_offsets():
		_kit.cone(0.115, 0.115, 0.01, PIT.darkened(0.5), at + Vector3(offset.x, 0.006, offset.y))


## The dark slot a plate sinks into, with a stone rim that a pressed plate lies below.
func _add_plate_slot(at: Vector3, color: Color) -> void:
	if _on_lava():
		# The lava shows round the slab, in a hole of the same rough shape.
		var hole := PackedVector2Array()
		var rim := PackedVector2Array()
		for corner in PLATE_OUTLINE:
			hole.append(corner * 1.09)
			rim.append(corner * 1.17)
		_kit.prism(rim, 0.012, -0.02, CrustArt.STONE.darkened(0.35), at, 0.0)
		_kit.prism(hole, 0.015, -0.02, _deep(), at, 0.0)
		return
	_kit.box(Vector3(0.76, 0.012, 0.76), 0.004, PIT.darkened(0.3), at, Vector3.ZERO, 0.0)
	for side in [-1, 1]:
		_kit.box(Vector3(0.92, 0.07, 0.1), 0.02, color.darkened(0.12), at + Vector3(0, 0.01, side * 0.41))
		_kit.box(Vector3(0.1, 0.07, 0.92), 0.02, color.darkened(0.12), at + Vector3(side * 0.41, 0.01, 0))


## One of four kinds of crack, turned and mirrored, so that no two tiles need look alike.
func _add_crack(at: Vector3, color: Color) -> void:
	_draw_crack(_crack_lines(), at, color, 0.022)


func _crack_lines() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	var start := Vector2(_random.randf_range(-0.25, 0.25), -0.42)
	match _random.randi() % 4:
		0:
			# A short one in from the edge.
			lines.append(_wander(start, Vector2(0.02, 0.13), 3))
		1:
			# One that splits in two.
			var stem := _wander(start, Vector2(0.0, 0.13), 2)
			lines.append(stem)
			lines.append(_wander(stem[-1], Vector2(0.09, 0.09), 2))
			lines.append(_wander(stem[-1], Vector2(-0.08, 0.1), 2))
		2:
			# A chipped corner.
			lines.append(_wander(Vector2(-0.42, -0.12), Vector2(0.1, -0.1), 3))
		3:
			# A long one, most of the way across.
			lines.append(_wander(start, Vector2(_random.randf_range(-0.03, 0.03), 0.13), 5))
	var turn := (_random.randi() % 4) * PI / 2
	var flip := -1.0 if _random.randf() < 0.5 else 1.0
	for line in lines:
		for i in line.size():
			line[i] = Vector2(line[i].x * flip, line[i].y).rotated(-turn)
	return lines


## Lines on the floor of a tile. They run out in a point.
func _draw_crack(lines: Array[PackedVector2Array], at: Vector3, color: Color, wide: float) -> void:
	for line in lines:
		var colors := PackedColorArray()
		colors.resize(line.size())
		colors.fill(color)
		_kit.ribbon(_on_floor(line, at, 0.006), _run_out(line, wide), Vector3.UP, colors, colors)


static func _on_floor(line: PackedVector2Array, at: Vector3, high: float) -> PackedVector3Array:
	var path := PackedVector3Array()
	for point in line:
		path.append(at + Vector3(point.x, high, point.y))
	return path


static func _run_out(line: PackedVector2Array, wide: float) -> PackedFloat32Array:
	var halves := PackedFloat32Array()
	for i in line.size():
		halves.append(wide * 0.62 * (1.0 - pow(i / (line.size() - 1.0), 2.0)))
	return halves


## How much fire is under the floor at this place, from 0 to 1. The same as in scorch.gdshader.
static func fire_at(place: Vector3, room_look: int, heat: float) -> float:
	if heat <= 0.0:
		return 0.0
	var at := Vector2(place.x, place.z) + _shift(room_look)
	var patches := 0.65 * sin(at.x * 1.7 + at.y * 0.9) * sin(at.y * 1.9 - at.x * 0.6 + 4.1) \
		+ 0.35 * sin(at.x * 4.3 - at.y * 3.1) * sin(at.y * 4.9 + at.x * 2.2 + 2.0)
	var edge := lerpf(0.5, -0.25, heat)
	return smoothstep(edge, edge + 0.6, patches) * (0.4 + 0.55 * heat)


## Where the fire is close, a crack comes up from the glowing joint next to the tile, over its rounded edge, and
## cools down to an ordinary crack towards its end.
func _add_heat(at: Vector3) -> void:
	var side := Vector2.from_angle((_random.randi() % 4) * PI / 2)
	# Where the top of the tile begins to be flat.
	var start := side * 0.425 + side.orthogonal() * _random.randf_range(-0.28, 0.28)
	var hot := fire_at(at + Vector3(start.x, 0, start.y), _look, _heat)
	if _random.randf() > hot * 1.1:
		return
	_vents.append(at + Vector3(start.x, 0, start.y))
	var stem := _wander(start, -side * 0.12, _random.randi_range(3, 4), 0.47)
	var lines: Array[PackedVector2Array] = [stem]
	if _random.randf() < 0.5:
		lines.append(_wander(stem[2], (-side + side.orthogonal() * (1.2 if _random.randf() < 0.5 else -1.2)) * 0.07, 2))
	for i in lines.size():
		var core := PackedColorArray()
		var rim := PackedColorArray()
		var line := lines[i]
		for j in line.size():
			var cooled := (j + i * 2.0) / (stem.size() - 1.0)
			var glow := clampf((1.0 - cooled) * (0.5 + 0.6 * hot), 0.0, 1.0)
			core.append(Color(_tile_color.darkened(0.35).lerp(CrustArt.RED_HOT.lerp(CrustArt.YELLOW_HOT, 0.6 * glow), minf(1.0, glow * 1.6)), 1.0 - minf(1.0, glow * 1.6)))
			rim.append(Color(_tile_color.darkened(0.3).lerp(CrustArt.RED_HOT.darkened(0.2), glow), 1.0 - glow))
		var path := _on_floor(line, at, 0.006)
		var halves := _run_out(line, 0.028 if i == 0 else 0.02)
		if i == 0:
			# Down along the slope at the edge.
			path.insert(0, at + Vector3(start.x + side.x * 0.052, -0.045, start.y + side.y * 0.052))
			halves.insert(0, halves[0])
			core.insert(0, core[0])
			rim.insert(0, rim[0])
		_kit.ribbon(path, halves, Vector3.UP, core, rim)


## A jagged line of this many steps, each roughly `step` long, that stays on the tile.
func _wander(from: Vector2, step: Vector2, steps: int, reach := 0.42) -> PackedVector2Array:
	var line := PackedVector2Array([from])
	var side := step.orthogonal().normalized()
	for i in steps:
		var jag := (0.05 if i % 2 == 0 else -0.05) + _random.randf_range(-0.025, 0.025)
		var next := line[-1] + step * _random.randf_range(0.8, 1.2) + side * jag
		line.append(next.clampf(-reach, reach))
	return line


## A patch of moss: one flat cushion with a scalloped edge, and a lighter one on top of it. A few
## round lobes are merged into one outline, so it reads as one soft shape and not as loose blobs.
func _add_moss(at: Vector3, spread: Vector3, lobes := 5) -> void:
	var outlines: Array[PackedVector2Array] = []
	for i in lobes:
		# The first lobe is the heart of it; the others lean on it, smaller the further out.
		var far := 0.0 if i == 0 else _random.randf_range(0.45, 1.0)
		var angle := _random.randf() * TAU
		var middle := Vector2(cos(angle) * far * spread.x, sin(angle) * far * spread.z)
		var lobe := _moss_lobe(middle, lerpf(0.075, 0.045, far) * _random.randf_range(0.9, 1.1))
		# It takes in every outline it touches.
		for j in range(outlines.size() - 1, -1, -1):
			var both := Geometry2D.merge_polygons(outlines[j], lobe)
			if both.size() == 1:
				lobe = both[0]
				outlines.remove_at(j)
		outlines.append(lobe)
	var color := _moss_color(_random.randf_range(0.2, 0.28))
	for outline in outlines:
		_kit.prism(outline, 0.012, 0.0, color, at, 0.1)
		for inner in Geometry2D.offset_polygon(outline, -0.024, Geometry2D.JOIN_ROUND):
			if not Geometry2D.is_polygon_clockwise(inner):
				_kit.prism(inner, 0.02, 0.01, color.lightened(0.14), at + Vector3(-0.006, 0, -0.008), 0.1)


static func _moss_color(dark: float) -> Color:
	return MOSS.darkened(dark).lerp(FLOOR_DARK, 0.15)


func _moss_lobe(middle: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in MOSS_SEGMENTS:
		points.append(middle + Vector2.from_angle(i * TAU / MOSS_SEGMENTS) * radius)
	return points


func _add_wall(tile: Vector2i, at: Vector3) -> void:
	# The body, the capstone and the lighter slab on it. Each has one colour for every wall, so
	# that neighbours can run into each other without a seam.
	var top := wall_top(_room, tile)
	# Only with a neighbour of its own height: a high wall stands apart from a low one.
	var right := _room.walls.has(tile + Vector2i.RIGHT) and wall_top(_room, tile + Vector2i.RIGHT) == top
	var down := _room.walls.has(tile + Vector2i.DOWN)
	var block := right and down and _room.walls.has(tile + Vector2i.ONE)
	for layer: Array in [
			[Vector3(0.98, top + 0.2, 0.96), 0.04, WALL, (top - 0.2) / 2, 0.4],
			[Vector3(0.99, 0.12, 0.98), 0.05, CAP.darkened(0.03), top, 0.3],
			[Vector3(0.9, 0.04, 0.89), 0.018, SLAB, top + 0.06, 0.2]]:
		var size: Vector3 = layer[0]
		# At the edge of the room it runs on into the outer wall.
		var reach := _wall_reach(tile, Vector2(size.x, size.z), layer[3] > top)
		size = Vector3(reach.size.x, size.y, reach.size.y)
		var middle := at + Vector3(reach.get_center().x, layer[3], reach.get_center().y)
		_kit.box(size, layer[1], layer[2], middle, Vector3.ZERO, layer[4])
		# A piece over the gap to the wall on the right, to the one below, and where four meet.
		# It reaches a little way into both, over their rounded edges.
		var gap := Vector3(1.0 - layer[0].x, 0, 1.0 - layer[0].z) + Vector3(0.12, 0, 0.12)
		if right:
			_kit.box(Vector3(gap.x, size.y, size.z), layer[1], layer[2], Vector3(at.x + 0.5, middle.y, middle.z), Vector3.ZERO, layer[4])
		if down:
			_kit.box(Vector3(size.x, size.y, gap.z), layer[1], layer[2], Vector3(middle.x, middle.y, at.z + 0.5), Vector3.ZERO, layer[4])
		if block:
			_kit.box(Vector3(gap.x, size.y, gap.z), 0.0, layer[2], Vector3(at.x + 0.5, middle.y, at.z + 0.5), Vector3.ZERO, layer[4])
	if not _engraved.has(tile):
		_add_litter(tile, at + Vector3(0, top + 0.08, 0))
	if not _shows_face(tile):
		return
	# The bricks of its face run on to those of a neighbour that shows its face too, and to the
	# outer wall.
	var face := _wall_reach(tile, Vector2(0.94, 0.96))
	var from := face.position.x
	var to := face.end.x
	if _shows_face(tile + Vector2i.LEFT):
		from = -0.5
	if _shows_face(tile + Vector2i.RIGHT):
		to = 0.5
	_add_face(at + Vector3((from + to) / 2, 0, 0.48), to - from, top - 0.06, _on_lava())
	if _critters.crevices.has(tile):
		# A dark hole at the foot of the wall. Something lives in it.
		var hole := CritterPlan.crevice_center(tile, _room.size)
		_kit.box(Vector3(0.26, 0.19, 0.05), 0.09, Color("0d0b18"), hole + Vector3(0, 0.015, 0.0), Vector3.ZERO, 0.0)
		_kit.box(Vector3(0.3, 0.035, 0.03), 0.014, WALL.lightened(0.22), hole + Vector3(0, 0.125, 0.01))
	if _random.randf() < 0.35 * _damp() and not _engraved.has(tile):
		# Creeps over the front edge of the wall and a little way down its face.
		var along := _random.randf_range(-0.22, 0.22)
		_add_moss(at + Vector3(along, top + 0.08, 0.38), Vector3(0.2, 0, 0.05), 6)
		# Short tongues of it hang over the edge, side by side.
		var drip := _moss_color(0.3)
		var x := along - 0.12
		for i in _random.randi_range(2, 3):
			var wide := _random.randf_range(0.05, 0.075)
			# On a high wall they trail further down its face.
			var long := _random.randf_range(0.08, 0.17) * clampf(top / 0.42, 1.0, 2.6)
			_kit.ball(Vector3(wide / 2, long, 0.012), drip,
				at + Vector3(x + wide / 2, top + 0.06, 0.5), Vector3.ZERO, 0.1, MOSS_SEGMENTS)
			x += wide + _random.randf_range(0.0, 0.05)


## How far a layer of a wall tile reaches around the middle of its tile, when it is this big on a
## tile in the middle of the room. At the edge of the room it reaches on into the outer wall, to
## be one with it.
func _wall_reach(tile: Vector2i, size: Vector2, slab := false) -> Rect2:
	var from := -size / 2
	var to := size / 2
	# The slab on top goes as far as the middle of the outer wall, where that wall's own slab
	# lies.
	var into := RIM_WIDE / 2 if slab else WALL_INTO
	if tile.x == 0:
		from.x = -0.5 - RIM_IN - into
	if tile.x == _room.size.x - 1:
		to.x = 0.5 + RIM_IN + into
	# The slab only runs on into the back wall's when that wall is no higher.
	if tile.y == 0:
		from.y = -0.5 - (0.14 if slab else WALL_INTO)
	# Not if it is higher than the front wall.
	if tile.y == _room.size.y - 1 and wall_top(_room, tile) <= WALL_TOP:
		to.y = 0.5 + RIM_IN + into
	return Rect2(from, to - from)


## A wall tile with no wall below it, nor the outer wall: you see the bricks of its front.
func _shows_face(tile: Vector2i) -> bool:
	return _room.walls.has(tile) and not _room.walls.has(tile + Vector2i.DOWN) and tile.y < _room.size.y - 1


## On the odd wall top: a few loose stones, or a bone. Has its own dice, so adding it left the
## cracks and moss where they were.
func _add_litter(tile: Vector2i, at: Vector3) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([_look, tile, "litter"])
	if dice.randf() > 0.22:
		return
	var spot := at + Vector3(dice.randf_range(-0.12, 0.12), 0, dice.randf_range(-0.12, 0.1))
	if dice.randf() < 0.4:
		var turn := Vector3(0, dice.randf() * PI, PI / 2)
		var bone := CharacterArt.BONE.darkened(0.15)
		_kit.cone(0.012, 0.012, 0.13, bone, spot + Vector3(0, 0.014, 0), turn, 0.0)
		for end in [-1, 1]:
			_kit.ball(Vector3.ONE * 0.02, bone, spot + Basis.from_euler(turn) * Vector3(0, end * 0.065, 0)
				+ Vector3(0, 0.016, 0))
		return
	for i in dice.randi_range(2, 3):
		var size := dice.randf_range(0.03, 0.055)
		_kit.ball(Vector3(size, size * 0.7, size * 0.85), STONE.darkened(dice.randf_range(0.25, 0.4)),
			spot + Vector3(dice.randf_range(-0.09, 0.09), size * 0.5, dice.randf_range(-0.07, 0.07)),
			Vector3(0, dice.randf() * PI, 0))


## How long a brick is at least and at most.
const BRICK_SHORT := 0.22
const BRICK_LONG := 0.42
const MORTAR := 0.025
## Left of every wall of the largest room, and of a fence as long as that room: where each course
## starts to count its bricks.
const BRICK_START := -(RoomParser.LARGEST.y / 2.0 + 1.0)


## Bricks on a face that looks to the front, `width` wide around `at`. No two are as long, so no
## course repeats the one two below it. Where the joints of a course lie, and how pale each brick
## is, goes by the room, by how far to the front the face stands, by the course and by the place
## along it, not by where this stretch starts: two stretches next to each other, such as the faces
## of two wall tiles or the wall on both sides of an arch, are one wall with courses that run on.
## A fence is made apart from any room, so its courses count from its own middle.
func _add_bricks(at: Vector3, width: float, top: float) -> void:
	var rows := roundi(top / 0.17)
	var high := top / rows
	# Counted from the first tile, so that a room of another size keeps its bricks.
	var from := at.x - _corner.x - width / 2
	var to := from + width
	var dice := RandomNumberGenerator.new()
	for row in rows:
		dice.seed = hash([_look, roundi((at.z - _corner.z) * 100), row])
		var x := BRICK_START - BRICK_SHORT * dice.randf()
		while x < to:
			var end := x + dice.randf_range(BRICK_SHORT, BRICK_LONG)
			var pale := dice.randf_range(0.07, 0.15)
			# Mortar only at a real joint: where the stretch ends, the brick goes on in the next.
			var left := x + MORTAR / 2 if x >= from else from
			var right := end - MORTAR / 2 if end <= to else to
			if right - left >= 0.02:
				_kit.box(Vector3(right - left, high - MORTAR, 0.05), 0.0, WALL.lightened(pale),
					Vector3(_corner.x + (left + right) / 2, at.y + (row + 0.5) * high, at.z))
			x = end


## The front of a wall: bricks, or the columns that lava sets into as it cools.
func _add_face(at: Vector3, width: float, top: float, hardened: bool) -> void:
	if hardened:
		_add_columns(at, width, top)
	else:
		_add_bricks(at, width, top)


## How wide a column of hardened lava is at least and at most.
const COLUMN_SLIM := 0.16
const COLUMN_WIDE := 0.28


## Columns of basalt side by side, each with a flat front between two slanting sides. Some have broken off
## lower than the others, or have a crack across. Like the bricks they go by the room and the place, so that two
## stretches next to each other are one wall.
func _add_columns(at: Vector3, width: float, top: float) -> void:
	var from := at.x - _corner.x - width / 2
	var to := from + width
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([_look, roundi((at.z - _corner.z) * 100), "columns"])
	var x := BRICK_START - COLUMN_SLIM * dice.randf()
	while x < to:
		var end := x + dice.randf_range(COLUMN_SLIM, COLUMN_WIDE)
		var out := dice.randf_range(0.02, 0.034)
		var color := CrustArt.STONE.lerp(WALL, 0.35).lightened(dice.randf_range(0.0, 0.12))
		var high := top - (top * dice.randf_range(0.08, 0.2) if dice.randf() < 0.25 else top * dice.randf_range(0.0, 0.05))
		var crack := dice.randf_range(0.3, 0.75) if dice.randf() < 0.45 else 0.0
		var side := (end - x) * 0.27
		var corners: Array[Vector2] = [Vector2(end - 0.002, 0.0), Vector2(end - side, out), Vector2(x + side, out), Vector2(x + 0.002, 0.0)]
		# Where the stretch ends, the column goes on in the next.
		var outline := PackedVector2Array()
		for i in corners.size():
			var corner := corners[i]
			if corner.x >= from and corner.x <= to:
				outline.append(corner)
			for limit: float in [to, from]:
				if i + 1 < corners.size() and corner.x > limit and corners[i + 1].x < limit:
					var cut := corner.lerp(corners[i + 1], (corner.x - limit) / (corner.x - corners[i + 1].x))
					outline.append(cut)
		if outline.size() > 2 and outline[0].x - outline[-1].x > 0.02:
			var place := Vector3(_corner.x, at.y, at.z)
			if crack > 0.0:
				_kit.prism(outline, high * crack - 0.006, 0.0, color, place, 0.25)
				_kit.prism(outline, high, high * crack + 0.006, color.lightened(0.05), place, 0.1)
			else:
				_kit.prism(outline, high, 0.0, color, place, 0.25)
		x = end


## The way out on the exit tile. To the next floor it is a stairwell: every step is lower and
## darker than the last. To the next room it is a level passage into the dark.
## The whole tile is paler than the floor, with a post in each front corner, so you see that it is
## no tile to shadow step onto. The three open sides stay free.
## What the way out is built of.
func _masonry() -> Color:
	return CrustArt.STONE.lightened(0.12) if _on_lava() else STONE


func _doorstep() -> Color:
	return CrustArt.STONE.lightened(0.06) if _on_lava() else DOORSTEP


func _add_stairs(at: Vector3) -> void:
	var stone := _doorstep().darkened(0.06)
	for post in exit_posts(_room):
		_add_post(at + post)
	var top := 0.3
	if not _stairs_down:
		# Level up to the arch, with a low round doorstep before it. Only behind the arch does it darken, in
		# thin strips without a gap, so nothing in it looks like a step or a ramp.
		_kit.box(Vector3(0.95, 0.24, 0.475 - DOOR_FRONT), 0.04, stone, at + Vector3(0, -0.12, (0.475 + DOOR_FRONT) / 2))
		var deep := (DOOR_FRONT - DOOR_BACK) / PASSAGE_FLAGS
		for i in PASSAGE_FLAGS:
			_kit.box(Vector3(STAIR_HALF * 2, 0.24, deep + 0.002), 0.0, stone.darkened(0.1 + 0.5 * i / (PASSAGE_FLAGS - 1.0)),
				at + Vector3(0, -0.12, DOOR_FRONT - deep * (i + 0.5)), Vector3.ZERO, 0.0)
		# Its shadow on the floor, its edge and its top.
		_add_half_round(at, DOORSTEP_REACH + 0.02, 0.004, _deep() if _on_lava() else _doorstep().darkened(0.3))
		# Two low steps, each with its edge and its top.
		for step: Vector2 in [Vector2(DOORSTEP_REACH, DOORSTEP_TOP), Vector2(DOORSTEP_UPPER_REACH, DOORSTEP_TOP * 2)]:
			_add_half_round(at, step.x, step.y - 0.006, _doorstep().darkened(0.12))
			_add_half_round(at, step.x - 0.03, step.y, _doorstep().lightened(0.3))
		return
	_kit.box(Vector3(0.95, 0.24, 0.475 - top + 0.03), 0.04, stone, at + Vector3(0, -0.12, (0.475 + top) / 2))
	for side in [-1, 1]:
		_kit.box(Vector3(0.475 - STAIR_HALF, 0.24, 0.78), 0.03, stone,
			at + Vector3(side * (0.475 + STAIR_HALF) / 2, -0.12, -0.08))
	for side in [-1, 1]:
		# The sides of the stairwell, below the floor.
		_kit.box(Vector3(0.06, 1.3, top - DOOR_BACK), 0.005, WALL.darkened(0.55),
			at + Vector3(side * (STAIR_HALF + 0.03), -0.72, (top + DOOR_BACK) / 2), Vector3.ZERO, 0.9)
	var turn := exit_turn(_room)
	if turn == 0:
		for i in STEPS:
			_add_step(at, top, (top - DOOR_BACK) / STEPS, i, i)
		return
	# Three wedge-shaped steps fan round the corner between the open side and the arch, and the
	# rest run straight on down. The hero steps in from the side and turns with them.
	var half := STAIR_HALF
	var pivot := Vector2(turn * half, -half)
	var edge: Array[Vector2] = [Vector2(turn * half, half), Vector2(turn * -0.046, half),
		Vector2(-turn * half, half), Vector2(-turn * half, 0.046), Vector2(-turn * half, -half)]
	var wedges: Array[Array] = [[edge[0], edge[1]], [edge[1], edge[2], edge[3]], [edge[3], edge[4]]]
	for i in wedges.size():
		var outline := PackedVector2Array([pivot])
		outline.append_array(PackedVector2Array(wedges[i]))
		var dark := 0.1 + i * 0.17
		var high := -0.12 * (i + 1)
		_kit.prism(outline, high, -1.4, _masonry().darkened(dark), at, 0.5)
		# As on the straight steps, the edge you step down from catches the light.
		var first: Vector2 = wedges[i][0]
		var along := first - pivot
		var inward := along.orthogonal().normalized() * 0.018
		if inward.dot(Vector2(wedges[i][-1]) - first) < 0:
			inward = -inward
		var middle := pivot + along / 2 + inward
		_kit.box(Vector3(0.032, 0.014, along.length() - 0.03), 0.002, _masonry().darkened(maxf(0.0, dark - 0.16)),
			at + Vector3(middle.x, high + 0.001, middle.y), Vector3(0, atan2(along.x, along.y), 0), 0.0)
	var straight := STEPS - wedges.size()
	for i in straight:
		_add_step(at, -half, (-half - DOOR_BACK) / straight, i, i + wedges.size())


## Half a round slab against the doorway of the exit.
func _add_half_round(at: Vector3, radius: float, top: float, color: Color) -> void:
	var outline := PackedVector2Array()
	for i in 25:
		outline.append(Vector2(0, DOOR_FRONT) + Vector2.from_angle(PI * i / 24) * radius)
	_kit.prism(outline, top, -0.05, color, at, 0.35)


## Where the posts with a flame stand on the exit tile, from its middle. The bars of the Warden
## stand on an edge of the tile: there the posts move in, clear of them.
static func exit_posts(room: RoomState) -> Array[Vector3]:
	var bars := gate_side(room, room.exit) if Rules.is_exit_shut(room) else Vector2i.ZERO
	var posts: Array[Vector3] = []
	for side: int in [-1, 1]:
		var post := Vector3(side * POST_OUT.x, 0, POST_OUT.y)
		if bars == Vector2i.DOWN:
			post.z -= 0.15
		elif bars.x == side:
			post.x -= side * 0.15
		posts.append(post)
	return posts


## One of them, without its flame. Low, so it hides nothing.
func _add_post(at: Vector3) -> void:
	_kit.box(Vector3(0.17, 0.1, 0.17), 0.03, _doorstep().darkened(0.15), at + Vector3(0, 0.05, 0))
	_kit.box(Vector3(0.12, 0.34, 0.12), 0.03, _doorstep(), at + Vector3(0, 0.2, 0))
	_kit.box(Vector3(0.17, 0.07, 0.17), 0.03, _doorstep().lightened(0.2), at + Vector3(0, POST_TOP - 0.035, 0))


## One straight step of the exit stairs. `index` counts along the run that starts at `from`, and
## `down` counts from the floor: every step is lower and darker than the last.
func _add_step(at: Vector3, from: float, deep: float, index: int, down: int) -> void:
	var dark := clampf(0.1 + down * 0.17, 0.0, 1.0)
	var middle := at + Vector3(0, -0.12 * (down + 1), from - deep * (index + 0.5))
	_kit.box(Vector3(STAIR_HALF * 2, 0.3, deep), 0.012, _masonry().darkened(dark),
		middle + Vector3(0, -0.15, 0), Vector3.ZERO, 0.0)
	# The step above throws a shadow, and the edge catches the light.
	_kit.box(Vector3(STAIR_HALF * 2, 0.01, deep * 0.4), 0.002, _masonry().darkened(minf(1.0, dark + 0.35)),
		middle + Vector3(0, 0.001, deep * 0.3), Vector3.ZERO, 0.0)
	_kit.box(Vector3(STAIR_HALF * 2, 0.014, deep * 0.14), 0.002, _masonry().darkened(maxf(0.0, dark - 0.12)),
		middle + Vector3(0, 0.001, -deep * 0.42), Vector3.ZERO, 0.0)


## Where the hero came in through the back wall: an arch like the way out, dark against the bricks.
func _add_entrance() -> void:
	if entrance_side(_room) != Vector2i.UP:
		return
	var at := CritterPlan.tile_center(_room.hero, _room.size)
	_add_doorway(at, false)
	_kit.box(Vector3(0.62, SPRING + 0.3, 0.02), 0.001, Color.BLACK, at + Vector3(0, (SPRING + 0.3) / 2, -0.47),
		Vector3.ZERO, 0.0)


## Where the hero came in at a side or at the front: a path that leads to its tile from outside the
## room, and fades away. Level and plain between the rooms of a floor: stairs that come down only
## where the hero came from another floor. Low near the room, so that it never hides the hero.
## A mesh of its own, because it is see-through where it fades. Null if there is none.
func _make_way_in() -> MeshInstance3D:
	var side := entrance_side(_room)
	if side == Vector2i.ZERO or side == Vector2i.UP:
		return null
	var kit := MeshKit.new()
	var hardened := _is_hardened(_room.hero)
	var floor_color := CrustArt.STONE if hardened else FLOOR.lerp(FLOOR_DARK, 0.4)
	var turn := Vector3(0, atan2(side.x, side.y), 0)
	# Built as if the stairs lead towards the camera, then turned to the right side.
	var place := Transform3D(Basis.from_euler(turn), CritterPlan.tile_center(_room.hero, _room.size))
	# A level path is as long as the stairs, in thin strips: so it darkens evenly, and nothing in
	# it looks like a step.
	var count := ENTRANCE_STEPS if _stairs_in else ENTRANCE_STEPS * 4
	var deep := 0.17 * ENTRANCE_STEPS / count
	for i in count:
		var top := SILL + (ENTRANCE_RISE * (i + 1) if _stairs_in else 0.0)
		# Gone a little over halfway, so that it does not reach far out of the room. It fades to
		# nothing, not to a colour: whatever lies around the room shows through.
		var fade := minf(i / (count - 1.0) / ENTRANCE_SHOWN, 1.0)
		if fade >= 1.0:
			break
		var middle := Vector3(0, 0, 0.5 + deep * (i + 0.5))
		# The floor of the room, running on.
		kit.box(Vector3(STAIR_HALF * 2, top + 0.3, deep), 0.012 if _stairs_in else 0.0, Color(floor_color, 1.0 - fade),
			place * (middle + Vector3(0, (top - 0.3) / 2, 0)), turn, 0.0)
		if _stairs_in:
			# The front edge of every step catches the light. A level path has no steps to show.
			kit.box(Vector3(STAIR_HALF * 2, 0.014, deep * 0.16), 0.002, Color(floor_color.lightened(0.15) if hardened else FLOOR.lightened(0.12), 1.0 - fade),
				place * (middle + Vector3(0, top + 0.001, -deep * 0.42)), turn, 0.0)
	var way_in := kit.build_node()
	way_in.name = "WayIn"
	way_in.material_override = fading_stone_material()
	return way_in


## A stone arch over the stairs, open to the dark behind it.
## `deep` is how far the dark behind it goes down: far, where stairs lead down through it.
func _add_doorway(at: Vector3, deep := true) -> void:
	var front := at + Vector3(0, 0, DOOR_FRONT)
	var body := _masonry().darkened(0.42)
	for side in [-1, 1]:
		_kit.box(Vector3(0.17, SPRING, 0.45), 0.02, body,
			front + Vector3(side * 0.385, SPRING / 2, -0.26))
	for i in 9:
		var angle := PI * (i + 0.5) / 9
		_kit.box(Vector3(0.18, 0.18, 0.45), 0.01, body,
			front + Vector3(-cos(angle) * 0.38, SPRING + sin(angle) * 0.38, -0.26),
			Vector3(0, 0, PI / 2 - angle), 0.0)
	if deep:
		_kit.box(Vector3(0.9, 2.0, 0.04), 0.001, Color.BLACK, at + Vector3(0, -0.45, DOOR_BACK - 0.02),
			Vector3.ZERO, 0.0)
	else:
		# The dark in the opening, in two pieces that stay inside the arch: one sheet as wide as the
		# arch shows at its corners when the arch stands free, as in its picture.
		for piece: Vector2 in [Vector2(0.76, SPRING + 0.2), Vector2(0.5, SPRING + 0.38)]:
			_kit.box(Vector3(piece.x, piece.y, 0.04), 0.001, Color.BLACK, at + Vector3(0, piece.y / 2, DOOR_FRONT - 0.3),
				Vector3.ZERO, 0.0)
	if _on_lava():
		# It glows in the joints between the blocks.
		for side in [-1, 1]:
			_kit.box(Vector3(0.12, SPRING, 0.06), 0.0, _deep(), front + Vector3(side * 0.385, SPRING / 2, 0.02), Vector3.ZERO, 0.0)
		for i in 14:
			var angle := PI * (i + 0.5) / 14
			_kit.box(Vector3(0.1, 0.13, 0.06), 0.0, _deep(), front + Vector3(-cos(angle) * 0.375, SPRING + sin(angle) * 0.375, 0.02),
				Vector3(0, 0, PI / 2 - angle), 0.0)
	for i in 7:
		var angle := PI * (i + 0.5) / 7
		var key := i == 3
		_kit.box(Vector3(0.17, 0.2 if not key else 0.25, 0.14), 0.035,
			_masonry().lightened(0.18 if key else _random.randf() * 0.08),
			front + Vector3(-cos(angle) * 0.375, SPRING + sin(angle) * 0.375, 0),
			Vector3(0, 0, PI / 2 - angle), 0.15)
	for side in [-1, 1]:
		for i in 3:
			_kit.box(Vector3(0.17, SPRING / 3 - 0.015, 0.14), 0.035, _masonry().lightened(_random.randf() * 0.08),
				front + Vector3(side * 0.385, SPRING * (i + 0.5) / 3, 0), Vector3.ZERO, 0.15)


## Thin layers of darkness, so whoever walks in fades away bit by bit.
func _add_fog(root: Node3D, at: Vector3) -> void:
	var layers := 9
	var fog := DoorFog.new()
	fog.name = "DoorFog"
	root.add_child(fog)
	for i in layers:
		var mesh := QuadMesh.new()
		mesh.size = Vector2(STAIR_HALF * 2, 2.1)
		var layer := MeshInstance3D.new()
		layer.mesh = mesh
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.position = at + Vector3(0, 0.02, lerpf(DOOR_FRONT - 0.04, DOOR_BACK + 0.04, i / (layers - 1.0)))
		fog.add_layer(layer)


## How far apart two torches hang at least, in tiles.
const TORCH_APART := 2.6
const TORCH_HIGH := 0.85


## Where the torches of a room hang: a few, on the back wall or on the face of a wall tile that is
## high enough, picked by the look of the room and never close to each other.
static func torch_spots(room: RoomState, room_look: Variant = null) -> Array[Vector3]:
	var places: Array[Vector3] = []
	for x in room.size.x:
		# Not in the doorway, and not behind a wall tile that hides it.
		var tile := Vector2i(x, 0)
		if tile == room.exit or room.walls.has(tile):
			continue
		places.append(Vector3(CritterPlan.tile_center(tile, room.size).x, TORCH_HIGH, -room.size.y / 2.0 + 0.02))
	if BACK_TOP > TORCH_HIGH + 0.3:
		var walls: Array[Vector2i] = []
		walls.assign(room.walls.keys())
		walls.sort()
		for tile in walls:
			# Only on a face that you see, with floor in front of it.
			if tile.y < room.size.y - 1 and not room.walls.has(tile + Vector2i.DOWN) and wall_top(room, tile) > TORCH_HIGH + 0.3:
				places.append(CritterPlan.tile_center(tile, room.size) + Vector3(0, TORCH_HIGH, 0.5))
	# Each place has its own lot, so that a wall more in the builder moves as few as can be.
	var seed: int = look(room) if room_look == null else room_look
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return hash([seed, a]) < hash([seed, b]))
	var most := clampi(roundi(room.size.x * room.size.y / 12.0), 2, 5)
	var spots: Array[Vector3] = []
	for place in places:
		if spots.size() < most and spots.all(func(spot: Vector3) -> bool: return spot.distance_to(place) >= TORCH_APART):
			spots.append(place)
	return spots


func _add_torches(root: Node3D) -> void:
	for spot in torch_spots(_room, _look):
		var torch := Torch.new()
		torch.position = spot
		root.add_child(torch)
