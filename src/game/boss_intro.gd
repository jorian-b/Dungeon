class_name BossIntro
extends Control
## The frame around the moment a boss is shown: a dark bar above and below, and its name.

const BAR := 290.0
const IN := 0.3
const OUT := 0.25

var title := Label.new()
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _tween: Tween


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	for bar: ColorRect in [_top, _bottom]:
		bar.color = Color(0.05, 0.045, 0.09, 1)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if bar == _top else Control.PRESET_BOTTOM_WIDE)
		add_child(bar)
	title.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	title.offset_top = -BAR - 190.0
	title.offset_bottom = -BAR - 40.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 104)
	title.add_theme_color_override("font_color", Color("ffe9b0"))
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.045, 0.09, 1))
	title.add_theme_constant_override("outline_size", 22)
	add_child(title)
	_rest()


func is_playing() -> bool:
	return visible


## The bars close in and the name appears. They stay until `stop`.
func play(boss: String) -> void:
	_rest()
	title.text = boss
	show()
	_tween = create_tween().set_parallel()
	_slide(BAR, IN)
	_tween.tween_property(title, "modulate:a", 1.0, IN).set_delay(IN)


## The bars open again.
func stop() -> void:
	if not visible:
		return
	_tween.kill()
	_tween = create_tween().set_parallel()
	_slide(0.0, OUT)
	_tween.tween_property(title, "modulate:a", 0.0, OUT)
	_tween.chain().tween_callback(hide)


func _slide(high: float, time: float) -> void:
	_tween.tween_property(_top, "offset_bottom", high, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_bottom, "offset_top", -high, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _rest() -> void:
	if _tween != null:
		_tween.kill()
	_top.offset_bottom = 0.0
	_bottom.offset_top = 0.0
	title.modulate.a = 0.0
	hide()
