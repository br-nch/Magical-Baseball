"""A character sheet for sign-off: front, face close-up, back, and four poses.

blender -b -P preview.py -- pierrot      writes art/previews/pierrot.png
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy
import numpy as np
from mathutils import Vector

import characters as C
import player as P
from common import PREVIEWS, reset, shoot, studio

V = Vector
kind = sys.argv[sys.argv.index("--") + 1]
TILE = 700
reset()
bpy.context.scene.render.fps = P.FPS
arm, mesh, made = C.build(kind)
bat, glove = P.build_bat(), P.build_glove()
cam = studio((TILE, TILE * 8 // 7), sky="8d97a6")
tmp = os.path.join(PREVIEWS, "_" + kind)


def pose(name, frame, gear):
    arm.animation_data.action = made[name][0]
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()
    bat.hide_render, glove.hide_render = gear != "bat", gear != "glove"
    P.attach_preview(bat, arm, "bat_socket")
    P.attach_preview(glove, arm, "glove_socket")


def around(ang, dist=4.4, h=1.3, lens=62, label=""):
    a = math.radians(ang)
    path = os.path.join(tmp, label + ".png")
    shoot(cam, (dist * math.sin(a), -dist * math.cos(a), h), (0, 0, 0.80), path, lens=lens)
    return path


shots = []
pose("idle", 0, "glove")
shots.append(around(15, label="front"))
shots.append(None)  # the close-up takes two tiles
shots.append(around(180, label="back"))
pose("bat_idle", 0, "bat")
shots.append(around(-40, label="bat_idle"))
pose("pitch", 14, "glove")
shots.append(around(-60, label="pitch_set"))
pose("pitch", 29, "glove")
shots.append(around(-35, label="pitch_release"))
pose("swing", 9, "bat")
shots.append(around(-20, label="swing"))

# Face close-up, two tiles wide.
pose("idle", 0, "glove")
bpy.context.scene.render.resolution_x = TILE * 2
head = arm.matrix_world @ arm.pose.bones["head"].head
close = os.path.join(tmp, "close.png")
shoot(cam, (head.x + 0.35, head.y - 1.9, head.z + 0.22), (head.x, head.y, head.z + 0.16), close, lens=60)


def load(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    return np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)


th = TILE * 8 // 7
sheet = np.ones((2 * th, 4 * TILE, 4), dtype=np.float32)
layout = [(0, 0, shots[0]), (0, 1, close), (0, 3, shots[2]), (1, 0, shots[3]),
          (1, 1, shots[4]), (1, 2, shots[5]), (1, 3, shots[6])]
for r, c, path in layout:
    px = load(path)
    h, w = px.shape[:2]
    y = (1 - r) * th  # Blender images start at the bottom
    sheet[y:y + h, c * TILE:c * TILE + w] = px
img = bpy.data.images.new("sheet", 4 * TILE, 2 * th, alpha=True)
img.pixels = sheet.ravel()
img.filepath_raw = os.path.join(PREVIEWS, f"{kind}.png")
img.file_format = "PNG"
img.save()
for name in os.listdir(tmp):
    os.remove(os.path.join(tmp, name))
os.rmdir(tmp)
print("SHEET", img.filepath_raw)
