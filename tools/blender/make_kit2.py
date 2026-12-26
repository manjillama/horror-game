"""Dressing kit #2: curtains, paintings, broken stairs, fireplace, dead lamps, plants, trees.
Run:  Blender -b -P make_kit2.py [-- --only=a,b]
Wall-mounted pieces: back at y=0, protruding toward -Y (Godot +Z)."""
import bpy, math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_kit as K
from make_kit import (box, cyl, sphere, uv_cube, chip, rotate_about, flat, WOOD, STONE, BRASS, RND, MATS, clear,
                      export, render_piece, textured, TEX)


def join(parts, name):
    o = K.join(parts, name)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)   # first part's offset/rotation must not leak
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    return o


def LEAF():
    return textured("leaves", "leaves", 0.85)


def BARK():
    return textured("bark", "bark", 0.95)


def painted(name, tex):
    if name not in MATS:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        a = m.node_tree.nodes.new("ShaderNodeTexImage")
        a.image = bpy.data.images.load(os.path.join(TEX, tex + ".png"))
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Roughness"].default_value = 0.8
        m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
        MATS[name] = m
    return MATS[name]


def painting(tex, w, h, tilt=0.0):
    frame = box((w + 0.16, 0.06, h + 0.16), (0, -0.03, 0), WOOD(), bevel=0.02)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, -0.065, 0), rotation=(math.pi / 2, 0, 0))
    cv = bpy.context.active_object
    cv.scale = (w, h, 1)
    bpy.ops.object.transform_apply(scale=True)
    cv.data.materials.append(painted(tex, tex))
    cv.location.z = 0
    parts = [frame, cv]
    for p in parts:
        p.location.z += 1.0
    o = join(parts, tex)
    o.rotation_euler = (0, tilt, 0)
    uv_cube(frame) if False else None
    return o


def painting_a(): return painting("painting_a", 0.8, 1.1, 0.0)
def painting_b(): return painting("painting_b", 0.8, 1.1, 0.12)       # hangs crooked
def painting_c(): return painting("painting_c", 1.4, 0.9, 0.0)


def curtain():
    cl = flat("curtain", (0.16, 0.035, 0.04), 1.0)
    parts = [cyl(0.02, 1.7, (0, -0.1, 3.0), BRASS(), 8, rot=(0, math.pi / 2, 0))]
    for i in range(8):
        x = -0.72 + i * 0.205
        L = RND.uniform(1.2, 2.25) if i not in (3, 4) else RND.uniform(0.5, 1.0)   # torn gap in the middle
        y = -0.1 - 0.05 * math.sin(i * 1.7) - RND.uniform(0, 0.05)
        parts.append(box((0.19, 0.025, L), (x, y, 2.95 - L / 2), cl, rot=(RND.uniform(-0.05, 0.1), 0, RND.uniform(-0.04, 0.04)), bevel=0))
        parts.append(cyl(0.03, 0.02, (x, -0.1, 3.0), BRASS(), 8, rot=(0, math.pi / 2, 0)))
    return join(parts, "curtain")


def stairs_broken():
    """Ascends along +X from x=0; the upper flight has collapsed."""
    parts = []
    for i in range(10):
        hgt = 0.22 * (i + 1)
        if i in (6, 7):
            continue                                              # missing steps
        w = 1.6 if i < 5 else 0.8
        parts.append(box((0.32, w, hgt), (i * 0.3 + 0.16, 0, hgt / 2), STONE(), bevel=0.02))
    parts.append(box((1.6, 0.2, 1.0), (0.8, -0.9, 0.5), STONE(), bevel=0.02))
    parts.append(box((0.5, 0.2, 1.7), (0.25, 0.9, 0.85), STONE(), bevel=0.02))
    for k in range(7):
        a = RND.uniform(0, 6)
        parts.append(box((0.2, 0.25, 0.14), (1.9 + RND.uniform(0, 0.8), RND.uniform(-0.5, 0.5), 0.07), STONE(),
                         rot=(a, a * 0.6, a * 1.3), bevel=0.02))
    o = join(parts, "stairs_broken")
    uv_cube(o)
    return o


def fireplace():
    p = [box((0.5, 0.5, 1.5), (-0.75, -0.25, 0.75), STONE()), box((0.5, 0.5, 1.5), (0.75, -0.25, 0.75), STONE()),
         box((2.3, 0.55, 0.3), (0, -0.27, 1.5), STONE()), box((2.5, 0.7, 0.1), (0, -0.33, 1.7), WOOD()),
         box((1.0, 0.1, 1.5), (0, -0.05, 0.75), flat("soot", (0.02, 0.02, 0.02), 1.0)),
         box((1.3, 0.5, 0.06), (0, -0.25, 0.03), flat("ash", (0.09, 0.085, 0.08), 1.0)),
         box((1.1, 0.5, 1.8), (0, -0.25, 2.65), STONE())]
    for k in range(4):
        p.append(cyl(0.05, 0.6, (RND.uniform(-0.4, 0.4), -0.25 - RND.uniform(0, 0.1), 0.1), WOOD(), 8,
                     rot=(0.2, RND.uniform(0.6, 1.5), RND.uniform(0, 3))))
    o = join(p, "fireplace")
    chip(o, [(0.75, -0.5, 1.2), (-0.7, -0.5, 1.45)], size=(0.15, 0.3), depth=0.1)
    uv_cube(o)
    return o


def wall_lamp():
    """A centuries-old hurricane/oil lamp: rusted iron bracket and cage, squat dull-brass fount, smoked,
    cracked, broken-topped chimney, soot trail on the wall behind."""
    iron = textured("iron_t", "iron_old", 0.8)
    glass = flat("glass_smoke", (0.025, 0.022, 0.02), 0.3, 0.0)
    soot = flat("soot", (0.015, 0.014, 0.013), 1.0)
    p = [box((0.10, 0.025, 0.26), (0, -0.012, 1.85), iron, bevel=0.004),
         box((0.025, 0.22, 0.025), (0, -0.12, 1.78), iron, rot=(0.12, 0, 0), bevel=0.003),
         box((0.02, 0.02, 0.2), (0, -0.2, 1.88), iron, rot=(0, 0, 0), bevel=0.003),
         cyl(0.06, 0.02, (0, -0.24, 1.76), iron, 10),
         cyl(0.05, 0.06, (0, -0.24, 1.81), BRASS(), 12, 0.065),
         cyl(0.02, 0.025, (0, -0.24, 1.855), BRASS(), 8),
         cyl(0.034, 0.15, (0.004, -0.24, 1.94), glass, 12, 0.026, rot=(0.05, 0, 0.03)),
         cyl(0.052, 0.07, (0, -0.24, 1.9), glass, 12, 0.038),
         cyl(0.034, 0.012, (0.012, -0.24, 2.03), iron, 10),
         box((0.18, 0.012, 0.012), (0, -0.2, 2.0), iron, bevel=0),
         box((0.07, 0.005, 0.7), (0, -0.003, 2.28), soot, bevel=0)]
    for ang in (0.6, 2.1, 3.6, 5.1):
        p.append(box((0.006, 0.006, 0.17), (math.cos(ang) * 0.052, -0.24 + math.sin(ang) * 0.052, 1.93), iron, bevel=0))
    return join(p, "wall_lamp")


def strand(parts, x, z0, length, y=-0.04, leaf_n=None):
    n = leaf_n or int(length / 0.12)
    parts.append(box((0.012, 0.012, length), (x, y, z0 - length / 2), BARK(), bevel=0))
    for k in range(n):
        zz = z0 - RND.uniform(0, length)
        s = RND.uniform(0.07, 0.14)
        parts.append(box((s, 0.005, s * 1.3), (x + RND.uniform(-0.06, 0.06), y - RND.uniform(0.01, 0.05), zz), LEAF(), bevel=0,
                         rot=(RND.uniform(-0.5, 0.5), RND.uniform(-0.5, 0.5), RND.uniform(0, 3))))


def vines():
    p = []
    for i in range(7):
        strand(p, -0.9 + i * 0.3 + RND.uniform(-0.1, 0.1), RND.uniform(2.4, 3.3), RND.uniform(1.0, 2.8))
    return join(p, "vines")


def fern():
    p = []
    for i in range(11):
        a = i * math.tau / 11 + RND.uniform(-0.2, 0.2)
        L = RND.uniform(0.5, 0.9)
        up = RND.uniform(0.7, 1.1)
        px, py, pz = 0, 0, 0.0
        for seg in range(4):
            sl = L / 4
            dz = up * (1 - seg * 0.32)
            nx, ny, nz = px + math.cos(a) * sl, py + math.sin(a) * sl, pz + 0.18 * dz * (1 - seg * 0.4) - 0.02 * seg * seg
            c = ((px + nx) / 2, (py + ny) / 2, (pz + nz) / 2)
            w = 0.16 - seg * 0.03
            p.append(box((sl * 1.05, w, 0.008), c, LEAF(), bevel=0, rot=(0, -math.atan2(nz - pz, sl), a)))
            px, py, pz = nx, ny, nz
    return join(p, "fern")


def bush(seed_scale=1.0):
    p = []
    for i in range(16):
        a = RND.uniform(0, math.tau)
        d = RND.uniform(0, 0.7) * seed_scale
        r = RND.uniform(0.3, 0.55) * seed_scale
        p.append(sphere(r, (math.cos(a) * d, math.sin(a) * d, r * 0.7 + RND.uniform(0, 0.4)), LEAF(), (1, 1, 0.8)))
    p.append(cyl(0.05, 0.5, (0, 0, 0.25), BARK(), 6))
    return join(p, "bush")


def bush_a(): return bush(1.0)
def bush_b(): return bush(1.5)


def branch(parts, start, direction, length, r, depth, leafy):
    d = direction.normalized()
    end = start + d * length
    mid = (start + end) / 2
    parts.append(cyl(r, length, tuple(mid), BARK(), 6, r * 0.7, rot=tuple(d.to_track_quat("Z", "Y").to_euler())))
    if depth == 0:
        if leafy:
            for _ in range(3):
                rr = RND.uniform(0.9, 1.5)
                parts.append(sphere(rr, tuple(end + __import__("mathutils").Vector((RND.uniform(-.6, .6), RND.uniform(-.6, .6), RND.uniform(0, .8)))), LEAF(), (1, 1, 0.7)))
        return
    V = __import__("mathutils").Vector
    for k in range(RND.choice((2, 3))):
        nd = d + V((RND.uniform(-0.9, 0.9), RND.uniform(-0.9, 0.9), RND.uniform(-0.1, 0.5)))
        branch(parts, end, nd, length * RND.uniform(0.6, 0.8), r * 0.6, depth - 1, leafy)


def tree(leafy=True, height=6.0):
    V = __import__("mathutils").Vector
    p = [cyl(0.4, height, (0, 0, height / 2), BARK(), 9, 0.2)]
    for k in range(4):
        a = k * 1.6 + RND.uniform(0, 1)
        p.append(cyl(0.12, 1.0, (math.cos(a) * 0.4, math.sin(a) * 0.4, 0.3), BARK(), 5, 0.04, rot=(math.sin(a) * 0.6, -math.cos(a) * 0.6, 0)))
    for k in range(5):
        a = k * 1.3 + RND.uniform(0, 1)
        branch(p, V((0, 0, height * RND.uniform(0.55, 0.95))), V((math.cos(a), math.sin(a), RND.uniform(0.3, 0.9))),
               RND.uniform(1.5, 2.4), 0.14, 2, leafy)
    o = join(p, "tree")
    return o


def tree_a(): return tree(True, 7.0)
def tree_b(): return tree(True, 9.0)
def tree_dead(): return tree(False, 6.0)


PIECES2 = [("painting_a", painting_a), ("painting_b", painting_b), ("painting_c", painting_c), ("curtain", curtain),
           ("stairs_broken", stairs_broken), ("fireplace", fireplace), ("wall_lamp", wall_lamp), ("vines", vines),
           ("fern", fern), ("bush_a", bush_a), ("bush_b", bush_b), ("tree_a", tree_a), ("tree_b", tree_b), ("tree_dead", tree_dead)]
V2 = {"painting_a": ((0, -3, 1.2), (0, 0, 1)), "painting_b": ((0, -3, 1.2), (0, 0, 1)), "painting_c": ((0, -3, 1.2), (0, 0, 1)),
      "curtain": ((0, -3.5, 1.8), (0, 0, 1.6)), "stairs_broken": ((3, -5, 2.4), (1.5, 0, 0.8)), "fireplace": ((2.5, -3.5, 1.8), (0, 0, 1)),
      "wall_lamp": ((0.8, -1.2, 2.0), (0, -0.2, 1.9)), "vines": ((0, -3.5, 1.6), (0, 0, 1.6)), "fern": ((1.4, -1.8, 1.1), (0, 0, 0.3)),
      "bush_a": ((3.5, -4, 2), (0, 0, 0.6)), "bush_b": ((5, -6, 2.5), (0, 0, 0.8)),
      "tree_a": ((9, -12, 4.5), (0, 0, 4)), "tree_b": ((11, -14, 5), (0, 0, 5)), "tree_dead": ((9, -11, 4), (0, 0, 3.5))}

if __name__ == "__main__":
    only = [a for a in sys.argv if a.startswith("--only=")]
    want = only[0].split("=")[1].split(",") if only else None
    for i, (name, fn) in enumerate(PIECES2):
        if want and name not in want:
            continue
        clear()
        RND.seed(100 + i)
        o = fn()
        o.location = (0, 0, 0)
        export(o, name)
        print("exported", name, len(o.data.polygons), "faces")
        render_piece(o, name, *V2[name])
