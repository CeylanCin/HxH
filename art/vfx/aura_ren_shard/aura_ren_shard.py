"""
Ren aura, round 12 (owner, 2026-10-30, Gyazo 83240d25...: "as if the aura is coming out of the body", the usual
Roblox-game aura, minus the beads; round 11's strand shards were "not like it at all").

Read frame by frame, the reference is built from two kinds of shapes, both filled, see-through white with a fine
vertical grain (like spray paint) and brighter towards their outline:
- big envelopes: a dome around the whole body, narrow at the feet, widest at the chest, its top a row of sawtooth
  spikes with taller spikes in the middle; a few overlap at once and flash in quick succession;
- single spikes: tall, narrow, sharp triangles shooting out of the sides and the feet.
This script draws both in Blender and renders their textures; the motion is particles in game
(Config.Ui.Aura.Layers.Ren).

How: each shape is a flat polygon (bmesh, ear-clipped) rendered by an orthographic camera (EEVEE, transparent
film). Its emission colour is the grain: a Noise texture stretched along the height (long vertical streaks) times
a fine speckle noise. Python then makes the alpha: silhouette x grain x (a faint fill rising to a bright band
inside the outline). White texture; the particle colour tints it.

16 frames per sheet = one particle's life, played once (FlipbookMode OneShot): the shape shoots out (grows),
its spikes flicker, then it thins out.

Outputs (next to this file, 4x4 cells of 256 px, feet / base at the bottom of the cell):
- aura_ren_envelope_4x4.png: the spiky dome (cell = 2 body heights square when the dome is drawn as in game).
- aura_ren_spike_4x4.png: one spike, tip at the top.

Run in Blender (MCP: exec(open(path).read(), {"__file__": path})) or headless:
  blender -b --factory-startup --python art/vfx/aura_ren_shard/aura_ren_shard.py
It builds its own scene, renders, then deletes everything it made; the open .blend is not saved.
main(variants=[...], frames=[...]) renders only those (frames as separate previews) and returns the folder.
"""

import math
import os
import tempfile

import bmesh
import bpy
import numpy as np

OUT_DIR = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"C:\Users\Ceyla\Documents\HxH\art\vfx\aura_ren_shard"
FRAMES, GRID, CELL_PX = 16, 4, 256
RENDER_PX = 512  # rendered at twice the cell size, then averaged down

# Look (both variants). Cell units: x from -0.5 to 0.5, y from 0 (bottom) to 1 (top).
GRAIN_SCALE = (70.0, 2.2)  # noise frequency across x and along y: long vertical streaks
GRAIN_RANGE = (0.45, 1.0)  # grain brightness from darkest to brightest streak
SPECKLE = 0.35  # how much the fine speckle noise darkens random pixels
EDGE_WIDTH = 0.035  # how far the bright band reaches inside the outline (Gaussian sigma, fraction of the cell)

# Each variant: the outline builder, the fill (faint inside) and edge strength, and a fade towards the base.
VARIANTS = {
    "aura_ren_envelope": dict(kind="envelope", fill=0.18, edge=0.85, base_fade=0.07, seed=5),
    "aura_ren_spike": dict(kind="shard", fill=0.55, edge=0.95, base_fade=0.25, seed=9),
}

# Envelope outline: the body of the dome (half width by height, from the feet up), the dome top height, and
# its teeth (spacing along the outline, length on the sides and on top, the few tall middle spikes).
ENVELOPE_SIDE = [(0.0, 0.14), (0.1, 0.17), (0.3, 0.21), (0.5, 0.23), (0.62, 0.21)]  # about 1 body height wide (reference)  # (height, half width)
ENVELOPE_TOP = 0.7  # dome top (without teeth)
TEETH = dict(spacing=0.04, side=(0.04, 0.1), top=(0.04, 0.1), lean=0.7)
TALL = [(-0.16, 0.07), (-0.07, 0.1), (0.02, 0.13), (0.1, 0.09), (0.19, 0.06)]  # (x, extra length) of the tall middle spikes

# Shard outline: base half width, tip height, small side teeth near the base.
SHARD = dict(half=0.11, tip=0.97, teeth=3, tooth=(0.03, 0.06))


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def life(frame):
    """Growth (0..1 of the full size) and flicker phase at this frame of the particle's life."""
    u = frame / (FRAMES - 1)
    return 0.72 + 0.28 * smoothstep(0.0, 0.35, u), u


def envelope_outline(rng, frame):
    """Closed outline (counter-clockwise from the bottom right): the dome with sawtooth teeth."""
    grow, u = life(frame)
    jitter = np.random.RandomState(1000 + frame)  # per-frame flicker of every tooth
    # Base curve: right side up, dome across, left side down.
    right = [(w, h) for h, w in ENVELOPE_SIDE]
    dome = []
    top_from = ENVELOPE_SIDE[-1][0]
    half = ENVELOPE_SIDE[-1][1]
    for i in range(1, 24):
        a = i / 24 * math.pi
        dome.append((half * math.cos(a), top_from + (ENVELOPE_TOP - top_from) * math.sin(a) ** 0.8))
    left = [(-w, h) for w, h in reversed(right)]
    base = right + dome + left
    # Resample evenly and add one tooth per step.
    points = []
    for (x0, y0), (x1, y1) in zip(base[:-1], base[1:]):
        length = math.hypot(x1 - x0, y1 - y0)
        steps = max(1, round(length / TEETH["spacing"]))
        for k in range(steps):
            t0, t1 = k / steps, (k + 1) / steps
            ax, ay = x0 + (x1 - x0) * t0, y0 + (y1 - y0) * t0
            bx, by = x0 + (x1 - x0) * t1, y0 + (y1 - y0) * t1
            points.append((ax, ay))
            mx, my = (ax + bx) / 2, (ay + by) / 2
            # Outward normal of a counter-clockwise outline: (dy, -dx).
            nx, ny = (by - ay), -(bx - ax)
            n = math.hypot(nx, ny) or 1
            nx, ny = nx / n, ny / n
            on_top = my > top_from
            low, high = TEETH["top"] if on_top else TEETH["side"]
            size = rng.uniform(low, high) * (0.75 + 0.5 * jitter.rand())
            if my < 0.04:
                size *= my / 0.04  # no teeth under the feet
            for tx, extra in TALL:
                if on_top and abs(mx - tx) < TEETH["spacing"] * 0.6:
                    size += extra * (0.7 + 0.45 * jitter.rand())
            # Teeth point out and up (flames), more upright on top.
            dx, dy = nx * (1 - TEETH["lean"]) * (0.3 if on_top else 1), ny + TEETH["lean"]
            d = math.hypot(dx, dy)
            points.append((mx + dx / d * size, my + dy / d * size))
    points.append(base[-1])
    # Bottom: close along the feet.
    return [(x * grow, y * grow) for x, y in points]


def shard_outline(rng, frame):
    grow, u = life(frame)
    jitter = np.random.RandomState(2000 + frame)
    half, tip = SHARD["half"] * (1 - 0.35 * smoothstep(0.6, 1.0, u)), SHARD["tip"] * grow
    tip_x = 0.012 * math.sin(frame * 1.7)
    right, left = [(half, 0.02)], [(-half, 0.02)]
    for k in range(SHARD["teeth"]):
        y = 0.08 + 0.12 * k
        for side, out in ((1, right), (-1, left)):
            w = half * (1 - y / tip)
            size = rng.uniform(*SHARD["tooth"]) * (0.7 + 0.6 * jitter.rand())
            out.append((side * w, y))
            out.append((side * (w + size * 0.6), y + size))
            out.append((side * w * 0.97, y + 0.05))
    outline = right + [(tip_x, tip)] + list(reversed(left))
    return outline


def build_shape(scene, outline):
    mesh = bpy.data.meshes.new("RenAuraShape")
    bm = bmesh.new()
    verts = [bm.verts.new((x, 0, y)) for x, y in outline]
    face = bm.faces.new(verts)
    bmesh.ops.triangulate(bm, faces=[face], quad_method="BEAUTY", ngon_method="EAR_CLIP")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("RenAuraShape", mesh)
    scene.collection.objects.link(obj)
    return obj


def grain_material():
    """Emission whose colour is the grain: long vertical noise streaks times a fine speckle."""
    material = bpy.data.materials.new("RenAuraGrain")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    for node in list(nodes):
        nodes.remove(node)
    coords = nodes.new("ShaderNodeTexCoord")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (GRAIN_SCALE[0], 1.0, GRAIN_SCALE[1])
    streaks = nodes.new("ShaderNodeTexNoise")
    streaks.inputs["Detail"].default_value = 3.0
    streaks.inputs["Roughness"].default_value = 0.6
    speckle = nodes.new("ShaderNodeTexNoise")
    speckle.inputs["Scale"].default_value = 900.0
    speckle.inputs["Detail"].default_value = 0.0
    ramp = nodes.new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value = 0.3
    ramp.inputs["From Max"].default_value = 0.7
    ramp.inputs["To Min"].default_value = GRAIN_RANGE[0]
    ramp.inputs["To Max"].default_value = GRAIN_RANGE[1]
    dots = nodes.new("ShaderNodeMapRange")
    dots.inputs["From Min"].default_value = 0.35
    dots.inputs["From Max"].default_value = 0.65
    dots.inputs["To Min"].default_value = 1.0 - SPECKLE
    dots.inputs["To Max"].default_value = 1.0
    multiply = nodes.new("ShaderNodeMath")
    multiply.operation = "MULTIPLY"
    emission = nodes.new("ShaderNodeEmission")
    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(coords.outputs["Object"], mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], streaks.inputs["Vector"])
    links.new(coords.outputs["Object"], speckle.inputs["Vector"])
    links.new(streaks.outputs["Fac"], ramp.inputs["Value"])
    links.new(speckle.outputs["Fac"], dots.inputs["Value"])
    links.new(ramp.outputs["Result"], multiply.inputs[0])
    links.new(dots.outputs["Result"], multiply.inputs[1])
    links.new(multiply.outputs[0], emission.inputs["Color"])
    links.new(emission.outputs[0], output.inputs["Surface"])
    return material, mapping


def load_rgba(path):
    image = bpy.data.images.load(path)
    w, h = image.size
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1].copy()  # top row first
    bpy.data.images.remove(image)
    factor = RENDER_PX // CELL_PX
    return pixels.reshape(CELL_PX, factor, CELL_PX, factor, 4).mean(axis=(1, 3))


def blur(field, sigma):
    radius = int(sigma * 3) + 1
    x = np.arange(-radius, radius + 1)
    kernel = np.exp(-(x / sigma) ** 2 / 2)
    kernel /= kernel.sum()
    padded = np.pad(field, radius, mode="constant")
    rows = np.apply_along_axis(lambda r: np.convolve(r, kernel, mode="valid"), 1, padded)
    return np.apply_along_axis(lambda c: np.convolve(c, kernel, mode="valid"), 0, rows)


def aura_look(rgba, spec):
    """Silhouette x grain x (faint fill rising to a bright band inside the outline), fading towards the base."""
    mask = np.clip(rgba[..., 3], 0, 1)
    grain = np.where(mask > 1e-3, rgba[..., 0] / np.maximum(mask, 1e-3), 0)  # straight colour
    near = blur(mask, EDGE_WIDTH * CELL_PX)  # ~1 deep inside, ~0.5 at the outline
    edge = np.clip((1 - near) * 2, 0, 1) ** 1.2
    height = np.linspace(1, 0, CELL_PX)[:, None]  # 1 at the top row
    base = np.clip(height / spec["base_fade"], 0, 1) ** 1.5
    alpha = mask * (spec["fill"] + (spec["edge"] - spec["fill"]) * edge) * np.clip(grain, 0, 1) * base
    out = np.ones_like(rgba)
    out[..., 3] = np.clip(alpha, 0, 1)
    return out


def save_png(pixels, path):
    h, w = pixels.shape[:2]
    image = bpy.data.images.new(os.path.basename(path), w, h, alpha=True)
    image.pixels[:] = pixels[::-1].ravel()
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def main(variants=None, frames=None):
    scene = bpy.data.scenes.new("RenAuraLab")
    for engine in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "16"
    scene.render.resolution_x = scene.render.resolution_y = RENDER_PX
    scene.render.resolution_percentage = 100
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    material, mapping = grain_material()
    camera_data = bpy.data.cameras.new("RenAuraCamera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 1.0
    camera = bpy.data.objects.new("RenAuraCamera", camera_data)
    camera.rotation_euler = (math.pi / 2, 0, 0)
    camera.location = (0, -3, 0.5)
    scene.collection.objects.link(camera)
    scene.camera = camera
    work = tempfile.mkdtemp(prefix="ren_aura_")
    shape = None
    try:
        for name in (variants or VARIANTS):
            spec = VARIANTS[name]
            cells = []
            for frame in (frames if frames is not None else range(FRAMES)):
                rng = np.random.RandomState(spec["seed"])  # same teeth every frame; the flicker is per frame
                outline = envelope_outline(rng, frame) if spec["kind"] == "envelope" else shard_outline(rng, frame)
                shape = build_shape(scene, outline)
                shape.data.materials.append(material)
                mapping.inputs["Location"].default_value = (0.0, frame * 0.37, frame * 0.11)  # the grain moves up
                path = os.path.join(work, f"{name}_raw_{frame:02d}.png")
                scene.render.filepath = path
                bpy.ops.render.render(write_still=True, scene=scene.name)
                cells.append(aura_look(load_rgba(path), spec))
                mesh = shape.data
                bpy.data.objects.remove(shape)
                bpy.data.meshes.remove(mesh)
                shape = None
                if frames is not None:
                    save_png(cells[-1], os.path.join(work, f"{name}_{frame:02d}.png"))
            if frames is None:
                size = GRID * CELL_PX
                sheet = np.zeros((size, size, 4), dtype=np.float32)
                for index, cell in enumerate(cells):
                    row, col = divmod(index, GRID)  # reading order, row 0 at the top (Roblox flipbook order)
                    sheet[row * CELL_PX:(row + 1) * CELL_PX, col * CELL_PX:(col + 1) * CELL_PX] = cell
                out = os.path.join(OUT_DIR, f"{name}_4x4.png")
                save_png(sheet, out)
                print("saved", out)
        return work
    finally:
        if shape:
            mesh = shape.data
            bpy.data.objects.remove(shape)
            bpy.data.meshes.remove(mesh)
        bpy.data.objects.remove(camera)
        bpy.data.cameras.remove(camera_data)
        bpy.data.materials.remove(material)
        bpy.data.scenes.remove(scene)


if __name__ == "__main__":
    main()
