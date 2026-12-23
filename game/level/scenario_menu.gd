extends Control
## Pick an isolated scenario to test. F9 brings you back here from any scenario.

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.06)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(640, 0)
	box.position = Vector2(-320, -160)
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	var title := Label.new()
	title.text = "%s  -  test scenarios" % Names.GAME_TITLE
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	var hint := Label.new()
	hint.text = "Click one, or press its number.   F9 returns here from any scenario."
	box.add_child(hint)

	var i := 1
	for s in Scenarios.LIST:
		var b := Button.new()
		b.text = "%d   %s\n      %s" % [i, s["name"], s["desc"]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 64)
		var path: String = s["path"]
		b.pressed.connect(func(): get_tree().change_scene_to_file(path))
		box.add_child(b)
		i += 1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var idx: int = event.keycode - KEY_1
		if idx >= 0 and idx < Scenarios.LIST.size():
			get_tree().change_scene_to_file(Scenarios.LIST[idx]["path"])
