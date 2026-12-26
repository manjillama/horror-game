"""Detailed furniture: planked and warped table with turned legs and a hanging drawer, dished stool with
turned splayed legs, iron-bound planked chests with rivets and a broken hasp, staved barrels with rusted
hoops, a carved divan with sagging cushions. Same names and footprints as the older versions.

Run:  Blender -b -P tools/blender/make_kit6.py [-- --only=table,stool]
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, noise
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_kit as K
import make_kit3 as K3
import make_kit5 as K5
from make_kit import box, cyl, sphere, flat, WOOD, BRASS, textured

R = random.Random(9)


def iron():
    return flat("iron_band", (0.06, 0.05, 0.045), 0.6, 0.75)


def torus(r, tube, loc, mat, rot=(0, 0, 0), seg=28):
    bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=tube, location=loc, rotation=rot,
                                     major_segments=seg, minor_segments=8)
    o = bpy.context.active_object
    o.data.materials.append(mat)
    return o


def turned(profile, loc, mat, steps=16):
    o = K3.lathe(profile, steps, mat, "turn")
    o.location = loc
    return o


def age(o, amp=0.004, seed=0, max_len=0.16):
    """Subdivide and displace: dents, swelling, worn corners; adds real silhouette variation."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    K5.refine(bm, max_len, 5, tris=True)
    bm.normal_update()
    for v in bm.verts:
        p = v.co
        q = p * 3.0 + Vector((seed, seed * 0.7, 0))
        d = amp * noise.fractal(q, 0.5, 2.0, 3) + amp * 0.35 * noise.noise(p * 22.0)
        v.co = p + v.normal * d
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(45))
    return o


# ---- table ---------------------------------------------------------------------
def table():
    parts = []
    # four planks, each warped and gapped, one lifted by rot
    for i in range(4):
        w = 0.2
        y = -0.3 + i * 0.2
        parts.append(box((1.64, w - 0.006, 0.055), (0, y, 0.77 + R.uniform(-0.004, 0.006)), WOOD(),
                         rot=(R.uniform(-0.012, 0.012), R.uniform(-0.006, 0.006), 0), bevel=0.012))
    # breadboard ends
    for sx in (-0.8, 0.8):
        parts.append(box((0.09, 0.8, 0.06), (sx, 0, 0.745), WOOD(), bevel=0.015))
    # apron with scalloped lower edge: a frame of boards plus half-round cuts
    for sy in (-0.33, 0.33):
        parts.append(box((1.36, 0.035, 0.12), (0, sy, 0.68), WOOD(), bevel=0.008))
        for k in range(-3, 4):
            parts.append(sphere(0.04, (k * 0.18, sy, 0.615), WOOD(), (1, 0.3, 0.7)))
    for sx in (-0.66, 0.66):
        parts.append(box((0.035, 0.6, 0.12), (sx, 0, 0.68), WOOD(), bevel=0.008))
    # vase-turned legs on square blocks
    leg = [(0.0, 0), (0.038, 0), (0.042, 0.04), (0.034, 0.08), (0.05, 0.16), (0.036, 0.26), (0.03, 0.34), (0.052, 0.42),
           (0.058, 0.48), (0.044, 0.55), (0.04, 0.6), (0.05, 0.62), (0.05, 0.74)]
    for sx in (-0.7, 0.7):
        for sy in (-0.33, 0.33):
            parts.append(turned(leg, (sx, sy, 0.0), WOOD(), 14))
            parts.append(box((0.1, 0.1, 0.11), (sx, sy, 0.68), WOOD(), bevel=0.01))
    # stretchers: the long one has snapped and hangs
    parts.append(box((0.04, 0.6, 0.04), (-0.7, 0, 0.18), WOOD(), bevel=0.006))
    parts.append(box((0.04, 0.6, 0.04), (0.7, 0, 0.17), WOOD(), bevel=0.006))
    parts.append(box((0.62, 0.04, 0.04), (-0.38, 0.0, 0.18), WOOD(), bevel=0.006))
    parts.append(box((0.45, 0.04, 0.04), (0.45, 0.0, 0.14), WOOD(), rot=(0, 0.28, 0), bevel=0.006))
    # drawer hanging half out on one side, with a brass pull
    parts.append(box((0.5, 0.04, 0.1), (0.2, 0.355, 0.67), WOOD(), rot=(0.0, 0, 0.0), bevel=0.01))
    parts.append(sphere(0.022, (0.2, 0.385, 0.67), BRASS(), (1, 0.6, 1)))
    o = K3.join_all(parts, "table")
    age(o, 0.0035, 1, 0.16)
    K.uv_cube(o)
    return o


def stool():
    seat_prof = [(0.0, 0.40), (0.1, 0.395), (0.19, 0.405), (0.225, 0.42), (0.22, 0.455), (0.17, 0.45), (0.0, 0.43)]
    parts = [K3.lathe(seat_prof, 28, WOOD(), "seat")]
    leg = [(0.0, 0), (0.022, 0), (0.026, 0.1), (0.034, 0.2), (0.024, 0.28), (0.03, 0.36), (0.0, 0.4)]
    for a in range(3):
        an = a * math.tau / 3 + 0.3
        lg = K3.lathe(leg, 10, WOOD(), "leg")
        lg.location = (math.cos(an) * 0.165, math.sin(an) * 0.165, 0.0)
        lg.rotation_euler = (math.sin(an) * 0.2 * (-1), math.cos(an) * 0.2, 0)
        # splay outward
        lg.rotation_euler = (-math.sin(an) * 0.18, math.cos(an) * 0.18, 0)
        parts.append(lg)
    for a in range(3):
        a0 = a * math.tau / 3 + 0.3
        a1 = (a + 1) * math.tau / 3 + 0.3
        p0 = Vector((math.cos(a0), math.sin(a0), 0)) * 0.19
        p1 = Vector((math.cos(a1), math.sin(a1), 0)) * 0.19
        c = (p0 + p1) / 2
        ln = (p1 - p0).length
        parts.append(cyl(0.012, ln, (c.x, c.y, 0.16 if a != 1 else 0.13), WOOD(), 6, rot=(0, math.pi / 2, math.atan2(p1.y - p0.y, p1.x - p0.x))))
    o = K3.join_all(parts, "stool")
    age(o, 0.003, 2, 0.08)
    K.uv_cube(o)
    return o


# ---- chest -----------------------------------------------------------------------
def chest():
    parts = []
    W, D = 1.0, 0.55
    # body of vertical-grain planks with real gaps
    for i in range(6):
        x = -0.4 + i * 0.16
        parts.append(box((0.155, D, 0.5), (x, 0, 0.37), WOOD(), bevel=0.01))
    parts.append(box((W + 0.02, D + 0.02, 0.04), (0, 0, 0.14), WOOD(), bevel=0.012))             # base rail
    for sx in (-0.45, 0.45):
        for sy in (-0.22, 0.22):
            parts.append(sphere(0.055, (sx, sy, 0.05), WOOD(), (1, 1, 1.2)))                      # bun feet
    # iron straps, riveted
    ir = iron()
    for sx in (-0.4, 0.0, 0.4):
        parts.append(box((0.07, D + 0.03, 0.5), (sx, 0, 0.37), ir, bevel=0.006))
        for z in (0.2, 0.3, 0.4, 0.5):
            for sy in (-0.285, 0.285):
                parts.append(sphere(0.011, (sx, sy, z), ir, (1, 0.5, 1)))
    # corner angle irons
    for sx in (-0.5, 0.5):
        parts.append(box((0.04, D + 0.04, 0.54), (sx, 0, 0.37), ir, bevel=0.006))
    # lid: a barrel-vault of staves, broken open on one hinge
    lid = []
    for i in range(7):
        a0 = -math.pi / 2 + i * math.pi / 7 + 0.0
        a = a0 + math.pi / 14
        lid.append(box((W + 0.04, 0.12, 0.05), (0, math.sin(a) * 0.26, 0.64 + math.cos(a) * 0.12 - 0.0), WOOD(),
                       rot=(a, 0, 0), bevel=0.008))
    for sx in (-0.4, 0.0, 0.4):
        for i in range(7):
            a = -math.pi / 2 + i * math.pi / 7 + math.pi / 14
            lid.append(box((0.07, 0.125, 0.06), (sx, math.sin(a) * 0.27, 0.64 + math.cos(a) * 0.125), ir, rot=(a, 0, 0), bevel=0.004))
    lid.append(box((0.09, 0.03, 0.14), (0, -0.29, 0.5), ir, bevel=0.005))                         # lock plate
    lid.append(sphere(0.02, (0, -0.31, 0.47), BRASS(), (1, 0.5, 1)))                               # keyhole boss
    K.rotate_about(lid, (0, 0.28, 0.6), (0.75, 0.04, 0.0))
    o = K3.join_all(parts + lid, "chest")
    K.chip(o, [(0.42, -0.28, 0.35), (-0.46, 0.0, 0.55)], size=(0.12, 0.25))
    age(o, 0.003, 3, 0.14)
    K.uv_cube(o)
    return o


# ---- barrel ----------------------------------------------------------------------
def barrel():
    seed = R.randint(0, 99)
    staves = 18
    prof = [(0.0, 0), (0.25, 0), (0.285, 0.1), (0.325, 0.3), (0.345, 0.5), (0.325, 0.7), (0.285, 0.9), (0.25, 1.0), (0.0, 1.0)]
    b = K3.lathe(prof, staves * 2, WOOD(), "barrel")
    bm = bmesh.new()
    bm.from_mesh(b.data)
    K5.refine(bm, 0.06, 5, tris=True)
    bm.normal_update()
    miss = R.randrange(staves)
    for v in bm.verts:
        p = v.co
        r = math.hypot(p.x, p.y)
        if r < 0.05 or p.z < 0.02 or p.z > 0.98:
            continue
        th = math.atan2(p.y, p.x)
        seg = (th % math.tau) / math.tau * staves
        f = seg - math.floor(seg)
        gap = 0.012 * (1.0 if (f < 0.06 or f > 0.94) else 0.0)                    # seams between staves
        sx = 0.004 * math.sin(math.floor(seg) * 7.3 + seed)                          # each stave slightly proud
        d = -gap + sx + 0.003 * noise.fractal(p * 6.0, 0.5, 2.0, 3)
        if int(seg) == miss and 0.15 < p.z < 0.85:                                  # a stave rotted through
            d -= 0.06
        v.co = p + Vector((p.x, p.y, 0)).normalized() * d
    bm.to_mesh(b.data)
    bm.free()
    parts = [b]
    ir = iron()
    for z, rr in ((0.1, 0.285), (0.3, 0.327), (0.7, 0.327), (0.9, 0.285)):
        t = torus(rr, 0.014, (0, 0, z), ir, seg=40)
        if abs(z - 0.7) < 0.01:
            t.rotation_euler = (0.07, 0.04, 0)
            t.location.z = 0.66                                                      # a hoop slipped down
        parts.append(t)
    o = K3.join_all(parts, "barrel")
    age(o, 0.002, seed, 0.16)
    K.uv_cube(o)
    return o


# ---- divan ------------------------------------------------------------------------
def divan():
    cl = K3.sprite_mat("cloth", "cloth", 0.95)
    parts = []
    leg = [(0.0, 0), (0.04, 0), (0.05, 0.05), (0.036, 0.12), (0.05, 0.2), (0.04, 0.26)]
    for sx in (-0.9, 0.9):
        for sy in (-0.38, 0.38):
            parts.append(turned(leg, (sx, sy, 0.0), WOOD(), 12))
    parts.append(box((2.04, 0.92, 0.12), (0, 0, 0.3), WOOD(), bevel=0.02))
    parts.append(box((2.04, 0.08, 0.1), (0, -0.46, 0.24), WOOD(), bevel=0.015))                 # carved skirt
    for k in range(-9, 10):
        parts.append(sphere(0.03, (k * 0.105, -0.5, 0.24), WOOD(), (1, 0.3, 1)))
    # backrest: top rail, bottom rail, turned spindles (several missing), carved crest
    parts.append(box((2.04, 0.08, 0.1), (0, 0.42, 0.98), WOOD(), bevel=0.02))
    parts.append(box((2.04, 0.08, 0.07), (0, 0.42, 0.42), WOOD(), bevel=0.01))
    spin = [(0.0, 0), (0.016, 0), (0.026, 0.08), (0.018, 0.18), (0.024, 0.3), (0.016, 0.5), (0.0, 0.52)]
    for k in range(-9, 10):
        if R.random() < 0.25:
            continue
        s = turned(spin, (k * 0.105, 0.42, 0.45), WOOD(), 8)
        parts.append(s)
    for sx in (-1.0, 1.0):
        parts.append(box((0.08, 0.1, 0.78), (sx, 0.42, 0.7), WOOD(), bevel=0.02))
        parts.append(sphere(0.07, (sx, 0.42, 1.12), WOOD(), (1, 1, 1.3)))
    # sagging mattress and bolsters
    mat = box((1.92, 0.8, 0.16), (0, -0.04, 0.44), cl, bevel=0.06)
    bpy.context.view_layer.objects.active = mat
    bm = bmesh.new()
    bm.from_mesh(mat.data)
    K5.refine(bm, 0.08, 5, tris=True)
    for v in bm.verts:
        p = v.co
        sag = -0.045 * math.exp(-((p.x * 0.8) ** 2 + (p.y * 1.5) ** 2) * 2.0) if p.z > 0.4 else 0.0
        v.co.z += sag + 0.012 * noise.fractal(p * 6.0, 0.5, 2.0, 3)
    bm.to_mesh(mat.data)
    bm.free()
    parts.append(mat)
    for s in (-0.62, 0.55):
        parts.append(box((0.5, 0.2, 0.34), (s, 0.28, 0.66), cl, rot=(0, R.uniform(-0.3, 0.3), 0), bevel=0.07))
    o = K3.join_all(parts, "divan")
    age(o, 0.002, 5, 0.2)
    K.uv_cube(o)
    return o


PIECES = [("table", table), ("stool", stool), ("chest", chest), ("chest_b", K.seeded(chest, 77)),
          ("barrel", barrel), ("divan", divan)]
VIEWS = dict(K.VIEWS)
VIEWS.update(K3.V3)

if __name__ == "__main__":
    only = [a for a in sys.argv if a.startswith("--only=")]
    want = only[0].split("=")[1].split(",") if only else None
    for i, (name, fn) in enumerate(PIECES):
        if want and name not in want:
            continue
        K.clear()
        R.seed(500 + i)
        K.RND.seed(500 + i)
        o = fn()
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        K.export(o, name)
        print("exported", name, len(o.data.polygons), "faces")
        K.render_piece(o, name, *VIEWS[name])
