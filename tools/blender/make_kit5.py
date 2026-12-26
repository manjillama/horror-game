"""Detailed pillars and walls (high-poly): real displaced plaster that has fallen away to expose coursed
brick, noisy cracks, fluted stone shafts with entasis, lotus-petal bases and bracketed carved capitals.

Run:  Blender -b -P tools/blender/make_kit5.py [-- --only=pillar,wall_4m]
Overrides pieces of the same names written by make_kit.py.
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, noise
sys.argv = [a for a in sys.argv]
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_kit as K

PHOTO = os.path.abspath(os.path.join(K.ROOT, "game", "assets", "photo"))


def brick_mat():
    if "brick_exposed" in K.MATS:
        return K.MATS["brick_exposed"]
    m = bpy.data.materials.new("brick_exposed")
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    a = nt.nodes.new("ShaderNodeTexImage")
    a.image = bpy.data.images.load(os.path.join(PHOTO, "medieval_red_brick_diff.jpg"))
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = bpy.data.images.load(os.path.join(PHOTO, "medieval_red_brick_nor.jpg"))
    n.image.colorspace_settings.name = "Non-Color"
    r = nt.nodes.new("ShaderNodeTexImage")
    r.image = bpy.data.images.load(os.path.join(PHOTO, "medieval_red_brick_rough.jpg"))
    r.image.colorspace_settings.name = "Non-Color"
    # darken: centuries of soot and damp
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    mix.inputs[7].default_value = (0.42, 0.40, 0.38, 1)
    nt.links.new(a.outputs["Color"], mix.inputs[6])
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
    nt.links.new(r.outputs["Color"], b.inputs["Roughness"])
    K.MATS["brick_exposed"] = m
    return m


def _fbm(p, h=0.5, lac=2.0, octv=4):
    return noise.fractal(p, h, lac, octv) * 0.5 + 0.5


def refine(bm, max_len, passes=7, tris=False):
    """Halve every too-long edge until none is. `tris`: for meshes with triangles (booleans), split by
    centre-point triangle fans instead, which Blender's grid fill cannot do safely."""
    for _ in range(passes):
        long = [e for e in bm.edges if e.calc_length() > max_len]
        if not long:
            break
        if tris:
            bmesh.ops.triangulate(bm, faces=list(bm.faces))
            bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=False,
                                      use_single_edge=False, smooth=0.0) if False else None
            # split each long edge at its midpoint (the neighbouring triangles are re-triangulated)
            res = bmesh.ops.bisect_edges(bm, edges=long, cuts=1)
            bmesh.ops.triangulate(bm, faces=list(bm.faces))
        else:
            bmesh.ops.subdivide_edges(bm, edges=long, cuts=1, use_grid_fill=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])


def weather_wall(o, seed=0, missing=0.38, h=3.5):
    """Subdivide the wall, push plaster inward where it has fallen, and expose coursed brick there."""
    brick = brick_mat()
    o.data.materials.append(brick)
    bidx = len(o.data.materials) - 1
    bm = bmesh.new()
    bm.from_mesh(o.data)
    refine(bm, 0.07)
    bm.normal_update()
    off = Vector((seed * 7.1, seed * 3.3, seed * 5.9))
    BH, BW = 0.075, 0.24
    for v in bm.verts:
        p = v.co
        n = v.normal
        face_wall = abs(n.y) > 0.6
        if not face_wall:
            continue
        side = 1.0 if n.y > 0 else -1.0
        q = Vector((p.x, p.y * 0.0 + side * 3.1, p.z)) + off
        # where the plaster survives: damp climbs the wall, the crown is exposed to rain
        height_bias = 0.22 * (1.0 - min(p.z / 0.9, 1.0)) + 0.18 * max(0.0, (p.z - (h - 0.8)) / 0.8)
        m = _fbm(q * 0.9, 0.55, 2.1, 5) + height_bias
        s = min(max((m - missing) / 0.05, 0.0), 1.0)     # 1 = plaster present
        s = s * s * (3 - 2 * s)
        d = 0.0
        # plaster skin: swell and dents, hairline cracks
        wav = 0.009 * noise.fractal(q * 2.4, 0.5, 2.0, 3) + 0.0025 * noise.noise(q * 17.0)
        crack_d = noise.voronoi(q * 1.7)[0]
        cr = (crack_d[1] - crack_d[0])
        crack = max(0.0, 0.035 - cr) / 0.035 if _fbm(q * 0.5) > 0.42 else 0.0
        d += s * (wav - 0.007 * crack)
        # exposed brick: recessed, coursed, each brick a little proud or sunken, mortar raked back
        e = 1.0 - s
        if e > 0.0:
            row = math.floor(p.z / BH)
            u = (p.x + (0.5 * BW if row % 2 else 0.0)) / BW
            fu = u - math.floor(u)
            fv = p.z / BH - row
            mortar = 1.0 if (fu < 0.045 or fu > 0.955 or fv < 0.09 or fv > 0.97) else 0.0
            rnd = noise.noise(Vector((math.floor(u) * 1.7 + row * 3.1, row * 0.9, seed))) * 0.004
            weather = 0.003 * noise.noise(q * 40.0)
            d += e * (-0.032 - mortar * 0.011 + rnd + weather)
        v.co = p + n * d
    # faces that are mostly exposed take the brick material
    bm.normal_update()
    for f in bm.faces:
        if abs(f.normal.y) < 0.6:
            continue
        side = 1.0 if f.normal.y > 0 else -1.0
        c = f.calc_center_median()
        q = Vector((c.x, side * 3.1, c.z)) + off
        height_bias = 0.22 * (1.0 - min(c.z / 0.9, 1.0)) + 0.18 * max(0.0, (c.z - (h - 0.8)) / 0.8)
        if _fbm(q * 0.9, 0.55, 2.1, 5) + height_bias < missing + 0.015:
            f.material_index = bidx
    bm.to_mesh(o.data)
    bm.free()
    o.data.update()
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    K.uv_cube(o)


def wall_plain(length=4.0):
    K.RND.seed(5)
    w = K.join(K.wall_core(length), "wall_4m")
    K.decay_wall(w, length, big=4, small=10, cracks=3)
    K.chip(w, [(length / 2, 0, 1.2)], size=(0.5, 0.8))
    weather_wall(w, seed=1)
    return w


def wall_door(length=4.0):
    K.RND.seed(6)
    DW, SPRING = 1.6, 1.9
    prof = K.arch_profile(DW, SPRING, rise=0.35)
    w = K.join(K.wall_core(length), "wall_door")
    K.cut(w, K.prism(prof, 1.2, K.WALL()))
    K.decay_wall(w, length, big=3, small=8, cracks=3, keep=1.5)
    weather_wall(w, seed=2)
    frame_out = K.prism(K.offset_profile(prof, 0.14), 0.36, K.WOOD())
    K.cut(frame_out, K.prism(prof, 0.5, K.WOOD()))
    K.chip(frame_out, [(-0.7, 0, 2.9), (0.75, 0, 1.4)], size=(0.2, 0.4))
    lintel = K.box((DW + 0.9, 0.34, 0.16), (0, 0, 3.05), K.WOOD(), bevel=0.02)
    strut = K.box((0.1, 0.3, 0.8), (DW / 2 + 0.34, 0, 2.65), K.WOOD(), rot=(0, 0.55, 0))
    stub = K.box((0.1, 0.3, 0.3), (-DW / 2 - 0.34, 0, 2.95), K.WOOD(), rot=(0, -0.55, 0))
    bracket = K.box((0.22, 0.36, 0.22), (DW / 2 + 0.52, 0, 3.05), K.WOOD())
    K.rotate_about([lintel], (DW / 2 + 0.45, 0, 3.05), (0, 0.12, 0))
    parts = [frame_out, lintel, strut, stub, bracket]
    for i in range(7):
        if i in (1, 4):
            continue
        parts.append(K.sphere(0.05, (-0.45 + i * 0.15, -0.18, 3.05), K.BRASS(), (1, 0.4, 1)))
    # wooden parts are joined separately so the wall keeps its brick material slot
    wood = K.join(parts, "door_wood")
    K.uv_cube(wood)
    bpy.ops.object.select_all(action="DESELECT")
    w.select_set(True)
    wood.select_set(True)
    bpy.context.view_layer.objects.active = w
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = "wall_door"
    return o


def wall_window(length=4.0):
    K.RND.seed(7)
    w = K.join(K.wall_core(length), "wall_window")
    K.cut(w, K.box((1.1, 1.0, 1.4), (0, 0, 2.0), K.WALL(), bevel=0))
    K.decay_wall(w, length, big=3, small=8, cracks=3, keep=0.8)
    weather_wall(w, seed=3)
    frame = [K.box((1.3, 0.36, 0.1), (0, 0, 2.75), K.WOOD()), K.box((1.3, 0.36, 0.1), (0, 0, 1.25), K.WOOD()),
             K.box((0.1, 0.36, 1.6), (0.6, 0, 2.0), K.WOOD())]
    lat = []
    for i in range(-5, 6):
        for sgn in (1, -1):
            if K.RND.random() < 0.55:
                continue
            lat.append(K.box((0.035, 0.05, 1.8), (i * 0.1, -0.02, 2.0), K.WOOD(), rot=(0, sgn * 0.62, 0), bevel=0))
    K.rotate_about(frame, (0.6, 0, 2.75), (0, 0.18, 0))
    K.rotate_about(lat, (0.6, 0, 2.75), (0, 0.18, 0))
    parts = frame + lat + [K.box((1.5, 0.5, 0.1), (0, -0.2, 1.2), K.STONE(), rot=(0.06, 0, 0))]
    extra = K.join(parts, "win_extra")
    K.uv_cube(extra)
    bpy.ops.object.select_all(action="DESELECT")
    w.select_set(True)
    extra.select_set(True)
    bpy.context.view_layer.objects.active = w
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = "wall_window"
    return o


# ---- pillar ------------------------------------------------------------------
def lathe(profile, steps=56):
    """Revolve a (radius, z) profile about the Z axis."""
    me = bpy.data.meshes.new("lathe")
    bm = bmesh.new()
    vs = [bm.verts.new((r, 0, z)) for r, z in profile]
    es = [bm.edges.new((vs[i], vs[i + 1])) for i in range(len(vs) - 1)]
    bmesh.ops.spin(bm, geom=vs + es, cent=(0, 0, 0), axis=(0, 0, 1), angle=math.tau, steps=steps)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("lathe", me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(K.STONE())
    return o


def shaft_profile():
    pts = []
    n = 40
    z0, z1 = 0.62, 2.98
    for i in range(n + 1):
        t = i / n
        z = z0 + (z1 - z0) * t
        r = 0.36 - 0.07 * t + 0.022 * math.sin(math.pi * t)       # taper plus a gentle swell (entasis)
        pts.append((r, z))
    return pts


def pillar():
    seed = K.RND.randint(0, 999)
    prof = [(0.0, 0.0), (0.58, 0.0), (0.58, 0.06), (0.54, 0.09), (0.54, 0.22), (0.5, 0.25), (0.5, 0.3),
            (0.44, 0.34), (0.42, 0.4), (0.44, 0.46), (0.40, 0.52), (0.37, 0.58)]
    prof += shaft_profile()
    # neck: bead, fillet, torus-like astragal, square-ish necking
    top = 2.98
    prof += [(0.31, top + 0.02), (0.34, top + 0.05), (0.36, top + 0.09), (0.33, top + 0.13), (0.30, top + 0.16),
             (0.30, top + 0.2), (0.0, top + 0.2)]
    o = lathe(prof, 64)
    # lotus petals around the base and the neck
    parts = [o]
    for ring_z, rad, cnt, ps in [(0.46, 0.44, 20, 1.0), (top + 0.06, 0.36, 16, 0.6)]:
        for i in range(cnt):
            a = i * math.tau / cnt
            pt = K.sphere(0.07 * ps, (math.cos(a) * rad, math.sin(a) * rad, ring_z), K.STONE(), (1.0, 0.45, 1.7))
            pt.rotation_euler = (0, 0, a + math.pi / 2)
            bpy.ops.object.transform_apply(rotation=True)
            parts.append(pt)
    sq = K.box((1.14, 1.14, 0.2), (0, 0, 0.0), K.STONE(), bevel=0.03)
    sq.location.z = -0.0
    parts.append(K.box((1.2, 1.2, 0.14), (0, 0, -0.07 + 0.0), K.STONE(), bevel=0.04))
    cap_z = top + 0.2
    tilt = (K.RND.uniform(0.03, 0.08), K.RND.uniform(-0.1, 0.1), K.RND.uniform(-0.05, 0.05))
    cap = [K.box((0.56, 0.56, 0.16), (0, 0, cap_z + 0.08), K.WOOD(), bevel=0.02),
           K.box((0.7, 0.7, 0.08), (0, 0, cap_z + 0.2), K.WOOD(), bevel=0.015)]
    # two-tier carved beam, cusped ends
    for k, (w, hh, z) in enumerate([(1.6, 0.2, cap_z + 0.34), (1.4, 0.16, cap_z + 0.52), (1.1, 0.12, cap_z + 0.66)]):
        cap.append(K.box((w, 0.24 - 0.02 * k, hh), (0, 0, z), K.WOOD(), bevel=0.015))
    # ogee brackets, one side snapped off
    ogee = [(0.0, 0.0), (0.1, 0.0), (0.1, 0.22), (0.2, 0.4), (0.42, 0.5), (0.58, 0.46), (0.6, 0.55), (0.4, 0.62),
            (0.2, 0.55), (0.0, 0.34)]
    br = K.prism([(x + 0.1, z) for x, z in ogee], 0.14, K.WOOD())
    br.location = (0, 0, cap_z + 0.1)
    cap.append(br)
    bl = K.prism([(-x - 0.1, z) for x, z in ogee][::-1], 0.14, K.WOOD())
    bl.location = (0, 0, cap_z + 0.1)
    if K.RND.random() < 0.6:
        K.chip(bl, [(-0.45, 0, cap_z + 0.5)], size=(0.4, 0.5))
    cap.append(bl)
    for sx in (-0.76, 0.76):
        cap.append(K.sphere(0.07, (sx, 0, cap_z + 0.52), K.WOOD(), (1, 1, 1.5)))         # carved bud ends
        # hanging lotus bud
    cap.append(K.sphere(0.06, (0.0, 0.0, cap_z - 0.02), K.BRASS(), (1, 1, 1.5)))
    K.rotate_about(cap, (0, 0, cap_z), tilt)
    parts += cap
    shaft = K.join(parts, "pillar")
    # structural damage while the mesh is still light, then weather it
    K.chip(shaft, [(K.RND.uniform(-0.4, 0.4), K.RND.uniform(-0.3, 0.3), K.RND.uniform(0.9, 2.4)) for _ in range(2)],
           size=(0.4, 0.6))
    K.groove(shaft, 0.0, 2.0, 1.4, 0.05, 1.0, 0.03, 0.4)
    bm = bmesh.new()
    bm.from_mesh(shaft.data)
    refine(bm, 0.10, 6, tris=True)
    bm.normal_update()
    for v in bm.verts:
        p = v.co
        r = math.hypot(p.x, p.y)
        if r < 0.05:
            continue
        n = v.normal
        d = 0.0
        stone = p.z < top + 0.21
        # fluting on the shaft only
        if 0.7 < p.z < 2.95 and r < 0.44:
            th = math.atan2(p.y, p.x)
            d -= 0.016 * (0.5 - 0.5 * math.cos(th * 16.0)) ** 0.7
        q = p * 1.6 + Vector((seed, 0, 0))
        if stone:
            d += 0.006 * noise.fractal(q * 1.5, 0.5, 2.0, 3) + 0.0015 * noise.noise(p * 24.0)
            # eroded stone: irregular hollows, more toward the foot (damp) and the top (rain)
            m = noise.fractal(q * 0.9, 0.5, 2.2, 3) + 0.18 * max(0.0, 1.0 - p.z / 1.0)
            if m > 0.26:
                d -= 0.035 * min((m - 0.26) / 0.14, 1.0)
        else:
            d += 0.004 * noise.fractal(q * 2.0, 0.5, 2.0, 2)       # carved timber: only a little checking
        v.co = p + n * d
    bm.to_mesh(shaft.data)
    bm.free()
    shaft.data.update()
    bpy.context.view_layer.objects.active = shaft
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    K.uv_cube(shaft)
    return shaft


PIECES = [("wall_4m", wall_plain), ("wall_door", wall_door), ("wall_window", wall_window),
          ("pillar", pillar), ("pillar_b", K.seeded(pillar, 101)), ("pillar_c", K.seeded(pillar, 202))]

if __name__ == "__main__":
    only = [a for a in sys.argv if a.startswith("--only=")]
    want = only[0].split("=")[1].split(",") if only else None
    for name, fn in PIECES:
        if want and name not in want:
            continue
        K.clear()
        o = fn()
        o.location = (0, 0, 0)
        K.export(o, name)
        print("exported", name, len(o.data.polygons), "faces")
        K.render_piece(o, name, *K.VIEWS[name])
