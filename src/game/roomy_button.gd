class_name RoomyButton
extends Button
## A button that also answers to a touch just next to it.

const MARGIN := 40.0


func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).grow(MARGIN).has_point(point)
