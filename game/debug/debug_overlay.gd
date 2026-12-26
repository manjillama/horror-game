class_name DebugOverlay
extends CanvasLayer
## F3 toggles. Shows AI/director state, a floor ring for the player's noise
## radius, and live sliders (press Esc to free the mouse, click to recapture).

var player: Player
var ghost: Ghost
var director: Director
var env: Environment
var hud: PeekHud
var fog_value := 0.07
var fog_set: Callable

var _label: Label
var _box: VBoxContainer
var _panel: PanelContainer
var _message: Label
var _ring: MeshInstance3D
var _shown := true
var _helpers := true     # H: the red vision cone and yellow noise ring (off = rely on eyes and ears)


func _ready() -> void:
	layer = 10
	_label = Label.new()
	_label.position = Vector2(12, 10)
	_label.add_theme_color_override("font_color", Color(0.85, 0.95, 0.85))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)

	_panel = PanelContainer.new()
	_panel.position = Vector2(12, 150)
	add_child(_panel)
	var box := VBoxContainer.new()
	_box = box
	_panel.add_child(box)
	_add_slider(box, "Courtyard fog density", 0.0, 0.25, fog_value, func(v): fog_set.call(v))
	_add_slider(box, "Player speed x", 0.3, 2.5, 1.0, func(v): player.speed_mult = v)
	_add_slider(box, "Player noise x", 0.0, 3.0, 1.0, func(v): player.noise_mult = v)
	_add_slider(box, "Ghost speed x", 0.3, 2.5, 1.0, func(v): ghost.speed_mult = v)
	var btn := Button.new()
	btn.text = "Force ghost pressure now"
	btn.pressed.connect(func(): director.force_pressure())
	box.add_child(btn)
	var back := Button.new()
	back.text = "Back to scenario menu (F9)"
	back.pressed.connect(func(): get_tree().change_scene_to_file(Scenarios.MENU))
	box.add_child(back)
	var dl := Label.new()
	dl.text = "Difficulty"
	box.add_child(dl)
	var diff := OptionButton.new()
	for name in Difficulty.PRESETS.keys():
		diff.add_item(name)
		if name == Difficulty.current:
			diff.select(diff.item_count - 1)
	diff.item_selected.connect(func(i: int): Difficulty.set_level(diff.get_item_text(i)))
	box.add_child(diff)
	var cb := CheckBox.new()
	cb.text = "Ghost beacon (see her through walls)"
	cb.toggled.connect(func(on: bool): ghost.debug_beacon.visible = on)
	box.add_child(cb)
	var hint := Label.new()
	hint.text = "WASD move   Shift sprint   F flashlight   C crouch\nQ/E lean   Space peek up   Click hide/leave locker (Space = hold breath)   Esc free mouse\nF3 hide this   H red/yellow guides on/off   F4 training cues   F10 next monitor   F11 fullscreen"
	box.add_child(hint)

	_message = Label.new()
	_message.visible = false
	_message.add_theme_font_size_override("font_size", 48)
	_message.add_theme_color_override("font_color", Color(0.8, 0.1, 0.1))
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(_message)

	# Floor ring showing how far the player can currently be heard.
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.97
	torus.outer_radius = 1.0
	torus.rings = 64
	torus.ring_segments = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.7, 0.2, 0.9)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	torus.material = mat
	_ring.mesh = torus
	_ring.position.y = 0.05
	player.add_child(_ring)


func _add_slider(parent: Control, text: String, lo: float, hi: float, val: float, cb: Callable) -> void:
	var l := Label.new()
	l.text = text
	parent.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = val
	s.custom_minimum_size.x = 220
	s.value_changed.connect(cb)
	parent.add_child(s)


func add_button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	_box.add_child(b)


func show_message(text: String) -> void:
	_message.text = text
	_message.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4 and hud != null:
		hud.show_cues = not hud.show_cues  # training cues (colored hiding messages)
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		_helpers = not _helpers
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_shown = not _shown
		_label.visible = _shown
		_panel.visible = _shown


func _process(_delta: float) -> void:
	var r := player.current_noise_radius()
	_ring.visible = _shown and _helpers and r > 0.1
	_ring.scale = Vector3(maxf(r, 0.01), 1.0, maxf(r, 0.01))

	ghost.vision_fan.visible = _shown and _helpers and ghost.state != Ghost.State.HUNT
	var dist := ghost.global_position.distance_to(player.global_position)
	_label.text = "PLAYER  %s   heard within %.1f m\nGHOST   %s   alert %d%%   sees you: %s   beam on her: %s   senses you: %d%%   dist %.1f m   sight %.0f m\nPEEK  grace %.2f / %.2f s   peeking: %s   she is watching: %s   hidden: %s\nDIRECTOR  %s   menace %d / 100   phase time %ds\nFPS %d" % [
		Player.Stance.keys()[player.stance] + (" (crouched)" if player.is_crouching() else ""), r,
		Ghost.State.keys()[ghost.state] + (" (lingering)" if ghost.lingering else ""), int(ghost.alert * 100.0), str(ghost.sees_player), str(ghost.lit_by_beam), int(ghost.suspicion * 100.0), dist, ghost.current_sight_range(),
		player.peek_grace_left(), player.peek_grace_max(), str(player.is_peeking()), str(player.peek_watched), str(player.peek_protected()),
		Director.Phase.keys()[director.phase], int(director.menace), int(director.phase_time),
		Engine.get_frames_per_second(),
	]
