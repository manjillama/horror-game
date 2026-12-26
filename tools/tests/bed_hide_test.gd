extends SceneTree
var level
var started := false
var step := 0
var t := 0.0
var mode := "plain"
var last := -1
var bed
var seen_log := 0
const NAMES := ["PATROL", "INVESTIGATE", "SEARCH", "HUNT", "RETREAT"]
func _initialize():
	var a = OS.get_cmdline_user_args()
	if a.size() > 0: mode = a[0]
	level = load("res://level/challenge_level.tscn").instantiate()
	root.add_child(level)
func _physics_process(delta) -> bool:
	var g = level.ghost; var p = level.player
	if not started:
		if g and g.active:
			started = true
			level.require_capture = false
			level.director.set_process(false)
		return false
	t += delta
	if step == 0:
		p.global_position = Vector3(-21.9, 0.05, -7.0)
		p.rotation.y = PI / 2
		p.head.rotation = Vector3(deg_to_rad(-35), 0, 0)
		if t > 0.3:
			var l = p._aimed_locker()
			if l: p._interact()
			print("hidden ", p.is_hidden, " locker ", l.global_position if l else "none")
			bed = l
			step = 1; t = 0.0
	elif step == 1 and t > 1.0:
		var l = bed
		g.global_position = Vector3(0, 0, -27)
		if mode == "plain": g.debug_check_locker(l, false)
		elif mode == "saw": g.debug_check_locker(l, true)
		elif mode == "wander": g._investigate(l.global_position + Vector3(2.5, 0, 0))
		print("[bed:%s] ghost sent; front_point=%s" % [mode, l.front_point()])
		var map = g._nav.get_navigation_map()
		for sp in [Vector3(0,0,-27), Vector3(-22.7,0,-3), Vector3(-14,0,-7), Vector3(-18,0,-10), Vector3(-10,0,-20)]:
			var path = NavigationServer3D.map_get_path(map, sp, l.front_point(), true)
			print("path from ", sp, " pts=", path.size(), " end=", path[path.size()-1] if path.size() else "none")
		var nm = NavigationServer3D.map_get_closest_point(g._nav.get_navigation_map(), l.front_point())
		print("front snapped to ", nm, " ghost pos ", g.global_position)
		step = 2; t = 0.0
	elif step == 2:
		var l = bed
		var lvl = g.locker_threat(l)
		if mode != "nohold":
			if lvl == 2: Input.action_press("hold_breath")
			else: Input.action_release("hold_breath")
		if g.sees_player and seen_log < 5:
			seen_log += 1
			print("[bed] t=%.1f ghost SEES player from %s state=%s eye=%s" % [t, g.global_position, NAMES[g.state], p.eye_position()])
		if int(t * 10) % 20 == 0 and int(t*10) != seen_log: 
			seen_log = int(t*10)
			print("   t=%.1f ghost pos %s fin=%s tgt=%s" % [t, g.global_position, g._nav.is_navigation_finished(), g._nav.target_position])
		if g.state != last:
			last = g.state
			print("[bed] t=%.1f state=%s dist=%.1f cue=%d" % [t, NAMES[g.state], g.global_position.distance_to(l.global_position), lvl])
		if not g.active:
			print("[bed:%s] CAUGHT t=%.1f" % [mode, t]); quit()
		if t > 40: print("[bed:%s] survived" % mode); quit()
	return false
