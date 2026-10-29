"""
Extract frames from a reference video and build a contact sheet, with headless Blender (no ffmpeg).

Usage:
  "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup \
      --python tools/vfx/extract_frames.py -- <video> <out_dir> [--every N] [--max M] [--columns C] [--width W]

Writes <out_dir>/frame_XXXX.png (source frame numbers, 1-based) and <out_dir>/contact_sheet.png
(frames in order, left to right, each labelled only by its position; the frame list is printed).
Runs in a new scene; nothing is saved.
"""

import argparse
import os
import sys

import bpy
import numpy as np


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("video")
    parser.add_argument("out_dir")
    parser.add_argument("--every", type=int, default=4)
    parser.add_argument("--max", type=int, default=24)
    parser.add_argument("--columns", type=int, default=6)
    parser.add_argument("--width", type=int, default=480, help="frame width in the contact sheet")
    return parser.parse_args(argv)


def main():
    args = parse_args()
    video = os.path.abspath(args.video)
    out_dir = os.path.abspath(args.out_dir)
    os.makedirs(out_dir, exist_ok=True)

    scene = bpy.data.scenes.new("extract_frames")
    bpy.context.window.scene = scene if bpy.context.window else scene
    scene.sequence_editor_create()
    strip = scene.sequence_editor.strips.new_movie("ref", video, channel=1, frame_start=1)
    width, height = strip.elements[0].orig_width, strip.elements[0].orig_height
    total = strip.frame_final_duration
    fps = strip.fps
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.frame_start, scene.frame_end = 1, total
    print(f"video {width}x{height}, {total} frames, {fps:.2f} fps")

    frames = list(range(1, total + 1, max(1, args.every)))[: args.max]
    paths = []
    for frame in frames:
        scene.frame_set(frame)
        path = os.path.join(out_dir, f"frame_{frame:04d}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True, scene=scene.name)
        paths.append(path)

    # Contact sheet: each frame scaled to --width, nearest-neighbour (references only, quality not critical).
    cell_w = args.width
    cell_h = round(height * cell_w / width)
    cols = min(args.columns, len(paths))
    rows = (len(paths) + cols - 1) // cols
    sheet = np.zeros((rows * cell_h, cols * cell_w, 4), dtype=np.float32)
    ys = (np.arange(cell_h) * height / cell_h).astype(int)
    xs = (np.arange(cell_w) * width / cell_w).astype(int)
    for index, path in enumerate(paths):
        image = bpy.data.images.load(path)
        pixels = np.array(image.pixels[:], dtype=np.float32).reshape(image.size[1], image.size[0], 4)
        cell = pixels[ys][:, xs]
        row, col = divmod(index, cols)
        top = (rows - 1 - row) * cell_h  # Blender pixel rows start at the bottom
        sheet[top:top + cell_h, col * cell_w:(col + 1) * cell_w] = cell
        bpy.data.images.remove(image)
    out = bpy.data.images.new("contact_sheet", cols * cell_w, rows * cell_h, alpha=True)
    out.pixels[:] = sheet.ravel()
    out.filepath_raw = os.path.join(out_dir, "contact_sheet.png")
    out.file_format = "PNG"
    out.save()
    print("frames:", ", ".join(str(f) for f in frames))
    print("contact sheet:", out.filepath_raw)


main()
