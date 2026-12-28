extends SceneTree
## Makes src/art/stone_patches.png: where the stone of the walls is lighter or darker (red), and warmer or cooler (green).
## It repeats without a seam. A picture, because working it out at every pixel cost a phone a tenth of its time.
##
## godot --headless --path . -s tools/make_stone_patches.gd

const SIZE := 128


func _initialize() -> void:
	var picture := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			# Every wave fits a whole number of times.
			var at := Vector2(x + 0.5, y + 0.5) * TAU / SIZE
			# Wide patches with smaller ones in them.
			var patches := 0.65 * sin(at.x * 3 + at.y * 2) * sin(at.y * 4 - at.x + 4.1) \
				+ 0.35 * sin(at.x * 8 - at.y * 6) * sin(at.y * 9 + at.x * 4 + 2.0)
			var tint := sin(at.x * 2 - at.y * 3 + 0.7) * sin(at.y * 2 + at.x * 2 + 2.9)
			picture.set_pixel(x, y, Color(patches * 0.5 + 0.5, tint * 0.5 + 0.5, 0.0))
	picture.save_png("res://src/art/stone_patches.png")
	quit()
