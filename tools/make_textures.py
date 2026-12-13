"""Makes the game's two generated textures (both tile seamlessly):

  assets/textures/marble.png  polished white marble slabs with grey veins
                              (the walls chalk can't stick to)
  assets/textures/ice.png     frozen water: pale blue with white cracks

Run from the project folder:  python3 tools/make_textures.py
Needs numpy and Pillow.
"""
import os

import numpy as np
from PIL import Image


def periodic_noise(n, rng, octaves=5, base=2):
    """Smooth noise that tiles: a sum of sine waves with whole-number periods."""
    y, x = np.mgrid[0:n, 0:n] / n
    out = np.zeros((n, n))
    amp = 1.0
    for o in range(octaves):
        f = base * 2 ** o
        for _ in range(6):
            fx, fy = rng.integers(-f, f + 1, size=2)
            if fx == 0 and fy == 0:
                fx = f
            out += amp * np.sin(2 * np.pi * (fx * x + fy * y) + rng.uniform(0, 2 * np.pi))
        amp *= 0.5
    out -= out.min()
    return out / out.max()


def marble(n=512, seed=7):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n] / n
    warp = periodic_noise(n, rng, octaves=4, base=1)
    fine = periodic_noise(n, rng, octaves=5, base=3)
    cloud = periodic_noise(n, rng, octaves=4, base=1)
    # Veins: soft lines where a warped wave crosses zero, with a grey halo.
    # Whole-number periods keep it tiling.
    v1 = np.abs(np.sin(np.pi * (1 * x + 1 * y) + 3.2 * warp + 0.8 * fine))
    v2 = np.abs(np.sin(2 * np.pi * (2 * x - 1 * y) + 4.0 * warp + 1.5 * fine + 1.3))
    vein = np.exp(-(v1 / 0.05) ** 2) * 0.85 + np.exp(-(v1 / 0.22) ** 2) * 0.22 \
        + np.exp(-(v2 / 0.03) ** 2) * 0.35
    vein = np.clip(vein, 0, 1)
    base = np.array([243, 242, 238], float)
    shade = np.array([226, 228, 232], float)
    veins = np.array([112, 118, 134], float)
    img = base[None, None] * (1 - cloud[..., None] * 0.6) + shade[None, None] * (cloud[..., None] * 0.6)
    img = img * (1 - vein[..., None]) + veins[None, None] * vein[..., None]
    # A fine seam at the edge of every slab (one tile = one 2 m block).
    seam = np.zeros((n, n))
    seam[:2, :] = 1
    seam[:, :2] = 1
    img = img * (1 - seam[..., None] * 0.35)
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


def ice(n=256, seed=11, cells=16):
    rng = np.random.default_rng(seed)
    pts = rng.uniform(0, n, size=(cells, 2))
    y, x = np.mgrid[0:n, 0:n].astype(float)
    d = []
    for px, py in pts:
        dx = np.abs(x - px)
        dy = np.abs(y - py)
        dx = np.minimum(dx, n - dx)     # wrap around: the cracks tile
        dy = np.minimum(dy, n - dy)
        d.append(np.sqrt(dx * dx + dy * dy))
    d = np.sort(np.stack(d), axis=0)
    edge = d[1] - d[0]
    crack = np.clip(1.0 - edge / 2.2, 0, 1)
    frost = periodic_noise(n, rng, octaves=5, base=2)
    base = np.array([168, 214, 238], float)
    light = np.array([214, 238, 250], float)
    white = np.array([248, 252, 255], float)
    img = base[None, None] * (1 - frost[..., None]) + light[None, None] * frost[..., None]
    img = img * (1 - crack[..., None]) + white[None, None] * crack[..., None]
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


if __name__ == "__main__":
    os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    os.makedirs("assets/textures", exist_ok=True)
    marble().save("assets/textures/marble.png", optimize=True)
    ice().save("assets/textures/ice.png", optimize=True)
    print("wrote assets/textures/marble.png and ice.png")
