class_name Critters
extends Node3D
## The small life of a room: mice that peek out of crevices, beetles on the walls and a spider
## on its thread. Near lava a salamander and a slug live there too.
## They are far smaller and duller than anything that plays, without a bright spot on them, and stay off the floor.

const EYE := Color("d8d2c0")
const SHELL := Color("2b2438")
const SHELL_LIGHT := Color("4a4060")
const BEETLE_SPEED := 0.12
const SKIN := Color("2a1e2a")
const SLUG := Color("46332f")

var _size: Vector2i
var _mice: Dictionary[Vector2i, Dictionary] = {}
## All that walks round a loop: beetles, the salamander and the slug.
var _walkers: Array[Dictionary] = []
## The two parts of the salamander's tail, which sway one after the other.
var _tail: Array[Node3D] = []
var _on_lava := false
var _spider: Node3D
var _thread: MeshInstance3D
var _time := randf() * 9.0


func _init(plan: CritterPlan, size: Vector2i) -> void:
	_size = size
	_on_lava = plan.on_lava
	for tile in plan.crevices:
		_add_mouse(tile)
	for i in plan.beetle_routes.size():
		_add_beetle(plan.beetle_routes[i], plan.beetle_ups[i])
	if not plan.salamander_route.is_empty():
		_add_salamander(plan.salamander_route, plan.salamander_up)
	if not plan.slug_route.is_empty():
		_add_slug(plan.slug_route)
	if plan.spider.is_finite():
		_add_spider(plan.spider)


## The tiles someone stands on. A mouse does not show itself with someone right in front of it.
func set_occupied(tiles: Array[Vector2i]) -> void:
	for tile in _mice:
		var mouse := _mice[tile]
		var scared := tiles.has(tile + Vector2i.DOWN)
		if scared and not mouse.scared:
			mouse.out = false
			mouse.wait = randf_range(2.0, 6.0)
			mouse.shown = 0.0
			_show_mouse(mouse)
		mouse.scared = scared


func eyes_showing(crevice: Vector2i) -> bool:
	return _mice[crevice].out and not _mice[crevice].scared


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	_time += delta
	for tile in _mice:
		_advance_mouse(_mice[tile], delta)
	for walker in _walkers:
		_advance_walker(walker, delta)
	for i in _tail.size():
		_tail[i].rotation.y = 0.45 * sin(_time * 2.6 - i * 1.1)
	if _spider != null:
		var drop := lerpf(0.15, 0.45, 0.5 + 0.5 * sin(_time * TAU / 9.0))
		_spider.position.y = -drop
		_spider.rotation.y = sin(_time * 0.7) * 0.5
		_thread.scale.y = drop
		_thread.position.y = -drop / 2


func _add_mouse(tile: Vector2i) -> void:
	var eyes := Node3D.new()
	eyes.position = CritterPlan.crevice_center(tile, _size) + Vector3(0, 0.012, 0.035)
	var material := MeshKit.flat_material(Color(EYE, 0.0))
	var mesh := SphereMesh.new()
	mesh.radius = 0.017
	mesh.height = 0.034
	mesh.radial_segments = 8
	mesh.rings = 4
	for side in [-1, 1]:
		var eye := MeshInstance3D.new()
		eye.mesh = mesh
		eye.material_override = material
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.position.x = side * 0.03
		eyes.add_child(eye)
	add_child(eyes)
	_mice[tile] = {eyes = eyes, material = material, home = eyes.position.x, out = false,
		scared = false, wait = randf_range(2.0, 10.0), shown = 0.0, blink = 0.0, look = 0.0}


## Waits in the dark, comes to the opening, looks about, blinks and goes back in.
func _advance_mouse(mouse: Dictionary, delta: float) -> void:
	if mouse.scared:
		return
	mouse.wait -= delta
	if mouse.wait <= 0.0:
		mouse.out = not mouse.out
		mouse.wait = randf_range(1.5, 4.0) if mouse.out else randf_range(4.0, 12.0)
		mouse.look = randf_range(-0.03, 0.03)
	mouse.shown = move_toward(mouse.shown, 1.0 if mouse.out else 0.0, delta / 0.2)
	if mouse.out:
		mouse.blink -= delta
		if mouse.blink < -0.12:
			mouse.blink = randf_range(0.6, 2.0)
			mouse.look = randf_range(-0.03, 0.03)
	_show_mouse(mouse)


func _show_mouse(mouse: Dictionary) -> void:
	var eyes: Node3D = mouse.eyes
	mouse.material.albedo_color.a = mouse.shown
	eyes.visible = mouse.shown > 0.0
	eyes.scale.y = 0.15 if mouse.out and mouse.blink < 0.0 else 1.0
	eyes.position.x = move_toward(eyes.position.x, mouse.home + mouse.look, 0.004)


func _add_beetle(route: PackedVector3Array, up: Vector3) -> void:
	var kit := MeshKit.new()
	var shell := SLUG if _on_lava else SHELL_LIGHT
	var legs := SKIN if _on_lava else SHELL
	# Even smaller than the spider, so it is made of even fewer triangles.
	kit.ball(Vector3(0.017, 0.011, 0.024), shell, Vector3(0, 0.009, -0.004), Vector3.ZERO, 0.25, 6)
	kit.ball(Vector3(0.011, 0.008, 0.01), legs, Vector3(0, 0.007, 0.022), Vector3.ZERO, 0.25, 5)
	for side in [-1, 1]:
		for i in 3:
			kit.box(Vector3(0.016, 0.003, 0.004), 0.0, legs,
				Vector3(side * 0.02, 0.004, -0.014 + i * 0.012), Vector3(0, side * (i - 1) * 0.5, 0), 0.0)
	var node := kit.build_node()
	if _on_lava:
		# They grow larger where it is warm.
		node.scale = Vector3.ONE * 1.6
	_add_walker(node, route, up, BEETLE_SPEED, 5.0, Vector2(0.5, 2.0))


## Plain black. It darts a little way and then sits still.
func _add_salamander(route: PackedVector3Array, up: Vector3) -> void:
	var kit := MeshKit.new()
	kit.ball(Vector3(0.021, 0.014, 0.042), SKIN, Vector3(0, 0.014, 0), Vector3.ZERO, 0.2, 10)
	kit.ball(Vector3(0.019, 0.012, 0.022), SKIN.lightened(0.05), Vector3(0, 0.015, 0.052), Vector3.ZERO, 0.2, 10)
	for side: int in [-1, 1]:
		for end: int in [-1, 1]:
			kit.box(Vector3(0.034, 0.006, 0.009), 0.0, SKIN, Vector3(side * 0.028, 0.005, end * 0.026), Vector3(0, side * end * -0.5, 0), 0.0)
	var node := kit.build_node()
	var joint: Node3D = node
	for part: Array in [[Vector3(0, 0.012, -0.034), 0.014, 0.034], [Vector3(0, 0, -0.045), 0.009, 0.034]]:
		var tail := MeshKit.new()
		tail.ball(Vector3(part[1], float(part[1]) * 0.75, part[2]), SKIN, Vector3(0, 0, -0.022), Vector3.ZERO, 0.2, 8)
		var piece := tail.build_node()
		piece.position = part[0]
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		joint.add_child(piece)
		_tail.append(piece)
		joint = piece
	node.scale = Vector3.ONE * 1.7
	_add_walker(node, route, up, 0.38, 0.6, Vector2(1.5, 5.0))


## Plain brown. It creeps over the top of a wall.
func _add_slug(route: PackedVector3Array) -> void:
	var kit := MeshKit.new()
	kit.ball(Vector3(0.022, 0.017, 0.045), SLUG, Vector3(0, 0.012, 0), Vector3.ZERO, 0.2, 10)
	for side: int in [-1, 1]:
		kit.box(Vector3(0.004, 0.02, 0.004), 0.0, SLUG, Vector3(side * 0.009, 0.026, 0.042), Vector3(0.5, 0, side * -0.3), 0.0)
	var node := kit.build_node()
	node.scale = Vector3.ONE * 1.6
	_add_walker(node, route, Vector3.UP, 0.022, 20.0, Vector2(1.0, 3.0))


## `steady` is how many seconds it walks on average before it stops, for between `rest.x` and `rest.y` seconds.
func _add_walker(node: Node3D, route: PackedVector3Array, up: Vector3, speed: float, steady: float, rest: Vector2) -> void:
	(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var walker := {node = node, route = route, up = up, leg = randi() % route.size(),
		along = randf(), pause = 0.0, back = randf() < 0.5, speed = speed, steady = steady, rest = rest, size = node.scale}
	_walkers.append(walker)
	_advance_walker(walker, 0.0)


## Walks round its loop, and stops now and then as small animals do.
func _advance_walker(walker: Dictionary, delta: float) -> void:
	var route: PackedVector3Array = walker.route
	var from := route[walker.leg]
	var to := route[(walker.leg + 1) % route.size()]
	if walker.pause > 0.0:
		walker.pause -= delta
	else:
		walker.along += delta * walker.speed / from.distance_to(to) * (-1.0 if walker.back else 1.0)
		if delta > 0.0 and randf() < delta / walker.steady:
			walker.pause = randf_range(walker.rest.x, walker.rest.y)
	if walker.along > 1.0 or walker.along < 0.0:
		walker.leg = posmod(walker.leg + (-1 if walker.back else 1), route.size())
		walker.along = 1.0 if walker.back else 0.0
		from = route[walker.leg]
		to = route[(walker.leg + 1) % route.size()]
	var node: Node3D = walker.node
	var ahead := (from - to if walker.back else to - from).normalized()
	var up: Vector3 = walker.up
	node.position = from.lerp(to, walker.along)
	# Turns the corner over a few frames instead of snapping round.
	var aim := Basis(up.cross(ahead), up, ahead)
	var turned := aim if delta == 0.0 else node.basis.orthonormalized().slerp(aim, minf(1.0, delta * 10.0)).orthonormalized()
	node.basis = turned.scaled_local(walker.size)


func _add_spider(at: Vector3) -> void:
	var hook := Node3D.new()
	hook.position = at
	add_child(hook)
	_thread = MeshInstance3D.new()
	var line := BoxMesh.new()
	line.size = Vector3(0.006, 1.0, 0.006)
	_thread.mesh = line
	_thread.material_override = MeshKit.flat_material(Color(0.85, 0.87, 1.0, 0.45))
	_thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hook.add_child(_thread)
	var kit := MeshKit.new()
	# A few pixels wide in a room, so it is made of few triangles.
	kit.ball(Vector3(0.032, 0.03, 0.036), SHELL, Vector3(0, -0.03, 0), Vector3.ZERO, 0.25, 14)
	kit.ball(Vector3(0.018, 0.016, 0.018), SHELL_LIGHT, Vector3(0, -0.005, 0.01), Vector3.ZERO, 0.25, 10)
	for side in [-1, 1]:
		for i in 4:
			kit.box(Vector3(0.05, 0.004, 0.004), 0.0, SHELL, Vector3(side * 0.035, -0.012, 0.008),
				Vector3(0, side * (i - 1.5) * 0.45, side * -0.5), 0.0)
	_spider = kit.build_node()
	_spider.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hook.add_child(_spider)
	advance(0.0)
