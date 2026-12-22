extends RefCounted


func test_everyone_fits_on_a_tile(t) -> void:
	var looks := {"hero": CharacterArt.hero()}
	for kind: EnemyState.Kind in EnemyState.Kind.values():
		looks[EnemyState.Kind.keys()[kind]] = CharacterArt.enemy(kind)
	for name: String in looks:
		var body: AABB = looks[name].body.get_aabb()
		t.check(body.position.x > -0.5 and body.end.x < 0.5, name + " is not too wide")
		t.check(body.position.z > -0.5 and body.end.z < 0.6, name + " is not too deep")
		t.check(body.position.y > -0.01, name + " stands on the floor")


func test_models_are_made_once(t) -> void:
	t.check(CharacterArt.hero() == CharacterArt.hero(), "hero")
	t.check(CharacterArt.enemy(EnemyState.Kind.GUARD) == CharacterArt.enemy(EnemyState.Kind.GUARD), "guard")


func test_only_the_rogue_and_patrol_have_a_dangling_part(t) -> void:
	t.check(CharacterArt.hero().dangle != null, "rogue scarf")
	t.check(CharacterArt.enemy(EnemyState.Kind.PATROL).dangle != null, "patrol lantern")
	t.check(CharacterArt.enemy(EnemyState.Kind.GUARD).dangle == null, "guard")
	t.check(CharacterArt.enemy(EnemyState.Kind.HUNTER).dangle == null, "hunter")
	t.check(CharacterArt.enemy(EnemyState.Kind.GUARD).sway < CharacterArt.hero().sway, "guard is stiffest")


## The hero, and every kind of enemy in every mood, with a name for the messages.
func everyone() -> Dictionary[String, PieceView]:
	var pieces: Dictionary[String, PieceView] = {"hero": PieceView.make_hero()}
	for kind: EnemyState.Kind in EnemyState.Kind.values():
		for mode: EnemyState.Mode in EnemyState.Mode.values():
			var enemy := EnemyState.new()
			enemy.kind = kind
			enemy.mode = mode
			var piece := PieceView.make_enemy(enemy)
			piece.set_mark(enemy, false)
			pieces["%s %s" % [EnemyState.Kind.keys()[kind], EnemyState.Mode.keys()[mode]]] = piece
	return pieces


func test_idle_never_turns_a_body(t) -> void:
	var pieces := everyone()
	for name: String in pieces:
		var piece := pieces[name]
		piece.face(Vector2i.RIGHT)
		var facing := piece.rotation.y
		var turned := false
		var far := 0.0
		for i in 400:
			piece.idle(0.05)
			turned = turned or piece.rotation.y != facing or piece._idle.rotation.y != 0.0 \
				or piece._body.rotation.y != 0.0
			far = maxf(far, piece._idle.position.length())
		t.check(not turned, name + " keeps facing the same way")
		t.check(far < 0.05, name + " stays on its spot")
		t.check(piece._body.transform == Transform3D.IDENTITY, name + ": the body is left to the tweens")
		piece.free()


func test_only_a_hunter_that_lost_you_looks_around(t) -> void:
	var pieces := everyone()
	for name: String in pieces:
		var piece := pieces[name]
		var most := 0.0
		for i in 400:
			piece.idle(0.05)
			most = maxf(most, absf(piece._head.rotation.y))
		if name == "HUNTER LOST":
			t.check(most > 0.3, name + " looks around")
		elif name.ends_with("LOST"):
			# Only hunters ever lose you, but the others must not break if they did.
			t.check(most < 0.601, name)
		else:
			t.check(most == 0.0, name + " looks straight ahead")
		piece.free()


func test_a_knocked_out_piece_holds_still(t) -> void:
	var pieces := everyone()
	for name: String in pieces:
		var piece := pieces[name]
		for i in 30:
			piece.idle(0.05)
		piece.knock_out()
		var idle := piece._idle.transform
		var body := piece._body.transform
		var head := piece._head.transform
		for i in 100:
			piece.idle(0.05)
		t.check(piece._idle.transform == idle and piece._body.transform == body
			and piece._head.transform == head, name + " lies still")
		t.check(idle == Transform3D.IDENTITY, name + " is not left leaning")
		t.check(not piece.is_processing(), name + " stops idling")
		piece.free()


func test_only_a_patrol_carries_a_light(t) -> void:
	var pieces := everyone()
	for name: String in pieces:
		var lights := pieces[name].find_children("*", "OmniLight3D", true, false).size()
		t.check(lights == (1 if name.begins_with("PATROL") else 0), "%s has %d lights" % [name, lights])
		pieces[name].free()


func test_landing_ends_at_full_size(t) -> void:
	var piece := PieceView.make_hero()
	t.root.add_child(piece)
	# The frame after a slow test is a long one, and would swallow the whole squash.
	await t.process_frame
	await t.process_frame
	piece.land(piece.create_tween().set_parallel(), 0.0)
	var lowest := 1.0
	var until := Time.get_ticks_msec() + 400
	while Time.get_ticks_msec() < until:
		await t.process_frame
		lowest = minf(lowest, piece._body.scale.y)
	t.check(lowest < 0.95, "squashed on the way")
	t.check(piece._body.scale == Vector3.ONE, "back to full size")
	piece.free()


func test_see_through_things_are_drawn_in_a_fixed_order(t) -> void:
	var hero := PieceView.make_hero()
	hero.set_faded(true)
	var skin := hero._skin
	t.check(skin.albedo_color == PieceView.STEALTH_TINT, "tinted at once")
	var shown := hero._meshes[0].material_override as ShaderMaterial
	t.check(shown != null and shown.shader == MeshKit.DEPTH_ONLY and shown.next_pass == skin,
		"its shape is drawn first and its colours after")
	t.check(shown.render_priority < skin.render_priority, "for every piece, before any colours")
	t.check(skin.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED, "the colours leave the depth alone")
	t.check(hero._meshes.size() == 3 and hero._meshes.all(func(mesh: MeshInstance3D) -> bool:
		return mesh.material_override == shown), "body, head and scarf alike")
	for mark: RoomView.Mark in RoomView.Mark.values():
		t.check(RoomView._mark_material(mark).render_priority < shown.render_priority,
			"markings are drawn before the hero")
	var dust := AirArt.dust(Vector2i(5, 7))
	t.check(dust.mesh.surface_get_material(0).render_priority > skin.render_priority,
		"dust is drawn after the hero")
	dust.free()
	hero.free()


func test_the_scarf_never_swings_into_the_body(t) -> void:
	var hero := PieceView.make_hero()
	var least := INF
	for i in 400:
		hero.idle(0.05)
		least = minf(least, hero._dangle.rotation.x)
	t.check(least >= 0.0, "it only swings away from the back, least was %.2f" % least)
	hero.free()
