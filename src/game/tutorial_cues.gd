class_name TutorialCues
extends Control
## Shows what the tutorial asks for: a hand that swipes or taps, an arrow above a tile, a glow
## around a button. A step that is new darkens the rest of the screen and says what to do.
## It only shows, and never takes input.

const HAND := preload("res://src/art/icons/hand.svg")
const SPOTLIGHT := preload("res://src/game/spotlight.gdshader")
const LIGHT := Color("fff5de")
const DARK := Color(0.06, 0.06, 0.13)
const SWIPE_TIME := 1.9
const TAP_TIME := 1.4
## How far the hand slides, in screen units. About one tile.
const SWIPE_LENGTH := 190.0
## Where the tip of the index finger is in the picture of the hand.
const FINGERTIP := Vector2(111, 11)
const HAND_SCALE := 0.85
const DARKNESS := 0.68
const MAX_SPOTS := 4
const OUTLINE := 8.0

var view: RoomView
## The button of each ability.
var buttons: Dictionary[HeroAction.Kind, Control] = {}
## 0 is hidden, 1 is fully shown. What points at a piece fades out while pieces move.
var shown := 0.0
## The same for the darkness and the words, which always make way for a move.
var darkened := 0.0
## Says what to do, next to the lit spot. Only while the screen is darkened.
var caption := Label.new()

var _cue := Tutorial.Cue.new()
var _time := 0.0
## Just above 0 after input the tutorial refused, to make the cue jump.
var _nudge := 0.0
var _shade := ColorRect.new()
var _material := ShaderMaterial.new()


func _ready() -> void:
	_material.shader = SPOTLIGHT
	_shade.material = _material
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.show_behind_parent = true
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_theme_font_size_override("font_size", 54)
	# No outline: on the darkened screen it only made the letters look soft.
	add_child(caption)


func show_cue(cue: Tutorial.Cue) -> void:
	if cue.point != _cue.point or cue.direction != _cue.direction or cue.tiles != _cue.tiles:
		_time = 0.0
		shown = 0.0
		darkened = 0.0
	_cue = cue
	caption.text = cue.text if cue.dim else ""
	# Next to a button it would sound as if that is the one to tap.
	if cue.confirm and cue.text != "" and cue.point != Tutorial.Point.BUTTON:
		caption.text += "\n\nTap to go on"
	queue_redraw()


func cue() -> Tutorial.Cue:
	return _cue


## Call when the player did something the current step does not allow.
func nudge() -> void:
	_nudge = 1.0


func _process(delta: float) -> void:
	_time += delta
	_nudge = maxf(0.0, _nudge - delta * 3.0)
	var still := view != null and not view.busy
	# Tiles and buttons stay where they are, so an arrow at one can stay too.
	var fixed := _cue.point in [Tutorial.Point.TILES, Tutorial.Point.BUTTON]
	var was_shown := shown > 0.0
	shown = _fade(shown, _cue.point != Tutorial.Point.NOTHING and (still or fixed), delta)
	darkened = _fade(darkened, _cue.dim and still, delta)
	_light_spots()
	# Once more after it is gone, to wipe it off the screen.
	if shown > 0.0 or was_shown:
		queue_redraw()


func _fade(from: float, visible_now: bool, delta: float) -> float:
	return move_toward(from, 1.0 if visible_now else 0.0, delta * (2.5 if visible_now else 8.0))


## The lit places of the current cue: each a line from xy to zw, and how far around it is lit.
func spots() -> Array[Array]:
	var found: Array[Array] = []
	if view == null:
		return found
	match _cue.point:
		Tutorial.Point.SWIPE:
			# One round light over the whole swipe.
			var middle := view.hero_screen_position() + Vector2(_cue.direction) * SWIPE_LENGTH / 2.0
			found.append([middle, middle, 215.0])
		Tutorial.Point.TAP_HERO:
			var at := view.hero_screen_position()
			found.append([at, at, 150.0])
		Tutorial.Point.TILES:
			for tile in _cue.tiles:
				var at := view.tile_screen_position(tile)
				found.append([at, at, 130.0])
		Tutorial.Point.AREA:
			if not _cue.tiles.is_empty():
				found.append([view.tile_screen_position(_cue.tiles[0]) + Vector2(0, -30),
					view.tile_screen_position(_cue.tiles[-1]), 170.0])
		Tutorial.Point.BUTTON:
			if buttons.has(_cue.button):
				var rect := buttons[_cue.button].get_global_rect()
				var half := rect.size.y / 2.0
				var middle := rect.get_center().y
				found.append([Vector2(rect.position.x + half, middle), Vector2(rect.end.x - half, middle), half + 40.0])
	return found.slice(0, MAX_SPOTS)


func _light_spots() -> void:
	var lit := spots()
	var dark := DARKNESS * darkened if not lit.is_empty() else 0.0
	_shade.visible = dark > 0.0
	caption.visible = dark > 0.0
	if dark <= 0.0:
		return
	var lines: Array[Vector4] = []
	var radii: Array[float] = []
	var middle := 0.0
	for spot in lit:
		lines.append(Vector4(spot[0].x, spot[0].y, spot[1].x, spot[1].y))
		radii.append(spot[2])
		middle += (spot[0].y + spot[1].y) / 2.0 / lit.size()
	while lines.size() < MAX_SPOTS:
		lines.append(Vector4.ZERO)
		radii.append(0.0)
	_material.set_shader_parameter("size", size)
	_material.set_shader_parameter("dark", dark)
	_material.set_shader_parameter("count", lit.size())
	_material.set_shader_parameter("lines", lines)
	_material.set_shader_parameter("radii", radii)
	# The words go on the roomier side of the light.
	var high := 420.0
	var top := middle - 300.0 - high if middle > size.y * 0.45 else middle + 240.0
	if _cue.low:
		top = size.y
	# On whole pixels, also in a window half the size, so the letters stay sharp.
	caption.position = Vector2(90.0, snappedf(clampf(top, 220.0, size.y - high - 120.0), 2.0))
	caption.size = Vector2(size.x - 180.0, high)
	caption.modulate.a = darkened


func _draw() -> void:
	if shown <= 0.0 or view == null:
		return
	match _cue.point:
		Tutorial.Point.SWIPE:
			_draw_swipe(view.hero_screen_position())
		Tutorial.Point.TAP_HERO:
			_draw_tap(view.hero_screen_position())
		Tutorial.Point.TILES:
			for tile in _cue.tiles:
				_draw_pointer(view.tile_screen_position(tile) + Vector2(0, -70))
		Tutorial.Point.ENEMIES:
			for id in _cue.enemies:
				_draw_tap(view.enemy_screen_position(id))
		Tutorial.Point.BUTTON:
			if buttons.has(_cue.button):
				_draw_button(buttons[_cue.button].get_global_rect())


## A hand comes down, drags one tile and lifts, leaving a trail that shows the way.
func _draw_swipe(from: Vector2) -> void:
	var way := Vector2(_cue.direction)
	var part := fmod(_time, SWIPE_TIME) / SWIPE_TIME
	var to := from + way * SWIPE_LENGTH * (1.0 + 0.2 * _nudge)
	var down := smoothstep(0.08, 0.2, part) - smoothstep(0.68, 0.8, part)
	var slide := smoothstep(0.22, 0.62, part)
	var alpha := minf(smoothstep(0.0, 0.1, part), 1.0 - smoothstep(0.78, 0.94, part)) * shown
	var finger := from.lerp(to, slide)
	_draw_arrow(from, to, 0.28 * shown)
	if slide > 0.0:
		_draw_round_line(from, finger, 40.0, Color(LIGHT, 0.6 * alpha))
	_draw_hand(finger, down, alpha)


## A hand presses, and a ring spreads out from under its finger.
func _draw_tap(at: Vector2) -> void:
	var part := fmod(_time, TAP_TIME) / TAP_TIME
	var down := smoothstep(0.1, 0.24, part) - smoothstep(0.34, 0.5, part)
	var ring := smoothstep(0.22, 0.8, part)
	if ring > 0.0 and ring < 1.0:
		var wide := (40.0 + 90.0 * ring) * (1.0 + 0.4 * _nudge)
		draw_arc(at, wide, 0, TAU, 48, Color(LIGHT, (1.0 - ring) * shown), 10.0, true)
	_draw_hand(at, down, shown)


## The hand with its fingertip at this point. Lifted off the screen it is larger and sits a
## little lower, and where it touches there is a ring.
func _draw_hand(at: Vector2, down: float, alpha: float) -> void:
	if down > 0.0:
		draw_arc(at + Vector2(0, 6), 44.0, 0, TAU, 48, Color(DARK, 0.6 * down * alpha), 16.0, true)
		draw_arc(at + Vector2(0, 6), 44.0, 0, TAU, 48, Color(LIGHT, down * alpha), 9.0, true)
	var grow := HAND_SCALE * (1.18 - 0.18 * down) * (1.0 + 0.25 * _nudge)
	draw_set_transform(at + Vector2(10, 26) * (1.0 - down), 0.0, Vector2(grow, grow))
	draw_texture(HAND, -FINGERTIP, Color(1, 1, 1, alpha))
	draw_set_transform(Vector2.ZERO)


## An arrow that bobs up and down, with its tip at this point.
func _draw_pointer(tip: Vector2) -> void:
	var at := tip + Vector2(0, -16.0 - 14.0 * sin(_time * 5.0))
	_draw_arrow(at + Vector2(0, -110), at, shown, true)


## The shaft and the head are one shape, and the outline runs around it, not under it. Otherwise
## the pieces show through each other while it fades.
func _draw_arrow(from: Vector2, to: Vector2, alpha: float, outlined := false) -> void:
	var way := (to - from).normalized()
	var side := way.orthogonal()
	var neck := to - way * 54.0
	var shape := PackedVector2Array([neck + side * 14.0, neck + side * 46.0, to, neck - side * 46.0, neck - side * 14.0])
	for i in 13:
		shape.append(from + (-side).rotated((-side).angle_to(-way) * 2.0 * i / 12.0) * 14.0)
	draw_colored_polygon(shape, Color(LIGHT, alpha))
	if outlined:
		var edge := Geometry2D.offset_polygon(shape, OUTLINE / 2.0, Geometry2D.JOIN_ROUND)[0]
		edge.append(edge[0])
		draw_polyline(edge, Color(DARK, alpha), OUTLINE, true)


## A line with round ends, as one shape, so a see-through one has no darker patches.
func _draw_round_line(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var half := width / 2.0
	var angle := (to - from).angle() if to != from else 0.0
	var outline := PackedVector2Array()
	for i in 13:
		outline.append(to + Vector2.from_angle(angle - PI / 2.0 + PI * i / 12.0) * half)
	for i in 13:
		outline.append(from + Vector2.from_angle(angle + PI / 2.0 + PI * i / 12.0) * half)
	draw_colored_polygon(outline, color)


## A frame that breathes around the button, and an arrow pointing down at it.
func _draw_button(rect: Rect2) -> void:
	var beat := 0.5 + 0.5 * sin(_time * 5.0)
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.set_border_width_all(9)
	frame.set_corner_radius_all(40)
	frame.border_color = Color(LIGHT, (0.55 + 0.45 * beat) * shown)
	draw_style_box(frame, rect.grow(10.0 + 10.0 * beat))
	_draw_pointer(Vector2(rect.get_center().x, rect.position.y - 14.0))
