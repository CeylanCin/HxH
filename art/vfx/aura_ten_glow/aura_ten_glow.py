"""
Ten aura frames (owner, 2026-11-29: "you can try pictures for ten as well but make it look really similar to
the anime"; reference: the owner's screenshot of 2026-11-12, a thin soft white glow hugging the silhouette
with small wisps). In the anime, Ten is a calm, see-through layer of aura wrapping the body, its edge
gently waving, with soft wisps rising off it like steam (not flames: that is Ren).

One frame is a round patch of glow: an even see-through core, a soft edge that waves, and a few wisps that
swell, rise and fade at the top. The game puts several of these pictures behind every body part, each sized
so its core just passes the part's edge: the body hides the middle and their union reads as one glow
around the whole silhouette, in any pose (AuraFx, Config.Ui.Aura.Pictures.Ten). Frames loop seamlessly.

Run (headless Blender; our own drawing):
  blender -b --factory-startup --python art/vfx/aura_ten_glow/aura_ten_glow.py -- [out dir]
Writes aura_ten_glow_4x4.png (16 cells of 256 px, white: the game tints it) and aura_ten_glow_preview.png.

Units: the picture's radius is 1 (cell edge). CORE is where the soft edge starts: the game sizes a picture
so that CORE x radius = the part's half width + the margin.
"""

import math
import os
import random
import sys

import numpy as np

import bpy

NAME = "aura_ten_glow"
FRAMES, GRID, CELL = 16, 4, 256
SUPER = 2
SEED = 3

CORE = 0.62  # the soft edge starts here
EDGE = 0.8  # ...and the glow is gone here (before the waves and wisps)
CORE_ALPHA = 0.8  # the even glow inside
# Edge waves: (angular frequency, amplitude as a share of the radius, turns per loop). Integer frequencies and
# turns, so the edge is closed and the loop seamless.
WAVES = [(3, 0.025, 1), (5, 0.02, -1), (8, 0.012, 2), (13, 0.007, -2)]
# Wisps: soft tongues rising off the top half. Each one swells and fades once per loop, at its own time.
WISPS = 6
WISP_ANGLES = (35, 145)  # degrees, 90 = up
WISP_LENGTH = (0.18, 0.3)  # beyond EDGE, share of the radius
WISP_WIDTH = (9, 16)  # degrees (Gaussian sigma)
WISP_DRIFT = 10  # degrees a wisp sways over its life
BLUR = 2  # px: softness of everything


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def box_blur(img, radius):
    if radius <= 0:
        return img
    out = img
    for axis in (0, 1):
        pad = np.pad(out, [(radius + 1, radius) if a == axis else (0, 0) for a in (0, 1)], mode="edge")
        c = np.cumsum(pad, axis=axis)
        n = 2 * radius + 1
        out = (c[n:] - c[:-n]) / n if axis == 0 else (c[:, n:] - c[:, :-n]) / n
    return out


def frame_alpha(wisps, frame):
    size = CELL * SUPER
    t = frame / FRAMES
    ys, xs = np.mgrid[0:size, 0:size]
    x = (xs + 0.5) / size * 2 - 1
    y = 1 - (ys + 0.5) / size * 2
    rho = np.hypot(x, y)
    phi = np.arctan2(y, x)  # radians, 0 = right, pi/2 = up
    edge = np.full_like(rho, EDGE)
    for freq, amp, turns in WAVES:
        edge += amp * np.sin(freq * phi + 2 * math.pi * turns * t + freq)
    for wisp in wisps:
        life = (t + wisp["offset"]) % 1  # 0..1 over the loop
        swell = math.sin(math.pi * life) ** 2
        centre = math.radians(wisp["angle"] + WISP_DRIFT * (life - 0.5))
        d = np.angle(np.exp(1j * (phi - centre)))
        edge += wisp["length"] * swell * np.exp(-0.5 * (d / math.radians(wisp["width"])) ** 2)
    edge = np.minimum(edge, 0.98)
    core = np.minimum(CORE, edge - 0.05)
    alpha = CORE_ALPHA * (1 - smoothstep(core, edge, rho))
    alpha = alpha.reshape(CELL, SUPER, CELL, SUPER).mean(axis=(1, 3))
    return box_blur(box_blur(alpha, BLUR), BLUR)


def save_png(path, rgba):
    h, w, _ = rgba.shape
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=True)
    img.pixels.foreach_set(np.ascontiguousarray(rgba[::-1]).ravel().astype(np.float32))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def preview(cells, path):
    """Frames 1, 5, 9, 13: a row of overlapping patches behind a dark figure, as the game draws them."""
    w, h = 4 * 300, 420
    out = np.zeros((h, w, 3)) + np.array([0.22, 0.3, 0.31])
    # A figure: head disc, torso box, arms, legs (pixels, origin top left) and the patches behind them.
    parts = [((150, 70), 34, 34), ((150, 165), 62, 70), ((72, 160), 22, 62), ((228, 160), 22, 62),
             ((122, 300), 25, 70), ((178, 300), 25, 70)]
    margin = 10
    for k, frame in enumerate((0, 4, 8, 12)):
        acc = np.zeros((h, 300))
        for (cx, cy), hw, hh in parts:
            radius = (hw + margin) / CORE
            n = max(1, math.ceil((2 * hh - 2 * hw) / (0.7 * hw)) + 1) if hh > hw else 1
            for i in range(n):
                py = cy if n == 1 else cy - (hh - hw) + 2 * (hh - hw) * i / (n - 1)
                a = cells[(frame + i) % FRAMES]
                side = int(2 * radius)
                idx = (np.arange(side) * CELL / side).astype(int)
                patch = a[np.ix_(idx, idx)]
                x0, y0 = int(cx - radius), int(py - radius)
                xs = slice(max(x0, 0), min(x0 + side, 300))
                ys = slice(max(y0, 0), min(y0 + side, h))
                sub = patch[ys.start - y0:ys.stop - y0, xs.start - x0:xs.stop - x0]
                acc[ys, xs] = 1 - (1 - acc[ys, xs]) * (1 - sub)
        col = out[:, k * 300:(k + 1) * 300]
        col[:] = col * (1 - acc[..., None]) + acc[..., None]
        yy, xx = np.mgrid[0:h, 0:300]
        for (cx, cy), hw, hh in parts:
            if hw == hh:
                body = np.hypot(xx - cx, yy - cy) < hw
            else:
                body = (np.abs(xx - cx) < hw) & (np.abs(yy - cy) < hh)
            col[body] = [0.12, 0.12, 0.14]
    save_png(path, np.dstack([out, np.ones((h, w))]))


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = argv[0] if argv else os.path.dirname(os.path.abspath(__file__))
    os.makedirs(out, exist_ok=True)
    rng = random.Random(SEED)
    lo, hi = WISP_ANGLES
    wisps = [{"angle": lo + (hi - lo) * (i + rng.uniform(-0.3, 0.3)) / (WISPS - 1), "offset": i / WISPS + rng.uniform(-0.05, 0.05),
              "length": rng.uniform(*WISP_LENGTH), "width": rng.uniform(*WISP_WIDTH)} for i in range(WISPS)]
    cells = [frame_alpha(wisps, f) for f in range(FRAMES)]
    sheet = np.zeros((CELL * GRID, CELL * GRID))
    for f, a in enumerate(cells):
        r, c = divmod(f, GRID)
        sheet[r * CELL:(r + 1) * CELL, c * CELL:(c + 1) * CELL] = a
    ones = np.ones_like(sheet)
    save_png(os.path.join(out, NAME + "_4x4.png"), np.dstack([ones, ones, ones, sheet]))
    preview(cells, os.path.join(out, NAME + "_preview.png"))
    print("wrote", NAME, "to", out)


main()
