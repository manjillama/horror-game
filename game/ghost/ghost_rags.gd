class_name GhostRags
extends RefCounted
## Grave-wrap detail for the wraith look: ragged cloth strips hanging from forearms, neck and ankles,
## and the clothing dulled/dirtied so it no longer looks new.

static func _strip(length: float, w0: float, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 8
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for i in n + 1:
		var t := float(i) / n
		var w := w0 * (1.0 - 0.55 * t) * rng.randf_range(0.7, 1.25)
		var sway := Vector3(sin(t * 3.0 + seed_v) * 0.02 * t, t * length, cos(t * 2.0 + seed_v) * 0.03 * t)
		var l := sway + Vector3(-w, 0, 0)
		var r := sway + Vector3(w, 0, 0)
		if i == n:   # ragged point
			l = sway + Vector3(-w * 0.2, 0.0, 0)
			r = sway + Vector3(w * 0.2, -0.04, 0)
		if i > 0:
			st.add_vertex(prev_l); st.add_vertex(prev_r); st.add_vertex(l)
			st.add_vertex(prev_r); st.add_vertex(r); st.add_vertex(l)
		prev_l = l
		prev_r = r
	st.generate_normals()
	return st.commit()


static func apply(model: Node) -> void:
	var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.17, 0.15, 0.13)
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var k := 0
	for side in ["l", "r"]:
		for spec in [["lowerarm", 0.10, 0.17, 3], ["upperarm", 0.10, 0.22, 2], ["calf", 0.16, 0.22, 2]]:
			var bn := "%s_%s" % [spec[0], side]
			if sk.find_bone(bn) < 0:
				continue
			var ba := BoneAttachment3D.new()
			ba.bone_name = bn
			sk.add_child(ba)
			for j in int(spec[3]):
				k += 1
				var mi := MeshInstance3D.new()
				mi.mesh = _strip(spec[2] * (0.8 + 0.1 * j), 0.022 + 0.008 * j, k)
				# wound around the limb at a random angle, hanging along the bone toward the hand/foot
				var a: float = TAU * j / float(spec[3]) + k
				mi.position = Vector3(cos(a) * 0.04, spec[1] + 0.05 * j, sin(a) * 0.04)
				mi.rotation = Vector3(0.1 * j, a, 0.12)
				mi.material_override = mat
				ba.add_child(mi)
	# rot the clothing so it looks buried, not new
	var cloth := load("res://ghost/ghost_cloth.gdshader") as Shader
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name).to_lower()
		if "sari" in n or "blouse" in n:
			var src := (mi as MeshInstance3D).get_active_material(0) as BaseMaterial3D
			var m := ShaderMaterial.new()
			m.shader = cloth
			if src and src.albedo_texture:
				m.set_shader_parameter("albedo_tex", src.albedo_texture)
			if "blouse" in n:
				m.set_shader_parameter("hem_y", 0.0)
				m.set_shader_parameter("border_y", -5.0)
				m.set_shader_parameter("holes", 0.7)
			(mi as MeshInstance3D).material_override = m
