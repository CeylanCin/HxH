"""
Ren aura v2 (owner brief 2026-10-30, Gyazo 83240d25... as the target, the anime clip e4cc9643... for the shape
of each spike). The aura is a 3D volume of many thin, sharp, see-through white blades around the character
(particles in game, Config.Ui.Aura.Layers.Ren.Looks.V2); this script draws the blades.

Each blade is a long narrow flame leaf: sharp tip, slightly curved, a few sawtooth teeth on its sides (anime),
brightest and whitest at its base and fading to clear toward the tip, with fine streaks along its length and a
thin brighter outline.

How: each blade is a flat polygon (bmesh, ear-clipped) whose vertex colour holds 1 - (position along the blade),
rendered by an orthographic camera (EEVEE, transparent film). Its emission is that fade times a grain (a Noise
texture stretched along the height: long streaks). Python then makes the alpha: silhouette x (fill + a narrow
bright band inside the outline) x the rendered fade-and-grain, plus a faint haze around it. White texture; the
particle colour tints it.

16 frames per sheet = a seamless shimmer loop (FlipbookMode Loop, random start frame in game): every blade's
length and teeth oscillate at a whole number of cycles per loop, and the grain moves on a circle.

Outputs (next to this file; flipbooks are 4x4 cells of 256 px, blade base at the bottom centre, tip at the top):
- aura_ren_blade_4x4.png: a tuft of 4 flame leaves and a thin sliver from one root (the mid blades and the plume).
- aura_ren_streak_4x4.png: one long blade with two thin companions (the ground splash).
- aura_ren_spire_4x4.png: a tall jagged flame tip with sawtooth sides (the top spike above the head).
- aura_ren_spark.png: one 64 px soft dot with a faint glint (the floating sparks).
- aura_ren_line_4x4.png (look V3): one thin straight line (speed lines rising along the body).
- aura_ren_glow_4x4.png (look V3): the glow behind the body, a fan opening upward from the feet (cell = GLOW_SPAN
  body heights, feet GLOW_FEET above its bottom), bright around the body, a rim of sharp spikes radiating up and
  out; 16-frame flicker loop (the spikes change length).

Run headless (or in the live Blender through the MCP: exec(open(path).read(), {"__file__": path})):
  blender -b --factory-startup --python art/vfx/aura_ren_blades/aura_ren_blades.py
It builds its own scene, renders, then deletes everything it made; the open .blend is not saved.
"""

import math
import os
import tempfile

import bmesh
import bpy
import numpy as np

OUT_DIR = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"C:\Users\Ceyla\Documents\HxH\art\vfx\aura_ren_blades"
FRAMES, GRID, CELL_PX = 16, 4, 256
RENDER_PX = 512  # rendered at twice the cell size, then averaged down
SPARK_PX = 64

# Look. Cell units: x from -0.5 to 0.5, y from 0 (bottom) to 1 (top).
GRAIN_SCALE = (55.0, 1.6)  # noise frequency across x and along y: long streaks along the blades
GRAIN_RANGE = (0.4, 1.0)  # grain brightness from the darkest to the brightest streak
FADE_POWER = 1.2  # brightness along a blade: (1 - s) ^ FADE_POWER, s = 0 at the base, 1 at the tip
BASE_SOFT = 0.035  # the first few % of the cell height fade in, so the quad's bottom edge never shows
HAZE = (3.5, 0.1)  # the faint haze around the blades: blur sigma (px) and strength (round 2: 7 px, 0.22, too soft)

# Each variant: blades, outline width and strength (fill inside, band at the outline), seed.
# A blade: root x, lean (degrees from vertical, + = right), length, half width at the root, curve (sideways
# bend of the tip, fraction of the length), teeth (count, size), oscillation (amplitude, cycles per loop, phase).
VARIANTS = {
    "aura_ren_blade": dict(
        blades=[
            # Round 2 (owner: "wider, milkier"): flame leaves about 18% as wide as long, like the reference.
            # Round 3 (owner: "sharper, more distinct jagged"): more and bigger sawtooth teeth, clearer inside.
            dict(x=0.0, lean=2, length=0.95, half=0.085, curve=0.05, teeth=(4, 0.06), wave=(0.12, 1, 0.0)),
            dict(x=-0.05, lean=-13, length=0.72, half=0.065, curve=-0.06, teeth=(3, 0.05), wave=(0.16, 2, 1.7)),
            dict(x=0.05, lean=14, length=0.78, half=0.068, curve=0.06, teeth=(3, 0.05), wave=(0.15, 1, 3.4)),
            dict(x=-0.06, lean=-26, length=0.48, half=0.05, curve=-0.05, teeth=(2, 0.04), wave=(0.2, 3, 0.9)),
            dict(x=0.012, lean=6, length=0.62, half=0.02, curve=0.03, teeth=(0, 0.0), wave=(0.22, 3, 2.6)),
        ],
        edge_px=2.0, fill=0.42, edge=1.0, seed=3,
    ),
    "aura_ren_streak": dict(
        blades=[
            # Round 4 (owner: "thicker ground streaks"): about 1.7x wider than round 3.
            dict(x=0.0, lean=1, length=0.97, half=0.075, curve=0.035, teeth=(3, 0.05), wave=(0.1, 1, 0.0)),
            dict(x=0.035, lean=4, length=0.66, half=0.028, curve=0.02, teeth=(1, 0.03), wave=(0.18, 2, 2.1)),
            dict(x=-0.03, lean=-3, length=0.5, half=0.022, curve=-0.02, teeth=(0, 0.0), wave=(0.2, 3, 4.0)),
        ],
        edge_px=1.6, fill=0.6, edge=1.0, seed=7,
    ),
    # Round 3: the tall top spike as a jagged flame tip (anime: tall pointed top, sawtooth sides) instead of a
    # straight streak, which read as a beam.
    "aura_ren_spire": dict(
        blades=[
            dict(x=0.0, lean=0, length=0.97, half=0.075, curve=0.04, teeth=(5, 0.055), wave=(0.08, 1, 0.0)),
            dict(x=-0.03, lean=-12, length=0.58, half=0.05, curve=-0.05, teeth=(2, 0.045), wave=(0.18, 2, 1.3)),
            dict(x=0.03, lean=11, length=0.5, half=0.045, curve=0.05, teeth=(2, 0.04), wave=(0.2, 3, 2.9)),
        ],
        edge_px=2.0, fill=0.45, edge=1.0, seed=11,
    ),
    # Look V3 (owner, 2026-10-30, a "super saiyan"-style drawing, white, no lightning): thin speed lines rising
    # along the body.
    "aura_ren_line": dict(
        blades=[
            dict(x=0.0, lean=0, length=0.95, half=0.007, curve=0.0, teeth=(0, 0.0), wave=(0.06, 1, 0.0)),
        ],
        edge_px=0.8, fill=1.0, edge=1.0, seed=17,
    ),
    # Look V3: the dense glow behind the body, a fan opening upward from the feet with a rim of sharp spikes.
    "aura_ren_glow": dict(kind="glow", seed=13),
}

# The glow fan (look V3). Lengths in body heights H; the cell spans GLOW_SPAN body heights, feet GLOW_FEET above
# the cell's bottom edge. GLOW_SIDE: (height, half width) of the fan's body; GLOW_PEAK: the top of its dome;
# teeth: spacing along the outline, length range on the sides and on the top, the point they radiate from.
GLOW_SPAN, GLOW_FEET = 2.4, 0.1
GLOW_SIDE = [(0.0, 0.1), (0.3, 0.2), (0.6, 0.31), (0.9, 0.4), (1.15, 0.47), (1.35, 0.48)]
GLOW_PEAK = 1.5
GLOW_TEETH = dict(spacing=0.075, side=(0.14, 0.32), top=(0.25, 0.55), focus=-0.4, flicker=0.3)
GLOW_LOOK = dict(fill=0.38, core=0.6, core_width=0.3, core_top=(1.1, 1.5), band=0.4, band_px=2.5,
                 halo=(6.0, 0.25), ground=(-0.05, 0.12))


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def blade_outline(blade, frame, rng):
    """Closed outline of one blade at this loop frame, with s (0 base .. 1 tip) per vertex."""
    amp, cycles, phase = blade["wave"]
    angle = 2 * math.pi * frame / FRAMES
    length = blade["length"] * (1 + amp * math.sin(cycles * angle + phase))
    lean = math.radians(blade["lean"] + 4 * math.sin(angle * cycles + phase * 1.3))
    direction = (math.sin(lean), math.cos(lean))
    side = (math.cos(lean), -math.sin(lean))  # to the right of the direction
    curve = blade["curve"] * (1 + 0.3 * math.sin(angle + phase))

    def centre(s):
        bend = curve * s * s
        return (blade["x"] + length * (s * direction[0] + bend * side[0]),
                length * (s * direction[1] + bend * side[1]))

    count, tooth = blade["teeth"]
    # Teeth: fixed positions along each side (per blade), sizes oscillating with the loop.
    # Evenly spaced with a little jitter (random positions overlap once a side has 4-5 teeth).
    spacing = 0.6 / max(count, 1)
    teeth_at = {side: list(np.linspace(start, start + spacing * (count - 1), count) + rng.uniform(-0.2, 0.2, count) * spacing)
                for side, start in ((1, 0.16), (-1, 0.16 + spacing / 2))}
    tooth_phase = rng.uniform(0, 2 * math.pi, 2 * max(count, 1))
    steps = 14

    def edge(sign):
        points = []
        for k in range(steps):
            s = k / steps
            width = blade["half"] * (1 - s) ** 0.85
            cx, cy = centre(s)
            points.append((cx + sign * width * side[0], cy + sign * width * side[1], s))
        for index, at in enumerate(teeth_at[sign]):
            # A sawtooth tooth (anime flame): a sharp barb leaning toward the tip, a notch cut in behind it.
            size = tooth * (0.75 + 0.35 * math.sin(angle * 2 + tooth_phase[index + (count if sign < 0 else 0)]))
            span = size * 2.2 / length  # along the blade, as a fraction of its length
            base_w = blade["half"] * (1 - at) ** 0.85
            cx, cy = centre(at)
            points.append((cx + sign * base_w * side[0], cy + sign * base_w * side[1], at))
            tip_s = at + span
            width = blade["half"] * (1 - tip_s) ** 0.85
            cx, cy = centre(tip_s)
            out = width + size * 0.75
            points.append((cx + sign * out * side[0] + size * 0.6 * direction[0],
                           cy + sign * out * side[1] + size * 0.6 * direction[1], tip_s - 1e-4))
            points.append((cx + sign * width * 0.55 * side[0], cy + sign * width * 0.55 * side[1], tip_s))
            # drop the plain edge points the tooth covers
            points[:] = [p for p in points if not (at < p[2] < tip_s - 1e-4) or p[2] in (at, tip_s - 1e-4)]
        points.sort(key=lambda p: p[2])
        return points

    right = edge(1)
    left = edge(-1)
    tx, ty = centre(1.0)
    return right + [(tx, ty, 1.0)] + list(reversed(left))


def glow_outline(frame, rng):
    """Closed outline of the glow fan at this loop frame (cell units, s = 0 everywhere: no fade along it)."""
    angle = 2 * math.pi * frame / FRAMES
    unit = 1 / GLOW_SPAN  # one body height in cell units
    right = list(GLOW_SIDE)
    top_h, top_w = GLOW_SIDE[-1]
    dome = [(top_h + (GLOW_PEAK - top_h) * math.sin(a) ** 0.7, top_w * math.cos(a))
            for a in np.linspace(0, math.pi, 14)[1:-1]]
    base = [(w, h) for h, w in right] + [(w, h) for h, w in dome] + [(-w, h) for h, w in reversed(right)]
    points = []
    teeth = GLOW_TEETH
    for (x0, y0), (x1, y1) in zip(base[:-1], base[1:]):
        length = math.hypot(x1 - x0, y1 - y0)
        steps = max(1, round(length / teeth["spacing"]))
        for k in range(steps):
            ax, ay = x0 + (x1 - x0) * k / steps, y0 + (y1 - y0) * k / steps
            bx, by = x0 + (x1 - x0) * (k + 1) / steps, y0 + (y1 - y0) * (k + 1) / steps
            points.append((ax, ay))
            mx, my = (ax + bx) / 2, (ay + by) / 2
            if my < 0.12:
                continue  # no teeth at the feet
            # Each tooth points away from a focus below the feet (a fan), bent a little along the outward normal.
            fx, fy = mx, my - teeth["focus"]
            f = math.hypot(fx, fy)
            nx, ny = (by - ay), -(bx - ax)  # outward normal of a counter-clockwise outline
            n = math.hypot(nx, ny) or 1
            dx, dy = 0.7 * fx / f + 0.3 * nx / n, 0.7 * fy / f + 0.3 * ny / n
            d = math.hypot(dx, dy)
            low, high = teeth["top"] if my > top_h else teeth["side"]
            size = rng.uniform(low, high) * (1 + teeth["flicker"] * math.sin(angle * rng.randint(1, 4) + rng.uniform(0, 6.3)))
            points.append((mx + dx / d * size, my + dy / d * size))
    points.append(base[-1])
    return [(x * unit, GLOW_FEET * unit + y * unit, 0.0) for x, y in points]


def glow_look(rgba):
    """The fan filled with glow: faint everywhere, bright in a column around the body, a bright band along the
    outline (the spikes), a soft halo outside; fading into the ground at the feet."""
    look = GLOW_LOOK
    mask = np.clip(rgba[..., 3], 0, 1)
    grain = np.where(mask > 1e-3, rgba[..., 0] / np.maximum(mask, 1e-3), 0)
    y, x = np.mgrid[0:CELL_PX, 0:CELL_PX]
    h = ((CELL_PX - 1 - y) / CELL_PX) * GLOW_SPAN - GLOW_FEET  # body heights above the feet
    xh = (x / CELL_PX - 0.5) * GLOW_SPAN
    core = np.exp(-(xh / look["core_width"]) ** 2) * smoothstep(look["core_top"][1], look["core_top"][0], h)
    near = blur(mask, look["band_px"])
    band = np.clip((1 - near) * 2, 0, 1)
    body = mask * (look["fill"] + look["core"] * core + look["band"] * band) * (0.6 + 0.4 * np.clip(grain, 0, 1))
    halo = blur(mask, look["halo"][0]) * look["halo"][1]
    alpha = np.maximum(body, halo) * smoothstep(look["ground"][0], look["ground"][1], h)
    alpha[:, :2] = alpha[:, -2:] = 0
    alpha[:2] = alpha[-2:] = 0
    out = np.ones_like(rgba)
    out[..., 3] = np.clip(alpha, 0, 1)
    return out


def build_blade(scene, outline, material):
    mesh = bpy.data.meshes.new("RenBlade")
    bm = bmesh.new()
    fade = bm.loops.layers.float_color.new("fade")
    verts = [bm.verts.new((x, 0, y)) for x, y, _ in outline]
    s_of = {v: s for v, (_, _, s) in zip(verts, outline)}
    face = bm.faces.new(verts)
    faces = bmesh.ops.triangulate(bm, faces=[face], quad_method="BEAUTY", ngon_method="EAR_CLIP")["faces"]
    for f in faces:
        for loop in f.loops:
            value = (1 - s_of[loop.vert]) ** FADE_POWER
            loop[fade] = (value, value, value, 1.0)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material)
    obj = bpy.data.objects.new("RenBlade", mesh)
    scene.collection.objects.link(obj)
    return obj


def blade_material():
    """Emission = fade (vertex colour) x grain (long streaks along the height)."""
    material = bpy.data.materials.new("RenBladeGrain")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    for node in list(nodes):
        nodes.remove(node)
    coords = nodes.new("ShaderNodeTexCoord")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (GRAIN_SCALE[0], 1.0, GRAIN_SCALE[1])
    streaks = nodes.new("ShaderNodeTexNoise")
    streaks.inputs["Detail"].default_value = 4.0
    streaks.inputs["Roughness"].default_value = 0.55
    ramp = nodes.new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value = 0.3
    ramp.inputs["From Max"].default_value = 0.7
    ramp.inputs["To Min"].default_value = GRAIN_RANGE[0]
    ramp.inputs["To Max"].default_value = GRAIN_RANGE[1]
    fade = nodes.new("ShaderNodeVertexColor")
    fade.layer_name = "fade"
    multiply = nodes.new("ShaderNodeMath")
    multiply.operation = "MULTIPLY"
    emission = nodes.new("ShaderNodeEmission")
    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(coords.outputs["Object"], mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], streaks.inputs["Vector"])
    links.new(streaks.outputs["Fac"], ramp.inputs["Value"])
    links.new(ramp.outputs["Result"], multiply.inputs[0])
    links.new(fade.outputs["Color"], multiply.inputs[1])
    links.new(multiply.outputs[0], emission.inputs["Color"])
    links.new(emission.outputs[0], output.inputs["Surface"])
    return material, mapping


def load_rgba(path, size):
    image = bpy.data.images.load(path)
    w, h = image.size
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1].copy()  # top row first
    bpy.data.images.remove(image)
    factor = w // size
    return pixels.reshape(size, factor, size, factor, 4).mean(axis=(1, 3))


def blur(field, sigma):
    radius = int(sigma * 3) + 1
    x = np.arange(-radius, radius + 1)
    kernel = np.exp(-(x / sigma) ** 2 / 2)
    kernel /= kernel.sum()
    padded = np.pad(field, radius, mode="constant")
    rows = np.apply_along_axis(lambda r: np.convolve(r, kernel, mode="valid"), 1, padded)
    return np.apply_along_axis(lambda c: np.convolve(c, kernel, mode="valid"), 0, rows)


def blade_look(rgba, spec):
    """Silhouette x (fill + bright band at the outline) x fade-and-grain, plus a faint haze."""
    mask = np.clip(rgba[..., 3], 0, 1)
    shade = np.where(mask > 1e-3, rgba[..., 0] / np.maximum(mask, 1e-3), 0)  # straight colour: fade x grain
    near = blur(mask, spec["edge_px"])  # ~1 deep inside, ~0.5 at the outline
    band = np.clip((1 - near) * 2, 0, 1)
    body = mask * (spec["fill"] + (spec["edge"] - spec["fill"]) * band) * np.clip(shade, 0, 1)
    haze = blur(mask * np.clip(shade, 0, 1), HAZE[0]) * HAZE[1]
    height = np.linspace(1, 0, CELL_PX)[:, None]  # 1 at the top row
    alpha = np.maximum(body, haze) * smoothstep(0.0, BASE_SOFT, height)
    alpha[:, :2] = alpha[:, -2:] = 0  # clear cell borders (no bleeding into the next flipbook frame)
    alpha[:2] = alpha[-2:] = 0
    out = np.ones_like(rgba)
    out[..., 3] = np.clip(alpha, 0, 1)
    return out


def spark():
    """A soft dot with a faint four-point glint (single image, made here with numpy; no render needed)."""
    y, x = np.mgrid[0:SPARK_PX, 0:SPARK_PX]
    c = (SPARK_PX - 1) / 2
    dx, dy = (x - c) / c, (y - c) / c
    r = np.hypot(dx, dy)
    core = np.exp(-(r / 0.22) ** 2)
    glint = np.exp(-(np.abs(dx) / 0.05) ** 2) * np.exp(-(np.abs(dy) / 0.6) ** 2)
    glint = np.maximum(glint, glint.T) * 0.35
    out = np.ones((SPARK_PX, SPARK_PX, 4), dtype=np.float32)
    out[..., 3] = np.clip(core + glint, 0, 1) * smoothstep(1.0, 0.85, r)
    return out


def save_png(pixels, path):
    h, w = pixels.shape[:2]
    image = bpy.data.images.new(os.path.basename(path), w, h, alpha=True)
    image.pixels[:] = pixels[::-1].ravel()
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def main(variants=None):
    scene = bpy.data.scenes.new("RenBladeLab")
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
    material, mapping = blade_material()
    camera_data = bpy.data.cameras.new("RenBladeCamera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 1.0
    camera = bpy.data.objects.new("RenBladeCamera", camera_data)
    camera.rotation_euler = (math.pi / 2, 0, 0)
    camera.location = (0, -3, 0.5)
    scene.collection.objects.link(camera)
    scene.camera = camera
    work = tempfile.mkdtemp(prefix="ren_blades_")
    made = []
    try:
        for name in (variants or VARIANTS):
            spec = VARIANTS[name]
            cells = []
            for frame in range(FRAMES):
                rng = np.random.RandomState(spec["seed"])  # same teeth every frame; their size oscillates
                if spec.get("kind") == "glow":
                    made.append(build_blade(scene, glow_outline(frame, rng), material))
                for blade in spec.get("blades", []):
                    made.append(build_blade(scene, blade_outline(blade, frame, rng), material))
                angle = 2 * math.pi * frame / FRAMES
                mapping.inputs["Location"].default_value = (0.4 * math.cos(angle), 0.4 * math.sin(angle), 0.0)
                path = os.path.join(work, f"{name}_raw_{frame:02d}.png")
                scene.render.filepath = path
                bpy.ops.render.render(write_still=True, scene=scene.name)
                rgba = load_rgba(path, CELL_PX)
                cells.append(glow_look(rgba) if spec.get("kind") == "glow" else blade_look(rgba, spec))
                for obj in made:
                    mesh = obj.data
                    bpy.data.objects.remove(obj)
                    bpy.data.meshes.remove(mesh)
                made = []
            size = GRID * CELL_PX
            sheet = np.zeros((size, size, 4), dtype=np.float32)
            for index, cell in enumerate(cells):
                row, col = divmod(index, GRID)  # reading order, row 0 at the top (Roblox flipbook order)
                sheet[row * CELL_PX:(row + 1) * CELL_PX, col * CELL_PX:(col + 1) * CELL_PX] = cell
            out = os.path.join(OUT_DIR, f"{name}_4x4.png")
            save_png(sheet, out)
            print("saved", out)
        if not variants:
            out = os.path.join(OUT_DIR, "aura_ren_spark.png")
            save_png(spark(), out)
            print("saved", out)
        return work
    finally:
        for obj in made:
            mesh = obj.data
            bpy.data.objects.remove(obj)
            bpy.data.meshes.remove(mesh)
        bpy.data.objects.remove(camera)
        bpy.data.cameras.remove(camera_data)
        bpy.data.materials.remove(material)
        bpy.data.scenes.remove(scene)


if __name__ == "__main__":
    main()
