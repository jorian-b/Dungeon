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
