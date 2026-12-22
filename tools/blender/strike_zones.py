"""Measures each batter's rulebook strike zone from the batting stance.

Top: midway between the top of the shoulders and the top of the pants.
Bottom: the hollow just under the kneecap. Width: home plate.
blender -b -P strike_zones.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bpy

import characters as C
import player as P
from common import MODELS, reset

PLATE = 0.432  # 17 inches
# (shoulder thickness above the joint, waist height above the hip joint)
BODY = {"player": (0.07, 0.08), "stilts": (0.07, 0.08), "hedgehog": (0.05, 0.08), "gremlin": (0.07, 0.08), "triple_t": (0.07, 0.08), "entity": (0.06, 0.10), "butterfingers": (0.07, 0.08), "tratchuar": (0.06, 0.10), "seamus": (0.07, 0.08), "occasius": (0.08, 0.10), "ghost": (0.07, 0.08), "goose": (0.03, 0.04), "sterling": (0.07, 0.08), "wilbur": (0.07, 0.08), "home_run": (0.07, 0.08), "pierrot": (0.07, 0.08), "barge": (0.07, 0.08), "grok": (0.09, 0.06), "blobber": (0.07, 0.08)}

zones = {}
for kind, (shoulder, waist) in BODY.items():
    reset()
    if kind == "player":
        arm = P.build_armature()
        made = P.animate(arm)
    else:
        arm, _, made = C.build(kind)
    arm.animation_data.action = made["bat_idle"][0]
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()

    def height(bone):
        return arm.pose.bones[bone].head.z

    shoulders = (height("upper_arm.L") + height("upper_arm.R")) / 2 + shoulder
    pants = height("hips") + waist
    knees = (height("shin.L") + height("shin.R")) / 2
    zones[kind] = {"bottom": round(knees - 0.04, 2), "top": round((shoulders + pants) / 2, 2)}

with open(os.path.join(MODELS, "strike_zones.json"), "w") as f:
    json.dump({"units": "metres above the batter's feet", "width": PLATE, "batters": zones}, f, indent=2)
    f.write("\n")
