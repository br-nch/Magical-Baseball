"""Tile preview renders into one sheet.

blender -b -P sheet.py -- out.png columns in1.png in2.png ...
"""
import os
import sys

import bpy
import numpy as np

out, cols, *paths = sys.argv[sys.argv.index("--") + 1:]
out, paths = os.path.abspath(out), [os.path.abspath(p) for p in paths]
cols = int(cols)
tiles = []
for p in paths:
    img = bpy.data.images.load(p)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    tiles.append(px)
h, w = tiles[0].shape[:2]
rows = (len(tiles) + cols - 1) // cols
sheet = np.ones((rows * h, cols * w, 4), dtype=np.float32)
for i, t in enumerate(tiles):
    r, c = divmod(i, cols)
    y = (rows - 1 - r) * h  # Blender images start at the bottom
    sheet[y:y + h, c * w:(c + 1) * w] = t
res = bpy.data.images.new("sheet", cols * w, rows * h, alpha=True)
res.pixels = sheet.ravel()
res.filepath_raw = out
res.file_format = "PNG"
res.save()
