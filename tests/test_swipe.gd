extends RefCounted


func test_directions(t) -> void:
	t.check(SwipeInput.classify(Vector2.ZERO, Vector2(100, 20)) == Vector2i.RIGHT, "right")
	t.check(SwipeInput.classify(Vector2.ZERO, Vector2(-100, 20)) == Vector2i.LEFT, "left")
	t.check(SwipeInput.classify(Vector2.ZERO, Vector2(10, -90)) == Vector2i.UP, "up")
	t.check(SwipeInput.classify(Vector2.ZERO, Vector2(10, 90)) == Vector2i.DOWN, "down")


func test_shaky_tap(t) -> void:
	t.check(SwipeInput.classify(Vector2.ZERO, Vector2(12, 9)) == Vector2i.ZERO, "a tap")
