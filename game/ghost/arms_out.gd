class_name ArmsOut
extends SkeletonModifier3D
## Procedural "reach": swings both arms out straight in front of her, on top of whatever animation plays.
## amount 0 = off, 1 = fully outstretched. `forward` is the direction she faces, in world space.

var amount := 0.0
var forward := Vector3.FORWARD
var lift := 0.18
var _bones := {}


func _process_modification() -> void:
	if amount <= 0.001:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	if _bones.is_empty():
		for n in ["upperarm_l", "lowerarm_l", "upperarm_r", "lowerarm_r"]:
			_bones[n] = sk.find_bone(n)
	var f := (sk.global_transform.affine_inverse().basis * forward).normalized()
	var want := (f + Vector3.UP * lift).normalized()
	for n in ["upperarm_l", "lowerarm_l", "upperarm_r", "lowerarm_r"]:
		var i: int = _bones[n]
		if i < 0:
			continue
		var g := sk.get_bone_global_pose(i)
		var cur := g.basis.y.normalized()
		var dq := Quaternion(cur, want)
		var target := Basis(dq) * g.basis
		var blended := g.basis.orthonormalized().slerp(target.orthonormalized(), amount)
		sk.set_bone_global_pose(i, Transform3D(blended.scaled(g.basis.get_scale()), g.origin))
