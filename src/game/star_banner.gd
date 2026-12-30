class_name StarBanner
extends Control
## The stars of a room, drawn as skulls, side by side on a curved ribbon, with what each is for in small text above
## it. Those you have are golden, the others are only cut out.
## What stands right under it hangs from the ribbon: its top is behind the front.

## Someone tapped a skull, and this is how to get it.
signal asked(how: String)
## A new skull starts to fall, and with it you have this many. It comes as much early as a sound takes to come out.
signal falling(have: int)

const PICTURE := preload("res://src/art/icons/boss.svg")
const GOLD := Color(0.96, 0.72, 0.3)
## One that you still miss.
const EMPTY := Color("35101a")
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
## Between two stars, and how large each is. Four are closer together and smaller, to fit the same ribbon.
const APART := 236.0
const SKULL := 150.0
const APART_4 := 184.0
const SKULL_4 := 128.0
## How far the stars and the sides of the ribbon come below its own height.
const BELOW := 118.0
## A new one falls this long, from this much larger and higher, and shakes and throws up dust when it lands.
const FALL := 0.2
const FROM_SIZE := 2.7
const FROM_HEIGHT := 230.0
const BETWEEN := 0.32
const DUST_TIME := 0.6
const PUFFS := 16
const DUST := Color("d9c7a6")

## For how long each has been falling and lying. Below 0 it is still to come.
var _age: Array[float] = []
var _have: Array[bool] = []
var _texts: Array[Label] = []
## What feels a tap on a skull.
var taps: Array[Button] = []
## Where to put them, if a tap on a skull has to tell how to get it. It has to lie over what hangs from the ribbon,
## for that covers the lower half of the skulls and would catch the tap.
var taps_on: Control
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
	set_process(false)
	set_notify_transform(true)


## One small star, for the map.
static func icon(have: bool, size: float) -> TextureRect:
	var star := TextureRect.new()
	star.texture = PICTURE
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.custom_minimum_size = Vector2(size, size)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.modulate = GOLD if have else MISSING
	return star


## `stars` as Stars.of gives them, and the bits of those you have. The `fresh` ones fall onto it one by one.
func fill(stars: Array[Array], have: int, fresh := 0) -> void:
	for text in _texts:
		remove_child(text)
		text.queue_free()
	_texts.clear()
	for tap in taps:
		tap.get_parent().remove_child(tap)
		tap.queue_free()
	taps.clear()
	_have.clear()
	_age.clear()
	var wait := 0.2
	for i in stars.size():
		var bit: int = stars[i][0]
		_have.append(have & bit != 0)
		_age.append(-wait if fresh & bit != 0 else INF)
		if fresh & bit != 0:
			wait += BETWEEN
		var text := Label.new()
		text.text = stars[i][1]
		text.add_theme_font_size_override("font_size", 32 if stars.size() < 4 else 26)
		text.add_theme_color_override("font_outline_color", SHADOW)
		text.add_theme_constant_override("outline_size", 10)
		text.add_theme_constant_override("line_spacing", -6)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
		text.size = Vector2(_apart(stars.size()) - (14 if stars.size() < 4 else 2), 90)
		text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		text.position = Vector2(_across(i, stars.size()) + SIZE.x / 2 - text.size.x / 2, TOP - 42 - text.size.y + _drop(_across(i, stars.size())))
		text.modulate.a = 1.0 if _have[i] else 0.75
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(text)
		if taps_on != null:
			var tap := Buttons.unseen()
			tap.size = Vector2(_apart(stars.size()) - 10, 200)
			tap.pressed.connect(asked.emit.bind(stars[i][2]))
			taps_on.add_child(tap)
			taps.append(tap)
		_texts.append(text)
	_place_taps()
	_tails.position.y = 0.0
	set_process(fresh != 0)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED or what == NOTIFICATION_VISIBILITY_CHANGED:
		_place_taps()


## They do not move along or hide by themselves.
func _place_taps() -> void:
	for i in taps.size():
		taps[i].visible = visible
		taps[i].global_position = global_position + middle_of(i) - Vector2(taps[i].size.x / 2, 128)


func _process(delta: float) -> void:
	var moving := false
	var heard := -minf(AudioServer.get_output_latency(), 0.1)
	# Those that were there before count first, whatever their place on the ribbon.
	var have := _age.count(INF) - _have.count(false)
	for i in _age.size():
		if _age[i] != INF:
			have += 1
			if _age[i] < heard and _age[i] + delta >= heard and is_visible_in_tree():
				falling.emit(have)
		_age[i] += delta
		moving = moving or _age[i] < FALL + DUST_TIME
	_tails.position.y = _dip()
	set_process(moving)
	queue_redraw()


## How far the ribbon is pushed down by what fell on it.
func _dip() -> float:
	var dip := 0.0
	for age in _age:
		dip += 20.0 * _shake(age)
	return dip


## Swings out after the landing: 1 at once, then up and down to 0.
static func _shake(age: float) -> float:
	var since := age - FALL
	return exp(-since * 9.0) * cos(since * 26.0) if since >= 0.0 and since < DUST_TIME else 0.0


static func _across(i: int, count: int) -> float:
	return (i - (count - 1) / 2.0) * _apart(count)


static func _apart(count: int) -> float:
	return APART if count < 4 else APART_4


func _size_of_skull() -> float:
	return SKULL if _have.size() < 4 else SKULL_4


## How much lower the ribbon hangs this far from its middle.
static func _drop(across: float) -> float:
	return across * across * CURVE


func middle_of(i: int) -> Vector2:
	var across := _across(i, _have.size())
	return Vector2(SIZE.x / 2 + across, TOP + HEIGHT / 2 + _drop(across) - 4)


func _draw_tails() -> void:
	for side: float in [-1.0, 1.0]:
		_draw_tail(side)


func _draw() -> void:
	var front := _band(-HALF, HALF, 0.0)
	var dip := Vector2(0, _dip())
	draw_set_transform(dip + Vector2(0, 9))
	draw_colored_polygon(front, SHADOW)
	draw_set_transform(dip)
	_draw_cloth(self, front, RIBBON)
	for i in _have.size():
		var across := _across(i, _have.size())
		var at := middle_of(i) + dip
		# It leans with the ribbon.
		var lean := atan(2 * across * CURVE)
		_draw_skull(at, lean, Vector2.ONE, EMPTY)
		if not _have[i] or _age[i] < 0.0:
			continue
		if _age[i] < FALL:
			# Faster and faster.
			var left := 1.0 - pow(_age[i] / FALL, 2.5)
			var color := Color(GOLD, minf(1.0, _age[i] / FALL * 2.5))
			_draw_skull(at - Vector2(0, FROM_HEIGHT * left), lean, Vector2.ONE * lerpf(1.0, FROM_SIZE, left), color)
		else:
			draw_dust(self, at, lean, _age[i] - FALL, i)
			var squash := 0.28 * _shake(_age[i])
			_draw_skull(at + Vector2(0, _size_of_skull() * squash / 2), lean, Vector2(1.0 + squash, 1.0 - squash), GOLD)


## Puffs that shoot out to all sides from where it landed, mostly sideways, and drift up as they fade.
static func draw_dust(on: CanvasItem, at: Vector2, lean: float, since: float, seed_of: int) -> void:
	if since >= DUST_TIME:
		return
	var random := RandomNumberGenerator.new()
	random.seed = seed_of + 1
	var gone := since / DUST_TIME
	var out := 1.0 - pow(1.0 - gone, 3.0)
	for k in PUFFS:
		var way := Vector2.RIGHT.rotated(TAU * k / PUFFS + random.randf_range(-0.2, 0.2))
		var far := random.randf_range(65.0, 135.0)
		var size := random.randf_range(13.0, 27.0) * (0.6 + 0.4 * out) * (1.0 - gone * gone)
		var puff := PackedVector2Array()
		for corner in 6:
			puff.append(Vector2.RIGHT.rotated(corner * TAU / 6 + far + gone * 2.0) * size)
		on.draw_set_transform(at + (way * Vector2(1.0, 0.62) * (35.0 + far * out)).rotated(lean) - Vector2(0, 26.0 * gone * gone))
		if size > 1.0:
			on.draw_colored_polygon(puff, Color(DUST, 0.85 * (1.0 - gone)))
	on.draw_set_transform(Vector2.ZERO)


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


## Flat, with a hard shadow, like the buttons.
func _draw_skull(at: Vector2, lean: float, grown: Vector2, color: Color) -> void:
	var size := _size_of_skull() * grown
	draw_set_transform(at + Vector2(0, 9), lean)
	draw_texture_rect(PICTURE, Rect2(-size / 2, size), false, Color(SHADOW, SHADOW.a * color.a))
	draw_set_transform(at, lean)
	draw_texture_rect(PICTURE, Rect2(-size / 2, size), false, color)
	draw_set_transform(Vector2.ZERO)
