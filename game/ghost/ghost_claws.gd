class_name GhostClaws
extends RefCounted
## Long curved dark claws on every fingertip (and optionally toes), parented to the skeleton bones.

const STYLES := {
	"none": {},
	# yellowed-black talons, medium
	"talon": {"len": 0.11, "rad": 0.0065, "curl": 0.55, "col": Color(0.09, 0.07, 0.05), "rough": 0.35},
	# wraith: long, dark, hooked, a little longer than a human could grow
	"wraith": {"len": 0.115, "rad": 0.005, "curl": 0.7, "col": Color(0.2, 0.16, 0.1), "rough": 0.3},
	# long black needles
	"needle": {"len": 0.18, "rad": 0.005, "curl": 0.35, "col": Color(0.02, 0.02, 0.025), "rough": 0.25},
	# bone-white splintered hooks
	"bone": {"len": 0.15, "rad": 0.006, "curl": 0.8, "col": Color(0.62, 0.58, 0.48), "rough": 0.5},
}
const TIPS := ["index_03", "middle_03", "ring_03", "pinky_03", "thumb_03"]


static func _claw_mesh(length: float, rad: float, curl: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 9
	var sides := 6
	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	for r in rings + 1:
		var t := float(r) / rings
		# curves toward -Z (the palm side in the bone's frame) and thins to a point
		pts.append(Vector3(0, t * length * (1.0 - 0.25 * t * curl), -curl * length * t * t * 0.6))
		radii.append(rad * pow(1.0 - t, 0.75) + 0.0004)
	for r in rings:
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var v := func(ri: int, a: float) -> Vector3:
				return pts[ri] + Vector3(cos(a), 0, sin(a)) * radii[ri] * Vector3(1.0, 1.0, 0.8)
			var p00: Vector3 = v.call(r, a0)
			var p01: Vector3 = v.call(r, a1)
			var p10: Vector3 = v.call(r + 1, a0)
			var p11: Vector3 = v.call(r + 1, a1)
			st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p01)
			st.add_vertex(p01); st.add_vertex(p10); st.add_vertex(p11)
	st.generate_normals()
	st.set_material(mat)
	return st.commit()


static func apply(model: Node, style: String, physique: String = "none") -> void:
	if not STYLES.has(style) or style == "none":
		return
	var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return
	var d: Dictionary = STYLES[style]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = d["col"]
	mat.roughness = d["rough"]
	mat.metallic_specular = 0.7
	for side in ["l", "r"]:
		for tip in TIPS:
			var bn := "%s_%s" % [tip, side]
			var bi := sk.find_bone(bn)
			if bi < 0:
				continue
			var blen := sk.get_bone_rest(bi).origin.length()
			var ba := BoneAttachment3D.new()
			ba.bone_name = bn
			sk.add_child(ba)
			var mi := MeshInstance3D.new()
			var k: float = 0.8 if tip == "thumb_03" else 1.0
			var sc := GhostPhysique.scale_of(physique, bn)
			mi.mesh = _claw_mesh(d["len"] * k, d["rad"], d["curl"], mat)
			mi.position = Vector3(0, 0.0, 0) # set below
			# cancel the finger's own non-uniform scale so the claw keeps its shape
			mi.scale = Vector3(1.0 / sc.x, 1.0 / sc.y, 1.0 / sc.z)
			# start inside the fingertip, about 60% along the last bone
			var start := get_start(sk, bi)
			mi.position = Vector3(0, start * 0.6 / sc.y, 0)
			ba.add_child(mi)


static func get_start(sk: Skeleton3D, bi: int) -> float:
	# last finger bones have no child; their rest origin length is the previous phalanx, so use a fixed tip length
	return 0.05
