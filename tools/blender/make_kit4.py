"""Kit #4: neoclassical palace architecture (columns, balustrade, windows, pediment, dome, finial).
Run: Blender -b -P make_kit4.py     Wall pieces: back at y=0, protruding toward -Y (Godot +Z)."""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_kit as K
import make_kit3 as K3
from make_kit import box, cyl, sphere, uv_cube, flat, WALL, WOOD, STONE, BRASS, clear, export, render_piece, prism
from make_kit3 import lathe, join_all

R = random.Random(8)


def plaster():
    return K.textured("plaster_white", "plaster_white", 0.9)


def col_profile(h):
    """Base, tapering shaft with entasis, necking and a volute capital. Origin at the foot."""
    pr = [(0.0, 0.0), (0.50, 0.0), (0.50, 0.12), (0.44, 0.16), (0.44, 0.30), (0.36, 0.36)]
    n = 14
    for i in range(n + 1):
        t = i / n
        r = 0.31 - 0.07 * t + 0.015 * math.sin(t * math.pi)
        pr.append((r, 0.36 + (h - 1.1 - 0.36) * t))
    top = h - 1.1
    pr += [(0.27, top + 0.04), (0.30, top + 0.08), (0.27, top + 0.14)]
    return pr


def column_ext():
    h = 7.0
    m = plaster()
    shaft = lathe(col_profile(h), 28, m, "shaft")
    parts = [shaft]
    # capital: echinus bell, volutes, abacus
    z0 = h - 1.0
    parts.append(lathe([(0.27, z0), (0.34, z0 + 0.1), (0.42, z0 + 0.3), (0.46, z0 + 0.5), (0.42, z0 + 0.52)], 24, m, "bell"))
    for sx in (-1, 1):
        for sy in (-1, 1):
            c = cyl(0.11, 0.22, (sx * 0.42, sy * 0.30, z0 + 0.58), m, 14, rot=(math.pi / 2 if sy else 0, 0, 0))
            parts.append(c)
    parts.append(box((1.14, 1.14, 0.14), (0, 0, z0 + 0.74), m, bevel=0.03))
    parts.append(box((1.0, 1.0, 0.1), (0, 0, z0 + 0.88), m, bevel=0.02))
    parts.append(box((1.1, 1.1, 0.14), (0, 0, 0.07), m, bevel=0.03))
    # the capital is tucked above: acanthus-ish ring of leaves
    for k in range(12):
        a = k * math.tau / 12
        parts.append(box((0.14, 0.05, 0.4), (math.cos(a) * 0.36, math.sin(a) * 0.36, z0 + 0.22), m, rot=(0, 0.35 * math.cos(a) , a), bevel=0.01))
    o = join_all(parts, "column_ext")
    uv_cube(o)
    return o


def balustrade():
    m = plaster()
    p = [box((1.2, 0.3, 0.14), (0, 0, 0.07), m, bevel=0.02), box((1.2, 0.26, 0.12), (0, 0, 0.94), m, bevel=0.03)]
    bal = [(0.0, 0.0), (0.07, 0.0), (0.09, 0.05), (0.05, 0.1), (0.075, 0.25), (0.11, 0.38), (0.075, 0.52), (0.05, 0.66), (0.08, 0.74), (0.0, 0.74)]
    for i in range(5):
        b = lathe(bal, 10, m, "bal")
        b.location = (-0.48 + i * 0.24, 0, 0.14)
        p.append(b)
    o = join_all(p, "balustrade")
    o.rotation_euler = (0, 0, 0)
    uv_cube(o)
    return o


def window_classic():
    """Tall arched window with a moulded surround, keystone, small pediment and half-open shutters."""
    m = plaster()
    W, H = 1.3, 2.4
    dark = flat("win_dark", (0.003, 0.003, 0.005), 1.0)
    p = []
    p.append(box((0.22, 0.14, H), (-W / 2 - 0.11, -0.07, H / 2), m, bevel=0.02))
    p.append(box((0.22, 0.14, H), (W / 2 + 0.11, -0.07, H / 2), m, bevel=0.02))
    p.append(box((W + 0.9, 0.2, 0.2), (0, -0.1, H + 0.1), m, bevel=0.02))           # lintel
    p.append(box((W + 0.5, 0.12, 0.32), (0, -0.06, H + 0.36), m, bevel=0.02))
    tri = prism([(-W / 2 - 0.45, H + 0.2), (W / 2 + 0.45, H + 0.2), (0, H + 0.2 + 0.5)], 0.16, m, y=-0.1)
    p.append(tri)
    p.append(box((0.22, 0.22, 0.34), (0, -0.14, H - 0.05), m, bevel=0.03))          # keystone
    p.append(box((W + 0.7, 0.3, 0.1), (0, -0.15, -0.02), m, bevel=0.02))            # sill
    p.append(box((W, 0.05, H), (0, 0.0, H / 2), dark, bevel=0))                      # the opening
    # shutters hanging open, one broken
    p.append(box((0.62, 0.04, H - 0.1), (-W / 2 - 0.2, -0.28, H / 2), WOOD(), rot=(0, 0, 0.0), bevel=0.01))
    p.append(box((0.62, 0.04, 1.3), (W / 2 + 0.2, -0.3, 0.8), WOOD(), rot=(0, 0.25, 0.1), bevel=0.01))
    o = join_all(p, "window_classic")
    uv_cube(o)
    return o


def pediment():
    """Gable over a portico: 14 m wide, with a raised tympanum, dentils and a round relief."""
    m = plaster()
    W, H = 14.4, 2.6
    p = [prism([(-W / 2, 0), (W / 2, 0), (0, H)], 0.45, m, y=-0.22),
         prism([(-W / 2 + 0.7, 0.25), (W / 2 - 0.7, 0.25), (0, H - 0.4)], 0.1, m, y=-0.5)]
    for i in range(int(W / 0.5)):
        x = -W / 2 + 0.25 + i * 0.5
        hh = (1 - abs(x) / (W / 2)) * H
        p.append(box((0.24, 0.12, 0.2), (x, -0.5, hh * 0.0 + 0.15 + (H) * (1 - abs(x) / (W / 2)) * 0.0), m, bevel=0))
    p.append(cyl(0.55, 0.08, (0, -0.6, 1.0), BRASS(), 24, rot=(math.pi / 2, 0, 0)))
    o = join_all(p, "pediment")
    uv_cube(o)
    return o


def finial():
    g = K._old_metal()
    pr = [(0, 0), (0.18, 0), (0.2, 0.12), (0.12, 0.2), (0.08, 0.35), (0.16, 0.5), (0.1, 0.62), (0.06, 0.9), (0.09, 1.0), (0.04, 1.2), (0.0, 1.6)]
    return lathe(pr, 14, g, "finial")


def cupola():
    """Drum with arched openings and a copper-green dome, topped by a spire. Origin at the base centre."""
    m = plaster()
    dome_m = flat("dome", (0.07, 0.13, 0.11), 0.85, 0.2)
    p = [lathe([(0, 0), (2.7, 0), (2.7, 0.3), (2.3, 0.35), (2.3, 2.6), (2.55, 2.7), (2.55, 3.0), (0, 3.0)], 32, m, "drum")]
    dome = [(2.55, 3.0)] + [(2.55 * math.cos(a), 3.0 + 2.5 * math.sin(a)) for a in [i * math.pi / 2 / 12 for i in range(1, 13)]]
    dome[-1] = (0.0, 5.5)
    p.append(lathe(dome, 32, dome_m, "dome"))
    dark = flat("win_dark", (0.003, 0.003, 0.005), 1.0)
    for k in range(8):
        a = k * math.tau / 8
        p.append(box((0.8, 0.12, 1.7), (math.cos(a) * 2.32, math.sin(a) * 2.32, 1.5), dark, rot=(0, 0, a + math.pi / 2), bevel=0))
        p.append(box((1.1, 0.2, 0.2), (math.cos(a) * 2.34, math.sin(a) * 2.34, 2.45), m, rot=(0, 0, a + math.pi / 2), bevel=0.02))
    fin = finial()
    fin.location = (0, 0, 5.45)
    p.append(fin)
    o = join_all(p, "cupola")
    return o


def jharokha():
    """Carved wooden bay window (the Newar/Rana touch): projecting box, lattice, small tiered roof."""
    W, D, H = 1.5, 0.55, 1.5
    w = WOOD()
    p = [box((W, D, 0.12), (0, -D / 2, 0.0), w, bevel=0.02), box((W + 0.2, D + 0.15, 0.1), (0, -D / 2, H + 0.1), w, bevel=0.02)]
    for sx in (-1, 1):
        p.append(box((0.1, D, H), (sx * (W / 2 - 0.05), -D / 2, H / 2), w, bevel=0.01))
    for i in range(7):
        p.append(box((0.03, 0.04, H - 0.2), (-W / 2 + 0.25 + i * 0.17, -D + 0.02, H / 2), w, bevel=0))
    for j in range(5):
        p.append(box((W - 0.2, 0.04, 0.03), (0, -D + 0.02, 0.25 + j * 0.25), w, bevel=0))
    p.append(prism([(-W / 2 - 0.15, 0), (W / 2 + 0.15, 0), (0, 0.4)], D + 0.2, flat("tile", (0.14, 0.07, 0.05), 1.0), y=-D / 2))
    p[-1].location.z = H + 0.15
    o = join_all(p, "jharokha")
    uv_cube(o)
    return o


def _drape(p0, p1, z_top, hang, seed, folds=6, cols=26, rows=10):
    """Torn hanging cloth between two top points, with deep folds and a ragged hem."""
    rr = random.Random(seed)
    bm = K3.bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    p0, p1 = Vector((p0[0], p0[1], 0)), Vector((p1[0], p1[1], 0))
    d = p1 - p0
    nrm = Vector((-d.y, d.x, 0)).normalized()
    g = []
    ph = rr.uniform(0, 6)
    for i in range(cols + 1):
        t = i / cols
        base = p0 + d * t
        ln = hang * (0.55 + 0.45 * abs(math.sin(t * 3.1 + ph))) * rr.uniform(0.9, 1.05)
        if rr.random() < 0.1:
            ln *= 0.45                                   # a torn gap
        col = []
        for j in range(rows + 1):
            u = j / rows
            fold = 0.09 * math.sin(t * math.tau * folds + ph) * (0.35 + 0.65 * u) + 0.02 * math.sin(u * 7 + i)
            pt = base + nrm * fold
            col.append(bm.verts.new((pt.x, pt.y, z_top - ln * u - 0.04 * math.sin(t * math.pi) * (1 - u))))
        g.append(col)
    for i in range(cols):
        for j in range(rows):
            f = bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
            for lp, (u, v) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                lp[uvl].uv = (u / cols * 1.5, 1 - v / rows)
    return K3.finish(bm, "drape", [K3.sprite_mat("cloth", "cloth", 0.95)])


def _sheet(x0, x1, y0, y1, z, seed):
    rr = random.Random(seed)
    bm = K3.bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    n = 18
    g = [[bm.verts.new((x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * j / n,
                        z + 0.05 * math.sin(i * 0.9 + rr.random()) * math.sin(j * 0.7) + 0.06 * (1 - abs(i / n - 0.5) * 2) * rr.random() * 0.5))
          for j in range(n + 1)] for i in range(n + 1)]
    for i in range(n):
        for j in range(n):
            f = bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
            for lp, (u, v) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                lp[uvl].uv = (u / n, v / n)
    return K3.finish(bm, "sheet", [K3.sprite_mat("cloth", "cloth", 0.95)])


def bed_high():
    """A tall-legged, rotted four-poster you can crawl under: 0.5 m clear beneath the frame, open foot.
    Turned legs and posts, carved headboard, ticking mattress with a rumpled sheet and pillow, canopy frame
    with torn, folded drapes and a ragged valance. Head at -X; 2.4 x 1.4 m."""
    rr = random.Random(77)
    wood = WOOD()
    mat = K.textured("mattress_t", "mattress_old", 0.95)
    leg_pr = [(0, 0), (0.06, 0), (0.06, 0.04), (0.04, 0.08), (0.05, 0.14), (0.065, 0.2), (0.045, 0.27), (0.04, 0.32), (0.06, 0.38), (0.065, 0.44), (0.05, 0.5), (0.0, 0.5)]
    post_pr = [(0, 0), (0.05, 0), (0.05, 0.1), (0.035, 0.16), (0.04, 0.5), (0.05, 0.56), (0.035, 0.62), (0.035, 1.5), (0.05, 1.56), (0.04, 1.62), (0.06, 1.7), (0.04, 1.78), (0.0, 1.84)]
    p = []
    for x in (-1.15, 1.15):
        for y in (-0.65, 0.65):
            lg = lathe(leg_pr, 12, wood, "leg")
            lg.location = (x, y, 0.0)
            p.append(lg)
            po = lathe(post_pr, 12, wood, "post")
            po.location = (x + rr.uniform(-0.03, 0.03), y + rr.uniform(-0.03, 0.03), 0.5)
            po.rotation_euler = (rr.uniform(-0.04, 0.04), rr.uniform(-0.04, 0.04), 0)
            p.append(po)
    p += [box((2.4, 0.09, 0.2), (0, -0.65, 0.56), wood, bevel=0.02), box((2.4, 0.09, 0.2), (0, 0.65, 0.56), wood, bevel=0.02),
          box((0.09, 1.4, 0.2), (-1.15, 0, 0.56), wood, bevel=0.02), box((0.08, 1.3, 0.12), (1.15, 0, 0.5), wood, bevel=0.02)]
    for sy in (-0.65, 0.65):
        for i in range(8):                                     # carved apron panels
            p.append(box((0.22, 0.02, 0.1), (-1.0 + i * 0.29, sy + (0.05 if sy > 0 else -0.05), 0.56), wood, bevel=0.01))
    p.append(box((2.3, 1.3, 0.04), (0, 0, 0.64), wood, bevel=0.0))                      # slat board
    p.append(box((2.3, 1.28, 0.22), (0, 0, 0.77), mat, bevel=0.08))                     # mattress
    pl = sphere(0.3, (-0.85, 0.0, 0.95), mat, (1.0, 1.7, 0.45))                         # pillow
    p.append(pl)
    p.append(_sheet(-0.3, 1.1, -0.62, 0.55, 0.9, 5))
    # carved headboard
    p.append(box((0.12, 1.4, 1.15), (-1.2, 0, 1.05), wood, bevel=0.02))
    for yy in (-0.42, 0.0, 0.42):
        p.append(box((0.04, 0.3, 0.7), (-1.14, yy, 1.05), wood, bevel=0.015))
    p.append(box((0.14, 1.5, 0.1), (-1.2, 0, 1.64), wood, bevel=0.03))
    p.append(sphere(0.07, (-1.2, 0, 1.74), wood, (1, 1, 1.3)))
    # canopy frame and its rags
    for (a, b) in (((-1.15, -0.65), (1.15, -0.65)), ((-1.15, 0.65), (1.15, 0.65)), ((-1.15, -0.65), (-1.15, 0.65)), ((1.15, -0.65), (1.15, 0.65))):
        c = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 2.32)
        ln = math.dist(a, b)
        p.append(box((ln if a[1] == b[1] else 0.06, ln if a[0] == b[0] else 0.06, 0.06), c, wood, bevel=0.01))
    p.append(_drape((-1.15, -0.67), (0.9, -0.67), 2.3, rr.uniform(1.0, 1.4), 1))
    p.append(_drape((-1.15, 0.67), (0.4, 0.67), 2.3, rr.uniform(0.7, 1.3), 2))
    p.append(_drape((-1.17, -0.65), (-1.17, 0.65), 2.3, 1.1, 3, folds=4))
    for sy in (-0.7, 0.7):                                                              # valance under the frame
        p.append(_drape((-1.1, sy), (1.1, sy), 0.46, 0.34, 4 + int(sy * 5), folds=9, rows=6))
    o = join_all(p, "bed_high")
    return o


PIECES4 = [("bed_high", bed_high), ("column_ext", column_ext), ("balustrade", balustrade), ("window_classic", window_classic), ("pediment", pediment),
           ("finial", finial), ("cupola", cupola), ("jharokha", jharokha)]
V4 = {"bed_high": ((4, -5, 2.5), (0, 0, 0.8)), "column_ext": ((5, -7, 3.5), (0, 0, 3.5)), "balustrade": ((2, -2.5, 1.0), (0, 0, 0.5)), "window_classic": ((3, -4.5, 1.8), (0, 0, 1.6)),
      "pediment": ((0, -22, 5), (0, 0, 1.2)), "finial": ((1.5, -2.2, 1.0), (0, 0, 0.8)), "cupola": ((9, -12, 5), (0, 0, 3.0)),
      "jharokha": ((2.5, -3.5, 1.6), (0, 0, 0.9))}

if __name__ == "__main__":
    only = [a for a in sys.argv if a.startswith("--only=")]
    want = only[0].split("=")[1].split(",") if only else None
    for name, fn in PIECES4:
        if want and name not in want:
            continue
        clear()
        o = fn()
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        export(o, name)
        print("exported", name, len(o.data.polygons), "faces")
        render_piece(o, name, *V4[name])
