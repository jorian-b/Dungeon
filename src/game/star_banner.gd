class_name StarBanner
extends Control
## The stars of a room side by side on a curved ribbon, with what each is for in small text above
## it. Those you have are golden, the others are only cut out. Nothing on it can be clicked.
## What stands right under it hangs from the ribbon: its top is behind the front.

const STAR := preload("res://src/art/icons/star.svg")
const GOLD := Color(0.96, 0.72, 0.3)
## The golden button.
const FILL := Color(0.88, 0.62, 0.24)
const MISSING := Color(0.91, 0.863, 0.753, 0.28)
const SIZE := Vector2(960, 214)
const BONE := Color("fff1cf")
const RIBBON := Color("6b1423")
const RIBBON_BACK := Color("420b17")
const SHADOW := Color(0.04, 0.03, 0.07, 0.8)
## Half as wide as the front of the ribbon, how high it is, and how much it curves.
const HALF := 368.0
const HEIGHT := 104.0
const CURVE := 0.00042
const TOP := 144.0
## Between two stars.
const APART := 236.0
const RADIUS := 84.0
## How far the stars and the sides of the ribbon come below its own height.
const BELOW := 118.0

## How large each star that you have is drawn, for when it pops up.
var _grown: Array[float] = []
var _have: Array[bool] = []
var _texts: Array[Label] = []
var _tails := Control.new()


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# The front lies over what hangs from it, the ends go behind that.
	z_index = 1
	_tails.z_index = -1
	_tails.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tails.draw.connect(_draw_tails)
	add_child(_tails)


## One small star, for the map.
static func icon(have: bool, size: float) -> TextureRect:
	var star := TextureRect.new()
	star.texture = STAR
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.custom_minimum_size = Vector2(size, size)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.modulate = GOLD if have else MISSING
	return star


## `stars` as Stars.of gives them, and the bits of those you have. The `fresh` ones pop up.
func fill(stars: Array[Array], have: int, fresh := 0) -> void:
	for text in _texts:
		remove_child(text)
		text.queue_free()
	_texts.clear()
	_have.clear()
	_grown.clear()
	var wait := 0.1
	for i in stars.size():
		var bit: int = stars[i][0]
		_have.append(have & bit != 0)
		_grown.append(0.0 if fresh & bit != 0 else 1.0)
		var text := Label.new()
		text.text = stars[i][1]
		text.add_theme_font_size_override("font_size", 32)
		text.add_theme_color_override("font_outline_color", SHADOW)
		text.add_theme_constant_override("outline_size", 10)
		text.add_theme_constant_override("line_spacing", -6)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.size = Vector2(APART - 14, 90)
		text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		text.position = Vector2(_across(i, stars.size()) + SIZE.x / 2 - text.size.x / 2, TOP - 42 - text.size.y + _drop(_across(i, stars.size())))
		text.modulate.a = 1.0 if _have[i] else 0.75
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(text)
		_texts.append(text)
		if fresh & bit != 0:
			var pop := create_tween()
			pop.tween_method(_grow.bind(i), 0.0, 1.0, 0.35).set_delay(wait).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			wait += 0.22
	queue_redraw()


func _grow(size_now: float, i: int) -> void:
	if i < _grown.size():
		_grown[i] = size_now
		queue_redraw()


static func _across(i: int, count: int) -> float:
	return (i - (count - 1) / 2.0) * APART


## How much lower the ribbon hangs this far from its middle.
static func _drop(across: float) -> float:
	return across * across * CURVE


func _draw_tails() -> void:
	for side: float in [-1.0, 1.0]:
		_draw_tail(side)


func _draw() -> void:
	var front := _band(-HALF, HALF, 0.0)
	draw_set_transform(Vector2(0, 9))
	draw_colored_polygon(front, SHADOW)
	draw_set_transform(Vector2.ZERO)
	_draw_cloth(self, front, RIBBON)
	for i in _have.size():
		var across := _across(i, _have.size())
		var at := Vector2(SIZE.x / 2 + across, TOP + HEIGHT / 2 + _drop(across) - 4)
		var lean := atan(2 * across * CURVE)
		# The place of the star, cut out of the ribbon.
		var hole := _star(at, RADIUS, lean)
		draw_colored_polygon(hole, RIBBON_BACK.darkened(0.35))
		draw_polyline(hole + PackedVector2Array([hole[0]]), Color(BONE, 0.35), 4.0, true)
		if _have[i] and _grown[i] > 0.01:
			_draw_star(at, RADIUS * _grown[i], lean)


## A piece of the ribbon, along its top and back along its bottom.
func _band(from: float, to: float, lower: float) -> PackedVector2Array:
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	for i in 25:
		var across := lerpf(from, to, i / 24.0)
		var at := Vector2(SIZE.x / 2 + across, TOP + lower + _drop(across))
		top.append(at)
		bottom.append(at + Vector2(0, HEIGHT))
	bottom.reverse()
	return top + bottom


static func _draw_cloth(on: CanvasItem, shape: PackedVector2Array, color: Color) -> void:
	on.draw_colored_polygon(shape, color)
	on.draw_polyline(shape + PackedVector2Array([shape[0]]), BONE, 5.0, true)


## The end of the ribbon, folded back behind it, with a notch cut out.
func _draw_tail(side: float) -> void:
	var middle := SIZE.x / 2
	var inner := HALF - 62
	var outer := HALF + 98
	var low := TOP + 26
	var tail := PackedVector2Array([
		Vector2(middle + side * inner, low + _drop(inner)), Vector2(middle + side * outer, low + _drop(outer)),
		Vector2(middle + side * (outer - 44), low + _drop(outer - 44) + HEIGHT / 2),
		Vector2(middle + side * outer, low + _drop(outer) + HEIGHT), Vector2(middle + side * inner, low + _drop(inner) + HEIGHT)])
	_draw_cloth(_tails, tail, RIBBON.darkened(0.28))
	# The fold, in the shade of the front.
	_tails.draw_colored_polygon(PackedVector2Array([
		Vector2(middle + side * inner, TOP + HEIGHT + _drop(inner)), Vector2(middle + side * HALF, TOP + HEIGHT + _drop(HALF)),
		Vector2(middle + side * inner, low + HEIGHT + _drop(inner))]), RIBBON_BACK)


## A stout star with its points cut off, as the corners of the buttons are.
static func _star(at: Vector2, radius: float, lean: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 5:
		var tip := Vector2.UP.rotated(lean + i * TAU / 5) * radius
		var before := Vector2.UP.rotated(lean + (i - 0.5) * TAU / 5) * radius * 0.6
		var after := Vector2.UP.rotated(lean + (i + 0.5) * TAU / 5) * radius * 0.6
		points.append(at + tip.lerp(before, 0.2))
		points.append(at + tip.lerp(after, 0.2))
		points.append(at + after)
	return points


## Flat, with a light edge and a hard shadow, like the buttons.
func _draw_star(at: Vector2, radius: float, lean: float) -> void:
	var points := _star(at, radius, lean)
	var edge := points + PackedVector2Array([points[0], points[1]])
	draw_set_transform(Vector2(0, 9))
	draw_colored_polygon(points, SHADOW)
	draw_polyline(edge, SHADOW, 6.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_colored_polygon(points, FILL)
	draw_polyline(edge, BONE, 6.0, true)
