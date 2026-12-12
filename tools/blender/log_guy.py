"""Triple T, a parody log batter with his own face: an eight-sided trunk on thin limbs.

characters.py builds him (triple_t.glb) and his bat (triple_t_bat.glb).
"""
import math
import random

import bpy
from mathutils import Vector

import player as P
from common import Builder, mat

V = Vector
# Tall and narrow, on slightly short legs.
JOINTS = dict(HIPS=(0, 0, 0.52), SPINE=(0, 0, 0.63), CHEST=(0, 0, 0.80), NECK=(0, 0, 1.03),
              THIGH=(0.095, 0, 0.50), KNEE=(0.11, -0.012, 0.30), ANKLE=(0.12, 0, 0.10), TOE=(0.125, -0.17, 0.05),
              SHOULDER=(0.215, 0, 1.00), ELBOW=(0.375, 0.015, 0.82), WRIST=(0.53, 0, 0.645))
# Corners of the trunk, in degrees from straight ahead. The front face is widest.
CORNERS = (-32, 32, 72, 114, 158, -158, -114, -72)
RINGS = ((0.43, 0.170), (0.47, 0.192), (0.80, 0.188), (1.15, 0.192), (1.50, 0.189),
         (1.78, 0.192), (1.82, 0.170))
TW, TH = 512, 512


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


STAIN, DARKSTAIN, RED = _rgb("7c4524"), _rgb("3f1f10"), _rgb("9a5a2c")


def _lumber():
    """Cheap stained lumber: tight straight grain and a blotchy stain, no tree rings."""
    sway, blotch, streak = _noise("s", 6, 4), _noise("bl", 9, 7), _noise("st", 70, 3)
    fleck = _noise("fk", 256, 110)

    def at(u, v):
        g = u * 92 + 1.6 * sway(u, v) + 1.3 * streak(u, v)
        line = abs(math.sin(g * math.pi))
        c = _mix(STAIN, RED, blotch(u, v) * 1.8 - 0.55)
        c = _mix(c, DARKSTAIN, max(0.52 - blotch(u * 0.7 + 0.3, v), 0) * 1.6)  # uneven stain
        c = _mix(c, DARKSTAIN, (1 - line) ** 2.5 * (0.25 + 0.9 * streak(u, v * 0.5)))
        f = fleck(u, v)
        if f < 0.27:  # open pores
            c = _mix(c, DARKSTAIN, (0.27 - f) * 4)
        return c

    return at


def trunk_image(around):
    """Stained wood all round, with a smirking face. around: perimeter in metres."""
    wood = _lumber()
    white, ink = _rgb("f3ead2"), _rgb("170b05")
    z0, z1 = RINGS[0][0], RINGS[-1][0]

    def pixel(x, y):
        u, v = x / TW, y / TH
        c = wood(u, v)
        fx, z = (u - 0.5) * around, z0 + v * (z1 - z0)  # metres on the front
        # Shadowed rims for the eyeballs to sit in.
        for cx in (-0.058, 0.058):
            if math.hypot(fx - cx, z - 1.515) < 0.052:
                c = ink
        # One brow cocked higher than the other.
        for cx, h, tilt in ((-0.060, 1.582, 0.08), (0.060, 1.600, 0.24)):
            t = (fx - cx) / 0.044
            if abs(t) < 1 and abs(z - (h - 0.010 * t * t + tilt * (fx - cx))) < 0.009:
                c = ink
        # Eye black, smeared across each cheekbone.
        side = abs(fx)
        if 0.030 < side < 0.092 and abs(z - (1.452 + 0.10 * (side - 0.06))) < 0.012 - 0.06 * (side - 0.06) ** 2 / 0.03:
            c = ink
        # A closed-mouth smirk that hitches up on one side.
        if -0.062 < fx < 0.078:
            line = 1.378 + 0.10 * fx + 5.5 * max(fx, 0) ** 2
            if abs(z - line) < 0.0065:
                c = ink
        if math.hypot((fx - 0.084) * 1.6, z - 1.420 - (fx - 0.084) * 0.9) < 0.008:
            c = ink
        return c

    return _image("triple_t_trunk", TW, TH, pixel)


def ends_image():
    wood = _lumber()

    def pixel(x, y):
        return tuple(k * 0.9 for k in wood(x / 128 * 0.4, y / 128))

    return _image("triple_t_ends", 128, 128, pixel)


def _corner(z, r, deg):
    a = math.radians(deg)
    return V((r * math.sin(a), -r * math.cos(a), z))


def _trunk(b):
    w = {"chest": 1}
    r = 0.19
    pts = [_corner(0, r, d) for d in CORNERS]
    lengths = [(pts[(i + 1) % 8] - pts[i]).length for i in range(8)]
    total = sum(lengths)
    # u runs round the trunk with the front face centred on 0.5.
    start = 0.5 - lengths[0] / total / 2
    us = [start]
    for length in lengths:
        us.append(us[-1] + length / total)

    wood = mat("TripleTTrunk", "ffffff", image=trunk_image(total))
    wood.node_tree.nodes["Image Texture"].extension = "REPEAT"
    end = mat("TripleTRings", "ffffff", image=ends_image())

    z0, z1 = RINGS[0][0], RINGS[-1][0]
    loops = [[b.vert(_corner(z, rad, d), w) for d in CORNERS] for z, rad in RINGS]
    for j, (low, high) in enumerate(zip(loops, loops[1:])):
        for i in range(8):
            k = (i + 1) % 8
            b.uvs[len(b.faces)] = [(u, (RINGS[t][0] - z0) / (z1 - z0))
                                   for u, t in ((us[i], j), (us[i + 1], j), (us[i + 1], j + 1), (us[i], j + 1))]
            b.face((low[i], low[k], high[k], high[i]), wood)
    for loop, rad, flip in ((loops[0], RINGS[0][1], True), (loops[-1], RINGS[-1][1], False)):
        order = list(reversed(loop)) if flip else loop
        b.uvs[len(b.faces)] = [(0.5 + b.verts[i].x / rad / 2, 0.5 + b.verts[i].y / rad / 2) for i in order]
        b.face(order, end)


def _eyes(b):
    """Two bulging eyeballs with a pupil each."""
    front = _corner(0, 0.19, CORNERS[0]).y
    white = mat("TripleTEye", "f3ead2")
    black = mat("TripleTPupil", "170b05")
    w = {"chest": 1}
    b.detail = True
    for s in (1, -1):
        b.ball((s * 0.058, front - 0.004, 1.515), (0.046, 0.042, 0.046), white, 14, 9, w)
        b.ball((s * 0.058, front - 0.043, 1.515), (0.016, 0.008, 0.016), black, 10, 6, w)
    b.detail = False


def mesh():
    b = Builder()
    _trunk(b)
    _eyes(b)
    limb = mat("TripleTLimb", "7a4826", grain="wood")
    knuckle = mat("TripleTKnuckle", "552f18", grain="wood")

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = (P.mirror(V(JOINTS[n]), s) for n in ("SHOULDER", "ELBOW", "WRIST"))
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        b.loft([{"c": (s * 0.14, 0, sh.z), "r": 0.050, "w": {"chest": 1}},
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

    return b.make("TripleT")


def club():
    """His bat: a length of the same stained lumber. Same origin and axis as bat.glb."""
    stain = _lumber()
    img = _image("triple_t_bat", 256, 256, lambda x, y: stain(x / 256, y / 256))
    wood = mat("ClubWood", "ffffff", image=img)
    wood.node_tree.nodes["Image Texture"].extension = "REPEAT"
    b = Builder()
    b.boxy = 1.0
    b.loft([
        {"c": (0, 0, -0.12), "r": 0.034},
        {"c": (0, 0, -0.10), "r": 0.042},
        {"c": (0, 0, -0.08), "r": 0.031},
        {"c": (0, 0, 0.16), "r": 0.033},
        {"c": (0, 0, 0.68), "r": 0.066},
        {"c": (0, 0, 0.70), "r": 0.056},
    ], wood, segments=16)
    # Grain runs along the bat at the same scale as on his trunk.
    for i, face in enumerate(b.faces):
        pts = [b.verts[v] for v in face]
        turn = [math.atan2(p.y, p.x) / math.tau % 1 for p in pts]
        if max(turn) - min(turn) > 0.5:
            turn = [t + 1 if t < 0.5 else t for t in turn]
        if max(p.z for p in pts) - min(p.z for p in pts) < 1e-4:  # sawn ends
            b.uvs[i] = [(p.x * 2, p.y * 2) for p in pts]
        else:
            b.uvs[i] = [(t * 0.3, p.z / (RINGS[-1][0] - RINGS[0][0])) for t, p in zip(turn, pts)]
    return b.make("TripleTBat")
