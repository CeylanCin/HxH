"""
Soft glow version of the round-10 flame (look V4, owner 2026-10-31: the outer flame layers drew extra crisp
outlines; "keep the inner layer only unless you are able to blend the layers properly").

Reads aura_ren_flame_4x4.png (made by aura_ren_flame.py) and, for each of its 16 cells, fills the flame's
silhouette (the inside of its bright outline), then turns it into a soft glow with no outline: a blurred fill,
strongest just inside the silhouette's edge and fading out past it. The flipbook frames stay in step with the
crisp flame, so a wave drawn with this texture follows the same flicker.

Output (next to this file): aura_ren_flame_soft_4x4.png, same layout (4x4 cells of 256 px), white, alpha only.

Run headless:
  blender -b --factory-startup --python art/vfx/aura_ren_flame/aura_ren_flame_soft.py
"""

import os

import bpy
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"C:\Users\Ceyla\Documents\HxH\art\vfx\aura_ren_flame"
SOURCE = os.path.join(HERE, "aura_ren_flame_4x4.png")
OUT = os.path.join(HERE, "aura_ren_flame_soft_4x4.png")
GRID, CELL = 4, 256
EDGE_THRESHOLD = 0.3  # source alpha above this is the flame's outline
WALL_CLOSE_PX = 3  # the outline is widened by this before the fill (it has a few 1-4 px gaps)
FILL = (9.0, 0.55)  # blur sigma (px) and strength of the filled silhouette
RIM = (8.0, 0.12)  # a faint, wide glow at the edge (0.35 at 5 px still drew a line): blur sigma (px), strength
INSIDE = 0.35  # how much of the glow stays deep inside (the body is in front there)


def blur(field, sigma):
    radius = int(sigma * 3) + 1
    x = np.arange(-radius, radius + 1)
    kernel = np.exp(-(x / sigma) ** 2 / 2)
    kernel /= kernel.sum()
    padded = np.pad(field, radius, mode="constant")
    rows = np.apply_along_axis(lambda r: np.convolve(r, kernel, mode="valid"), 1, padded)
    return np.apply_along_axis(lambda c: np.convolve(c, kernel, mode="valid"), 0, rows)


def silhouette(alpha):
    """Everything not reachable from the cell border without crossing the outline (iterative flood fill)."""
    wall = alpha > EDGE_THRESHOLD
    for _ in range(WALL_CLOSE_PX):  # close the outline's small gaps so the fill cannot leak inside
        grown = wall.copy()
        grown[1:] |= wall[:-1]
        grown[:-1] |= wall[1:]
        grown[:, 1:] |= wall[:, :-1]
        grown[:, :-1] |= wall[:, 1:]
        wall = grown
    outside = np.zeros_like(wall)
    outside[0, :] = outside[-1, :] = outside[:, 0] = outside[:, -1] = True
    outside &= ~wall
    while True:
        grown = outside.copy()
        grown[1:] |= outside[:-1]
        grown[:-1] |= outside[1:]
        grown[:, 1:] |= outside[:, :-1]
        grown[:, :-1] |= outside[:, 1:]
        grown &= ~wall
        if (grown == outside).all():
            return (~outside).astype(np.float32)
        outside = grown


def soft(alpha):
    mask = silhouette(alpha)
    fill = blur(mask, FILL[0])
    depth = blur(mask, FILL[0] * 2.5)  # ~1 deep inside, lower near the edge
    glow = fill * FILL[1] * (INSIDE + (1 - INSIDE) * np.clip((1 - depth) * 2.5, 0, 1))
    rim = blur(np.clip(alpha * 1.5, 0, 1), RIM[0]) * RIM[1]
    out = np.clip(glow + rim, 0, 1)
    out[:3] = out[-3:] = 0
    out[:, :3] = out[:, -3:] = 0
    return out


def main():
    image = bpy.data.images.load(SOURCE)
    w, h = image.size
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]  # top row first
    bpy.data.images.remove(image)
    sheet = np.ones((h, w, 4), dtype=np.float32)
    sheet[..., 3] = 0
    for row in range(GRID):
        for col in range(GRID):
            cell = pixels[row * CELL:(row + 1) * CELL, col * CELL:(col + 1) * CELL, 3]
            sheet[row * CELL:(row + 1) * CELL, col * CELL:(col + 1) * CELL, 3] = soft(cell)
    out = bpy.data.images.new(os.path.basename(OUT), w, h, alpha=True)
    out.pixels[:] = sheet[::-1].ravel()
    out.filepath_raw = OUT
    out.file_format = "PNG"
    out.save()
    bpy.data.images.remove(out)
    print("saved", OUT)


main()
