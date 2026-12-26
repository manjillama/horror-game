"""Detailed bookshelf and fireplace.

Fireplace: carved stone surround with fluted pilasters, corbels, a frieze of rosettes, a stepped hearth,
a soot-black brick firebox, an iron crane and andirons, charred logs and an ash heap, a broken chimney breast.
Bookshelf: pilastered carcass with cornice, dentils and bracket feet, planked back, lipped shelves, books
with raised spine bands and uneven heights, toppled and stacked volumes, jars and a guttered candle.

Run:  Blender -b -P tools/blender/make_kit7.py [-- --only=fireplace,shelf]
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, noise
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_kit as K
import make_kit3 as K3
import make_kit5 as K5
import make_kit6 as K6
from make_kit import box, cyl, sphere, flat, WOOD, STONE, BRASS

R = random.Random(21)


def ash_heap(loc, r, h, mat, seed=0):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, segments=24, ring_count=12, location=loc)
    o = bpy.context.active_object
    o.scale = (r, r * 0.7, h)
    bpy.ops.object.transform_apply(scale=True)
    for v in o.data.vertices:
        v.co.z = max(v.co.z, 0.0)
        v.co += Vector((0, 0, 0.01 * noise.noise(v.co * 18.0 + Vector((seed, 0, 0)))))
    o.data.materials.append(mat)
    return o


def fireplace():
    ash = flat("ash", (0.09, 0.085, 0.08), 1.0)
    soot = flat("soot", (0.02, 0.02, 0.02), 1.0)
    brick = K5.brick_mat()
    iron = K6.iron()
    parts = []
    # stepped hearth slab
    parts.append(box((2.7, 0.9, 0.08), (0, -0.4, 0.04), STONE(), bevel=0.015))
    parts.append(box((2.5, 0.75, 0.08), (0, -0.33, 0.12), STONE(), bevel=0.015))
    # jambs: plinth, fluted pilaster, capital
    for sx in (-0.78, 0.78):
        parts.append(box((0.56, 0.56, 0.16), (sx, -0.28, 0.2), STONE(), bevel=0.02))
        parts.append(box((0.46, 0.46, 1.1), (sx, -0.28, 0.83), STONE(), bevel=0.012))
        for k in range(-2, 3):
            parts.append(box((0.012, 0.012, 1.02), (sx + k * 0.08, -0.52, 0.83), STONE(), bevel=0))   # flutes ridges
        parts.append(box((0.56, 0.56, 0.12), (sx, -0.28, 1.45), STONE(), bevel=0.02))
        # corbel under the mantel
        parts.append(box((0.2, 0.34, 0.2), (sx * 0.62, -0.5, 1.55), STONE(), rot=(0, 0, 0), bevel=0.02))
    # frieze: carved lintel with rosettes (one lost)
    parts.append(box((2.2, 0.55, 0.32), (0, -0.28, 1.65), STONE(), bevel=0.02))
    for i in range(-4, 5):
        if i == 2:
            continue
        parts.append(K6.torus(0.055, 0.012, (i * 0.22, -0.565, 1.65), STONE(), rot=(math.pi / 2, 0, 0), seg=14))
        parts.append(sphere(0.028, (i * 0.22, -0.57, 1.65), BRASS(), (1, 0.5, 1)))
    # mantel shelf of timber with dentils below
    parts.append(box((2.6, 0.72, 0.09), (0, -0.36, 1.86), WOOD(), bevel=0.018))
    for i in range(-11, 12):
        parts.append(box((0.07, 0.08, 0.07), (i * 0.11, -0.66, 1.78), WOOD(), bevel=0.006))
    # chimney breast: stone, stepping in, top broken off
    parts.append(box((1.5, 0.6, 1.2), (0, -0.3, 2.5), STONE(), bevel=0.02))
    parts.append(box((1.2, 0.5, 0.9), (0, -0.25, 3.4), STONE(), bevel=0.02))
    # firebox: back and sides in sooty brick, black over the top
    parts.append(box((1.0, 0.1, 1.5), (0, -0.05, 0.9), brick, bevel=0.0))
    parts.append(box((0.06, 0.5, 1.5), (-0.52, -0.25, 0.9), brick, bevel=0.0))
    parts.append(box((0.06, 0.5, 1.5), (0.52, -0.25, 0.9), brick, bevel=0.0))
    parts.append(box((1.06, 0.5, 0.05), (0, -0.25, 1.52), soot, bevel=0.0))
    parts.append(box((0.9, 0.06, 1.3), (0, -0.07, 0.9), soot, bevel=0.0))
    # iron: crane arm with hook, andirons
    parts.append(box((0.04, 0.04, 1.35), (-0.46, -0.1, 0.85), iron, bevel=0.004))
    parts.append(box((0.62, 0.035, 0.035), (-0.17, -0.1, 1.45), iron, rot=(0, 0.04, 0), bevel=0.004))
    parts.append(K6.torus(0.04, 0.007, (0.12, -0.1, 1.28), iron, rot=(math.pi / 2, 0, 0), seg=14))
    for sx in (-0.3, 0.3):
        parts.append(box((0.04, 0.5, 0.04), (sx, -0.28, 0.19), iron, bevel=0.004))
        parts.append(box((0.04, 0.04, 0.38), (sx, -0.5, 0.31), iron, bevel=0.004))
        parts.append(sphere(0.035, (sx, -0.5, 0.52), iron))
    # logs charred, ash heap
    for k in range(4):
        parts.append(cyl(0.05, 0.6, (R.uniform(-0.3, 0.3), -0.3 - R.uniform(0, 0.08), 0.24 + k * 0.01),
                         soot, 9, rot=(0.15, R.uniform(0.7, 1.5), R.uniform(0, 3))))
    parts.append(ash_heap((0, -0.28, 0.16), 0.5, 0.07, ash, 3))
    o = K3.join_all(parts, "fireplace")
    K.chip(o, [(0.85, -0.55, 1.2), (-0.8, -0.55, 1.6), (0.5, -0.4, 3.85)], size=(0.2, 0.4))
    K6.age(o, 0.0035, 4, 0.18)
    K.uv_cube(o)
    return o


# ---- bookshelf -------------------------------------------------------------------
def _book(x, z, w, h, d, mat, tilt=0.0, rotz=0.0):
    parts = [box((w, d, h), (x + w / 2, -0.02, z + h / 2), mat, rot=(0, tilt, rotz), bevel=0.004)]
    band = R.randrange(16)
    bk = parts[0]
    for lp in bk.data.uv_layers.active.data:
        lp.uv = ((band + 0.1 + 0.8 * (lp.uv[0] % 1.0)) / 16.0, lp.uv[1] % 1.0)
    # raised bands on the spine (the face toward -Y)
    if w > 0.04:
        for k in range(R.choice([2, 3, 4])):
            b = box((w + 0.004, 0.006, 0.006), (x + w / 2, -0.02 - d / 2 - 0.002, z + h * (0.2 + 0.6 * k / 3.0)), mat,
                    rot=(0, tilt, rotz), bevel=0)
            parts.append(b)
    return parts


def shelf():
    oak = WOOD()
    frame = []
    # plinth with bracket feet, carcass sides with pilaster faces, planked back
    frame.append(box((2.34, 0.46, 0.12), (0, 0, 0.06), oak, bevel=0.012))
    for sx in (-1.1, 1.1):
        frame.append(box((0.07, 0.4, 2.1), (sx, 0, 1.17), oak, bevel=0.008))
        frame.append(box((0.1, 0.05, 2.05), (sx * 1.015, -0.2, 1.17), oak, bevel=0.01))        # pilaster face
        for k in range(8):
            frame.append(box((0.104, 0.052, 0.02), (sx * 1.015, -0.2, 0.3 + k * 0.25), oak, bevel=0))   # fluting rings
    for i in range(9):
        frame.append(box((0.25, 0.025, 2.1), (-1.0 + i * 0.25, 0.185, 1.17), oak, bevel=0.004))   # back planks
    # cornice with dentils and a crest of turned finials (one broken off)
    frame.append(box((2.4, 0.5, 0.08), (0, -0.01, 2.26), oak, bevel=0.012))
    frame.append(box((2.46, 0.54, 0.06), (0, -0.02, 2.33), oak, bevel=0.012))
    for i in range(-10, 11):
        frame.append(box((0.07, 0.04, 0.05), (i * 0.113, -0.27, 2.22), oak, bevel=0.004))
    for sx in (-1.15, 1.15):
        frame.append(sphere(0.06, (sx, 0, 2.43), oak, (1, 1, 1.4)))
    # shelves with a rounded front lip, sagging a little
    for z in (0.18, 0.72, 1.26, 1.8):
        frame.append(box((2.14, 0.4, 0.035), (0, 0, z), oak, rot=(0, R.uniform(-0.006, 0.006), 0), bevel=0.006))
        frame.append(box((2.14, 0.03, 0.05), (0, -0.21, z - 0.005), oak, bevel=0.01))
    fr = K3.join_all(frame, "shelf_frame")
    K.chip(fr, [(1.15, -0.2, 2.3), (-1.0, -0.22, 0.1)], size=(0.15, 0.3))
    K6.age(fr, 0.003, 7, 0.2)
    parts = [fr]
    # books: each row uneven, some leaning, toppled, stacked
    for si, z in enumerate((0.2, 0.74, 1.28, 1.82)):
        x = -1.03
        while x < 0.98:
            r = R.random()
            if r < 0.14:
                x += R.uniform(0.15, 0.4)       # gap
                continue
            if r < 0.22 and si in (1, 3):       # a stack lying flat
                sh = 0
                for _ in range(R.randrange(2, 5)):
                    w = R.uniform(0.18, 0.26)
                    hh = R.uniform(0.04, 0.07)
                    parts += _book_flat(x, z + sh, w, hh, K3._book_mat(R.randrange(5)))
                    sh += hh
                x += 0.3
                continue
            w = R.uniform(0.03, 0.07)
            h = R.uniform(0.26, 0.46)
            tilt = R.uniform(-0.35, 0.35) if R.random() < 0.15 else 0
            parts += _book(x, z + 0.0175, w, h, 0.26, K3._book_mat(R.randrange(5)), tilt)
            x += w + 0.004
    # a jar, an inkpot and a guttered candle on top shelf
    clay = K.textured("clay_old", "clay_old", 0.9)
    parts.append(K3.lathe([(0, 0), (0.07, 0), (0.09, 0.08), (0.08, 0.18), (0.05, 0.22), (0.06, 0.25)], 14, clay, "jar"))
    parts[-1].location = (0.75, -0.02, 1.8175)
    wax = K.textured("wax_old", "wax_old", 0.7)
    parts.append(cyl(0.025, 0.09, (-0.2, -0.05, 2.28 + 0.0), wax, 9, 0.015))
    o = K3.join_all(parts, "shelf")
    return o


def _book_flat(x, z, w, h, mat):
    b = box((w, 0.27, h), (x + w / 2 + R.uniform(-0.03, 0.03), -0.02, z + h / 2 + 0.0175), mat,
            rot=(0, 0, R.uniform(-0.25, 0.25)), bevel=0.004)
    return [b]


PIECES = [("fireplace", fireplace), ("shelf", shelf)]
VIEWS = dict(K.VIEWS)
VIEWS.update(K3.V3)
VIEWS["fireplace"] = ((3.6, -4.4, 2.4), (0, -0.25, 1.4))
VIEWS["shelf"] = ((3.0, -4.6, 2.0), (0, 0, 1.1))

if __name__ == "__main__":
    only = [a for a in sys.argv if a.startswith("--only=")]
    want = only[0].split("=")[1].split(",") if only else None
    for i, (name, fn) in enumerate(PIECES):
        if want and name not in want:
            continue
        K.clear()
        R.seed(700 + i)
        K.RND.seed(700 + i)
        K3.R.seed(700 + i)
        o = fn()
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        K.export(o, name)
        print("exported", name, len(o.data.polygons), "faces")
        K.render_piece(o, name, *VIEWS[name])
