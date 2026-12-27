extends SceneTree
## Makes the pictures of the pieces that the builder shows, so the game need not draw them.
## Run it after changing how a piece looks. It draws, so not headless:
## godot --path . -s tools/make_piece_pictures.gd


func _initialize() -> void:
	var pictures := PiecePictures.new()
	root.add_child(pictures)
	var stages: Dictionary[String, SubViewport] = {}
	for symbol in PiecePictures.all():
		stages[symbol] = pictures.make_stage(symbol, 4)
	for i in 4:
		await process_frame
	for symbol in stages:
		PiecePictures.fitted(stages[symbol].get_texture().get_image()).save_png(PiecePictures.file(symbol))
		print(PiecePictures.file(symbol))
	quit()
