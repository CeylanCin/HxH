"""
Ren aura frames (owner reference 2026-11-12, owner brief 2026-11-29: "multiple pictures that change every
second or half second, like a gif"). Draws FRAMES pictures of a white spike burst: thin sharp spikes fanning
out of the character's waist, tallest up-left and up-right, flatter to the sides, a few low ones along the
ground, a dense core behind the body. Each spike's length, lean and width move on a seamless loop, so the
frames played in order read as a living aura.

The game shows one frame at a time on a camera-facing picture behind the body (AuraFx, Config.Ui.Aura.Pictures.Ren).
The picture is white: the game tints it with the aura colour.

Run (headless Blender, our own drawing: no artwork is taken from the reference):
  blender -b --factory-startup --python art/vfx/aura_ren_burst/aura_ren_burst.py -- <out dir> [name suffix]
Writes <name>_<n>.png (n = 1..FRAMES, RES x RES) and <name>_preview.png (every frame over a dark figure).

Units: character heights (H), origin at the waist (0.5 H above the feet), x right, y up. The picture spans
SPAN H, centred CENTRE_Y H above the waist; the game sizes it from the same two numbers.
"""

import math
import os
import random
import sys

import numpy as np

try:
    import bpy
except ImportError:  # outside Blender: only the drawing can be tested, not saved
    bpy = None

NAME = "aura_ren_burst"
FRAMES = 8
RES = 1024
SUPER = 3  # supersampling for smooth edges
SPAN = 2.0  # picture width and height, in character heights
CENTRE_Y = 0.42  # picture centre above the waist
SEED = 5

# Spike length by direction (degrees, 0 = right, 90 = up), symmetric around 90: tall "horns" on the
# diagonals, a little shorter straight up (the head is there), flat ones to the sides, short low ones.
LENGTH_BY_ANGLE = [(-30, 0.34), (-12, 0.46), (5, 0.6), (25, 0.72), (45, 0.9), (62, 1.0), (78, 0.92), (90, 0.86)]

MAIN = 34  # main spikes, spread over the fan
MAIN_ANGLES = (-28, 208)
TUFT = (2, 3)  # shorter spikes next to each main one (the serrated edge)
BASE_RADIUS = (0.04, 0.14)  # where a spike starts, from the waist
BASE_WIDTH = (0.11, 0.19)  # spike width at its base
TUFT_LENGTH = (0.45, 0.8)
TUFT_SPREAD = 9.0  # degrees

# Motion over the loop (each spike moves on a sine of 1 or 2 periods per loop, so the loop is seamless).
WOBBLE_LENGTH = 0.2
WOBBLE_ANGLE = 3.5  # degrees
WOBBLE_WIDTH = 0.15
BLINK = 0.18  # share of tuft spikes missing in a given frame (they flick in and out)

# Layers, back to front: (length scale, width scale, alpha, value). The back layer is longer, wider and grey:
# the soft shading between the front spikes.
LAYERS = [(1.1, 1.25, 0.55, 0.72), (1.0, 1.0, 0.96, 1.0)]
CORE = (0.3, 0.92)  # radius (H) and alpha of the dense core behind the body
GLOW = (5, 0.3)  # blur radius (px) and alpha of a faint halo under the spikes


def length_at(angle):
    a = 90 - abs(angle - 90)  # fold onto 0..90 (symmetric)
    pts = LENGTH_BY_ANGLE
    if a <= pts[0][0]:
        return pts[0][1]
    for (a0, l0), (a1, l1) in zip(pts, pts[1:]):
        if a <= a1:
            t = (a - a0) / (a1 - a0)
            return l0 + (l1 - l0) * t
    return pts[-1][1]


def build_spikes(rng):
    spikes = []
    lo, hi = MAIN_ANGLES
    for i in range(MAIN):
        angle = lo + (hi - lo) * (i + rng.uniform(-0.35, 0.35)) / (MAIN - 1)
        length = length_at(angle) * rng.uniform(0.78, 1.12)
        width = rng.uniform(*BASE_WIDTH)
        group = [(angle, length, width, False)]
        for _ in range(rng.randint(*TUFT)):
            group.append((angle + rng.uniform(-TUFT_SPREAD, TUFT_SPREAD), length * rng.uniform(*TUFT_LENGTH),
                          width * rng.uniform(0.5, 0.8), True))
        for a, l, w, tuft in group:
            spikes.append({
                "angle": a, "length": l, "width": w, "tuft": tuft,
                "radius": rng.uniform(*BASE_RADIUS),
                "phase": [rng.uniform(0, 2 * math.pi) for _ in range(4)],
                "period": [rng.choice((1, 2)) for _ in range(4)],
            })
    return spikes


def spike_at(spike, frame):
    """The spike's triangle (tip, base left, base right) in H units at this frame."""
    t = 2 * math.pi * frame / FRAMES
    wave = [math.sin(spike["period"][k] * t + spike["phase"][k]) for k in range(4)]
    if spike["tuft"] and wave[3] < -1 + 2 * BLINK:
        return None
    angle = math.radians(spike["angle"] + WOBBLE_ANGLE * wave[0])
    length = spike["length"] * (1 + WOBBLE_LENGTH * wave[1])
    width = spike["width"] * (1 + WOBBLE_WIDTH * wave[2])
    d = np.array([math.cos(angle), math.sin(angle)])
    n = np.array([-d[1], d[0]])
    base = d * spike["radius"]
    return base + d * length, base + n * width / 2, base - n * width / 2


def to_pixels(points, size):
    x0, y1 = -SPAN / 2, CENTRE_Y + SPAN / 2
    return [((p[0] - x0) / SPAN * size, (y1 - p[1]) / SPAN * size) for p in points]


def fill_triangle(mask, tri):
    size = mask.shape[0]
    (ax, ay), (bx, by), (cx, cy) = tri
    x_lo, x_hi = max(int(min(ax, bx, cx)), 0), min(int(max(ax, bx, cx)) + 1, size)
    y_lo, y_hi = max(int(min(ay, by, cy)), 0), min(int(max(ay, by, cy)) + 1, size)
    if x_lo >= x_hi or y_lo >= y_hi:
        return
    ys, xs = np.mgrid[y_lo:y_hi, x_lo:x_hi]
    xs = xs + 0.5
    ys = ys + 0.5

    def edge(px, py, qx, qy):
        return (qx - px) * (ys - py) - (qy - py) * (xs - px)

    e0, e1, e2 = edge(ax, ay, bx, by), edge(bx, by, cx, cy), edge(cx, cy, ax, ay)
    inside = ((e0 >= 0) & (e1 >= 0) & (e2 >= 0)) | ((e0 <= 0) & (e1 <= 0) & (e2 <= 0))
    mask[y_lo:y_hi, x_lo:x_hi] |= inside


def downsample(mask):
    s = SUPER
    return mask.reshape(RES, s, RES, s).mean(axis=(1, 3))


def box_blur(img, radius):
    if radius <= 0:
        return img
    out = img
    for axis in (0, 1):
        pad = np.pad(out, [(radius + 1, radius) if a == axis else (0, 0) for a in (0, 1)], mode="constant")
        c = np.cumsum(pad, axis=axis)
        if axis == 0:
            out = (c[2 * radius + 1:] - c[:-2 * radius - 1]) / (2 * radius + 1)
        else:
            out = (c[:, 2 * radius + 1:] - c[:, :-2 * radius - 1]) / (2 * radius + 1)
    return out


def over(dst_rgb, dst_a, src_value, src_a):
    """Straight-alpha 'over' of a flat grey layer onto the picture."""
    out_a = src_a + dst_a * (1 - src_a)
    safe = np.where(out_a > 1e-6, out_a, 1)
    out_rgb = (src_value * src_a + dst_rgb * dst_a * (1 - src_a)) / safe
    return out_rgb, out_a


def draw_frame(spikes, frame):
    size = RES * SUPER
    rgb = np.zeros((RES, RES))
    alpha = np.zeros((RES, RES))
    # Core: a dense round glow behind the body, fading out.
    ys, xs = np.mgrid[0:RES, 0:RES]
    cx, cy = to_pixels([(0, 0)], RES)[0]
    r = np.hypot(xs + 0.5 - cx, ys + 0.5 - cy) / (CORE[0] / SPAN * RES)
    core = CORE[1] * np.clip(1 - r, 0, 1) ** 0.6
    rgb, alpha = over(rgb, alpha, 1.0, core)
    shapes = []
    for length_scale, width_scale, layer_alpha, value in LAYERS:
        mask = np.zeros((size, size), dtype=bool)
        for spike in spikes:
            tri = spike_at(dict(spike, length=spike["length"] * length_scale, width=spike["width"] * width_scale), frame)
            if tri:
                fill_triangle(mask, to_pixels(tri, size))
        cover = downsample(mask)
        shapes.append((cover, layer_alpha, value))
    union = np.maximum.reduce([c for c, _, _ in shapes])
    glow = box_blur(box_blur(union, GLOW[0]), GLOW[0]) * GLOW[1]
    rgb, alpha = over(rgb, alpha, 1.0, glow)
    for cover, layer_alpha, value in shapes:
        rgb, alpha = over(rgb, alpha, value, cover * layer_alpha)
    return rgb, alpha


def save_png(path, rgba):
    """rgba: (h, w, 4) floats 0..1, top row first."""
    h, w, _ = rgba.shape
    img = bpy.data.images.new(os.path.basename(path), w, h, alpha=True)
    img.pixels.foreach_set(np.ascontiguousarray(rgba[::-1]).ravel().astype(np.float32))
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def preview(frames, path):
    """Every frame over a dark-teal ground with a dark figure in front (the figure is 1 H tall, feet at -0.5)."""
    cell = 384
    sheet = np.zeros((cell, cell * len(frames), 4))
    for i, (rgb, alpha) in enumerate(frames):
        step = RES // cell if RES % cell == 0 else None
        idx = (np.arange(cell) * RES / cell).astype(int)
        a = alpha[np.ix_(idx, idx)]
        v = rgb[np.ix_(idx, idx)]
        bg = np.array([0.22, 0.3, 0.31])
        col = v[..., None] * a[..., None] + bg * (1 - a[..., None])
        ys, xs = np.mgrid[0:cell, 0:cell]
        wx = -SPAN / 2 + (xs + 0.5) / cell * SPAN
        wy = CENTRE_Y + SPAN / 2 - (ys + 0.5) / cell * SPAN
        body = (np.abs(wx) < 0.16) & (wy > -0.5) & (wy < 0.32)
        head = np.hypot(wx, wy - 0.42) < 0.1
        col[body | head] = [0.1, 0.1, 0.12]
        sheet[:, i * cell:(i + 1) * cell, :3] = col
        sheet[:, i * cell:(i + 1) * cell, 3] = 1
    save_png(path, sheet)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = argv[0] if argv else os.path.dirname(os.path.abspath(__file__))
    name = NAME + (argv[1] if len(argv) > 1 else "")
    os.makedirs(out, exist_ok=True)
    spikes = build_spikes(random.Random(SEED))
    frames = []
    for f in range(FRAMES):
        rgb, alpha = draw_frame(spikes, f)
        frames.append((rgb, alpha))
        rgba = np.dstack([rgb, rgb, rgb, alpha])
        save_png(os.path.join(out, f"{name}_{f + 1}.png"), rgba)
    preview(frames, os.path.join(out, f"{name}_preview.png"))
    print("wrote", FRAMES, "frames to", out)


main()
