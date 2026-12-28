class_name MoltenGate
extends Node3D
## What a boss keeps shut on the floor of hardened lava: a heap of rock, still molten in between, on the edge of its tile.
## It does not sink like the bars on the other floors: with the boss down it cools and falls apart.

const TIME := 0.55
## Each rock: where along the edge and how high, and how large. Two rows, the upper one over the joints of the lower.
const ROCKS: Array[Array] = [
	[-0.32, 0.15, Vector3(0.33, 0.34, 0.3)], [0.01, 0.17, Vector3(0.34, 0.38, 0.33)], [0.33, 0.14, Vector3(0.31, 0.32, 0.29)],
	[-0.19, 0.44, Vector3(0.35, 0.3, 0.27)], [0.17, 0.46, Vector3(0.34, 0.31, 0.28)],
	[-0.03, 0.68, Vector3(0.28, 0.24, 0.23)],
]

var _rocks: Array[Node3D] = []
var _core: MeshInstance3D


## Lies towards `side` of its tile.
static func make(side: Vector2i) -> MoltenGate:
	var gate := MoltenGate.new()
	var along := Vector3(side.y, 0, side.x).abs()
	var out := Vector3(side.x, 0, side.y) * DungeonArt.BARS_OUT
	var turn := 0.0 if side.x == 0 else PI / 2
	for i in ROCKS.size():
		var rock: Array = ROCKS[i]
		var size: Vector3 = rock[2]
		var kit := MeshKit.new()
		kit.box(size, 0.07, CrustArt.STONE.lightened(0.05 + 0.05 * (i % 3)), Vector3.ZERO,
			Vector3(0.12 * sin(i * 2.1), 0.25 * sin(i * 1.3), 0.14 * cos(i * 2.7)), 0.4)
		var node := kit.build_node()
		node.position = out + along * float(rock[0]) + Vector3(0, float(rock[1]), 0)
		node.rotation.y = turn
		gate._rocks.append(node)
		gate.add_child(node)
	# The glow between the rocks: it shows only where they leave a gap.
	var core := MeshKit.new()
	core.box(Vector3(0.84, 0.32, 0.27), 0.05, Color.WHITE, Vector3(0, 0.16, 0), Vector3.ZERO, 0.0)
	core.box(Vector3(0.6, 0.34, 0.24), 0.05, Color.WHITE, Vector3(0, 0.42, 0), Vector3.ZERO, 0.0)
	gate._core = core.build_node()
	gate._core.material_override = MeshKit.flat_material(CrustArt.YELLOW_HOT)
	gate._core.position = out
	gate._core.rotation.y = turn
	gate.add_child(gate._core)
	return gate


## The glow dies, and then the rocks fall: the top ones first, each its own way.
func crumble(tween: Tween, delay: float) -> void:
	tween.tween_property(_core, "material_override:albedo_color", CrustArt.STONE.darkened(0.6), TIME * 0.4).set_delay(delay)
	tween.tween_property(_core, "scale", Vector3(1, 0.01, 1), TIME * 0.5).set_delay(delay + TIME * 0.3)
	for i in _rocks.size():
		var rock := _rocks[i]
		var start := delay + TIME * (0.3 + 0.07 * (_rocks.size() - 1 - i))
		var way := Vector3(sin(i * 2.4), 0, cos(i * 1.9)) * 0.16
		tween.tween_property(rock, "position", Vector3(rock.position.x, 0.05, rock.position.z) + way, TIME * 0.55).set_delay(start) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tween.tween_property(rock, "rotation", rock.rotation + Vector3(1.3 * sin(i * 1.7), 0.8, 1.4 * cos(i * 2.2)), TIME * 0.5).set_delay(start)
		tween.tween_property(rock, "scale", Vector3.ONE * 0.01, TIME * 0.6).set_delay(start + TIME * 0.45) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
