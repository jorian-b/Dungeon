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
## Pieces that come off one by one, with every hit but the last.
var armour: Array[ArrayMesh] = []
## The light the loose part gives off. See-through means none.
var glow := Color(0, 0, 0, 0)
## Where that light is, counted from the loose part.
var glow_at := Vector3(0, -0.1, 0.05)
## How much it moves while standing still.
var sway := 1.0
var blinks := true
## Skeletons cock their skull now and then, with a rattle.
var rattles := false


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


func _make_rogue() -> void:
	const GHOST_TATTERS := 8
	var kit := MeshKit.new()
	kit.ball(Vector3(0.3, 0.09, 0.28), GREEN.darkened(0.35), Vector3(0, 0.09, 0))
	kit.cone(0.3, 0.14, 0.44, GREEN, Vector3(0, 0.31, 0), Vector3.ZERO, 0.4)
	kit.ball(Vector3(0.2, 0.075, 0.19), GOLD, Vector3(0, 0.52, 0))
	body = kit.build()

	# In stealth it is a ghost: no feet, a tattered hem, and thinning out towards the floor.
	kit = MeshKit.new()
	# The robe stops well above the floor, and long uneven tatters hang from it.
	kit.cone(0.29, 0.14, 0.34, GREEN, Vector3(0, 0.36, 0), Vector3.ZERO, 0.4)
	for i in GHOST_TATTERS:
		var around := Vector3(0.21, 0, 0).rotated(Vector3.UP, TAU * i / GHOST_TATTERS)
		var long: float = [0.34, 0.2, 0.42, 0.26][i % 4]
		kit.cone(0.0, 0.1, long, GREEN.darkened(0.1), around + Vector3(0, 0.2 - long / 2, 0), Vector3.ZERO, 0.0)
	kit.fade_out(-0.12, 0.34)
	kit.ball(Vector3(0.2, 0.075, 0.19), GOLD, Vector3(0, 0.52, 0))
	ghost = kit.build()

	# The dagger in a reverse grip: the blade comes out under the fist, along the arm. It is a
	# part of its own, drawn around the fist, so the hand can raise it and stab.
	kit = MeshKit.new()
	kit.ball(Vector3.ONE * 0.075, GREEN)
	kit.cone(0.03, 0.03, 0.2, WOOD)
	kit.ball(Vector3.ONE * 0.04, GOLD, Vector3(0, 0.11, 0))
	kit.box(Vector3(0.05, 0.035, 0.14), 0.015, GOLD, Vector3(0, -0.095, 0))
	kit.cone(0.0, 0.052, 0.3, STEEL, Vector3(0, -0.26, 0), Vector3.ZERO, 0.0)
	weapon = kit.build()
	weapon_at = Vector3(0.2, 0.4, 0.27)
	# The fist in front of the body, the blade lying along the arm with its point out to the side.
	weapon_turn = Vector3(0, 0, 1.4)

	# The tail of the scarf hangs from the back of the neck.
	kit = MeshKit.new()
	kit.box(Vector3(0.12, 0.3, 0.05), 0.02, GOLD, Vector3(-0.03, -0.13, -0.05), Vector3(0.35, 0, -0.25))
	dangle = kit.build()
	dangle_at = Vector3(-0.1, 0.53, -0.18)
	dangle_lean = 0.24

	kit = MeshKit.new()
	var hood := GREEN.lightened(0.12)
	kit.ball(Vector3(0.28, 0.27, 0.27), hood, Vector3(0, 0.2, 0))
	kit.cone(0.2, 0.09, 0.2, hood, Vector3(0, 0.37, -0.14), Vector3(-0.9, 0, 0), 0.0)
	kit.cone(0.09, 0.02, 0.18, hood, Vector3(0, 0.42, -0.31), Vector3(-1.7, 0, 0), 0.0)
	kit.ball(Vector3(0.2, 0.18, 0.1), Color("1d1830"), Vector3(0, 0.18, 0.2), Vector3.ZERO, 0.0)
	head = kit.build()
	neck = 0.52
	eye_color = Color("fff0c8")
	eye = Vector3(0.08, 0.19, 0.29)
	eye_size = Vector3(0.036, 0.055, 0.02)


func _make_guard() -> void:
	var kit := MeshKit.new()
	# A bag like the others, down to the floor and without legs, in worn leather: next to it the
	# skull reads as bone.
	kit.ball(Vector3(0.25, 0.07, 0.25), LEATHER.darkened(0.3), Vector3(0, 0.07, 0))
	kit.cone(0.25, 0.15, 0.42, LEATHER, Vector3(0, 0.27, 0), Vector3.ZERO, 0.35)
	kit.cone(0.215, 0.205, 0.06, ARMOR, Vector3(0, 0.27, 0))
	kit.cone(0.18, 0.18, 0.05, ARMOR, Vector3(-0.19, 0.32, 0.23), Vector3(PI / 2 - 0.25, -0.2, 0), 0.1)
	kit.ball(Vector3(0.06, 0.06, 0.05), GOLD, Vector3(-0.195, 0.33, 0.26))
	body = kit.build()

	# The sword and the hand that holds it, which weighs it while standing still. The blade ends
	# in a slight point.
	kit = MeshKit.new()
	kit.ball(Vector3.ONE * 0.06, BONE, Vector3(0, -0.02, 0))
	kit.cone(0.024, 0.024, 0.14, WOOD, Vector3.ZERO, Vector3(PI / 2, 0, 0), 0.0)
	kit.box(Vector3(0.16, 0.04, 0.04), 0.015, GOLD, Vector3(0, 0, 0.08))
	kit.box(Vector3(0.07, 0.025, 0.34), 0.008, STEEL, Vector3(0, 0, 0.27), Vector3.ZERO, 0.0)
	kit.box(Vector3(0.0495, 0.025, 0.0495), 0.0, STEEL, Vector3(0, 0, 0.44), Vector3(0, PI / 4, 0), 0.0)
	dangle = kit.build()
	dangle_at = GUARD_HAND + Vector3(0, 0.02, 0)

	kit = MeshKit.new()
	_add_skull(kit)
	# A cap straight on the skull and shaped like it, with its rim just above the eyes.
	kit.ball(Vector3(0.25, 0.16, 0.23), ARMOR, Vector3(0, 0.3, 0))
	kit.cone(0.275, 0.255, 0.045, ARMOR.lightened(0.15), Vector3(0, 0.305, 0))
	kit.ball(Vector3(0.04, 0.05, 0.04), ARMOR.lightened(0.25), Vector3(0, 0.46, 0))
	head = kit.build()
	sway = 0.5


## The one that walks its round. A candle is stuck on its skull in its own wax and lights its way,
## and it carries a pike upright in its hand.
func _make_patrol() -> void:
	const NIGHT := Color("3f5f96")
	const WAX := Color("efe6cf")
	const HAND := Vector3(0.27, 0.38, 0.1)
	const PIKE := 1.25
	const PIKE_TILT := 0.16
	var kit := MeshKit.new()
	_add_legs(kit)
	kit.cone(0.26, 0.15, 0.37, NIGHT, Vector3(0, 0.31, 0), Vector3.ZERO, 0.4)
	kit.cone(0.225, 0.21, 0.05, GOLD, Vector3(0, 0.26, 0))
	# A short cape over the shoulders.
	kit.cone(0.23, 0.13, 0.13, NIGHT.darkened(0.25), Vector3(0, 0.46, 0), Vector3.ZERO, 0.2)
	# The pike, in the right hand: its butt by the foot, its point high above the head and a
	# little ahead.
	var along := Vector3(0, cos(PIKE_TILT), sin(PIKE_TILT))
	var butt := HAND - along * 0.32
	kit.ball(Vector3.ONE * 0.06, BONE, HAND)
	kit.cone(0.022, 0.022, PIKE, WOOD, butt + along * PIKE / 2, Vector3(PIKE_TILT, 0, 0), 0.0)
	kit.cone(0.04, 0.03, 0.04, GOLD, butt + along * (PIKE + 0.01), Vector3(PIKE_TILT, 0, 0))
	kit.cone(0.05, 0.0, 0.3, STEEL, butt + along * (PIKE + 0.18), Vector3(PIKE_TILT, 0, 0), 0.0)
	body = kit.build()

	# The flame of the candle, which wavers and gives light.
	kit = MeshKit.new()
	kit.cone(0.04, 0.0, 0.11, Color("ffcf7a"), Vector3(0, 0.055, 0), Vector3.ZERO, 0.0)
	kit.ball(Vector3.ONE * 0.025, Color("fff3c4"), Vector3(0, 0.025, 0), Vector3.ZERO, 0.0)
	dangle = kit.build()
	glow = Color("ffcf7a")
	sway = 0.8

	kit = MeshKit.new()
	_add_skull(kit)
	# Wax that ran down the skull, and the stub that is left.
	kit.ball(Vector3(0.15, 0.05, 0.14), WAX, Vector3(0, 0.4, 0))
	kit.ball(Vector3(0.04, 0.07, 0.03), WAX, Vector3(0.13, 0.34, 0.1))
	kit.ball(Vector3(0.035, 0.06, 0.03), WAX, Vector3(-0.15, 0.35, -0.02))
	kit.cone(0.06, 0.055, 0.13, WAX, Vector3(0, 0.48, 0), Vector3.ZERO, 0.1)
	kit.cone(0.008, 0.008, 0.03, SOCKET, Vector3(0, 0.555, 0), Vector3.ZERO, 0.0)
	head = kit.build()
	# The flame stands on the wick.
	dangle_on_head = true
	# Well above the skull, or the wax and the bone under it burn out to white.
	glow_at = Vector3(0, 0.5, 0.1)
	dangle_at = Vector3(0, 0.56, 0)


func _make_hunter() -> void:
	var kit := MeshKit.new()
	kit.ball(Vector3(0.31, 0.09, 0.29), RED.darkened(0.4), Vector3(0, 0.09, 0))
	kit.cone(0.31, 0.15, 0.44, RED, Vector3(0, 0.31, 0), Vector3.ZERO, 0.45)
	# It carries nothing: it bites.
	body = kit.build()

	# The skull of a mastiff: wide and heavy, with a jaw that sticks out and fangs that point up
	# from it, small ears, and a spiked collar. It is the one that runs you down.
	kit = MeshKit.new()
	kit.ball(Vector3(0.26, 0.2, 0.21), BONE, Vector3(0, 0.2, 0))
	kit.box(Vector3(0.3, 0.1, 0.22), 0.04, BONE.darkened(0.12), Vector3(0, 0.05, 0.12))
	kit.box(Vector3(0.2, 0.1, 0.14), 0.04, BONE.darkened(0.04), Vector3(0, 0.14, 0.17))
	kit.ball(Vector3(0.045, 0.035, 0.03), SOCKET, Vector3(0, 0.17, 0.25), Vector3.ZERO, 0.0)
	kit.cone(0.2, 0.2, 0.06, RED.darkened(0.3), Vector3(0, -0.01, -0.02), Vector3.ZERO, 0.1)
	for spike in 6:
		var way := TAU * (spike + 0.5) / 6.0
		kit.cone(0.022, 0.0, 0.07, STEEL, Vector3(sin(way) * 0.225, -0.01, cos(way) * 0.225 - 0.02), Vector3(PI / 2, way, 0), 0.0)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.062, 0.06, 0.04), SOCKET, Vector3(side * 0.11, 0.24, 0.17), Vector3.ZERO, 0.0)
		kit.cone(0.028, 0.0, 0.09, Color("f6f1e4"), Vector3(side * 0.1, 0.13, 0.22), Vector3.ZERO, 0.0)
		kit.cone(0.06, 0.0, 0.1, BONE.darkened(0.1), Vector3(side * 0.2, 0.38, -0.04), Vector3(0, 0, -side * 0.6), 0.0)
	head = kit.build()
	neck = 0.47
	eye = Vector3(0.11, 0.24, 0.205)
	eye_color = GLOW
	eye_size = Vector3(0.035, 0.04, 0.02)
	sway = 0.7
	blinks = false


const HORN_RINGS := 9
## The holes of the bull's nose: how far each is from the middle and how high on the head, and
## the ring that goes through both.
const NOSTRIL := 0.085
const NOSTRIL_HIGH := 0.12
const RING := 0.1
const RING_RINGS := 15


## A round red bag with a studded belt, under a big round skull with grey
## horns tipped with gold. After pictures the user brought.
func _make_bull() -> void:
	const HIDE := Color("9c3f45")
	const HORN := Color("8b8b93")
	const BELT_AT := 0.3
	var kit := MeshKit.new()
	# A round red bag, with a studded belt round its middle.
	kit.ball(Vector3(0.39, 0.31, 0.37), HIDE, Vector3(0, 0.31, 0), Vector3.ZERO, 0.4)
	kit.cone(0.4, 0.4, 0.075, GOLD, Vector3(0, BELT_AT, 0), Vector3.ZERO, 0.15)
	kit.box(Vector3(0.15, 0.11, 0.05), 0.02, GOLD.lightened(0.15), Vector3(0, BELT_AT, 0.385))
	for stud in 10:
		var way := TAU * (stud + 0.5) / 10.0
		kit.ball(Vector3.ONE * 0.024, GOLD.lightened(0.25), Vector3(sin(way) * 0.4, BELT_AT, cos(way) * 0.4))
	body = kit.build()

	# The plates on its shoulders: grey iron with a gold rim and a spike.
	for side: float in [-1.0, 1.0]:
		kit = MeshKit.new()
		var tilt := Vector3(0, 0, -side * 0.5)
		kit.ball(Vector3(0.215, 0.07, 0.235), GOLD, Vector3(side * 0.345, 0.535, -0.02), tilt)
		kit.ball(Vector3(0.2, 0.13, 0.22), ARMOR, Vector3(side * 0.33, 0.57, -0.02), tilt)
		kit.cone(0.06, 0.0, 0.2, STEEL.darkened(0.2), Vector3(side * 0.42, 0.7, -0.02), Vector3(0, 0, -side * 0.6), 0.1)
		armour.append(kit.build())

	kit = MeshKit.new()
	# A big round skull with wide open sockets, a short muzzle and ears. It has no mouth: only
	# the two holes of its nose, with the ring between them.
	kit.ball(Vector3(0.31, 0.25, 0.27), BONE, Vector3(0, 0.25, -0.02))
	kit.box(Vector3(0.27, 0.19, 0.28), 0.07, BONE.darkened(0.05), Vector3(0, 0.09, 0.2))
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.095, 0.1, 0.05), SOCKET, Vector3(side * 0.135, 0.27, 0.2), Vector3(0, side * 0.2, 0), 0.0)
		kit.ball(Vector3(0.036, 0.042, 0.02), SOCKET, Vector3(side * NOSTRIL, NOSTRIL_HIGH, 0.335), Vector3.ZERO, 0.0)
		# Ears, pink inside.
		kit.ball(Vector3(0.13, 0.06, 0.035), BONE, Vector3(side * 0.37, 0.22, 0.0), Vector3(0, side * 0.25, side * 0.3))
		kit.ball(Vector3(0.085, 0.035, 0.02), Color("e8b0a8"), Vector3(side * 0.375, 0.22, 0.025), Vector3(0, side * 0.25, side * 0.3), 0.0)
		# Each horn is one bent rod of grey that sweeps out and up, with a point of gold.
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in HORN_RINGS:
			var along := i / (HORN_RINGS - 1.0)
			path.append(Vector3(side * (0.2 + 0.24 * sin(along * 2.0)), 0.36 + 0.36 * pow(along, 1.5), -0.04 + 0.04 * along))
			radii.append(lerpf(0.09, 0.03, along))
		kit.tube(path.slice(0, HORN_RINGS - 2), radii.slice(0, HORN_RINGS - 2), HORN.darkened(0.2), HORN.lightened(0.1), 10)
		var tip := path[-1] + (path[-1] - path[-2]) * 0.6
		kit.tube(PackedVector3Array([path[-3], path[-2], path[-1], tip]),
			PackedFloat32Array([radii[-3] + 0.004, radii[-2] + 0.003, radii[-1] * 0.8, 0.004]), GOLD, GOLD.lightened(0.2), 10)
	head = kit.build()

	# A ring through its nose: in at one hole, round under the muzzle and out at the other. The
	# part between the holes is inside the nose, so the ring is a bent rod with both ends in it.
	kit = MeshKit.new()
	var ring := PackedVector3Array()
	var thick := PackedFloat32Array()
	var from := asin(NOSTRIL / RING)
	for i in RING_RINGS:
		var along := i / (RING_RINGS - 1.0)
		var turn := lerpf(-from, -TAU + from, along)
		var deep := -0.03 if i == 0 or i == RING_RINGS - 1 else 0.012
		ring.append(Vector3(RING * sin(turn), RING * (cos(turn) - cos(from)), deep))
		thick.append(0.015)
	kit.tube(ring, thick, GOLD, GOLD, 8)
	dangle = kit.build()
	# It hangs from the holes of its nose and goes where the head goes.
	dangle_on_head = true
	dangle_at = Vector3(0, NOSTRIL_HIGH, 0.335)
	neck = 0.58
	eye_color = GLOW
	eye = Vector3(0.135, 0.27, 0.23)
	eye_size = Vector3(0.048, 0.052, 0.03)
	sway = 0.7
	blinks = false


## A small hooded hunchback, bent far forward under a great bell on its back, after a picture
## the user brought: the bell is bigger than he is and lies back between two posts, held where
## their gold bands are, not hung from their tops. A lantern hangs from an iron hook on one post,
## and he wears a cape with a gold hem and straps with buckles. A piece breaks out of the bell
## with each of the first hits.
func _make_ringer() -> void:
	const ROBE := Color("6d3b52")
	const IRON := Color("4a4658")
	const BRONZE := Color("c79a45")
	const SIZE := 0.74
	const POST := 0.31
	## Where the posts hold the bell, and how far below its top that is, in bells.
	const HOLD := Vector3(0, 0.8, -0.56)
	const HELD := 0.38
	## Which way the posts lean: this far back for every step up.
	const LEAN := 0.5
	## How far his head hangs out in front of him.
	const FORWARD := 0.27
	var kit := MeshKit.new()
	# An egg that leans forward, under a short cape with a gold hem, with a gold seam down
	# his front. No hump on top of it: that was a lump that added nothing.
	kit.ball(Vector3(0.33, 0.31, 0.32), ROBE, Vector3(0, 0.3, 0.03), Vector3(0.3, 0, 0), 0.4)
	kit.cone(0.355, 0.24, 0.14, ROBE.lightened(0.08), Vector3(0, 0.41, 0.02), Vector3.ZERO, 0.3)
	kit.cone(0.362, 0.355, 0.026, GOLD.darkened(0.05), Vector3(0, 0.345, 0.02), Vector3.ZERO, 0.1)
	kit.box(Vector3(0.035, 0.26, 0.03), 0.01, GOLD.darkened(0.05), Vector3(0, 0.19, 0.325), Vector3(0.3, 0, 0))
	for side: float in [-1.0, 1.0]:
		# The straps that carry the posts, with a buckle each.
		kit.box(Vector3(0.065, 0.32, 0.03), 0.01, LEATHER, Vector3(side * 0.19, 0.35, 0.29), Vector3(-0.42, 0, -side * 0.3))
		kit.box(Vector3(0.1, 0.085, 0.035), 0.01, GOLD, Vector3(side * 0.205, 0.32, 0.315), Vector3(-0.42, 0, -side * 0.3))
		var foot := HOLD + Vector3(side * POST, -0.62, 0.62 * LEAN)
		var top := HOLD + Vector3(side * POST, 0.5, -0.5 * LEAN)
		kit.tube(PackedVector3Array([foot, HOLD + Vector3(side * POST, 0, 0), top]),
			PackedFloat32Array([0.045, 0.045, 0.045]), WOOD.darkened(0.1), WOOD, 6)
		kit.cone(0.065, 0.06, 0.09, GOLD.darkened(0.05), HOLD + Vector3(side * POST, 0, 0), Vector3(-atan(LEAN), 0, 0))
		# What holds the post to him: a strut from under the bell to his shoulder, so that
		# the posts don't float behind him.
		var grip := HOLD + Vector3(side * POST, -0.2, 0.2 * LEAN)
		kit.tube(PackedVector3Array([grip, Vector3(side * 0.24, 0.5, -0.02)]), PackedFloat32Array([0.035, 0.035]), WOOD.darkened(0.15), WOOD.darkened(0.05), 6)
		kit.cone(0.055, 0.05, 0.06, GOLD.darkened(0.05), grip, Vector3(-atan(LEAN), 0, 0))
		kit.cone(0.07, 0.0, 0.14, GOLD, top + Vector3(0, 0.09, -0.045), Vector3(-atan(LEAN), 0, 0))
	# The rack on his back that the posts stand in: a bar across their feet, strapped to him.
	var feet := HOLD + Vector3(0, -0.58, 0.58 * LEAN)
	kit.box(Vector3(POST * 2 + 0.14, 0.09, 0.09), 0.02, WOOD.darkened(0.12), feet)
	kit.box(Vector3(0.5, 0.07, 0.05), 0.02, LEATHER, Vector3(0, feet.y + 0.02, feet.z + 0.03))
	# The lantern hangs from a curled iron hook on one post, beside his head.
	var hook := HOLD + Vector3(POST, 0.42, -0.42 * LEAN)
	kit.tube(PackedVector3Array([hook, hook + Vector3(0.05, 0.14, 0.16), hook + Vector3(0.12, 0.13, 0.4), hook + Vector3(0.14, 0.03, 0.48), hook + Vector3(0.12, -0.02, 0.42)]),
		PackedFloat32Array([0.024, 0.022, 0.02, 0.016, 0.01]), IRON, IRON.lightened(0.2), 6)
	var lamp := hook + Vector3(0.14, -0.15, 0.48)
	kit.cone(0.02, 0.02, 0.06, IRON, lamp + Vector3(0, 0.15, 0))
	kit.cone(0.03, 0.085, 0.06, GOLD.darkened(0.1), lamp + Vector3(0, 0.1, 0))
	kit.box(Vector3(0.13, 0.15, 0.13), 0.02, GLOW.lightened(0.25), lamp, Vector3.ZERO, 0.0)
	kit.cone(0.085, 0.045, 0.045, GOLD.darkened(0.1), lamp + Vector3(0, -0.095, 0))
	body = kit.build()

	kit = MeshKit.new()
	# A round skull with wide sockets, like the others have, deep in a pointed hood.
	var front := Vector3(0, 0, FORWARD)
	kit.box(Vector3(0.26, 0.14, 0.22), 0.06, BONE.darkened(0.08), front + Vector3(0, 0.05, 0.08))
	kit.ball(Vector3(0.27, 0.24, 0.25), BONE, front + Vector3(0, 0.23, 0))
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.085, 0.09, 0.05), SOCKET, front + Vector3(side * 0.115, 0.23, 0.2), Vector3(0, side * 0.2, 0), 0.0)
	kit.ball(Vector3(0.025, 0.032, 0.02), SOCKET, front + Vector3(0, 0.11, 0.215), Vector3.ZERO, 0.0)
	kit.ball(Vector3(0.31, 0.28, 0.27), ROBE.darkened(0.12), front + Vector3(0, 0.25, -0.07))
	kit.cone(0.17, 0.0, 0.3, ROBE.darkened(0.12), front + Vector3(0, 0.5, -0.16), Vector3(-0.75, 0, 0))
	# The hood's edge stands out round his face, furthest over his brow.
	var edge := PackedVector3Array()
	var thick := PackedFloat32Array()
	for step in 13:
		var way := TAU * step / 12.0
		edge.append(front + Vector3(sin(way) * 0.285, 0.25 + cos(way) * 0.27, 0.07 + 0.11 * maxf(cos(way), -0.2)))
		thick.append(0.05)
	kit.tube(edge, thick, ROBE.darkened(0.02), ROBE.lightened(0.12), 6)
	kit.ball(Vector3(0.27, 0.12, 0.2), ROBE.darkened(0.08), front + Vector3(0, 0.45, 0.05))
	head = kit.build()

	# The bell lies back between the posts and swings on them when it rings. Where a piece
	# breaks out, the dark inside shows.
	kit = MeshKit.new()
	var up := Vector3(0, HELD * SIZE, 0)
	var loop := PackedVector3Array()
	var widths := PackedFloat32Array()
	for step in 9:
		var way := TAU * step / 8.0
		loop.append(up + Vector3(0, 0.06 + cos(way) * 0.07, sin(way) * 0.07) * SIZE)
		widths.append(0.028 * SIZE)
	kit.tube(loop, widths, BRONZE.darkened(0.1), BRONZE.lightened(0.15), 6)
	kit.ball(Vector3(0.3, 0.2, 0.3) * SIZE, BRONZE.darkened(0.06), up + Vector3(0, -0.2, 0) * SIZE)
	kit.cone(0.46 * SIZE, 0.29 * SIZE, 0.5 * SIZE, BRONZE, up + Vector3(0, -0.45, 0) * SIZE)
	kit.cone(0.335 * SIZE, 0.315 * SIZE, 0.06 * SIZE, BRONZE.lightened(0.14), up + Vector3(0, -0.3, 0) * SIZE, Vector3.ZERO, 0.2)
	for stud in 10:
		var way := TAU * stud / 10.0
		kit.ball(Vector3.ONE * 0.026 * SIZE, BRONZE.lightened(0.3), up + Vector3(sin(way) * 0.335, -0.3, cos(way) * 0.335) * SIZE, Vector3.ZERO, 0.25, 8)
	kit.cone(0.52 * SIZE, 0.46 * SIZE, 0.1 * SIZE, BRONZE.lightened(0.07), up + Vector3(0, -0.72, 0) * SIZE)
	kit.cone(0.55 * SIZE, 0.52 * SIZE, 0.1 * SIZE, BRONZE.lightened(0.04), up + Vector3(0, -0.82, 0) * SIZE)
	kit.ball(Vector3.ONE * 0.13 * SIZE, BRONZE.darkened(0.25), up + Vector3(0, -0.95, 0) * SIZE)
	# The pin through it that rests on the posts.
	kit.box(Vector3(POST * 2, 0.05, 0.05), 0.02, IRON, Vector3.ZERO)
	# Its lip, in four pieces: the two at its sides break off.
	for quarter: int in [0, 2]:
		_add_lip(kit, up, SIZE, quarter, BRONZE)
	dangle = kit.build()
	dangle_at = HOLD
	dangle_lean = 0.6
	for quarter: int in [1, 3]:
		kit = MeshKit.new()
		_add_lip(kit, up, SIZE, quarter, BRONZE)
		armour.append(kit.build())
	armour_on_dangle = true
	neck = 0.42
	eye = Vector3(0.115, 0.23, 0.23 + FORWARD)
	eye_color = GLOW
	eye_size = Vector3(0.045, 0.05, 0.03)
	sway = 0.6
	blinks = false


## A quarter of the thick lip round the mouth of the Bell Ringer's bell: 0 is the one in front,
## 1 and 3 are at its sides. Each ends in a knob, so a missing quarter leaves a clean break and
## the plain bell behind it.
func _add_lip(kit: MeshKit, up: Vector3, size: float, quarter: int, color: Color) -> void:
	var path := PackedVector3Array()
	var widths := PackedFloat32Array()
	for step in 7:
		var way := TAU * (quarter / 4.0 + (step - 3) / 24.0)
		path.append(up + Vector3(sin(way) * 0.57, -0.87, cos(way) * 0.57) * size)
		widths.append(0.06 * size)
	kit.tube(path, widths, color.lightened(0.1), color.lightened(0.22), 6)
	for end: Vector3 in [path[0], path[6]]:
		kit.ball(Vector3.ONE * 0.06 * size, color.lightened(0.16), end, Vector3.ZERO, 0.25, 8)


## Huge and square, in plates of iron that two gates knock off him. They come from below, so first
## the skirt goes, then all round his chest and shoulders. Under them he is only ribs. His keys hang from his belt.
func _make_warden() -> void:
	const CLOTH := Color("3d4a63")
	const PLATE := Color("717d94")
	var kit := MeshKit.new()
	kit.ball(Vector3(0.36, 0.09, 0.34), CLOTH.darkened(0.45), Vector3(0, 0.09, 0))
	kit.cone(0.35, 0.24, 0.34, CLOTH, Vector3(0, 0.27, 0), Vector3.ZERO, 0.4)
	kit.ball(Vector3(0.27, 0.05, 0.25), LEATHER, Vector3(0, 0.43, 0))
	# The spine and the ribs, which you only see once the plates are off.
	kit.cone(0.06, 0.06, 0.34, BONE.darkened(0.12), Vector3(0, 0.58, -0.06))
	for i in 3:
		kit.ball(Vector3(0.2 + 0.025 * i, 0.032, 0.17 + 0.015 * i), BONE, Vector3(0, 0.52 + 0.095 * i, 0))
	for side: float in [-1.0, 1.0]:
		kit.cone(0.05, 0.045, 0.3, BONE, Vector3(side * 0.31, 0.6, 0.04), Vector3(-0.35, 0, side * 0.35))
		kit.ball(Vector3.ONE * 0.075, BONE, Vector3(side * 0.37, 0.45, 0.12))
	# A mace like a piece of his own gates.
	kit.cone(0.03, 0.03, 0.5, WOOD, Vector3(0.37, 0.5, 0.2), Vector3(0.9, 0, 0), 0.0)
	kit.ball(Vector3.ONE * 0.1, PLATE.darkened(0.2), Vector3(0.37, 0.66, 0.4))
	for i in 5:
		var out := Vector3(0, 0.12, 0).rotated(Vector3.BACK, TAU * i / 5)
		kit.cone(0.035, 0.0, 0.09, STEEL, Vector3(0.37, 0.66, 0.4) + out, Vector3(0, 0, TAU * i / 5), 0.0)
	body = kit.build()

	# The last to go: the plates round his chest and back, and those on his shoulders.
	kit = MeshKit.new()
	kit.cone(0.31, 0.3, 0.32, PLATE, Vector3(0, 0.6, 0), Vector3.ZERO, 0.35)
	kit.box(Vector3(0.1, 0.28, 0.04), 0.015, GOLD.darkened(0.1), Vector3(0, 0.6, 0.3))
	kit.box(Vector3(0.36, 0.26, 0.05), 0.02, PLATE.darkened(0.2), Vector3(0, 0.61, -0.29))
	for side: float in [-1.0, 1.0]:
		for high: float in [0.5, 0.7]:
			kit.ball(Vector3.ONE * 0.026, STEEL, Vector3(side * 0.17, high, 0.26), Vector3.ZERO, 0.0)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.2, 0.15, 0.22), PLATE.lightened(0.1), Vector3(side * 0.35, 0.76, 0), Vector3(0, 0, -side * 0.4))
		kit.ball(Vector3(0.21, 0.04, 0.23), GOLD.darkened(0.1), Vector3(side * 0.36, 0.69, 0), Vector3(0, 0, -side * 0.4))
		kit.cone(0.05, 0.0, 0.15, STEEL, Vector3(side * 0.42, 0.93, 0), Vector3(0, 0, -side * 0.4), 0.1)
	armour.append(kit.build())

	# The first to go: a skirt of iron hoops, one over the other.
	kit = MeshKit.new()
	kit.cone(0.42, 0.36, 0.15, PLATE.darkened(0.08), Vector3(0, 0.13, 0), Vector3.ZERO, 0.3)
	kit.cone(0.425, 0.42, 0.035, GOLD.darkened(0.1), Vector3(0, 0.05, 0), Vector3.ZERO, 0.0)
	kit.cone(0.375, 0.3, 0.17, PLATE.lightened(0.06), Vector3(0, 0.27, 0), Vector3.ZERO, 0.3)
	armour.append(kit.build())

	# A helmet like a bucket, with the bars of a cell before his face.
	kit = MeshKit.new()
	_add_skull(kit)
	kit.cone(0.26, 0.25, 0.14, PLATE, Vector3(0, 0.36, -0.01), Vector3.ZERO, 0.3)
	kit.ball(Vector3(0.25, 0.07, 0.25), PLATE.lightened(0.08), Vector3(0, 0.43, -0.01))
	kit.box(Vector3(0.44, 0.36, 0.14), 0.05, PLATE.darkened(0.12), Vector3(0, 0.2, -0.17))
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, 0.36, 0.28), 0.03, PLATE, Vector3(side * 0.24, 0.19, -0.04))
	for i: int in [-1, 0, 1]:
		kit.cone(0.017, 0.017, 0.33, PLATE.darkened(0.35), Vector3(i * 0.17, 0.18, 0.26), Vector3.ZERO, 0.0)
	kit.box(Vector3(0.42, 0.035, 0.035), 0.01, PLATE.darkened(0.25), Vector3(0, 0.02, 0.26))
	head = kit.build()

	# A ring with three keys.
	kit = MeshKit.new()
	var ring := PackedVector3Array()
	var thick := PackedFloat32Array()
	for i in 11:
		ring.append(Vector3(0, -0.08, 0) + Vector3(0, 0.08, 0).rotated(Vector3.BACK, TAU * i / 10))
		thick.append(0.014)
	kit.tube(ring, thick, GOLD, GOLD, 6)
	for i: int in [-1, 0, 1]:
		var way := Vector3(0, -1, 0).rotated(Vector3.BACK, i * 0.45)
		kit.box(Vector3(0.028, 0.15, 0.02), 0.006, GOLD.lightened(0.1 * (i + 1)), Vector3(0, -0.13, 0) + way * 0.11, Vector3(0, 0, i * 0.45))
		kit.box(Vector3(0.06, 0.03, 0.02), 0.006, GOLD.lightened(0.1 * (i + 1)), Vector3(0.02, -0.13, 0) + way * 0.17, Vector3(0, 0, i * 0.45))
	dangle = kit.build()
	dangle_at = Vector3(-0.2, 0.42, 0.32)
	dangle_lean = -0.12
	neck = 0.76
	eye_color = Color("8fe3ff")
	eye_size = Vector3(0.04, 0.045, 0.022)
	sway = 0.5
	blinks = false


func _add_legs(kit: MeshKit) -> void:
	for side in [-1, 1]:
		kit.box(Vector3(0.11, 0.2, 0.14), 0.04, BONE, Vector3(side * 0.09, 0.1, 0.01))


func _add_skull(kit: MeshKit) -> void:
	kit.box(Vector3(0.24, 0.13, 0.2), 0.05, BONE.darkened(0.08), Vector3(0, 0.05, 0.07))
	kit.ball(Vector3(0.24, 0.21, 0.22), BONE, Vector3(0, 0.21, 0))
	for side in [-1, 1]:
		kit.ball(Vector3(0.062, 0.07, 0.04), SOCKET, Vector3(side * 0.09, 0.2, 0.19), Vector3.ZERO, 0.0)
	kit.ball(Vector3(0.022, 0.03, 0.02), SOCKET, Vector3(0, 0.12, 0.2), Vector3.ZERO, 0.0)
	neck = 0.47
	eye_color = SOCKET
	eye = Vector3(0.09, 0.2, 0.215)
	eye_size = Vector3(0.03, 0.035, 0.02)
