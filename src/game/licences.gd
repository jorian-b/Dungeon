class_name Licences
extends ColorRect
## Who made what this game is built with, and under which licences. Godot, the libraries in it and the font may only
## be passed on together with these texts. The engine knows its own.

const FONT := "res://src/art/fonts/OFL.txt"
## The lines of these texts are broken off by hand, and just fit like this.
const TEXT_SIZE := 24
const GOLD := Color(1, 0.776, 0.24, 1)

## Keeps clear of the camera hole of a phone.
var screen := MarginContainer.new()
var close_button := Button.new()
var scroll := ScrollContainer.new()
var _texts := VBoxContainer.new()
## What still has to be added: [title, text]. All at once would take seconds on a phone.
var _waiting: Array[PackedStringArray] = []
var _filled := false


func _init() -> void:
	color = Color(0.1, 0.095, 0.18, 1)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_theme_constant_override("margin_left", 50)
	screen.add_theme_constant_override("margin_right", 50)
	add_child(screen)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 30)
	screen.add_child(rows)
	var heading := Label.new()
	heading.text = "Licences"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 84)
	rows.add_child(heading)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rows.add_child(scroll)
	_texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_texts.add_theme_constant_override("separation", 24)
	scroll.add_child(_texts)
	Buttons.plain(close_button, "Back", Vector2(560, 130))
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(hide)
	rows.add_child(close_button)


func open() -> void:
	# It is a lot of text that hardly anyone reads, so it is only made for whoever does.
	if not _filled:
		_filled = true
		_collect()
		set_process(true)
	scroll.scroll_vertical = 0
	show()


func _process(_delta: float) -> void:
	var from := Time.get_ticks_msec()
	while not _waiting.is_empty() and Time.get_ticks_msec() - from < 5:
		var next: PackedStringArray = _waiting.pop_front()
		_show_text(next[0], 40, GOLD)
		_show_text(next[1], TEXT_SIZE, Color.WHITE)
	set_process(not _waiting.is_empty())


func _collect() -> void:
	_add("Godot Engine", "This game uses Godot Engine, available under the following license:\n\n" + Engine.get_license_text())
	_add("Cinzel, the font", FileAccess.get_file_as_string(FONT))
	_add("Android parts", "Kotlin standard library, by JetBrains and contributors\nAndroidX, by The Android Open Source Project\nLicense: Apache-2.0")
	for component: Dictionary in Engine.get_copyright_info():
		# The engine itself is at the top.
		if component.name == "Godot Engine":
			continue
		var lines := PackedStringArray()
		for part: Dictionary in component.parts:
			for holder: String in part.copyright:
				lines.append("© " + holder)
			lines.append("License: " + part.license)
		_add(component.name, "\n".join(lines))
	var licences := Engine.get_license_info()
	for id: String in licences:
		_add("License: " + id, licences[id])


func _add(title: String, text: String) -> void:
	_waiting.append(PackedStringArray([title, text.strip_edges()]))


func _show_text(text: String, font_size: int, tint: Color) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	# The font of the game has only capitals, which makes for poor reading.
	if font_size == TEXT_SIZE:
		label.add_theme_font_override("font", ThemeDB.fallback_font)
	_texts.add_child(label)
