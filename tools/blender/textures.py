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
    brick_col = np.array([0.20, 0.16, 0.13]) * (0.7 + 0.6 * bid[..., None]) * (0.6 + 0.7 * fbm(1, 1.5)[..., None])
    mortar_col = np.array([0.14, 0.14, 0.13]) * (0.7 + 0.5 * fbm(2, 1.2)[..., None])
    base = np.where(mortar[..., None], mortar_col, brick_col)
    edge = np.minimum(np.minimum(xo, brick_w - xo), np.minimum(yo, course_h - yo)).astype(float)
    brick_h = np.where(mortar, 0.0, 0.5 + 0.5 * smooth(edge, 3, 11)) * (0.7 + 0.5 * fbm(3, 2.0))
    base = mix(base, np.array([0.05, 0.08, 0.05]), smooth(fbm(11, 1.6), 0.55, 0.75) * 0.8)   # damp core, algae

    m = 0.5 * fbm(4, 1.5) + 0.5 * fbm(5, 1.1)
    plaster = smooth(m, 0.40, 0.42)                        # ~70 % still clinging, hard ragged edge
    pcol = np.array([0.50, 0.51, 0.49]) * (0.7 + 0.4 * fbm(6, 1.6)[..., None])         # was white
    pcol *= (0.25 + 0.9 * smooth(fbm(12, 1.3), 0.2, 0.85))[..., None]                   # soaked, dark patches
    rain = fbm(7, 1.8, ax=16.0, ay=0.6)
    pcol *= (0.35 + 0.8 * smooth(rain, 0.3, 0.85))[..., None]                            # grimy vertical runs
    algae = smooth(fbm(8, 1.7, ax=10.0, ay=0.8), 0.52, 0.64) * smooth(fbm(13, 1.4), 0.3, 0.6)
    pcol = mix(pcol, np.array([0.05, 0.11, 0.06]), algae * 0.9)                          # algae runs
    mould = smooth(fbm(14, 0.6), 0.74, 0.8)
    pcol = mix(pcol, np.array([0.02, 0.025, 0.02]), mould * 0.85)                        # black mould speckle
    salt = smooth(fbm(15, 0.7), 0.82, 0.86)
    pcol = mix(pcol, np.array([0.7, 0.7, 0.66]), salt * 0.6)                             # salt bloom
    crack = smooth(0.006 - np.abs(fbm(16, 1.5, ax=1.0, ay=1.0) - 0.5), 0.0, 0.006)
    pcol *= (1 - 0.85 * crack)[..., None]
    col = mix(base, pcol, plaster)
    col *= 0.8
    h = brick_h * (1 - plaster) + 1.3 * plaster * (0.9 + 0.2 * fbm(10, 2.0)) - 0.9 * crack
    save("plaster_brick_albedo", col)
    save("plaster_brick_normal", normal_from_height(h, 9.0))


def wood_old():
    """Rotten, silver-grey, soaked timber: deep splits, dark damp, fungal green, paint all but gone."""
    grain = fbm(20, 1.4, ax=22.0, ay=0.6)
    rings = 0.5 + 0.5 * np.sin(grain * 40.0)
    base = mix(np.array([0.09, 0.08, 0.065]), np.array([0.25, 0.22, 0.18]), 0.4 * rings + 0.5 * fbm(21, 1.8))
    base *= (0.35 + 0.9 * smooth(fbm(29, 1.3), 0.25, 0.8))[..., None]                    # damp
    ridged = np.abs(fbm(22, 1.6, ax=18.0, ay=0.4) - 0.5)
    cracks = smooth(0.03 - ridged, 0.0, 0.03)
    base *= (1 - 0.9 * cracks)[..., None]
    base = mix(base, np.array([0.05, 0.1, 0.05]), smooth(fbm(30, 1.6, ax=8.0, ay=0.8), 0.55, 0.72) * 0.85)  # algae/fungus
    base = mix(base, np.array([0.3, 0.07, 0.04]), smooth(fbm(23, 1.5), 0.78, 0.82) * 0.5)  # last specks of vermilion
    base = mix(base, np.array([0.02, 0.02, 0.02]), smooth(fbm(31, 0.6), 0.76, 0.82) * 0.8)    # rot / mould
    h = 0.5 + 0.1 * rings + 0.1 * fbm(28, 2.0) - 0.8 * cracks
    save("wood_old_albedo", base)
    save("wood_old_normal", normal_from_height(h, 9.0))


def stone_old():
    """Dark, soaked stone: algae curtains, black staining, white salts."""
    n1, n2 = fbm(40, 2.0), fbm(41, 1.2)
    base = mix(np.array([0.14, 0.14, 0.14]), np.array([0.34, 0.34, 0.32]), 0.6 * n1 + 0.4 * n2)
    pits = smooth(fbm(42, 2.8), 0.68, 0.78)
    base *= (1 - 0.5 * pits[..., None])
    base *= (0.3 + 0.9 * smooth(fbm(43, 1.8, ax=12.0, ay=0.6), 0.25, 0.8))[..., None]
    base = mix(base, np.array([0.04, 0.1, 0.05]), smooth(fbm(44, 1.7, ax=8.0, ay=0.9), 0.5, 0.64) * 0.9)
    base = mix(base, np.array([0.65, 0.65, 0.6]), smooth(fbm(45, 0.7), 0.83, 0.87) * 0.5)
    crack = smooth(0.006 - np.abs(fbm(46, 1.5) - 0.5), 0.0, 0.006)
    base *= (1 - 0.85 * crack)[..., None]
    h = 0.6 * n1 + 0.3 * n2 - 0.5 * pits - 0.9 * crack
    save("stone_old_albedo", base)
    save("stone_old_normal", normal_from_height(h, 8.0))


def build_all():
    plaster_brick()
    wood_old()
    stone_old()
    print("textures written")


if __name__ == "__main__":
    build_all()
