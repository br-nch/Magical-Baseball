"""Barge: a yellow-skinned slugger with a towering blue beehive.

characters.py builds her (barge.glb) on the player's own skeleton, with the
standard bat and glove. Skin, hair, necklace and pants are her own fixed
colours; the jersey dress is TeamPrimary and its hem, belt, collar, sleeve bands and the pants stripe
are TeamSecondary. The hair tower is weighted to the head bone and is what
makes her one of the tallest batters (about 2.3 m).
"""
import math

import bpy
from mathutils import Vector

import player as P
from common import Builder, mat
from seamus import stripe

V = Vector
FACE_X, FACE_Z = (-0.225, 0.225), (1.07, 1.415)
HEAD_SCALE = 0.82
SKIN, SKIN_SHADE = (240, 184, 52), (200, 128, 40)


def face_image():
    """Painted face: big lashed eyes, blue brows, red lips and a slugger's smirk."""
    w, h = 48, 40
    px = [[SKIN] * w for _ in range(h)]  # row 0 is the top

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
            top = max(0, (10 - y) / 10)
            px[y][x] = mix(px[y][x], (190, 120, 40), min(0.45 * side + 0.25 * top, 0.6))
    rect(22, 13, 25, 24, (255, 226, 96), 0.6)
    rect(8, 23, 15, 27, (240, 120, 70), 0.35, True)    # flushed cheeks
    ink, brow, lip = (36, 26, 40), (28, 60, 150), (214, 62, 56)
    rect(9, 10, 14, 11, brow, 1.0, True)                # strong, slightly arched brows
    rect(13, 9, 19, 10, brow, 1.0, True)
    rect(18, 10, 21, 11, brow, 0.9, True)
    rect(12, 14, 20, 15, (226, 160, 60), 0.55, True)    # lid shadow
    rect(13, 16, 20, 21, (250, 248, 240), 1.0, True)    # big white eyes
    rect(12, 15, 21, 15, ink, 1.0, True)                # lash line
    rect(11, 14, 12, 14, ink, 1.0, True)                # flicked outer lashes
    rect(17, 17, 19, 20, (40, 24, 20), 1.0, True)       # dark irises
    rect(18, 18, 18, 19, (0, 0, 0), 1.0, True)
    rect(17, 17, 17, 17, (255, 255, 255), 1.0, True)
    rect(15, 22, 19, 22, (205, 140, 56), 0.6, True)     # bags under the eyes
    rect(21, 26, 23, 26, SKIN_SHADE, 0.7, True)         # nostril shadow
    rect(15, 30, 31, 31, lip)                           # lips, one corner hitched up
    rect(32, 29, 33, 30, lip)
    rect(34, 28, 34, 28, lip, 0.8)
    rect(16, 32, 30, 33, (226, 84, 72))
    rect(17, 30, 30, 30, (252, 246, 236), 0.9)          # a flash of teeth
    rect(16, 34, 31, 35, SKIN_SHADE, 0.35)              # chin
    img = bpy.data.images.new("barge_face", w, h, alpha=True)
    flat = []
    for row in reversed(px):
        for c in row:
            flat.extend([c[0] / 255, c[1] / 255, c[2] / 255, 1.0])
    img.pixels = flat
    img.pack()
    return img


def head(b, skin, skin_dark, ring_gold):
    """The house head with a tall forehead and no cap; the hair goes on after."""
    w = {"head": 1}
    rings = ((1.070, 0.095, -0.190, 0.070), (1.125, 0.200, -0.232, 0.175),
             (1.250, 0.248, -0.236, 0.225), (1.400, 0.238, -0.236, 0.230),
             (1.450, 0.165, -0.165, 0.170), (1.480, 0.085, -0.080, 0.100))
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
    bpy.data.materials["Face"].name = "BargeFace"
    for s in (1, -1):
        b.ball((s * 0.262, 0.012, 1.245), (0.035, 0.055, 0.072), skin, 12, 8, w)
        b.ball((s * 0.272, 0.012, 1.185), (0.018, 0.018, 0.026), ring_gold, 8, 6, w)  # earrings
    top, tip = (0, -0.258, 1.268), (0, -0.318, 1.218)
    left, right, under = (0.040, -0.254, 1.208), (-0.040, -0.254, 1.208), (0, -0.258, 1.196)
    for tri in ((top, tip, left), (top, right, tip), (left, tip, under), (tip, right, under)):
        b.poly(tri, skin_dark, w)


def hair(b, blue, light, deep):
    """A tall faceted cylinder of hair with a rounded top, a band and a thick fringe."""
    w = {"head": 1}
    gold = bpy.data.materials["BargeGold"]
    tiers = (  # (height, half width, half depth, band material): a flat-topped cylinder with a gold band
        (1.34, 0.262, 0.262, blue), (1.46, 0.290, 0.284, blue), (1.60, 0.300, 0.290, blue),
        (1.74, 0.300, 0.290, light), (1.88, 0.300, 0.290, blue), (2.00, 0.302, 0.292, blue),
        (2.04, 0.308, 0.298, gold), (2.09, 0.308, 0.298, gold), (2.20, 0.300, 0.290, deep),
        (2.30, 0.296, 0.286, light), (2.31, 0.250, 0.240, light))
    b.loft([{"c": (0, 0.012, z), "r": (rx, ry), "w": w, "m": m} for z, rx, ry, m in tiers],
           blue, segments=18, power=1.5)
    b.ball((0, -0.262, 1.44), (0.150, 0.050, 0.070), light, 14, 8, w)       # a chunky fringe
    b.ball((0.115, -0.262, 1.385), (0.080, 0.045, 0.045), blue, 12, 6, w)
    b.ball((-0.120, -0.258, 1.390), (0.080, 0.045, 0.040), deep, 12, 6, w)
    for s in (1, -1):
        b.ball((s * 0.262, 0.000, 1.320), (0.036, 0.080, 0.100), blue, 10, 7, w)  # side locks
    b.ball((0, 0.200, 1.300), (0.230, 0.090, 0.090), deep, 14, 7, w)


def necklace(b, beads):
    """A ring of gold beads all the way round the neck, dipping a little at the front."""
    w = {"chest": 1}
    n = 16
    for k in range(n):
        a = 2 * math.pi * k / n
        front = max(-math.cos(a), 0) ** 2  # 1 at the front, 0 at the sides and back
        b.ball((0.112 * math.sin(a), 0.104 * math.cos(a), 1.046 - 0.030 * front), (0.022, 0.022, 0.022), beads, 8, 6, w)


def mesh():
    skin = mat("BargeSkin", "f0b834", grain="skin")
    skin_dark = mat("BargeSkinDark", "c88028", grain="skin")
    blue = mat("BargeHair", "2f9ae0", grain="wood")
    light = mat("BargeHairLight", "5cbaf2", grain="wood")
    deep = mat("BargeHairDeep", "2476c0", grain="wood")
    jersey = mat("TeamPrimary", "7a3a9a", grain="cloth")
    trim = mat("TeamSecondary", "f0e6c0", grain="cloth")
    pants = mat("BargePants", "d9dadf", grain="cloth")
    shoe = mat("BargeShoes", "2c2a30", grain="leather")
    sole = mat("BargeSole", "ece8e0", grain="leather")
    coral = mat("BargeCoral", "e8b84a", grain="leather")
    gold = mat("BargeGold", "e8b84a", grain="leather")

    b = Builder()
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    b.loft([  # seat of the pants, under the jersey
        {"c": (0, 0, 0.50), "r": (0.130, 0.095), "w": hw},
        {"c": (0, 0, 0.56), "r": (0.186, 0.134), "w": hw},
        {"c": (0, 0, 0.66), "r": (0.172, 0.126), "w": hw},
    ], pants, segments=18, power=0.9)
    b.loft([  # a jersey dress: flared skirt over her pants, broad shoulders
        {"c": (0, -0.004, 0.400), "r": (0.290, 0.225), "w": hw},
        {"c": (0, -0.004, 0.425), "r": (0.286, 0.222), "w": hw, "m": trim},
        {"c": (0, -0.004, 0.520), "r": (0.248, 0.188), "w": hw},
        {"c": (0, -0.004, 0.600), "r": (0.214, 0.162), "w": hw, "m": trim},
        {"c": (0, -0.006, 0.71), "r": (0.194, 0.148), "w": {"hips": .5, "spine": .5}},
        {"c": (0, -0.006, 0.79), "r": (0.192, 0.146), "w": sw},
        {"c": (0, -0.004, 0.945), "r": (0.252, 0.142), "w": cw},
        {"c": (0, 0, 1.020), "r": (0.208, 0.116), "w": cw},
        {"c": (0, 0, 1.045), "r": (0.098, 0.086), "w": cw, "m": trim},
        {"c": (0, 0, 1.085), "r": (0.082, 0.076), "w": {"head": .7, "chest": .3}, "m": skin},
    ], jersey, segments=18, power=0.9)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        b.loft([  # short sleeve with a band, then strong bare arms
            {"c": sh - d1 * 0.10, "r": 0.052, "w": {"chest": .8, ua: .2}},
            {"c": sh - d1 * 0.035, "r": 0.086, "w": {"chest": .4, ua: .6}},
            {"c": sh + d1 * 0.04, "r": 0.092, "w": {ua: 1}},
            {"c": sh + d1 * 0.11, "r": 0.086, "w": {ua: 1}},
            {"c": sh + d1 * 0.145, "r": 0.087, "w": {ua: 1}, "m": trim},
            {"c": sh + d1 * 0.15, "r": 0.062, "w": {ua: 1}, "m": trim},
            {"c": el, "r": 0.056, "w": {ua: .5, fa: .5}, "m": skin},
            {"c": el + d2 * 0.07, "r": 0.068, "w": {fa: 1}, "m": skin},
            {"c": el + d2 * 0.16, "r": 0.056, "w": {fa: 1}, "m": skin},
            {"c": wr - d2 * 0.015, "r": 0.044, "w": {fa: .7, ha: .3}, "m": skin},
            {"c": wr + d2 * 0.02, "r": 0.043, "w": {ha: 1}, "m": skin},
        ], jersey, segments=12)
        rot = d2.to_track_quat("Z", "Y").to_matrix()
        pc = P.palm(s)
        b.ball(pc, (0.070, 0.078, 0.075), skin, 12, 8, {ha: 1}, rot, power=0.85)
        b.ball(pc + V((-s * 0.035, -0.062, 0.012)), (0.030, 0.034, 0.042), skin, 10, 7, {ha: 1}, rot)

        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        leg = len(b.faces)
        b.loft([
            {"c": hp + V((0, 0, 0.02)), "r": 0.084, "w": {"hips": .6, th: .4}},
            {"c": hp.lerp(kn, 0.4), "r": 0.094, "w": {th: 1}},
            {"c": kn, "r": 0.082, "w": {th: .5, sn: .5}},
            {"c": an + V((0, 0, 0.015)), "r": 0.078, "w": {sn: 1}},
        ], pants, segments=14, cap_start=False)
        stripe(b, range(leg, len(b.faces)), s, trim)
        fx = s * 0.142
        b.ball((fx, -0.055, 0.068), (0.086, 0.148, 0.068), shoe, 16, 10, {ft: 1}, power=0.85)
        b.ball((fx, -0.135, 0.070), (0.090, 0.080, 0.070), shoe, 14, 9, {ft: 1})
        b.ball((fx, -0.065, 0.022), (0.094, 0.168, 0.022), sole, 16, 6, {ft: 1}, power=0.8)

    necklace(b, coral)
    head(b, skin, skin_dark, gold)
    hair(b, blue, light, deep)

    pivot = V((0, 0, 1.06))
    for i, w in enumerate(b.weights):
        if w == {"head": 1}:
            b.verts[i] = pivot + (b.verts[i] - pivot) * HEAD_SCALE
    return b.make("Barge", smooth=False)
