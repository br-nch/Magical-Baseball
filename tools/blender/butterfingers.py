"""Butterfingers: a lanky pitcher in purple overalls with an enormous droopy mustache.

characters.py builds him (butterfingers.glb) on the player's bone and animation names.
"""
import math

from mathutils import Matrix, Vector

import player as P
from common import Builder, mat

V = Vector
JOINTS = dict(HIPS=(0, 0, 1.06), SPINE=(0, 0, 1.18), CHEST=(0, 0.01, 1.36), NECK=(0, 0, 1.62),
              SHOULDER=(0.215, 0.005, 1.54), ELBOW=(0.385, 0.02, 1.18), WRIST=(0.54, 0, 0.84),
              THIGH=(0.10, 0, 1.03), KNEE=(0.13, -0.015, 0.58), ANKLE=(0.145, 0, 0.10), TOE=(0.155, -0.20, 0.05))
HEAD_TOP = V((0, 0, 2.02))
SHOULDERS = V((0, 0.005, 1.54))


def _ring(z, rx, ry, w, y=0.0, m=None):
    r = {"c": (0, y, z), "r": (rx, ry), "w": w}
    if m:
        r["m"] = m
    return r


def _cap(b, cloth, panel, dark, w):
    """A page boy cap: snug band, soft eight-panel crown pulled down onto a curved brim, button."""
    n = 32
    first = len(b.verts)
    # (height, half width, half depth, centre y, how far the front is pulled down)
    rings = ((1.944, 0.143, 0.139, 0.000, 0.000),
             (1.972, 0.150, 0.146, 0.000, 0.000),
             (1.984, 0.180, 0.182, -0.004, 0.004),
             (2.008, 0.196, 0.204, -0.010, 0.014),
             (2.038, 0.186, 0.196, -0.012, 0.024),
             (2.064, 0.146, 0.156, -0.010, 0.022),
             (2.080, 0.082, 0.088, -0.006, 0.012),
             (2.086, 0.016, 0.016, -0.004, 0.004))
    ids = []
    for z, rx, ry, cy, pull in rings:
        row = []
        for i in range(n):
            a = i / n * math.tau
            front = max(0.0, math.cos(a)) ** 2
            row.append(b.vert((rx * math.sin(a), cy - ry * math.cos(a), z - pull * front), w))
        ids.append(row)
    for j in range(len(rings) - 1):
        for i in range(n):
            k = (i + 1) % n
            m = dark if j == 0 else (cloth if (i // 4) % 2 else panel)
            b.face((ids[j][i], ids[j][k], ids[j + 1][k], ids[j + 1][i]), m)
    b.face(ids[-1], cloth)
    b.ball((0, -0.004, 2.088), (0.024, 0.024, 0.013), dark, 12, 6, w)
    # Brim: a crescent with real thickness, dipping toward its edge.
    steps, spread = 14, math.radians(68)
    top, under = [], []
    for thick, store in ((0.0, top), (-0.016, under)):
        inner, mid, outer = [], [], []
        for i in range(steps + 1):
            a = -spread + 2 * spread * i / steps
            reach = max(0.0, math.cos(a / spread * math.pi / 2)) ** 0.6
            for row, out, drop in ((inner, 0.0, 0.0), (mid, 0.055, 0.006), (outer, 0.100, 0.020)):
                r = out * reach
                row.append(b.vert(((0.146 + r * 0.45) * math.sin(a), -(0.142 + r) * math.cos(a),
                                   1.962 - drop * reach + thick), w))
        store.extend((inner, mid, outer))
    for i in range(steps):
        for j in (0, 1):
            b.face((top[j][i], top[j + 1][i], top[j + 1][i + 1], top[j][i + 1]), dark)
            b.face((under[j][i], under[j][i + 1], under[j + 1][i + 1], under[j + 1][i]), dark)
        b.face((top[2][i], under[2][i], under[2][i + 1], top[2][i + 1]), dark)
    tilt, pivot = Matrix.Rotation(math.radians(-5), 3, "Y"), V((0, 0, 1.955))
    for i in range(first, len(b.verts)):
        b.verts[i] = tilt @ (b.verts[i] - pivot) + pivot


def mesh():
    skin = mat("ButterSkin", "dca07a", grain="skin")
    cloth = mat("CapPurple", "7a45b0", grain="cloth")
    band = mat("CapSeam", "4d2a73", grain="cloth")
    jersey = mat("TeamPrimary", "b8452f", grain="cloth")
    trim = mat("TeamSecondary", "e6dab8", grain="cloth")
    denim = mat("Overalls", "6d3f9c", grain="cloth")
    seam = mat("OverallSeam", "4d2a73", grain="cloth")
    brass = mat("Brass", "d9a83a")
    hair = mat("Ginger", "c2561f", grain="wood")
    white = mat("ButterEye", "f4efe0")
    dark = mat("ButterDark", "22140f")
    shoe = mat("Shoes", "4a3426", grain="leather")
    sole = mat("Sole", "a89a7e", grain="leather")

    J = {k: V(v) for k, v in JOINTS.items()}
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    b = Builder()

    # Jersey above, overalls from the waist down.
    b.loft([_ring(1.17, 0.125, 0.095, sw), _ring(1.36, 0.135, 0.105, cw), _ring(1.50, 0.175, 0.115, cw),
            _ring(1.59, 0.150, 0.095, cw), _ring(1.62, 0.066, 0.060, cw, m=trim)], jersey, segments=14)
    b.loft([_ring(0.97, 0.140, 0.100, hw), _ring(1.08, 0.150, 0.112, hw),
            _ring(1.20, 0.138, 0.108, sw), _ring(1.23, 0.141, 0.111, sw, m=seam)], denim, segments=14)
    # Bib, pocket, straps and brass buttons.
    b.box((0, -0.112, 1.315), (0.19, 0.022, 0.20), denim, cw)
    b.box((0, -0.126, 1.41), (0.196, 0.012, 0.022), seam, cw)
    b.box((0, -0.127, 1.29), (0.10, 0.012, 0.085), seam, cw)
    for s in (1, -1):
        b.box((s * 0.083, -0.128, 1.405), (0.034, 0.016, 0.034), brass, cw)
        path = ((s * 0.083, -0.118, 1.41), (s * 0.098, -0.112, 1.53), (s * 0.100, -0.060, 1.615),
                (s * 0.090, 0.050, 1.612), (s * 0.055, 0.118, 1.47), (-s * 0.02, 0.122, 1.23))
        for p, q in zip(path, path[1:]):
            p, q = V(p), V(q)
            along = (q - p).normalized()
            b.box((p + q) / 2, (0.040, 0.014, (q - p).length + 0.012), denim, cw,
                  along.to_track_quat("Z", "Y").to_matrix())
    for z, y in ((1.46, -0.118), (1.53, -0.114)):
        b.box((0, y, z), (0.022, 0.012, 0.022), trim, cw)
    b.loft([{"c": (0, 0, 1.60), "r": 0.050, "w": cw}, {"c": (0, -0.005, 1.70), "r": 0.046, "w": {"head": 1}}],
           skin, segments=12)

    # A long, friendly head.
    head = {"head": 1}
    b.loft([_ring(1.66, 0.066, 0.070, head, -0.015), _ring(1.70, 0.120, 0.115, head, -0.010),
            _ring(1.80, 0.142, 0.130, head), _ring(1.91, 0.135, 0.128, head),
            _ring(1.975, 0.085, 0.085, head)], skin, segments=18)
    for s in (1, -1):
        b.ball((s * 0.052, -0.122, 1.868), (0.034, 0.018, 0.040), white, 14, 8, head)
        b.ball((s * 0.046, -0.141, 1.862), (0.012, 0.007, 0.014), dark, 10, 6, head)
        b.box((s * 0.056, -0.135, 1.926 + 0.004 * s), (0.062, 0.018, 0.016), hair, head,
              Matrix.Rotation(math.radians(s * 14), 3, "Y"))
        b.ball((s * 0.143, 0.005, 1.815), (0.024, 0.032, 0.048), skin, 10, 7, head)
    b.ball((0, -0.152, 1.808), (0.044, 0.052, 0.040), skin, 14, 9, head)  # round nose
    # The mustache: two fat drooping swags with the tips kicked up.
    for s in (1, -1):
        curve = ((0.004, -0.150, 1.772, 0.030), (0.065, -0.162, 1.758, 0.046), (0.135, -0.140, 1.722, 0.042),
                 (0.195, -0.105, 1.690, 0.030), (0.245, -0.090, 1.698, 0.018), (0.262, -0.090, 1.735, 0.005))
        b.loft([{"c": (s * x, y, z), "r": r, "w": head} for x, y, z, r in curve], hair, segments=14)
    b.ball((0, -0.122, 1.712), (0.030, 0.012, 0.018), dark, 10, 6, head)  # sheepish open mouth
    # Short back and sides under the cap, with sideburns.
    b.ball((0, 0.040, 1.872), (0.149, 0.112, 0.100), hair, 22, 12, head)
    _cap(b, cloth, mat("CapPanel", "633790", grain="cloth"), band, head)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = (P.mirror(J[n], s) for n in ("SHOULDER", "ELBOW", "WRIST"))
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        b.loft([{"c": sh + V((-s * 0.07, 0, -0.005)), "r": 0.050, "w": {"chest": .8, ua: .2}},
                {"c": sh, "r": 0.062, "w": {"chest": .4, ua: .6}},
                {"c": sh.lerp(el, 0.5), "r": 0.047, "w": {ua: 1}},
                {"c": sh.lerp(el, 0.53), "r": 0.049, "w": {ua: 1}, "m": trim},
                {"c": sh.lerp(el, 0.55), "r": 0.028, "w": {ua: 1}, "m": trim},
                {"c": el, "r": 0.033, "w": {ua: .5, fa: .5}, "m": skin},
                {"c": el.lerp(wr, 0.35), "r": 0.040, "w": {fa: 1}, "m": skin},
                {"c": wr, "r": 0.027, "w": {fa: .5, ha: .5}, "m": skin}], jersey, segments=12)
        # Big clumsy hands.
        along = (wr - el).normalized()
        palm = wr + along * 0.065
        b.ball(palm, (0.048, 0.062, 0.070), skin, 14, 9, {ha: 1}, along.to_track_quat("Z", "Y").to_matrix())
        for dy, length in ((-0.036, 0.075), (-0.012, 0.095), (0.014, 0.09), (0.038, 0.07)):
            root = palm + along * 0.045 + V((0, dy, 0))
            b.loft([{"c": root, "r": 0.018, "w": {ha: 1}},
                    {"c": root + along * length + V((0, dy * 0.6, 0)), "r": 0.012, "w": {ha: 1}}],
                   skin, segments=10)

        hp, kn, an = (P.mirror(J[n], s) for n in ("THIGH", "KNEE", "ANKLE"))
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.loft([{"c": hp + V((0, 0, 0.02)), "r": 0.085, "w": {"hips": .6, th: .4}},
                {"c": hp.lerp(kn, 0.4), "r": 0.066, "w": {th: 1}},
                {"c": kn, "r": 0.055, "w": {th: .5, sn: .5}},
                {"c": kn.lerp(an, 0.82), "r": 0.064, "w": {sn: 1}},
                {"c": kn.lerp(an, 0.83), "r": 0.072, "w": {sn: 1}, "m": seam},
                {"c": kn.lerp(an, 0.93), "r": 0.072, "w": {sn: 1}, "m": seam},
                {"c": an, "r": 0.040, "w": {sn: .5, ft: .5}, "m": trim}], denim, segments=12)
        x = an.x
        b.ball((x, -0.065, 0.062), (0.078, 0.165, 0.062), shoe, 16, 10, {ft: 1}, power=0.85)
        b.ball((x, -0.165, 0.064), (0.082, 0.075, 0.064), shoe, 14, 9, {ft: 1})
        b.ball((x, -0.075, 0.020), (0.086, 0.185, 0.020), sole, 16, 6, {ft: 1}, power=0.8)
    return b.make("Butterfingers")
