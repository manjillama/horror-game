"""Realistic ghost (Kichkandi, working name) built on the MPFB (MakeHuman) human.
Needs the MPFB Blender extension + makehuman_system_assets_cc0 (see docs/concept.md).
Run: /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/make_ghost_real.py
Previews: tools/blender/real_*.png.   Blender: +Z up, she faces -Y (Godot +Z).
"""
import bpy, os, sys, math, random
RND = random.Random(9)
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__))
from bl_ext.user_default.mpfb.services.humanservice import HumanService
from bl_ext.user_default.mpfb.services.targetservice import TargetService

DATA = os.path.expanduser("~/Library/Application Support/Blender/5.3/extensions/.user/user_default/mpfb/data")
P = lambda *a: os.path.join(DATA, *a)
V = Vector

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()

# ---------------------------------------------------------------- base human
macro = {"gender": 0.0, "age": 0.64, "muscle": 0.15, "weight": 0.05, "proportions": 0.8, "height": 0.8,
         "cupsize": 0.3, "firmness": 0.2, "race": {"asian": 0.45, "caucasian": 0.35, "african": 0.20}}
body = HumanService.create_human(macro_detail_dict=macro, mask_helpers=True, feet_on_ground=True)
body.name = "Kichkandi"
HumanService.set_character_skin(P("skins", "old_asian_female", "old_asian_female.mhmat"), body, skin_type="ENHANCED_SSS")
TargetService.bake_targets(body)      # bake shape keys so the rig is fitted to the real (aged, long-armed) mesh
rig = HumanService.add_builtin_rig(body, "game_engine")      # rig first so hair/eyes are weighted to it
parts = {}
for kind, f in (("Eyes", P("eyes", "high-poly", "high-poly.mhclo")),
                ("Eyebrows", P("eyebrows", "eyebrow004", "eyebrow004.mhclo")),
                ("Eyelashes", P("eyelashes", "eyelashes02", "eyelashes02.mhclo")),
                ("Hair", P("hair", "long01", "long01.mhclo"))):
    parts[kind] = HumanService.add_mhclo_asset(f, body, asset_type=kind, material_type="MAKESKIN")

# ---------------------------------------------------------------- gaunt / old face and body (targets)
GAUNT = {"l-cheek-volume-decr": 1.0, "r-cheek-volume-decr": 1.0, "l-cheek-bones-incr": 0.7, "r-cheek-bones-incr": 0.7,
         "l-eye-bag-incr": 1.0, "r-eye-bag-incr": 1.0, "mouth-angles-down": 0.8, "head-age-incr": 1.0,
         "neck-double-decr": 1.0, "stomach-tone-decr": 0.0,
         "measure-shoulder-dist-decr": 0.6, "torso-scale-depth-decr": 0.4}
for n, w in GAUNT.items():
    path = TargetService.target_full_path(n)
    if path and w:
        TargetService.load_target(body, path, weight=w, name=n)
    elif not path:
        print("MISSING target", n)

# ---------------------------------------------------------------- ghostly materials
def group_nodes(mat):
    return [n for n in mat.node_tree.nodes if n.bl_idname == "ShaderNodeGroup" and "colorMixIn" in n.inputs]


def principled(mat):
    return next((n for n in mat.node_tree.nodes if n.bl_idname == "ShaderNodeBsdfPrincipled"), None)


def tint_base(mat, rgb, fac=1.0, mode="MULTIPLY"):
    """Insert a colour mix on whatever feeds Principled Base Color."""
    pb = principled(mat)
    if not pb:
        return
    nt = mat.node_tree
    inp = pb.inputs["Base Color"]
    mx = nt.nodes.new("ShaderNodeMix")
    mx.data_type, mx.blend_type = "RGBA", mode
    mx.inputs[0].default_value = fac
    mx.inputs[7].default_value = (*rgb, 1)
    if inp.is_linked:
        src = inp.links[0].from_socket
        nt.links.new(src, mx.inputs[6])
    else:
        mx.inputs[6].default_value = inp.default_value
    nt.links.new(mx.outputs[2], inp)


for mat in body.data.materials:
    gs = group_nodes(mat)
    for g in gs:
        g.inputs["colorMixIn"].default_value = (0.22, 0.30, 0.36, 1)       # cold blue-grey, corpse-like
        g.inputs["colorMixInStrength"].default_value = 0.72
        g.inputs["Brightness"].default_value = -0.12
        g.inputs["Roughness"].default_value = 0.55
    if "nail" in mat.name:
        tint_base(mat, (0.06, 0.05, 0.05), 1.0)
    if "lips" in mat.name:
        tint_base(mat, (0.45, 0.42, 0.5), 1.0)
for kind, rgb, fac in (("Hair", (0.05, 0.045, 0.05), 1.0), ("Eyebrows", (0.08, 0.07, 0.07), 1.0),
                       ("Eyes", (0.72, 0.78, 0.8), 1.0)):
    for mat in parts[kind].data.materials:
        tint_base(mat, rgb, fac)
        pb = principled(mat)
        if pb and kind == "Hair":
            pb.inputs["Roughness"].default_value = 0.35

def decay_skin(mat):
    for gn in group_nodes(mat):
        g = gn.node_tree
        if g.get("decayed"):
            return
        nt = g.nodes
        lk = g.links
        mixn = nt["Mix"]
        bc = nt["Bright/Contrast"]
        uv = nt["Texture Coordinate"]
        # blotchy mottling (cold bruised patches) + a fine web of dark-blue veins
        nz = nt.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = 5.0
        nz.inputs["Detail"].default_value = 9.0
        r1 = nt.new("ShaderNodeValToRGB")
        r1.color_ramp.elements[0].position, r1.color_ramp.elements[0].color = 0.36, (0.62, 0.66, 0.72, 1)
        r1.color_ramp.elements[1].position, r1.color_ramp.elements[1].color = 0.64, (1.0, 1.0, 1.0, 1)
        vo = nt.new("ShaderNodeTexNoise")            # winding vein lines = iso-contours of a smooth noise
        vo.inputs["Scale"].default_value = 11.0
        vo.inputs["Detail"].default_value = 1.0
        vo.inputs["Distortion"].default_value = 0.6
        sb = nt.new("ShaderNodeMath")
        sb.operation = "SUBTRACT"
        sb.inputs[1].default_value = 0.5
        ab = nt.new("ShaderNodeMath")
        ab.operation = "ABSOLUTE"
        lk.new(vo.outputs["Fac"], sb.inputs[0])
        lk.new(sb.outputs["Value"], ab.inputs[0])
        wp = nt.new("ShaderNodeTexNoise")
        wp.inputs["Scale"].default_value = 3.0
        wp.inputs["Detail"].default_value = 3.0
        r2 = nt.new("ShaderNodeValToRGB")
        r2.color_ramp.elements[0].position, r2.color_ramp.elements[0].color = 0.0, (0.55, 0.62, 0.72, 1)
        r2.color_ramp.elements[1].position, r2.color_ramp.elements[1].color = 0.028, (1.0, 1.0, 1.0, 1)
        m1 = nt.new("ShaderNodeMixRGB")
        m1.blend_type = "MULTIPLY"
        m1.inputs["Fac"].default_value = 0.85
        m2 = nt.new("ShaderNodeMixRGB")
        m2.blend_type = "MULTIPLY"
        m2.inputs["Fac"].default_value = 0.55
        for n_ in (nz, vo):
            lk.new(uv.outputs["UV"], n_.inputs["Vector"])
        lk.new(wp.outputs["Fac"], vo.inputs["W"]) if False else None
        lk.new(nz.outputs["Fac"], r1.inputs["Fac"])
        lk.new(ab.outputs["Value"], r2.inputs["Fac"])
        for l_ in list(lk):
            if l_.from_node == mixn and l_.to_node == bc:
                lk.remove(l_)
        lk.new(mixn.outputs["Color"], m1.inputs["Color1"])
        lk.new(r1.outputs["Color"], m1.inputs["Color2"])
        lk.new(m1.outputs["Color"], m2.inputs["Color1"])
        lk.new(r2.outputs["Color"], m2.inputs["Color2"])
        lk.new(m2.outputs["Color"], bc.inputs["Color"])
        g["decayed"] = True


decay_skin(body.data.materials[0])

# ---------------------------------------------------------------- rig and pose
bpy.context.view_layer.update()


def pose_rot(name, axis, deg):
    pb = rig.pose.bones[name]
    M = pb.matrix.copy()
    piv = M.translation.copy()
    R = Matrix.Rotation(math.radians(deg), 4, V(axis))
    pb.matrix = Matrix.Translation(piv) @ R @ Matrix.Translation(-piv) @ M
    bpy.context.view_layer.update()


def pose_aim(name, target_dir):
    pb = rig.pose.bones[name]
    cur = (pb.tail - pb.head).normalized()
    q = cur.rotation_difference(V(target_dir).normalized())
    M = pb.matrix.copy()
    piv = M.translation.copy()
    pb.matrix = Matrix.Translation(piv) @ q.to_matrix().to_4x4() @ Matrix.Translation(-piv) @ M
    bpy.context.view_layer.update()


rig.data.pose_position = "POSE"
# overlong limbs: stretch the bones themselves (mesh and rig stay aligned)
for s_ in ("l", "r"):
    rig.pose.bones["upperarm_" + s_].scale = (1.0, 1.22, 1.0)
    rig.pose.bones["lowerarm_" + s_].scale = (1.0, 1.25, 1.0)
    for f_ in ("index", "middle", "ring", "pinky"):
        for k_ in (1, 2, 3):
            rig.pose.bones["%s_0%d_%s" % (f_, k_, s_)].scale = (1.0, 1.3, 1.0)
rig.pose.bones["neck_01"].scale = (1.0, 1.25, 1.0)
bpy.context.view_layer.update()
# hunch: curl the spine forward, drop the neck and head
for b, d in (("spine_01", 8), ("spine_02", 10), ("spine_03", 12), ("neck_01", 18), ("head", 10)):
    pose_rot(b, (1, 0, 0), d)
pose_rot("head", (0, 1, 0), 9)                       # uncanny sideways tilt
# arms hang straight and a little forward
for s in ("l", "r"):
    pose_aim("upperarm_" + s, (0.10 if s == "l" else -0.10, -0.22, -1))
    pose_aim("lowerarm_" + s, (0.03 if s == "l" else -0.03, -0.30, -1))
    pose_aim("hand_" + s, (0.0, -0.08, -1))
# feet turned backward: twist each foot 180 degrees about the vertical at the ankle
for s in ("l", "r"):
    pose_rot("calf_" + s, (0, 0, 1), 100)       # spread the twist: knee-ankle, then the foot
    pose_rot("foot_" + s, (0, 0, 1), 80)

# ---------------------------------------------------------------- bake the pose, then drape hair with cloth physics
def baked(obj, name):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev, depsgraph=dg)
    new = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(new)
    new.matrix_world = obj.matrix_world.copy()
    return new


def drape(obj, pin_fn, frames=90, mass=0.25, bend=0.4, tension=10, air=1.5, dist=0.006):
    """Cloth-simulate `obj` (already in its posed shape) against the static collider and keep the result."""
    vg = obj.vertex_groups.new(name="pin")
    for v in obj.data.vertices:
        w = pin_fn(obj.matrix_world @ v.co)
        if w > 0:
            vg.add([v.index], w, "REPLACE")
    cl = obj.modifiers.new("Cloth", "CLOTH")
    st, cs = cl.settings, cl.collision_settings
    st.quality, st.mass, st.air_damping = 10, mass, air
    st.tension_stiffness = st.compression_stiffness = st.shear_stiffness = tension
    st.bending_stiffness = bend
    st.vertex_group_mass = "pin"
    cs.use_collision, cs.distance_min, cs.collision_quality = True, dist, 4
    cs.use_self_collision = False
    sc = bpy.context.scene
    sc.frame_start, sc.frame_end = 1, frames
    for f in range(1, frames + 1):
        sc.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg), depsgraph=dg)
    obj.modifiers.remove(cl)
    obj.data = me
    sc.frame_set(1)
    return obj


collider = baked(body, "collider")
collider.hide_render = True
bpy.ops.object.select_all(action="DESELECT")
collider.select_set(True)
bpy.context.view_layer.objects.active = collider
bpy.ops.object.modifier_add(type="COLLISION")
collider.collision.thickness_outer = 0.004
collider.collision.use_culling = False

# ---------------------------------------------------------------- sari: fitted wrap, choli and a floating pallu
import bmesh


def cloth_mat(name, rgb, rough=1.0, grime=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = 7.0
    n.inputs["Detail"].default_value = 12.0
    cr = nt.nodes.new("ShaderNodeValToRGB")
    cr.color_ramp.elements[0].position, cr.color_ramp.elements[0].color = 0.28, (0.12, 0.12, 0.11, 1)
    cr.color_ramp.elements[1].position, cr.color_ramp.elements[1].color = 0.72, (1, 1, 1, 1)
    mx = nt.nodes.new("ShaderNodeMix")
    mx.data_type, mx.blend_type = "RGBA", "MULTIPLY"
    mx.inputs[0].default_value = grime
    mx.inputs[6].default_value = (*rgb, 1)
    nt.links.new(n.outputs["Fac"], cr.inputs["Fac"])
    nt.links.new(cr.outputs["Color"], mx.inputs[7])
    nt.links.new(mx.outputs[2], b.inputs["Base Color"])
    # woven-cloth micro relief: two crossing fine wave bands plus coarse wrinkles
    w1 = nt.nodes.new("ShaderNodeTexWave")
    w1.inputs["Scale"].default_value = 140.0
    w1.inputs["Distortion"].default_value = 2.0
    w2 = nt.nodes.new("ShaderNodeTexWave")
    w2.wave_profile = "SAW"
    w2.inputs["Scale"].default_value = 110.0
    w2.bands_direction = "Y"
    w1.bands_direction = "X"
    add = nt.nodes.new("ShaderNodeMath")
    add.operation = "ADD"
    bp = nt.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = 0.35
    nt.links.new(w1.outputs["Fac"], add.inputs[0])
    nt.links.new(w2.outputs["Fac"], add.inputs[1])
    nt.links.new(add.outputs["Value"], bp.inputs["Height"])
    nt.links.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


SARI = cloth_mat("sari", (0.17, 0.028, 0.035))
SHAWL = cloth_mat("shawl", (0.20, 0.034, 0.04))
BLOUSE = cloth_mat("blouse", (0.06, 0.018, 0.026))


def make_obj(bm, name, mat_):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(mat_)
    for pl in me.polygons:
        pl.use_smooth = True
    return o


ARM_KEYS = ("clavicle", "upperarm", "lowerarm", "hand", "index", "middle", "pinky", "ring", "thumb", "head", "neck")


def vgroup_name(obj, v):
    if not v.groups:
        return ""
    gs = [g for g in v.groups if obj.vertex_groups[g.group].name in rig.data.bones]    # bone groups only
    if not gs:
        return ""
    return obj.vertex_groups[max(gs, key=lambda x: x.weight).group].name


trunk_idx = set(v.index for v in collider.data.vertices if not any(k in vgroup_name(collider, v) for k in ARM_KEYS))
trunk = [collider.matrix_world @ collider.data.vertices[i].co for i in trunk_idx]
rig_mw = rig.matrix_world
Lsign = 1.0 if (rig_mw @ rig.pose.bones["clavicle_l"].tail).x > 0 else -1.0
top_z = (rig_mw @ rig.pose.bones["spine_01"].head).z - 0.03

# hull of the body (without arms) at a given height: radius per angle bin
SB = 96
_hulls = {}


def hull(z):
    key = round(z / 0.04)
    if key in _hulls:
        return _hulls[key]
    z0 = key * 0.04
    sl = [p for p in trunk if abs(p.z - z0) < 0.03]
    cx = sum(p.x for p in sl) / len(sl)
    cy = sum(p.y for p in sl) / len(sl)
    r = [0.0] * SB
    for p in sl:
        a = math.atan2(p.y - cy, p.x - cx)
        i = int(((a + math.pi) / math.tau) * SB) % SB
        r[i] = max(r[i], math.hypot(p.x - cx, p.y - cy))
    for _ in range(3):                      # hull-ify: bridge gaps between the legs
        r = [max(r[i], 0.5 * (r[i - 1] + r[(i + 1) % SB])) for i in range(SB)]
    for _ in range(2):
        r = [max(r[i - 1], r[i], r[(i + 1) % SB]) * 0.98 if r[i] < max(r[i - 1], r[(i + 1) % SB]) else r[i] for i in range(SB)]
    _hulls[key] = (cx, cy, r)
    return _hulls[key]


def hull_r(z, a):
    cx, cy, r = hull(z)
    f = ((a + math.pi) / math.tau) * SB
    i = int(f) % SB
    t = f - int(f)
    return cx, cy, r[i] * (1 - t) + r[(i + 1) % SB] * t


# --- the wrapped lower garment: hugs the hips, thighs and shins, flares at a torn hem, trails behind
S, R = 120, 44
bm = bmesh.new()
jag = [RND.uniform(0.0, 0.12) if RND.random() < 0.35 else RND.uniform(0.0, 0.03) for _ in range(S)]
rows = []
for j in range(R + 1):
    t = j / R
    row = []
    for i in range(S):
        a = -math.pi + math.tau * i / S
        back = max(0.0, math.sin(a))               # +Y is behind her
        hem = 0.22 - 0.20 * back ** 0.7 + jag[i]
        z = top_z + (hem - top_z) * t
        cx, cy, rr = hull_r(max(z, 0.06), a)
        m = 0.008 + 0.050 * t ** 1.8
        d = a + math.pi / 2                         # angle from straight ahead (-Y)
        d = (d + math.pi) % math.tau - math.pi
        pl = 0.0
        if abs(d) < 0.62:                           # gathered front pleats
            tri = abs(((d / 0.0873) % 2.0) - 1.0)
            pl = 0.010 * tri * (1 - (abs(d) / 0.62) ** 2) * min(1.0, t * 5)
        fold = 0.006 * math.sin(a * 9 + z * 6) * t + 0.002 * math.sin(a * 23 + t * 9)
        rad = rr + m + pl + fold + 0.30 * t ** 2.4 * back
        row.append(bm.verts.new((cx + math.cos(a) * rad, cy + math.sin(a) * rad, z)))
    rows.append(row)
for j in range(R):
    for i in range(S):
        if j >= R - 4 and RND.random() < 0.035 * (j - R + 5):          # tears at the hem
            continue
        bm.faces.new((rows[j][i], rows[j][(i + 1) % S], rows[j + 1][(i + 1) % S], rows[j + 1][i]))
skirt = make_obj(bm, "Kichkandi.sari", SARI)
skirt.modifiers.new("thick", "SOLIDIFY").thickness = 0.003
parts["Sari"] = skirt

# --- choli (blouse): shell cut from the trunk, short and fitted, scoop neck
chest_z = (rig_mw @ rig.pose.bones["spine_03"].head).z
neck_z = (rig_mw @ rig.pose.bones["clavicle_l"].tail).z
bm = bmesh.new()
bm.from_mesh(collider.data)
bm.verts.ensure_lookup_table()
dead = [f for f in bm.faces
        if not all(v.index in trunk_idx for v in f.verts)
        or not (chest_z - 0.13 < (collider.matrix_world @ f.calc_center_median()).z < neck_z - 0.02)]
bmesh.ops.delete(bm, geom=dead, context="FACES")
for v in list(bm.verts):
    if not v.link_faces:
        bm.verts.remove(v)
blouse = make_obj(bm, "Kichkandi.blouse", BLOUSE)
for v in blouse.data.vertices:
    v.co += v.normal * 0.006
blouse.modifiers.new("thick", "SOLIDIFY").thickness = 0.003
parts["Blouse"] = blouse

# --- pallu (shawl): right hip -> across the chest -> over the left shoulder -> a long end that floats behind her
tree_b = BVHTree.FromObject(collider, bpy.context.evaluated_depsgraph_get())


def on_body(p, off=0.012):
    loc, nrm, idx, dist = tree_b.find_nearest(p, 0.5)
    return (loc + nrm * off, nrm) if loc is not None else (p, V((0, -1, 0)))


sh = rig_mw @ rig.pose.bones["clavicle_l"].tail
cyb = sum(p.y for p in trunk if abs(p.z - chest_z) < 0.05) / max(1, len([p for p in trunk if abs(p.z - chest_z) < 0.05]))
guides = [V((-Lsign * 0.15, cyb - 0.25, top_z + 0.02)), V((-Lsign * 0.06, cyb - 0.28, chest_z - 0.05)),
          V((Lsign * 0.04, cyb - 0.28, chest_z + 0.06)), V((Lsign * 0.14, cyb - 0.15, neck_z + 0.03))]
cp = [on_body(g)[0] for g in guides]
s_f = len(cp) - 1
cp += [sh + V((Lsign * 0.06, 0.20, 0.10)), sh + V((Lsign * 0.22, 0.55, 0.12)), sh + V((Lsign * 0.38, 0.95, -0.02)),
       sh + V((Lsign * 0.30, 1.35, 0.16)), sh + V((Lsign * 0.12, 1.70, 0.02)), sh + V((Lsign * 0.22, 2.0, 0.14))]


def catmull(pts, n):
    out = []
    P = [pts[0]] + pts + [pts[-1]]
    segs = len(pts) - 1
    for k in range(n):
        u = k / (n - 1) * segs
        i = min(int(u), segs - 1)
        t = u - i
        p0, p1, p2, p3 = P[i], P[i + 1], P[i + 2], P[i + 3]
        out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    return out


PR, PC = 110, 13
center = catmull(cp, PR)
fw_at = []
for k in range(PR):
    u = k / (PR - 1) * (len(cp) - 1)                 # control-point index
    x = min(1.0, max(0.0, (u - s_f + 0.4) / 1.3))
    fw_at.append(x * x * (3 - 2 * x))
n_prev = on_body(center[0])[1]
rowsP = []
for k in range(PR):
    tdir = (center[min(k + 1, PR - 1)] - center[max(k - 1, 0)]).normalized()
    n_prev = (n_prev - tdir * n_prev.dot(tdir)).normalized()          # parallel transport
    fw = fw_at[k]
    ang = fw * (0.7 * math.sin(k * 0.09) + 0.35)
    n_k = Matrix.Rotation(ang, 3, tdir) @ n_prev
    w = tdir.cross(n_k).normalized()
    width = 0.34 - 0.04 * fw + 0.10 * fw * (0.5 + 0.5 * math.sin(k * 0.13)) 
    row = []
    for c in range(PC):
        u = c / (PC - 1) - 0.5
        P = center[k] + w * u * width + n_k * (0.012 + fw * 0.075 * math.sin(u * 9.0 + k * 0.33) + fw * 0.05 * math.sin(k * 0.12))
        if fw < 0.999:
            Q, _n = on_body(P)
            P = P.lerp(Q, 1.0 - fw)
        row.append(P)
    rowsP.append(row)
bm = bmesh.new()
gv = [[bm.verts.new(p) for p in row] for row in rowsP]
for k in range(PR - 1):
    for c in range(PC - 1):
        if fw_at[k] > 0.3 and RND.random() < 0.22 * fw_at[k] * (c in (0, PC - 2) or k > PR - 12):    # frayed edge and tip
            continue
        bm.faces.new((gv[k][c], gv[k][c + 1], gv[k + 1][c + 1], gv[k + 1][c]))
pallu = make_obj(bm, "Kichkandi.shawl", SHAWL)
ca = pallu.data.color_attributes.new("float", "FLOAT_COLOR", "POINT")        # 0 = fitted to the body, 1 = free: drives the in-game flutter
for k in range(PR):
    for c in range(PC):
        i = k * PC + c
        if i < len(ca.data):
            ca.data[i].color = (fw_at[k], fw_at[k], fw_at[k], 1.0)
parts["Pallu"] = pallu

hb = rig.pose.bones["head"]
head_c = rig.matrix_world @ (hb.head + (hb.tail - hb.head) * 0.55)
up = (hb.tail - hb.head).normalized()
fwd = (hb.matrix.to_3x3() @ (rig.data.bones["head"].matrix_local.inverted().to_3x3() @ V((0, -1, 0)))).normalized()
side = up.cross(fwd).normalized()
print("HEAD", head_c, "up", up, "fwd", fwd)

# the stock hair mesh is a flat cap; replace it with thousands of real strands that fall under gravity and rest on her body
from mathutils.bvhtree import BVHTree
bpy.data.objects.remove(parts["Hair"])
dg = bpy.context.evaluated_depsgraph_get()
tree = BVHTree.FromObject(collider, dg)                 # body only (jewellery snaps to this)
_vs, _ps = [], []
for _o in (collider, skirt, pallu, blouse):               # hair also rests on the clothes
    _ev = _o.evaluated_get(dg)
    _me = _ev.to_mesh()
    _off = len(_vs)
    _vs += [_o.matrix_world @ v.co for v in _me.vertices]
    _ps += [tuple(i + _off for i in pl.vertices) for pl in _me.polygons]
    _ev.to_mesh_clear()
tree_all = BVHTree.FromPolygons(_vs, _ps)
cd = bpy.data.curves.new("hairc", "CURVE")
cd.dimensions = "3D"
cd.bevel_depth = 0.0016
cd.bevel_resolution = 0
clump_off = [V((RND.uniform(-1, 1), RND.uniform(-1, 1), 0)) * 0.03 for _ in range(70)]
N = 1500
made = 0
while made < N:
    el = math.radians(RND.uniform(0, 112))
    az = RND.uniform(0, math.tau)
    d = (up * math.cos(el) + (side * math.cos(az) + fwd * math.sin(az)) * math.sin(el)).normalized()
    if d.dot(fwd) > 0.78 and d.dot(up) < 0.45:      # leave the central face un-rooted
        continue
    hit = tree.ray_cast(head_c, d, 0.4)
    if hit[0] is None:
        continue
    pos = hit[0] + d * 0.004
    cid = (round(hit[0].x / 0.045), round(hit[0].y / 0.045), round(hit[0].z / 0.045))
    cr = random.Random(hash(cid) & 0xFFFF)
    phase, amp, lf, swx, swy = cr.uniform(0, 6.28), cr.uniform(0.002, 0.007), cr.uniform(0.72, 1.12), cr.uniform(-1, 1), cr.uniform(-1, 1)
    fly = RND.random() < 0.10                               # flyaway strand: thin, wandering, shorter
    steps = int(27 * lf * (RND.uniform(0.55, 0.9) if fly else RND.uniform(0.93, 1.0)))
    thick = RND.uniform(0.35, 0.6) if fly else RND.uniform(0.7, 1.25)
    pts = [pos.copy()]
    step = 0.055
    dirv = d.copy()
    for k in range(steps):
        grav = V((0, 0, -1))
        dirv = (dirv * (0.55 if k < 3 else 0.25) + grav).normalized()
        wob = 0.012 if fly else 0.004
        pos = pos + dirv * step + V((RND.uniform(-1, 1), RND.uniform(-1, 1), 0)) * wob
        pos += V((swx, swy, 0)) * amp * math.sin(k * 0.32 + phase)          # strands in a clump sway together
        loc, nrm, idx, dist = tree_all.find_nearest(pos, 0.2)
        if loc is not None and (pos - loc).dot(nrm) < 0.009:      # inside / touching the body: push out, slide down
            pos = loc + nrm * 0.009
        pts.append(pos.copy())
        if pos.z < 0.03:
            break
    sp = cd.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for j, q in enumerate(pts):
        sp.points[j].co = (q.x, q.y, q.z, 1)
        sp.points[j].radius = thick * max(0.15, 1.0 - 0.85 * (j / len(pts)) ** 1.5)
    made += 1
hair = bpy.data.objects.new("Kichkandi.hair", cd)
bpy.context.collection.objects.link(hair)
hm = bpy.data.materials.new("hair")
hm.use_nodes = True
hb_ = hm.node_tree.nodes["Principled BSDF"]
hb_.inputs["Base Color"].default_value = (0.012, 0.011, 0.013, 1)
hb_.inputs["Roughness"].default_value = 0.32
hair.data.materials.append(hm)
parts["Hair"] = hair

# ---------------------------------------------------------------- jewellery fitted to the posed body
def jm(name, rgb, rough, metal, grime=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


GOLD = jm("gold", (0.50, 0.34, 0.07), 0.42, 1.0)
SILVER = jm("silver", (0.50, 0.50, 0.51), 0.5, 1.0)
GREEN = jm("green", (0.03, 0.28, 0.12), 0.25, 0.0)
LAC = jm("lac", (0.32, 0.02, 0.025), 0.3, 0.0)
JEW = []


def aim_quat(axis):
    return V((0, 0, 1)).rotation_difference(V(axis).normalized())


def place(o, loc, axis=None, m=None):
    o.location = loc
    if axis is not None:
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = aim_quat(axis)
    if m:
        o.data.materials.append(m)
    for pl in o.data.polygons:
        pl.use_smooth = True
    JEW.append(o)
    return o


def ring(c, axis, R, r, m, seg=32, rseg=8):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=seg, minor_segments=rseg)
    return place(bpy.context.active_object, c, axis, m)


def bead(c, r, m, seg=10):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=seg, ring_count=max(4, seg // 2))
    return place(bpy.context.active_object, c, None, m)


def tube(c, axis, r, L, m, verts=8):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=L)
    return place(bpy.context.active_object, c, axis, m)


def disc_(c, axis, R, th, m, verts=18):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=R, depth=th)
    return place(bpy.context.active_object, c, axis, m)


def bone(n):
    pb = rig.pose.bones[n]
    return rig.matrix_world @ pb.head, rig.matrix_world @ pb.tail


# nose: septum ring (nath) and nostril studs
cands = [collider.matrix_world @ v.co for v in collider.data.vertices]
rel = [(c, (c - head_c)) for c in cands if (c - head_c).length < 0.2]
nose = max((r for r in rel if abs(r[1].dot(side)) < 0.01), key=lambda r: r[1].dot(fwd))[0]
ring(nose - up * 0.020, fwd, 0.0155, 0.0021, GOLD, seg=28, rseg=6)
bead(nose - up * 0.0355 + fwd * 0.002, 0.0042, GOLD, 8)
for sx in (-1, 1):
    bead(nose - up * 0.011 + side * sx * 0.0175 - fwd * 0.006, 0.0042, GOLD, 8)
# maang tikka on the forehead and jhumka earrings
fh = tree.ray_cast(head_c, (up * 0.82 + fwd * 0.57).normalized(), 0.4)[0]
if fh:
    disc_(fh + fwd * 0.004 - up * 0.02, fwd, 0.013, 0.0035, GOLD)
    bead(fh + fwd * 0.005 - up * 0.04, 0.005, GREEN, 8)
for sx in (-1, 1):
    ear = tree.ray_cast(head_c, (side * sx * 0.95 - up * 0.25).normalized(), 0.4)[0]
    if ear:
        e = ear + side * sx * 0.006 - up * 0.01
        disc_(e, side, 0.0095, 0.004, GOLD, 10)
        tube(e - up * 0.04, up, 0.017, 0.05, GOLD, 12)
        for k in range(8):
            a = math.tau * k / 8
            bead(e - up * 0.068 + fwd * 0.016 * math.cos(a) + side * 0.016 * math.sin(a), 0.0038, GOLD, 6)
# collar (hasuli) and green-bead tilhari necklaces on the neck and chest
nh, nt_ = bone("neck_01")
ndir = (nt_ - nh).normalized()
gi = collider.vertex_groups.get("neck_01")
nv = [collider.matrix_world @ v.co for v in collider.data.vertices
      if any(g.group == gi.index and g.weight > 0.6 for g in v.groups)]
slab = [p_ for p_ in nv if abs((p_ - nh).dot(ndir) - 0.3 * (nt_ - nh).length) < 0.018]
nc = sum(slab, V()) / len(slab)
nrad = sum(((p_ - nc) - ndir * (p_ - nc).dot(ndir)).length for p_ in slab) / len(slab)
ring(nc, ndir, nrad + 0.008, 0.0075, GOLD, seg=36)
cl_l = bone("clavicle_l")[1]
cl_r = bone("clavicle_r")[1]
sdir = (cl_l - cl_r).normalized()
base = nc - ndir * 0.01


def strand(width, drop, count):
    """Beads hang from the neck under gravity (the hunch means they swing clear of the chest)."""
    for k in range(count):
        f = k / (count - 1)
        x = (f - 0.5) * 2 * width
        P = base + sdir * x * (1 - 0.35 * (1 - ((x / width) ** 2))) + V((0, 0, -drop * (1 - (x / width) ** 2) - 0.015))
        loc, nrm, idx, dist = tree.find_nearest(P, 0.05)
        if loc is not None and (P - loc).dot(nrm) < 0.012:
            P = loc + nrm * 0.012
        if k % 4 == 2:
            tube(P, sdir, 0.0065, 0.024, GOLD, 8)
        else:
            bead(P, 0.0100, GREEN, 8)


strand(0.075, 0.08, 24)
strand(0.095, 0.16, 30)
strand(0.11, 0.27, 34)
P = base + V((0, 0, -0.30))
disc_(P, V((0, -1, 0)), 0.025, 0.006, GOLD)
bead(P + V((0, -0.005, 0)), 0.011, LAC, 8)
# armlets and stacked wrist bangles
for s_ in ("l", "r"):
    uh, ut = bone("upperarm_" + s_)
    ring(uh + (ut - uh) * 0.5, ut - uh, 0.040, 0.007, GOLD)
    wh, _ = bone("hand_" + s_)
    lh, lt = bone("lowerarm_" + s_)
    ax = (lt - lh).normalized()
    for k in range(9):
        ring(wh - ax * (0.012 * k + 0.008), ax, 0.0295, 0.0046, LAC if k % 3 else GOLD, seg=28, rseg=6)
# silver anklets (payal) with bells, shin bangle and toe ring
for s_ in ("l", "r"):
    fh_, ft_ = bone("foot_" + s_)
    ch, ct = bone("calf_" + s_)
    ax = (ct - ch).normalized()
    ank = ct - ax * 0.02
    for dz in (0.0, 0.02):
        ring(ank + ax * dz, ax, 0.034, 0.0062, SILVER, seg=26, rseg=6)
    perp1 = ax.cross(V((1, 0, 0))).normalized()
    perp2 = ax.cross(perp1).normalized()
    for k in range(12):
        a = math.tau * k / 12
        bead(ank - ax * 0.016 + (perp1 * math.cos(a) + perp2 * math.sin(a)) * 0.034, 0.0072, SILVER, 6)
    ring(ct - ax * 0.20, ax, 0.032, 0.0042, GOLD, seg=26, rseg=6)
parts["Jewellery"] = JEW
if False:
    rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    collider = baked(body, "collider_rest")
if "--diag" in sys.argv:
    import collections
    for bn in ("upperarm_l", "lowerarm_l", "hand_l", "calf_l"):
        gi = collider.vertex_groups.get(bn)
        pts = []
        for v in collider.data.vertices:
            for g in v.groups:
                if g.group == gi.index and g.weight > 0.8:
                    pts.append(collider.matrix_world @ v.co)
        if pts:
            c = sum(pts, V()) / len(pts)
            h, t = bone(bn)
            ax = (t - h).normalized()
            along = (c - h).dot(ax)
            perp = (c - h) - ax * along
            print("DIAG", bn, "n", len(pts), "len", round((t - h).length, 3), "centroid_along", round(along, 3), "perp_off", round(perp.length, 3))


# ---------------------------------------------------------------- preview
def look_at(cam, target):
    cam.rotation_euler = (V(target) - cam.location).to_track_quat("-Z", "Y").to_euler()


sc = bpy.context.scene
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
fm = bpy.data.materials.new("floor")
fm.use_nodes = True
fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.05, 0.05, 0.055, 1)
bpy.context.active_object.data.materials.append(fm)
sc.world = bpy.data.worlds.new("w")
sc.world.color = (0.02, 0.025, 0.035)
for loc, en, col in (((2.5, 3.0, 3.5), 900, (0.6, 0.72, 1.0)), ((-2.2, -3.0, 2.0), 500, (1.0, 0.82, 0.6))):
    bpy.ops.object.light_add(type="POINT", location=loc)
    bpy.context.active_object.data.energy = en
    bpy.context.active_object.data.color = col
    bpy.context.active_object.data.shadow_soft_size = 0.3
sc.render.engine = "BLENDER_EEVEE"
sc.render.resolution_x, sc.render.resolution_y = 700, 900
head = rig.matrix_world @ rig.pose.bones["head"].head
VIEWS = {"front": ((0, -4.2, 1.0), (0, 0, 0.95), 62), "side": ((4.2, 0, 1.0), (0, 0, 0.95), 62),
         "threequarter": ((-2.8, -3.0, 1.3), (0, 0, 0.95), 62),
         "face": (head + V((0.5, -1.2, 0.2)), head + V((0, 0, -0.04)), 85),
         "feet": ((0.6, 1.4, 0.5), (0, 0.0, 0.12), 55),
         "back": ((0.3, 4.2, 1.0), (0, 0, 0.95), 62),
         "arm": ((-1.6, -1.8, 1.2), (Lsign * 0.25, -0.1, 1.0), 55),
         "chest": ((0.0, -1.8, 1.45), (0, -0.2, 1.3), 60)}
hide = [a for a in sys.argv if a.startswith("--hide=")]
for key in (hide[0].split("=")[1].split(",") if hide else []):
    for o in bpy.data.objects:
        if key.lower() in o.name.lower():
            o.hide_render = True
only = [a for a in sys.argv if a.startswith("--views=")]
for name in (only[0].split("=")[1].split(",") if only else VIEWS):
    loc, tgt, lens = VIEWS[name]
    bpy.ops.object.camera_add(location=loc)
    c = bpy.context.active_object
    c.data.lens = lens
    look_at(c, tgt)
    sc.camera = c
    sc.render.filepath = os.path.join(HERE, "real_%s.png" % name)
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(c)
