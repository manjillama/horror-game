extends SceneTree
var level
var frames := 0
var t0 := 0
var worst := 0.0
var last := 0
func _initialize():
	Engine.max_fps = 0
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	level = load("res://level/challenge_level.tscn").instantiate()
	root.add_child(level)
func _process(delta) -> bool:
	frames += 1
	var now := Time.get_ticks_usec()
	if frames > 300 and last > 0: worst = maxf(worst, (now - last) / 1000.0)
	last = now
	if frames == 300: t0 = now
	if frames == 600:
		var ms := (now - t0) / 300000.0
		print("FPS %s: avg %.1f ms (%.0f fps), worst %.1f ms, draw calls %d, tris %dk, cam %s" % [OS.get_cmdline_user_args()[0], ms, 1000.0 / ms, worst, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, str(level.player.global_position)])
		quit()
	return false
