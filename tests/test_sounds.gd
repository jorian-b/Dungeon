extends RefCounted

const MAIN := preload("res://tests/test_main.gd")


## What is heard while these skulls drop onto the ribbon. The bits stand for three skulls.
func heard(t, have: int, fresh: int) -> Array[int]:
	var ribbon := StarBanner.new()
	t.root.add_child(ribbon)
	var all: Array[int] = []
	ribbon.falling.connect(func(number: int) -> void: all.append(number))
	ribbon.fill([[1, "a", ""], [2, "b", ""], [4, "c", ""]], have, fresh)
	ribbon.set_process(false)
	for i in 40:
		ribbon._process(0.05)
	ribbon.free()
	return all


func test_every_new_skull_is_heard_once(t) -> void:
	t.check(str(heard(t, 7, 7)) == "[1, 2, 3]", "three new ones")
	t.check(str(heard(t, 7, 1)) == "[3]", "the first on the ribbon can be the last you get")
	t.check(str(heard(t, 5, 4)) == "[2]", "one is still missing")
	t.check(heard(t, 3, 0).is_empty(), "nothing new")


func test_a_skull_that_falls_plays_its_sound(t) -> void:
	var game: Node = await MAIN.new().open(t)
	t.check(game.sounds.players.all(func(player: AudioStreamPlayer) -> bool: return player.stream != null), "they are all there")
	game.result_stars.falling.emit(2)
	t.check(game.sounds.players.map(func(player: AudioStreamPlayer) -> bool: return player.playing) == [false, true, false, false], "the second")
	game.free()


func test_the_menu_turns_the_sound_off(t) -> void:
	var game: Node = await MAIN.new().open(t)
	t.check(game.sounds.on, "on at first")
	game.sound_button.pressed.emit()
	t.check(not game.sounds.on and not Progress.sound() and game.sound_button.text == "Sound: off", "off, and remembered")
	game.result_stars.falling.emit(1)
	t.check(not game.sounds.players[0].playing, "silent")
	Progress.wipe("rogue")
	t.check(not Progress.sound(), "also after wiping the progress")
	Progress.set_sound(true)
	game.free()
