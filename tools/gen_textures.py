#!/usr/bin/env python3
"""Generates the PBR texture set for Low-Poly Warfare: tiling albedo +
normal maps (derived via Sobel from a height field) at 1024/2048 px.
Run from the repo root:  python3 tools/gen_textures.py
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures")


def fbm(size, octaves=6, base=4, seed=0, gain=0.5, lac=2):
    rng = np.random.default_rng(seed)
    total = np.zeros((size, size), dtype=np.float32)
    amp, freq, norm = 1.0, base, 0.0
    for o in range(octaves):
        n = int(freq)
        grid = rng.random((n, n)).astype(np.float32)
        img = Image.fromarray((grid * 255).astype(np.uint8)).resize(
            (size, size), Image.BICUBIC)
        total += amp * (np.asarray(img, dtype=np.float32) / 255.0)
        norm += amp
        amp *= gain
        freq *= lac
    return total / norm


def value_noise(size, cell, seed):
    rng = np.random.default_rng(seed)
    n = max(2, int(size / cell))
    grid = rng.random((n, n)).astype(np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8)).resize(
        (size, size), Image.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def worley(size, cells, seed):
    """Cellular / cracks pattern for stone, rubble and concrete."""
    rng = np.random.default_rng(seed)
    pts = rng.random((cells, 2)).astype(np.float32) * size
    xs = np.arange(size, dtype=np.float32)
    xx, yy = np.meshgrid(xs, xs)
    d1 = np.full((size, size), 1e9, dtype=np.float32)
    d2 = np.full((size, size), 1e9, dtype=np.float32)
    for cx, cy in pts:
        dx = np.minimum(np.abs(xx - cx), size - np.abs(xx - cx)) ** 2
        dy = np.minimum(np.abs(yy - cy), size - np.abs(yy - cy)) ** 2
        d = dx + dy
        mask = d < d1
        d2 = np.where(mask, d1, np.minimum(d2, d))
        d1 = np.where(mask, d, d1)
    d1, d2 = np.sqrt(d1), np.sqrt(d2)
    return d1 / max(d1.max(), 1e-5), (d2 - d1) / size


def height_to_normal(h, strength=2.2):
    gx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    gy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    nz = np.ones_like(h)
    inv = 1.0 / np.sqrt(gx * gx + gy * gy + nz * nz)
    n = np.stack((-gx * inv, -gy * inv, nz * inv), axis=-1)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def save(name, albedo, height=None, rough=None):
    os.makedirs(OUT, exist_ok=True)
    img = Image.fromarray(np.clip(albedo * 255, 0, 255).astype(np.uint8))
    img.save(os.path.join(OUT, name + "_albedo.png"), optimize=False)
    if height is not None:
        Image.fromarray(height_to_normal(height)).save(
            os.path.join(OUT, name + "_normal.png"), optimize=False)
    if rough is not None:
        if np.isscalar(rough):
            rough = np.full(albedo.shape[:2], float(rough), dtype=np.float32)
        Image.fromarray((np.clip(rough, 0, 1) * 255).astype(np.uint8)).save(
            os.path.join(OUT, name + "_rough.png"), optimize=False)
    print("wrote", name)


def sand(size=2048):
    d = fbm(size, 7, 6, 11) * 0.5 + value_noise(size, 3, 12) * 0.5
    ripple = np.sin((xx := np.linspace(0, 60 * np.pi, size)) * 0.06 +
                    fbm(size, 4, 2, 13) * 8.0) * 0.5 + 0.5
    ripple2 = np.sin((np.linspace(0, 90 * np.pi, size))[None, :] +
                     fbm(size, 4, 2, 14) * 10.0) * 0.5 + 0.5
    h = d * 0.55 + ripple * 0.25 + ripple2 * 0.2
    base = np.array([0.78, 0.66, 0.45])
    dark = np.array([0.55, 0.44, 0.28])
    albedo = dark[None, None, :] + (base - dark)[None, None, :] * h[..., None]
    grain = value_noise(size, 2, 15) - 0.5
    albedo += grain[..., None] * 0.06
    save("sand", albedo, h * 0.8 + 0.1, 0.85 + grain * 0.1)


def concrete(size=2048):
    w, edge = worley(size, 26, 21)
    d = fbm(size, 6, 8, 22)
    h = d * 0.5 + (1 - edge * 4.0).clip(0, 1) * 0.4
    base = np.array([0.58, 0.57, 0.55])
    stain = fbm(size, 5, 3, 23)
    albedo = base[None, None, :] * (0.75 + 0.4 * h[..., None])
    albedo *= (1.0 - stain[..., None] * 0.25)
    albedo[..., 2] *= 1.02
    albedo += (w > 0.985)[..., None] * 0.05
    save("concrete", albedo, h, 0.92 - h * 0.1)


def asphalt(size=1024):
    d = fbm(size, 7, 10, 31)
    w, edge = worley(size, 40, 32)
    h = d * 0.6 + (1 - edge * 3.0).clip(0, 1) * 0.3
    base = np.array([0.22, 0.22, 0.23])
    albedo = base[None, None, :] * (0.7 + 0.55 * d[..., None])
    speck = (value_noise(size, 2, 33) > 0.93)[..., None] * 0.35
    albedo += speck
    save("asphalt", albedo, h, 0.95)


def rust_metal(size=1024):
    w, edge = worley(size, 30, 41)
    d = fbm(size, 6, 6, 42)
    rust_mask = ((d > 0.52) | (w < 0.09)).astype(np.float32)
    rust_mask = np.clip(rust_mask + fbm(size, 5, 4, 43) * 0.4 - 0.25, 0, 1)
    metal = np.array([0.45, 0.46, 0.47])
    rust = np.array([0.48, 0.22, 0.08])
    albedo = metal[None, None, :] * (1 - rust_mask[..., None]) + \
        rust[None, None, :] * (0.6 + 0.5 * d[..., None]) * rust_mask[..., None]
    h = d * 0.4 + rust_mask * 0.5 + (1 - edge * 3.0).clip(0, 1) * 0.3
    rough = 0.35 + rust_mask * 0.55 + d * 0.1
    save("rust_metal", albedo, h, rough)


def painted_metal(size=1024, tint=(0.55, 0.28, 0.14)):
    d = fbm(size, 5, 6, 51)
    w, edge = worley(size, 24, 52)
    scratch = (np.abs(fbm(size, 3, 2, 53) - 0.5) < 0.015).astype(np.float32)
    paint = 1.0 - np.clip(edge * 5.0, 0, 1) * 0.7 - scratch * 0.5
    paint = paint.clip(0, 1)
    base = np.array(tint)
    under = np.array([0.4, 0.38, 0.36])
    albedo = (base[None, None, :] * paint[..., None] +
              under[None, None, :] * (1 - paint[..., None]))
    albedo *= 0.85 + 0.25 * d[..., None]
    h = d * 0.3 + (1 - paint) * 0.4
    save("painted_metal", albedo, h, 0.55 + (1 - paint) * 0.35)


def wood(size=1024):
    d = fbm(size, 5, 4, 61)
    rings = np.sin(d * 22.0 +
                   np.linspace(0, 34 * np.pi, size)[None, :]) * 0.5 + 0.5
    grain = value_noise(size, 2, 62) * 0.35
    h = rings * 0.6 + grain + d * 0.2
    light = np.array([0.52, 0.38, 0.24])
    dark = np.array([0.30, 0.20, 0.11])
    albedo = dark[None, None, :] + (light - dark)[None, None, :] * h[..., None]
    albedo += (value_noise(size, 2, 63) - 0.5)[..., None] * 0.05
    save("wood", albedo, h, 0.8 - rings * 0.15)


def camo(size=1024):
    d1 = fbm(size, 6, 5, 71)
    d2 = fbm(size, 6, 5, 72)
    d3 = fbm(size, 6, 5, 73)
    cols = np.array([
        [0.30, 0.32, 0.22],
        [0.42, 0.38, 0.26],
        [0.20, 0.22, 0.16],
        [0.50, 0.46, 0.34],
    ])
    idx = ((d1 > 0.52).astype(int) + (d2 > 0.55).astype(int) * 2 +
           (d3 > 0.60).astype(int)) % 4
    albedo = cols[idx]
    albedo *= 0.9 + 0.2 * fbm(size, 4, 8, 74)[..., None]
    h = fbm(size, 5, 6, 75) * 0.25
    save("camo", albedo, h, 0.9)


def brick(size=1024):
    rows, cols = 16, 8
    h = np.zeros((size, size), dtype=np.float32)
    albedo = np.zeros((size, size, 3), dtype=np.float32)
    base = np.array([0.48, 0.26, 0.18])
    mortar = np.array([0.62, 0.60, 0.56])
    bh, bw = size // rows, size // cols
    rng = np.random.default_rng(81)
    for r in range(rows):
        off = (r % 2) * bw // 2
        for c in range(cols + 1):
            y0, y1 = r * bh, (r + 1) * bh
            x0 = (c * bw + off) % size
            tint = base * (0.8 + 0.4 * rng.random())
            for x in range(x0 - 6, x0 + bw - 6):
                xm = x % size
                h[y0:y1, xm] = 1.0
                albedo[y0:y1, xm] = tint
    albedo = np.where(h[..., None] > 0, albedo, mortar[None, None, :])
    d = fbm(size, 5, 8, 82)
    albedo *= 0.85 + 0.3 * d[..., None]
    h = h * 0.7 + d * 0.3
    save("brick", albedo, h, 0.85)


def rock(size=2048):
    w, edge = worley(size, 34, 91)
    d = fbm(size, 7, 8, 92)
    h = d * 0.5 + (1 - edge * 3.5).clip(0, 1) * 0.5
    base = np.array([0.44, 0.42, 0.39])
    albedo = base[None, None, :] * (0.7 + 0.5 * h[..., None])
    albedo[..., 0] *= 1.04
    albedo += (value_noise(size, 2, 93) - 0.5)[..., None] * 0.08
    save("rock", albedo, h, 0.9)


def grass(size=1024):
    d = fbm(size, 6, 8, 101)
    blades = (value_noise(size, 2, 102) > 0.62).astype(np.float32)
    base = np.array([0.28, 0.34, 0.16])
    dry = np.array([0.46, 0.42, 0.20])
    mix = d
    albedo = base[None, None, :] * (1 - mix[..., None]) + \
        dry[None, None, :] * mix[..., None]
    albedo += blades[..., None] * 0.12
    albedo *= 0.85 + 0.3 * fbm(size, 4, 5, 103)[..., None]
    h = d * 0.3 + blades * 0.4
    save("grass", albedo, h, 0.95)


if __name__ == "__main__":
    sand()
    concrete()
    asphalt()
    rust_metal()
    painted_metal(1024, (0.55, 0.28, 0.14))   # rust-orange container
    painted_metal(1024, (0.16, 0.32, 0.42))   # blue container
    painted_metal(1024, (0.30, 0.34, 0.30))   # green container
    wood()
    camo()
    brick()
    rock()
    grass()
    print("done ->", os.path.abspath(OUT))
