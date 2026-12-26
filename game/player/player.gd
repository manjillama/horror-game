class_name Player
extends CharacterBody3D
## First-person player with flashlight and noise levels.
## Emits `noise_emitted` so the ghost (and the director) can listen.

signal noise_emitted(position: Vector3, radius: float)

enum Stance { IDLE, CROUCH, WALK, RUN }

const SPEEDS := {Stance.CROUCH: 1.6, Stance.WALK: 3.2, Stance.RUN: 5.5}
## How far (meters) each stance can be heard. Tune these while playtesting.
const NOISE_RADIUS := {Stance.IDLE: 0.0, Stance.CROUCH: 2.0, Stance.WALK: 7.0, Stance.RUN: 15.0}
const EYE_STAND := 1.65
const EYE_CROUCH := 0.9
const MOUSE_SENS := 0.0025
const GRAVITY := 18.0
const LEAN_DIST := 0.5      # how far the head moves sideways when peeking (Q/E)
const LEAN_ROLL_DEG := 10.0
const RAISE_DIST := 0.75       # peek up over cover (Space) from a crouch
const RAISE_STAND := 0.12      # standing: just onto tiptoes
const GRACE_REGEN_TIME := 6.0  # seconds to refill from empty (after the cooldown)
const PEEK_MIN_COST_FRAC := 0.25  # every peek that she watches costs at least this share of the grace
const INTERACT_RANGE := 2.6
const DOOR_NOISE := 5.0        # radius heard when entering / leaving a hiding spot
const BREATH_NOISE_INTERVAL := 2.5   # normal breathing in a locker: faint, audible only up close
const BREATH_NOISE_RADIUS := 2.5
const GASP_RADIUS := 5.0             # running out of breath is loud
const BREATH_RECOVER_TIME := 5.0   # seconds to refill from empty
const HIDE_YAW := deg_to_rad(25.0)    # deep in the locker: a narrow view
const HIDE_PITCH := deg_to_rad(15.0)
const CRACK_YAW := deg_to_rad(50.0)   # eye pressed to the cracks (hold Q): a wide view...
const CRACK_PITCH := deg_to_rad(25.0)
const PEEK_BLOCK_RANGE := 6.5         # she this close and facing the locker: no peeking
const CRACK_DEEP_Z := 0.15            # ...but your eye is out where she can see it
const CRACK_FRONT_Z := -0.30

var stance: Stance = Stance.IDLE
var head: Node3D
var camera: Camera3D
var flashlight: SpotLight3D
var _shape: CapsuleShape3D
var _noise_timer := 0.0
var _lean := 0.0
var _raise := 0.0
var _eye_base := EYE_STAND
var _grace := 99.0   # clamped to the difficulty's peek_grace on the first frame
var _since_used := 99.0   # seconds since the grace was last spent
var _prev_intent := false
var _ghost: Node
## True while a peek would be seen by her (she is watching): this is when grace is spent.
var peek_watched := false
var _crouching := false  # toggled with C; sprinting stands you up
## Live-tuning multipliers (driven by the debug overlay sliders).
var speed_mult := 1.0
var noise_mult := 1.0
## Hiding (see Locker). While hidden, nothing can see you except her opening the locker.
var is_hidden := false
var prompt := ""            # shown by the HUD ("Click to hide")
var _locker: Locker
var breath_held := false
var _breath := 99.0          # clamped to difficulty's breath_time
var _breath_timer := 1.0
var _gasp_lock := 0.0
var _hide_yaw := 0.0
var peek_blocked := false     # she is close and looking at the locker: you cannot risk the cracks
var _hide_eye := 1.5
var _always_peek := false
var _crack_t := 0.0          # 0 = deep in the locker, 1 = eye at the cracks
var _col: CollisionShape3D
## Climbing through a window: seconds into the move (< 0 = not vaulting).
const VAULT_TIME := 0.9
const VAULT_NOISE := 8.0
var _vault_t := -1.0
var _caught_by: Node3D
var _caught_t := 0.0
var _fade: ColorRect
var _yaw0 := 0.0
var _vault_from := Vector3.ZERO
var _vault_to := Vector3.ZERO

const STEP_VOLUME_DB := {Stance.CROUCH: -22.0, Stance.WALK: -11.0, Stance.RUN: -3.0}
var _step_streams: Array[AudioStream] = []
var _step_player: AudioStreamPlayer


func _ready() -> void:
	add_to_group("player")
	_register_inputs()
	_shape = CapsuleShape3D.new()
	_shape.radius = 0.3
	_shape.height = 1.8
	var col := CollisionShape3D.new()
	col.shape = _shape
	col.position.y = 0.9
	add_child(col)
	_col = col

	head = Node3D.new()
	head.position.y = EYE_STAND
	add_child(head)

	camera = Camera3D.new()
	camera.far = 80.0
	camera.current = true
	head.add_child(camera)

	flashlight = SpotLight3D.new()
	flashlight.spot_range = 22.0
	flashlight.spot_angle = 28.0
	flashlight.light_energy = 3.5
	flashlight.shadow_enabled = true
	# Held a little to the side and below the eye: a spot whose tip sits exactly on the camera did not light anything.
	flashlight.position = Vector3(0.18, -0.14, -0.12)
	camera.add_child(flashlight)

	_setup_audio()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _setup_audio() -> void:
	_step_player = AudioStreamPlayer.new()
	add_child(_step_player)
	for i in range(1, 4):
		var path := "res://audio/step_%d.wav" % i
		if ResourceLoader.exists(path):
			_step_streams.append(load(path))


func _play_step() -> void:
	if _step_streams.is_empty():
		return
	_step_player.stream = _step_streams.pick_random()
	_step_player.pitch_scale = randf_range(0.9, 1.1)
	_step_player.volume_db = STEP_VOLUME_DB.get(stance, -11.0)
	_step_player.play()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if is_hidden:
			_look_hidden(event.relative.x, event.relative.y)
		else:
			rotate_y(-event.relative.x * MOUSE_SENS)
			head.rotate_x(-event.relative.y * MOUSE_SENS)
			head.rotation.x = clampf(head.rotation.x, deg_to_rad(-85), deg_to_rad(85))
	elif event.is_action_pressed("interact") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_interact()
	elif event.is_action_pressed("crouch") and not is_hidden:
		_crouching = not _crouching
	elif event.is_action_pressed("toggle_flashlight") and not is_hidden:
		flashlight.visible = not flashlight.visible
	elif event.is_action_pressed("ui_cancel"):
		# Esc toggles: free the mouse (to use sliders / other windows) or grab it again.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			else Input.MOUSE_MODE_CAPTURED


## Looking out through the slats: a limited view around the locker's opening.
func _look_hidden(dx: float, dy: float) -> void:
	var yaw: float = rotation.y - dx * MOUSE_SENS
	head.rotate_x(-dy * MOUSE_SENS)
	_clamp_hidden_view(yaw)


func _clamp_hidden_view(yaw: float) -> void:
	var ly := lerpf(HIDE_YAW, CRACK_YAW, _crack_t)
	var lp := lerpf(HIDE_PITCH, CRACK_PITCH, _crack_t)
	rotation.y = _hide_yaw + clampf(angle_difference(_hide_yaw, yaw), -ly, ly)
	head.rotation.x = clampf(head.rotation.x, -lp, lp)


func _notification(what: int) -> void:
	# Never trap the mouse when the game window loses focus (alt/cmd-tab, clicking another app).
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if _caught_by != null:
		_caught_step(delta)
		return
	if is_hidden:
		stance = Stance.IDLE
		velocity = Vector3.ZERO
		peek_watched = false
		prompt = "Click: leave     Space: hold breath" if _always_peek else "Click: leave     Space: hold breath     Hold Q: peek through the cracks"
		if peek_blocked:
			prompt = "Too risky to peek - she is right there"
		var want_peek := Input.is_action_pressed("locker_peek") or _always_peek
		peek_blocked = want_peek and not _always_peek and _ghost_watching_locker()
		if peek_blocked:
			want_peek = false  # too dangerous: you pull your eye back from the cracks
		_crack_t = move_toward(_crack_t, 1.0 if want_peek else 0.0, delta * (12.0 if peek_blocked else 5.0))
		head.position = Vector3(0, _hide_eye, lerpf(CRACK_DEEP_Z, CRACK_FRONT_Z, _crack_t))
		_clamp_hidden_view(rotation.y)
		_breathing(delta)
		return
	if _vault_t >= 0.0:
		_vault_step(delta)
		return
	_breath = minf(_breath + delta * breath_max() / BREATH_RECOVER_TIME, breath_max())
	breath_held = false
	var aimed := _aimed_locker()
	_set_highlight(aimed)
	prompt = aimed.hide_prompt if aimed != null else ("Click: climb through" if _aimed_window() != null else "")

	var dir_in := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var moving := dir_in.length() > 0.1

	if moving and Input.is_action_pressed("run"):
		_crouching = false  # sprinting stands you up
	if not moving:
		stance = Stance.IDLE
	elif _crouching:
		stance = Stance.CROUCH
	elif Input.is_action_pressed("run"):
		stance = Stance.RUN
	else:
		stance = Stance.WALK

	var target_eye := EYE_CROUCH if _crouching else EYE_STAND
	_eye_base = lerpf(_eye_base, target_eye, 10.0 * delta)

	_update_lean(delta)

	var speed: float = SPEEDS.get(stance, 0.0) * speed_mult
	var wish := (transform.basis * Vector3(dir_in.x, 0.0, dir_in.y)).normalized()
	velocity.x = wish.x * speed
	velocity.z = wish.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()

	_emit_noise(delta)


## In a locker. Holding your breath (Space) is silent; normal breathing is faintly
## audible up close; running out of breath is a loud gasp.
func _breathing(delta: float) -> void:
	_gasp_lock = maxf(0.0, _gasp_lock - delta)
	var want := Input.is_action_pressed("hold_breath") and _gasp_lock <= 0.0 and _breath > 0.0
	if want:
		breath_held = true
		_breath -= delta
		if _breath <= 0.0:
			breath_held = false
			_gasp_lock = 1.5
			noise_emitted.emit(global_position, GASP_RADIUS)
		return
	breath_held = false
	_breath = minf(_breath + delta * breath_max() / BREATH_RECOVER_TIME, breath_max())
	_breath_timer -= delta
	if _breath_timer <= 0.0:
		_breath_timer = BREATH_NOISE_INTERVAL
		noise_emitted.emit(global_position, BREATH_NOISE_RADIUS)


func breath_max() -> float:
	return Difficulty.value("breath_time")


func breath_left() -> float:
	return minf(_breath, breath_max())


func current_locker() -> Locker:
	return _locker


func _aimed_locker() -> Locker:
	var from := camera.global_position
	var to := from - camera.global_transform.basis.z * INTERACT_RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	var c = hit.collider
	# Must be on the open side of it, and not already occupied.
	if c is Locker and not c.occupied and (global_position - c.global_position).dot(c.global_transform.basis.z) > 0.2:
		return c
	return null


func _interact() -> void:
	if _vault_t >= 0.0:
		return
	if is_hidden:
		_leave_locker()
		return
	var l := _aimed_locker()
	if l != null:
		_enter_locker(l)
		return
	var w := _aimed_window()
	if w != null:
		_start_vault(w)


## A window you are facing, close to its sill (only windows big enough to climb through exist).
var _hl_locker: Locker


func _set_highlight(l: Locker) -> void:
	if l == _hl_locker:
		return
	if _hl_locker != null and is_instance_valid(_hl_locker):
		_hl_locker.set_aimed(false)
	_hl_locker = l
	if l != null:
		l.set_aimed(true)


func _aimed_window() -> Node3D:
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	for w in get_tree().get_nodes_in_group("vault_window"):
		var axis: Vector3 = w.get_meta("axis")
		var rel: Vector3 = global_position - w.global_position
		rel.y = 0.0
		var d := rel.dot(axis)
		var lateral := (rel - axis * d).length()
		if absf(d) > 1.6 or absf(d) < 0.1 or lateral > float(w.get_meta("width")) * 0.5 + 0.1:
			continue
		if fwd.dot(-axis * signf(d)) < 0.55:
			continue
		return w
	return null


func _start_vault(w: Node3D) -> void:
	var axis: Vector3 = w.get_meta("axis")
	var d := (global_position - w.global_position).dot(axis)
	_vault_from = global_position
	_vault_to = w.global_position - axis * signf(d) * 1.3
	_vault_to.y = _vault_from.y
	_vault_t = 0.0
	_col.disabled = true
	velocity = Vector3.ZERO
	noise_emitted.emit(global_position, VAULT_NOISE * noise_mult)


func _vault_step(delta: float) -> void:
	_vault_t += delta / VAULT_TIME
	var t := clampf(_vault_t, 0.0, 1.0)
	var ease_t := t * t * (3.0 - 2.0 * t)
	global_position = _vault_from.lerp(_vault_to, ease_t) + Vector3(0, 0.5 * sin(PI * t), 0)
	stance = Stance.IDLE
	prompt = ""
	if _vault_t >= 1.0:
		_vault_t = -1.0
		_col.disabled = false
		global_position = _vault_to
		velocity = Vector3.ZERO
		noise_emitted.emit(global_position, VAULT_NOISE * 0.6 * noise_mult)


## She has you. Control is lost: you spin toward her, are knocked to the floor and look up at her.
func begin_caught(by: Node3D) -> void:
	if is_hidden:
		_leave_locker()
	_vault_t = -1.0
	_col.disabled = false
	_caught_by = by
	_caught_t = 0.0
	_crouching = false
	flashlight.visible = true
	var layer := CanvasLayer.new()
	layer.layer = 100
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	add_child(layer)


func _caught_step(delta: float) -> void:
	_caught_t += delta
	var t := _caught_t
	var face := _caught_by.global_position + Vector3(0, 1.85, 0)
	var eye := head.global_position
	var flat := Vector3(face.x - eye.x, 0, face.z - eye.z)
	var yaw := atan2(-flat.x, -flat.z)
	rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, 10.0 * delta))
	# knocked backwards and down
	var fall := smoothstep(0.15, 0.9, t)
	var bounce := 0.04 * sin(clampf((t - 0.9) * 14.0, 0.0, 6.0)) * (1.0 - smoothstep(0.9, 1.4, t))
	head.position = Vector3(0, lerpf(EYE_STAND, 0.22, fall) + bounce, lerpf(0.0, 0.25, fall))
	var pitch := atan2(face.y - head.global_position.y, maxf(flat.length(), 0.3))
	head.rotation.x = lerpf(head.rotation.x, clampf(pitch, 0.0, 1.45) * fall, minf(1.0, 8.0 * delta))
	camera.rotation.z = lerpf(0.0, 0.32, fall) + sin(t * 41.0) * 0.012 * smoothstep(1.0, 2.5, t)
	camera.h_offset = randf_range(-1.0, 1.0) * 0.015 * smoothstep(0.8, 2.6, t)
	camera.v_offset = randf_range(-1.0, 1.0) * 0.015 * smoothstep(0.8, 2.6, t)
	camera.fov = lerpf(75.0, 92.0, smoothstep(0.1, 1.2, t))
	if t < 0.8:
		move_and_collide(-global_transform.basis.z * -1.2 * delta)   # shoved backwards
	flashlight.light_energy = 3.5 * (0.5 + 0.5 * sin(t * 37.0) * sin(t * 13.0)) if t > 0.4 else 3.5
	if _fade != null:
		_fade.color.a = smoothstep(2.2, 2.9, t)


func _enter_locker(l: Locker) -> void:
	_ghost_can_see(Vector3.ZERO)  # makes sure _ghost is looked up
	var witnessed: bool = _ghost != null and (_ghost.sees_player or _ghost.state == Ghost.State.HUNT)
	l.occupied = true
	_locker = l
	is_hidden = true
	_crouching = false
	flashlight.visible = false  # light would leak through the slats
	_col.disabled = true
	global_position = l.interior_position()
	global_position.y = 0.05
	rotation.y = l.global_rotation.y + PI
	_hide_yaw = rotation.y
	head.rotation = Vector3.ZERO
	_crack_t = 0.0
	_hide_eye = l.eye_y
	_always_peek = l.kind == "bed"
	head.position = Vector3(0, _hide_eye, CRACK_DEEP_Z)
	_lean = 0.0
	_raise = 0.0
	noise_emitted.emit(global_position, DOOR_NOISE)
	if _ghost != null:
		_ghost.on_player_hid(l, witnessed)


func _leave_locker() -> void:
	var l := _locker
	l.occupied = false
	_locker = null
	is_hidden = false
	_col.disabled = false
	global_position = l.global_position + l.global_transform.basis.z * l.exit_dist
	global_position.y = 0.05
	rotation.y = _hide_yaw
	_eye_base = EYE_STAND
	head.position = Vector3(0, EYE_STAND, 0)
	noise_emitted.emit(global_position, DOOR_NOISE)


## Peek around (Q/E) or over (Space) cover. Silent. Your head really moves out, but
## for a short grace window (set by difficulty) she cannot see it, so a brief look is free.
func _update_lean(delta: float) -> void:
	var want_lean := Input.get_axis("lean_left", "lean_right") * LEAN_DIST
	_lean = lerpf(_lean, _limit_lean(want_lean), 12.0 * delta)
	head.position.x = _lean
	head.rotation.z = -(_lean / LEAN_DIST) * deg_to_rad(LEAN_ROLL_DEG)

	var want_raise := 0.0
	if Input.is_action_pressed("peek_up"):
		want_raise = RAISE_DIST if _crouching else RAISE_STAND
	_raise = lerpf(_raise, _limit_raise(want_raise), 12.0 * delta)
	head.position.y = _eye_base + _raise

	var max_grace := Difficulty.value("peek_grace")
	var intent := absf(want_lean) > 0.01 or want_raise > 0.01
	# Grace is only spent while she could actually see the head you are exposing:
	# facing you, in range, with a clear line. Peeking when she isn't looking is free.
	var exposed_head := global_position \
		+ global_transform.basis.x * _limit_lean(want_lean) \
		+ Vector3(0, _eye_base + _limit_raise(want_raise), 0)
	peek_watched = intent and _ghost_can_see(exposed_head)
	if peek_watched:
		if not _prev_intent:
			_grace -= max_grace * PEEK_MIN_COST_FRAC  # no free flicks
		_grace -= delta
		_since_used = 0.0
	else:
		_since_used += delta
		# Refill only after a cooldown, and slowly, so tapping Space cannot recharge it.
		if _since_used > Difficulty.value("peek_cooldown"):
			_grace += delta * max_grace / GRACE_REGEN_TIME
	_grace = clampf(_grace, 0.0, max_grace)
	_prev_intent = intent


func _ghost_can_see(point: Vector3) -> bool:
	if _ghost == null or not is_instance_valid(_ghost):
		_ghost = get_tree().get_first_node_in_group("ghost")
		if _ghost == null:
			return false
	return _ghost.can_see_point(point)


func is_peeking() -> bool:
	return absf(_lean) > 0.08 or _raise > 0.08


## While true, a peeking head cannot be seen. When the grace is spent, it can.
func peek_protected() -> bool:
	return is_peeking() and _grace > 0.0


func peek_grace_left() -> float:
	return _grace


func peek_grace_max() -> float:
	return Difficulty.value("peek_grace")


## Where your head would be if you were not peeking.
func base_eye_position() -> Vector3:
	return global_position + Vector3(0, _eye_base, 0)


func _limit_raise(want: float) -> float:
	if want < 0.01:
		return 0.0
	var origin := global_position + Vector3(0, _eye_base, 0)
	var q := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.UP * (want + 0.2), 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return want
	return minf(want, maxf(0.0, origin.distance_to(hit.position) - 0.2))


## Stop the head before it pokes into a wall.
func _limit_lean(want: float) -> float:
	if absf(want) < 0.01:
		return 0.0
	var dir := signf(want)
	var origin := global_position + Vector3(0, head.position.y, 0)
	var target := origin + global_transform.basis.x * dir * (absf(want) + 0.25)
	var q := PhysicsRayQueryParameters3D.create(origin, target, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return want
	var room := maxf(0.0, origin.distance_to(hit.position) - 0.25)
	return dir * minf(absf(want), room)


func _emit_noise(delta: float) -> void:
	var radius := current_noise_radius()
	if radius <= 0.0:
		_noise_timer = 0.0
		return
	# Footstep cadence: faster steps when running.
	_noise_timer -= delta
	if _noise_timer <= 0.0:
		_noise_timer = 0.35 if stance == Stance.RUN else 0.55
		_play_step()
		noise_emitted.emit(global_position, radius)


## Points on the body a watcher can see. Crouched, you are small: head and chest only.
## Standing, legs count too, so a low crate hides your legs but not your head.
func body_points() -> Array[Vector3]:
	if is_hidden:
		# Deep inside: unseen. With your eye at the cracks, that eye can be seen.
		var none: Array[Vector3] = []
		if peeking_out():
			none.append(eye_position())
		return none
	var pts: Array[Vector3] = [base_eye_position() if peek_protected() else eye_position()]
	if _crouching:
		pts.append(global_position + Vector3(0, 0.45, 0))
	else:
		pts.append(global_position + Vector3(0, 0.9, 0))
		pts.append(global_position + Vector3(0, 0.3, 0))
	return pts


## She is near this locker and looking toward it: peeking would be suicide, so it is refused.
func _ghost_watching_locker() -> bool:
	_ghost_can_see(Vector3.ZERO)  # makes sure _ghost is looked up
	if _ghost == null or _locker == null or not _ghost.active:
		return false
	var to: Vector3 = _locker.global_position - _ghost.global_position
	to.y = 0.0
	if to.length() > PEEK_BLOCK_RANGE:
		return false
	if to.length() < 1.0:
		return true
	var fwd: Vector3 = -_ghost.global_transform.basis.z
	return rad_to_deg(fwd.angle_to(to)) < 75.0


## In a locker with your eye up at the cracks (visible to her, if she is near and facing you).
func peeking_out() -> bool:
	return is_hidden and _crack_t > 0.5


func is_crouching() -> bool:
	return _crouching


func current_noise_radius() -> float:
	return NOISE_RADIUS[stance] * noise_mult


func eye_position() -> Vector3:
	return head.global_position


func _register_inputs() -> void:
	_bind("move_forward", KEY_W)
	_bind("move_back", KEY_S)
	_bind("move_left", KEY_A)
	_bind("move_right", KEY_D)
	_bind("run", KEY_SHIFT)
	_bind("crouch", KEY_C)
	_bind("toggle_flashlight", KEY_F)
	_bind("lean_left", KEY_Q)
	_bind("lean_right", KEY_E)
	_bind("peek_up", KEY_SPACE)
	_bind("hold_breath", KEY_SPACE)
	_bind("locker_peek", KEY_Q)
	_bind_mouse("interact", MOUSE_BUTTON_LEFT)


func _bind(action: StringName, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _bind_mouse(action: StringName, button: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
