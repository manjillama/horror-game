"""RGBA sprite textures for alpha-cut foliage, cobwebs, rugs and cloth. Run inside Blender:
   Blender -b -P textures2.py"""
import numpy as np, bpy, os, math, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import textures as T

S = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "kit", "tex")


def save_rgba(name, rgb, a):
    img = bpy.data.images.new(name, rgb.shape[1], rgb.shape[0], alpha=True)
    px = np.ones((rgb.shape[0], rgb.shape[1], 4), dtype=np.float32)
    px[..., :3] = np.clip(rgb, 0, 1)
    px[..., 3] = np.clip(a, 0, 1)
    px = np.flipud(px)
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(OUT, name + ".png")
    img.file_format = "PNG"
    img.alpha_mode = "STRAIGHT"
    img.save()
    bpy.data.images.remove(img)


def grid(n=S):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) / n
    return x, y


def leaf_cluster(name, seed, base, tip, count=9, long=0.42, wide=0.13):
    rng = np.random.default_rng(seed)
    HOLES = np.array(T.fbm(seed + 900, 1.0))
    HOLES = np.array(__import__("PIL.Image", fromlist=["x"]).fromarray((HOLES * 255).astype(np.uint8)).resize((S, S))) / 255.0 if HOLES.shape[0] != S else HOLES
    x, y = grid()
    rgb = np.zeros((S, S, 3), np.float32)
    alpha = np.zeros((S, S), np.float32)
    for i in range(count):
        ox, oy = 0.5 + rng.uniform(-0.12, 0.12), 0.97 - rng.uniform(0, 0.08)     # stem end at the bottom
        ang = rng.uniform(-1.2, 1.2) + (i - count / 2) * 0.05
        L = long * rng.uniform(0.7, 1.15)
        W = wide * rng.uniform(0.8, 1.2)
        dx, dy = x - ox, oy - y
        c, s = math.cos(ang), math.sin(ang)
        u = (dx * s + dy * c) / L          # along the leaf, 0 at the stem
        v = (dx * c - dy * s) / W          # across
        bend = 0.18 * u * u * rng.choice([-1, 1])
        v = v - bend / W * 0.3
        t = np.clip(u, 0, 1)
        env = np.sin(np.pi * t ** 0.75) * (u > 0) * (u < 1)
        m = np.clip((env - np.abs(v) * 1.0) * 14.0, 0, 1) * (u > 0) * (u < 1.0)
        # look: midrib, side veins, colour gradient and a little decay
        vein = np.abs(np.sin((u * 9.0 - np.abs(v) * 1.6) * math.pi)) ** 8
        rib = np.exp(-(v * 14.0) ** 2)
        col = base[None, None, :] * (1 - t[..., None]) + tip[None, None, :] * t[..., None]
        shade = 0.82 + 0.18 * rng.uniform() + 0.12 * (0.5 - np.abs(v))[..., None]
        col = col * shade
        col = col + (np.array([0.10, 0.12, 0.05]) * (vein * 0.5 + rib * 0.9))[..., None].transpose(0, 1, 2) if False else col
        col = col + np.stack([vein * 0.035 + rib * 0.07, vein * 0.05 + rib * 0.09, vein * 0.01 + rib * 0.02], -1)
        # wild, uncared-for leaves: weaker veins, dull olive/yellow/brown colour, insect holes, torn edges
        col = col - np.stack([vein * 0.02 + rib * 0.04, vein * 0.03 + rib * 0.05, vein * 0.005 + rib * 0.01], -1)
        grey = col.mean(-1, keepdims=True)
        col = (col * 0.72 + grey * 0.28) * 0.85
        roll = rng.random()
        if roll < 0.28:       # yellowing
            col = col * 0.5 + np.array([0.20, 0.17, 0.04]) * 0.5 * (0.6 + 0.8 * t[..., None])
        elif roll < 0.42:     # dead brown
            col = col * 0.3 + np.array([0.16, 0.09, 0.03]) * 0.7
        holes = np.roll(HOLES, (int(rng.integers(0, S)), int(rng.integers(0, S))), (0, 1))
        m = m * (holes > (0.30 if roll < 0.42 else 0.18))
        m = m * np.clip((env * 1.15 - np.abs(v) * 1.0 + 0.04 * (HOLES - 0.5)) * 14.0, 0, 1)
        if rng.random() < 0.3:    # browning edge
            edge = np.clip(np.abs(v) * 1.2 - 0.25 + 0.3 * (1 - env), 0, 1)
            col = col * (1 - edge[..., None] * 0.6) + np.array([0.12, 0.07, 0.02]) * edge[..., None] * 0.6
        take = (m > alpha) & (m > 0.02)
        rgb[take] = col[take]
        alpha = np.maximum(alpha, m)
    save_rgba(name, rgb, alpha)


def fern_frond():
    """A proper pinnate fern frond, base at the bottom of the image: a gently curving rachis, 26 pairs of
    serrated, pointed leaflets that shorten toward the tip, with dull, ageing colour (some yellowed, torn, missing)."""
    rng = np.random.default_rng(61)
    x, y = grid()
    rgb = np.zeros((S, S, 3), np.float32)
    alpha = np.zeros((S, S), np.float32)
    def rach(t):                                    # t: 0 at the base, 1 at the tip
        return 0.5 + 0.05 * math.sin(t * 2.4), 0.97 - 0.94 * t
    K = 30
    for k in range(K):
        t = 0.04 + 0.94 * k / K
        px, py = rach(t)
        Lk = 0.30 * (math.sin(math.pi * min(1.0, 0.18 + 0.82 * (1 - t) ** 0.9))) * (0.85 + 0.3 * rng.random()) + 0.03
        for side in (-1, 1):
            if rng.random() < 0.08:
                continue                            # a missing leaflet
            ang = side * (1.15 - 0.45 * t) + rng.normal(0, 0.04)      # forward-sweeping
            dx, dy = math.sin(ang), -math.cos(ang)
            L = Lk * rng.uniform(0.8, 1.05) * (0.7 if rng.random() < 0.12 else 1.0)
            wd = 0.011 + 0.010 * (1 - t)
            u = ((x - px) * dx + (y - py) * dy) / L
            v = (-(x - px) * dy + (y - py) * dx) / wd
            env = np.sin(np.pi * np.clip(u, 0, 1) ** 0.75) * (1 + 0.07 * np.sin(u * 30 + k))
            m = np.clip((env - np.abs(v)) * 6.0, 0, 1) * (u > 0) * (u < 1)
            if rng.random() < 0.25:                 # insect-eaten notch
                m *= 1 - (np.abs(u - rng.uniform(0.3, 0.9)) < 0.07) 
            g = 0.5 + 0.4 * (1 - t)
            col = np.stack([0.05 + 0.04 * g, 0.12 + 0.10 * g, 0.04 + 0.02 * g], -1) * rng.uniform(0.75, 1.1)
            col = col * np.ones((S, S, 1))
            col += (np.exp(-(v * 3.0) ** 2) * 0.04)[..., None] * np.array([0.5, 0.8, 0.2])        # midrib
            r = rng.random()
            if r < 0.22:
                col = col * 0.4 + np.array([0.16, 0.13, 0.04]) * 0.6 * np.clip(u, 0, 1)[..., None] * 1.5   # yellowing from the tip
            elif r < 0.30:
                col = col * 0.3 + np.array([0.13, 0.08, 0.03]) * 0.7                                        # dead
            take = (m > alpha) & (m > 0.02)
            rgb[take] = col[take]
            alpha = np.maximum(alpha, m)
    # the rachis
    tt = np.linspace(0, 1, 800)
    for tv in tt:
        px, py = rach(tv)
        ix, iy = int(px * S), int(py * S)
        w = int(3 - 1.5 * tv)
        rgb[iy - 1:iy + 1, ix - w:ix + w] = np.array([0.09, 0.13, 0.05])
        alpha[iy - 1:iy + 1, ix - w:ix + w] = 1.0
    save_rgba("fern_sprite", rgb, alpha)


def grass_blades():
    rng = np.random.default_rng(5)
    x, y = grid()
    a = np.zeros((S, S), np.float32)
    rgb = np.zeros((S, S, 3), np.float32)
    for i in range(34):
        bx = rng.uniform(0.08, 0.92)
        h = rng.uniform(0.55, 0.98)
        lean = rng.uniform(-0.35, 0.35)
        w = rng.uniform(0.010, 0.022)
        t = (1.0 - y) / h
        cx = bx + lean * t * t
        wd = w * np.clip(1.0 - t, 0, 1) ** 0.8
        m = (np.abs(x - cx) < wd) * (t > 0) * (t < 1)
        g = 0.55 + 0.45 * t
        dry = rng.random() < 0.3
        col = np.stack([(0.16 if dry else 0.06) * g, (0.17 if dry else 0.17) * g + 0.03, (0.04) * g], -1)
        take = m & (a < 0.5)
        rgb[take] = col[take]
        a[m] = 1.0
    save_rgba("grass_sprite", rgb, a)


def _splat(acc, xs, ys, w=1.0):
    n = acc.shape[0]
    x = np.clip(xs * (n - 1), 0, n - 1.001)
    y = np.clip(ys * (n - 1), 0, n - 1.001)
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    for dx, dy, ww in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
        np.add.at(acc, (y0 + dy, x0 + dx), ww * w)


def _line(acc, p0, p1, steps=None, wob=0.0, rng=None, w=1.0):
    n = acc.shape[0]
    length = math.hypot(p1[0] - p0[0], p1[1] - p0[1])
    steps = steps or max(8, int(length * n * 1.6))
    t = np.linspace(0, 1, steps)
    xs = p0[0] + (p1[0] - p0[0]) * t
    ys = p0[1] + (p1[1] - p0[1]) * t
    if wob and rng is not None:
        ph = rng.uniform(0, 6.28)
        xs = xs + wob * np.sin(t * rng.uniform(3, 9) + ph) * np.sin(t * math.pi)
    _splat(acc, xs, ys, w)


def _finish_web(name, acc, rng, seed):
    n = acc.shape[0]
    blur = acc * 0.5
    for sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
        blur += np.roll(acc, sh[1], sh[0]) * 0.25
    a = np.clip((blur - 0.18) * 1.7, 0, 1)
    dust = T.smooth(T.fbm(seed, 0.7), 0.7, 0.8)
    rgb = np.ones((n, n, 3), np.float32) * (0.80 + 0.12 * dust[..., None])
    rgb[..., 2] *= 0.96
    save_rgba(name, rgb, a)


def web_corner(name, seed):
    """A real ceiling-corner web: irregular radial spokes from the corner, drooping cross-threads between them,
    clumped with dust, several threads broken. Everything is anchored at the corner and the two wall edges."""
    rng = np.random.default_rng(seed)
    n = 1024
    acc = np.zeros((n, n), np.float32)
    nsp = 8
    angs = np.sort(rng.uniform(0.05, math.pi / 2 - 0.05, nsp))
    reach = rng.uniform(0.5, 0.85, nsp)
    def pt(a, r):
        return (r * math.cos(a), r * math.sin(a))
    for i in range(nsp):                                   # spokes (double strand, slightly wavy)
        for k in range(2):
            a = angs[i] + rng.normal(0, 0.004)
            p1 = pt(a, reach[i])
            _line(acc, (0, 0), p1, wob=0.004, rng=rng, w=0.9)
    ring_r = np.cumsum(rng.uniform(0.04, 0.075, 12))
    for rr in ring_r:
        for i in range(nsp - 1):
            if rr > min(reach[i], reach[i + 1]) or rng.random() < 0.12:
                continue
            p0, p1 = pt(angs[i], rr), pt(angs[i + 1], rr)
            mid = ((p0[0] + p1[0]) / 2 * 0.93, (p0[1] + p1[1]) / 2 * 0.93)       # sags toward the corner
            steps = 300
            for k in range(2):
                tt = np.linspace(0, 1, steps)
                xs = (1 - tt) ** 2 * p0[0] + 2 * (1 - tt) * tt * mid[0] + tt ** 2 * p1[0]
                ys = (1 - tt) ** 2 * p0[1] + 2 * (1 - tt) * tt * mid[1] + tt ** 2 * p1[1]
                _splat(acc, xs + rng.normal(0, 0.0015, steps), ys + rng.normal(0, 0.0015, steps), 1.0)
    for i in range(70):                                    # fine supporting fibres, hair-thin
        a = rng.uniform(0.02, math.pi / 2 - 0.02)
        r0, r1 = rng.uniform(0.0, 0.5), rng.uniform(0.3, 0.9)
        _line(acc, pt(a, r0), pt(a + rng.normal(0, 0.05), r1), wob=0.006, rng=rng, w=0.55)
    yy, xx = np.mgrid[0:n, 0:n] / n
    dust = T.smooth(T.fbm(seed + 3, 0.6), 0.74, 0.82)
    acc = acc + dust * (acc > 0.2) * 0.8                   # dust clumps on the threads
    acc *= T.smooth(T.fbm(seed + 4, 1.2), 0.2, 0.34)       # ragged tears
    _finish_web(name, acc, rng, seed)


def cobweb():
    web_corner("cobweb", 2)
    web_corner("cobweb_b", 9)
    web_corner("cobweb_orb", 14)


def rug():
    x, y = grid()
    rng = np.random.default_rng(9)
    # border bands and a diamond medallion, in faded reds, indigo and ochre
    bx = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
    red = np.array([0.30, 0.04, 0.05]); indigo = np.array([0.04, 0.06, 0.16]); ochre = np.array([0.34, 0.24, 0.07]); cream = np.array([0.40, 0.34, 0.24])
    col = np.tile(red, (S, S, 1)).astype(np.float32)
    band = (bx > 0.04) & (bx < 0.09)
    col[band] = indigo
    band2 = (bx > 0.11) & (bx < 0.125)
    col[band2] = ochre
    band3 = (bx > 0.0) & (bx < 0.02)
    col[band3] = cream
    d = np.abs(x - 0.5) + np.abs(y - 0.5)
    col[d < 0.28] = indigo
    col[d < 0.22] = red
    col[(d < 0.17)] = ochre
    col[(d < 0.1)] = indigo
    # repeating small motif in the field
    mx = ((x * 16) % 1.0 - 0.5); my = ((y * 16) % 1.0 - 0.5)
    motif = (np.abs(mx) + np.abs(my) < 0.28) & (d > 0.3) & (bx > 0.14)
    col[motif] = ochre * 0.85
    # weave, wear and stains
    weave = 0.9 + 0.1 * np.sin(x * 2200) * np.sin(y * 2200)
    wear = T.fbm(31, 1.6)
    stain = T.smooth(T.fbm(32, 2.2), 0.55, 0.75)
    col = col * weave[..., None] * (0.55 + 0.6 * wear[..., None])
    col = col * (1 - 0.55 * stain[..., None]) + np.array([0.03, 0.025, 0.015]) * stain[..., None]
    # a century of neglect: faded and desaturated, grey with dust, bald/worn patches, damp stains, mould, moth holes
    grey = col.mean(-1, keepdims=True)
    col = (col * 0.6 + grey * 0.4) * 0.85
    dust = T.smooth(T.fbm(34, 1.4), 0.4, 0.75)
    col = col * (1 - 0.5 * dust[..., None]) + np.array([0.22, 0.20, 0.17]) * 0.5 * dust[..., None]
    bald = T.smooth(T.fbm(35, 1.7), 0.58, 0.7)
    col = col * (1 - 0.6 * bald[..., None]) + np.array([0.16, 0.12, 0.08]) * 0.6 * bald[..., None]   # worn down to the foundation
    damp = T.smooth(T.fbm(36, 1.5), 0.62, 0.74)
    col = col * (1 - 0.7 * damp[..., None])
    mk, mc, mh = T.moss_layer(37, 0.70, 0.78)
    col = col * (1 - 0.8 * mk[..., None]) + mc * 0.8 * mk[..., None]
    hole = np.maximum(T.smooth(T.fbm(33, 1.6), 0.66, 0.70), T.smooth(T.fbm(38, 0.7), 0.80, 0.84))
    edge = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
    hole = np.maximum(hole, (edge < 0.012 + 0.03 * T.fbm(39, 1.0)).astype(np.float32))      # frayed, ragged edges
    save_rgba("rug", col.astype(np.float32), 1.0 - hole)


def cloth():
    x, y = grid()
    wv = 0.8 + 0.2 * np.sin(x * 1800) * np.sin(y * 1800)
    base = np.array([0.20, 0.035, 0.05])
    n = T.fbm(41, 1.8)
    col = base[None, None, :] * (0.5 + 0.9 * n[..., None]) * wv[..., None]
    col = col * (1 - 0.6 * T.smooth(T.fbm(42, 2.0), 0.55, 0.8))[..., None]
    gold = (np.abs(((x * 5) % 1.0) - 0.5) < 0.02) * 0.18          # a faded gold stripe
    col = col + gold[..., None] * np.array([0.9, 0.65, 0.2])
    hole = T.smooth(T.fbm(43, 2.2), 0.7, 0.74)
    save_rgba("cloth", col.astype(np.float32), 1.0 - hole)


def plaster_white():
    """Aged white lime plaster: warm off-white, rain streaks, soot and a few hairline cracks. No brick."""
    x, y = grid()
    base = np.array([0.62, 0.58, 0.50])
    n1 = T.fbm(51, 1.8)
    n2 = T.fbm(52, 0.9)
    col = base[None, None, :] * (0.78 + 0.35 * n1[..., None])
    streak = T.fbm(53, 1.0, ax=0.04, ay=1.0)               # long vertical rain streaks
    col = col * (1 - 0.35 * T.smooth(streak, 0.5, 0.8))[..., None]
    soot = T.smooth(T.fbm(54, 2.2), 0.55, 0.8)
    col = col * (1 - 0.45 * soot)[..., None]
    mk, mc, mh = T.moss_layer(55, 0.66, 0.76)
    col = col * (1 - mk[..., None]) + mc * mk[..., None]                                     # moss in the damp
    grime = T.smooth(T.fbm(56, 1.6, ax=12.0, ay=0.5), 0.45, 0.8)
    col = col * (1 - 0.45 * grime[..., None]) * np.array([1.0, 0.97, 0.88])                   # yellowed, rain-streaked
    crack = (np.abs(n2 - 0.5) < 0.006).astype(np.float32)
    col = col * (1 - 0.7 * crack[..., None])
    T.save("plaster_white_albedo", col.astype(np.float32))
    h = n1 * 0.4 + n2 * 0.3 - crack * 0.4 + 0.5 * mk * mh
    T.save("plaster_white_normal", T.normal_from_height(h, 4.0))


if __name__ == "__main__":
    plaster_white()
    leaf_cluster("leaf_sprite", 1, np.array([0.03, 0.10, 0.03]), np.array([0.12, 0.24, 0.07]))
    leaf_cluster("leaf_sprite_b", 2, np.array([0.04, 0.09, 0.025]), np.array([0.22, 0.26, 0.06]), count=11, long=0.36, wide=0.09)
    leaf_cluster("ivy_sprite", 3, np.array([0.02, 0.08, 0.03]), np.array([0.08, 0.20, 0.06]), count=5, long=0.48, wide=0.24)
    fern_frond()
    grass_blades()
    cobweb()
    rug()
    cloth()
    print("sprites written")
