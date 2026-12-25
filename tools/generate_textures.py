#!/usr/bin/env python3
"""Generate seamless tileable PBR textures for Cenote Obscura."""
import math
from pathlib import Path
import numpy as np
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "textures"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def tileable_fbm(size: int, octaves: int = 6, base_freq: int = 4, persistence: float = 0.52,
                 seed: int = 42, aniso_y: float = 1.0) -> np.ndarray:
    """Periodic value/spectral fBm noise in [0, 1]. Guaranteed seamlessly tileable."""
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 1.0
    total_amp = 0.0

    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32)
    for o in range(octaves):
        fx = max(1, int(base_freq * (2 ** o)))
        fy = max(1, int(base_freq * aniso_y * (2 ** o)))
        grid = rng.random((fy, fx), dtype=np.float32)

        # Smoothstep bilinear interpolation with wrap-around
        u = (xx / size) * fx
        v = (yy / size) * fy
        x0 = np.floor(u).astype(np.int32) % fx
        y0 = np.floor(v).astype(np.int32) % fy
        x1 = (x0 + 1) % fx
        y1 = (y0 + 1) % fy
        tx = u - np.floor(u)
        ty = v - np.floor(v)
        sx = tx * tx * (3.0 - 2.0 * tx)
        sy = ty * ty * (3.0 - 2.0 * ty)

        c00 = grid[y0, x0]
        c10 = grid[y0, x1]
        c01 = grid[y1, x0]
        c11 = grid[y1, x1]
        nx0 = c00 + (c10 - c00) * sx
        nx1 = c01 + (c11 - c01) * sx
        val = nx0 + (nx1 - nx0) * sy

        acc += val * amp
        total_amp += amp
        amp *= persistence

    acc /= total_amp
    return (acc - acc.min()) / (acc.max() - acc.min() + 1e-6)


def tileable_voronoi(size: int, cells: int = 12, seed: int = 7, jitter: float = 0.85):
    """Returns (f1, f2, f2 - f1) distance fields on a torus [0, 1]."""
    rng = np.random.default_rng(seed)
    pts_x = (np.arange(cells)[None, :] + 0.5 + (rng.random((cells, cells)) - 0.5) * jitter) / cells
    pts_y = (np.arange(cells)[:, None] + 0.5 + (rng.random((cells, cells)) - 0.5) * jitter) / cells

    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size
    ci = np.floor(xx * cells).astype(np.int32) % cells
    cj = np.floor(yy * cells).astype(np.int32) % cells

    f1 = np.full((size, size), 10.0, dtype=np.float32)
    f2 = np.full((size, size), 10.0, dtype=np.float32)

    for dj in (-1, 0, 1):
        for di in (-1, 0, 1):
            ni = (ci + di) % cells
            nj = (cj + dj) % cells
            px = pts_x[nj, ni]
            py = pts_y[nj, ni]
            dx = np.abs(xx - px)
            dy = np.abs(yy - py)
            dx = np.minimum(dx, 1.0 - dx)
            dy = np.minimum(dy, 1.0 - dy)
            d = np.sqrt(dx * dx + dy * dy) * cells
            closer1 = d < f1
            f2 = np.where(closer1, f1, np.minimum(f2, d))
            f1 = np.where(closer1, d, f1)

    return f1, f2, f2 - f1


def height_to_normal(height: np.ndarray, strength: float = 4.0) -> np.ndarray:
    """Periodic Sobel-like heightmap -> tangent-space RGB normal map [0,255]."""
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5
    # Add diagonal weighting for smoother normals
    dx += (np.roll(np.roll(height, -1, axis=1), -1, axis=0) - np.roll(np.roll(height, 1, axis=1), -1, axis=0)) * 0.25
    dx += (np.roll(np.roll(height, -1, axis=1), 1, axis=0) - np.roll(np.roll(height, 1, axis=1), 1, axis=0)) * 0.25
    dy += (np.roll(np.roll(height, -1, axis=0), -1, axis=1) - np.roll(np.roll(height, 1, axis=0), -1, axis=1)) * 0.25
    dy += (np.roll(np.roll(height, -1, axis=0), 1, axis=1) - np.roll(np.roll(height, 1, axis=0), 1, axis=1)) * 0.25

    nx = -dx * strength
    ny = -dy * strength
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([nx * inv_len * 0.5 + 0.5, ny * inv_len * 0.5 + 0.5, nz * inv_len * 0.5 + 0.5], axis=-1)
    return np.clip(rgb * 255.0, 0, 255).astype(np.uint8)


def save_rgb(name: str, arr: np.ndarray):
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB").save(OUT_DIR / name)


def save_gray(name: str, arr: np.ndarray):
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="L").save(OUT_DIR / name)


def domain_warp(arr: np.ndarray, wx: np.ndarray, wy: np.ndarray, strength: float = 18.0) -> np.ndarray:
    """Periodic bilinear domain warp of a 2D image array."""
    h, w = arr.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (xx + wx * strength) % w
    v = (yy + wy * strength) % h
    x0 = np.floor(u).astype(np.int32) % w
    y0 = np.floor(v).astype(np.int32) % h
    x1 = (x0 + 1) % w
    y1 = (y0 + 1) % h
    tx = u - np.floor(u)
    ty = v - np.floor(v)
    c00 = arr[y0, x0]
    c10 = arr[y0, x1]
    c01 = arr[y1, x0]
    c11 = arr[y1, x1]
    nx0 = c00 + (c10 - c00) * tx
    nx1 = c01 + (c11 - c01) * tx
    return nx0 + (nx1 - nx0) * ty


def generate_limestone(size: int = 512):
    print("Generating natural karst limestone PBR set...")
    # Multi-scale periodic fBm for natural organic sedimentary rock
    warp_x = tileable_fbm(size, octaves=4, base_freq=3, persistence=0.55, seed=103) - 0.5
    warp_y = tileable_fbm(size, octaves=4, base_freq=3, persistence=0.55, seed=211) - 0.5
    warp_fx = tileable_fbm(size, octaves=3, base_freq=10, persistence=0.5, seed=317) - 0.5
    warp_fy = tileable_fbm(size, octaves=3, base_freq=10, persistence=0.5, seed=419) - 0.5

    macro_raw = tileable_fbm(size, octaves=6, base_freq=3, persistence=0.56, seed=11)
    strata_raw = tileable_fbm(size, octaves=5, base_freq=4, persistence=0.54, seed=23, aniso_y=3.0)
    fine = tileable_fbm(size, octaves=6, base_freq=12, persistence=0.58, seed=37)
    grit = tileable_fbm(size, octaves=4, base_freq=48, persistence=0.65, seed=67)
    pores = tileable_fbm(size, octaves=4, base_freq=24, persistence=0.62, seed=51)
    crack_mask = tileable_fbm(size, octaves=4, base_freq=4, persistence=0.55, seed=83)

    macro = domain_warp(macro_raw, warp_x, warp_y, strength=42.0)
    strata = domain_warp(strata_raw, warp_x * 0.6, warp_y * 1.4, strength=28.0)

    # Strongly warped Voronoi so fractures look like jagged natural rock fissures, NOT polygons!
    _, _, edge1_raw = tileable_voronoi(size, cells=5, seed=101, jitter=0.95)
    _, _, edge2_raw = tileable_voronoi(size, cells=11, seed=202, jitter=0.95)
    edge1 = domain_warp(domain_warp(edge1_raw, warp_x, warp_y, strength=56.0), warp_fx, warp_fy, strength=14.0)
    edge2 = domain_warp(domain_warp(edge2_raw, warp_x, warp_y, strength=34.0), warp_fx, warp_fy, strength=10.0)

    # Break cracks organically so only portions show deep fissures
    fissure_gate = np.clip((crack_mask - 0.36) * 2.4, 0.0, 1.0)
    crack1 = (np.clip(1.0 - edge1 / 0.12, 0.0, 1.0) ** 2.6) * (0.28 + 0.72 * fissure_gate)
    crack2 = (np.clip(1.0 - edge2 / 0.10, 0.0, 1.0) ** 2.4) * (0.2 + 0.8 * fissure_gate)

    # Ridged rock strata (sharp sedimentary ledges)
    ridged = 1.0 - np.abs(domain_warp(fine, warp_x, warp_y, strength=18.0) * 2.0 - 1.0)
    ridged = ridged ** 1.8

    # Warped horizontal sedimentary bands
    yy = np.linspace(0, 2 * math.pi, size, endpoint=False)[:, None]
    bwarp = (macro - 0.5) * 3.1 + (strata - 0.5) * 1.4 + warp_y * 2.2
    bands = 0.5 + 0.5 * np.sin(yy * 4.0 + bwarp * 2.2)
    bands2 = 0.5 + 0.5 * np.sin(yy * 11.0 + bwarp * 3.4 + 1.1)
    sediment = bands * 0.62 + bands2 * 0.38

    # Pitted karst erosion pockets
    pit = np.clip((0.38 - domain_warp(pores, warp_fx, warp_fy, strength=8.0)) / 0.38, 0.0, 1.0) ** 1.8

    # Rich rocky heightfield
    height = (
        macro * 0.34
        + sediment * 0.20
        + strata * 0.18
        + ridged * 0.16
        + fine * 0.10
        + grit * 0.08
        - crack1 * 0.26
        - crack2 * 0.12
        - pit * 0.14
    )
    height = (height - height.min()) / (height.max() - height.min() + 1e-6)

    # Authentic layered karst limestone palette
    base_col = np.array([0.40, 0.38, 0.34], dtype=np.float32)
    cool_col = np.array([0.22, 0.25, 0.27], dtype=np.float32)
    warm_col = np.array([0.51, 0.43, 0.32], dtype=np.float32)
    calcite_col = np.array([0.72, 0.70, 0.64], dtype=np.float32)
    iron_col = np.array([0.43, 0.31, 0.21], dtype=np.float32)
    crevice_col = np.array([0.10, 0.10, 0.11], dtype=np.float32)

    albedo = cool_col[None, None, :] * (1.0 - macro[..., None]) + base_col[None, None, :] * macro[..., None]
    warm_mask = np.clip((sediment - 0.36) * 1.45, 0.0, 1.0) * (0.35 + 0.65 * strata)
    albedo = albedo * (1.0 - warm_mask[..., None] * 0.58) + warm_col[None, None, :] * (warm_mask[..., None] * 0.58)

    # Subtle iron-oxide mineral staining patches
    iron_mask = np.clip((crack_mask - 0.58) * 2.5, 0.0, 1.0) * strata * 0.55
    albedo = albedo * (1.0 - iron_mask[..., None]) + iron_col[None, None, :] * iron_mask[..., None]

    # Organic broken calcite veins (heavily warped!)
    _, _, vein_raw = tileable_voronoi(size, cells=4, seed=303, jitter=0.95)
    vein_e = domain_warp(domain_warp(vein_raw, warp_x, warp_y, strength=62.0), warp_fx, warp_fy, strength=16.0)
    vein_gate = np.clip((macro - 0.42) * 2.5, 0.0, 1.0)
    vein = (np.clip(1.0 - vein_e / 0.055, 0.0, 1.0) ** 3.0) * vein_gate
    albedo = albedo * (1.0 - vein[..., None] * 0.55) + calcite_col[None, None, :] * (vein[..., None] * 0.55)

    # Fine mineral grit & ridged highlight variation
    albedo *= (0.78 + fine[..., None] * 0.24 + grit[..., None] * 0.16 + ridged[..., None] * 0.10)

    # Darken crevices & karst pits softly
    dark = np.clip(crack1 * 0.68 + crack2 * 0.34 + pit * 0.42, 0.0, 0.85)
    albedo = albedo * (1.0 - dark[..., None]) + crevice_col[None, None, :] * dark[..., None]

    ao = np.clip(1.0 - crack1 * 0.62 - crack2 * 0.30 - pit * 0.36 - (1.0 - height) * 0.22, 0.18, 1.0)
    rough = np.clip(0.66 + fine * 0.18 + grit * 0.10 + crack1 * 0.16 + pit * 0.12 - vein * 0.26 - ridged * 0.10, 0.30, 0.96)
    normal_rgb = height_to_normal(height, strength=8.2)

    save_rgb("limestone_albedo.png", albedo * 255.0)
    save_rgb("limestone_normal.png", normal_rgb)
    save_gray("limestone_rough.png", rough * 255.0)
    save_gray("limestone_ao.png", ao * 255.0)


def generate_water_normal(size: int = 512):
    print("Generating water normal map...")
    n1 = tileable_fbm(size, octaves=4, base_freq=4, persistence=0.5, seed=71)
    n2 = tileable_fbm(size, octaves=5, base_freq=8, persistence=0.48, seed=89)
    # Add gentle directional swell harmonics
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size * 2.0 * math.pi
    swell = (
        0.35 * np.sin(xx * 3.0 + yy * 2.0 + n1 * 1.4)
        + 0.25 * np.sin(xx * -2.0 + yy * 5.0 + n2 * 1.1)
        + 0.18 * np.sin(xx * 7.0 - yy * 4.0)
    )
    h = n1 * 0.42 + n2 * 0.35 + (swell * 0.5 + 0.5) * 0.23
    save_rgb("water_normal.png", height_to_normal(h, strength=4.2))


def generate_caustics(size: int = 512):
    print("Generating caustics texture...")
    f1a, f2a, edge_a = tileable_voronoi(size, cells=7, seed=401, jitter=0.92)
    f1b, f2b, edge_b = tileable_voronoi(size, cells=11, seed=509, jitter=0.88)
    warp = tileable_fbm(size, octaves=3, base_freq=4, persistence=0.5, seed=613)

    # Sharp bright cellular web lines (authentic refractive caustic filaments)
    c1 = np.exp(-edge_a * 11.5)
    c2 = np.exp(-edge_b * 13.0) * 0.72
    caustic = np.clip((c1 + c2) * (0.75 + 0.35 * warp), 0.0, 1.0) ** 1.35
    # Boost core brightness
    caustic = np.clip(caustic * 1.35, 0.0, 1.0)
    save_gray("caustics.png", caustic * 255.0)


def generate_crystal_normal(size: int = 256):
    print("Generating crystal normal map...")
    yy = np.linspace(0, 2 * math.pi, size, endpoint=False)[:, None]
    striations = tileable_fbm(size, octaves=4, base_freq=8, persistence=0.5, seed=701, aniso_y=3.0)
    fine = tileable_fbm(size, octaves=4, base_freq=16, persistence=0.45, seed=733)
    h = (0.5 + 0.5 * np.sin(yy * 24.0 + striations * 0.6)) * 0.45 + striations * 0.35 + fine * 0.2
    save_rgb("crystal_normal.png", height_to_normal(h, strength=3.4))


if __name__ == "__main__":
    generate_limestone(512)
    generate_water_normal(512)
    generate_caustics(512)
    generate_crystal_normal(256)
    print(f"Done! Textures written to {OUT_DIR}")
