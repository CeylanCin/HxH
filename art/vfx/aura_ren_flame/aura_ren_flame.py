"""
Ren aura, round 4 (owner, 2026-10-29: a sketch of the outline - one fire-shaped envelope with a few broad,
pointed flame tongues, "like fire, not needles" - and an anime frame of Killua and Gon's Ren: white at the
edges, clear near the body).

Modelled and rendered with Blender:
- A 3D flame shell: ellipsoids around the body plus broad flame tongues placed after the sketch (tallest in
  the middle, the others leaning up and out, two front and back for volume). Every tongue is two cones: a
  wide base leaning out and a narrower tip curving back up, like a flame. Everything is merged into one
  smooth surface by a voxel Remesh + Smooth and cut open at the ground.
- The shell is rendered as a solid silhouette (EEVEE, emission, transparent film) by a slightly raised
  orthographic camera. Python then turns it into the anime look: white at the outline fading to clear
  inside (distance to the edge from a Gaussian blur of the silhouette), a faint flat fill and a soft halo
  just outside. (A fresnel material was tried first: it also lit the folds between the tongues inside.)
- 16 frames that loop seamlessly (every tongue's length, lean and width follow sines with a whole number
  of periods per loop): the flames flicker.

Output (next to this file): aura_ren_flame_4x4.png, 4x4 cells of 256 px, white (the particle colour tints
it). Aura units: character height H = 1, feet at y = 0; a cell covers SPAN x SPAN centred at (0, CENTRE_Y).

Run in Blender (MCP: exec(open(path).read(), {"__file__": path})) or headless:
  blender -b --factory-startup --python art/vfx/aura_ren_flame/aura_ren_flame.py
It builds its own scene, renders, then deletes everything it made; the open .blend is not saved.
main(frames=[...]) renders only those frames as separate previews and returns their folder.
"""

import math
import os
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

OUT_DIR = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"C:\Users\Ceyla\Documents\HxH\art\vfx\aura_ren_flame"
OUT = os.path.join(OUT_DIR, "aura_ren_flame_4x4.png")
FRAMES, GRID, CELL_PX = 16, 4, 256
SPAN = 1.6  # cell width and height (body heights)
CENTRE_Y = 0.75  # cell centre height (feet at 0)
CAMERA_TILT = 8  # degrees the camera looks down (the base shows as a flat ellipse)
VOXEL = 0.011  # remesh voxel size (body heights; small, the tongues are thin)
SMOOTH = (0.5, 3)  # smooth factor, repeat (light: the flame tips stay sharp)
EDGE_WIDTH = 0.04  # how far the white edge reaches inside, as a fraction of the cell (Gaussian sigma)
EDGE_POWER = 1.6  # higher = the white stays closer to the outline (a tighter, crisper edge: owner, "fierce")
FILL = 0.07  # faint flat whiteness everywhere inside
CLOSE_PX = 3.5  # fills notches narrower than about twice this (px) where a flame meets the body; tips stay sharp
HALO = (0.004, 0.2)  # glow just outside the outline: sigma (fraction of the cell), strength. Small: a crisp edge (owner, "fierce")

# Body ellipsoids: a wide core from the feet to the shoulders (its side edge is continuous, owner's drawing of
# 2026-10-30: no deep notches between the side flames) and a dome over the head and shoulders.
CORE = [((0.0, 0.5, 0.0), (0.42, 0.56, 0.24)), ((0.0, 0.15, 0.0), (0.42, 0.2, 0.22)),
    ((0.0, 0.88, 0.0), (0.32, 0.3, 0.2))]
# Tongues: base (x, y, z), lean in the x-y plane (deg, + = toward +x), lean toward the camera side (deg),
# length, base radius. Owner's drawings of 2026-10-30: tight to the body (about 0.45-0.5 body heights each
# side); a pointed top (about 1.3 body heights) with a few upright spiky teeth; the sides a continuous edge
# with short sawtooth flames down to the feet.
TONGUES = [
    ((0.03, 1.02, 0.0), 2, 0, 0.36, 0.17),  # the peak
    ((-0.13, 1.03, 0.0), -8, 0, 0.3, 0.09),  # teeth on the top
    ((0.2, 0.99, 0.0), 12, 0, 0.29, 0.09),
    ((-0.25, 0.94, 0.0), -18, 0, 0.25, 0.08),
    ((0.31, 0.86, 0.0), 22, 0, 0.24, 0.08),
    ((-0.34, 0.8, 0.0), -24, 0, 0.22, 0.08),
    ((0.39, 0.66, 0.0), 36, 0, 0.3, 0.1),  # sawtooth along the sides: wide roots merge into the core edge
    ((-0.4, 0.6, 0.0), -38, 0, 0.3, 0.1),
    ((0.42, 0.48, 0.0), 38, 0, 0.28, 0.095),
    ((-0.42, 0.43, 0.0), -39, 0, 0.28, 0.095),
    ((0.42, 0.3, 0.0), 39, 0, 0.26, 0.09),
    ((-0.42, 0.26, 0.0), -40, 0, 0.26, 0.09),
    ((0.42, 0.15, 0.0), 40, 0, 0.22, 0.08),
    ((-0.42, 0.11, 0.0), -42, 0, 0.22, 0.08),
    ((0.41, 0.03, 0.0), 42, 0, 0.18, 0.07),
    ((-0.41, 0.02, 0.0), -44, 0, 0.18, 0.07),
]
# The tip cone: where it starts along the base cone, and its radius, length and lean as fractions.
TIP = dict(start=0.5, radius=0.5, length=0.7, lean=0.45)  # narrower, longer tips: sharper flames
LOOP = dict(length=0.22, lean=10.0, width=0.1)  # flicker amplitudes (fraction, degrees, fraction): lively


def to_blender(x, y, z):
    """Aura space (x right, y up, z toward the camera's side) to Blender (Z up, camera looks along +Y)."""
    return Vector((x, -z, y))


def add_cone(bm, origin, lean, tilt, length, radius):
    """A cone from origin along +Z tipped by lean (toward +x) and tilt (toward the camera). Returns its axis."""
    rotation = Matrix.Rotation(math.radians(lean), 4, "Y") @ Matrix.Rotation(math.radians(tilt), 4, "X")
    matrix = Matrix.Translation(origin) @ rotation @ Matrix.Translation((0, 0, length / 2))
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=True, segments=24, radius1=radius, radius2=0.0, depth=length, matrix=matrix)
    return rotation @ Vector((0, 0, 1))


def build_shell(scene, frame):
    """One mesh: the body ellipsoids and every tongue at this frame, merged, smoothed, cut at y = 0."""
    t = frame / FRAMES * 2 * math.pi
    bm = bmesh.new()
    for centre, radii in CORE:
        matrix = Matrix.Translation(to_blender(*centre)) @ Matrix.Diagonal((radii[0], radii[2], radii[1], 1.0))
        bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=16, radius=1.0, matrix=matrix)
    for index, (base, lean, tilt, length, radius) in enumerate(TONGUES):
        phase = index * 2.399  # golden-angle phases: neighbours never move together
        k = 1 + index % 3
        length *= 1 + LOOP["length"] * math.sin(k * t + phase)
        lean += LOOP["lean"] * math.sin((1 + (index + 1) % 2) * t + phase * 1.7)
        radius *= 1 + LOOP["width"] * math.sin(k * t + phase * 0.6)
        origin = to_blender(*base)
        base_length = length * (1 - TIP["length"] * (1 - TIP["start"]))
        axis = add_cone(bm, origin, lean * 1.15, tilt, base_length, radius)
        add_cone(bm, origin + axis * (base_length * TIP["start"]), lean * TIP["lean"], tilt * TIP["lean"],
            length * TIP["length"], radius * TIP["radius"])
    mesh = bpy.data.meshes.new("RenFlameShell")
    bm.to_mesh(mesh)
    bm.free()
    shell = bpy.data.objects.new("RenFlameShell", mesh)
    scene.collection.objects.link(shell)
    remesh = shell.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = VOXEL
    smooth = shell.modifiers.new("Smooth", "SMOOTH")
    smooth.factor, smooth.iterations = SMOOTH
    depsgraph = scene.view_layers[0].depsgraph
    depsgraph.update()
    merged = bpy.data.meshes.new_from_object(shell.evaluated_get(depsgraph))
    shell.modifiers.clear()
    shell.data = merged
    bpy.data.meshes.remove(mesh)
    bm = bmesh.new()
    bm.from_mesh(merged)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, 1), clear_inner=True)
    bm.to_mesh(merged)
    bm.free()
    return shell


def silhouette_material():
    material = bpy.data.materials.new("RenSilhouette")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    for node in list(nodes):
        nodes.remove(node)
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Color"].default_value = (1, 1, 1, 1)
    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(emission.outputs[0], output.inputs["Surface"])
    return material


def load_rgba(path):
    image = bpy.data.images.load(path)
    w, h = image.size
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1].copy()  # top row first
    bpy.data.images.remove(image)
    return pixels


def blur(field, sigma):
    radius = int(sigma * 3) + 1
    x = np.arange(-radius, radius + 1)
    kernel = np.exp(-(x / sigma) ** 2 / 2)
    kernel /= kernel.sum()
    padded = np.pad(field, radius, mode="edge")
    rows = np.apply_along_axis(lambda r: np.convolve(r, kernel, mode="valid"), 1, padded)
    return np.apply_along_axis(lambda c: np.convolve(c, kernel, mode="valid"), 0, rows)


def fill_holes(mask):
    """Closes enclosed gaps of the silhouette (small openings the remesh leaves where cones meet): every
    empty pixel not connected to the cell border becomes solid."""
    empty = mask < 0.5
    outside = np.zeros_like(empty)
    outside[0, :], outside[-1, :], outside[:, 0], outside[:, -1] = empty[0, :], empty[-1, :], empty[:, 0], empty[:, -1]
    while True:
        grown = outside.copy()
        grown[1:, :] |= outside[:-1, :]
        grown[:-1, :] |= outside[1:, :]
        grown[:, 1:] |= outside[:, :-1]
        grown[:, :-1] |= outside[:, 1:]
        grown &= empty
        if (grown == outside).all():
            break
        outside = grown
    return np.where(empty & ~outside, 1.0, mask)


def close_notches(mask):
    """Morphological closing (dilate, then erode) with soft disks: narrow notches fill, convex tips survive."""
    dilated = (blur(mask, CLOSE_PX) > 0.2).astype(np.float32)
    closed = (blur(dilated, CLOSE_PX) > 0.8).astype(np.float32)
    return np.maximum(mask, closed)  # never removes anything the render drew


def anime_look(rgba):
    """Silhouette -> white at the outline fading to clear inside, a faint fill, a soft halo outside."""
    mask = close_notches(fill_holes(np.clip(rgba[..., 3], 0, 1)))
    n = mask.shape[0]
    near = blur(mask, EDGE_WIDTH * n)  # ~1 deep inside, ~0.5 at the outline
    edge = np.clip((1 - near) * 2, 0, 1) ** EDGE_POWER
    inside = mask * (FILL + (1 - FILL) * edge)
    halo = (1 - mask) * blur(mask, HALO[0] * n) * HALO[1]
    out = np.ones_like(rgba)
    out[..., 3] = np.clip(inside + halo, 0, 1)
    return out


def save_png(pixels, path):
    h, w = pixels.shape[:2]
    image = bpy.data.images.new(os.path.basename(path), w, h, alpha=True)
    image.pixels[:] = pixels[::-1].ravel()
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def main(frames=None):
    scene = bpy.data.scenes.new("RenFlameLab")
    for engine in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.resolution_x = scene.render.resolution_y = CELL_PX
    scene.render.resolution_percentage = 100
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    material = silhouette_material()
    camera_data = bpy.data.cameras.new("RenFlameCamera")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = SPAN
    camera = bpy.data.objects.new("RenFlameCamera", camera_data)
    tilt = math.radians(CAMERA_TILT)
    camera.rotation_euler = (math.pi / 2 - tilt, 0, 0)
    camera.location = (0, -5 * math.cos(tilt), CENTRE_Y + 5 * math.sin(tilt))
    scene.collection.objects.link(camera)
    scene.camera = camera
    work = tempfile.mkdtemp(prefix="ren_flame_")
    shell = None
    try:
        cells = []
        for frame in (frames if frames is not None else range(FRAMES)):
            shell = build_shell(scene, frame)
            shell.data.materials.append(material)
            path = os.path.join(work, f"silhouette_{frame:02d}.png")
            scene.render.filepath = path
            bpy.ops.render.render(write_still=True, scene=scene.name)
            cells.append(anime_look(load_rgba(path)))
            mesh = shell.data
            bpy.data.objects.remove(shell)
            bpy.data.meshes.remove(mesh)
            shell = None
            if frames is not None:
                save_png(cells[-1], os.path.join(work, f"look_{frame:02d}.png"))
        if frames is None:
            size = GRID * CELL_PX
            sheet = np.zeros((size, size, 4), dtype=np.float32)
            for index, cell in enumerate(cells):
                row, col = divmod(index, GRID)  # reading order, row 0 at the top (Roblox flipbook order)
                sheet[row * CELL_PX:(row + 1) * CELL_PX, col * CELL_PX:(col + 1) * CELL_PX] = cell
            save_png(sheet, OUT)
            print("saved", OUT)
        return work
    finally:
        if shell:
            mesh = shell.data
            bpy.data.objects.remove(shell)
            bpy.data.meshes.remove(mesh)
        bpy.data.objects.remove(camera)
        bpy.data.cameras.remove(camera_data)
        bpy.data.materials.remove(material)
        bpy.data.scenes.remove(scene)


if __name__ == "__main__":
    main()
