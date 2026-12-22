class_name RoomState
extends RefCounted
## Everything that is true about a room at one moment.

enum Status { PLAYING, WON, DEAD }

var size: Vector2i
## Used as sets, keyed by Vector2i. They never change, so copies share them.
var walls: Dictionary = {}
var spikes: Dictionary = {}
var exit: Vector2i
var hero: Vector2i
var enemies: Array[EnemyState] = []
## Enemies beaten in the last turn: id to the tile where it happened.
var beaten: Dictionary = {}
var turn: int = 0
var status: Status = Status.PLAYING


func spikes_up() -> bool:
	return turn % 2 == 1


## Leaves out `beaten`, which only describes the turn that led here.
func copy() -> RoomState:
	var other := RoomState.new()
	other.size = size
	other.walls = walls
	other.spikes = spikes
	other.exit = exit
	other.hero = hero
	for enemy in enemies:
		other.enemies.append(enemy.copy())
	other.turn = turn
	other.status = status
	return other


## Two states with the same key play out the same way from here on.
func key() -> String:
	var parts := [hero, turn % 2, status]
	for enemy in enemies:
		parts.append_array([enemy.id, enemy.pos, enemy.facing, enemy.mode, enemy.target])
	return str(parts)
