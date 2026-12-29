class_name Sounds
extends Node
## What you hear. The game is about being quiet, so its sounds are too: one at most for every turn, soft and short, and
## never the same one twice in a row. tools/make_sounds.py makes them. Nothing in the game can only be heard.

const FOLDER := "res://src/audio/%s_%d.ogg"
## Each sound: how many variations there are, and how loud it is, in dB. The files are all equally loud.
const ALL: Dictionary[String, Array] = {
	"spotted": [4, -8.0],
	"stab": [5, -16.0],
	"caught": [4, -9.0],
	"pebble": [4, -10.0],
	"spikes": [5, -20.0],
	"shadow_step": [3, -12.0],
	"step": [8, -23.0],
	"solved": [3, -11.0],
}
## How near spikes have to be to hear them, in steps.
const SPIKES_NEAR := 2

var on := true
var _players: Dictionary[String, AudioStreamPlayer] = {}


func _ready() -> void:
	for what in ALL:
		var some := AudioStreamRandomizer.new()
		some.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		some.random_pitch = 1.04
		some.random_volume_offset_db = 1.0
		for i: int in ALL[what][0]:
			some.add_stream(-1, load(FOLDER % [what, i + 1]))
		var player := AudioStreamPlayer.new()
		player.stream = some
		player.volume_db = ALL[what][1]
		add_child(player)
		_players[what] = player


func play(what: String) -> void:
	if on:
		_players[what].play()


## What to play for a turn: only what matters most in it, or "" for nothing.
static func of_turn(before: RoomState, after: RoomState) -> String:
	if after.status == RoomState.Status.DEAD:
		return "caught"
	if after.status == RoomState.Status.WON:
		return "solved"
	# One that lost you for a moment and sees you again is no news.
	if _is_after_you(after, [EnemyState.Mode.CHASING]) and not _is_after_you(before, [EnemyState.Mode.CHASING, EnemyState.Mode.LOST]):
		return "spotted"
	if after.beaten.values().has(after.hero) or not after.hurt.is_empty():
		return "stab"
	if after.noises < before.noises or after.distracts < before.distracts:
		return "pebble"
	if after.shadow_steps < before.shadow_steps:
		return "shadow_step"
	if after.spikes_up() and not before.spikes_up() and after.spikes.keys().any(func(tile: Vector2i) -> bool:
			return absi(tile.x - after.hero.x) + absi(tile.y - after.hero.y) <= SPIKES_NEAR):
		return "spikes"
	return "" if after.hero == before.hero else "step"


static func _is_after_you(state: RoomState, modes: Array) -> bool:
	return state.enemies.any(func(enemy: EnemyState) -> bool: return enemy.mode in modes)
