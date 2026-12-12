"""Timber, an original log batter: an eight-sided trunk with thin wooden limbs.

characters.py builds him (timber.glb) and his club (knot_bat.glb).
"""
import math
import random

import bpy
from mathutils import Vector

import player as P
from common import Builder, mat

V = Vector
JOINTS = dict(SHOULDER=(0.29, 0, 0.95), ELBOW=(0.445, 0.015, 0.775), WRIST=(0.595, 0, 0.605))
# Corners of the trunk, in degrees from straight ahead. The front face is widest.
CORNERS = (-32, 32, 72, 114, 158, -158, -114, -72)
RINGS = ((0.49, 0.250), (0.57, 0.272), (0.82, 0.264), (1.06, 0.272), (1.28, 0.266),
         (1.43, 0.274), (1.50, 0.248))
TW, TH = 256, 384


def _image(name, w, h, pixel):
    px = []
    for y in range(h):
        for x in range(w):
            r, g, b = pixel(x, y)
            px.extend((min(max(r, 0), 1), min(max(g, 0), 1), min(max(b, 0), 1), 1))
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels = px
    img.pack()
    return img


def _noise(seed, cells_x, cells_y):
    """Smooth value noise over the unit square that wraps left to right."""
    rnd = random.Random(seed)
    g = [[rnd.random() for _ in range(cells_x)] for _ in range(cells_y + 2)]

    def at(u, v):
        x, y = u * cells_x, v * cells_y
        i, j = int(x), int(y)
        a, b = x - i, y - j
        a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
        top = g[j][i % cells_x] * (1 - a) + g[j][(i + 1) % cells_x] * a
        bot = g[j + 1][i % cells_x] * (1 - a) + g[j + 1][(i + 1) % cells_x] * a
        return top * (1 - b) + bot * b

    return at


def _mix(a, b, t):
    t = min(max(t, 0), 1)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def _rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


PALE, MID, DARK, DEEP = _rgb("d9a866"), _rgb("b9824a"), _rgb("80512c"), _rgb("3a2313")


def trunk_image(face_u):
    """Painted heartwood all the way round, with the face on the front."""
    wobble, broad, fine = _noise("w", 8, 6), _noise("b", 6, 4), _noise("f", 96, 24)
    knots = ((0.12, 0.30, 0.030), (0.86, 0.68, 0.024), (0.70, 0.17, 0.018), (0.30, 0.86, 0.016))
    left, right = face_u
    width = right - left

    def pixel(x, y):
        u, v = x / TW, y / TH
        bend = 0.0
        ring = None
        for ku, kv, kr in knots:
            du, dv = (u - ku) * 1.5, (v - kv) * 0.75
            d = math.hypot(du, dv * 0.7)
            bend += math.copysign(kr * 1.3, du) * math.exp(-(d / (kr * 2.2)) ** 2)
            if d < kr:
                ring = d / kr
        g = (u - bend) * 30 + 1.2 * wobble(u, v) + 2.4 * broad(u, v) + 0.5 * fine(u, v)
        line = abs(math.sin(g * math.pi))
        c = _mix(PALE, MID, broad(u, v) * 1.6 - 0.35)
        c = _mix(c, DARK, (1 - line) ** 5 * (0.45 + 0.9 * wobble(u * 0.5, v)))  # growth lines, uneven
        c = _mix(c, PALE, max(line - 0.93, 0) * 5)
        if ring is not None:
            c = _mix(DEEP, DARK, ring * (1 + 0.35 * math.sin(ring * 14)))
        c = tuple(k * (0.94 + 0.12 * fine(u, v)) for k in c)

        # The face, in front-facet coordinates: fx across 0..1, v up the trunk.
        fx = (u - left) / width
        for cx, cy, r in ((0.20, 0.665, 0.185), (0.80, 0.665, 0.165)):
            d = math.hypot((fx - cx), (v - cy) * 3.4 * 1.0)
            if d < r * 1.35:
                if d > r:  # carved rim
                    c = _mix(c, DARK, 0.75)
                elif d > r * 0.55:  # pale staring ring
                    c = _mix(_rgb("f0dcae"), MID, max(d / r - 0.82, 0) * 3)
                else:
                    c = DEEP
                if math.hypot(fx - cx + 0.035, (v - cy - 0.012) * 3.4) < r * 0.13:
                    c = _rgb("fff6dc")
        brow = 0.752 + 0.008 * math.sin(fx * 9)
        if -0.06 < fx < 1.06 and abs(v - brow) < 0.011:
            c = _mix(c, DEEP, 0.85)
        mouth = 0.505 + 0.006 * math.sin(fx * 23)
        if 0.18 < fx < 0.82 and abs(v - mouth) < 0.009 * (1 - abs(fx - 0.5) * 1.6):
            c = DEEP
        elif 0.18 < fx < 0.82 and 0.008 < mouth - v < 0.022:
            c = _mix(c, PALE, 0.6)
        return c

    return _image("timber_trunk", TW, TH, pixel)


def rings_image():
    wob, fine = _noise("r", 24, 8), _noise("rf", 64, 64)

    def pixel(x, y):
        dx, dy = (x - 63.5) / 63.5, (y - 63.5) / 63.5
        a = math.atan2(dy, dx) / math.tau % 1
        d = math.hypot(dx + 0.08, dy - 0.05)
        line = abs(math.sin((d * 9 + 0.7 * wob(a, d * 0.6)) * math.pi))
        c = _mix(PALE, DARK, (1 - line) ** 3)
        if (abs(a - 0.13) < 0.006 / max(d, 0.1) and d > 0.2) or (abs(a - 0.62) < 0.004 / max(d, 0.1) and d > 0.45):
            c = DEEP
        return tuple(k * (0.92 + 0.14 * fine(x / 128, y / 128)) for k in c)

    return _image("timber_rings", 128, 128, pixel)


def bark_image():
    w1, fine = _noise("k", 24, 6), _noise("kf", 64, 32)

    def pixel(x, y):
        u, v = x / 128, y / 32
        line = abs(math.sin((u * 26 + 2.5 * w1(u, v)) * math.pi))
        c = _mix(_rgb("6b4628"), DEEP, (1 - line) ** 2)
        return tuple(k * (0.85 + 0.35 * fine(u, v)) for k in c)

    return _image("timber_bark", 128, 32, pixel)


def _corner(z, r, deg):
    a = math.radians(deg)
    return V((r * math.sin(a), -r * math.cos(a), z))


def _trunk(b):
    w = {"chest": 1}
    r = 0.27
    pts = [_corner(0, r, d) for d in CORNERS]
    lengths = [(pts[(i + 1) % 8] - pts[i]).length for i in range(8)]
    total = sum(lengths)
    # u runs round the trunk with the front face centred on 0.5.
    start = 0.5 - lengths[0] / total / 2
    us = [start]
    for length in lengths:
        us.append(us[-1] + length / total)

    wood = mat("TimberTrunk", "ffffff", image=trunk_image((us[0], us[1])))
    wood.node_tree.nodes["Image Texture"].extension = "REPEAT"
    bark = mat("TimberBark", "ffffff", image=bark_image())
    bark.node_tree.nodes["Image Texture"].extension = "REPEAT"
    end = mat("TimberRings", "ffffff", image=rings_image())

    z0, z1 = RINGS[0][0], RINGS[-1][0]
    loops = [[b.vert(_corner(z, rad, d), w) for d in CORNERS] for z, rad in RINGS]
    for j, (low, high) in enumerate(zip(loops, loops[1:])):
        edge = j in (0, len(RINGS) - 2)  # bark collars at both ends
        for i in range(8):
            k = (i + 1) % 8
            b.uvs[len(b.faces)] = (
                [(us[i] * 3, 0), (us[i + 1] * 3, 0), (us[i + 1] * 3, 1), (us[i] * 3, 1)] if edge else
                [(u, (RINGS[t][0] - z0) / (z1 - z0))
                 for u, t in ((us[i], j), (us[i + 1], j), (us[i + 1], j + 1), (us[i], j + 1))])
            b.face((low[i], low[k], high[k], high[i]), bark if edge else wood)
    for loop, rad, flip in ((loops[0], RINGS[0][1], True), (loops[-1], RINGS[-1][1], False)):
        order = list(reversed(loop)) if flip else loop
        b.uvs[len(b.faces)] = [(0.5 + b.verts[i].x / rad / 2, 0.5 + b.verts[i].y / rad / 2) for i in order]
        b.face(order, end)
    return bark


def mesh():
    b = Builder()
    bark = _trunk(b)
    limb = mat("TimberLimb", "a5733f", grain="wood")
    knuckle = mat("TimberKnuckle", "7d512b", grain="wood")
    leaf = mat("TimberLeaf", "5f8f3a", grain="leather")
    moss = mat("TimberMoss", "6f8a35", grain="cloth")

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = (P.mirror(V(JOINTS[n]), s) for n in ("SHOULDER", "ELBOW", "WRIST"))
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        b.loft([{"c": (s * 0.22, 0, 0.95), "r": 0.050, "w": {"chest": 1}},
                {"c": sh, "r": 0.040, "w": {ua: 1}},
                {"c": sh.lerp(el, 0.9), "r": 0.030, "w": {ua: 1}},
                {"c": el, "r": 0.045, "w": {ua: .5, fa: .5}, "m": knuckle},
                {"c": el.lerp(wr, 0.1), "r": 0.030, "w": {fa: 1}, "m": knuckle},
                {"c": wr, "r": 0.038, "w": {fa: 1}}], limb, segments=14)
        along = (wr - el).normalized()
        palm = wr + along * 0.065
        b.loft([{"c": wr, "r": 0.042, "w": {ha: 1}},
                {"c": palm, "r": 0.066, "w": {ha: 1}},
                {"c": palm + along * 0.045, "r": 0.045, "w": {ha: 1}}], knuckle, segments=14)
        for dy, spread in ((-0.04, 0.02), (0.0, 0.035), (0.04, 0.02)):
            root = palm + along * 0.04 + V((0, dy, 0))
            tip = root + along * 0.085 + V((s * spread * 0.4, dy * 0.6, 0))
            b.loft([{"c": root, "r": 0.019, "w": {ha: 1}}, {"c": tip, "r": 0.010, "w": {ha: 1}}],
                   limb, segments=10)

        hp, kn, an = (P.mirror(v, s) for v in (P.THIGH, P.KNEE, P.ANKLE))
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.loft([{"c": hp + V((0, 0, 0.04)), "r": 0.052, "w": {th: 1}},
                {"c": hp.lerp(kn, 0.85), "r": 0.036, "w": {th: 1}},
                {"c": kn, "r": 0.050, "w": {th: .5, sn: .5}, "m": knuckle},
                {"c": kn.lerp(an, 0.15), "r": 0.036, "w": {sn: 1}, "m": knuckle},
                {"c": an, "r": 0.047, "w": {sn: 1}}], limb, segments=14)
        # Root feet: a flared stump with two toes.
        b.loft([{"c": an + V((0, 0, 0.02)), "r": 0.048, "w": {ft: 1}},
                {"c": (an.x, an.y - 0.02, 0.045), "r": 0.078, "w": {ft: 1}},
                {"c": (an.x, an.y - 0.02, 0.0), "r": 0.090, "w": {ft: 1}}], knuckle, segments=14)
        for dx in (-0.04, 0.045):
            b.loft([{"c": (an.x + dx, an.y - 0.06, 0.035), "r": 0.038, "w": {ft: 1}},
                    {"c": (an.x + dx * 1.7, an.y - 0.17, 0.018), "r": 0.017, "w": {ft: 1}}],
                   knuckle, segments=10)

    # A live sprig on top, a broken branch stub and a patch of moss.
    w = {"chest": 1}
    base, tip = V((0.07, 0.03, 1.49)), V((0.11, 0.04, 1.66))
    b.loft([{"c": base, "r": 0.026, "w": w}, {"c": tip, "r": 0.012, "w": w}], bark, segments=10)
    for side_dir, lift in ((V((1, -0.25, 0)), 0.05), (V((-0.8, 0.3, 0)), 0.09)):
        d = side_dir.normalized()
        across = d.cross(V((0, 0, 1)))
        mid = tip + d * 0.07 + V((0, 0, lift * 0.5))
        ids = [b.vert(p, w) for p in (tip, mid + across * 0.042, tip + d * 0.16 + V((0, 0, lift)),
                                      mid - across * 0.042)]
        b.face(ids, leaf)
        b.face(list(reversed(ids)), leaf)
    b.loft([{"c": (-0.24, 0.02, 1.17), "r": 0.050, "w": w},
            {"c": (-0.34, 0.01, 1.23), "r": 0.033, "w": w}], bark, segments=14)
    for c, rad in (((-0.17, -0.02, 1.497), (0.075, 0.07, 0.022)), ((-0.11, 0.09, 1.50), (0.06, 0.05, 0.018))):
        b.ball(c, rad, moss, 14, 6, w)
    return b.make("Timber")


def club():
    """His own bat: a knotted branch with a bark grip. Same origin and axis as bat.glb."""
    wood = mat("ClubWood", "a8733d", grain="wood")
    grip = mat("ClubBark", "55371f", grain="leather")
    end = mat("ClubEnd", "d9a866", grain="wood")
    b = Builder()
    b.boxy = 1.0
    b.loft([
        {"c": (0, 0, -0.12), "r": 0.040, "m": grip},
        {"c": (0, 0, -0.09), "r": 0.027, "m": grip},
        {"c": (0, 0, 0.13), "r": 0.028, "m": grip},
        {"c": (0.004, 0, 0.27), "r": 0.040, "m": wood},
        {"c": (-0.006, 0.004, 0.42), "r": 0.058, "m": wood},
        {"c": (0.008, -0.004, 0.55), "r": 0.078, "m": wood},
        {"c": (0, 0, 0.66), "r": 0.070, "m": wood},
        {"c": (0, 0, 0.68), "r": 0.056, "m": end},
    ], wood, segments=16)
    b.loft([{"c": (0.04, 0, 0.45), "r": 0.028}, {"c": (0.11, 0, 0.51), "r": 0.017, "m": end}],
           wood, segments=14)
    return b.make("KnotBat")
