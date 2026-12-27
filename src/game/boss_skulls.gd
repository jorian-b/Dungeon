class_name BossSkulls
extends HBoxContainer
## How many hits a boss still takes, over its room: a skull for each. One that is knocked off
## flares up, breaks loose and falls, and leaves a faint mark where it was. While a boss is shown
## coming in they are held back, and pop up one by one when it has landed.

const SKULL := preload("res://src/art/icons/boss.svg")
const SIZE := 96.0
const GONE := Color(1, 1, 1, 0.2)
const FLARE := Color(1.0, 0.78, 0.3)
const FLARE_TIME := 0.12
const FALL_TIME := 0.5
const POP_TIME := 0.28
const POP_APART := 0.16

## The skulls that can come off, from left to right. The last one that is left goes first.
var _skulls: Array[TextureRect] = []
var _left := 0
var _tweens: Array[Tween] = []
## Not shown yet: the boss is still coming.
var _held := false
var _pops: Array[Tween] = []


## A boss with this many hits comes in.
func start(hits: int) -> void:
	release()
	for child in get_children():
		child.free()
	_skulls.clear()
	for i in hits:
		var slot := Control.new()
		slot.custom_minimum_size = Vector2.ONE * SIZE
		slot.pivot_offset = Vector2.ONE * SIZE / 2
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(slot)
		var mark := _make_skull()
		mark.modulate = GONE
		slot.add_child(mark)
		var skull := _make_skull()
		slot.add_child(skull)
		_skulls.append(skull)
	_left = hits
	show_hits(hits)


## How many it still takes now. `after` seconds from now one that it lost is knocked off; without
## it they are just shown.
func show_hits(hits: int, after := -1.0) -> void:
	hits = clampi(hits, 0, _skulls.size())
	if after < 0.0 or hits >= _left:
		for tween in _tweens:
			tween.kill()
		_tweens.clear()
		for i in _skulls.size():
			_rest(_skulls[i], i < hits)
	else:
		for i in range(hits, _left):
			_knock_off(_skulls[i], after + (_left - 1 - i) * 0.12)
	_left = hits


func left() -> int:
	return _left


## Keeps them out of sight until `pop_in`, or `release` when the boss is not shown after all.
func hold() -> void:
	release()
	_held = true
	for slot: Control in get_children():
		slot.modulate.a = 0.0


func is_held() -> bool:
	return _held


## They pop up one after the other, each with a flare of gold.
func pop_in() -> void:
	if not _held:
		return
	_held = false
	var at := 0
	for slot: Control in get_children():
		slot.scale = Vector2.ONE * 0.2
		slot.modulate = Color(FLARE, 0.0)
		var tween := create_tween()
		_pops.append(tween)
		tween.tween_interval(at * POP_APART + 0.001)
		tween.tween_property(slot, "scale", Vector2.ONE, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(slot, "modulate", FLARE, POP_TIME * 0.4)
		tween.tween_property(slot, "modulate", Color.WHITE, 0.25)
		at += 1


## Shows them at once, as they are.
func release() -> void:
	_held = false
	for tween in _pops:
		tween.kill()
	_pops.clear()
	for slot: Control in get_children():
		slot.scale = Vector2.ONE
		slot.modulate = Color.WHITE


func _make_skull() -> TextureRect:
	var skull := TextureRect.new()
	skull.texture = SKULL
	skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skull.size = Vector2.ONE * SIZE
	skull.pivot_offset = Vector2.ONE * SIZE / 2
	skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return skull


func _rest(skull: TextureRect, there: bool) -> void:
	skull.visible = there
	skull.position = Vector2.ZERO
	skull.rotation = 0.0
	skull.scale = Vector2.ONE
	skull.modulate = Color.WHITE


func _knock_off(skull: TextureRect, after: float) -> void:
	var side := 1.0 if randf() < 0.5 else -1.0
	var tween := create_tween()
	_tweens.append(tween)
	tween.tween_interval(maxf(after, 0.001))
	# It swells and flares up,
	tween.tween_property(skull, "scale", Vector2.ONE * 1.55, FLARE_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(skull, "modulate", FLARE, FLARE_TIME)
	# rattles,
	for shake in 4:
		tween.tween_property(skull, "rotation", 0.3 * side * (1 if shake % 2 == 0 else -1), 0.045)
	# and drops out of the row.
	tween.tween_property(skull, "position", Vector2(side * SIZE * 0.5, SIZE * 1.5), FALL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(skull, "rotation", side * 2.4, FALL_TIME)
	tween.parallel().tween_property(skull, "scale", Vector2.ONE * 0.8, FALL_TIME)
	tween.parallel().tween_property(skull, "modulate", Color(FLARE, 0.0), FALL_TIME).set_ease(Tween.EASE_IN)
	tween.tween_callback(skull.hide)
