class_name DoorLights
extends Node3D
## The flames on the two posts of the exit. They glow, but give no light of their own: every real
## light costs a phone time.

const SIZE := 0.8

var _time := randf() * 10.0


func add_flame(at: Vector3) -> void:
	var flame := Torch.make_flame()
	flame.position = at
	add_child(flame)
	Torch.dance(flame, _time, SIZE)


func _process(delta: float) -> void:
	_time += delta
	for i in get_child_count():
		Torch.dance(get_child(i) as MeshInstance3D, _time + i * 4.7, SIZE)
