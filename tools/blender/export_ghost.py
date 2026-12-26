"""Exports the realistic ghost to Godot: game/assets/ghost/kichkandi.glb
Builds her with make_ghost_real.py (everything above its preview section), then:
  - bakes the posed (hunched) body/clothes into the rig as its REST pose,
  - bakes procedural materials to textures, lightens the hair, weights everything to bones,
  - keys idle / walk / run / search animations, exports a single glb.
Run: /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/export_ghost.py
"""
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "game", "assets", "ghost")
os.makedirs(OUT, exist_ok=True)
import tempfile
TEXDIR = os.path.join(tempfile.gettempdir(), "ghost_bake")
os.makedirs(TEXDIR, exist_ok=True)

_src = open(os.path.join(HERE, "make_ghost_real.py")).read().split(
    "# ---------------------------------------------------------------- preview")[0]
exec(compile(_src, "make_ghost_real.py", "exec"))

from mathutils.kdtree import KDTree

sc = bpy.context.scene
BONES = set(b.name for b in rig.data.bones)

# ---------------------------------------------------------------- 1. freeze the pose into plain meshes
kd_src = baked(body, "tmp_weight_src")      # posed body vertices + their bone weights (before the rest pose changes)
body_f = baked(body, "Kichkandi.body")
eyes_f = baked(parts["Eyes"], "Kichkandi.eyes")
sari_f = baked(parts["Sari"], "Kichkandi.sari")
blouse_f = baked(parts["Blouse"], "Kichkandi.blouse")
shawl_f = baked(parts["Pallu"], "Kichkandi.shawl")
# hair: halve the points per strand, then to a mesh
hc = parts["Hair"].data
cd2 = bpy.data.curves.new("hair2", "CURVE")
cd2.dimensions = "3D"
cd2.bevel_depth = hc.bevel_depth
cd2.bevel_resolution = 0
for spl in hc.splines:
    pts = list(spl.points)
    idx = list(range(0, len(pts), 2))
    if idx[-1] != len(pts) - 1:
        idx.append(len(pts) - 1)
    ns = cd2.splines.new("POLY")
    ns.points.add(len(idx) - 1)
    for j, i in enumerate(idx):
        ns.points[j].co = pts[i].co
        ns.points[j].radius = pts[i].radius
hair_f = bpy.data.objects.new("Kichkandi.hair", cd2)
bpy.context.collection.objects.link(hair_f)
bpy.ops.object.select_all(action="DESELECT")
hair_f.select_set(True)
bpy.context.view_layer.objects.active = hair_f
bpy.ops.object.convert(target="MESH")
hair_f = bpy.context.active_object
hair_f.data.materials.clear()
hm2 = bpy.data.materials.new("hair")
hm2.use_nodes = True
hm2.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.012, 0.011, 0.013, 1)
hm2.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.4
hair_f.data.materials.append(hm2)

# jewellery: group the pieces by the bone they belong to, join each group into one mesh
def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(1e-9, ab.length_squared)))
    return (p - (a + ab * t)).length


jew_by_bone = {}
for o in parts["Jewellery"]:
    c = o.matrix_world @ (sum((V(v) for v in o.bound_box), V()) / 8)
    best = None
    for pb in rig.pose.bones:
        if pb.name in ("Root",) or "_01_" in pb.name or "_02_" in pb.name or "_03_" in pb.name or pb.name.startswith(("ball", "thumb")):
            continue
        a, b = rig.matrix_world @ pb.head, rig.matrix_world @ pb.tail
        d = seg_dist(c, a, b)
        if best is None or d < best[0]:
            best = (d, pb.name)
    jew_by_bone.setdefault(best[1], []).append(o)
jewel_meshes = []
for bn, objs in jew_by_bone.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    j = bpy.context.active_object
    j.name = "Kichkandi.jewel." + bn
    vg = j.vertex_groups.new(name=bn)
    vg.add(list(range(len(j.data.vertices))), 1.0, "REPLACE")
    jewel_meshes.append(j)

# ---------------------------------------------------------------- 2. pose -> rest pose
for o in list(bpy.data.objects):
    if o.type == "MESH" and o not in [body_f, eyes_f, sari_f, blouse_f, shawl_f, hair_f, kd_src] + jewel_meshes:
        bpy.data.objects.remove(o)
for o in list(bpy.data.objects):
    if o.type == "CURVE":
        bpy.data.objects.remove(o)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="POSE")
bpy.ops.pose.select_all(action="SELECT")
bpy.ops.pose.armature_apply(selected=False)
bpy.ops.object.mode_set(mode="OBJECT")
bpy.context.view_layer.update()
for pb in rig.pose.bones:
    pb.rotation_mode = "QUATERNION"

# ---------------------------------------------------------------- 3. weights for everything that has none
kd = KDTree(len(kd_src.data.vertices))
for v in kd_src.data.vertices:
    kd.insert(kd_src.matrix_world @ v.co, v.index)
kd.balance()
src_names = {g.index: g.name for g in kd_src.vertex_groups}


def vweights(v):
    return [(src_names[g.group], g.weight) for g in v.groups if src_names.get(g.group) in BONES and g.weight > 0.01]


def copy_nearest(obj, override=None):
    names = {}
    for v in obj.data.vertices:
        co = obj.matrix_world @ v.co
        w = override(v, co) if override else None
        if w is None:
            _c, idx, _d = kd.find(co)
            w = vweights(kd_src.data.vertices[idx])
        for n, wt in w:
            if n not in names:
                names[n] = obj.vertex_groups.new(name=n)
            names[n].add([v.index], wt, "REPLACE")


hb = rig.pose.bones["head"]
head_z = (rig.matrix_world @ hb.head).z


def hair_w(v, co):
    f = max(0.0, min(1.0, (head_z + 0.2 - co.z) / 0.8))
    return [("head", 1.0 - f), ("spine_03", f)] if f < 1.0 else [("spine_03", 1.0)]


def shawl_w(v, co):
    return None


copy_nearest(sari_f)
copy_nearest(blouse_f)
copy_nearest(hair_f, hair_w)
# shawl: fitted part follows the body, the free end rides the upper back (the game flutters it)
fw_vals = {}
for loop in shawl_f.data.loops:
    pass
ca = shawl_f.data.color_attributes.get("float")
fvals = [ca.data[i].color[0] for i in range(len(shawl_f.data.vertices))] if ca else [0.0] * len(shawl_f.data.vertices)
copy_nearest(shawl_f, lambda v, co: [("spine_03", 1.0)] if fvals[v.index] > 0.55 else None)
bpy.data.objects.remove(kd_src)

ALL = [body_f, eyes_f, sari_f, blouse_f, shawl_f, hair_f] + jewel_meshes
for o in ALL:
    for md in list(o.modifiers):
        o.modifiers.remove(md)
    am = o.modifiers.new("Armature", "ARMATURE")
    am.object = rig
    o.parent = rig
    o.matrix_parent_inverse = rig.matrix_world.inverted()
for o in (body_f, eyes_f, sari_f, blouse_f, shawl_f, hair_f):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="BONE_DEFORM" if False else "ALL", lock_active=False)

# ---------------------------------------------------------------- 4. bake procedural materials into textures
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 1
sc.cycles.use_denoising = False
sc.render.bake.margin = 6


def unwrap(o):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.01)
    bpy.ops.object.mode_set(mode="OBJECT")


def bake_color(o, name, size, rough, backface=False, metallic=0.0):
    img = bpy.data.images.new(name, size, size)
    img.filepath_raw = os.path.join(TEXDIR, name + ".png")
    img.file_format = "PNG"
    for m in o.data.materials:
        nt = m.node_tree
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        nt.nodes.active = n
        n.select = True
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    # bake only into the first UV map
    o.data.uv_layers.active_index = 0
    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, use_clear=True)
    img.save()
    nm = bpy.data.materials.new(name)
    nm.use_nodes = True
    nt = nm.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = img
    nt.links.new(tx.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    nm.use_backface_culling = backface
    o.data.materials.clear()
    o.data.materials.append(nm)
    for pl in o.data.polygons:
        pl.material_index = 0


for o in (sari_f, blouse_f):
    unwrap(o)
unwrap(shawl_f)

bake_color(body_f, "ghost_body", 2048, 0.55)
bake_color(eyes_f, "ghost_eyes", 512, 0.25)
bake_color(sari_f, "ghost_sari", 1024, 1.0)
bake_color(blouse_f, "ghost_blouse", 512, 1.0)
bake_color(shawl_f, "ghost_shawl", 1024, 1.0)

# second UV channel carries the flutter amount (0 fitted .. 1 free) for the shader; must come after the real UVs
uv2 = shawl_f.data.uv_layers.new(name="flutter")
for li, loop in enumerate(shawl_f.data.loops):
    uv2.data[li].uv = (fvals[loop.vertex_index], 0.0)
print("SHAWL UVS", [u.name for u in shawl_f.data.uv_layers])

# ---------------------------------------------------------------- 5. animations
sc.render.fps = 30


def reset_pose():
    for pb in rig.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
        pb.scale = (1, 1, 1)
    bpy.context.view_layer.update()


def tanh(x):
    return math.tanh(x)


def build_walk(ph, amp, fast):
    A, K, B = (20, 32, 7) if not fast else (40, 70, 24)
    pose_rot("spine_01", (0, 0, 1), (4 if not fast else 8) * math.sin(ph))
    pose_rot("spine_02", (1, 0, 0), 0 if not fast else 10)
    pose_rot("spine_03", (0, 0, 1), -(5 if not fast else 10) * math.sin(ph))
    for s, off in (("l", 0.0), ("r", math.pi)):
        p = ph + off
        pose_rot("thigh_" + s, (1, 0, 0), -A * math.sin(p))
        pose_rot("calf_" + s, (1, 0, 0), K * max(0.0, math.cos(p)))
        pose_rot("upperarm_" + s, (1, 0, 0), B * math.sin(p))
        pose_rot("lowerarm_" + s, (1, 0, 0), (6 if not fast else 25) * max(0.0, -math.sin(p)))
    # uneven, twitchy head: a slow sway with a sudden jerk once per cycle
    pose_rot("neck_01", (0, 0, 1), 5 * math.sin(ph) + (9 * tanh(8 * math.sin(2 * ph)) if not fast else 0))
    pose_rot("head", (0, 1, 0), 4 * math.sin(2 * ph))


def build_idle(ph, amp, fast):
    pose_rot("spine_03", (1, 0, 0), 1.6 * math.sin(ph))
    pose_rot("neck_01", (0, 0, 1), 6 * math.sin(ph))
    pose_rot("head", (0, 1, 0), 3 * math.sin(2 * ph + 1))
    for s, sg in (("l", 1), ("r", -1)):
        pose_rot("upperarm_" + s, (0, 1, 0), sg * 2.5 * math.sin(ph + (0 if s == "l" else 1.3)))


def build_search(ph, amp, fast):
    pose_rot("spine_03", (0, 0, 1), 8 * tanh(5 * math.sin(2 * ph)))
    pose_rot("neck_01", (0, 0, 1), 26 * tanh(6 * math.sin(2 * ph + 0.4)))
    pose_rot("head", (0, 0, 1), 10 * tanh(5 * math.sin(3 * ph)))
    pose_rot("head", (0, 1, 0), 8 * math.sin(ph))
    for s in ("l", "r"):
        for f_ in ("index", "middle", "ring", "pinky"):
            pose_rot("%s_01_%s" % (f_, s), (1, 0, 0), 12 * max(0.0, math.sin(4 * ph + (0 if s == "l" else 1))))


def make_action(name, frames, fn, fast=False):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    for f in range(frames):
        reset_pose()
        fn(f / frames * math.tau, 1.0, fast)
        for pb in rig.pose.bones:
            pb.keyframe_insert("rotation_quaternion", frame=f + 1)
    return act


make_action("idle", 90, build_idle)
make_action("walk", 40, build_walk)
make_action("run", 24, build_walk, fast=True)
make_action("search", 90, build_search)
reset_pose()
rig.animation_data.action = bpy.data.actions["idle"]
bpy.context.view_layer.update()

# ---------------------------------------------------------------- 6. export
bpy.ops.object.select_all(action="DESELECT")
for o in ALL + [rig]:
    o.select_set(True)
bpy.context.view_layer.objects.active = rig
sc.render.engine = "BLENDER_EEVEE"
path = os.path.join(OUT, "kichkandi.glb")
kw = dict(filepath=path, export_format="GLB", use_selection=True, export_animations=True,
          export_animation_mode="ACTIONS", export_skins=True, export_apply=False, export_yup=True,
          export_image_format="AUTO", export_morph=False)
try:
    bpy.ops.export_scene.gltf(export_force_sampling=True, **kw)
except TypeError as e:
    print("retry without sampling", e)
    bpy.ops.export_scene.gltf(**kw)
print("EXPORTED", path, os.path.getsize(path) // 1024, "KB")
