extends SceneTree
var level
var t := 0.0
var hist := []
var started := false
var reported := {}
func _initialize():
	Engine.time_scale = 8.0
	level = load("res://level/challenge_level.tscn").instantiate()
	level.require_capture = false
	root.add_child(level)
func _physics_process(delta) -> bool:
	var g = level.ghost; var p = level.player
	if not started:
		if g and g.active:
			started = true
		return false
	t += delta
	if int(t * 10) % 80 == 0 and randf() < 0.2:
		var q := Vector3(randf_range(-28, 28), 0, randf_range(-34, 12))
		g.hear(q, 40.0)
	p.global_position = Vector3(0, 0.05, 19); p._crouching = true
	if g.lingering or g.velocity.length() < 0.05 and g._nav.is_navigation_finished() or g._pause > 0.0:
		hist.clear()
	hist.append([t, g.global_position])
	while hist.size() > 0 and hist[0][0] < t - 4.0: hist.pop_front()
	if hist.size() > 10 and t > 4.0 and not g.lingering and g.state != 3:
		var moved: float = hist[0][1].distance_to(g.global_position)
		if moved < 0.4 and g._has_target:
			var key := "%d,%d" % [round(g.global_position.x), round(g.global_position.z)]
			if not reported.has(key):
				reported[key] = true
				print("PATH ", g._nav.get_current_navigation_path(), " vel ", g.velocity, " slide ", g.get_slide_collision_count())
				for i in g.get_slide_collision_count(): print("COL ", g.get_slide_collision(i).get_collider(), " ", g.get_slide_collision(i).get_position(), " ", g.get_slide_collision(i).get_normal())
				print("STUCK t=%.0f pos=%s state=%d target=%s navfin=%s next=%s" % [t, str(g.global_position), g.state, str(g._nav.target_position), str(g._nav.is_navigation_finished()), str(g._nav.get_next_path_position())])
	if t > 300.0:
		print("DONE stuck spots: ", reported.size())
		quit()
	return false
