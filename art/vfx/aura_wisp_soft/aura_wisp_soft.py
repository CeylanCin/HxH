"""
Ten beginner aura wisp: a 4x4 flipbook (1024x1024 PNG, 256 px cells) of white smoke with curly,
domain-warped edges, rendered on a transparent background. Cell 0 is a compact dense puff; later
cells grow, break up and thin out, so a particle playing the flipbook once over its life (Roblox
FlipbookMode OneShot) dissipates in place instead of flying away as a trail.

Run inside Blender (MCP execute_blender_code: exec(open(path).read())) or headless:
  blender -b --python art/vfx/aura_wisp_soft/aura_wisp_soft.py
It builds its own scene "AuraWispLab", renders, saves the PNG next to this file, then deletes the
scene, so the open .blend is left as it was (nothing is saved to it).
"""

import os
import bpy

OUT_DIR = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"C:\Users\Ceyla\Documents\HxH\art\vfx\aura_wisp_soft"
OUT = os.path.join(OUT_DIR, "aura_wisp_soft_4x4.png")
GRID = 4
CELL_PX = 256
SEED = 7.3          # moves every cell through the same noise field
WARP = 0.55         # how much the edge is pushed around by the noise (curliness)
STRETCH_Y = 0.75    # < 1 stretches the wisps upward
START_RADIUS = 0.42 # mask radius of cell 0 (cell space -1..1)
GROW = 0.40         # extra radius by the last cell
FADE = 0.65         # density lost by the last cell


def build():
    previous = bpy.context.window.scene if bpy.context.window else bpy.context.scene
    scene = bpy.data.scenes.new("AuraWispLab")
    try:
        scene.render.engine = "BLENDER_EEVEE"
    except TypeError:
        scene.render.engine = "CYCLES"
    scene.render.resolution_x = GRID * CELL_PX
    scene.render.resolution_y = GRID * CELL_PX
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    try:
        scene.view_settings.view_transform = "Standard"
    except TypeError:
        pass
    scene.view_settings.look = "None"

    material = bpy.data.materials.new("AuraWispMat")
    material.use_nodes = True
    try:
        material.surface_render_method = "BLENDED"
    except AttributeError:
        material.blend_method = "BLEND"
    nt = material.node_tree
    nodes, links = nt.nodes, nt.links
    for node in list(nodes):
        nodes.remove(node)

    def node(kind, **props):
        n = nodes.new(kind)
        for key, value in props.items():
            setattr(n, key, value)
        return n

    def math(op, a=None, b=None):
        n = node("ShaderNodeMath", operation=op)
        for index, value in enumerate((a, b)):
            if value is None:
                continue
            if isinstance(value, (int, float)):
                n.inputs[index].default_value = value
            else:
                links.new(value, n.inputs[index])
        return n.outputs[0]

    coords = node("ShaderNodeTexCoord").outputs["Generated"]
    centred = node("ShaderNodeVectorMath", operation="MULTIPLY_ADD")
    links.new(coords, centred.inputs[0])
    centred.inputs[1].default_value = (2.0, 2.0 * STRETCH_Y, 0.0)
    centred.inputs[2].default_value = (-1.0, -1.0 * STRETCH_Y, 0.0)
    p = centred.outputs[0]

    cell = node("ShaderNodeAttribute", attribute_type="OBJECT", attribute_name="cell").outputs["Fac"]
    t = math("DIVIDE", cell, GRID * GRID - 1)
    w = math("ADD", math("MULTIPLY", t, 1.3), SEED)

    def noise(vector, scale, detail, roughness, distortion):
        n = node("ShaderNodeTexNoise", noise_dimensions="4D")
        links.new(vector, n.inputs["Vector"])
        links.new(w, n.inputs["W"])
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = roughness
        n.inputs["Distortion"].default_value = distortion
        return n

    # Domain warp: the edge of the puff is pushed by a low-frequency noise colour, which gives curls.
    warpNoise = noise(p, 2.2, 3.0, 0.5, 0.6)
    offset = node("ShaderNodeVectorMath", operation="MULTIPLY_ADD")
    links.new(warpNoise.outputs["Color"], offset.inputs[0])
    offset.inputs[1].default_value = (2 * WARP, 2 * WARP, 0)
    offset.inputs[2].default_value = (-WARP, -WARP, 0)
    warped = node("ShaderNodeVectorMath", operation="ADD")
    links.new(p, warped.inputs[0])
    links.new(offset.outputs[0], warped.inputs[1])
    q = warped.outputs[0]

    length = node("ShaderNodeVectorMath", operation="LENGTH")
    links.new(q, length.inputs[0])
    r = length.outputs["Value"]
    radius = math("ADD", math("MULTIPLY", t, GROW), START_RADIUS)
    inner = math("MULTIPLY", radius, 0.25)
    mask = node("ShaderNodeMapRange", data_type="FLOAT", interpolation_type="SMOOTHSTEP")
    links.new(r, mask.inputs[0])
    links.new(radius, mask.inputs[1])
    links.new(inner, mask.inputs[2])
    mask.inputs[3].default_value = 0.0
    mask.inputs[4].default_value = 1.0

    # Fine wispy detail inside the puff, sharpened into strands.
    detail = noise(q, 5.5, 12.0, 0.62, 0.35)
    strands = node("ShaderNodeMapRange", data_type="FLOAT", interpolation_type="SMOOTHSTEP")
    links.new(detail.outputs["Fac"], strands.inputs[0])
    strands.inputs[1].default_value = 0.38
    strands.inputs[2].default_value = 0.72
    strands.inputs[3].default_value = 0.0
    strands.inputs[4].default_value = 1.0

    life = math("SUBTRACT", 1.0, math("MULTIPLY", t, FADE))
    density = math("MULTIPLY", math("MULTIPLY", mask.outputs[0], strands.outputs[0]), life)
    density = math("MINIMUM", math("MULTIPLY", density, 1.35), 1.0)

    emission = node("ShaderNodeEmission")
    emission.inputs["Color"].default_value = (1, 1, 1, 1)
    emission.inputs["Strength"].default_value = 1.0
    transparent = node("ShaderNodeBsdfTransparent")
    mix = node("ShaderNodeMixShader")
    links.new(density, mix.inputs[0])
    links.new(transparent.outputs[0], mix.inputs[1])
    links.new(emission.outputs[0], mix.inputs[2])
    output = node("ShaderNodeOutputMaterial")
    links.new(mix.outputs[0], output.inputs["Surface"])

    # Cells in reading order (row 0 at the top), as Roblox plays a Grid4x4 flipbook.
    mesh = bpy.data.meshes.new("AuraWispCell")
    mesh.from_pydata([(-0.5, -0.5, 0), (0.5, -0.5, 0), (0.5, 0.5, 0), (-0.5, 0.5, 0)], [], [(0, 1, 2, 3)])
    mesh.materials.append(material)
    for index in range(GRID * GRID):
        column, row = index % GRID, index // GRID
        obj = bpy.data.objects.new("AuraWispCell%02d" % index, mesh)
        obj.location = (column - (GRID - 1) / 2, (GRID - 1) / 2 - row, 0)
        obj["cell"] = float(index)
        scene.collection.objects.link(obj)

    camera = bpy.data.objects.new("AuraWispCam", bpy.data.cameras.new("AuraWispCam"))
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = GRID
    camera.location = (0, 0, 5)
    scene.collection.objects.link(camera)
    scene.camera = camera
    return scene, previous, material, mesh


def render():
    scene, previous, material, mesh = build()
    scene.render.filepath = OUT
    window = bpy.context.window
    if window:
        window.scene = scene
    try:
        bpy.ops.render.render(write_still=True, scene=scene.name)
    finally:
        if window and previous:
            window.scene = previous
        cameras = [obj.data for obj in scene.objects if obj.type == "CAMERA"]
        for obj in list(scene.objects):
            bpy.data.objects.remove(obj)
        bpy.data.scenes.remove(scene)
        bpy.data.meshes.remove(mesh)
        bpy.data.materials.remove(material)
        for camera in cameras:
            bpy.data.cameras.remove(camera)
    whiten()
    print("saved", OUT)


# The render keeps darkened colour under partial alpha; Roblox tints particles from white, so the
# colour channels are set to pure white and only the alpha (the smoke shape) is kept.
def whiten():
    import numpy
    image = bpy.data.images.load(OUT, check_existing=False)
    try:
        pixels = numpy.empty(len(image.pixels), dtype=numpy.float32)
        image.pixels.foreach_get(pixels)
        rgba = pixels.reshape(-1, 4)
        rgba[:, :3] = 1.0
        image.pixels.foreach_set(pixels)
        image.filepath_raw = OUT
        image.file_format = "PNG"
        image.save()
    finally:
        bpy.data.images.remove(image)


render()
