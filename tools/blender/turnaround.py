"""Turnaround and pose renders of one character, for review.

blender -b -P turnaround.py -- grok [outdir] [--quick]
Writes <outdir>/<kind>_<shot>.png (default art/previews/<kind>/). The bat goes on
bat_socket in batting poses; a ball is shown where the game draws a held ball
(0.07 m past the right wrist, or the model's HOLD, along the forearm for a RIGID launcher) in throwing poses.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy
from mathutils import Vector

import characters as C
import player as P
from common import PREVIEWS, Builder, mat, reset, shoot, studio

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["grok"]
quick = "--quick" in args  # small and fast, for checking
args = [a for a in args if a != "--quick"]
kind = args[0]
out = args[1] if len(args) > 1 else os.path.join(PREVIEWS, kind)
os.makedirs(out, exist_ok=True)

reset()
bpy.context.scene.render.fps = P.FPS
arm, body, made = C.build(kind)
bat = P.build_bat()
ball = P.build_ball()
cam = studio((450, 500) if quick else (900, 1000), sky="8a93a3")
if quick:
    bpy.context.scene.eevee.taa_render_samples = 4
floor = Builder()
floor.loft([{"c": (0, 0, -0.06), "r": 1.6}, {"c": (0, 0, 0), "r": 1.6}], mat("floor", "6f9440", grain="leather"), 48)
floor.make("Floor", smooth=False)


def pose(name, f, gear):
    P.play(arm, made, name, f)
    bat.hide_render = gear != "bat"
    ball.hide_render = gear != "ball"
    P.attach_preview(bat, arm, "bat_socket")
    hand = arm.pose.bones["hand.R"]
    along = hand.head - arm.pose.bones["forearm.R"].head if rigid else hand.tail - hand.head
    tip = arm.matrix_world @ (hand.head + along.normalized() * reach)
    ball.location = tip


reach = getattr(getattr(C, kind, None), "HOLD", 0.07)  # where the game draws a held ball
rigid = getattr(getattr(C, kind, None), "RIGID", False)  # a launcher forearm: along the forearm
T = (0, 0, 0.85)
for label, ang in (("front", 0), ("quarter", 35), ("side", 90), ("back", 180), ("quarter_r", -40)):
    pose("idle", 0, "ball")
    a = math.radians(ang)
    shoot(cam, (4.4 * math.sin(a), -4.4 * math.cos(a), 1.4), T, os.path.join(out, f"turn_{label}.png"), lens=62)
pose("idle", 0, "none")
shoot(cam, (0.55, -1.7, 1.45), (0, 0, 1.27), os.path.join(out, "face.png"), lens=70)
for name, f, gear in (("bat_idle", 0, "bat"), ("swing", 5, "bat"), ("swing", 9, "bat"), ("swing", 15, "bat"),
                      ("throw", 8, "ball"), ("throw", 12, "ball"), ("catch", 8, "none"), ("run", 4, "none")):
    pose(name, f, gear)
    shoot(cam, (2.2, -4.0, 1.5), T, os.path.join(out, f"{name}_{f:02d}.png"), lens=58)
for f in (8, 12):  # the launcher from his right side, aiming and in recoil
    pose("throw", f, "ball")
    shoot(cam, (-4.2, -1.2, 1.3), T, os.path.join(out, f"throw_side_{f:02d}.png"), lens=58)
print("PREVIEWS", out)
