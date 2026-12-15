"""Render a character preview sheet (turnaround, face close-up and poses).

blender -b -P preview.py -- barge art/previews/barge.png
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy
from PIL import Image

import characters as C
import player as P
from common import reset, shoot, studio

kind, out = sys.argv[sys.argv.index("--") + 1:][:2]
out = os.path.abspath(out)
tmp = os.path.join(os.path.dirname(out), f"_{kind}_tiles")
os.makedirs(tmp, exist_ok=True)

reset()
bpy.context.scene.render.fps = P.FPS
arm, mesh, made = C.build(kind)
bat, glove = P.build_bat(), P.build_glove()
cam = studio((700, 800), sky="8a95a8")
bpy.context.scene.eevee.taa_render_samples = 8
bpy.context.scene.render.image_settings.file_format = "PNG"
top = max(v.co.z for v in mesh.data.vertices)
mid = top * 0.5 + 0.05
dist = max(4.2, top * 2.6)


def play(name, f):
    arm.animation_data.action = made[name][0]
    bpy.context.scene.frame_set(0)
    bpy.context.scene.frame_set(f)
    bpy.context.view_layer.update()


def prop(show_bat):
    bat.hide_render, glove.hide_render = not show_bat, show_bat
    P.attach_preview(bat, arm, "bat_socket")
    P.attach_preview(glove, arm, "glove_socket")


tiles = []


def tile(name, pos, target, lens):
    path = os.path.join(tmp, name + ".png")
    shoot(cam, pos, target, path, lens=lens)
    tiles.append(path)


def around(deg, d=dist, h=None):
    a = math.radians(deg)
    return (d * math.sin(a), -d * math.cos(a), h or mid + 0.2)


play("idle", 0)
prop(False)
tile("front", around(0), (0, 0, mid), 62)
tile("quarter", around(35), (0, 0, mid), 62)
tile("side", around(90), (0, 0, mid), 62)
tile("back", around(180), (0, 0, mid), 62)
tile("face", (0.0, -1.25, 1.30), (0, 0, 1.25), 62)
tile("face_q", (0.9, -1.0, 1.30), (0, 0, 1.25), 62)
for name, f in (("bat_idle", 0), ("swing", 5), ("swing", 9), ("swing", 15)):
    play(name, f)
    prop(True)
    tile(f"{name}_{f}", (2.4 * dist / 4.2, -dist * 0.93, mid + 0.35), (0, 0, mid), 62)
play("catch", 8)
prop(False)
tile("catch", (2.0 * dist / 4.2, -dist * 0.93, mid + 0.35), (0, 0, mid), 62)

cols = 4
imgs = [Image.open(p).convert("RGB") for p in tiles]
w, h = imgs[0].size
rows = (len(imgs) + cols - 1) // cols
sheet = Image.new("RGB", (cols * w, rows * h))
for i, im in enumerate(imgs):
    sheet.paste(im, ((i % cols) * w, (i // cols) * h))
sheet.save(out)
for p in tiles:
    os.remove(p)
os.rmdir(tmp)
