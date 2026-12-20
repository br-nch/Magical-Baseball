"""Preview renders of Blobber for review (not used by the game).

blender -b -P blobber_preview.py    writes art/previews/blobber.png (poses) and
art/previews/blobber_growth.png (three sizes, the club outgrowing the body).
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

V = Vector
TMP = os.path.join(PREVIEWS, "blobber_tmp")


def pose(arm, name, frame):
    arm.animation_data.action = bpy.data.actions[name]
    bpy.context.scene.frame_set(frame)
    bpy.context.view_layer.update()


def floor(radius=1.6):
    b = Builder()
    b.loft([{"c": (0, 0, -0.06), "r": radius}, {"c": (0, 0, -0.002), "r": radius}],
           mat("floor", "6f9440", grain="leather"), 48)
    b.make("Floor")


def glove_on(arm):
    reset_glove = bpy.data.objects.get("Glove")
    glove = reset_glove or P.build_glove()
    P.attach_preview(glove, arm, "glove_socket")
    return glove


def sheet():
    reset()
    bpy.context.scene.render.fps = P.FPS
    arm, mesh, _ = C.build("blobber")
    cam = studio((700, 1000), sky="8a919c")
    bpy.context.scene.eevee.taa_render_samples = 32
    floor()
    os.makedirs(TMP, exist_ok=True)
    glove = P.build_glove()
    shots = [  # name, frame, glove shown, camera, target, lens
        ("idle", 0, True, (0.0, -3.0, 0.9), (0, 0, 0.48), 52),
        ("idle", 0, False, (0.25, -1.25, 0.80), (0.0, -0.1, 0.62), 50),
        ("idle", 0, True, (0.0, 3.0, 0.9), (0, 0, 0.48), 52),
        ("bat_idle", 0, False, (1.9, -2.2, 0.9), (-0.1, -0.15, 0.48), 50),
        ("bat_idle", 0, False, (-2.2, -2.1, 1.0), (-0.1, -0.2, 0.50), 48),
        ("swing", 9, False, (0.2, -3.0, 1.0), (-0.1, -0.3, 0.45), 46),
        ("catch", 8, True, (1.8, -2.4, 0.9), (0, -0.1, 0.48), 50),
        ("throw", 6, True, (2.2, -2.0, 0.9), (0, 0, 0.48), 50),
    ]
    paths = []
    for i, (name, f, gloved, pos, target, lens) in enumerate(shots):
        pose(arm, name, f)
        glove.hide_render = not gloved
        P.attach_preview(glove, arm, "glove_socket")
        path = os.path.join(TMP, f"{i}_{name}_{f}.png")
        shoot(cam, pos, target, path, lens=lens)
        paths.append(path)
    return paths


def growth():
    """Body at 1x, 1.8x and 3x; the club's own stretch grows with the square root on top."""
    reset()
    bpy.context.scene.render.fps = P.FPS
    arm, mesh, _ = C.build("blobber")
    cam = studio((1800, 1000), sky="8a919c")
    bpy.context.scene.eevee.taa_render_samples = 32
    floor(25)
    pose(arm, "bat_idle", 0)
    arm.animation_data.action = None
    sizes = (1.0, 1.8, 3.0)
    for k, (s, x) in enumerate(zip(sizes, (0.0, 1.9, 4.7))):
        a, m = (arm, mesh) if k == 0 else (arm.copy(), mesh.copy())
        if k:
            bpy.context.collection.objects.link(a)
            bpy.context.collection.objects.link(m)
            m.parent = a
            m.modifiers["skin"].object = a
            a.animation_data.action = None
            for pb, src in zip(a.pose.bones, arm.pose.bones):
                pb.matrix_basis = src.matrix_basis.copy()
        a.scale = (s, s, s)
        a.location = (x, 0, 0)
        a.pose.bones["pseudopod"].scale = (1, math.sqrt(s), 1)
        a.pose.bones["mask"].scale = (1 / s, 1 / s, 1 / s)  # the mask never grows
    bpy.context.view_layer.update()
    path = os.path.join(PREVIEWS, "blobber_growth.png")
    shoot(cam, (2.6, -11.5, 2.4), (2.6, 0, 1.35), path, lens=42)


def main():
    paths = sheet()
    import runpy
    sys.argv = ["blender", "--", os.path.join(PREVIEWS, "blobber.png"), "4", *paths]
    reset()
    runpy.run_path(os.path.join(os.path.dirname(__file__), "sheet.py"))
    for p in paths:
        os.remove(p)
    os.rmdir(TMP)
    growth()


if __name__ == "__main__":
    main()
