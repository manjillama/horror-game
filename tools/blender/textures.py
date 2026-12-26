"""Procedural, tileable, WORN textures for the palace kit (numpy, run inside Blender).
Each texture is 2 m x 2 m of surface. Writes albedo + normal PNGs into game/assets/kit/tex/.

  plaster_brick : once-white lime plaster, now grey, soaked, algae-streaked, over crumbling masonry
  wood_old      : dark carved wood, split grain, last flecks of vermilion and verdigris paint
  stone_old     : weathered grey stone, pitted, stained, mossy
"""
import numpy as np
import bpy, os

N = 1024   # each texture covers 2 m x 2 m (1 px = 2 mm)


def fbm(seed, beta=2.0, ax=1.0, ay=1.0):
    """Tileable 1/f^beta noise in 0..1. ax/ay stretch it (ay large = streaks along Y)."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((N, N)))
    fy = np.fft.fftfreq(N)[:, None] * ay
    fx = np.fft.fftfreq(N)[None, :] * ax
    r = np.sqrt(fx ** 2 + fy ** 2)
    r[0, 0] = 1.0
    out = np.real(np.fft.ifft2(f / r ** beta))
    out -= out.min()
    return out / out.max()


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


def normal_from_height(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def save(name, rgb):
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "kit", "tex")
    os.makedirs(out, exist_ok=True)
    img = bpy.data.images.new(name, N, N, alpha=False)
    rgba = np.ones((N, N, 4), dtype=np.float32)
    rgba[..., :3] = np.flipud(np.clip(rgb, 0, 1))  # image rows run bottom-up
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = os.path.join(out, name + ".png")
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def moss_layer(seed, lo=0.52, hi=0.62, ax=1.0, ay=1.0, amount=1.0):
    """Fuzzy moss: ragged high-frequency edges, clumpy colour (dark green, olive, yellow-green, brown
    dead tufts) and a height field for a bump. Returns (mask, colour, height)."""
    low = fbm(seed, 1.7, ax=ax, ay=ay)
    hf = fbm(seed + 1, 0.9)                       # fine, crunchy detail
    clump = fbm(seed + 2, 1.4)
    edge = low + 0.30 * (hf - 0.5) + 0.12 * (clump - 0.5)
    mask = smooth(edge, lo, hi) * amount
    c = fbm(seed + 3, 1.2)
    dark = np.array([0.045, 0.085, 0.035]); olive = np.array([0.14, 0.17, 0.06])
    lime = np.array([0.22, 0.25, 0.08]); brown = np.array([0.13, 0.10, 0.05])
    col = mix(dark + 0 * olive, olive, smooth(c, 0.35, 0.65))
    col = mix(col, lime, smooth(hf, 0.62, 0.8) * 0.8)
    col = mix(col, brown, smooth(fbm(seed + 4, 1.3), 0.66, 0.8) * 0.7)
    col = col * (0.55 + 0.9 * hf[..., None])          # tuft shading
    h = mask * (0.5 + 0.9 * hf + 0.3 * clump)
    return mask, col, h


def plaster_brick():
    """Lime plaster that was white once: now grey, soaked, streaked with algae and black mould,
    cracked, and sloughing off a dark, crumbling masonry core."""
    ys, xs = np.mgrid[0:N, 0:N]
    course_h, brick_w = 32, 128
    row = ys // course_h
    xo = (xs + (row % 2) * (brick_w // 2)) % brick_w
    yo = ys % course_h
    mortar = (xo < 4) | (yo < 3)
    bid = (row * 7 + (xs + (row % 2) * (brick_w // 2)) // brick_w * 13) % 17 / 17.0
    brick_col = np.array([0.42, 0.21, 0.14]) * (0.7 + 0.6 * bid[..., None]) * (0.6 + 0.7 * fbm(1, 1.5)[..., None])
    mortar_col = np.array([0.30, 0.28, 0.25]) * (0.7 + 0.5 * fbm(2, 1.2)[..., None])
    base = np.where(mortar[..., None], mortar_col, brick_col)
    edge = np.minimum(np.minimum(xo, brick_w - xo), np.minimum(yo, course_h - yo)).astype(float)
    brick_h = np.where(mortar, 0.0, 0.5 + 0.5 * smooth(edge, 3, 11)) * (0.7 + 0.5 * fbm(3, 2.0))
    mk0, mc0, mh0 = moss_layer(11, 0.56, 0.68)
    base = mix(base, mc0, mk0 * 0.9)   # moss on the exposed core

    m = 0.5 * fbm(4, 1.5) + 0.5 * fbm(5, 1.1)
    plaster = smooth(m, 0.40, 0.42)                        # ~70 % still clinging, hard ragged edge
    pcol = np.array([0.80, 0.77, 0.69]) * (0.75 + 0.4 * fbm(6, 1.6)[..., None])         # was white
    pcol *= (0.45 + 0.8 * smooth(fbm(12, 1.3), 0.2, 0.85))[..., None]                   # soaked, dark patches
    rain = fbm(7, 1.8, ax=16.0, ay=0.6)
    pcol *= (0.55 + 0.7 * smooth(rain, 0.3, 0.85))[..., None]                            # grimy vertical runs
    mk1, mc1, mh1 = moss_layer(8, 0.55, 0.66, ax=6.0, ay=0.9)
    pcol = mix(pcol, mc1, mk1 * 0.95)                                                    # moss colonies in the damp
    algae = smooth(fbm(13, 1.4, ax=10.0, ay=0.8), 0.55, 0.75) * 0.35
    pcol = mix(pcol, np.array([0.30, 0.31, 0.24]), algae)                               # pale grey-green film, not paint
    mould = smooth(fbm(14, 0.6), 0.74, 0.8)
    pcol = mix(pcol, np.array([0.02, 0.025, 0.02]), mould * 0.85)                        # black mould speckle
    salt = smooth(fbm(15, 0.7), 0.82, 0.86)
    pcol = mix(pcol, np.array([0.7, 0.7, 0.66]), salt * 0.6)                             # salt bloom
    crack = smooth(0.006 - np.abs(fbm(16, 1.5, ax=1.0, ay=1.0) - 0.5), 0.0, 0.006)
    pcol *= (1 - 0.85 * crack)[..., None]
    col = mix(base, pcol, plaster)
    h = brick_h * (1 - plaster) + 1.3 * plaster * (0.9 + 0.2 * fbm(10, 2.0)) - 0.9 * crack
    h = h + 0.8 * mk1 * mh1 * plaster + 0.8 * mk0 * mh0 * (1 - plaster)
    save("plaster_brick_albedo", col)
    save("plaster_brick_normal", normal_from_height(h, 9.0))


def wood_old():
    """Rotten, silver-grey, soaked timber: deep splits, dark damp, fungal green, paint all but gone."""
    grain = fbm(20, 1.4, ax=22.0, ay=0.6)
    rings = 0.5 + 0.5 * np.sin(grain * 40.0)
    base = mix(np.array([0.22, 0.13, 0.08]), np.array([0.48, 0.34, 0.22]), 0.4 * rings + 0.5 * fbm(21, 1.8))
    base *= (0.55 + 0.8 * smooth(fbm(29, 1.3), 0.25, 0.8))[..., None]                    # damp
    ridged = np.abs(fbm(22, 1.6, ax=18.0, ay=0.4) - 0.5)
    cracks = smooth(0.03 - ridged, 0.0, 0.03)
    base *= (1 - 0.9 * cracks)[..., None]
    mkw, mcw, mhw = moss_layer(30, 0.58, 0.70, ax=6.0, ay=0.8, amount=0.9)
    base = mix(base, mcw, mkw)  # moss/fungus
    base = mix(base, np.array([0.3, 0.07, 0.04]), smooth(fbm(23, 1.5), 0.78, 0.82) * 0.5)  # last specks of vermilion
    base = mix(base, np.array([0.02, 0.02, 0.02]), smooth(fbm(31, 0.6), 0.76, 0.82) * 0.8)    # rot / mould
    h = 0.5 + 0.1 * rings + 0.1 * fbm(28, 2.0) - 0.8 * cracks + 0.5 * mkw * mhw
    save("wood_old_albedo", base)
    save("wood_old_normal", normal_from_height(h, 9.0))


def stone_old():
    """Dark, soaked stone: algae curtains, black staining, white salts."""
    n1, n2 = fbm(40, 2.0), fbm(41, 1.2)
    base = mix(np.array([0.10, 0.10, 0.10]), np.array([0.36, 0.34, 0.30]), 0.6 * n1 + 0.4 * n2)
    base = mix(base, np.array([0.12, 0.09, 0.06]), smooth(fbm(47, 1.4), 0.5, 0.75) * 0.7)   # ground-in dirt
    pits = smooth(fbm(42, 2.8), 0.68, 0.78)
    base *= (1 - 0.5 * pits[..., None])
    base *= (0.8 + 0.35 * smooth(fbm(43, 1.8, ax=3.0, ay=1.0), 0.25, 0.8))[..., None]
    mks, mcs, mhs = moss_layer(44, 0.56, 0.68, ax=2.0)
    base = mix(base, mcs, mks)
    base = mix(base, np.array([0.65, 0.65, 0.6]), smooth(fbm(45, 0.7), 0.83, 0.87) * 0.5)
    crack = smooth(0.006 - np.abs(fbm(46, 1.5) - 0.5), 0.0, 0.006)
    base *= (1 - 0.85 * crack)[..., None]
    h = 0.6 * n1 + 0.3 * n2 - 0.5 * pits - 0.9 * crack + 0.6 * mks * mhs
    save("stone_old_albedo", base)
    save("stone_old_normal", normal_from_height(h, 8.0))


def ground_forest():
    """Forest floor: dark soil, moss, rotting leaf litter, small stones, roots of damp."""
    n1, n2, n3 = fbm(60, 2.0), fbm(61, 1.1), fbm(62, 2.6)
    soil = mix(np.array([0.07, 0.055, 0.04]), np.array([0.20, 0.15, 0.10]), 0.5 * n1 + 0.5 * n2)
    moss, mcg, mhg = moss_layer(63, 0.50, 0.62)
    soil = mix(soil, mcg, moss * 0.9)
    leaves = smooth(fbm(64, 0.9), 0.62, 0.70)
    soil = mix(soil, np.array([0.28, 0.16, 0.06]) * (0.5 + 0.8 * fbm(65, 0.8)[..., None]), leaves * 0.7)
    stones = smooth(fbm(66, 0.5), 0.80, 0.84)
    soil = mix(soil, np.array([0.30, 0.30, 0.28]), stones * 0.7)
    wet = smooth(fbm(67, 2.2), 0.55, 0.8)
    soil *= (1 - 0.35 * wet[..., None])
    h = 0.5 * n1 + 0.2 * n3 + 0.4 * stones + 0.2 * leaves + 0.5 * moss * mhg
    save("ground_forest_albedo", soil)
    save("ground_forest_normal", normal_from_height(h, 7.0))


def bark():
    """Deep vertical furrows, lichen and wet black."""
    f = fbm(70, 1.3, ax=26.0, ay=0.5)
    ridges = np.abs(f - 0.5)
    furrow = smooth(0.06 - ridges, 0.0, 0.06)
    base = mix(np.array([0.10, 0.08, 0.06]), np.array([0.26, 0.21, 0.17]), 0.7 * fbm(71, 1.6, ax=14.0, ay=0.6))
    base *= (1 - 0.8 * furrow)[..., None]
    mkb, mcb, mhb = moss_layer(72, 0.60, 0.70)
    base = mix(base, mcb, mkb * 0.8)      # moss
    base = mix(base, np.array([0.01, 0.01, 0.01]), smooth(fbm(73, 1.0, ax=6.0, ay=0.7), 0.68, 0.8) * 0.7)
    h = 0.6 * f - 0.9 * furrow + 0.5 * mkb * mhb
    save("bark_albedo", base)
    save("bark_normal", normal_from_height(h, 10.0))


def leaves():
    """Dense dark foliage: overlapping leaf-sized blotches, light and dark."""
    big = fbm(80, 1.8)
    leaf = fbm(81, 0.35)
    sp = fbm(82, 0.2)
    base = mix(np.array([0.025, 0.07, 0.03]), np.array([0.10, 0.22, 0.07]), 0.6 * leaf + 0.4 * big)
    base = mix(base, np.array([0.015, 0.03, 0.02]), smooth(sp, 0.45, 0.6) * 0.8)
    base = mix(base, np.array([0.30, 0.24, 0.05]), smooth(fbm(83, 0.5), 0.78, 0.84) * 0.5)   # a few yellowing leaves
    h = leaf * 0.8 + sp * 0.5
    save("leaves_albedo", base)
    save("leaves_normal", normal_from_height(h, 5.0))


def _painting(name, seed, kind, cloth, skin):
    """A portrait or landscape oil painting, a century or two into mould and craquelure."""
    ys, xs = np.mgrid[0:N, 0:N].astype(float)
    u, v = xs / N, ys / N
    bg = mix(np.array([0.05, 0.035, 0.025]), np.array([0.16, 0.11, 0.07]), 0.6 * (1 - v) + 0.4 * fbm(seed, 2.0))
    col = bg
    if kind == "portrait":
        head = ((u - 0.5) / 0.15) ** 2 + ((v - 0.34) / 0.20) ** 2 < 1
        neck = (np.abs(u - 0.5) < 0.05) & (v > 0.4) & (v < 0.55)
        body = (np.abs(u - 0.5) < 0.12 + (v - 0.5) * 0.9) & (v > 0.5)
        crown = (np.abs(u - 0.5) < 0.12 - (0.2 - v) * 0.35) & (v > 0.07) & (v < 0.19)
        col = np.where(body[..., None], np.array(cloth) * (0.7 + 0.6 * fbm(seed + 1, 1.5)[..., None]), col)
        col = np.where(neck[..., None], np.array(skin) * 0.7, col)
        col = np.where(head[..., None], np.array(skin) * (0.55 + 0.7 * fbm(seed + 2, 2.0)[..., None]), col)
        col = np.where(crown[..., None], np.array([0.55, 0.42, 0.12]) * (0.6 + 0.6 * fbm(seed + 3, 1.2)[..., None]), col)
        eyes = (((u - 0.45) / 0.02) ** 2 + ((v - 0.32) / 0.01) ** 2 < 1) | (((u - 0.55) / 0.02) ** 2 + ((v - 0.32) / 0.01) ** 2 < 1)
        col = np.where(eyes[..., None], np.array([0.03, 0.02, 0.02]), col)
    else:
        hills = 0.55 + 0.12 * np.sin(u * 9 + 1) + 0.08 * np.sin(u * 23) + 0.2 * fbm(seed + 4, 2.4)
        col = np.where((v > hills)[..., None], np.array([0.05, 0.10, 0.05]) * (0.6 + 0.8 * fbm(seed + 5, 1.6)[..., None]), col)
        sky = mix(np.array([0.12, 0.10, 0.14]), np.array([0.40, 0.30, 0.20]), (v / 0.6).clip(0, 1))
        col = np.where((v <= hills)[..., None], sky, col)
        peaks = (v > 0.28 + 0.25 * np.abs(np.sin(u * 5 + 0.5))) & (v < hills - 0.02)
        col = np.where(peaks[..., None], np.array([0.12, 0.12, 0.17]) * (0.7 + 0.5 * fbm(seed + 6, 1.8)[..., None]), col)
    col *= (0.55 + 0.7 * smooth(fbm(seed + 7, 1.4), 0.2, 0.85))[..., None]                 # darkening varnish
    col = mix(col, np.array([0.10, 0.22, 0.12]), smooth(fbm(seed + 8, 1.5), 0.58, 0.72) * 0.7)   # mould
    col = mix(col, np.array([0.55, 0.55, 0.5]), smooth(fbm(seed + 9, 0.7), 0.84, 0.88) * 0.6)    # salts
    streak = smooth(fbm(seed + 10, 1.8, ax=14.0, ay=0.5), 0.55, 0.7)
    col *= (1 - 0.6 * streak)[..., None]                                                     # water stains running down
    crack = smooth(0.005 - np.abs(fbm(seed + 11, 1.6) - 0.5), 0.0, 0.005)
    col *= (1 - 0.9 * crack)[..., None]
    flake = smooth(fbm(seed + 12, 1.2), 0.80, 0.83)
    col = mix(col, np.array([0.45, 0.40, 0.30]), flake * 0.9)                                # bare canvas
    save(name, col)


def paintings():
    _painting("painting_a", 100, "portrait", [0.35, 0.05, 0.06], [0.60, 0.42, 0.30])
    _painting("painting_b", 140, "portrait", [0.08, 0.18, 0.32], [0.66, 0.50, 0.38])
    _painting("painting_c", 180, "landscape", [0, 0, 0], [0, 0, 0])


def brass_old():
    """Tarnished brass: near-black oxide, dull dark gold showing through worn edges, green verdigris crusts, dents."""
    n1, n2, hf = fbm(200, 1.8), fbm(201, 1.2), fbm(202, 0.8)
    gold = np.array([0.30, 0.20, 0.07]); dark = np.array([0.07, 0.05, 0.035])
    base = mix(dark + 0 * gold, gold, smooth(n1, 0.45, 0.8) * 0.8)
    base *= (0.7 + 0.5 * hf[..., None])
    vm = smooth(n2 + 0.25 * (hf - 0.5), 0.55, 0.68)
    verd = mix(np.array([0.08, 0.20, 0.15]) + 0 * dark, np.array([0.20, 0.36, 0.28]), smooth(fbm(203, 0.9), 0.4, 0.8))
    base = mix(base, verd * (0.6 + 0.6 * hf[..., None]), vm * 0.85)
    scratch = smooth(0.01 - np.abs(fbm(204, 1.6, ax=12.0, ay=0.7) - 0.5), 0.0, 0.01)
    base = base * (1 - 0.5 * scratch[..., None]) + 0.05 * scratch[..., None]
    h = 0.4 * n1 + 0.5 * hf + 0.8 * vm - 0.5 * scratch
    save("brass_old_albedo", base)
    save("brass_old_normal", normal_from_height(h, 6.0))


def clay_old():
    """Terracotta gone chalky and grimy, with moss in the damp and white salt."""
    n1, hf = fbm(210, 1.6), fbm(211, 0.9)
    base = mix(np.array([0.12, 0.06, 0.04]), np.array([0.33, 0.17, 0.10]), smooth(n1, 0.3, 0.8))
    base *= (0.6 + 0.7 * hf[..., None])
    base = mix(base, np.array([0.45, 0.42, 0.36]), smooth(fbm(212, 1.0), 0.66, 0.78) * 0.6)   # salts
    base = mix(base, np.array([0.02, 0.02, 0.02]), smooth(fbm(213, 1.2, ax=8.0, ay=0.6), 0.6, 0.78) * 0.7)
    mk, mc, mh = moss_layer(214, 0.60, 0.7)
    base = mix(base, mc, mk * 0.85)
    crack = smooth(0.006 - np.abs(fbm(215, 1.5) - 0.5), 0.0, 0.006)
    base *= (1 - 0.85 * crack)[..., None]
    h = 0.5 * n1 + 0.4 * hf - 0.9 * crack + 0.5 * mk * mh
    save("clay_old_albedo", base)
    save("clay_old_normal", normal_from_height(h, 6.0))


def wax_old():
    """Yellowed, dusty, drippy tallow: stained cream with soot-grey and brown streaks."""
    n1, hf = fbm(220, 1.5), fbm(221, 1.0)
    base = mix(np.array([0.30, 0.25, 0.14]), np.array([0.52, 0.45, 0.28]), smooth(n1, 0.3, 0.8))
    drips = fbm(222, 1.4, ax=14.0, ay=0.4)
    base *= (0.6 + 0.6 * smooth(drips, 0.3, 0.8))[..., None]
    base = mix(base, np.array([0.05, 0.04, 0.03]), smooth(fbm(223, 1.2, ax=10.0, ay=0.5), 0.62, 0.8) * 0.7)  # soot
    base = mix(base, np.array([0.40, 0.40, 0.36]), smooth(fbm(224, 0.8), 0.7, 0.82) * 0.5)  # dust
    h = 0.5 * n1 + 0.3 * hf + 0.4 * drips
    save("wax_old_albedo", base)
    save("wax_old_normal", normal_from_height(h, 5.0))


def iron_old():
    """Rusted wrought iron: orange-brown scale over black, flaking, pitted."""
    n1, hf = fbm(230, 1.7), fbm(231, 0.8)
    base = mix(np.array([0.05, 0.035, 0.03]), np.array([0.32, 0.14, 0.05]), smooth(n1, 0.35, 0.75))
    base *= (0.55 + 0.8 * hf[..., None])
    base = mix(base, np.array([0.02, 0.02, 0.02]), smooth(fbm(232, 1.0), 0.62, 0.78) * 0.7)
    base = mix(base, np.array([0.40, 0.22, 0.08]), smooth(fbm(233, 0.7), 0.74, 0.84) * 0.6)
    h = 0.5 * n1 + 0.6 * hf
    save("iron_old_albedo", base)
    save("iron_old_normal", normal_from_height(h, 7.0))


def book_old():
    """Cloth/leather book covers laid out in vertical bands: faded reds, browns, greens, indigo; cracked, dusty, mouldy."""
    ys, xs = np.mgrid[0:N, 0:N]
    rng = np.random.default_rng(240)
    cols = [(0.20, 0.05, 0.04), (0.12, 0.07, 0.04), (0.06, 0.10, 0.06), (0.05, 0.06, 0.14), (0.16, 0.13, 0.07), (0.08, 0.04, 0.05)]
    band = (xs // 64) % 16
    pick = rng.integers(0, len(cols), 16)
    base = np.array([cols[i] for i in pick], np.float32)[band]
    n1, hf = fbm(241, 1.4), fbm(242, 0.8)
    base = base * (0.6 + 0.8 * hf[..., None]) * (0.7 + 0.5 * n1[..., None])
    # gilt spine bands, mostly rubbed away
    for y0 in (80, 150, 700, 770):
        m = (np.abs(ys - y0) < 5)[..., None] & (hf[..., None] > 0.55)
        base = np.where(m, np.array([0.34, 0.26, 0.10]), base)
    base = mix(base, np.array([0.40, 0.38, 0.33]), smooth(fbm(243, 1.0), 0.66, 0.8) * 0.55)   # dust / mildew bloom
    mk, mc, mh = moss_layer(244, 0.64, 0.74)
    base = mix(base, mc, mk * 0.5)
    crack = smooth(0.006 - np.abs(fbm(245, 1.5) - 0.5), 0.0, 0.006)
    base *= (1 - 0.8 * crack)[..., None]
    h = 0.5 * hf - 0.8 * crack
    save("book_old_albedo", base)
    save("book_old_normal", normal_from_height(h, 5.0))

def mattress_old():
    """Old ticking: faded cream/blue-grey stripes, big brown damp stains, mildew, a century of dust, burst seams."""
    ys, xs = np.mgrid[0:N, 0:N]
    stripe = ((xs // 48) % 2).astype(np.float32)
    base = mix(np.array([0.34, 0.31, 0.24]), np.array([0.22, 0.25, 0.28]), stripe)
    n1, hf = fbm(250, 1.6), fbm(251, 0.8)
    base *= (0.55 + 0.7 * hf[..., None]) * (0.7 + 0.5 * n1[..., None])
    stain = smooth(fbm(252, 1.8), 0.50, 0.66)
    base = mix(base, np.array([0.14, 0.08, 0.04]), stain * 0.8)
    mk, mc, mh = moss_layer(253, 0.62, 0.72)
    base = mix(base, mc * 1.2, mk * 0.7)
    base = mix(base, np.array([0.42, 0.40, 0.36]), smooth(fbm(254, 1.0), 0.68, 0.8) * 0.4)
    seam = np.abs(((ys + 20) % 256) - 128) < 3
    base *= np.where(seam, 0.4, 1.0)[..., None]
    tear = smooth(0.012 - np.abs(fbm(255, 1.3) - 0.5), 0.0, 0.012)
    base *= (1 - 0.9 * tear)[..., None]
    h = 0.3 * stripe + 0.5 * hf - 0.6 * tear + 0.5 * mk * mh
    save("mattress_old_albedo", base)
    save("mattress_old_normal", normal_from_height(h, 5.0))

def build_all():
    plaster_brick()
    wood_old()
    stone_old()
    ground_forest()
    bark()
    leaves()
    paintings()
    brass_old()
    clay_old()
    wax_old()
    iron_old()
    book_old()
    mattress_old()
    print("textures written")


if __name__ == "__main__":
    build_all()
