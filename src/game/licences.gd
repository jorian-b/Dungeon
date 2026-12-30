class_name Licences
extends ColorRect
## Who made what this game is built with: a button for each, which opens the whole text of its licence.
## All of it may only be passed on together with those texts. The engine knows its own.

const GODOT := "Godot"
const ENGINE := "Godot Engine"
const CINZEL := "Cinzel, the font"
const ALEGREYA := "Alegreya, the font"
## The licence that came with each font.
const FONTS: Dictionary[String, String] = {
	CINZEL: "res://src/art/fonts/OFL.txt", ALEGREYA: "res://src/art/fonts/OFL-Alegreya.txt",
}
const ANDROID := "Kotlin and AndroidX"
const GOLD := Color(1, 0.776, 0.24, 1)

## Keeps clear of the camera hole of a phone.
var screen := MarginContainer.new()
var close_button := Button.new()
## The button of each part of the game.
var buttons: Dictionary[String, Button] = {}
var short := VBoxContainer.new()
var _heading := Label.new()
var scroll := DragScroll.new()
var _texts := VBoxContainer.new()
## What still has to be added: [title, text]. All at once would take seconds on a phone.
var _waiting: Array[PackedStringArray] = []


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
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading.add_theme_font_size_override("font_size", 72)
	rows.add_child(_heading)
	short.size_flags_vertical = Control.SIZE_EXPAND_FILL
	short.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_child(short)
	short.add_theme_constant_override("separation", 30)
	for part: String in [GODOT, CINZEL, ALEGREYA, ANDROID]:
		var button := Button.new()
		Buttons.plain(button, part, Vector2(760, 130))
		button.theme_type_variation = &"QuietButton"
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(read.bind(part))
		short.add_child(button)
		buttons[part] = button
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(scroll)
	_texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_texts.add_theme_constant_override("separation", 24)
	scroll.add_child(_texts)
	Buttons.plain(close_button, "Back", Vector2(560, 130))
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(func() -> void:
		if scroll.visible:
			open()
		else:
			hide())
	rows.add_child(close_button)


func open() -> void:
	_heading.text = "Made with"
	short.show()
	scroll.hide()
	show()


## Opens the whole text that belongs to this part of the game.
func read(part: String) -> void:
	_heading.text = part
	short.hide()
	scroll.show()
	scroll.to_top()
	for old in _texts.get_children():
		_texts.remove_child(old)
		old.queue_free()
	_waiting.clear()
	match part:
		GODOT:
			_add(ENGINE, _flowing(Engine.get_license_text()))
			_collect_libraries()
		CINZEL, ALEGREYA:
			_add("", _flowing(FileAccess.get_file_as_string(FONTS[part])))
		ANDROID:
			_add("", "Kotlin, by JetBrains and contributors\nAndroidX, by The Android Open Source Project")
			_add("Apache License 2.0", _flowing(Engine.get_license_info()["Apache-2.0"]))
	set_process(true)


func _process(_delta: float) -> void:
	var from := Time.get_ticks_msec()
	while not _waiting.is_empty() and Time.get_ticks_msec() - from < 5:
		var next: PackedStringArray = _waiting.pop_front()
		if next[0] != "":
			_add_label(_texts, next[0], 40, GOLD)
		_add_label(_texts, next[1], 28, Color.WHITE)
	set_process(not _waiting.is_empty())


func _collect_libraries() -> void:
	for component: Dictionary in Engine.get_copyright_info():
		# The engine itself is at the top.
		if component.name == ENGINE:
			continue
		var lines := PackedStringArray()
		for part: Dictionary in component.parts:
			for holder: String in part.copyright:
				lines.append("© " + holder)
			lines.append("License: " + part.license)
		_add(component.name, "\n".join(lines))
	var licences := Engine.get_license_info()
	for id: String in licences:
		_add("License: " + id, _flowing(licences[id]))


func _add(title: String, text: String) -> void:
	_waiting.append(PackedStringArray([title, text.strip_edges()]))


## These texts come with every line broken off by hand. Puts the lines of a paragraph together again, but not those
## of a list or of names.
static func _flowing(text: String) -> String:
	var starts_anew := RegEx.create_from_string("^(\\d+[.)]|\\(?[a-zA-Z0-9]{1,3}\\)|[-*=\"]|Copyright (\\(c\\)|\\d)|©|http)")
	var flowing := ""
	var last := ""
	for raw in text.replace("\r", "").split("\n"):
		var line := raw.strip_edges()
		# A line drawn with dashes.
		if line.length() > 3 and line.replace("-", "") == "":
			continue
		if line == "":
			flowing = flowing.strip_edges(false) + "\n\n"
		elif last.length() < 45 or starts_anew.search(line) != null:
			flowing += ("\n" if last != "" else "") + line
		else:
			flowing += " " + line
		last = line
	return flowing.strip_edges()


static func _add_label(to: Container, text: String, font_size: int, tint: Color) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.theme_type_variation = &"Prose"
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	# The font of the game has only capitals, which makes for poor reading.
	if tint != GOLD:
		label.add_theme_font_override("font", ThemeDB.fallback_font)
	to.add_child(label)
