class_name Buttons
extends RefCounted
## What the buttons of every screen have in common.

const CHOSEN := preload("res://scenes/chosen_button.tres")


static func plain(button: Button, text: String, least: Vector2) -> void:
	button.text = text
	button.custom_minimum_size = least
	button.focus_mode = Control.FOCUS_NONE


## A picture in the middle of a button, so many pixels wide.
static func picture(button: Button, icon: Texture2D, wide: int) -> void:
	# The builder asks again with every change to the room, mostly for the picture that is there already.
	if button.icon == icon:
		return
	button.icon = icon
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", wide)


## One of a group, of which one is chosen.
static func choosable(button: Button, group: ButtonGroup) -> void:
	button.toggle_mode = true
	button.button_group = group
	button.add_theme_stylebox_override("pressed", CHOSEN)
	button.add_theme_stylebox_override("hover_pressed", CHOSEN)


## Only a place to tap, over something that is drawn there.
static func unseen() -> Button:
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	for look: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	return button
