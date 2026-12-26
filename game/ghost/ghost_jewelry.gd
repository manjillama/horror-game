class_name GhostJewelry
extends RefCounted
## Tarnished ceremonial jewellery added on top of the model's own: waist chain with hanging coins,
## stacked bangles, heavy armlets, beaded collar, ankle bells and toe rings. All bone-parented.

static func _mat(col: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	return m


static func _attach(sk: Skeleton3D, bone: String) -> BoneAttachment3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	sk.add_child(ba)
	return ba


static func _torus(parent: Node3D, xf: Transform3D, r: float, tube: float, mat: Material, squash := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = max(r - tube, 0.001)
	t.outer_radius = r + tube
	t.rings = 20
	t.ring_segments = 8
	mi.mesh = t
	mi.transform = xf * Transform3D(Basis.from_scale(squash), Vector3.ZERO)
	mi.material_override = mat
	parent.add_child(mi)


static func _bead(parent: Node3D, pos: Vector3, r: float, mat: Material, stretch := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 8
	s.rings = 4
	mi.mesh = s
	mi.position = pos
	mi.scale = stretch
	mi.material_override = mat
	parent.add_child(mi)


## model-space rest transform -> bone-local
static func _local(sk: Skeleton3D, bone: int, model_xf: Transform3D) -> Transform3D:
	return sk.get_bone_global_rest(bone).affine_inverse() * model_xf


static func apply(model: Node) -> void:
	var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return
	var brass := _mat(Color(0.36, 0.26, 0.09), 0.85, 0.5)
	var silver := _mat(Color(0.34, 0.34, 0.33), 0.9, 0.45)
	var lac := _mat(Color(0.30, 0.03, 0.03), 0.1, 0.4)
	var bead := _mat(Color(0.09, 0.07, 0.06), 0.1, 0.5)
	var bone_c := _mat(Color(0.55, 0.5, 0.4), 0.0, 0.7)

	# --- waist chain with hanging coins and bells (over the sari) ---
	var pel := sk.find_bone("pelvis")
	var wa := _attach(sk, "pelvis")
	var wx := _local(sk, pel, Transform3D(Basis.IDENTITY, Vector3(0, 1.075, 0.0)))
	_torus(wa, wx, 0.15, 0.008, brass, Vector3(1.0, 1.0, 0.8))
	_torus(wa, _local(sk, pel, Transform3D(Basis.IDENTITY, Vector3(0, 1.045, 0.0))), 0.16, 0.006, silver, Vector3(1.0, 1.0, 0.8))
	for k in 14:
		var a := TAU * k / 14.0
		var p := Vector3(cos(a) * 0.15, 1.075, sin(a) * 0.15 * 0.8)
		var drop := 0.05 + 0.045 * fmod(k * 0.37, 1.0)
		var xf := _local(sk, pel, Transform3D(Basis.IDENTITY, p))
		# chain link
		_bead(wa, xf.origin + xf.basis * Vector3(0, -drop * 0.5, 0), 0.0025, brass, Vector3(1, drop / 0.005, 1))
		# coin / bell
		_bead(wa, xf.origin + xf.basis * Vector3(0, -drop, 0), 0.011, brass if k % 2 == 0 else silver, Vector3(1, 1.0, 0.45))

	# --- collar and layered necklaces, around the neck/shoulders ---
	var nk := sk.find_bone("neck_01")
	var na := _attach(sk, "neck_01")
	var ang := Basis(Vector3.RIGHT, deg_to_rad(18))
	_torus(na, _local(sk, nk, Transform3D(ang, Vector3(0, 1.595, 0.19))), 0.062, 0.007, silver, Vector3(1, 1, 1))
	for i in 3:
		_torus(na, _local(sk, nk, Transform3D(ang, Vector3(0, 1.55 - i * 0.03, 0.2 - i * 0.012))), 0.105 + i * 0.022, 0.0045, bead if i != 1 else lac, Vector3(1, 1, 0.9))
	# tarnished pendant plate hanging at the throat
	_bead(na, _local(sk, nk, Transform3D(Basis.IDENTITY, Vector3(0, 1.46, 0.27))).origin, 0.022, brass, Vector3(1, 1.4, 0.35))

	for side in ["l", "r"]:
		# --- stacked bangles near the wrist ---
		var lw := sk.find_bone("lowerarm_" + side)
		var blen := sk.get_bone_rest(sk.find_bone("hand_" + side)).origin.length()
		var la := _attach(sk, "lowerarm_" + side)
		for j in 9:
			var t := 0.62 + 0.035 * j
			var mat: Material = lac if j % 3 == 1 else (brass if j % 3 == 0 else silver)
			_torus(la, Transform3D(Basis.IDENTITY, Vector3(0, blen * t, 0)), 0.03 - 0.0009 * j, 0.0042, mat)
		# --- heavy armlet with a hanging charm ---
		var ua := _attach(sk, "upperarm_" + side)
		var ulen := sk.get_bone_rest(lw).origin.length()
		_torus(ua, Transform3D(Basis.IDENTITY, Vector3(0, ulen * 0.34, 0)), 0.046, 0.011, brass)
		_torus(ua, Transform3D(Basis.IDENTITY, Vector3(0, ulen * 0.40, 0)), 0.044, 0.004, silver)
		_bead(ua, Vector3(0.0, ulen * 0.34 - 0.07, 0.047), 0.014, brass, Vector3(1, 1.5, 0.5))
		# --- anklets with bells, toe rings ---
		var ca := _attach(sk, "calf_" + side)
		var clen := sk.get_bone_rest(sk.find_bone("foot_" + side)).origin.length()
		for j in 4:
			_torus(ca, Transform3D(Basis.IDENTITY, Vector3(0, clen * (0.83 + 0.04 * j), 0)), 0.035 - 0.001 * j, 0.0045, silver if j % 2 == 0 else brass)
		for k in 8:
			var a2 := TAU * k / 8.0
			_bead(ca, Vector3(cos(a2) * 0.036, clen * 0.80, sin(a2) * 0.036), 0.0085, brass)
		var ba := _attach(sk, "ball_" + side)
		_torus(ba, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.025, 0)), 0.014, 0.0035, silver)


## the eyes burn pale through the hair
static func eyes(model: Node) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).to_lower().begins_with("kichkandi_eyes"):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.85, 0.88, 0.8)
			m.emission_enabled = true
			m.emission = Color(0.75, 0.85, 0.7)
			m.emission_energy_multiplier = 1.4
			(mi as MeshInstance3D).material_override = m
