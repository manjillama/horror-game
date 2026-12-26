class_name GhostUncanny
extends SkeletonModifier3D
## Things that are almost right: the head rests at a wrong angle, one shoulder sags,
## the fingers curl unevenly, and every few seconds the head jerks and settles in a way no neck should.

var tilt := deg_to_rad(13.0)
var _t := 0.0
var _next := 2.5
var _snap := 0.0
var _snap_dir := 1.0
var _fing := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var dt := get_process_delta_time()
	_t += dt
	if _t >= _next:
		_t = 0.0
		_next = _rng.randf_range(2.5, 6.5)
		_snap = 1.0
		_snap_dir = -1.0 if _rng.randf() < 0.5 else 1.0
	_snap = max(0.0, _snap - dt * 2.2)
	var jerk := _snap * _snap_dir

	# neck tips her head to the side (roll about the model's forward axis), plus the jerk and a slow wrong sway
	var roll := tilt + deg_to_rad(9.0) * jerk + deg_to_rad(2.5) * sin(Time.get_ticks_msec() * 0.0011)
	_rot(sk, "neck_01", Basis(Vector3(0, 0, 1), roll * 0.6))
	_rot(sk, "head", Basis(Vector3(0, 0, 1), roll * 0.5) * Basis(Vector3(0, 1, 0), deg_to_rad(6.0) * jerk))
	# one shoulder sags
	_rot(sk, "clavicle_r", Basis(Vector3(0, 0, 1), deg_to_rad(7.0)))
	# fingers: uneven, a few hooked far too much
	if _fing.is_empty():
		for n in sk.get_bone_count():
			var nm := sk.get_bone_name(n)
			if "_01_" in nm or "_02_" in nm or "_03_" in nm:
				_fing[n] = _rng.randf_range(-0.2, 0.75) if not nm.begins_with("thumb") else _rng.randf_range(-0.1, 0.3)
	for n in _fing:
		var q := sk.get_bone_pose_rotation(n)
		sk.set_bone_pose_rotation(n, q * Quaternion(Vector3.RIGHT, _fing[n]))


func _rot(sk: Skeleton3D, bone: String, extra_global: Basis) -> void:
	var i := sk.find_bone(bone)
	if i < 0:
		return
	var g := sk.get_bone_global_pose(i)
	g.basis = extra_global * g.basis
	sk.set_bone_global_pose(i, g)
