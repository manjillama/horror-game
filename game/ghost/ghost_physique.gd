class_name GhostPhysique
extends SkeletonModifier3D
## Reshapes her body on top of the animation: thinner, longer limbs, gaunt torso, long neck.
## `want` maps bone names to the EFFECTIVE scale each bone should end up with (x/z thickness, y length).
## The bone-local scale is want / parent's want, so scaling an upper arm does not thin the forearm twice.

# group -> Vector3(thickness_x, length_y, thickness_z)
const PRESETS := {
	"none": {},
	# thin and a bit too long
	"lanky": {"pelvis": Vector3(0.82, 1.0, 0.8), "spine": Vector3(0.78, 1.1, 0.72), "clavicle": Vector3(1.0, 1.1, 1.0),
		"upperarm": Vector3(0.72, 1.22, 0.72), "lowerarm": Vector3(0.7, 1.25, 0.7), "hand": Vector3(0.85, 1.3, 0.85), "finger": Vector3(0.8, 1.35, 0.8),
		"neck": Vector3(0.7, 1.5, 0.7), "head": Vector3(0.96, 1.0, 0.96),
		"thigh": Vector3(0.74, 1.18, 0.74), "calf": Vector3(0.72, 1.2, 0.72), "foot": Vector3(0.8, 1.05, 0.8)},
	# barely-there: the original body, a touch thinner and longer, like something starved but still human
	"gaunt": {"pelvis": Vector3(0.92, 1.0, 0.9), "spine": Vector3(0.88, 1.04, 0.84), "clavicle": Vector3(1.0, 1.04, 1.0),
		"upperarm": Vector3(0.86, 1.0, 0.86), "lowerarm": Vector3(0.84, 1.0, 0.84), "hand": Vector3(0.95, 1.0, 0.95), "finger": Vector3(0.9, 1.08, 0.9),
		"neck": Vector3(0.85, 1.2, 0.85), "head": Vector3(1.0, 1.0, 1.0),
		"thigh": Vector3(0.88, 1.05, 0.88), "calf": Vector3(0.86, 1.06, 0.86), "foot": Vector3(0.95, 1.0, 0.95)},
	# starved: wasted torso, stick limbs, big knuckles
	"emaciated": {"pelvis": Vector3(0.7, 0.95, 0.65), "spine": Vector3(0.68, 1.12, 0.6), "clavicle": Vector3(1.0, 1.15, 1.0),
		"upperarm": Vector3(0.58, 1.2, 0.58), "lowerarm": Vector3(0.55, 1.25, 0.55), "hand": Vector3(0.8, 1.35, 0.8), "finger": Vector3(0.7, 1.45, 0.7),
		"neck": Vector3(0.58, 1.6, 0.58), "head": Vector3(0.94, 1.0, 0.94),
		"thigh": Vector3(0.6, 1.16, 0.6), "calf": Vector3(0.56, 1.18, 0.56), "foot": Vector3(0.75, 1.05, 0.75)},
	# wrong proportions: arms to the knees, spider fingers, swan neck
	"stretched": {"pelvis": Vector3(0.74, 1.0, 0.7), "spine": Vector3(0.7, 1.2, 0.62), "clavicle": Vector3(1.0, 1.2, 1.0),
		"upperarm": Vector3(0.6, 1.55, 0.6), "lowerarm": Vector3(0.55, 1.6, 0.55), "hand": Vector3(0.8, 1.5, 0.8), "finger": Vector3(0.65, 1.7, 0.65),
		"neck": Vector3(0.55, 2.0, 0.55), "head": Vector3(0.92, 1.0, 0.92),
		"thigh": Vector3(0.62, 1.25, 0.62), "calf": Vector3(0.58, 1.28, 0.58), "foot": Vector3(0.75, 1.1, 0.75)},
}

var preset := "none"
var _want := {}      # bone idx -> Vector3
var _lift := 0.0
var _pelvis := -1
var _ready_done := false


static func group_of(bone: String) -> String:
	if bone == "pelvis": return "pelvis"
	if bone.begins_with("spine"): return "spine"
	if bone.begins_with("clavicle"): return "clavicle"
	if bone.begins_with("upperarm"): return "upperarm"
	if bone.begins_with("lowerarm"): return "lowerarm"
	if bone.begins_with("hand"): return "hand"
	if bone.begins_with("thumb") or bone.begins_with("index") or bone.begins_with("middle") or bone.begins_with("ring") or bone.begins_with("pinky"): return "finger"
	if bone.begins_with("neck"): return "neck"
	if bone == "head": return "head"
	if bone.begins_with("thigh"): return "thigh"
	if bone.begins_with("calf"): return "calf"
	if bone.begins_with("foot") or bone.begins_with("ball"): return "foot"
	return ""


## effective scale of a bone under a preset (used by the claw code too)
static func scale_of(preset_name: String, bone: String) -> Vector3:
	var p: Dictionary = PRESETS.get(preset_name, {})
	return p.get(group_of(bone), Vector3.ONE)


func _setup(sk: Skeleton3D) -> void:
	_want.clear()
	var p: Dictionary = PRESETS.get(preset, {})
	for i in sk.get_bone_count():
		var g := group_of(sk.get_bone_name(i))
		_want[i] = p.get(g, Vector3.ONE)
	_pelvis = sk.find_bone("pelvis")
	var foot := sk.find_bone("foot_l")
	var leg: Vector3 = p.get("thigh", Vector3.ONE)
	var calf: Vector3 = p.get("calf", Vector3.ONE)
	# keep the feet on the floor: the legs grew, so the pelvis rises by the extra length
	var thigh_i := sk.find_bone("thigh_l")
	var calf_i := sk.find_bone("calf_l")
	var lt := sk.get_bone_rest(calf_i).origin.length()
	var lc := sk.get_bone_rest(foot).origin.length()
	var fo: Vector3 = p.get("foot", Vector3.ONE)
	_lift = lt * (leg.y - 1.0) + lc * (calf.y - 1.0) + 0.0
	_ready_done = true


func _process_modification() -> void:
	if preset == "none":
		return
	var sk := get_skeleton()
	if sk == null:
		return
	if not _ready_done:
		_setup(sk)
	for i in sk.get_bone_count():
		var w: Vector3 = _want[i]
		var par := sk.get_bone_parent(i)
		var pw: Vector3 = _want[par] if par >= 0 else Vector3.ONE
		if w == Vector3.ONE and pw == Vector3.ONE:
			continue
		sk.set_bone_pose_scale(i, Vector3(w.x / pw.x, w.y / pw.y, w.z / pw.z))
	if _pelvis >= 0 and _lift != 0.0:
		var g := sk.get_bone_global_pose(_pelvis)
		g.origin.y += _lift
		sk.set_bone_global_pose(_pelvis, g)
