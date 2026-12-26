extends SceneTree
var level
var t := 0.0
var started := false
var step := 0
func _initialize():
	level = load("res://level/challenge_level.tscn").instantiate()
	root.add_child(level)
func _physics_process(delta) -> bool:
	var g = level.ghost; var p = level.player
	if not started:
		if g and g.active:
			started = true
			level.require_capture = false
			level.director.set_process(false)
			g.set_physics_process(false)      # freeze her: this tests the rules, not the AI
			print("relics: ", level._relics.size(), " mouse captured: ", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
		return false
	if step < 4:
		var r = level._relics[0]
		# stand 1.2 m from it and look at it
		p.global_position = Vector3(r.global_position.x + 1.0, 0.05, r.global_position.z)
		p.rotation.y = PI / 2
		p.head.rotation = Vector3.ZERO
		p.head.global_position.y = r.global_position.y
		var aimed = level._aimed_relic()
		if aimed != null:
			level._pick_up(aimed)
			print("picked up relic ", step + 1, " of 4 (found=", level._found, ")")
			step += 1
		elif t > 0.2:
			print("could not aim at relic at ", r.global_position); quit()
		t += delta
		return false
	# rite
	if step == 4:
		print("ring visible: ", level._ring.visible)
		p.global_position = Vector3(1.5, 0.05, 0)
		Input.action_press("interact")
		step = 5; t = 0.0
		return false
	var prompt = level._prompt_label.text
	t += delta
	if t > 8.0 and not level.won:
		print("rite did not finish; rite=", level._rite, " prompt=", prompt, " captured=", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED); quit()
	if level.won:
		print("WON at rite time ~%.1f s; ghost active=%s" % [t, str(g.active)])
		quit()
	return false
