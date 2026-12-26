"""Kit #3: high-detail foliage (alpha-cut leaf cards, lofted bark), cloth, furniture and clutter.
Run: Blender -b -P make_kit3.py [-- --only=a,b]     (needs textures.py + textures2.py output in game/assets/kit/tex)"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_kit as K
from make_kit import box, cyl, sphere, uv_cube, flat, WOOD, STONE, BRASS, MATS, clear, export, render_piece, textured, TEX

R = random.Random(3)


def sprite_mat(name, tex, rough=0.75):
    """Alpha-cut sprite material. Named card_* so Godot switches it to alpha-scissor, double-sided."""
    key = "card_" + name
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = bpy.data.images.load(os.path.join(TEX, tex + ".png"))
    t.image.alpha_mode = "STRAIGHT"
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    m.use_backface_culling = False
    MATS[key] = m
    return m


def BARK():
    return textured("bark", "bark", 0.95)


def finish(bm, name, mats):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def perp(t):
    ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
    n1 = t.cross(ref).normalized()
    return n1, t.cross(n1).normalized()


def tube(bm, pts, rads, sides=9, noise=0.12, mat=0):
    uvl = bm.loops.layers.uv.verify()
    rings = []
    dist = 0.0
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n1, n2 = perp(t)
        ring = []
        for j in range(sides):
            a = j / sides * math.tau
            rr = rads[i] * (1.0 + noise * (R.random() - 0.5) * 2) * (1.0 + 0.1 * math.sin(a * 3 + i))
            ring.append(bm.verts.new(p + (n1 * math.cos(a) + n2 * math.sin(a)) * rr))
        if i:
            dist += (p - pts[i - 1]).length
        rings.append((ring, dist))
    for i in range(len(rings) - 1):
        (ra, da), (rb, db) = rings[i], rings[i + 1]
        for j in range(sides):
            j2 = (j + 1) % sides
            f = bm.faces.new((ra[j], ra[j2], rb[j2], rb[j]))
            f.material_index = mat
            for lp, (u, v) in zip(f.loops, ((j, da), (j + 1, da), (j + 1, db), (j, db))):
                lp[uvl].uv = (u / sides * 2.0, v / 2.0)


def card(bm, c, right, up, w, h, uv=(0, 0, 1, 1), bend=0.0, mat=0):
    """A (slightly curved) quad. uv = (u0, v0, u1, v1) in image space with v up."""
    uvl = bm.loops.layers.uv.verify()
    n = right.cross(up).normalized()
    rows = [0.0, 0.5, 1.0]
    vs = []
    for r in rows:
        for s in (-0.5, 0.5):
            p = c + right * (s * w) + up * (r * h) + n * (bend * (1 - (2 * r - 1) ** 2) * h * 0.25)
            vs.append(bm.verts.new(p))
    for r in range(2):
        a, b, cc, d = vs[r * 2], vs[r * 2 + 1], vs[r * 2 + 3], vs[r * 2 + 2]
        f = bm.faces.new((a, b, cc, d))
        f.material_index = mat
        v0 = uv[1] + (uv[3] - uv[1]) * rows[r]
        v1 = uv[1] + (uv[3] - uv[1]) * rows[r + 1]
        for lp, (u, v) in zip(f.loops, ((uv[0], v0), (uv[2], v0), (uv[2], v1), (uv[0], v1))):
            lp[uvl].uv = (u, v)


def rand_dir(spread=1.0, up=0.0):
    v = Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-0.6, 1.0) + up))
    return v.normalized()


LEAF_UV = (0.15, 0.0, 0.97, 0.55)        # the used region of the leaf sprites (image space, v up)


def leaf_clump(bm, centre, radius, n, size=(0.7, 1.2), mat=0):
    for _ in range(n):
        d = rand_dir()
        p = centre + d * radius * R.random() ** 0.6
        # cards face outward-ish but with plenty of randomness so there is depth, not a shell
        nrm = (d * 0.5 + rand_dir()).normalized()
        right = nrm.cross(Vector((0, 0, 1)) if abs(nrm.z) < 0.9 else Vector((1, 0, 0))).normalized()
        up = nrm.cross(right).normalized()
        w = R.uniform(*size)
        flip = -1 if R.random() < 0.5 else 1
        card(bm, p, right * flip, up, w, w * 0.8, LEAF_UV, bend=R.uniform(-0.4, 0.4), mat=mat)


def branch(wood, leaves, start, d, length, r0, depth, leafy, tips):
    pts = [start]
    rads = []
    n = 6
    cur = start.copy()
    dd = d.normalized()
    for i in range(n):
        dd = (dd + Vector((R.uniform(-0.18, 0.18), R.uniform(-0.18, 0.18), 0.06))).normalized()
        cur = cur + dd * (length / n)
        pts.append(cur.copy())
    rads = [r0 * (1 - 0.8 * i / n) for i in range(n + 1)]
    tube(wood, pts, rads, 7 if depth else 9, 0.1)
    if depth == 0:
        tips.append((pts[-1], dd))
        return
    for k in range(R.choice((2, 3))):
        a = R.randint(2, n)
        base = pts[a]
        nd = (dd + Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-0.2, 0.7)))).normalized()
        branch(wood, leaves, base, nd, length * R.uniform(0.55, 0.8), rads[a] * 0.75, depth - 1, leafy, tips)
    tips.append((pts[-1], dd))


def tree(height=8.0, leafy=True, crown=3.2, limbs=6, density=24, tex="leaf_sprite", dead_twigs=False):
    wood = bmesh.new()
    leaves = bmesh.new()
    # trunk: buttressed base, slight lean/sweep
    pts = []
    rads = []
    p = Vector((0, 0, -0.3))
    lean = Vector((R.uniform(-0.1, 0.1), R.uniform(-0.1, 0.1), 0))
    N = 12
    for i in range(N + 1):
        t = i / N
        p = Vector((lean.x * t * height * 0.4 + 0.15 * math.sin(t * 5), lean.y * t * height * 0.4 + 0.12 * math.cos(t * 4), t * height))
        pts.append(p)
        rads.append(0.34 * (1 - 0.65 * t) + 0.35 * math.exp(-t * 14))
    tube(wood, pts, rads, 14, 0.07)
    for k in range(5):                    # roots
        a = k * math.tau / 5 + R.uniform(0, 1)
        d = Vector((math.cos(a), math.sin(a), 0))
        rp = [d * 0.2 + Vector((0, 0, 0.3)), d * 0.7 + Vector((0, 0, 0.12)), d * 1.3 + Vector((0, 0, -0.05)), d * 1.9 + Vector((0, 0, -0.12))]
        tube(wood, rp, [0.2, 0.14, 0.08, 0.03], 7, 0.1)
    tips = []
    for k in range(limbs):
        a = k * math.tau / limbs + R.uniform(-0.4, 0.4)
        h = height * R.uniform(0.5, 0.95)
        base = pts[min(N, int(h / height * N))]
        d = Vector((math.cos(a), math.sin(a), R.uniform(0.35, 1.0)))
        branch(wood, leaves, base, d, R.uniform(2.2, crown + 1.2), 0.16, 2, leafy, tips)
    if leafy:
        for tp, dd in tips:
            leaf_clump(leaves, tp + dd * 0.2, crown * 0.28, density, mat=0)
        leaf_clump(leaves, pts[-1] + Vector((0, 0, 0.6)), crown * 0.4, density, mat=0)
    mats = [BARK(), sprite_mat(tex, tex)]
    # one mesh, two materials
    bmw = wood
    uvl_l = leaves.loops.layers.uv.verify()
    for f in leaves.faces:
        f.material_index = 1
    tmp = bpy.data.meshes.new("l")
    leaves.to_mesh(tmp)
    leaves.free()
    bmw.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)
    o = finish(bmw, "tree", mats)
    bpy.context.view_layer.objects.active = o
    return o


def tree_a():
    return tree(8.0, True, 3.4, 6, 26)


def tree_b():
    return tree(10.5, True, 3.0, 5, 24, "leaf_sprite_b")


def tree_c():
    return tree(7.0, True, 4.0, 7, 22, "leaf_sprite_b")


def tree_dead():
    return tree(7.5, False, 3.4, 7, 0)


def bush(r=1.0, tex="leaf_sprite"):
    wood = bmesh.new()
    leaves = bmesh.new()
    for k in range(7):
        a = k * math.tau / 7 + R.uniform(-0.3, 0.3)
        d = Vector((math.cos(a) * 0.55, math.sin(a) * 0.55, 1.0)).normalized()
        pts = [Vector((0, 0, 0)), d * 0.4 * r, d * 0.8 * r, d * 1.15 * r]
        tube(wood, pts, [0.04, 0.03, 0.02, 0.01], 5, 0.1)
        for _ in range(3):
            leaf_clump(leaves, pts[-1] + Vector((0, 0, 0.0)), 0.5 * r, 12, size=(0.45, 0.8))
    for f in leaves.faces:
        f.material_index = 1
    tmp = bpy.data.meshes.new("l")
    leaves.to_mesh(tmp)
    wood.from_mesh(tmp)
    leaves.free()
    return finish(wood, "bush", [BARK(), sprite_mat(tex, tex)])


def bush_a(): return bush(1.0)
def bush_b(): return bush(1.5, "leaf_sprite_b")


def fern():
    """Ten arching fronds, each a strip bent along a curve that rises then droops; the sprite supplies the leaflets."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    n = 10
    for i in range(n):
        a = i * math.tau / n + R.uniform(-0.25, 0.25)
        L = R.uniform(0.75, 1.2)
        w = L * 0.62
        out = Vector((math.cos(a), math.sin(a), 0))
        right0 = Vector((-math.sin(a), math.cos(a), 0))
        tilt = R.uniform(-0.15, 0.15)
        segs = 6
        row = []
        for s in range(segs + 1):
            t = s / segs
            p = out * (L * 0.85 * t) + Vector((0, 0, L * (0.85 * t - 0.62 * t * t) + 0.06))
            rr = right0 + Vector((0, 0, tilt))
            row.append((bm.verts.new(p - rr * w * 0.5), bm.verts.new(p + rr * w * 0.5)))
        for s in range(segs):
            f = bm.faces.new((row[s][0], row[s][1], row[s + 1][1], row[s + 1][0]))
            v0, v1 = s / segs, (s + 1) / segs
            for lp, (u, v) in zip(f.loops, ((0, v0), (1, v0), (1, v1), (0, v1))):
                lp[uvl].uv = (u, v)
    return finish(bm, "fern", [sprite_mat("fern", "fern_sprite")])


def grass_tuft():
    bm = bmesh.new()
    for i in range(7):
        a = i * math.pi / 7 + R.uniform(-0.1, 0.1)
        right = Vector((math.cos(a), math.sin(a), 0))
        card(bm, Vector((R.uniform(-0.12, 0.12), R.uniform(-0.12, 0.12), 0)) - right * 0.3, right, Vector((0, 0, 1)),
             0.6, R.uniform(0.5, 0.8), (0, 0, 1, 1), bend=R.uniform(0.2, 0.8))
    return finish(bm, "grass_tuft", [sprite_mat("grass", "grass_sprite")])


def ivy():
    """Hanging ivy for walls: strands with leaf cards. Wall at y=0, hangs toward -Y a little."""
    wood = bmesh.new()
    lv = bmesh.new()
    for s in range(9):
        x = -1.0 + s * 0.25 + R.uniform(-0.08, 0.08)
        top = R.uniform(2.6, 3.4)
        length = R.uniform(1.2, 3.2)
        pts = [Vector((x + 0.05 * math.sin(i * 0.9), -0.02 - 0.03 * R.random(), top - length * i / 8)) for i in range(9)]
        tube(wood, pts, [0.008] * 9, 4, 0.2)
        for i in range(1, 9):
            for _ in range(2):
                p = pts[i] + Vector((R.uniform(-0.1, 0.1), -R.uniform(0.01, 0.08), R.uniform(-0.05, 0.05)))
                ang = R.uniform(-0.6, 0.6)
                right = Vector((math.cos(ang), 0, math.sin(ang)))
                up = Vector((-math.sin(ang), 0, math.cos(ang))) * -1
                card(lv, p, right, up, R.uniform(0.18, 0.32), R.uniform(0.2, 0.3), LEAF_UV, bend=R.uniform(-0.3, 0.3))
    for f in lv.faces:
        f.material_index = 1
    tmp = bpy.data.meshes.new("l")
    lv.to_mesh(tmp)
    wood.from_mesh(tmp)
    lv.free()
    return finish(wood, "ivy", [BARK(), sprite_mat("ivy", "ivy_sprite")])


def curtain():
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    cols, rows = 30, 14
    W = 1.7
    grid = []
    for i in range(cols + 1):
        x = -W / 2 + W * i / cols
        tear = 0.0
        if 0.38 < i / cols < 0.6:
            tear = R.uniform(0.9, 1.5)                         # torn away in the middle
        bottom = 2.95 - (R.uniform(1.7, 2.3) - tear) - 0.04 * math.sin(i)
        col = []
        for j in range(rows + 1):
            t = j / rows
            z = 2.95 + (bottom - 2.95) * t
            fold = 0.075 * math.sin(i / cols * math.tau * 5.5) * (0.5 + 0.5 * t) + 0.02 * math.sin(t * 7 + i)
            col.append(bm.verts.new((x * (1 - 0.1 * t), -0.1 - fold - 0.03 * t, z)))
        grid.append(col)
    for i in range(cols):
        for j in range(rows):
            f = bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
            for lp, (u, v) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                lp[uvl].uv = (u / cols, 1 - v / rows)
    o = finish(bm, "curtain", [sprite_mat("cloth", "cloth", 0.95)])
    rod = cyl(0.02, 1.9, (0, -0.1, 3.02), BRASS(), 8, rot=(0, math.pi / 2, 0))
    for sx in (-0.9, 0.9):
        rod2 = sphere(0.04, (sx, -0.1, 3.02), BRASS())
        rod = K.join([rod, rod2], "rod") if False else rod
    bpy.ops.object.select_all(action="DESELECT")
    for q in (o, rod):
        q.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.join()
    return bpy.context.active_object


def flat_cloth(name, tex, w, h, z0, sag=0.05, hung=True):
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    n = 12
    g = [[bm.verts.new((-w / 2 + w * i / n, -sag * math.sin(j / n * 3.0 + i) * 0.6 - 0.02, z0 + h * (1 - j / n))) for j in range(n + 1)] for i in range(n + 1)]
    for i in range(n):
        for j in range(n):
            f = bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
            for lp, (u, v) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                lp[uvl].uv = (u / n, 1 - v / n)
    return finish(bm, name, [sprite_mat(tex, tex, 0.95)])


def tapestry():
    t = flat_cloth("tap", "rug", 1.1, 1.9, 0.9)
    rod = cyl(0.02, 1.3, (0, -0.03, 2.8), BRASS(), 8, rot=(0, math.pi / 2, 0))
    bpy.ops.object.select_all(action="DESELECT")
    t.select_set(True)
    rod.select_set(True)
    bpy.context.view_layer.objects.active = t
    bpy.ops.object.join()
    return bpy.context.active_object


def rug():
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    n = 10
    W, L = 2.2, 3.2
    g = [[bm.verts.new((-W / 2 + W * i / n, -L / 2 + L * j / n, 0.012 + 0.012 * math.sin(i * 1.3 + j * 0.9))) for j in range(n + 1)] for i in range(n + 1)]
    for i in range(n):
        for j in range(n):
            f = bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
            for lp, (u, v) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                lp[uvl].uv = (u / n, v / n)
    return finish(bm, "rug", [sprite_mat("rug", "rug", 1.0)])


def _web_card(tex, centred):
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    if centred:
        pts = ((-0.6, 0, 0.6), (0.6, 0, 0.6), (0.6, 0, -0.6), (-0.6, 0, -0.6))
    else:
        pts = ((0, 0, 0), (1.1, 0, 0), (1.1, 0, -1.1), (0, 0, -1.1))
    f = bm.faces.new([bm.verts.new(p) for p in pts])
    for lp, uv in zip(f.loops, ((0, 1), (1, 1), (1, 0), (0, 0))):
        lp[uvl].uv = uv
    return finish(bm, tex, [sprite_mat(tex, tex, 1.0)])


def cobweb(): return _web_card("cobweb", False)
def cobweb_b(): return _web_card("cobweb_b", False)
def cobweb_orb(): return _web_card("cobweb_orb", False)


def lathe(profile, sides=24, mat=None, name="lathe", close_top=False):
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.verify()
    rings = []
    for (r, z) in profile:
        rings.append([bm.verts.new((math.cos(j / sides * math.tau) * r, math.sin(j / sides * math.tau) * r, z)) for j in range(sides)])
    for i in range(len(rings) - 1):
        for j in range(sides):
            j2 = (j + 1) % sides
            f = bm.faces.new((rings[i][j], rings[i][j2], rings[i + 1][j2], rings[i + 1][j]))
            for lp, (u, v) in zip(f.loops, ((j / sides * 3, i * 0.2), ((j + 1) / sides * 3, i * 0.2), ((j + 1) / sides * 3, (i + 1) * 0.2), (j / sides * 3, (i + 1) * 0.2))):
                lp[uvl].uv = (u, v)
    if close_top:
        bm.faces.new(rings[-1])
    bm.faces.ensure_lookup_table()
    for f in bm.faces:
        f.smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return finish(bm, name, [mat])


def join_all(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    return o


def urn(kind=0):
    if kind == 0:
        m = K._old_metal()
        prof = [(0.0, 0.0), (0.14, 0.0), (0.18, 0.03), (0.2, 0.12), (0.33, 0.35), (0.38, 0.55), (0.30, 0.78), (0.17, 0.92), (0.14, 1.0), (0.2, 1.08), (0.22, 1.12), (0.17, 1.1)]
    else:
        m = textured("clay_old", "clay_old", 0.9)
        prof = [(0.0, 0.0), (0.16, 0.0), (0.2, 0.05), (0.34, 0.25), (0.38, 0.45), (0.32, 0.65), (0.2, 0.78), (0.19, 0.9), (0.26, 0.96), (0.22, 0.98)]
    return lathe(prof, 24, m, "urn")


def urn_a(): return urn(0)
def urn_b(): return urn(1)


def barrel():
    prof = [(0.0, 0), (0.25, 0), (0.3, 0.12), (0.34, 0.4), (0.35, 0.5), (0.34, 0.6), (0.3, 0.88), (0.25, 1.0)]
    b = lathe(prof, 20, WOOD(), "barrel")
    hoops = [cyl(0.355 if z == 0.5 else 0.31, 0.04, (0, 0, z), flat("iron", (0.05, 0.045, 0.04), 0.6, 0.8), 20) for z in (0.2, 0.5, 0.8)]
    o = join_all([b] + hoops, "barrel")
    return o


def table():
    top = box((1.6, 0.8, 0.07), (0, 0, 0.78), WOOD(), bevel=0.02)
    parts = [top]
    for sx in (-0.7, 0.7):
        for sy in (-0.32, 0.32):
            parts.append(lathe([(0.0, 0), (0.04, 0), (0.045, 0.2), (0.06, 0.35), (0.04, 0.55), (0.055, 0.7), (0.0, 0.75)], 10, WOOD(), "leg"))
            parts[-1].location = (sx, sy, 0)
    parts.append(box((1.4, 0.04, 0.06), (0, 0.32, 0.65), WOOD(), bevel=0.01))
    o = join_all(parts, "table")
    uv_cube(o)
    return o


def stool():
    parts = [lathe([(0.0, 0.42), (0.2, 0.42), (0.22, 0.4), (0.2, 0.37), (0.0, 0.37)], 14, WOOD(), "seat")]
    for a in range(3):
        an = a * math.tau / 3
        parts.append(cyl(0.025, 0.4, (math.cos(an) * 0.13, math.sin(an) * 0.13, 0.2), WOOD(), 6, rot=(math.sin(an) * 0.2, -math.cos(an) * 0.2, 0)))
    return join_all(parts, "stool")


_BOOK_TINTS = [(1.0, 0.8, 0.7), (0.8, 0.9, 0.8), (0.9, 0.9, 1.1), (1.2, 1.1, 0.9), (0.7, 0.7, 0.7)]


def _book_mat(i):
    key = "book_t%d" % i
    if key not in MATS:
        m = textured(key, "book_old", 0.8)
        nt = m.node_tree
        tex = [n for n in nt.nodes if n.type == "TEX_IMAGE" and "albedo" in n.image.name][0]
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs["B"].default_value = (*_BOOK_TINTS[i], 1)
        nt.links.new(tex.outputs["Color"], mix.inputs["A"])
        nt.links.new(mix.outputs["Result"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    return MATS[key]


def shelf():
    """Bookcase: carved frame, shelves of uneven books, jars, a toppled row."""
    parts = [box((0.06, 0.4, 2.2), (-1.12, 0, 1.1), WOOD()), box((0.06, 0.4, 2.2), (1.12, 0, 1.1), WOOD()),
             box((2.3, 0.05, 2.2), (0, 0.18, 1.1), WOOD(), bevel=0), box((2.3, 0.44, 0.08), (0, 0, 2.2), WOOD())]
    for z in (0.08, 0.62, 1.16, 1.7):
        parts.append(box((2.2, 0.4, 0.04), (0, -0.0, z), WOOD(), bevel=0.005))
    bc = [(0.30, 0.10, 0.03), (0.07, 0.10, 0.10), (0.10, 0.06, 0.04), (0.20, 0.17, 0.12), (0.05, 0.06, 0.08)]
    for si, z in enumerate((0.1, 0.64, 1.18, 1.72)):
        x = -1.05
        while x < 1.0:
            if R.random() < 0.18:
                x += R.uniform(0.15, 0.4)       # gaps
                continue
            w = R.uniform(0.03, 0.07)
            h = R.uniform(0.28, 0.46)
            tilt = R.uniform(-0.3, 0.3) if R.random() < 0.15 else 0
            bk = box((w, 0.26, h), (x + w / 2, -0.02, z + h / 2), _book_mat(R.randrange(5)), rot=(0, tilt, 0), bevel=0.004)
            band = R.randrange(16)
            for lp in bk.data.uv_layers.active.data:
                lp.uv = ((band + 0.1 + 0.8 * (lp.uv[0] % 1.0)) / 16.0, lp.uv[1] % 1.0)
            parts.append(bk)
            x += w + 0.004
    o = join_all(parts, "shelf")
    return o


def candle():
    """A burnt-down, guttering stub: uneven height, slumped top, long frozen drips, a puddle of wax, a black wick."""
    wax = textured("wax_old", "wax_old", 0.7)
    h = R.uniform(0.07, 0.15)
    parts = [cyl(0.034, h, (0, 0, h / 2 + 0.01), wax, 10, 0.021), cyl(0.05, 0.02, (0, 0, 0.0), BRASS(), 10),
             cyl(0.062, 0.012, (0, 0, 0.026), wax, 10, 0.05)]
    for i in range(4):
        a = i * 1.7 + R.uniform(0, 0.6)
        dl = R.uniform(0.03, 0.09)
        parts.append(cyl(0.007, dl, (math.cos(a) * 0.03, math.sin(a) * 0.03, h - dl / 2 + 0.01), wax, 6, 0.012))
    parts.append(cyl(0.003, 0.03, (0.004, 0, h + 0.025), flat("wick", (0.02, 0.02, 0.02), 1.0), 5))
    for i in range(3):
        a = i * 2.1
        sh = R.uniform(0.02, 0.06)
        parts.append(cyl(0.022, sh, (math.cos(a) * 0.14, math.sin(a) * 0.14, sh / 2 + 0.01), wax, 8, 0.012))
    return join_all(parts, "candle")


def chandelier():
    brass = BRASS()
    parts = [cyl(0.015, 1.6, (0, 0, 0.8), brass, 6)]
    parts.append(cyl(0.45, 0.03, (0, 0, 0), brass, 24, 0.43))
    parts.append(cyl(0.40, 0.03, (0, 0, 0), brass, 24, 0.38))
    for i in range(8):
        a = i * math.tau / 8
        if i == 3:
            continue
        parts.append(cyl(0.02, 0.1, (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.07), textured("wax_old", "wax_old", 0.7), 8))
        parts.append(sphere(0.03, (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.01), brass))
    parts.append(sphere(0.09, (0, 0, -0.15), brass, (1, 1, 1.4)))
    o = join_all(parts, "chandelier")
    o.location = (0, 0, 0)
    return o


def divan():
    wood = [box((2.0, 0.9, 0.35), (0, 0, 0.25), WOOD(), bevel=0.02), box((2.0, 0.12, 0.6), (0, 0.4, 0.6), WOOD(), bevel=0.02)]
    cl = sprite_mat("cloth", "cloth", 0.95)
    m = [box((1.9, 0.8, 0.14), (0, -0.04, 0.5), cl, bevel=0.05)]
    for s in (-0.6, 0.55):
        m.append(box((0.5, 0.2, 0.4), (s, 0.28, 0.75), cl, rot=(0, R.uniform(-0.3, 0.3), 0), bevel=0.06))
    o = join_all(wood + m, "divan")
    uv_cube(o)
    return o


def pots_broken():
    clay = textured("clay_old", "clay_old", 0.9)
    parts = []
    for _ in range(9):
        r = R.uniform(0.04, 0.12)
        a = R.uniform(0, math.tau)
        d = R.uniform(0, 0.4)
        parts.append(box((r * 1.6, r * 0.2, r * 1.2), (math.cos(a) * d, math.sin(a) * d, 0.02), clay, rot=(R.uniform(-.5, .5), R.uniform(-.5, .5), R.uniform(0, 3)), bevel=0))
    parts.append(lathe([(0.0, 0), (0.12, 0), (0.18, 0.12), (0.22, 0.25), (0.14, 0.3)], 12, clay, "pot"))
    parts[-1].rotation_euler = (1.3, 0.2, 0.0)
    parts[-1].location = (0.1, 0.0, 0.1)
    return join_all(parts, "pots_broken")


PIECES3 = [("tree_a", tree_a), ("tree_b", tree_b), ("tree_c", tree_c), ("tree_dead", tree_dead), ("bush_a", bush_a), ("bush_b", bush_b),
           ("fern", fern), ("grass_tuft", grass_tuft), ("vines", ivy), ("curtain", curtain), ("tapestry", tapestry), ("rug", rug),
           ("cobweb", cobweb), ("cobweb_b", cobweb_b), ("cobweb_orb", cobweb_orb), ("urn_a", urn_a), ("urn_b", urn_b), ("barrel", barrel), ("table", table), ("stool", stool), ("shelf", shelf),
           ("candle", candle), ("chandelier", chandelier), ("divan", divan), ("pots_broken", pots_broken)]
V3 = {"tree_a": ((10, -14, 5), (0, 0, 4.5)), "tree_b": ((12, -16, 6), (0, 0, 5.5)), "tree_c": ((10, -13, 4.5), (0, 0, 4)),
      "tree_dead": ((10, -13, 4.5), (0, 0, 4)), "bush_a": ((3.5, -4, 2), (0, 0, 0.7)), "bush_b": ((5, -6, 2.5), (0, 0, 0.9)),
      "fern": ((2.2, -2.6, 1.6), (0, 0, 0.3)), "grass_tuft": ((1.5, -1.8, 0.9), (0, 0, 0.3)), "vines": ((0, -4, 1.8), (0, 0, 1.7)),
      "curtain": ((0, -3.6, 1.8), (0, 0, 1.6)), "tapestry": ((0, -3.2, 1.7), (0, 0, 1.7)), "rug": ((3, -3, 3), (0, 0, 0)),
      "cobweb": ((0.5, -2, -0.5), (0.5, 0, -0.5)), "cobweb_b": ((0.5, -2, -0.5), (0.5, 0, -0.5)), "cobweb_orb": ((0, -2, 0), (0, 0, 0)), "urn_a": ((2, -2.5, 1.2), (0, 0, 0.5)), "urn_b": ((2, -2.5, 1.2), (0, 0, 0.5)),
      "barrel": ((2.5, -3, 1.6), (0, 0, 0.5)), "table": ((2.8, -3, 1.8), (0, 0, 0.5)), "stool": ((1.6, -2, 1.0), (0, 0, 0.3)),
      "shelf": ((2.5, -4.5, 1.8), (0, 0, 1.1)), "candle": ((0.6, -0.8, 0.4), (0, 0, 0.1)), "chandelier": ((2, -2.5, 1.0), (0, 0, 0)),
      "divan": ((3.4, -3.8, 2.0), (0, 0, 0.5)), "pots_broken": ((1.5, -2, 1.2), (0, 0, 0.1))}

if __name__ == "__main__":
    only = [a for a in sys.argv if a.startswith("--only=")]
    want = only[0].split("=")[1].split(",") if only else None
    for i, (name, fn) in enumerate(PIECES3):
        if want and name not in want:
            continue
        clear()
        R.seed(200 + i)
        K.RND.seed(200 + i)
        o = fn()
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        export(o, name)
        print("exported", name, len(o.data.polygons), "faces")
        render_piece(o, name, *V3[name])
