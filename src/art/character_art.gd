class_name CharacterArt
extends RefCounted
## The models of the rogue and the skeletons. Their front points along +Z.
## Each model is made once and then shared.

const BONE := Color("ece0c4")
const SOCKET := Color("2a2138")
const STEEL := Color("dfe6ee")
const ARMOR := Color("8f9bb0")
const GOLD := Color("e0a83c")
const WOOD := Color("8a6140")
const LEATHER := Color("6f5142")
const GREEN := Color("3f9b74")
const BLUE := Color("4a7fc4")
const RED := Color("c94a45")
const GLOW := Color("ffc63d")
const HERO := -1
const ROGUE := preload("res://src/art/rogue.glb")
const GUARD := preload("res://src/art/guard.glb")
const PATROL := preload("res://src/art/patrol.glb")
const HUNTER := preload("res://src/art/hunter.glb")
const BULL := preload("res://src/art/bull.glb")
const RINGER := preload("res://src/art/ringer.glb")
const WARDEN := preload("res://src/art/warden.glb")
const GUARD_HAND := Vector3(0.27, 0.36, 0.1)

static var _made: Dictionary[int, CharacterArt] = {}

var body: ArrayMesh
var head: ArrayMesh
## Height of the neck, around which the head tilts.
var neck: float
var eye_color: Color
## Where the right eye is, on the head.
var eye: Vector3
var eye_size: Vector3
## A loose part that swings while its owner stands still, or null. Drawn around `dangle_at`.
var dangle: ArrayMesh
var dangle_at: Vector3
## It sits on the head and tips with it, and `dangle_at` is counted from the neck.
var dangle_on_head := false
## The armour is part of what dangles and swings with it: counted from where that hangs.
var armour_on_dangle := false
## How far it hangs away from the body, so that swinging never takes it inside.
var dangle_lean := 0.0
## The body it has in stealth instead of `body`, or null.
var ghost: ArrayMesh
## What it holds in its hand, or null. Drawn around the fist, which is at `weapon_at`, with the
## blade pointing down.
var weapon: ArrayMesh
var weapon_at: Vector3
## How the hand holds it at rest.
var weapon_turn: Vector3
## What it carries on its other arm, or null, where that is and how it is held.
var shield: ArrayMesh
var shield_at: Vector3
var shield_turn: Vector3
## Pieces that come off one by one, with every hit but the last.
var armour: Array[ArrayMesh] = []
## How far the first piece of armour, with the pads, sinks once the piece that held it up is gone.
var slump := 0.0
## Shoulder pads that never come off: where they sit, and where they hang once all armour is gone. Then the piece weighs
## `bare_weight`, see `weight`.
var pads: Array[ArrayMesh] = []
var pads_at: Array[Transform3D] = []
var pads_bare: Array[Transform3D] = []
var bare_weight := 0.0
## The light the loose part gives off. See-through means none.
var glow := Color(0, 0, 0, 0)
## Where that light is, counted from the loose part.
var glow_at := Vector3(0, -0.1, 0.05)
## How much it moves while standing still.
var sway := 1.0
var blinks := true
## Skeletons cock their skull now and then, with a rattle.
var rattles := false
## Above 0 it stands dead still and rocks when it moves, see `Heft`. The guard weighs 1.
var weight := 0.0
## How it moves otherwise.
var gait := Gait.Kind.NONE
## The bones of the parts that bend.
var rigs: Dictionary[Mesh, Rig] = {}


static func hero() -> CharacterArt:
	return _get_or_make(HERO)


static func enemy(kind: EnemyState.Kind) -> CharacterArt:
	return _get_or_make(kind)


static func _get_or_make(kind: int) -> CharacterArt:
	if not _made.has(kind):
		var art := CharacterArt.new()
		match kind:
			HERO: art._make_rogue()
			EnemyState.Kind.GUARD: art._make_guard()
			EnemyState.Kind.PATROL: art._make_patrol()
			EnemyState.Kind.HUNTER: art._make_hunter()
			EnemyState.Kind.BULL: art._make_bull()
			EnemyState.Kind.RINGER: art._make_ringer()
			EnemyState.Kind.WARDEN: art._make_warden()
		art.rattles = kind != HERO
		_made[kind] = art
	return _made[kind]


## Modelled in Blender, by tools/make_rogue.py. The robe, the hood and the scarf bend: see `Flow`.
func _make_rogue() -> void:
	var file := ROGUE.instantiate()
	body = _take(file, "Robe")
	# In stealth it is a ghost: no feet, long uneven tatters for a hem, and thinning out towards the floor.
	ghost = _take(file, "Ghost")
	head = _take(file, "Hood")
	# Wound twice round the neck, with two tails down its back.
	dangle = _take(file, "Scarf")
	neck = 0.52
	dangle_at = Vector3(0, neck, 0)
	# The dagger in a reverse grip: the blade comes out under the fist, along the arm. It is a
	# part of its own, drawn around the fist, so the hand can raise it and stab.
	weapon = _take(file, "Dagger")
	weapon_at = Vector3(0.2, 0.4, 0.27)
	# The fist in front of the body, the blade lying along the arm with its point out to the side.
	weapon_turn = Vector3(0, 0, 1.4)
	file.free()
	eye_color = Color("fff0c8")
	eye = Vector3(0.08, 0.2, 0.285)
	eye_size = Vector3(0.036, 0.055, 0.02)


## One part out of a model file, with its bones if it has any.
func _take(file: Node, part: String) -> ArrayMesh:
	var node: MeshInstance3D = file.find_child(part)
	if node.skin != null:
		rigs[node.mesh] = Rig.of(node.get_node(node.skeleton), node.skin)
	return node.mesh


## Modelled in Blender, by tools/make_guard.py. A stiff bell of leather on an iron foot, which `Heft` rocks like a
## heavy chess piece.
func _make_guard() -> void:
	var file := GUARD.instantiate()
	body = _take(file, "Body")
	head = _take(file, "Head")
	shield = _take(file, "Shield")
	shield_at = Vector3(-0.2, 0.32, 0.24)
	shield_turn = Vector3(-0.25, -0.2, 0)
	# The sword and the hand that holds it, which weighs it while standing still.
	dangle = _take(file, "Sword")
	dangle_at = GUARD_HAND + Vector3(0, 0.02, 0)
	file.free()
	neck = 0.47
	eye_color = SOCKET
	eye = Vector3(0.09, 0.2, 0.215)
	eye_size = Vector3(0.03, 0.035, 0.02)
	sway = 0.5
	weight = 1.0


## The one that walks its round, modelled in Blender by tools/make_patrol.py. A candle is stuck on its skull in its own
## wax and lights its way, and it carries a pike upright in its hand. Its collar is open in front, so it shows from
## behind which way it goes.
func _make_patrol() -> void:
	var file := PATROL.instantiate()
	body = _take(file, "Body")
	head = _take(file, "Head")
	# The flame of the candle, which wavers and gives light. It stands on the wick.
	dangle = _take(file, "Flame")
	file.free()
	dangle_on_head = true
	dangle_at = Vector3(0, 0.55, 0)
	glow = Color("ffcf7a")
	# Well above the skull, or the wax and the bone under it burn out to white.
	glow_at = Vector3(0, 0.62, 0.1)
	neck = 0.47
	eye_color = SOCKET
	eye = Vector3(0.078, 0.2, 0.215)
	eye_size = Vector3(0.03, 0.035, 0.02)
	sway = 0.8
	gait = Gait.Kind.SWAY


## The one that runs you down, modelled in Blender by tools/make_hunter.py. It carries nothing: it bites.
func _make_hunter() -> void:
	var file := HUNTER.instantiate()
	body = _take(file, "Body")
	head = _take(file, "Head")
	file.free()
	neck = 0.47
	eye = Vector3(0.128, 0.266, 0.196)
	eye_color = GLOW
	eye_size = Vector3(0.045, 0.05, 0.024)
	sway = 0.7
	blinks = false
	gait = Gait.Kind.LEAP


## A round red bag with a studded belt, under a big round skull with grey horns tipped with gold. After pictures the
## user brought. Modelled in Blender by tools/make_bull.py.
func _make_bull() -> void:
	var file := BULL.instantiate()
	body = _take(file, "Body")
	head = _take(file, "Head")
	armour = [_take(file, "PlateLeft"), _take(file, "PlateRight")]
	# It hangs from the holes of its nose and goes where the head goes.
	dangle = _take(file, "Ring")
	file.free()
	dangle_on_head = true
	dangle_at = Vector3(0, 0.12, 0.335)
	neck = 0.58
	eye_color = GLOW
	eye = Vector3(0.152, 0.285, 0.23)
	eye_size = Vector3(0.048, 0.052, 0.03)
	sway = 0.7
	blinks = false
	gait = Gait.Kind.SQUASH


## A small hooded hunchback, bent far forward under a great bell on its back, after a picture the user brought. The bell
## hangs between two posts, held where their gold bands are, and a lantern hangs from an iron hook on one of them. A
## piece breaks out of the lip of the bell with each of the first hits. Modelled in Blender by tools/make_ringer.py.
func _make_ringer() -> void:
	var file := RINGER.instantiate()
	body = _take(file, "Body")
	head = _take(file, "Head")
	dangle = _take(file, "Bell")
	armour = [_take(file, "LipLeft"), _take(file, "LipRight")]
	file.free()
	# Further back, and it sticks into the hero who stands behind him to stab him.
	dangle_at = Vector3(0, 0.98, -0.295)
	dangle_lean = 0.05
	armour_on_dangle = true
	neck = 0.42
	eye = Vector3(0.104, 0.223, 0.613)
	eye_color = GLOW
	eye_size = Vector3(0.047, 0.052, 0.026)
	sway = 0.6
	blinks = false


## A skinny skeleton in armour that is far too big for it. Two gates knock it off him. They come from below, so first the
## band round his foot goes, and the shell sinks down around him. Then the shell goes too, and the shoulder pads slide
## down over his back. No arms, no weapon and no keys: he is no jailer. Modelled in Blender by tools/make_warden.py.
func _make_warden() -> void:
	var file := WARDEN.instantiate()
	body = _take(file, "Body")
	head = _take(file, "Head")
	armour = [_take(file, "Shell"), _take(file, "Band")]
	pads = [_take(file, "PadLeft"), _take(file, "PadRight")]
	for side: float in [-1.0, 1.0]:
		pads_at.append(Transform3D(Basis.from_euler(Vector3(0, 0, -side * 0.5)), Vector3(side * 0.435, 0.6, 0)))
	# One half over the other down his back, and neither quite straight. Side by side they look like a bottom.
	pads_bare = [
		Transform3D(Basis.from_euler(Vector3(-1.0, 0, 0)) * Basis(Vector3.UP, PI / 2 + 0.16), Vector3(-0.02, 0.57, -0.15)),
		Transform3D(Basis.from_euler(Vector3(-1.35, 0, 0)) * Basis(Vector3.UP, PI / 2 - 0.14), Vector3(0.03, 0.35, -0.1)),
	]
	slump = 0.36
	bare_weight = 0.7
	file.free()
	neck = 0.66
	eye_color = Color("ff8a3c")
	eye = Vector3(0.09, 0.2, 0.215)
	eye_size = Vector3(0.041, 0.047, 0.02)
	sway = 0.5
	blinks = false
	weight = 1.35
