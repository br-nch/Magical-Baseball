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
JOINTS = dict(SHOULDER=(0.29, 0, 0.95), ELBOW=(0.445, 0.015, 0.775), WRIST=(0.595, 0, 0.605))
# Corners of the trunk, in degrees from straight ahead. The front face is widest.
CORNERS = (-32, 32, 72, 114, 158, -158, -114, -72)
RINGS = ((0.49, 0.245), (0.53, 0.270), (0.82, 0.268), (1.06, 0.270), (1.28, 0.268),
         (1.46, 0.270), (1.50, 0.245))
TW, TH = 512, 384
FONT = {"T": ("###", ".#.", ".#.", ".#.", ".#."), "P": ("##.", "#.#", "##.", "#..", "#.."),
        "A": (".#.", "#.#", "###", "#.#", "#.#"), "R": ("##.", "#.#", "##.", "#.#", "#.#"),
        "O": ("###", "#.#", "#.#", "#.#", "###"), "D": ("##.", "#.#", "#.#", "#.#", "##."),
        "Y": ("#.#", "#.#", ".#.", ".#.", ".#.")}


def _stamped(text, x, y):
    """Is (x, y), each 0..1 from the bottom left of the word, inside a letter?"""
    if not (0 <= x < 1 and 0 <= y < 1):
        return False
    col = int(x * (len(text) * 4 - 1))
    letter, c = divmod(col, 4)
    return c < 3 and FONT[text[letter]][4 - int(y * 5)][c] == "#"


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


def trunk_image(face_u, back_u):
    """Smooth, warm heartwood with a deadpan face in front and brands front and back."""
    wobble, broad, fine = _noise("w", 8, 6), _noise("b", 5, 3), _noise("f", 160, 20)
    honey, amber, grain = _rgb("e0ab64"), _rgb("c4843f"), _rgb("8a5126")
    knots = ((0.14, 0.34, 0.020), (0.84, 0.72, 0.016), (0.69, 0.14, 0.012))
    left, right = face_u
    width = right - left
    back_mid = sum(back_u) / 2

    def pixel(x, y):
        u, v = x / TW, y / TH
        bend, ring = 0.0, None
        for ku, kv, kr in knots:
            du, dv = (u - ku) * 1.5, (v - kv) * 0.75
            d = math.hypot(du, dv * 0.7)
            bend += math.copysign(kr * 1.3, du) * math.exp(-(d / (kr * 2.4)) ** 2)
            if d < kr:
                ring = d / kr
        g = (u - bend) * 34 + 0.9 * wobble(u, v) + 2.0 * broad(u, v)
        line = abs(math.sin(g * math.pi))
        c = _mix(honey, amber, broad(u, v) * 1.7 - 0.35)
        c = _mix(c, grain, (1 - line) ** 6 * (0.35 + 0.8 * wobble(u * 0.5, v)))
        c = _mix(c, _rgb("f0c587"), max(line - 0.9, 0) * 4)
        if ring is not None:
            c = _mix(DEEP, grain, ring)
        c = tuple(k * (0.95 + 0.10 * fine(u, v)) for k in c)

        fx = (u - left) / width  # across the front face, 0..1
        # A level, heavy-lidded stare.
        for cx in (0.23, 0.77):
            dx, dy = fx - cx, (v - 0.66) * 3.4
            d = math.hypot(dx, dy)
            if d < 0.19:
                if dy > 0.02:  # lid
                    c = _mix(c, grain, 0.45)
                elif d < 0.16:
                    c = DEEP if math.hypot(dx, dy + 0.04) < 0.065 else _rgb("f6e7bd")
                else:
                    c = DEEP
            if abs(dx) < 0.20 and abs(dy - 0.025) < 0.028:
                c = DEEP
        if 0.01 < fx < 0.99 and 0.748 < v < 0.772:
            c = DEEP  # one straight brow
        if 0.27 < fx < 0.73 and 0.500 < v < 0.514:
            c = DEEP  # flat mouth
        # Branded on, as unsubtle as possible.
        if _stamped("TTT", (fx - 0.10) / 0.80, (v - 0.22) / 0.13):
            c = _mix(c, DEEP, 0.9)
        if _stamped("PARODY", ((u - back_mid + 0.5) % 1 - 0.5) / 0.26 + 0.5, (v - 0.52) / 0.085):
            c = _mix(c, _rgb("9c2f1e"), 0.92)
        return c

    return _image("triple_t_trunk", TW, TH, pixel)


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

    return _image("triple_t_rings", 128, 128, pixel)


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

    wood = mat("TripleTTrunk", "ffffff", image=trunk_image((us[0], us[1]), (us[4], us[5])))
    wood.node_tree.nodes["Image Texture"].extension = "REPEAT"
    end = mat("TripleTRings", "ffffff", image=rings_image())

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


def mesh():
    b = Builder()
    _trunk(b)
    limb = mat("TripleTLimb", "a5733f", grain="wood")
    knuckle = mat("TripleTKnuckle", "7d512b", grain="wood")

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

    return b.make("TripleT")


def club():
    """His own plain wooden bat. Same origin and axis as bat.glb."""
    wood = mat("ClubWood", "c48a4a", grain="wood")
    grip = mat("ClubGrip", "6e4524", grain="wood")
    b = Builder()
    b.boxy = 1.0
    b.loft([
        {"c": (0, 0, -0.12), "r": 0.042, "m": grip},
        {"c": (0, 0, -0.09), "r": 0.027, "m": grip},
        {"c": (0, 0, 0.13), "r": 0.028, "m": grip},
        {"c": (0, 0, 0.28), "r": 0.040, "m": wood},
        {"c": (0, 0, 0.48), "r": 0.068, "m": wood},
        {"c": (0, 0, 0.67), "r": 0.074, "m": wood},
        {"c": (0, 0, 0.70), "r": 0.050, "m": wood},
    ], wood, segments=16)
    return b.make("TripleTBat")
