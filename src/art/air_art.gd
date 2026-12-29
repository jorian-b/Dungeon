class_name AirArt
extends RefCounted
## Small things that float: dust in the light, embers over a flame, a puff under a foot.

const ANGER_COLOR := Color("f0392b")

const ANTS := preload("res://src/art/ants.gdshader")
## The question mark of an enemy that would come: its line, how thick that is and how long a dash with its gap, in tiles.
const ANTS_COLOR := Color("fff5de", 0.6)
const ANTS_THICK := 0.04
const ANTS_STEP := 0.15
## The size of the letter. As large as the mark over an enemy with the dark edge that it has.
const ANTS_PIXEL := 0.0056

static var _puff_mesh: QuadMesh
static var _question_mesh: ArrayMesh


## Slow motes all through the room. They are there from the first frame.
static func dust(size: Vector2i) -> CPUParticles3D:
	var motes := _make("Dust", 24, 8.0, 0.014, Color(1.0, 0.93, 0.78, 0.35))
	motes.preprocess = 8.0
	motes.position = Vector3(0, 0.85, 0)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(size.x / 2.0, 0.55, size.y / 2.0)
	motes.spread = 180.0
	motes.initial_velocity_min = 0.03
	motes.initial_velocity_max = 0.07
	return motes


## Sparks that rise from a torch and die out.
static func embers() -> CPUParticles3D:
	var sparks := _make("Embers", 5, 1.2, 0.012, Color("ffb45e"))
	sparks.direction = Vector3.UP
	sparks.spread = 18.0
	sparks.initial_velocity_min = 0.3
	sparks.initial_velocity_max = 0.5
	sparks.randomness = 1.0
	return sparks


## Thin smoke that keeps rising from the cracks in the floor. It stays low and pale: the game goes on behind it.
static func fumes(from: PackedVector3Array, heat: float) -> CPUParticles3D:
	# Thicker where it is hotter, but thin again over the dark floor where it burns: there it would show as pale blobs.
	var color := Color("8d8488", lerpf(0.2, 0.34, heat)).lerp(Color("6d6468", 0.16), smoothstep(0.7, 1.0, heat))
	var cloud := _make("Fumes", mini(from.size() * 6, 60), 3.2, 0.12, color)
	cloud.preprocess = 3.2
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	cloud.emission_points = from
	cloud.direction = Vector3.UP
	cloud.spread = 12.0
	cloud.initial_velocity_min = 0.2
	cloud.initial_velocity_max = 0.36
	cloud.randomness = 1.0
	cloud.scale_amount_min = 0.6
	cloud.scale_amount_max = 1.2
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.3))
	swell.add_point(Vector2(1.0, 1.0))
	cloud.scale_amount_curve = swell
	cloud.mesh = _soft_puff()
	return cloud


## A round puff with no edge, that always faces the camera.
static func _soft_puff() -> QuadMesh:
	if _puff_mesh != null:
		return _puff_mesh
	var round := GradientTexture2D.new()
	round.width = 64
	round.height = 64
	round.fill = GradientTexture2D.FILL_RADIAL
	round.fill_from = Vector2(0.5, 0.5)
	round.fill_to = Vector2(0.5, 0.0)
	round.gradient = Gradient.new()
	round.gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	round.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	var material := MeshKit.flat_material(Color(1, 1, 1, 0.99))
	material.albedo_texture = round
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.render_priority = MeshKit.DRAWN_LAST
	_puff_mesh = QuadMesh.new()
	_puff_mesh.size = Vector2.ONE * 0.5
	_puff_mesh.material = material
	return _puff_mesh


## Sparks that float up from the fire under the floor.
static func sparks(from: PackedVector3Array, heat: float) -> CPUParticles3D:
	var specks := _make("Sparks", mini(roundi(from.size() * lerpf(1.0, 5.0, heat)), 32), 2.4, 0.014, Color("f08c3a"))
	specks.preprocess = 2.4
	specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	specks.emission_points = from
	specks.direction = Vector3.UP
	specks.spread = 35.0
	specks.initial_velocity_min = 0.25
	specks.initial_velocity_max = 0.55
	specks.randomness = 1.0
	return specks


## What flies up where crust goes under in the lava. Goes away by itself.
static func splash() -> CPUParticles3D:
	var drops := _make("Splash", 14, 0.6, 0.03, Color("e87c2c"))
	drops.one_shot = true
	drops.explosiveness = 0.8
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(0.35, 0.0, 0.35)
	drops.direction = Vector3.UP
	drops.spread = 25.0
	drops.gravity = Vector3(0, -5.0, 0)
	drops.initial_velocity_min = 1.0
	drops.initial_velocity_max = 2.0
	drops.scale_amount_min = 0.5
	drops.scale_amount_max = 1.2
	drops.finished.connect(drops.queue_free)
	return drops


## A faint ring of dust that spreads over the floor where a step starts. Goes away by itself.
static func puff() -> CPUParticles3D:
	var ring := _make("Puff", 9, 0.5, 0.1, Color(DungeonArt.FLOOR.lightened(0.4), 0.4))
	ring.one_shot = true
	ring.explosiveness = 1.0
	ring.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	ring.emission_ring_axis = Vector3.UP
	ring.emission_ring_height = 0.0
	ring.emission_ring_radius = 0.16
	ring.emission_ring_inner_radius = 0.13
	# Each speck is pushed straight out from the middle, so the ring keeps its shape as it grows.
	ring.spread = 0.0
	ring.initial_velocity_min = 0.0
	ring.initial_velocity_max = 0.0
	ring.radial_accel_min = 2.6
	ring.radial_accel_max = 3.0
	ring.damping_min = 2.0
	ring.damping_max = 2.0
	ring.scale_amount_min = 0.4
	ring.scale_amount_max = 0.6
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.5))
	swell.add_point(Vector2(1.0, 1.0))
	ring.scale_amount_curve = swell
	ring.finished.connect(ring.queue_free)
	return ring


## A burst of dark smoke, for the rogue to vanish into and step out of. Goes away by itself.
static func smoke() -> CPUParticles3D:
	var cloud := _make("Smoke", 18, 0.65, 0.17, Color("2c2748"))
	cloud.one_shot = true
	cloud.explosiveness = 0.9
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cloud.emission_sphere_radius = 0.26
	cloud.direction = Vector3.UP
	cloud.spread = 70.0
	cloud.initial_velocity_min = 0.4
	cloud.initial_velocity_max = 1.0
	cloud.damping_min = 2.5
	cloud.damping_max = 2.5
	cloud.gravity = Vector3(0, 0.5, 0)
	cloud.scale_amount_min = 0.7
	cloud.scale_amount_max = 1.3
	# Each wisp swells as it thins out.
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.55))
	swell.add_point(Vector2(1.0, 1.0))
	cloud.scale_amount_curve = swell
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 0.5, 1.0])
	fade.colors = PackedColorArray([Color("2c2748", 0.0), Color("2c2748", 0.9), Color("4a4370", 0.6),
		Color("4a4370", 0.0)])
	cloud.color_ramp = fade
	cloud.finished.connect(cloud.queue_free)
	return cloud


## Wisps that keep drifting from the hem of the rogue in stealth, where it thins out like a ghost.
static func wisps() -> CPUParticles3D:
	var cloud := _make("Wisps", 14, 1.2, 0.075, Color(CharacterArt.GREEN.lightened(0.25), 0.6))
	cloud.emitting = false
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	cloud.emission_ring_axis = Vector3.UP
	cloud.emission_ring_radius = 0.27
	cloud.emission_ring_inner_radius = 0.1
	cloud.emission_ring_height = 0.0
	cloud.position.y = 0.12
	cloud.direction = Vector3.DOWN
	cloud.spread = 60.0
	cloud.initial_velocity_min = 0.05
	cloud.initial_velocity_max = 0.16
	cloud.scale_amount_min = 0.6
	cloud.scale_amount_max = 1.2
	return cloud


## Grit that trickles from the ceiling onto one tile, because something up there is moving.
static func grit() -> CPUParticles3D:
	var specks := _make("Grit", 16, 0.7, 0.028, Color(DungeonArt.FLOOR.lightened(0.35), 0.8))
	specks.position.y = 3.2
	specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	specks.emission_box_extents = Vector3(0.3, 0.05, 0.3)
	specks.direction = Vector3.DOWN
	specks.spread = 4.0
	specks.initial_velocity_min = 3.4
	specks.initial_velocity_max = 5.0
	specks.scale_amount_min = 0.5
	specks.scale_amount_max = 1.3
	return specks


## The shadow on the floor of something that is coming down.
static func shadow() -> MeshInstance3D:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.01
	disc.radial_segments = 24
	disc.rings = 0
	var node := MeshInstance3D.new()
	node.name = "Shadow"
	node.mesh = disc
	node.position.y = 0.065
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = MeshKit.flat_material(Color(0.04, 0.03, 0.09, 0.0))
	return node


## A pebble to throw.
static func pebble() -> MeshInstance3D:
	var kit := MeshKit.new()
	kit.ball(Vector3(0.09, 0.07, 0.085), DungeonArt.STONE.darkened(0.1))
	var stone := MeshInstance3D.new()
	stone.name = "Pebble"
	stone.mesh = kit.build()
	stone.material_override = MeshKit.solid_material()
	return stone


## A thin ring on the floor, for a sound: golden for the bell.
static func sound_wave(color := CharacterArt.GLOW) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.46
	ring.outer_radius = 0.5
	ring.rings = 40
	ring.ring_segments = 4
	var wave := MeshInstance3D.new()
	wave.mesh = ring
	wave.position.y = 0.08
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A sound goes through walls: the ring shows over them, but stays behind the characters.
	wave.material_override = MeshKit.drawn_over_terrain(MeshKit.flat_material(Color(color, 0.8)))
	return wave


## The outline of a question mark in faint dashes that walk round it, facing the camera: what would hang over an
## enemy if you threw. Drawn over everything.
static func faint_question() -> MeshInstance3D:
	if _question_mesh == null:
		_question_mesh = _dashed_letter("?")
	var node := MeshInstance3D.new()
	node.name = "FaintQuestion"
	node.mesh = _question_mesh
	node.basis = Basis.looking_at(-DungeonArt.TO_CAMERA)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = ANTS
	material.render_priority = MeshKit.DRAWN_LAST
	material.set_shader_parameter("color", ANTS_COLOR)
	node.material_override = material
	return node


## A ribbon along the outline of a letter in the font of the marks, with its middle at zero.
static func _dashed_letter(letter: String) -> ArrayMesh:
	var lines := _outline_of(letter)
	var bounds := Rect2(lines[0][0], Vector2.ZERO)
	for line in lines:
		for point in line:
			bounds = bounds.expand(point)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for line in lines:
		var length := 0.0
		for i in line.size():
			length += line[i].distance_to(line[(i + 1) % line.size()])
		# A whole number of dashes, or there is a seam.
		var each := length / maxf(2.0, roundf(length / ANTS_STEP))
		var gone := 0.0
		var sides: Array[Array] = []
		for i in line.size() + 1:
			var here := line[i % line.size()]
			var next := line[(i + 1) % line.size()]
			var way := (next - line[posmod(i - 1, line.size())]).normalized()
			var out := way.orthogonal() * ANTS_THICK / 2
			sides.append([here - bounds.get_center() - out, here - bounds.get_center() + out, gone / each])
			gone += here.distance_to(next)
		for i in line.size():
			for corner: Array in [[i, 0], [i, 1], [i + 1, 1], [i, 0], [i + 1, 1], [i + 1, 0]]:
				var side: Array = sides[corner[0]]
				tool.set_uv(Vector2(side[2], corner[1]))
				tool.add_vertex(Vector3(side[corner[1]].x, side[corner[1]].y, 0))
	return tool.commit()


## The closed lines round a letter, in tiles. Its curves are cut into short pieces.
static func _outline_of(letter: String) -> Array[PackedVector2Array]:
	const SIZE := 160
	var server := TextServerManager.get_primary_interface()
	var font := ThemeDB.fallback_font.get_rids()[0]
	var drawn := server.font_get_glyph_contours(font, SIZE, server.font_get_glyph_index(font, SIZE, letter.unicode_at(0), 0))
	var lines: Array[PackedVector2Array] = []
	var from := 0
	for last: int in drawn.contours:
		var points: Array[Vector3] = []
		for point: Vector3 in drawn.points.slice(from, last + 1):
			# A letter is measured downwards.
			points.append(Vector3(point.x, -point.y, point.z))
		from = last + 1
		# Between two points that only bend the line, the line itself passes halfway.
		var full: Array[Vector3] = []
		for i in points.size():
			var next := points[(i + 1) % points.size()]
			full.append(points[i])
			if points[i].z != TextServer.CONTOUR_CURVE_TAG_ON and next.z != TextServer.CONTOUR_CURVE_TAG_ON:
				var half := (points[i] + next) / 2
				full.append(Vector3(half.x, half.y, TextServer.CONTOUR_CURVE_TAG_ON))
		var line := PackedVector2Array()
		for i in full.size():
			var here := Vector2(full[i].x, full[i].y)
			if full[i].z == TextServer.CONTOUR_CURVE_TAG_ON:
				line.append(here * ANTS_PIXEL)
				continue
			var before := full[i - 1]
			var after := full[(i + 1) % full.size()]
			for step in range(1, 5):
				var along := step / 5.0
				line.append(Vector2(before.x, before.y).lerp(here, along).lerp(here.lerp(Vector2(after.x, after.y), along), along) * ANTS_PIXEL)
		lines.append(line)
	return lines


## A white star with four points, one unit from its middle to a tip: where a dagger goes in.
## It lies flat, so turn it to the camera. Drawn over everything.
static func flash() -> MeshInstance3D:
	var outline := PackedVector2Array()
	for i in 8:
		outline.append(Vector2.from_angle(TAU * i / 8) * (1.0 if i % 2 == 0 else 0.2))
	var node := _flat_shape(outline, Color.WHITE)
	node.name = "Flash"
	MeshKit.drawn_over_everything(node.material_override)
	node.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return node


## The mark of someone who is fed up: four red hooks around a gap, each bent in towards the
## middle, about one unit across. It lies flat, so turn it to the camera. Drawn over everything.
static func anger() -> Node3D:
	var node := Node3D.new()
	node.name = "Anger"
	for corner in 4:
		# A quarter of a ring around the corner of its own quarter, its round side to the middle.
		var middle := Vector2(0.5, 0.5).rotated(TAU * corner / 4)
		var hook := PackedVector2Array()
		for i in 7:
			hook.append(middle + Vector2.from_angle(TAU * corner / 4 + PI + PI / 2 * i / 6) * 0.44)
		for i in 7:
			hook.append(middle + Vector2.from_angle(TAU * corner / 4 + PI * 1.5 - PI / 2 * i / 6) * 0.27)
		# A white edge, or it is lost on a red enemy.
		var edge := _flat_shape(Geometry2D.offset_polygon(hook, 0.07, Geometry2D.JOIN_ROUND)[0], Color.WHITE)
		MeshKit.drawn_over_everything(edge.material_override)
		node.add_child(edge)
		var part := _flat_shape(hook, ANGER_COLOR)
		MeshKit.drawn_over_everything(part.material_override).render_priority += 1
		node.add_child(part)
	return node


static func _flat_shape(outline: PackedVector2Array, color: Color) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in Geometry2D.triangulate_polygon(outline):
		tool.add_vertex(Vector3(outline[index].x, 0, outline[index].y))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	var material := MeshKit.flat_material(color)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Every speck fades in and out, so none pops into view.
static func _make(name: String, amount: int, lifetime: float, radius: float, color: Color) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.gravity = Vector3.ZERO
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	mesh.radial_segments = 6 if radius < 0.1 else 12
	mesh.rings = 3 if radius < 0.1 else 6
	var material := MeshKit.flat_material(Color(1, 1, 1, 0.99))
	material.vertex_color_use_as_albedo = true
	# Or every colour here comes out paler than it was written.
	material.vertex_color_is_srgb = true
	material.render_priority = MeshKit.DRAWN_LAST
	mesh.material = material
	particles.mesh = mesh
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(color, 0.0), color, color, Color(color, 0.0)])
	particles.color_ramp = fade
	return particles
