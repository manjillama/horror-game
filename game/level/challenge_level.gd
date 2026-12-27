extends "res://level/palace_level.gd"
## CHALLENGE MODE (working design): find every hidden relic without being caught, then perform the
## rite at the courtyard well to set her free. Uses the palace layout, which is still a placeholder.
##
## Rules:  click a relic to pick it up (a small noise).  When all are found the well lights up:
##         HOLD click there for RITE_TIME seconds.  The rite is loud and she hears it.
##         Being caught restarts the run.  Nothing is saved; the clock is the score.

const RELIC_SPOTS: Array[Vector3] = [
	Vector3(22.5, 1.35, -7.0),     # E1: on the altar
	Vector3(-25.6, 0.3, -19.6),    # W2: behind the library shelves
	Vector3(25.6, 0.3, -23.6),     # E2: in the storeroom corner
	Vector3(0.0, 0.55, -32.6),     # hall: on the dais
]
const PICKUP_RANGE := 2.3


func _init() -> void:
	super()
	free_roam = false          # the challenge has her back (and only the ground floor is open)

const PICKUP_NOISE := 6.0
const RITE_TIME := 6.0
const RITE_NOISE := 10.0
const WELL := Vector3(0, 0, 0)

var _relics: Array[Node3D] = []
var _found := 0
var _time := 0.0
var _rite := 0.0
var _rite_noise_t := 0.0
var _ring: MeshInstance3D
var _ring_light: OmniLight3D
var won := false
var require_capture := true     # interactions only work while the mouse is captured (tests turn this off)
var _hud_label: Label
var _prompt_label: Label
var _banner: Label


func _after_spawn() -> void:
	director.tune_aggressive()
	# Review helper: `-- at=x,z,yaw_deg` starts you there with the ghost frozen (for screenshots).
	for a in OS.get_cmdline_user_args():
		if a.begins_with("at="):
			var v := a.substr(3).split(",")
			await get_tree().physics_frame
			player.global_position = Vector3(float(v[0]), 0.05, float(v[1]))
			player.rotation.y = deg_to_rad(float(v[2]))
			if v.size() > 3:
				player.head.rotation.x = deg_to_rad(float(v[3]))
			ghost.set_physics_process(false)
			director.set_process(false)
			overlay.visible = false
			player.flashlight.visible = true
		elif a.begins_with("ghost="):    # `-- ghost=x,z,anim`: park her there, facing the start of your view
			var g := a.substr(6).split(",")
			await get_tree().physics_frame
			ghost.global_position = Vector3(float(g[0]), 0.05, float(g[1]))
			ghost.rotation.y = atan2(-(player.global_position.x - ghost.global_position.x), -(player.global_position.z - ghost.global_position.z))
			ghost.call("_play", g[2])
		elif a.begins_with("hide="):      # `-- hide=x,z`: crawl into the nearest hiding spot to that point
			var hv := a.substr(5).split(",")
			await get_tree().physics_frame
			var best: Locker = null
			for l in get_tree().get_nodes_in_group("locker"):
				if best == null or l.global_position.distance_to(Vector3(float(hv[0]), 0, float(hv[1]))) < best.global_position.distance_to(Vector3(float(hv[0]), 0, float(hv[1]))):
					best = l
			player.call("_enter_locker", best)
		elif a == "bright":               # dev check: lift the ambient light so a dark view can be inspected
			env.ambient_light_energy = 1.2
		elif a.begins_with("catch="):     # `-- catch=0.5`: she catches you after that many seconds (dev check)
			await get_tree().create_timer(float(a.substr(6))).timeout
			ghost.call("_catch")
	for p in RELIC_SPOTS:
		_make_relic(p)
	_make_ring()
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	_hud_label = _label(layer, Vector2(12, 8), 18)
	_prompt_label = _label(layer, Vector2(0, 0), 22)
	_banner = _label(layer, Vector2(0, 0), 40)
	_banner.visible = false


func _label(parent: Node, pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l


func _make_relic(pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.3, 0.14)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.8, 0.5)
	mat.emission_enabled = true
	mat.emission = Color(0.9, 0.7, 0.3)
	mat.emission_energy_multiplier = 1.4
	bm.material = mat
	m.mesh = bm
	m.rotation = Vector3(0.3, 0.6, 0.2)
	n.add_child(m)
	var l := OmniLight3D.new()                # a faint glint: you must look around to find it
	l.light_color = Color(1.0, 0.8, 0.4)
	l.light_energy = 0.5
	l.omni_range = 2.5
	n.add_child(l)
	add_child(n)
	_relics.append(n)


func _make_ring() -> void:
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.2
	tm.outer_radius = 1.45
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.6, 0.8, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.75, 1.0)
	mat.emission_energy_multiplier = 1.6
	tm.material = mat
	_ring.mesh = tm
	_ring.position = Vector3(0, 0.06, 0)
	_ring.visible = false
	add_child(_ring)
	_ring_light = OmniLight3D.new()
	_ring_light.position = Vector3(0, 0.8, 0)
	_ring_light.light_color = Color(0.6, 0.8, 1.0)
	_ring_light.light_energy = 0.0
	_ring_light.omni_range = 6.0
	add_child(_ring_light)


func _process(delta: float) -> void:
	super(delta)
	if player == null or won or _hud_label == null:
		return
	if ghost != null and ghost.active:
		_time += delta
	var vp := get_viewport().get_visible_rect().size
	_hud_label.text = "RELICS %d / %d      %s" % [_found, _relics.size() + _found, _fmt(_time)]
	_prompt_label.size = Vector2(vp.x, 30)
	_prompt_label.position = Vector2(0, vp.y * 0.62)
	_banner.size = Vector2(vp.x, 60)
	_banner.position = Vector2(0, vp.y * 0.3)
	_prompt_label.text = _update_interaction(delta)


func _fmt(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


## Returns the prompt to show, and handles pickups and the rite.
func _update_interaction(delta: float) -> String:
	if player.is_hidden or (require_capture and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED) or not ghost.active:
		_rite = 0.0
		return ""
	var click := Input.is_action_pressed("interact")
	if not _relics.is_empty():
		var r := _aimed_relic()
		if r != null:
			if Input.is_action_just_pressed("interact"):
				_pick_up(r)
				return ""
			return "Click: take the relic"
		return ""
	# All found: the rite at the well.
	var flat := Vector2(player.global_position.x - WELL.x, player.global_position.z - WELL.z)
	if flat.length() > 3.2:
		_rite = 0.0
		return "All relics found. Go to the well in the courtyard."
	if not click:
		_rite = maxf(0.0, _rite - delta * 2.0)
		return "Hold click: perform the rite"
	_rite += delta
	_rite_noise_t -= delta
	if _rite_noise_t <= 0.0:
		_rite_noise_t = 1.0
		player.noise_emitted.emit(player.global_position, RITE_NOISE)   # she can hear it
	_ring_light.light_energy = 0.6 + 2.0 * (_rite / RITE_TIME)
	if _rite >= RITE_TIME:
		_free_her()
		return ""
	return "Performing the rite... %d%%  (she can hear this)" % int(100.0 * _rite / RITE_TIME)


func _aimed_relic() -> Node3D:
	var fwd := -player.camera.global_transform.basis.z
	for r in _relics:
		var d := r.global_position - player.camera.global_position
		if d.length() < PICKUP_RANGE and d.normalized().dot(fwd) > 0.75:
			return r
	return null


func _pick_up(r: Node3D) -> void:
	_relics.erase(r)
	r.queue_free()
	_found += 1
	player.noise_emitted.emit(player.global_position, PICKUP_NOISE)
	director.on_loot()
	if _relics.is_empty():
		_ring.visible = true
		_ring_light.light_energy = 0.6


## The rite is done: she is released. (What that means in the story is still open.)
func _free_her() -> void:
	won = true
	ghost.active = false
	ghost.velocity = Vector3.ZERO
	_ring_light.light_energy = 6.0
	_prompt_label.text = ""
	_banner.text = "SHE IS AT REST\n%s" % _fmt(_time)
	_banner.visible = true
	var tw := create_tween()
	tw.tween_property(ghost, "scale", Vector3.ZERO, 3.0)
	await get_tree().create_timer(6.0).timeout
	get_tree().change_scene_to_file(Scenarios.MENU)
