class_name AirArt
extends RefCounted
## Small things that float: dust in the light, embers over a flame, a puff under a foot.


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


## A little dust kicked up by a step. Goes away by itself.
static func puff() -> CPUParticles3D:
	var specks := _make("Puff", 6, 0.35, 0.03, Color(DungeonArt.FLOOR.lightened(0.2), 0.5))
	specks.one_shot = true
	specks.explosiveness = 1.0
	specks.direction = Vector3.UP
	specks.spread = 80.0
	specks.flatness = 0.7
	specks.initial_velocity_min = 0.5
	specks.initial_velocity_max = 0.9
	specks.damping_min = 2.0
	specks.damping_max = 2.0
	specks.finished.connect(specks.queue_free)
	return specks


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
	mesh.radial_segments = 6
	mesh.rings = 3
	var material := MeshKit.flat_material(Color(1, 1, 1, 0.99))
	material.vertex_color_use_as_albedo = true
	material.render_priority = MeshKit.DRAWN_LAST
	mesh.material = material
	particles.mesh = mesh
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(color, 0.0), color, color, Color(color, 0.0)])
	particles.color_ramp = fade
	return particles
