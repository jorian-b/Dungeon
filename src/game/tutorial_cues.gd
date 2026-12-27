class_name TutorialCues
extends Control
## Shows what the tutorial asks for: a hand that swipes or taps in the room, or on a button.
## It only shows, and never takes input.

const SWIPE_TIME := 2.1
const TAP_TIME := 1.6
## The hand at a button is drawn in a picture of its own, this large and showing this many tiles.
const PICTURE := 640
const PICTURE_TILES := 3.4
## Where the finger touches a button, from its top left: low, to leave the icon in sight.
const ON_BUTTON := Vector2(0.66, 0.72)
## Where the finger touches an enemy, from its feet.
const ON_ENEMY := Vector3(0.1, 0.42, 0.34)
## How high the finger swipes when low walls are in its way.
const WALL_HEIGHT := 0.56

var view: RoomView
## The button of each ability.
var buttons: Dictionary[HeroAction.Kind, AbilityButton] = {}
## 0 is hidden, 1 is fully shown. A hand in the room makes way while pieces move.
var shown := 0.0

var _cue := Tutorial.Cue.new()
var _time := 0.0
## Just above 0 after input the tutorial refused, to make the hand jump.
var _nudge := 0.0
## Where the hand taps now.
var _tap_at := Vector2.ZERO
## In the room: one, or one for each enemy that is pointed at.
var _hands: Array[TutorialHand] = []
var _button_hand := TutorialHand.new()
var _stage := SubViewport.new()
var _picture := TextureRect.new()


func _ready() -> void:
	_stage.size = Vector2i.ONE * PICTURE
	_stage.transparent_bg = true
	_stage.own_world_3d = true
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_stage.add_child(_button_hand)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = PICTURE_TILES
	camera.position = DungeonArt.TO_CAMERA * 6.0
	camera.basis = Basis.looking_at(-DungeonArt.TO_CAMERA)
	_stage.add_child(camera)
	add_child(_stage)
	_picture.texture = _stage.get_texture()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.material = CanvasItemMaterial.new()
	_picture.material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_picture.hide()
	add_child(_picture)


func show_cue(cue: Tutorial.Cue) -> void:
	if cue.point != _cue.point or cue.from != _cue.from or cue.enemies != _cue.enemies:
		_time = 0.0
		shown = 0.0
	_cue = cue


func cue() -> Tutorial.Cue:
	return _cue


## The hands that are on screen in the room.
func hands() -> Array[TutorialHand]:
	return _hands.filter(func(hand: TutorialHand) -> bool: return hand.visible)


## Whether the hand is on screen at a button.
func is_at_button() -> bool:
	return _picture.visible


## Call when the player did something the current step does not allow.
func nudge() -> void:
	_nudge = 1.0


func _process(delta: float) -> void:
	_time += delta
	_nudge = maxf(0.0, _nudge - delta * 3.0)
	# To tap somewhere else the hand goes away first and comes back there.
	if shown == 0.0:
		_tap_at = _cue.from
	var elsewhere := _cue.point == Tutorial.Point.TAP and _tap_at != _cue.from
	# A button stays where it is, so a hand at one can stay too.
	var wanted := _cue.point == Tutorial.Point.BUTTON or (_cue.point != Tutorial.Point.NOTHING and view != null and not view.busy and not elsewhere)
	shown = move_toward(shown, 1.0 if wanted else 0.0, delta * (2.5 if wanted else 8.0))
	var grow := 1.0 + 0.2 * _nudge
	_picture.visible = shown > 0.0 and _cue.point == Tutorial.Point.BUTTON and buttons.has(_cue.button)
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _picture.visible else SubViewport.UPDATE_DISABLED
	if _picture.visible:
		var rect := buttons[_cue.button].get_global_rect()
		_picture.position = rect.position + rect.size * ON_BUTTON - Vector2.ONE * PICTURE / 2.0
		_button_hand.tap(Vector3.ZERO, _part(TAP_TIME), 0.3, shown, grow)
	var used := 0
	if shown > 0.0 and view != null:
		match _cue.point:
			Tutorial.Point.SWIPE:
				var up := Vector3(0, WALL_HEIGHT if _cue.over_walls else 0.0, 0)
				_hand(0).swipe(view.to_world(_cue.from) + up, view.to_world(_cue.to) + up, _part(SWIPE_TIME), shown, grow)
				used = 1
			Tutorial.Point.TAP:
				_hand(0).tap(view.to_world(_tap_at) + Vector3(0, WALL_HEIGHT if _cue.over_walls else 0.0, 0), _part(TAP_TIME), 0.3, shown, grow)
				used = 1
			Tutorial.Point.ENEMIES:
				for id in _cue.enemies:
					_hand(used).tap(view.enemy_position(id) + ON_ENEMY, _part(TAP_TIME), 0.3, shown, grow)
					used += 1
	for i in _hands.size():
		_hands[i].visible = i < used


func _part(time: float) -> float:
	return fmod(_time, time) / time


func _hand(number: int) -> TutorialHand:
	while _hands.size() <= number:
		_hands.append(TutorialHand.new())
		view.add_child(_hands.back())
	return _hands[number]
