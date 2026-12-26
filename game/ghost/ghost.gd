class_name Ghost
extends CharacterBody3D
## The stalker. Never cheats with the player's exact position: she only knows
## what she has seen or heard. The Director nudges her, but she moves herself.
##
## PATROL -> (hears/sees) -> INVESTIGATE -> SEARCH -> RETREAT -> PATROL
##                 \-- (sees player long enough) --> HUNT -> (loses player) -> INVESTIGATE
##
## After a hunt or search she RETREATs on foot to the far side of the palace
## (she never vanishes in front of the player).

signal state_changed(new_state: int)
signal caught_player

enum State { PATROL, INVESTIGATE, SEARCH, HUNT, RETREAT }

const SPEEDS := {
	State.PATROL: 1.5, State.INVESTIGATE: 2.3, State.SEARCH: 1.7,
	State.HUNT: 6.5, State.RETREAT: 2.2,  # hunt is faster than the player's run (5.5)
}
## --- Vision rules (what she can and cannot see) ---
const SIGHT_RANGE_LIT := 70.0     # player's flashlight is on: a beacon she can see across a room
const SIGHT_RANGE_DARK := 45.0    # flashlight off: seen across a room, but not in the far dark
const CROUCH_SIGHT_MULT := 0.85    # crouching shrinks the range
const SIGHT_FOV_DEG := 110.0      # she must be facing you (except at point-blank range)
## Presence sense: she feels you nearby even when you are behind her (needs a clear line).
const PROXIMITY_RADIUS := 4.0      # while you are moving
const PROXIMITY_IDLE_RADIUS := 1.6 # while you keep still: only very close
const SUSPICION_TRIGGER := 0.7
const SUSPICION_TURN := 0.3         # she stops and turns toward you at this level
const RETREAT_HEARING := 5.0       # while walking away she still hears you this close
const SPRINT_HEARD_RADIUS := 12.0  # noise at least this loud makes her hurry to the spot
const WALK_HEARD_RADIUS := 5.0     # noise at least this loud (walking) makes her hurry to it
const WALK_HURRY_MULT := 1.6
const RUSH_SPEED := 6.0            # a sprint brings her at a run, faster than you can sprint (5.5)
const RUSH_BLUR_PER_M := 0.22      # far away she only hears roughly where: error grows with distance
## Searching: how willing she is to open hiding spots near where she lost you.
const LOCKER_CHECK_RADIUS := 7.0
## Fog hides you from her too: she can see about FOG_VISIBILITY / fog_density metres.
const FOG_VISIBILITY := 1.6
const LISTEN_REACTION := 0.6      # you get this long to start holding your breath once she is at the locker
const LISTEN_TOLERANCE := 0.25    # after that, this much unheld breathing gives you away
const INSPECT_TIME := 6.0          # she stands at the locker and LISTENS this long before opening it
const CRACK_SIGHT_RANGE := 5.0    # an eye at a locker's cracks is only noticed this close
const CLOSE_SENSE := 2.5          # inside this distance she notices you regardless of facing
## After a hunt loses you she searches the spot she last saw/heard you for this long.
const HUNT_SEARCH_DURATION := 20.0
const EYE_HEIGHT := 1.6
const CATCH_DISTANCE := 1.2
const SEARCH_DURATION := 12.0
const SEARCH_RADIUS := 5.0
const RETREAT_TIMEOUT := 40.0

var player: Player
var patrol_points: Array[Vector3] = []
## While > 0, patrol/retreat points closer than this to the player are avoided.
## The Director raises this during relief so she stays away.
var avoid_radius := 22.0
var stalk_bias := 0.0   # during pressure: chance to patrol one of the points nearest the player
var speed_mult := 1.0
var state: State = State.PATROL
var alert := 0.0
var sees_player := false
## 0..1: how strongly she senses you nearby (shown in the overlay).
var suspicion := 0.0
## True while your flashlight beam is on her, from ANY direction (light is light).
var lit_by_beam := false
## Set by the level: Callable(position) -> fog density there. Thick fog shortens her sight.
var fog_at := Callable()
var active := false
## True while she is standing still, looking around (patrol/search pauses).
var lingering: bool:
	get: return _pause > 0.0 and (state == State.PATROL or state == State.SEARCH)

## Debug: floor cone showing what she can currently see (toggled by the overlay).
var vision_fan: MeshInstance3D
## Debug: tall marker visible through walls and fog, so you can follow her anywhere.
var debug_beacon: MeshInstance3D

var _nav: NavigationAgent3D
var _step_heavy: AudioStreamPlayer3D
var _step_drag: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D     # hiss / rasp / screech: tells you roughly where she is
var _voice_clips := {}
var _voice_t := 6.0
var _stride := 0.0
var _scan_base := 0.0
var _scan_t := 0.0
var _walk_timer := 6.0
var _stuck_t := 0.0
var _progress_clock := 0.0
var _progress_from := Vector3.ZERO
var _stuck_level := 0
var _approach_mult := 1.0
var _prev_patrol := Vector3.INF
var _inspect_target: Locker
var _inspect_left := 0.0
var _forced_check: Locker       # checked first (she saw you enter, or heard you inside)
var _forced_certain := false    # she SAW you enter: holding your breath will not save you
var _inspect_certain := false
var _unheld := 0.0               # seconds of audible breathing while she listens
var _heard_breath := false      # you breathed while she was listening
var _checked: Array = []
var _body: Node3D
var _has_target := false
var _pause := 0.0
var _search_left := 0.0
var _search_center := Vector3.ZERO
var _last_known := Vector3.ZERO
var _next_search_time := SEARCH_DURATION
var _retreat_time := 0.0
var _last_patrol := Vector3.INF
var _repath := 0.0
var _gait := 0.0
var _rush_t := 0.0          # a burst of hurrying (she suspects something)
var _burst_clock := 8.0     # time until she next decides to hurry or stop for no reason you can see
var _drift_t := randf() * 50.0
var _look_off := 0.0        # her head sweeps left and right as she walks
var _rush_pause := false
var _pending_check := Vector3.INF
var _anim: AnimationPlayer
var _arms: ArmsOut
var _arms_goal := 0.0
var _catching := false
var _noticing := false
var _anim_name := ""

const MODEL := "res://assets/ghost/kichkandi.glb"
## Skin look: "original", "corpse", "drowned", "burnt" or "mummy" (see docs/ghost_looks and level/ghost_gallery.tscn).
const DESIGN := "wraith2"
const SHAWL_SHADER := preload("res://ghost/shawl.gdshader")


func _ready() -> void:
	add_to_group("ghost")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING  # slide along walls; never catch on corners
	collision_layer = 2  # world is layer 1; the player passes through her
	collision_mask = 1
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)

	_nav = NavigationAgent3D.new()
	_nav.radius = 0.4
	_nav.path_desired_distance = 0.5
	_nav.target_desired_distance = 0.9
	add_child(_nav)

	_build_visual()
	_build_vision_fan()
	_build_beacon()
	_setup_audio()


func _build_beacon() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.06
	cyl.height = 8.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.1, 0.9)
	mat.no_depth_test = true
	mat.disable_fog = true
	cyl.material = mat
	debug_beacon = MeshInstance3D.new()
	debug_beacon.mesh = cyl
	debug_beacon.position.y = 4.0
	debug_beacon.visible = false
	add_child(debug_beacon)


func _setup_audio() -> void:
	# Her gait is uneven: a heavy step, then a dragging foot. Learn to recognise it.
	_step_heavy = _make_3d_player("res://audio/ghost_step.wav", 6.0)
	_step_drag = _make_3d_player("res://audio/ghost_drag.wav", 0.0)
	_voice = _make_3d_player("", 2.0)
	_voice.max_distance = 60.0
	_voice.unit_size = 7.0
	for n in ["hiss", "rasp", "screech"]:
		var path := "res://audio/ghost_%s.wav" % n
		if ResourceLoader.exists(path):
			_voice_clips[n] = load(path)


func _make_3d_player(path: String, volume_db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	if ResourceLoader.exists(path):
		p.stream = load(path)
	p.volume_db = volume_db
	p.unit_size = 5.0
	p.max_distance = 40.0
	add_child(p)
	return p


func _build_vision_fan() -> void:
	var verts := PackedVector3Array([Vector3.ZERO])
	var half := deg_to_rad(SIGHT_FOV_DEG / 2.0)
	var segs := 24
	for i in segs + 1:
		var a := -half + 2.0 * half * float(i) / segs
		verts.append(Vector3(sin(a), 0.0, -cos(a)))
	var idx := PackedInt32Array()
	for i in segs:
		idx.append_array([0, i + 1, i + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.1, 0.1, 0.16)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	vision_fan = MeshInstance3D.new()
	vision_fan.mesh = mesh
	vision_fan.position.y = 0.07
	add_child(vision_fan)


func _process(delta: float) -> void:
	if _arms:
		_arms.amount = move_toward(_arms.amount, _arms_goal, delta * 3.0)
		_arms.forward = -global_transform.basis.z
	if player != null and vision_fan.visible:
		var r := current_sight_range()
		vision_fan.scale = Vector3(r, 1.0, r)


func _build_visual() -> void:
	_body = Node3D.new()
	add_child(_body)
	if ResourceLoader.exists(MODEL):
		var model: Node3D = (load(MODEL) as PackedScene).instantiate()
		model.rotation.y = PI          # the model faces +Z; she walks toward -Z
		_body.add_child(model)
		GhostDesign.apply(model, DESIGN)
		_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
		if sk:
			_arms = ArmsOut.new()
			sk.add_child(_arms)
		if _anim:
			for n in _anim.get_animation_list():
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
			_play("idle")
		for m in model.find_children("*", "MeshInstance3D", true, false):
			if "shawl" in String(m.name).to_lower():
				_flutter_shawl(m as MeshInstance3D)
	else:
		var mesh := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.35
		cm.height = 1.8
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.7, 0.72, 0.75)
		mat.emission_enabled = true
		mat.emission = Color(0.45, 0.5, 0.55)
		mat.emission_energy_multiplier = 0.35
		cm.material = mat
		mesh.mesh = cm
		mesh.position.y = 0.9
		_body.add_child(mesh)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.55, 0.7, 1.0)
	glow.light_energy = 0.7
	glow.omni_range = 5.0
	glow.position.y = 1.2
	_body.add_child(glow)


func _flutter_shawl(m: MeshInstance3D) -> void:
	if m.material_override is ShaderMaterial:
		return   # the design already gave the shawl its flutter shader
	var src := m.get_active_material(0) as BaseMaterial3D
	var sm := ShaderMaterial.new()
	sm.shader = SHAWL_SHADER
	if src and src.albedo_texture:
		sm.set_shader_parameter("albedo_tex", src.albedo_texture)
	m.material_override = sm


func _play(anim: String, speed := 1.0) -> void:
	if _anim == null or not _anim.has_animation(anim):
		return
	if _anim_name != anim:
		_anim_name = anim
		_anim.play(anim, 0.3)
	_anim.speed_scale = speed


func activate() -> void:
	# The baked navmesh floats slightly above the floor; compensate so path
	# points are at the ghost's own height (otherwise she never "reaches" them).
	var on_mesh := NavigationServer3D.map_get_closest_point(_nav.get_navigation_map(), global_position)
	_nav.path_height_offset = on_mesh.y - global_position.y
	active = true
	_enter(State.PATROL)


# --- Called by others ----------------------------------------------------------

## Player noise. Connected to Player.noise_emitted.
func hear(pos: Vector3, radius: float) -> void:
	if not active:
		return
	if radius < SPRINT_HEARD_RADIUS and global_position.distance_to(pos) > radius:
		return   # (a sprint is heard from anywhere; everything else only within its radius)
	# Already opening a hiding spot: she is committed and finishes the job first.
	if _inspect_target != null and state == State.SEARCH:
		return
	if player.is_hidden and pos.distance_to(player.global_position) < 1.0 and not _forced_certain:
		# A sound from inside a locker (breathing, door, gasp): she will go and open it.
		_forced_check = player.current_locker()
	match state:
		State.HUNT:
			_last_known = pos
		State.RETREAT:
			# Walking away, but not deaf: close noise turns her around, and a sprint always does.
			if radius >= SPRINT_HEARD_RADIUS or global_position.distance_to(pos) <= RETREAT_HEARING:
				_react_to_noise(pos, radius)
		_:
			_react_to_noise(pos, radius)


## How she reacts to a sound. Walking: she hurries over. SPRINTING: she rushes at once from anywhere
## in the palace, at a run, toward the AREA of the noise (she never knows exactly where you are).
func _react_to_noise(pos: Vector3, radius: float) -> void:
	var rush := radius >= SPRINT_HEARD_RADIUS
	var target := pos
	if rush:
		var blur := clampf(global_position.distance_to(pos) * RUSH_BLUR_PER_M, 1.5, 9.0)
		var a := randf() * TAU
		target = pos + Vector3(cos(a), 0, sin(a)) * randf() * blur
	var was_rushing := state == State.INVESTIGATE and _approach_mult >= RUSH_SPEED / SPEEDS[State.INVESTIGATE] - 0.01
	_investigate(target)
	_last_known = target
	if rush:
		_approach_mult = RUSH_SPEED / SPEEDS[State.INVESTIGATE]
		if not was_rushing:
			_speak("hiss", 3.0)
	elif radius >= WALK_HEARD_RADIUS:
		_approach_mult = WALK_HURRY_MULT
	else:
		_approach_mult = 1.0


## The player got into a hiding spot. If she saw it happen she will go straight there.
func on_player_hid(locker: Locker, witnessed: bool) -> void:
	if not active or not witnessed:
		return
	_forced_check = locker
	_forced_certain = true
	_last_known = locker.front_point()
	alert = 1.0
	if state != State.HUNT:
		_enter(State.HUNT)


func _catch() -> void:
	if _catching:
		return
	_catching = true
	active = false
	velocity = Vector3.ZERO
	_run_catch()


## Caught: she screams, throws her arms out and the camera drops to the floor beneath her.
func _run_catch() -> void:
	var to := player.global_position - global_position
	rotation.y = atan2(-to.x, -to.z)
	_play("idle")
	_arms_goal = 1.0
	_scream(12.0)
	player.begin_caught(self)
	# she closes the last step and leans over you
	var land := player.global_position + (global_position - player.global_position).normalized() * 0.95
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "global_position", Vector3(land.x, global_position.y, land.z), 0.7).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_body, "rotation:x", -0.5, 1.2).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(1.5).timeout
	_scream(16.0)
	await get_tree().create_timer(1.4).timeout
	caught_player.emit()


func _scream(db: float) -> void:
	_speak("screech", db)
	_voice.max_db = 12.0
	if _voice_clips.has("screech"):
		var flat := AudioStreamPlayer.new()      # also straight into your head, not just from her direction
		flat.stream = _voice_clips["screech"]
		flat.volume_db = db - 6.0
		flat.pitch_scale = randf_range(0.85, 0.95)
		add_child(flat)
		flat.finished.connect(flat.queue_free)
		flat.play()


## How dangerous she is to a hiding spot right now, for the on-screen cue:
##   0 = no threat (safe to breathe)
##   1 = close, but she has NOT decided to open it (stay quiet; do not waste your breath)
##   2 = she is committed to this locker and listening: HOLD YOUR BREATH
##   3 = she SAW you go in: she is coming, holding your breath will not help
func locker_threat(locker: Locker) -> int:
	if not active or locker == null:
		return 0
	var d := Vector2(global_position.x - locker.global_position.x, global_position.z - locker.global_position.z).length()
	var committed := _inspect_target == locker
	if _forced_certain or (committed and _inspect_certain):
		return 3 if (d <= 12.0 or committed) else 0
	if committed and (_inspect_left > 0.0 or d < 4.0):
		return 2
	if state == State.RETREAT:
		return 1 if d < 4.0 else 0
	if d <= 4.0:
		return 1
	if d <= 9.0 and (committed or state == State.INVESTIGATE or state == State.SEARCH or state == State.HUNT):
		return 1
	return 0


## Test helper: make her come and check this locker. `saw_you_enter` = she witnessed it.
func debug_check_locker(locker: Locker, saw_you_enter: bool) -> void:
	if not active:
		return
	_inspect_target = null
	_inspect_left = 0.0
	if saw_you_enter:
		on_player_hid(locker, true)
		return
	_forced_check = locker
	_forced_certain = false
	_last_known = locker.front_point()
	_investigate(locker.front_point())


## Director hint: "something is happening around here". Only acts if idle.
func hint(pos: Vector3) -> void:
	if active and state == State.PATROL:
		_investigate(pos)


# --- Per-frame -----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not active or player == null:
		return
	_perceive(delta)
	if _grace_hold(delta):
		return
	match state:
		State.PATROL: _tick_patrol(delta)
		State.INVESTIGATE: _tick_investigate(delta)
		State.SEARCH: _tick_search(delta)
		State.HUNT: _tick_hunt(delta)
		State.RETREAT: _tick_retreat(delta)
	_animate(delta)


## She has noticed something but is not sure: she stops, turns to stare. If you break the line of
## sight inside the grace window she goes to check where you were; if not, she rushes you.
func _grace_hold(delta: float) -> bool:
	var watching := (sees_player or lit_by_beam) and alert > 0.05 and alert < 1.0 and state != State.HUNT
	if watching:
		if not _noticing:
			_noticing = true
			_speak("hiss", -4.0)
		velocity = Vector3.ZERO
		rotation.y = lerp_angle(rotation.y, _yaw_toward(player.global_position), 7.0 * delta)
		_animate(delta)
		return true
	if _noticing:
		_noticing = false
		if alert > 0.12 and alert < 1.0 and state != State.HUNT:
			_rush_t = 3.0                       # you slipped out of sight: she hurries to where you were
			_investigate(_last_known)
	return false


func current_sight_range() -> float:
	var r := SIGHT_RANGE_LIT if player.flashlight.visible else SIGHT_RANGE_DARK
	if player.is_crouching():
		r *= CROUCH_SIGHT_MULT
	r *= Difficulty.value("sight_mult")
	if fog_at.is_valid():
		r = minf(r, FOG_VISIBILITY / maxf(float(fog_at.call(global_position)), 0.001))
	return r


func _perceive(delta: float) -> void:
	sees_player = _can_see_player()
	if sees_player and player.is_hidden and not _forced_certain:
		# She caught the glint of an eye in the cracks: she knows exactly where you are.
		on_player_hid(player.current_locker(), true)
	lit_by_beam = _lit_by_flashlight()
	if sees_player or lit_by_beam:
		_last_known = player.global_position
		# Seeing you is fastest; a beam on her back is only slightly slower.
		var rate := 1.0 if sees_player else 0.7
		# Grace window: she needs a moment to be sure, longer the further away you are.
		var dist := global_position.distance_to(player.global_position)
		var grace: float = Difficulty.value("spot_grace") * clampf(dist / 12.0, 0.35, 1.6)
		alert = minf(1.0, alert + rate * delta / grace)
		if alert >= 1.0 and state != State.HUNT:
			_enter(State.HUNT)
	else:
		alert = maxf(0.0, alert - 0.5 * delta)
	_sense_proximity(delta)


## Is the player's flashlight beam shining on her? Works from any side: light is light,
## so she notices being lit (and where it comes from) even with her back turned.
func _lit_by_flashlight() -> bool:
	if not player.flashlight.visible or player.is_hidden:
		return false
	var cam := player.camera
	var from := cam.global_position
	var chest := global_position + Vector3(0, 1.0, 0)
	var to := chest - from
	if to.length() > player.flashlight.spot_range:
		return false
	var fwd := -cam.global_transform.basis.z
	if rad_to_deg(fwd.angle_to(to)) > player.flashlight.spot_angle:
		return false
	return _line_clear(from, chest)


## She senses you when you are close, even behind her. Closer and moving = faster.
func _sense_proximity(delta: float) -> void:
	if state == State.HUNT or player.is_hidden:
		suspicion = maxf(0.0, suspicion - 0.5 * delta) if player.is_hidden else 0.0
		return
	var d := Vector2(global_position.x - player.global_position.x, global_position.z - player.global_position.z).length()
	var moving := player.stance != Player.Stance.IDLE
	var reach := PROXIMITY_RADIUS if moving else PROXIMITY_IDLE_RADIUS
	var chest := player.global_position + Vector3(0, 0.6, 0)
	if d < reach and _line_clear(global_position + Vector3(0, 1.0, 0), chest):
		var closeness := 1.0 - d / reach
		suspicion = minf(1.0, suspicion + (0.2 + 1.0 * closeness) * delta)
	else:
		suspicion = maxf(0.0, suspicion - 0.5 * delta)
	if suspicion >= SUSPICION_TRIGGER:
		suspicion = 0.2
		_investigate(player.global_position)
		_approach_mult = 1.0


func _line_clear(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)  # world only
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _can_see_player() -> bool:
	# One check per body point: any exposed part of you (e.g. a head over a crate) gives you away.
	var crack := CRACK_SIGHT_RANGE
	if player.is_hidden and player.current_locker() != null:
		crack = player.current_locker().crack_sight_range
	for target in player.body_points():
		if player.is_hidden and global_position.distance_to(target) > crack:
			continue  # a small eye in a dark crack: only seen from close by
		if can_see_point(target):
			return true
	return false


## Could she see this exact point right now? Range, facing (view cone) and a clear line.
## Also used by the player's peek grace, to know when she is actually watching.
func can_see_point(point: Vector3) -> bool:
	var eye := global_position + Vector3(0, EYE_HEIGHT, 0)
	var to := point - eye
	var dist := to.length()
	if dist > current_sight_range():
		return false
	var flat := Vector3(to.x, 0, to.z)
	if dist > CLOSE_SENSE and state != State.HUNT and flat.length() > 0.5:
		var fwd := -global_transform.basis.z
		if rad_to_deg(fwd.angle_to(flat)) > SIGHT_FOV_DEG / 2.0:
			return false
	return _line_clear(eye, point)  # (the player's own body never blocks the ray)


## For the future relic: make her lose you and walk away.
func break_lock() -> void:
	alert = 0.0
	if state == State.HUNT:
		_enter(State.RETREAT)


# --- States --------------------------------------------------------------------

func _enter(s: State) -> void:
	var was := state
	state = s
	if s == State.HUNT and was != State.HUNT:
		_speak("screech", 6.0)  # she has seen you
		_voice_t = 3.0
	if s != State.INVESTIGATE:
		_approach_mult = 1.0
	match s:
		State.PATROL:
			_has_target = false
			_pause = 0.0
		State.SEARCH:
			_checked = []
			_inspect_target = null
			_inspect_left = 0.0
			_search_left = _next_search_time
			_next_search_time = SEARCH_DURATION
			_search_center = global_position
			_has_target = false
			_pause = 1.0
		State.HUNT:
			_repath = 0.0
		State.RETREAT:
			_retreat_time = 0.0
			_set_target(_farthest_point_from_player())
	state_changed.emit(s)


func _investigate(pos: Vector3) -> void:
	_last_known = pos
	_set_target(pos)
	if state != State.INVESTIGATE:
		_enter(State.INVESTIGATE)


func _tick_patrol(delta: float) -> void:
	# Something is close: stop and turn toward it before doing anything else.
	if suspicion > SUSPICION_TURN and _pause <= 0.0:
		_begin_pause(1.5)
		_scan_base = _yaw_toward(player.global_position)
		if randf() < 0.55:       # she suspects something: afterwards she hurries to where it was
			_pending_check = player.global_position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		return
	if _pause > 0.0:
		_pause -= delta
		_scan(delta)
		if _pause <= 0.0 and _pending_check != Vector3.INF:
			var c := _pending_check
			_pending_check = Vector3.INF
			_rush_t = 4.0
			_investigate(c)
		return
	# Moods: slow scanning walk, now and then a hurried burst, then a stop to listen.
	_burst_clock -= delta
	if _burst_clock <= 0.0:
		_burst_clock = randf_range(5.0, 12.0)
		if randf() < 0.55:
			_rush_t = randf_range(1.5, 3.5)
			_rush_pause = true
	if _rush_t > 0.0:
		_rush_t -= delta
		if _rush_t <= 0.0 and _rush_pause:
			_rush_pause = false
			_begin_pause(randf_range(1.8, 3.5), randf() < 0.5)
			return
	if not _has_target:
		_set_target(_pick_patrol_point())
		return
	if _nav.is_navigation_finished():
		_has_target = false
		_begin_pause(_linger_time(), randf() < 0.3)
		return
	# Now and then she stops mid-route to listen, like something deciding where to go.
	_walk_timer -= delta
	if _walk_timer <= 0.0:
		_walk_timer = randf_range(5.0, 9.0)
		if randf() < 0.4:
			_begin_pause(randf_range(2.0, 4.0), randf() < 0.5)  # often glances behind her
			return
	_step(delta)


func _tick_investigate(delta: float) -> void:
	if _nav.is_navigation_finished():
		_enter(State.SEARCH)
		return
	_step(delta)


func _tick_search(delta: float) -> void:
	if _inspect_target != null:
		_tick_inspect(delta)
		return
	_search_left -= delta
	if _search_left <= 0.0:
		_enter(State.RETREAT)
		return
	if _pause > 0.0:
		_pause -= delta
		_scan(delta)
		return
	if not _has_target:
		var cand := _next_locker_to_check()
		if cand != null:
			_inspect_target = cand
			_inspect_left = 0.0
			_set_target(cand.front_point())
			return
		var off := Vector3(randf_range(-SEARCH_RADIUS, SEARCH_RADIUS), 0, randf_range(-SEARCH_RADIUS, SEARCH_RADIUS))
		_set_target(_search_center + off)
		return
	if _nav.is_navigation_finished():
		_has_target = false
		_begin_pause(randf_range(1.5, 4.0))
		return
	_step(delta)


func _tick_hunt(delta: float) -> void:
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.2
		# She only knows where you are while she SEES you. Otherwise she heads for
		# her best guess: the last place she saw or heard you. Sprinting is loud
		# enough to keep giving you away; crouching is not.
		_set_target(player.global_position if sees_player else _last_known)
	_step(delta)
	if not player.is_hidden and global_position.distance_to(player.global_position) < CATCH_DISTANCE:
		_catch()
		return
	# Reached her best guess and still cannot see you: search the area.
	if not sees_player and _nav.is_navigation_finished():
		alert = 0.0
		_next_search_time = HUNT_SEARCH_DURATION
		_enter(State.SEARCH)


## Walk to a hiding spot, take a moment to open it. If you are inside, that is the end.
func _tick_inspect(delta: float) -> void:
	if _inspect_left > 0.0:
		_inspect_left -= delta
		velocity = Vector3.ZERO
		# She is listening. Any moment you are not holding your breath counts against you.
		var listened := INSPECT_TIME - _inspect_left
		if _inspect_target.occupied and not player.breath_held and listened > LISTEN_REACTION:
			_unheld += delta
			if _unheld > LISTEN_TOLERANCE:
				_heard_breath = true
		rotation.y = lerp_angle(rotation.y, _yaw_toward(_inspect_target.global_position), 6.0 * delta)
		if _inspect_left <= 0.0:
			if _inspect_target.occupied:
				if _inspect_certain or _heard_breath:
					_catch()
					return
				# Holding your breath: she finds nothing and moves on.
				_inspect_target = null
				_enter(State.RETREAT)
				return
			_checked.append(_inspect_target)
			_inspect_target = null
			_has_target = false
		return
	if _nav.is_navigation_finished():
		_inspect_left = INSPECT_TIME
		_heard_breath = false
		_unheld = 0.0
	else:
		_step(delta)


func _next_locker_to_check() -> Locker:
	if _forced_check != null:
		var f := _forced_check
		_forced_check = null
		_inspect_certain = _forced_certain
		_forced_certain = false
		return f
	for l in get_tree().get_nodes_in_group("locker"):
		if _checked.has(l):
			continue
		if l.global_position.distance_to(_search_center) <= LOCKER_CHECK_RADIUS:
			_checked.append(l)  # decide once per locker per search
			if randf() < Difficulty.value("locker_chance"):
				_inspect_certain = false
				return l
	return null


func _tick_retreat(delta: float) -> void:
	_retreat_time += delta
	if _nav.is_navigation_finished() or _retreat_time > RETREAT_TIMEOUT:
		_enter(State.PATROL)
		return
	_step(delta)


# --- Movement helpers ----------------------------------------------------------

func _set_target(p: Vector3) -> void:
	var snapped := NavigationServer3D.map_get_closest_point(_nav.get_navigation_map(), p)
	_nav.target_position = snapped
	_has_target = true


func _step(delta: float) -> void:
	if _nav.is_navigation_finished():
		velocity = Vector3.ZERO
		return
	var dir := _nav.get_next_path_position() - global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	var speed: float = SPEEDS[state] * speed_mult * (_approach_mult if state == State.INVESTIGATE else 1.0)
	_drift_t += delta
	_look_off = sin(_drift_t * 0.9) * 0.45 + sin(_drift_t * 0.37 + 1.3) * 0.3
	if state == State.PATROL:
		# slow, uneven, listening walk; faster in a burst
		speed *= 0.72 + 0.14 * sin(_drift_t * 0.45) + 0.08 * sin(_drift_t * 1.3)
		if _rush_t > 0.0:
			speed *= 2.7
	elif state == State.INVESTIGATE and _rush_t > 0.0:
		_rush_t -= delta
		speed *= 1.7
	elif state == State.SEARCH:
		speed *= 0.8
	velocity = Vector3(dir.x * speed, 0.0, dir.z * speed)
	var before := global_position
	move_and_slide()
	_check_stuck(before, speed, delta)
	var off := _look_off if (state == State.PATROL or state == State.SEARCH) and _rush_t <= 0.0 else _look_off * 0.2
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z) + off, 5.0 * delta)


## Standing still: stop moving and remember which way she was facing.
func _begin_pause(seconds: float, glance_back := false) -> void:
	_pause = seconds
	_scan_base = rotation.y + (PI if glance_back else 0.0)
	_scan_t = randf() * TAU
	velocity = Vector3.ZERO


## Slow head sweep while paused, so her vision cone moves and you must watch it.
func _scan(delta: float) -> void:
	if suspicion > SUSPICION_TURN * 0.6:
		_scan_base = lerp_angle(_scan_base, _yaw_toward(player.global_position), 4.0 * delta)
	_scan_t += delta
	rotation.y = _scan_base + sin(_scan_t * 0.8) * deg_to_rad(65.0)


func _yaw_toward(point: Vector3) -> float:
	var d := point - global_position
	return atan2(-d.x, -d.z)


## How long she stays at a waypoint: usually a while, sometimes a long, unsettling lurk.
func _linger_time() -> float:
	return randf_range(10.0, 16.0) if randf() < 0.15 else randf_range(2.0, 6.0)


## Safety net, the way most games do it: if she is trying to move but has made almost no
## progress for ~2 s (wedged on a corner, or sliding back and forth), nudge her a few
## centimetres toward her next waypoint so the player never notices. Each failed nudge
## grows a little; only after several does she re-snap to the navmesh and re-plan.
func _check_stuck(_before: Vector3, speed: float, delta: float) -> void:
	_progress_clock += delta
	if _progress_clock < 1.2:
		return
	_progress_clock = 0.0
	var moved := _progress_from.distance_to(global_position)
	_progress_from = global_position
	if moved > 0.2 * speed * 1.2:
		_stuck_level = 0
		return
	_stuck_level += 1
	var to_next := _nav.get_next_path_position() - global_position
	to_next.y = 0.0
	var dir := to_next.normalized() if to_next.length() > 0.01 else -global_transform.basis.z
	var side := dir.cross(Vector3.UP)
	var nudge := minf(0.06 * _stuck_level, 0.35)     # 6 cm, 12 cm, ... never more than 35 cm
	global_position += dir * nudge + side * nudge * (0.5 if _stuck_level % 2 == 0 else -0.5)
	if _stuck_level >= 3:
		var on_mesh := NavigationServer3D.map_get_closest_point(_nav.get_navigation_map(), global_position)
		global_position = Vector3(on_mesh.x, global_position.y, on_mesh.z)
		_nav.target_position = _nav.target_position   # fresh path
	if _stuck_level >= 4:
		# Hop: jump 2 m ahead along the navmesh path, but only when the player is not looking her way.
		var seen: bool = player != null and player.camera.is_position_in_frustum(global_position + Vector3(0, 1.0, 0)) and global_position.distance_to(player.global_position) < 40.0
		if not seen:
			var path := _nav.get_current_navigation_path()
			var ahead := global_position
			for pt in path:
				if pt.distance_to(global_position) > 2.0:
					ahead = pt
					break
			var snapped := NavigationServer3D.map_get_closest_point(_nav.get_navigation_map(), global_position.move_toward(ahead, 2.0))
			global_position = Vector3(snapped.x, global_position.y, snapped.z)
			_stuck_level = 2
			_progress_from = global_position
	if _stuck_level >= 6:
		_has_target = false                             # give up on this waypoint and pick another
		_stuck_level = 0


func _pick_patrol_point() -> Vector3:
	var ppos := player.global_position
	var options: Array[Vector3] = []
	for p in patrol_points:
		if p.distance_to(global_position) < 3.0 or p == _last_patrol:
			continue
		if p.distance_to(ppos) >= avoid_radius:
			options.append(p)
	var choice: Vector3 = options.pick_random() if not options.is_empty() else _farthest_point_from_player()
	if avoid_radius <= 0.0 and randf() < stalk_bias:
		# Stalking: she works the neighbourhood you are in (never your exact spot).
		var near: Array[Vector3] = []
		for p in patrol_points:
			if p.distance_to(global_position) >= 3.0 and p != _last_patrol:
				near.append(p)
		near.sort_custom(func(a: Vector3, b: Vector3): return a.distance_to(ppos) < b.distance_to(ppos))
		if not near.is_empty():
			choice = near[randi() % mini(3, near.size())]
	# Now and then she doubles back to the place she just came from.
	if randf() < 0.25 and _prev_patrol != Vector3.INF and _prev_patrol != choice \
			and _prev_patrol.distance_to(ppos) >= avoid_radius and _prev_patrol.distance_to(global_position) > 3.0:
		choice = _prev_patrol
	_prev_patrol = _last_patrol
	_last_patrol = choice
	return choice + Vector3(randf_range(-2.2, 2.2), 0, randf_range(-2.2, 2.2))   # never the same exact route


func _farthest_point_from_player() -> Vector3:
	var best := global_position
	var best_d := -1.0
	for p in patrol_points:
		var d := p.distance_to(player.global_position)
		if d > best_d:
			best_d = d
			best = p
	return best


## She makes sounds too: a hiss or rasp every so often, more when she is hunting.
## They are 3D, so you can tell roughly where she is (and how close) without seeing her.
func _speak(clip: String, volume_db: float) -> void:
	if not _voice_clips.has(clip):
		return
	_voice.stream = _voice_clips[clip]
	_voice.volume_db = volume_db
	_voice.pitch_scale = randf_range(0.9, 1.1)
	_voice.play()


func _tick_voice(delta: float) -> void:
	_voice_t -= delta
	if _voice_t > 0.0:
		return
	var listening := _inspect_target != null and _inspect_left > 0.0
	match state:
		State.PATROL:
			_speak("hiss" if randf() < 0.5 else "rasp", -4.0)
			_voice_t = randf_range(8.0, 15.0)
		State.INVESTIGATE, State.SEARCH:
			if listening:
				_speak("rasp", -9.0)   # a slow, wet breath at your locker
				_voice_t = randf_range(1.8, 2.4)
			else:
				_speak("rasp" if randf() < 0.6 else "hiss", 0.0)
				_voice_t = randf_range(4.0, 8.0)
		State.HUNT:
			_speak("rasp", 3.0)
			_voice_t = randf_range(2.5, 4.0)
		_:
			_voice_t = randf_range(10.0, 16.0)


## Placeholder for her uneven, limping gait (visual only for now).
func _animate(delta: float) -> void:
	_tick_voice(delta)
	if _anim:
		var v := velocity.length()
		if v > 4.0:
			_play("run", clampf(v / 6.0, 0.8, 1.3))
		elif v > 0.1:
			_play("walk", clampf(v / 1.2, 0.6, 2.0))
		elif state == State.SEARCH or state == State.INVESTIGATE or lingering:
			_play("search")
		else:
			_play("idle")
	if velocity.length() > 0.1:
		_stride += velocity.length() * delta
		if _stride >= 1.7:
			_stride = 0.0
			_step_heavy.play()
			get_tree().create_timer(0.38).timeout.connect(_step_drag.play)
		_gait += delta * velocity.length()
		if _anim == null:
			_body.rotation.z = sin(_gait * 2.2) * 0.07 + sin(_gait * 1.1 + 1.0) * 0.05
			_body.position.y = absf(sin(_gait * 1.1)) * 0.04
	elif _anim == null:
		_body.rotation.z = lerpf(_body.rotation.z, 0.0, 4.0 * delta)
	# When listening at a hiding spot she leans toward it.
	var lean_target := 0.2 if (_inspect_target != null and _inspect_left > 0.0) else 0.0
	_body.rotation.x = lerpf(_body.rotation.x, -lean_target, 3.0 * delta)
