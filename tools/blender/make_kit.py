"""Builds the palace kit and exports glTF for Godot.
Mood reference: Prince of Persia - Warrior Within. Dark, damp, grey, algae-eaten, barely standing.
Style reference: Newar / Rana-era Nepali palace and Indian haveli craft, abandoned for centuries:
  thin red brick under peeling lime plaster, cusped (multifoil) arched doorways, carved wooden
  frames with struts, lattice windows (ankhi jhyal), stepped stone plinths, bracketed columns,
  carved almirahs with brass studs, tattered canopy beds. Everything is chipped and cracked.

Run:  /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/make_kit.py
Outputs: game/assets/kit/*.gltf (+ tex/*.png) and tools/blender/preview_*.png for review.
Units are metres. Pieces sit on the floor (Blender z=0 = Godot y=0), centred on their footprint.
Doorway pieces open along local X, walls are 0.3 m thick on Y. Godot +Z (front) is Blender -Y.
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Euler

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "game", "assets", "kit")
TEX = os.path.join(OUT, "tex")
os.makedirs(OUT, exist_ok=True)
import textures
if "--retex" in sys.argv or not os.path.exists(os.path.join(TEX, "plaster_brick_albedo.png")):
    textures.build_all()

RND = random.Random(11)
MATS = {}


def textured(name, tex, rough=0.92, tint=None):
    """Material with albedo + normal map from game/assets/kit/tex (UV: 1 tile = 2 m)."""
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    a = nt.nodes.new("ShaderNodeTexImage")
    a.image = bpy.data.images.load(os.path.join(TEX, tex + "_albedo.png"))
    nm = nt.nodes.new("ShaderNodeTexImage")
    nm.image = bpy.data.images.load(os.path.join(TEX, tex + "_normal.png"))
    nm.image.colorspace_settings.name = "Non-Color"
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 1.2
    nt.links.new(nm.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(a.outputs["Color"], bsdf.inputs["Base Color"])
    MATS[name] = m
    return m


def flat(name, rgb, rough=0.9, metal=0.0):
    if name not in MATS:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*rgb, 1)
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        MATS[name] = m
    return MATS[name]


WALL = lambda: textured("wall", "plaster_brick")
WOOD = lambda: textured("wood", "wood_old", 0.8)
STONE = lambda: textured("stone", "stone_old")
def _old_metal(name="brass_t", tex="brass_old"):
    new = name not in MATS
    m = textured(name, tex, 0.55)
    if new:
        m.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 0.55
    return m


BRASS = lambda: _old_metal()
CLOTH = lambda: flat("cloth", (0.07, 0.05, 0.045), 1.0)


# ---- helpers ----------------------------------------------------------------
def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for blk in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
        for b in list(blk):
            blk.remove(b)
    MATS.clear()


def uv_cube(o, scale=2.0):   # textures tile every 2 m
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=scale)
    bpy.ops.object.mode_set(mode="OBJECT")


def box(size, loc, m, rot=(0, 0, 0), bevel=0.012):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True, rotation=False)
    if bevel:
        bv = o.modifiers.new("b", "BEVEL")
        bv.width = bevel
        bv.segments = 2
        bpy.ops.object.modifier_apply(modifier="b")
    o.data.materials.append(m)
    return o


def cyl(r, h, loc, m, verts=14, r2=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r if r2 is None else r2, depth=h,
                                    vertices=verts, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.data.materials.append(m)
    return o


def sphere(r, loc, m, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=14, ring_count=8, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(m)
    return o


def prism(points, thick, m, y=0.0):
    """Extrude a 2D profile in the XZ plane along Y (centred on `y`)."""
    me = bpy.data.meshes.new("prism")
    bm = bmesh.new()
    v0 = [bm.verts.new((px, y - thick / 2, pz)) for px, pz in points]
    f = bm.faces.new(v0)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    verts = [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=verts, vec=(0, thick, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("prism", me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(m)
    return o


def join(parts, name):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    return o


def cut(target, cutter, keep=False):
    md = target.modifiers.new("cut", "BOOLEAN")
    md.operation = "DIFFERENCE"
    md.object = cutter
    md.solver = "EXACT"
    md.use_self = True            # our joined parts overlap each other
    md.use_hole_tolerant = True
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.modifier_apply(modifier="cut")
    if not keep:
        bpy.data.objects.remove(cutter, do_unlink=True)


def chip(target, spots, size=(0.2, 0.5), depth=0.12):
    """Bite irregular chunks out of the edges: spots = [(x, y, z)] points to damage near."""
    for (x, y, z) in spots:
        s = RND.uniform(*size)
        c = box((s, s * RND.uniform(0.6, 1.4), s * RND.uniform(0.5, 1.2)), (x, y, z), target.data.materials[0],
                rot=(RND.uniform(0, 1), RND.uniform(0, 1), RND.uniform(0, 1)), bevel=0)
        cut(target, c)


def arch_profile(w, spring, rise=0.45, foils=5, n=90):
    """A cusped (multifoil) pointed arch, like the doorways of Rajasthan and Rana palaces."""
    pts = [(-w / 2, 0.0), (-w / 2, spring)]
    for i in range(1, n):
        th = math.pi * i / n
        scallop = 0.92 + 0.08 * abs(math.sin(foils * th))
        px = -math.cos(th) * (w / 2) * scallop
        pz = spring + math.sin(th) * (w / 2 + rise) * scallop
        pts.append((px, pz))
    pts += [(w / 2, spring), (w / 2, 0.0)]
    return pts


def offset_profile(pts, d):
    """Grow a profile outwards by d (about its arch centre; good enough for frames)."""
    cx, cz = 0.0, pts[1][1] * 0.6
    out = []
    for px, pz in pts:
        dx, dz = px - cx, pz - cz
        L = math.hypot(dx, dz) or 1.0
        out.append((px + dx / L * d, pz + dz / L * d if pz > pts[1][1] else pz))
    return out


def wall_core(length, h=3.5, t=0.3):
    """Brick wall: stone plinth, brick body, stepped brick cornice with dentils."""
    parts = [box((length, t, h - 0.45), (0, 0, 0.35 + (h - 0.45) / 2), WALL(), bevel=0.02),
             box((length + 0.04, t + 0.14, 0.35), (0, 0, 0.175), STONE(), bevel=0.03)]
    parts.append(box((length + 0.02, t + 0.1, 0.1), (0, 0, h - 0.4), WALL(), bevel=0.015))
    parts.append(box((length + 0.04, t + 0.2, 0.14), (0, 0, h - 0.28), WALL(), bevel=0.015))
    parts.append(box((length + 0.06, t + 0.3, 0.14), (0, 0, h - 0.14), WALL(), bevel=0.015))
    for i in range(int(length / 0.22)):                       # dentils under the cornice
        parts.append(box((0.1, t + 0.18, 0.08), (-length / 2 + 0.15 + i * 0.22, 0, h - 0.43), WALL(), bevel=0.008))
    return parts


def rotate_about(objs, pivot, euler):
    """Tilt/sag a group of loose parts about a pivot (structures that are giving way)."""
    from mathutils import Matrix
    r = Euler(euler).to_matrix().to_4x4()
    m = Matrix.Translation(pivot) @ r @ Matrix.Translation(-Vector(pivot))
    for o in objs:
        o.matrix_world = m @ o.matrix_world


def groove(target, x, z, length, angle, side=1.0, width=0.025, depth=0.07):
    """A deep structural crack running diagonally across the wall face."""
    c = box((width, depth * 2, length), (x, side * 0.15, z), target.data.materials[0],
            rot=(0, angle, 0), bevel=0)
    cut(target, c)


def decay_wall(o, length, h=3.5, big=3, small=14, cracks=5, keep=0.0):
    """Chunks gone from the top, ragged holes, long cracks on both faces."""
    def px():                                                    # random x, staying out of the doorway (|x| < keep)
        while True:
            x = RND.uniform(-length / 2, length / 2)
            if abs(x) >= keep:
                return x
    for _ in range(big):                                         # big collapses along the crown
        chip(o, [(px(), RND.uniform(-0.1, 0.1), RND.uniform(h - 0.7, h))], size=(0.5, 0.9))
    chip(o, [(px(), RND.choice([-0.17, 0.17]), RND.uniform(0.2, h - 0.2)) for _ in range(small)], size=(0.15, 0.45))
    for _ in range(cracks):
        groove(o, px(), RND.uniform(0.9, 2.8), RND.uniform(0.8, 1.6), RND.uniform(-0.5, 0.5), RND.choice([-1.0, 1.0]))


# ---- pieces -----------------------------------------------------------------
def wall_plain(length=4.0):
    w = join(wall_core(length), "wall_4m")
    decay_wall(w, length, big=4, small=16, cracks=6)
    chip(w, [(length / 2, 0, 1.2)], size=(0.5, 0.8))          # a corner has crumbled
    uv_cube(w)
    return w


def wall_door(length=4.0):
    DW, SPRING = 1.6, 1.9
    prof = arch_profile(DW, SPRING, rise=0.35)
    w = join(wall_core(length), "wall_door")
    hole = prism(prof, 1.2, WALL())
    cut(w, hole)
    decay_wall(w, length, big=3, small=12, cracks=5, keep=1.5)
    frame_out = prism(offset_profile(prof, 0.14), 0.36, WOOD())
    frame_in = prism(prof, 0.5, WOOD())
    cut(frame_out, frame_in)
    chip(frame_out, [(-0.7, 0, 2.9), (0.75, 0, 1.4)], size=(0.2, 0.4))     # frame rotted through in places
    lintel = box((DW + 0.9, 0.34, 0.16), (0, 0, 3.05), WOOD(), bevel=0.02)
    strut = box((0.1, 0.3, 0.8), (DW / 2 + 0.34, 0, 2.65), WOOD(), rot=(0, 0.55, 0))   # the other strut fell
    stub = box((0.1, 0.3, 0.3), (-DW / 2 - 0.34, 0, 2.95), WOOD(), rot=(0, -0.55, 0))
    bracket = box((0.22, 0.36, 0.22), (DW / 2 + 0.52, 0, 3.05), WOOD())
    rotate_about([lintel], (DW / 2 + 0.45, 0, 3.05), (0, 0.12, 0))           # lintel sagging, slipped on one end
    parts = [w, frame_out, lintel, strut, stub, bracket]
    for i in range(7):
        if i in (1, 4):
            continue                                                           # rosettes lost
        parts.append(sphere(0.05, (-0.45 + i * 0.15, -0.18, 3.05), BRASS(), (1, 0.4, 1)))
    o = join(parts, "wall_door")
    uv_cube(o)
    return o


def wall_window(length=4.0):
    w = join(wall_core(length), "wall_window")
    cut(w, box((1.1, 1.0, 1.4), (0, 0, 2.0), WALL(), bevel=0))
    decay_wall(w, length, big=3, small=14, cracks=6, keep=0.8)
    parts = [w]
    frame = [box((1.3, 0.36, 0.1), (0, 0, 2.75), WOOD()), box((1.3, 0.36, 0.1), (0, 0, 1.25), WOOD()),
             box((0.1, 0.36, 1.6), (0.6, 0, 2.0), WOOD())]
    lat = []
    for i in range(-5, 6):
        for sgn in (1, -1):
            if RND.random() < 0.55:
                continue                                              # most of the lattice has rotted away
            lat.append(box((0.035, 0.05, 1.8), (i * 0.1, -0.02, 2.0), WOOD(), rot=(0, sgn * 0.62, 0), bevel=0))
    rotate_about(frame, (0.6, 0, 2.75), (0, 0.18, 0))                 # frame slumped on its last hinge
    rotate_about(lat, (0.6, 0, 2.75), (0, 0.18, 0))
    parts += frame + lat
    parts.append(box((1.5, 0.5, 0.1), (0, -0.2, 1.2), STONE(), rot=(0.06, 0, 0)))           # sill tipping off
    o = join(parts, "wall_window")
    uv_cube(o)
    return o


def pillar():
    MISSING_FLUTES = RND.sample(range(8), 2)
    tilt = (RND.uniform(0.03, 0.1), RND.uniform(-0.12, 0.12), RND.uniform(-0.06, 0.06))
    parts = [box((1.1, 1.1, 0.2), (0, 0, 0.1), STONE(), bevel=0.03),
             box((0.95, 0.95, 0.2), (0, 0, 0.3), STONE(), bevel=0.03),
             cyl(0.5, 0.2, (0, 0, 0.5), STONE(), 20, 0.4),
             cyl(0.34, 2.5, (0, 0, 1.7), STONE(), 16, 0.30),
             cyl(0.38, 0.12, (0, 0, 2.99), STONE(), 16, 0.38),
             cyl(0.3, 0.1, (0, 0, 3.1), STONE(), 12, 0.3)]
    for i in range(8):
        if i in MISSING_FLUTES:
            continue
        a = i * math.tau / 8
        parts.append(box((0.04, 0.04, 2.3), (math.cos(a) * 0.32, math.sin(a) * 0.32, 1.7), STONE(), bevel=0))
    cap = [box((0.5, 0.5, 0.22), (0, 0, 3.26), WOOD(), bevel=0.02), box((1.5, 0.22, 0.2), (0, 0, 3.42), WOOD(), bevel=0.02),
           box((0.12, 0.2, 0.55), (0.5, 0, 3.15), WOOD(), rot=(0, -0.7, 0), bevel=0.01),
           sphere(0.09, (0.72, 0, 3.42), WOOD(), (1, 1, 1.4))]             # one strut and one end carved; the other fell off
    rotate_about(cap, (0, 0, 3.1), tilt)                     # the bracket is slipping off the shaft
    parts += cap
    o = join(parts, "pillar")
    chip(o, [(RND.uniform(-0.4, 0.4), RND.uniform(-0.3, 0.3), RND.uniform(0.6, 2.4)) for _ in range(3)], size=(0.35, 0.6))     # chunks blown out of the shaft
    chip(o, [(0.35, 0.2, 0.15), (-0.5, 0.4, 0.2), (0.55, 0, 3.45)], size=(0.2, 0.4))
    groove(o, 0.0, 2.0, 1.4, 0.05, 1.0, 0.03, 0.4)
    uv_cube(o)
    return o


def bed():
    """Collapsed carved bed: a leg gone and the frame slumped, canopy half fallen, mattress rotted through."""
    frame = [box((2.0, 1.15, 0.2), (0, 0, 0.42), WOOD(), bevel=0.02), box((1.9, 1.05, 0.12), (0, 0, 0.58), CLOTH(), bevel=0.04)]
    legs = []
    for x in (-0.92, 0.92):
        for y in (-0.52, 0.52):
            if (x, y) == (0.92, 0.52):
                continue                                                     # this leg collapsed
            legs += [cyl(0.05, 0.34, (x, y, 0.17), WOOD(), 10, 0.045), sphere(0.075, (x, y, 0.30), WOOD())]
    rotate_about(frame, (-0.92, -0.52, 0.2), (0.0, 0.0, 0.0))
    rotate_about(frame, (-0.92, 0.0, 0.3), (0.0, 0.18, 0.0))               # foot of the bed sagged to the floor
    posts = []
    for x in (-0.92, 0.92):
        for y in (-0.52, 0.52):
            posts.append(cyl(0.04, 1.9, (x, y, 1.15), WOOD(), 10, 0.035))
    rotate_about(posts[2:], (0.0, 0.0, 0.2), (0.0, 0.35, 0.1))             # canopy posts leaning
    rotate_about([posts[3]], (0.92, 0.52, 0.2), (0.4, 0.0, 0.0))
    head = [box((0.1, 1.15, 0.9), (-1.0, 0, 0.95), WOOD(), bevel=0.02)]
    for i in range(-4, 5):
        if i in (-1, 2):
            continue
        head.append(box((0.04, 0.04, 0.5), (-1.06, i * 0.11, 1.55), WOOD(), bevel=0))
    cloth = []
    for i in range(6):
        x = -0.8 + i * 0.33 + RND.uniform(-0.05, 0.05)
        ln = RND.uniform(0.3, 1.0)
        cloth.append(box((RND.uniform(0.08, 0.2), 0.012, ln), (x, 0.53, 1.6 - ln / 2), CLOTH(),
                         rot=(RND.uniform(-0.1, 0.1), 0, RND.uniform(-0.2, 0.2)), bevel=0))
    heap = [box((0.9, 0.5, 0.05), (0.5, 0.15, 0.1), CLOTH(), rot=(0.1, 0.1, 0.4), bevel=0.02)]   # canopy that already fell
    o = join(frame + legs + posts + head + cloth + heap, "bed")
    chip(o, [(0.5, 0.0, 0.58), (-0.2, 0.3, 0.6)], size=(0.3, 0.5))        # hole rotted through the mattress
    uv_cube(o)
    return o


def locker():
    """Carved almirah, barely standing. Matches game/hiding/locker.gd: 1.0 x 0.9 x 2.0 with a band
    of 3 cm cracks at eye height. Godot +Z (front) is Blender -Y."""
    W, D, H, T = 1.0, 0.9, 2.0, 0.08
    fy = -D / 2 + 0.03
    body = [box((W, T, H), (0, D / 2 - T / 2, H / 2), WOOD()),
            box((T, D, H), (-W / 2 + T / 2, 0, H / 2), WOOD()),
            box((T, D, H), (W / 2 - T / 2, 0, H / 2), WOOD()),
            box((W, D, T), (0, 0, T / 2), WOOD()),
            box((W + 0.1, D + 0.1, 0.06), (0, 0, H + 0.03), WOOD(), bevel=0.02)]
    door = [box((W, 0.04, 1.35), (0, fy, 0.675), WOOD()), box((W, 0.04, 0.2), (0, fy, 1.9), WOOD())]
    for sx in (-0.455, 0.455):
        door.append(box((0.09, 0.04, 0.45), (sx, fy, 1.575), WOOD()))
    for sx in (-0.34, -0.17, 0.0, 0.17, 0.34):
        door.append(box((0.14, 0.04, 0.45), (sx, fy, 1.575), WOOD()))
    lower = []
    for sx in (-0.23, 0.23):
        lower += [box((0.38, 0.03, 1.0), (sx, fy - 0.025, 0.7), WOOD(), bevel=0.01),
                  box((0.26, 0.03, 0.82), (sx, fy - 0.045, 0.7), WOOD(), bevel=0.01)]
        for zz in (0.3, 0.7, 1.1):
            if RND.random() < 0.4:
                continue                                                      # studs lost
            lower.append(cyl(0.022, 0.03, (sx, fy - 0.07, zz), BRASS(), 8, rot=(math.pi / 2, 0, 0)))
    lower.append(box((0.04, 0.04, 0.3), (0.0, fy - 0.03, 0.9), BRASS(), bevel=0.01))
    rotate_about(door[:1] + lower, (-0.5, fy, 0.0), (0.0, 0.0, 0.0))
    rotate_about(door[:1] + lower, (0.5, fy, 0.675), (0.0, 0.0, 0.14))    # lower door dropped off its top hinge
    crest = [box((0.16, 0.05, 0.05 + 0.05 * (2 - abs(i - 2))), (-0.32 + i * 0.16, fy, 2.08 + 0.025 * (2 - abs(i - 2))), WOOD())
             for i in (0, 1, 3)]                                               # cresting mostly broken away
    feet = [box((0.12, 0.12, 0.1), (sx, -D / 2 + 0.08, 0.05), WOOD()) for sx in (-0.4,)]
    rotate_about(body, (0.0, 0.0, 0.0), (0.0, 0.025, 0.0))                  # whole thing leaning
    o = join(body + door + lower + crest + feet, "locker")
    chip(o, [(-0.5, -0.1, 1.0), (0.5, 0.2, 0.15), (0.0, 0.43, 1.2)], size=(0.15, 0.3), depth=0.1)      # boards rotted through
    uv_cube(o)
    return o


def chest():
    base = [box((1.0, 0.55, 0.5), (0, 0, 0.35), WOOD(), bevel=0.02)]
    for sx in (-0.4, 0.4):
        base.append(box((0.07, 0.6, 0.62), (sx, 0, 0.45), BRASS(), bevel=0.01))
    lid = [box((1.04, 0.59, 0.18), (0, 0, 0.68), WOOD(), bevel=0.03)]
    rotate_about(lid, (0, 0.28, 0.6), (0.7, 0.05, 0.0))                       # lid broken open on one hinge
    o = join(base + lid, "chest")
    chip(o, [(0.4, -0.28, 0.4), (-0.45, 0, 0.55)], size=(0.15, 0.3), depth=0.1)
    uv_cube(o)
    return o


def diya_stand():
    """Brass lamp stand, bent over and tarnished green."""
    parts = [cyl(0.16, 0.05, (0, 0, 0.03), BRASS(), 16, 0.14), cyl(0.03, 1.0, (0, 0, 0.55), BRASS(), 10, 0.025),
             cyl(0.07, 0.06, (0, 0, 0.6), BRASS(), 12, 0.04)]
    top = [cyl(0.10, 0.05, (0, 0, 1.08), BRASS(), 14, 0.06)]
    for a in range(5):
        if a == 2:
            continue
        ang = a * math.tau / 5
        top.append(box((0.03, 0.03, 0.2), (math.cos(ang) * 0.12, math.sin(ang) * 0.12, 1.2), BRASS(), bevel=0))
        top.append(sphere(0.035, (math.cos(ang) * 0.14, math.sin(ang) * 0.14, 1.32), BRASS(), (1, 1, 0.7)))
    rotate_about(top, (0, 0, 0.9), (0.0, 0.5, 0.0))                           # bent over
    return join(parts + top, "diya_stand")


def rubble():
    """A heap of fallen masonry, for the foot of broken walls."""
    parts = []
    for _ in range(26):
        r = RND.uniform(0.08, 0.3)
        d = RND.uniform(0.0, 0.8)
        a = RND.uniform(0, math.tau)
        mm = WALL() if RND.random() < 0.6 else STONE()
        parts.append(box((r * RND.uniform(1, 2), r * RND.uniform(1, 1.8), r * RND.uniform(0.8, 1.4)),
                         (math.cos(a) * d, math.sin(a) * d * 0.8, r * 0.4 + 0.25 * max(0, 0.8 - d)), mm,
                         rot=(RND.uniform(0, 3), RND.uniform(0, 3), RND.uniform(0, 3)), bevel=0.02))
    o = join(parts, "rubble")
    uv_cube(o)
    return o


def seeded(fn, seed):
    def run():
        RND.seed(seed)
        return fn()
    return run


PIECES = [("wall_4m", wall_plain), ("wall_door", wall_door), ("wall_window", wall_window),
          ("pillar", pillar), ("pillar_b", seeded(pillar, 101)), ("pillar_c", seeded(pillar, 202)),
          ("bed", bed), ("locker", locker), ("chest", chest), ("chest_b", seeded(chest, 77)),
          ("diya_stand", diya_stand),
          ("rubble", rubble), ("rubble_b", seeded(rubble, 303)), ("rubble_c", seeded(rubble, 404))]


def export(o, name):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    # separate files so every piece shares the same texture PNGs in tex/ (embedding copied them per piece)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".gltf"), export_format="GLTF_SEPARATE",
                              export_texture_dir="tex", use_selection=True)


def render_piece(o, name, cam_loc, target):
    sc = bpy.context.scene
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -0.001))
    fl = bpy.context.active_object
    fl.data.materials.append(flat("floor", (0.1, 0.09, 0.08)))
    bpy.ops.object.light_add(type="SUN", rotation=(math.radians(55), 0, math.radians(30)))
    bpy.context.active_object.data.energy = 2.5
    bpy.ops.object.light_add(type="POINT", location=(1.8, -2.2, 2.4))
    bpy.context.active_object.data.energy = 600
    bpy.context.active_object.data.color = (1.0, 0.65, 0.35)
    bpy.ops.object.camera_add(location=cam_loc)
    cam = bpy.context.active_object
    d = Vector(target) - Vector(cam_loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 35
    sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = 900, 700
    sc.world = bpy.data.worlds.new("w")
    sc.world.color = (0.08, 0.08, 0.1)
    sc.render.filepath = os.path.join(HERE, "preview_%s.png" % name)
    bpy.ops.render.render(write_still=True)


VIEWS = {"wall_4m": ((4.5, -6, 2.4), (0, 0, 1.7)), "wall_door": ((3.5, -6.5, 2.2), (0, 0, 1.7)),
         "wall_window": ((3.5, -6.5, 2.2), (0, 0, 1.8)), "pillar": ((3.6, -5.2, 2.6), (0, 0, 1.7)),
         "bed": ((3.4, -3.8, 2.2), (0, 0, 0.9)), "locker": ((2.2, -3.3, 1.8), (0, 0, 1.0)),
         "chest": ((1.8, -2.4, 1.2), (0, 0, 0.35)), "rubble": ((2.2, -3.0, 1.4), (0, 0, 0.3)), "rubble_b": ((2.2, -3.0, 1.4), (0, 0, 0.3)), "rubble_c": ((2.2, -3.0, 1.4), (0, 0, 0.3)), "pillar_b": ((3.6, -5.2, 2.6), (0, 0, 1.7)), "pillar_c": ((3.6, -5.2, 2.6), (0, 0, 1.7)), "chest_b": ((1.8, -2.4, 1.2), (0, 0, 0.35)), "diya_stand": ((1.4, -2.0, 1.2), (0, 0, 0.7))}

if __name__ == "__main__":
    only = [a for a in sys.argv if a.startswith("--only=")]
    want = only[0].split("=")[1].split(",") if only else None
    for name, fn in PIECES:
        if want and name not in want:
            continue
        clear()
        o = fn()
        o.location = (0, 0, 0)
        export(o, name)
        print("exported", name, len(o.data.polygons), "faces")
        render_piece(o, name, *VIEWS[name])
