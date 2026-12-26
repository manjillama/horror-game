extends SceneTree
var level
var live := -1
var mode := "hold"
var sent_at := -1
var last := -1
var lvl2_t := 0.0
const NAMES := ["PATROL", "INVESTIGATE", "SEARCH", "HUNT", "RETREAT"]
func _initialize():
	var args = OS.get_cmdline_user_args()
	if args.size() > 0: mode = args[0]
	level = load("res://level/locker_test.tscn").instantiate()
	root.add_child(level)
func _physics_process(delta) -> bool:
	var g = level.ghost
	var p = level.player
	if live < 0:
		if g and g.active and p.is_hidden: live = 0
		return false
	live += 1
	var lk = level._locker
	var lvl = g.locker_threat(lk)
	if live == 1:
		print("[closet] start: hidden=%s ghost=%s at (%.0f,%.0f), locker at %s" % [str(p.is_hidden), NAMES[g.state], g.global_position.x, g.global_position.z, str(lk.global_position)])
	if live == 90:   # let her wander in her own room for 1.5 s first
		sent_at = live
		level._send_ghost(mode == "saw")
		print("[closet] sent ghost (%s)" % mode)
	if sent_at > 0:
		var t = (live - sent_at) * delta
		if mode == "late":
			if lvl == 2:
				lvl2_t += delta
				if lvl2_t > 0.8: Input.action_press("hold_breath")
			else:
				lvl2_t = 0.0; Input.action_release("hold_breath")
		if mode == "hold":
			if lvl == 2: Input.action_press("hold_breath")
			else: Input.action_release("hold_breath")
		if lvl != last:
			print("[closet] t=%4.1fs cue level %d  ghost=%s  %.1f m from locker" % [t, lvl, NAMES[g.state], Vector2(g.global_position.x - lk.global_position.x, g.global_position.z - lk.global_position.z).length()])
			last = lvl
		if not g.active:
			print("[closet:%s] CAUGHT at t=%.1fs" % [mode, t]); quit()
		if t > 40.0:
			print("[closet:%s] survived 40 s; ghost=%s" % [mode, NAMES[g.state]]); quit()
	return false
