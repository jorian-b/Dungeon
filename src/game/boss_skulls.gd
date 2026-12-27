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
## A skull comes down from this many times its size, in this long, and the next one this long
## after it.
const SLAM_FROM := 3.2
const SLAM_TIME := 0.13
const POP_APART := 0.22

## The skulls that can come off, from left to right. The last one that is left goes first.
var _skulls: Array[TextureRect] = []
var _left := 0
var _tweens: Array[Tween] = []
## Not shown yet: the boss is still coming.
var _held := false
var _pops: Array[Tween] = []
var _rings: Array[TextureRect] = []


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


## They slam down one after the other: each comes in big, hits its place, squashes, and throws
## off a ring of gold.
func pop_in() -> void:
	if not _held:
		return
	_held = false
	var at := 0
	for slot: Control in get_children():
		slot.scale = Vector2.ONE * SLAM_FROM
		slot.rotation = -0.5
		slot.modulate = Color(FLARE, 0.0)
		var tween := create_tween()
		_pops.append(tween)
		tween.tween_interval(at * POP_APART + 0.001)
		tween.tween_property(slot, "scale", Vector2.ONE, SLAM_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(slot, "rotation", 0.0, SLAM_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(slot, "modulate", Color(1.6, 1.4, 1.0), SLAM_TIME * 0.6)
		# It hits: flat for a moment, a ring flies off it, and it springs back.
		tween.tween_callback(_shock.bind(slot))
		tween.tween_property(slot, "scale", Vector2(1.45, 0.6), 0.05)
		tween.parallel().tween_property(slot, "modulate", FLARE, 0.05)
		tween.tween_property(slot, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(slot, "modulate", Color.WHITE, 0.32)
		at += 1


## A ring of gold in the shape of the skull, that grows and fades.
func _shock(slot: Control) -> void:
	for wave in 2:
		var ring := _make_skull()
		ring.modulate = Color(FLARE, 0.7 - wave * 0.3)
		ring.show_behind_parent = true
		slot.add_child(ring)
		_rings.append(ring)
		var tween := ring.create_tween().set_parallel()
		tween.tween_property(ring, "scale", Vector2.ONE * (2.4 + wave * 0.9), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(ring, "modulate:a", 0.0, 0.4)
		tween.chain().tween_callback(func() -> void:
			_rings.erase(ring)
			ring.queue_free())


## Shows them at once, as they are.
func release() -> void:
	_held = false
	for tween in _pops:
		tween.kill()
	_pops.clear()
	for ring in _rings:
		ring.queue_free()
	_rings.clear()
	for slot: Control in get_children():
		slot.scale = Vector2.ONE
		slot.rotation = 0.0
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
