"""Stand the three test characters on the sandlot for judging.

blender -b -P lineup.py -- path/to/sandlot.glb
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Matrix, Vector

import characters as C
import player as P
from common import PREVIEWS, reset, shoot, studio

V = Vector
field = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
reset()
bpy.context.scene.render.fps = P.FPS
bpy.ops.import_scene.gltf(filepath=field)
bpy.context.view_layer.update()

# Stand on the infield grass, facing home plate (which is at the origin).
SPOT = {"hedgehog": -1.55, "stilts": 0.0, "gremlin": 1.55}
ROW = 8.0
cast = {}
for kind, x in SPOT.items():
    arm, mesh, made = C.build(kind)
    arm.name = kind
    arm.location = (x, ROW, 0.02)
    gear = P.build_glove()
    cast[kind] = (arm, mesh, made, gear)

cam = studio((1600, 1100), sky="b9d3e8")

def pose(kind, name, frame):
    arm, mesh, made, gear = cast[kind]
    arm.animation_data.action = made[name][0]
    bpy.context.scene.frame_set(0)
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()
    # Freeze this pose so the next character can sit on a different frame.
    basis = {pb.name: pb.matrix_basis.copy() for pb in arm.pose.bones}
    arm.animation_data.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis = basis[pb.name]
    bpy.context.view_layer.update()
    if gear:
        P.attach_preview(gear, arm, "glove_socket")


def take(label, poses, pos, target, lens):
    for kind, (name, frame) in poses.items():
        pose(kind, name, frame)
    shoot(cam, pos, target, os.path.join(PREVIEWS, f"lineup_{label}.png"), lens=lens)


IDLE = {"hedgehog": ("idle", 0), "stilts": ("idle", 0), "gremlin": ("idle", 0)}
take("close", IDLE, (0.0, ROW - 4.3, 1.35), (0.0, ROW, 0.85), 34)
take("standing", IDLE, (1.2, ROW - 9.6, 2.3), (0, ROW, 1.55), 50)
take("action", {"hedgehog": ("run", 0), "stilts": ("throw", 6), "gremlin": ("tongue", 10)},
     (4.8, ROW - 8.2, 2.6), (0, ROW - 0.4, 1.4), 48)
take("distance", IDLE, (0, -5.5, 4.2), (0, ROW + 4, 0.8), 40)

# The gremlin with the standard bat, for checking the grip.
bat = P.build_bat()
cast["gremlin"][3].hide_render = True
for label, name, frame in (("stance", "bat_idle", 0), ("contact", "swing", 9)):
    pose("gremlin", name, frame)
    P.attach_preview(bat, cast["gremlin"][0], "bat_socket")
    x = SPOT["gremlin"]
    shoot(cam, (x + 0.9, ROW - 3.0, 1.2), (x, ROW, 0.6), os.path.join(PREVIEWS, f"gremlin_{label}.png"), lens=45)
