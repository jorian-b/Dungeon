class_name Sounds
extends Node
## What you hear: only the skulls that drop onto the ribbon after a room. The rest of the game is silent.
## tools/make_sounds.py makes the sounds. Nothing in the game can only be heard.

const FOLDER := "res://src/audio/skull_%d.ogg"
## One for every skull a room can have, each deeper than the one before. They begin with the air of the fall, and hit
## after StarBanner.FALL.
const SKULLS := 4
const LOUD := -4.0

var on := true
## Each has its own, so that it rings on while the next one lands.
var players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for i in SKULLS:
		var player := AudioStreamPlayer.new()
		player.stream = load(FOLDER % (i + 1))
		player.volume_db = LOUD
		add_child(player)
		players.append(player)


## `have` is how many skulls of the room you have, with this one.
func skull(have: int) -> void:
	if on:
		players[clampi(have, 1, SKULLS) - 1].play()
