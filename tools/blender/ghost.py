"""The Ghost: an old-timey ballplayer who only ever shows up in black and white.

characters.py builds him (ghost.glb) on the player's own skeleton, plus his own
grey bat (ghost_bat.glb) and tiny flat glove (ghost_glove.glb). Every colour is
grey, with film grain painted into each texture, so nothing takes team colours.
Flicker and choppy playback belong to the game.
"""
import math
import random

import bpy
from mathutils import Vector

import player as P
from common import Builder, mat
from seamus import Canvas

V = Vector
FLANNEL, PIN, INK = (196, 194, 190), (150, 148, 146), (34, 33, 32)
FACE_X, FACE_Z = (-0.225, 0.225), (1.07, 1.415)


def _film(px, w, h, seed, strength=0.10):
    """Newsreel grain: speckle, the odd bright fleck and a hairline scratch."""
    rnd = random.Random(seed)
    out = []
    scratch = rnd.randrange(w)
    for y in range(h):
        for x in range(w):
            g = px(x, y)
            k = 1 + rnd.uniform(-strength, strength)
            if rnd.random() < 0.004:
                k = 1.35
            if x == scratch and rnd.random() < 0.7:
                k *= 1.18
            out.extend((min(g[0] * k / 255, 1), min(g[1] * k / 255, 1), min(g[2] * k / 255, 1), 1.0))
    return out


def _image(name, w, h, px, seed, repeat=True):
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels = _film(px, w, h, seed)
    img.pack()
    m = mat(name, "ffffff", image=img)
    if repeat:
        for node in m.node_tree.nodes:
            if node.type == "TEX_IMAGE":
                node.extension = "REPEAT"
    return m


def grey(name, v):
    """A flat grey cloth or leather, with film grain (box mapped, 5 tiles a metre)."""
    return _image(name, 32, 32, lambda x, y: (v, v, v), name)


def stripes(name, dark, light):
    """Horizontal stripes for the pillbox cap: eight to a tile, 2.5 cm each."""
    return _image(name, 16, 64, lambda x, y: (light,) * 3 if (y // 4) % 2 else (dark,) * 3, name)


def canvas_material(c, name):
    return _image(name, c.w, c.h, lambda x, y: c.px[y][x], name, repeat=False)


def pinstripes(c):
    for i in range(-8, 9):
        x = i * 0.034
        for j in range(c.h):
            col = int((x - c.x0) * c.ppm)
            if 0 <= col < c.w:
                c.px[j][col] = PIN


def jersey_front():
    c = Canvas(-0.26, 0.26, 0.70, 1.06, 300, FLANNEL)
    pinstripes(c)
    # The lace-up collar: a dark slit, criss-crossed with laces.
    c.stroke([(0, 0.93), (0, 1.045)], 3.2, (70, 68, 66))
    for k in range(5):
        z = 0.94 + k * 0.022
        c.stroke([(-0.016, z), (0.016, z + 0.016)], 1.3, (236, 234, 228))
        c.stroke([(0.016, z), (-0.016, z + 0.016)], 1.3, (236, 234, 228))
        for s in (1, -1):
            c.dot(s * 0.018, z, 1.6, INK)
    c.stroke([(-0.016, 1.04), (-0.03, 1.00)], 1.2, (236, 234, 228))  # loose ends
    c.stroke([(0.016, 1.04), (0.034, 1.01)], 1.2, (236, 234, 228))
    c.stroke([(-0.095, 1.052), (0, 1.030), (0.095, 1.052)], 3.0, (110, 108, 106))  # collar edge
    for z in (0.75, 0.81, 0.87):
        c.dot(0.0, z, 2.2, (90, 88, 86))
    c.stroke([(0, 0.70), (0, 0.925)], 1.0, (150, 148, 146))
    return c


def jersey_back():
    c = Canvas(-0.26, 0.26, 0.70, 1.06, 300, FLANNEL)
    pinstripes(c)
    return c


def face_image():
    """Gaunt and grey: hollow cheeks, sleepy eyes and a thin pencil mustache."""
    w, h = 48, 40
    skin, ink = (176, 176, 174), (30, 30, 30)
    px = [[skin] * w for _ in range(h)]  # row 0 is the top

    def mix(a, b, t):
        return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))

    def rect(x0, y0, x1, y1, c, t=1.0, mirrored=False):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                for xx in ((x, w - 1 - x) if mirrored else (x,)):
                    px[y][xx] = mix(px[y][xx], c, t)

    for y in range(h):
        for x in range(w):
            side = (abs(x - 23.5) / 23.5) ** 3
            top = max(0, (12 - y) / 12)
            px[y][x] = mix(px[y][x], (82, 82, 82), min(0.55 * side + 0.45 * top, 0.7))
    rect(22, 13, 25, 24, (206, 206, 204), 0.6)
    rect(8, 22, 15, 30, (110, 110, 110), 0.45, True)    # hollow cheeks
    rect(11, 12, 20, 17, (96, 96, 96), 0.55, True)      # deep eye sockets
    rect(11, 10, 20, 11, (54, 54, 54), 1.0, True)       # flat brows
    rect(13, 16, 20, 19, (222, 222, 218), 1.0, True)    # eyes, half shut
    rect(12, 15, 20, 16, ink, 1.0, True)
    rect(16, 17, 18, 19, (70, 70, 70), 1.0, True)
    rect(17, 18, 17, 19, ink, 1.0, True)
    rect(16, 17, 16, 17, (250, 250, 250))
    rect(31, 17, 31, 17, (250, 250, 250))
    rect(13, 20, 19, 20, (120, 120, 120), 0.6, True)    # bags under them
    rect(17, 28, 30, 28, (40, 40, 40))                  # pencil mustache
    rect(15, 29, 17, 29, (40, 40, 40), 0.8)
    rect(30, 29, 32, 29, (40, 40, 40), 0.8)
    rect(19, 31, 28, 31, (72, 66, 66))                  # a thin, unimpressed mouth
    rect(20, 32, 27, 32, (150, 150, 150), 0.6)
    img = bpy.data.images.new("ghost_face", w, h, alpha=True)
    flat = _film(lambda x, y: px[h - 1 - y][x], w, h, "face", 0.06)
    img.pixels = flat
    img.pack()
    return img


def head(b, skin, skin_dark, hair, cap, cap_top):
    """The house head, a touch narrower, under a striped pillbox cap."""
    w = {"head": 1}
    rings = ((1.070, 0.090, -0.185, 0.068), (1.125, 0.185, -0.228, 0.170),
             (1.250, 0.228, -0.232, 0.220), (1.400, 0.222, -0.232, 0.225),
             (1.450, 0.155, -0.160, 0.165), (1.480, 0.080, -0.078, 0.098))
    loops = []
    for z, half, front, back in rings:
        ridge = 0.026 * min(half / 0.235, 1)
        sweep = 0.056 * min(half / 0.235, 1)
        loops.append([b.vert(p, w) for p in (
            (0, front - ridge, z), (half * 0.86, front + sweep, z), (half, front * 0.3, z),
            (half * 0.68, back * 0.92, z), (-half * 0.68, back * 0.92, z),
            (-half, front * 0.3, z), (-half * 0.86, front + sweep, z))])
    face_polys = []
    for i, (low, high) in enumerate(zip(loops, loops[1:])):
        for k in range(7):
            j = (k + 1) % 7
            if i < 3 and k in (0, 6):
                face_polys.append(len(b.faces))
            b.face((low[k], low[j], high[j], high[k]), skin)
    b.face(list(reversed(loops[0])), skin)
    b.face(loops[-1], skin)
    saved = P.FACE_X, P.FACE_Z, P.face_image
    P.FACE_X, P.FACE_Z, P.face_image = FACE_X, FACE_Z, face_image
    P.paint_face(b, face_polys)
    P.FACE_X, P.FACE_Z, P.face_image = saved
    bpy.data.materials["Face"].name = "GhostFace"
    for s in (1, -1):
        b.ball((s * 0.245, 0.012, 1.245), (0.032, 0.052, 0.070), skin, 12, 8, w)
        b.ball((s * 0.215, -0.030, 1.305), (0.026, 0.050, 0.070), hair, 10, 7, w)
    top, tip = (0, -0.254, 1.268), (0, -0.322, 1.205)
    left, right, under = (0.040, -0.250, 1.200), (-0.040, -0.250, 1.200), (0, -0.254, 1.188)
    for tri in ((top, tip, left), (top, right, tip), (left, tip, under), (tip, right, under)):
        b.poly(tri, skin_dark, w)
    b.ball((0, 0.070, 1.290), (0.230, 0.175, 0.170), hair, 20, 12, w)  # slicked hair
    # Pillbox: straight striped sides, a flat top and a short brim.
    b.loft([
        {"c": (0, -0.002, 1.380), "r": (0.262, 0.282), "w": w},
        {"c": (0, -0.002, 1.530), "r": (0.262, 0.282), "w": w},
        {"c": (0, -0.002, 1.531), "r": (0.020, 0.020), "w": w, "m": cap_top},
    ], cap, segments=16, power=1.1)
    y0, y1 = -0.262, -0.370
    lid = [(-0.200, y0, 1.410), (0.200, y0, 1.410), (0.150, y1, 1.392), (-0.150, y1, 1.392)]
    under = [(x, y, z - 0.018) for x, y, z in lid]
    b.poly(lid[::-1], cap_top, w)
    b.poly(under, cap_top, w)
    for i in range(4):
        j = (i + 1) % 4
        b.poly((lid[i], lid[j], under[j], under[i]), cap_top, w)


def mesh():
    skin = grey("GhostSkin", 170)
    skin_dark = grey("GhostSkinDark", 132)
    flannel = grey("GhostFlannel", 196)
    trim = grey("GhostTrim", 104)
    belt = grey("GhostBelt", 58)
    sock = grey("GhostSock", 72)
    shoe = grey("GhostShoe", 40)
    hair = grey("GhostHair", 54)
    cap = stripes("GhostCap", 70, 206)
    cap_top = grey("GhostCapTop", 74)

    b = Builder()
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    torso = len(b.faces)
    b.loft([  # wiry, in a baggy shirt
        {"c": (0, 0, 0.50), "r": (0.122, 0.090), "w": hw},
        {"c": (0, 0, 0.56), "r": (0.178, 0.130), "w": hw},
        {"c": (0, 0, 0.665), "r": (0.170, 0.126), "w": hw},
        {"c": (0, -0.004, 0.71), "r": (0.172, 0.130), "w": {"hips": .5, "spine": .5}, "m": belt},
        {"c": (0, -0.006, 0.79), "r": (0.186, 0.140), "w": sw},
        {"c": (0, -0.004, 0.945), "r": (0.228, 0.136), "w": cw},
        {"c": (0, 0, 1.020), "r": (0.192, 0.112), "w": cw},
        {"c": (0, 0, 1.050), "r": (0.088, 0.080), "w": cw, "m": trim},
        {"c": (0, 0, 1.085), "r": (0.076, 0.070), "w": {"head": .7, "chest": .3}, "m": skin},
    ], flannel, segments=18, power=0.9)

    def facing(faces, sign):
        out = []
        for f in faces:
            pts = [b.verts[v] for v in b.faces[f]]
            n = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
            if b.face_mats[f] == b._mi(flannel) and n.y * sign > 0.35 and min(p.z for p in pts) > 0.70:
                out.append(f)
        return out

    body = range(torso, len(b.faces))
    front, back = facing(body, -1), facing(body, 1)
    art = jersey_front()
    art.apply(b, front, canvas_material(art, "GhostShirtFront"))
    art = jersey_back()
    art.apply(b, back, canvas_material(art, "GhostShirtBack"), mirror=True)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        b.loft([  # baggy elbow-length sleeve, then a thin bare forearm
            {"c": sh - d1 * 0.10, "r": 0.048, "w": {"chest": .8, ua: .2}},
            {"c": sh - d1 * 0.035, "r": 0.078, "w": {"chest": .4, ua: .6}},
            {"c": sh + d1 * 0.06, "r": 0.084, "w": {ua: 1}},
            {"c": el - d1 * 0.02, "r": 0.080, "w": {ua: .6, fa: .4}},
            {"c": el + d2 * 0.02, "r": 0.078, "w": {ua: .4, fa: .6}},
            {"c": el + d2 * 0.025, "r": 0.044, "w": {fa: 1}, "m": skin},
            {"c": el + d2 * 0.12, "r": 0.050, "w": {fa: 1}, "m": skin},
            {"c": wr - d2 * 0.015, "r": 0.038, "w": {fa: .7, ha: .3}, "m": skin},
            {"c": wr + d2 * 0.02, "r": 0.038, "w": {ha: 1}, "m": skin},
        ], flannel, segments=12)
        rot = d2.to_track_quat("Z", "Y").to_matrix()
        pc = P.palm(s)
        b.ball(pc, (0.064, 0.072, 0.070), skin, 12, 8, {ha: 1}, rot, power=0.85)
        b.ball(pc + V((-s * 0.033, -0.058, 0.012)), (0.028, 0.032, 0.040), skin, 10, 7, {ha: 1}, rot)

        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.loft([  # baggy knickers gathered under the knee, long dark socks
            {"c": hp + V((0, 0, 0.03)), "r": 0.085, "w": {"hips": .6, th: .4}},
            {"c": hp.lerp(kn, 0.35), "r": 0.104, "w": {th: 1}},
            {"c": hp.lerp(kn, 0.85), "r": 0.100, "w": {th: .8, sn: .2}},
            {"c": kn + V((0, 0, -0.03)), "r": 0.088, "w": {th: .4, sn: .6}},
            {"c": kn + V((0, 0, -0.05)), "r": 0.054, "w": {sn: 1}},
            {"c": kn.lerp(an, 0.30), "r": 0.056, "w": {sn: 1}, "m": sock},
            {"c": kn.lerp(an, 0.42), "r": 0.054, "w": {sn: 1}, "m": trim},
            {"c": kn.lerp(an, 0.50), "r": 0.052, "w": {sn: 1}, "m": sock},
            {"c": an, "r": 0.040, "w": {sn: .5, ft: .5}, "m": sock},
        ], flannel, segments=12)
        fx = s * 0.140
        b.ball((fx, -0.055, 0.066), (0.078, 0.140, 0.066), shoe, 16, 10, {ft: 1}, power=0.85)
        b.ball((fx, -0.065, 0.020), (0.084, 0.156, 0.020), belt, 16, 6, {ft: 1}, power=0.8)

    head(b, skin, skin_dark, hair, cap, cap_top)
    pivot = V((0, 0, 1.06))
    for i, w in enumerate(b.weights):
        if w == {"head": 1}:
            b.verts[i] = pivot + (b.verts[i] - pivot) * 0.82
    return b.make("Ghost", smooth=False)


def bat():
    """The standard bat, in grey."""
    grey("BatWood", 150)
    grey("BatWrap", 60)
    return P.build_bat()


def glove():
    """A tiny, flat, fingered pancake of a glove. Worn like the standard one:
    fingers along +Z, the pocket facing -Y."""
    leather = grey("GhostGlove", 96)
    seam = grey("GhostGloveSeam", 62)
    b = Builder()
    b.ball((0, -0.060, 0.040), (0.098, 0.030, 0.096), leather, 16, 8, power=0.8)
    b.ball((0, -0.004, -0.005), (0.078, 0.080, 0.080), leather, 12, 8)
    for x, top in ((-0.054, 0.150), (-0.018, 0.166), (0.020, 0.162), (0.056, 0.140)):
        b.loft([{"c": (x, -0.060, 0.09), "r": (0.020, 0.016)},
                {"c": (x * 1.05, -0.062, top), "r": (0.019, 0.014)},
                {"c": (x * 1.05, -0.064, top + 0.012), "r": 0.006}], leather, segments=8)
    b.loft([{"c": (-0.075, -0.060, 0.0), "r": (0.024, 0.018)}, {"c": (-0.118, -0.062, 0.070), "r": (0.020, 0.015)},
            {"c": (-0.122, -0.064, 0.090), "r": 0.006}], leather, segments=8)
    b.ball((0, -0.088, 0.042), (0.050, 0.006, 0.050), seam, 12, 6)
    return b.make("GhostGlove")
