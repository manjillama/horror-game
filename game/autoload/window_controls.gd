extends Node
## F11: toggle fullscreen.  F10: next monitor.  F9: back to the scenario menu.

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_F11:
			_toggle_fullscreen()
		KEY_F10:
			_next_monitor()
		KEY_F9:
			get_tree().change_scene_to_file(Scenarios.MENU)


func _is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


func _toggle_fullscreen() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED if _is_fullscreen() else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _next_monitor() -> void:
	var count := DisplayServer.get_screen_count()
	if count < 2:
		return
	var was_fullscreen := _is_fullscreen()
	if was_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		await get_tree().process_frame
	var next := (DisplayServer.window_get_current_screen() + 1) % count
	DisplayServer.window_set_current_screen(next)
	if was_fullscreen:
		await get_tree().process_frame
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
