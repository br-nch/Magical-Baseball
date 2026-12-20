"""Pierrot, the sad clown of the commedia dell'arte, as a junk-ball pitcher.

characters.py builds him (pierrot.glb) on the player's own skeleton. A loose
white blouse with three big black pom-poms, a pleated ruff, wide white
trousers and black slippers. His face is white greasepaint with high, sad
brows and a single painted tear. A black skullcap hugs the back of his head under the
ballcap, and the ballcap is the only part in team colours (TeamPrimary crown,
TeamSecondary brim and button).
"""
import math

import bpy
from mathutils import Vector

import player as P
from common import Builder, mat
from seamus import Canvas

V = Vector
FACE_X, FACE_Z = (-0.212, 0.212), (1.07, 1.415)
WHITE, CREASE, INK = (242, 240, 234), (214, 212, 210), (22, 22, 28)


def face_image():
    """White greasepaint: high sad brows, heavy-lidded eyes, one black tear."""
    w, h = 48, 40
    paint = (246, 244, 240)
    px = [[paint] * w for _ in range(h)]  # row 0 is the top

    def mix(a, b, t):
        return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))

    def rect(x0, y0, x1, y1, c, t=1.0, mirrored=False):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                for xx in ((x, w - 1 - x) if mirrored else (x,)):
                    px[y][xx] = mix(px[y][xx], c, t)

    def ellipse(cx, cy, rx, ry, c, t=1.0, mirrored=False):
        for y in range(h):
            for x in range(w):
                if ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1:
                    for xx in ((x, w - 1 - x) if mirrored else (x,)):
                        px[y][xx] = mix(px[y][xx], c, t)

    for y in range(h):  # soft grey modelling at the sides and under the brow
        for x in range(w):
            side = (abs(x - 23.5) / 23.5) ** 3
            px[y][x] = mix(px[y][x], (176, 178, 190), min(0.55 * side, 0.55))
    rect(11, 13, 20, 16, (190, 190, 204), 0.35, True)       # shadowed sockets
    rect(0, 0, 47, 4, INK)                                   # the skullcap's edge
    rect(0, 5, 47, 5, INK, 0.35)
    # Brows: thin, high, rising toward the middle (the sad tilt).
    for x in range(9, 22):
        t = (x - 9) / 12
        y = int(round(12.5 - 3.0 * t - 2.5 * math.sin(t * math.pi)))
        px[y][x] = px[y][w - 1 - x] = INK
        if 0.2 < t < 0.9:
            px[y + 1][x] = px[y + 1][w - 1 - x] = mix(paint, INK, 0.45)
    # Eyes: almond, lids heavy, looking down.
    ellipse(16, 18.5, 4.6, 2.2, (250, 250, 250), 1.0, True)
    ellipse(16.4, 19.3, 2.0, 1.6, INK, 1.0, True)
    rect(11, 17, 21, 17, INK, 1.0, True)                     # heavy upper lid
    rect(12, 16, 20, 16, (150, 150, 168), 0.8, True)
    rect(10, 18, 10, 18, INK, 1.0, True)                     # lid tips droop outward
    rect(9, 19, 9, 19, INK, 0.7, True)
    # The tear, under his left eye (the right of the picture).
    ellipse(33, 27, 2.0, 2.6, INK)
    rect(33, 23, 33, 24, INK)
    rect(33, 22, 33, 22, INK, 0.6)
    rect(32, 26, 32, 26, (150, 160, 200), 0.7)               # a glint
    # Mouth: small, dark red, turned down at the corners.
    red = (122, 22, 34)
    rect(20, 31, 27, 31, red)
    rect(21, 32, 26, 32, red, 0.75)
    rect(19, 32, 19, 32, red)
    rect(28, 32, 28, 32, red)
    rect(18, 33, 18, 33, red, 0.6)
    rect(29, 33, 29, 33, red, 0.6)
    rect(9, 25, 13, 27, (236, 206, 210), 0.35, True)         # the faintest rouge
    img = bpy.data.images.new("pierrot_face", w, h, alpha=True)
    flat = []
    for row in reversed(px):
        for c in row:
            flat.extend([c[0] / 255, c[1] / 255, c[2] / 255, 1.0])
    img.pixels = flat
    img.pack()
    return img


def folds(c, seed_x):
    """Soft vertical creases in the loose blouse."""
    for x in seed_x:
        for j in range(c.h):
            t = j / c.h
            col = int((x + 0.012 * math.sin(t * 7 + x * 40) - c.x0) * c.ppm)
            for dx, k in ((0, 1.0), (1, 0.5), (-1, 0.5)):
                i = col + dx
                if 0 <= i < c.w:
                    a = c.px[j][i]
                    c.px[j][i] = tuple(a[n] + (CREASE[n] - a[n]) * k * 0.8 for n in range(3))


def blouse_front():
    c = Canvas(-0.28, 0.28, 0.40, 1.06, 200, WHITE)
    folds(c, (-0.17, -0.09, 0.08, 0.16, 0.22))
    return c


def blouse_back():
    c = Canvas(-0.28, 0.28, 0.40, 1.06, 200, WHITE)
    folds(c, (-0.20, -0.11, -0.02, 0.07, 0.15))
    return c


def ruff(b, m, at, inner, outer, pleats, w, lift=0.0):
    """A pleated ruff: a zigzag ring, two-sided so it reads from below."""
    top, low = [], []
    for k in range(pleats * 2):
        a = math.tau * k / (pleats * 2)
        dz = 0.022 if k % 2 else -0.022
        ci = at + V((inner * math.cos(a), inner * 0.92 * math.sin(a), lift))
        co = at + V((outer * math.cos(a), outer * 0.88 * math.sin(a), dz - 0.02))
        top.append((ci, co))
    n = len(top)
    for k in range(n):
        (i0, o0), (i1, o1) = top[k], top[(k + 1) % n]
        b.poly((i0, o0, o1, i1), m, w)
        b.poly((i1 + V((0, 0, -0.012)), o1 + V((0, 0, -0.012)), o0 + V((0, 0, -0.012)),
                i0 + V((0, 0, -0.012))), m, w)


def head(b, skin, skin_dark, skull, cap, brim):
    """The house head, a little narrower and longer, under a skullcap and ballcap."""
    w = {"head": 1}
    rings = ((1.050, 0.085, -0.180, 0.066), (1.120, 0.186, -0.226, 0.170),
             (1.250, 0.232, -0.232, 0.222), (1.400, 0.226, -0.232, 0.228),
             (1.450, 0.158, -0.160, 0.168), (1.480, 0.080, -0.078, 0.098))
    loops = []
    for z, half, front, back in rings:
        ridge = 0.026 * min(half / 0.235, 1)
        sweep = 0.056 * min(half / 0.235, 1)
        loops.append([b.vert(p, w) for p in (
            (0, front - ridge, z), (half * 0.86, front + sweep, z), (half, front * 0.3, z),
            (half * 0.68, back * 0.92, z), (-half * 0.68, back * 0.92, z),
            (-half, front * 0.3, z), (-half * 0.86, front + sweep, z))])
    face_polys = []
    for i, (lo, hi) in enumerate(zip(loops, loops[1:])):
        for k in range(7):
            j = (k + 1) % 7
            if i < 3 and k in (0, 6):
                face_polys.append(len(b.faces))
            b.face((lo[k], lo[j], hi[j], hi[k]), skin)
    b.face(list(reversed(loops[0])), skin)
    b.face(loops[-1], skin)
    saved = P.FACE_X, P.FACE_Z, P.face_image
    P.FACE_X, P.FACE_Z, P.face_image = FACE_X, FACE_Z, face_image
    P.paint_face(b, face_polys)
    P.FACE_X, P.FACE_Z, P.face_image = saved
    bpy.data.materials["Face"].name = "PierrotFace"
    # A slim wedge nose.
    top, tip = (0, -0.254, 1.270), (0, -0.312, 1.214)
    left, right, under = (0.036, -0.250, 1.206), (-0.036, -0.250, 1.206), (0, -0.254, 1.194)
    for tri in ((top, tip, left), (top, right, tip), (left, tip, under), (tip, right, under)):
        b.poly(tri, skin_dark, w)
    # The black skullcap, snug over the back of the head where the house hair goes.
    b.ball((0, 0.034, 1.282), (0.258, 0.214, 0.198), skull, 20, 12, w)
    # The house ballcap in team colours.
    b.loft([
        {"c": (0, -0.004, 1.388), "r": (0.266, 0.288), "w": w},
        {"c": (0, 0.000, 1.495), "r": (0.246, 0.264), "w": w},
        {"c": (0, 0.012, 1.580), "r": (0.152, 0.155), "w": w},
    ], cap, segments=18, power=1.25)
    b.ball((0, 0.020, 1.585), (0.030, 0.030, 0.018), brim, 10, 6, w)
    y0, y1 = -0.262, -0.405
    top = [(-0.210, y0, 1.425), (0.210, y0, 1.425), (0.160, y1, 1.405), (-0.160, y1, 1.405)]
    bot = [(x, y, z - 0.022) for x, y, z in top]
    b.poly(top[::-1], cap, w)
    b.poly(bot, brim, w)
    for i in range(4):
        j = (i + 1) % 4
        b.poly((top[i], top[j], bot[j], bot[i]), cap, w)
    star = []  # the league's four-point sparkle
    for i in range(8):
        a = math.pi / 2 + i * math.pi / 4
        r = 0.055 if i % 2 == 0 else 0.018
        x, z = r * math.cos(a), 1.492 + r * math.sin(a)
        star.append((x, -0.277 - (1.495 - z) * 0.21 + max(z - 1.495, 0) * 1.3, z))
    b.poly(star, brim, w)


def mesh():
    skin = mat("PierrotSkin", "f4f2ee", grain="skin")
    skin_dark = mat("PierrotSkinDark", "dcdad8", grain="skin")
    blouse = mat("PierrotBlouse", "f2f0ea", grain="cloth")
    trousers = mat("PierrotTrousers", "eceae4", grain="cloth")
    black = mat("PierrotBlack", "1c1c22", grain="cloth")
    ruff_m = mat("PierrotRuff", "faf8f4", grain="cloth")
    slipper = mat("PierrotSlipper", "202026", grain="leather")
    cap = mat("TeamPrimary", "b8452f", grain="cloth")
    brim = mat("TeamSecondary", "d6ad52", grain="cloth")

    b = Builder()
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    b.loft([  # seat of the trousers, under the blouse
        {"c": (0, 0, 0.50), "r": (0.135, 0.098), "w": hw},
        {"c": (0, 0, 0.56), "r": (0.190, 0.138), "w": hw},
        {"c": (0, 0, 0.62), "r": (0.180, 0.130), "w": hw},
    ], trousers, segments=18, power=0.9)
    torso = len(b.faces)
    b.loft([  # a loose smock that hangs past the hips and flares a little
        {"c": (0, -0.004, 0.475), "r": (0.170, 0.130), "w": hw},
        {"c": (0, -0.006, 0.495), "r": (0.232, 0.178), "w": hw},
        {"c": (0, -0.008, 0.60), "r": (0.222, 0.170), "w": hw},
        {"c": (0, -0.008, 0.74), "r": (0.204, 0.160), "w": {"hips": .4, "spine": .6}},
        {"c": (0, -0.006, 0.82), "r": (0.204, 0.156), "w": sw},
        {"c": (0, -0.004, 0.945), "r": (0.236, 0.140), "w": cw},
        {"c": (0, 0, 1.020), "r": (0.196, 0.114), "w": cw},
        {"c": (0, 0, 1.045), "r": (0.086, 0.078), "w": cw},
        {"c": (0, 0, 1.085), "r": (0.074, 0.068), "w": {"head": .7, "chest": .3}, "m": skin},
    ], blouse, segments=18, power=0.9, cap_start=False)

    def facing(faces, sign):
        out = []
        for f in faces:
            pts = [b.verts[v] for v in b.faces[f]]
            n = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
            if b.face_mats[f] == b._mi(blouse) and n.y * sign > 0.3:
                out.append(f)
        return out

    body = range(torso, len(b.faces))
    front, back = facing(body, -1), facing(body, 1)
    art = blouse_front()
    art.apply(b, front, art.material("PierrotBlouseFront"))
    art = blouse_back()
    art.apply(b, back, art.material("PierrotBlouseBack"), mirror=True)

    # Three big black pom-poms down the front, each a tuft on a short stalk.
    for z, y, bone in ((0.925, -0.150, {"chest": .85, "spine": .15}),
                       (0.800, -0.168, {"spine": .85, "hips": .15}),
                       (0.675, -0.176, {"hips": .7, "spine": .3})):
        b.ball((0, y - 0.008, z), (0.040, 0.024, 0.040), black, 10, 7, bone)
        b.ball((0, y - 0.022, z), (0.027, 0.014, 0.027), black, 8, 6, bone)
    ruff(b, ruff_m, V((0, 0, 1.040)), 0.070, 0.172, 11, {"chest": 1}, lift=0.012)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        b.loft([  # long, billowing sleeves that flare out at the wrist
            {"c": sh - d1 * 0.10, "r": 0.050, "w": {"chest": .8, ua: .2}},
            {"c": sh - d1 * 0.035, "r": 0.082, "w": {"chest": .4, ua: .6}},
            {"c": sh + d1 * 0.08, "r": 0.090, "w": {ua: 1}},
            {"c": el - d1 * 0.02, "r": 0.084, "w": {ua: .6, fa: .4}},
            {"c": el + d2 * 0.04, "r": 0.084, "w": {ua: .3, fa: .7}},
            {"c": wr - d2 * 0.06, "r": 0.094, "w": {fa: 1}},
            {"c": wr - d2 * 0.010, "r": 0.104, "w": {fa: .6, ha: .4}},
            {"c": wr - d2 * 0.005, "r": 0.040, "w": {fa: .5, ha: .5}, "m": skin},
            {"c": wr + d2 * 0.02, "r": 0.040, "w": {ha: 1}, "m": skin},
        ], blouse, segments=12)
        rot = d2.to_track_quat("Z", "Y").to_matrix()
        pc = P.palm(s)
        b.ball(pc, (0.062, 0.072, 0.074), skin, 12, 8, {ha: 1}, rot, power=0.85)  # slender, painted white
        b.ball(pc + V((-s * 0.033, -0.058, 0.012)), (0.026, 0.030, 0.042), skin, 10, 7, {ha: 1}, rot)

        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.loft([  # wide, loose trousers that fall to the ankle
            {"c": hp + V((0, 0, 0.02)), "r": 0.088, "w": {"hips": .6, th: .4}},
            {"c": hp.lerp(kn, 0.4), "r": 0.098, "w": {th: 1}},
            {"c": kn, "r": 0.094, "w": {th: .5, sn: .5}},
            {"c": kn.lerp(an, 0.6), "r": 0.098, "w": {sn: 1}},
            {"c": an + V((0, 0, 0.03)), "r": 0.100, "w": {sn: .8, ft: .2}},
            {"c": an + V((0, 0, 0.025)), "r": 0.050, "w": {sn: .5, ft: .5}, "m": black},
        ], trousers, segments=14, cap_start=False)
        fx = s * 0.142  # soft black slippers with a little pom-pom on the toe
        b.ball((fx, -0.060, 0.058), (0.070, 0.140, 0.058), slipper, 16, 10, {ft: 1}, power=0.85)
        b.ball((fx, -0.150, 0.062), (0.072, 0.070, 0.056), slipper, 14, 9, {ft: 1})
        b.ball((fx, -0.205, 0.098), (0.026, 0.024, 0.024), black, 8, 6, {ft: 1})

    head(b, skin, skin_dark, black, cap, brim)
    pivot = V((0, 0, 1.06))
    for i, w in enumerate(b.weights):
        if w == {"head": 1}:
            b.verts[i] = pivot + (b.verts[i] - pivot) * 0.82
    return b.make("Pierrot", smooth=False)
