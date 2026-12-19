"""Sterling, a butler in an immaculate tailcoat and white gloves, with a silver platter.

characters.py builds him (sterling.glb) on the player's own skeleton, plus two
extra sockets on the right hand: `platter_socket` for the platter
(sterling_platter.glb) and `platter_ball` for a ball resting on it. He has his
own spotless white glove (sterling_glove.glb) and two extra animations,
`carry` (running with the platter held aloft) and `serve` (presenting it).
The waistcoat is TeamPrimary and its buttons TeamSecondary; the tailcoat,
shirt, gloves and trousers are always the same.
"""
import math

import bpy
from mathutils import Vector

import player as P
from common import Builder, _grain, mat
from seamus import Canvas, stripe

V = Vector
FACE_X, FACE_Z = (-0.215, 0.215), (1.05, 1.405)
GRIP = V((0, -1, 0))  # the item axis of a hand at rest
PLATTER_TOP = 0.085  # height of the platter's top surface above the palm
BALL_R = 0.075


# ---------------------------------------------------------------- sockets
def platter_frame():
    """Palm position and the platter's up direction, both at rest.

    The platter lies across the right hand's grip axis and its fingers, so it
    is level whenever the hand is posed with `gripR` and `fistR` horizontal."""
    pr = P.palm(-1)
    fingers = (pr - P.mirror(P.WRIST, -1)).normalized()
    fingers = (fingers - GRIP * fingers.dot(GRIP)).normalized()
    return pr, -GRIP.cross(fingers)


def add_sockets(table):
    pr, up = platter_frame()
    ball = pr + up * (PLATTER_TOP + BALL_R)
    table["platter_socket"] = ("hand.R", pr, pr + GRIP * 0.08)
    table["platter_ball"] = ("platter_socket", ball, ball + GRIP * 0.08)
    return table


def rolls():
    """Bone Z points down through the platter, so a prop's +Y is the platter's up."""
    _, up = platter_frame()
    return {"platter_socket": -up, "platter_ball": -up}


# ---------------------------------------------------------------- painting
INK = (30, 26, 30)
SHIRT = (246, 244, 236)


def shirt_front():
    """Starched shirt front: faint pleats, three studs and a black bow tie."""
    c = Canvas(-0.14, 0.14, 0.78, 1.03, 400, SHIRT)
    for x in (-0.05, -0.03, 0.03, 0.05):
        c.stroke([(x, 0.78), (x, 1.0)], 0.7, (222, 220, 212))
    for z in (0.83, 0.88, 0.93):
        c.dot(0, z, 3.2, (150, 150, 158))
        c.dot(0, z, 2.0, (232, 232, 240))
    cz = 1.002  # the bow: two wings and a knot
    for s in (1, -1):
        c.stroke([(0, cz), (s * 0.045, cz + 0.016)], 3.2, INK)
        c.stroke([(0, cz), (s * 0.045, cz - 0.016)], 3.2, INK)
        c.stroke([(s * 0.045, cz + 0.017), (s * 0.045, cz - 0.017)], 2.6, INK)
        c.stroke([(s * 0.012, cz), (s * 0.038, cz)], 3.6, INK)
    c.dot(0, cz, 4.4, (58, 54, 60))
    return c


def platter_top():
    """The salver's face: polished silver, a bright shine and an engraved border."""
    r = 0.20
    c = Canvas(-r, r, -r, r, 300, (176, 182, 192))
    for j in range(c.h):
        for i in range(c.w):
            x, z = (i + .5) / c.ppm - r, (j + .5) / c.ppm - r
            d = math.hypot(x, z)
            shine = max(0, 1 - abs(x * 0.8 + z - 0.04) / 0.05) * 0.9 + max(0, 1 - abs(x * 0.8 + z + 0.09) / 0.02) * 0.5
            v = 1.0 - 0.18 * d / r + 0.32 * shine
            base = (160 * v, 168 * v, 180 * v)
            if 0.150 < d < 0.156 or 0.170 < d < 0.174:
                base = (96, 100, 112)
            elif d > 0.176:
                base = (210, 214, 222)
            c.px[j][i] = tuple(min(255, k) for k in base)
    for k in range(24):  # beading round the rim
        a = k / 24 * math.tau
        c.dot(0.163 * math.cos(a), 0.163 * math.sin(a), 1.8, (226, 230, 236))
    return c


def face_image():
    """Long-suffering: heavy lids, one brow raised, a pencil mustache, a flat mouth."""
    w, h = 48, 40
    skin, ink = (234, 200, 176), (52, 40, 40)
    grey = (128, 128, 134)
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
            px[y][x] = mix(px[y][x], (150, 110, 100), min(0.5 * side + 0.35 * top, 0.65))
    rect(0, 0, 47, 1, (60, 58, 64))                      # the hairline, greying at the temples
    rect(0, 2, 3, 9, grey, 1.0, True)
    rect(4, 2, 5, 5, grey, 0.6, True)
    rect(22, 12, 25, 26, (246, 214, 192), 0.55)          # long nose bridge
    rect(12, 13, 20, 18, (170, 122, 110), 0.35, True)    # eye sockets
    rect(10, 24, 15, 29, (210, 150, 140), 0.25, True)
    # Brows: his right level, his left raised in quiet disapproval.
    rect(12, 12, 20, 12, ink)
    rect(11, 13, 12, 13, ink, 0.8)
    for x in range(27, 37):
        y = int(11 - 2.2 * math.sin((x - 27) / 9 * math.pi * 0.85))
        px[y][x] = ink
    # Eyes under heavy, half-shut lids.
    rect(13, 17, 20, 19, (238, 232, 220), 1.0, True)
    rect(16, 17, 19, 19, (78, 92, 110), 1.0, True)
    rect(17, 18, 18, 19, ink, 1.0, True)
    rect(12, 15, 21, 16, (196, 150, 136), 1.0, True)     # the lid
    rect(12, 16, 21, 16, ink, 1.0, True)
    rect(13, 20, 20, 20, (180, 136, 124), 0.5, True)
    rect(28, 16, 35, 16, (196, 150, 136))                # the raised side opens a little wider
    rect(28, 17, 35, 17, ink)
    rect(28, 18, 35, 18, (238, 232, 220))
    rect(31, 18, 33, 19, (78, 92, 110))
    # Pencil mustache over a dead-level mouth.
    rect(17, 29, 22, 30, (96, 94, 100))
    rect(25, 29, 30, 30, (96, 94, 100))
    rect(18, 32, 29, 32, (130, 70, 70))
    rect(19, 33, 28, 33, (200, 150, 140), 0.6)
    rect(14, 36, 33, 37, (200, 160, 146), 0.4)           # a long, firm chin
    img = bpy.data.images.new("sterling_face", w, h, alpha=True)
    flat = []
    for row in reversed(px):
        for c in row:
            flat.extend([c[0] / 255, c[1] / 255, c[2] / 255, 1.0])
    img.pixels = flat
    img.pack()
    return img


# ---------------------------------------------------------------- mesh
def head(b, skin, skin_dark, hair, temples):
    """The house head, long and narrow, chin up, hair slicked straight back."""
    w = {"head": 1}
    rings = ((1.030, 0.085, -0.178, 0.065), (1.100, 0.182, -0.222, 0.165),
             (1.250, 0.218, -0.228, 0.212), (1.400, 0.220, -0.226, 0.220),
             (1.455, 0.155, -0.158, 0.162), (1.485, 0.078, -0.076, 0.094))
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
    bpy.data.materials["Face"].name = "SterlingFace"
    for s in (1, -1):  # small, flat ears and grey temples
        b.ball((s * 0.236, 0.014, 1.240), (0.026, 0.046, 0.062), skin, 12, 8, w)
        b.ball((s * 0.212, -0.050, 1.320), (0.026, 0.050, 0.070), temples, 10, 7, w)
    # A long, haughty nose, tip turned up.
    top, tip = (0, -0.250, 1.282), (0, -0.338, 1.205)
    left, right, under = (0.038, -0.246, 1.196), (-0.038, -0.246, 1.196), (0, -0.252, 1.180)
    for tri in ((top, tip, left), (top, right, tip), (left, tip, under), (tip, right, under)):
        b.poly(tri, skin_dark, w)
    # Slicked-back hair: a thin shell laid over the head's own rings, so it
    # follows the skull instead of sitting on it like a block, then down the nape.
    shell = []
    # The lowest ring follows the hairline: high off the forehead, down over
    # the temples and lower still at the back.
    for z, half, front, back in ((1.400, 0.220, -0.226, 0.220), (1.400, 0.220, -0.226, 0.220),
                                 (1.455, 0.155, -0.158, 0.162), (1.485, 0.078, -0.076, 0.094)):
        first = not shell
        z += 0.012 * (not first) + 0.010 * (z > 1.43)
        half, front, back = half * 1.05 + 0.004, front * 1.05 - 0.006, back * 1.05 + 0.006
        ridge = 0.026 * min(half / 0.235, 1)
        sweep = 0.056 * min(half / 0.235, 1)
        drop = (0.004, 0.012, 0.075, 0.110, 0.110, 0.075, 0.012) if first else (0,) * 7
        pts = ((0, front - ridge, z), (half * 0.86, front + sweep, z), (half, front * 0.3, z),
               (half * 0.68, back * 0.92, z), (-half * 0.68, back * 0.92, z),
               (-half, front * 0.3, z), (-half * 0.86, front + sweep, z))
        shell.append([b.vert((x, y, z - d), w) for (x, y, z), d in zip(pts, drop)])
    for low, high in zip(shell, shell[1:]):
        for k in range(7):
            j = (k + 1) % 7
            b.face((low[k], low[j], high[j], high[k]), hair)
    b.face(shell[-1], hair)
    b.face(list(reversed(shell[0])), hair)
    b.ball((0, 0.100, 1.250), (0.212, 0.140, 0.120), hair, 16, 10, w)


def mesh():
    skin = mat("SterlingSkin", "eac8b0", grain="skin")
    skin_dark = mat("SterlingSkinDark", "d4a890", grain="skin")
    coat = mat("SterlingCoat", "1c1a20", grain="cloth")
    satin = mat("SterlingSatin", "34323c", grain="cloth")
    shirt = mat("SterlingShirt", "f6f4ec", grain="cloth")
    glove = mat("SterlingGloves", "f8f6f0", grain="cloth")
    vest = mat("TeamPrimary", "7a2632", grain="cloth")
    button = mat("TeamSecondary", "d6ad52", grain="leather")
    shoe = mat("SterlingShoes", "141216", grain="leather")
    shine = mat("SterlingShine", "5a5862", grain="leather")
    hair = mat("SterlingHair", "3c3a40", grain="wood")
    temples = mat("SterlingTemples", "8e8e96", grain="wood")

    b = Builder()
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    torso = len(b.faces)
    rings = [  # slim and ramrod straight, the coat cut close at the waist
        {"c": (0, 0, 0.50), "r": (0.122, 0.090), "w": hw},
        {"c": (0, 0, 0.56), "r": (0.176, 0.128), "w": hw},
        {"c": (0, 0, 0.665), "r": (0.160, 0.118), "w": hw},
        {"c": (0, -0.006, 0.79), "r": (0.170, 0.124), "w": sw},
        {"c": (0, -0.006, 0.945), "r": (0.218, 0.130), "w": cw},
        {"c": (0, 0, 1.020), "r": (0.186, 0.108), "w": cw},
        {"c": (0, 0, 1.055), "r": (0.082, 0.076), "w": cw},
        {"c": (0, 0, 1.090), "r": (0.068, 0.064), "w": {"head": .7, "chest": .3}, "m": skin},
    ]
    b.loft(rings, coat, segments=18, power=0.9)
    sides = 8  # low(18); face 5 of each band faces front, 4 and 6 the front corners

    def band(i, k):
        return torso + i * sides + k

    for i in (1, 2):  # the waistcoat below the shirt front
        b.face_mats[band(i, 5)] = b._mi(vest)
    # Between waist and chest the front opens in a V: shirt in the middle, waistcoat either side.
    f = band(3, 5)
    bl, br, tr, tl = b.faces[f]
    mid = b.vert(b.verts[bl].lerp(b.verts[br], 0.5), {"spine": 1})
    b.faces[f] = [mid, tr, tl]
    b.face([bl, mid, tl], vest)
    b.face([mid, br, tr], vest)
    below = band(2, 5)  # keep the seam closed: the panel below shares the new point
    q = b.faces[below]
    b.faces[below] = [q[0], q[1], q[2], mid, q[3]]
    for k in (4, 6):  # satin lapels framing the opening
        for i in (3, 4):
            b.face_mats[band(i, k)] = b._mi(satin)
    for k in range(sides):  # a white wing collar at the throat, the coat collar behind
        b.face_mats[band(5, k)] = b._mi(shirt if k in (4, 5, 6) else satin)
    art = shirt_front()
    art.apply(b, [f, band(4, 5)], art.material("SterlingShirtFront"))
    for z in (0.60, 0.66, 0.72):  # waistcoat buttons
        b.ball((0, -0.124 - (0.72 - z) * 0.05, z), (0.011, 0.008, 0.011), button, 8, 4, sw if z > 0.7 else hw)

    # The tails: two long flaps from the small of the back to the back of the knee.
    for s in (1, -1):
        side = "L" if s > 0 else "R"
        th = f"thigh.{side}"
        b.loft([
            {"c": (s * 0.072, 0.112, 0.70), "r": (0.074, 0.016), "w": {"hips": .6, "spine": .4}},
            {"c": (s * 0.078, 0.130, 0.56), "r": (0.078, 0.016), "w": hw},
            {"c": (s * 0.080, 0.150, 0.42), "r": (0.066, 0.014), "w": {"hips": .8, th: .2}},
            {"c": (s * 0.074, 0.166, 0.31), "r": (0.042, 0.012), "w": {"hips": .65, th: .35}},
            {"c": (s * 0.066, 0.172, 0.26), "r": (0.012, 0.008), "w": {"hips": .6, th: .4}},
        ], coat, segments=14)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        b.loft([  # a fitted black sleeve, a starched cuff, then a white glove
            {"c": sh - d1 * 0.10, "r": 0.050, "w": {"chest": .8, ua: .2}},
            {"c": sh - d1 * 0.035, "r": 0.076, "w": {"chest": .4, ua: .6}},
            {"c": sh + d1 * 0.06, "r": 0.070, "w": {ua: 1}},
            {"c": el, "r": 0.060, "w": {ua: .5, fa: .5}},
            {"c": el + d2 * 0.10, "r": 0.056, "w": {fa: 1}},
            {"c": wr - d2 * 0.050, "r": 0.050, "w": {fa: 1}},
            {"c": wr - d2 * 0.045, "r": 0.050, "w": {fa: 1}, "m": shirt},
            {"c": wr - d2 * 0.005, "r": 0.050, "w": {fa: .7, ha: .3}, "m": shirt},
            {"c": wr - d2 * 0.0, "r": 0.040, "w": {fa: .6, ha: .4}, "m": glove},
            {"c": wr + d2 * 0.02, "r": 0.041, "w": {ha: 1}, "m": glove},
        ], coat, segments=12)
        rot = d2.to_track_quat("Z", "Y").to_matrix()
        pc = P.palm(s)
        b.ball(pc, (0.064, 0.074, 0.074), glove, 12, 8, {ha: 1}, rot, power=0.85)
        b.ball(pc + V((-s * 0.034, -0.060, 0.012)), (0.028, 0.032, 0.042), glove, 10, 7, {ha: 1}, rot)

        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        leg = len(b.faces)
        b.loft([  # pressed black trousers with a satin stripe, down over the shoes
            {"c": hp + V((0, 0, 0.02)), "r": 0.078, "w": {"hips": .6, th: .4}},
            {"c": hp.lerp(kn, 0.4), "r": 0.080, "w": {th: 1}},
            {"c": kn, "r": 0.070, "w": {th: .5, sn: .5}},
            {"c": an + V((0, 0, 0.015)), "r": 0.064, "w": {sn: 1}},
        ], coat, segments=14, cap_start=False)
        stripe(b, range(leg, len(b.faces)), s, satin)
        fx = s * 0.140
        b.ball((fx, -0.060, 0.060), (0.068, 0.150, 0.060), shoe, 16, 10, {ft: 1}, power=0.85)
        b.ball((fx, -0.150, 0.066), (0.060, 0.072, 0.050), shine, 14, 9, {ft: 1})  # polished toe cap
        b.ball((fx, -0.065, 0.016), (0.072, 0.162, 0.016), shoe, 16, 6, {ft: 1}, power=0.8)

    head(b, skin, skin_dark, hair, temples)
    pivot = V((0, 0, 1.06))
    for i, w in enumerate(b.weights):
        if w == {"head": 1}:
            b.verts[i] = pivot + (b.verts[i] - pivot) * 0.80
    return b.make("Sterling", smooth=False)


# ---------------------------------------------------------------- props
def platter():
    """A round silver salver. Origin in the palm; the top faces +Y, so on
    `platter_socket` it sits level on his upturned glove."""
    silver = mat("SterlingSilver", "a8aeb8", grain="leather")
    dark = mat("SterlingSilverDark", "6c707c", grain="leather")
    b = Builder()
    b.detail = True
    y0 = PLATTER_TOP
    b.loft([
        {"c": (0, y0 - 0.034, 0), "r": 0.050, "m": dark},  # a short foot under the middle
        {"c": (0, y0 - 0.022, 0), "r": 0.060, "m": dark},
        {"c": (0, y0 - 0.020, 0), "r": 0.150},
        {"c": (0, y0 - 0.008, 0), "r": 0.192},
        {"c": (0, y0, 0), "r": 0.200},
    ], silver, segments=16)
    top = len(b.faces) - 1
    art = platter_top()
    # Canvas maps x and z; the platter's face lies in the x-z plane.
    art.apply(b, [top], art.material("SterlingPlatterTop", "leather"))
    return b.make("SterlingPlatter", smooth=False)


def glove():
    """The standard glove in spotless white kid leather with silver lacing."""
    mat("GloveLeather", "f2eee4", grain="leather")
    mat("GloveLace", "a8aeb8", grain="leather")
    mat("GlovePocket", "d8d2c4", grain="leather")
    return P.build_glove()


# ---------------------------------------------------------------- animations
def clips():
    """carry: a brisk, upright run with the platter held high and level and the
    other hand behind his back. serve: the platter presented low and forward
    with a slight bow (the tag lands at 0.33 s)."""
    platter_hand = dict(handR=(-0.40, -0.16, 1.10), elbowR=(-1, 0.4, -0.8),
                        gripR=(0, -1, 0), fistR=(-1, 0, 0))
    behind = dict(handL=(0.12, 0.22, 0.66), elbowL=(1, 0.6, 0), gripL=(0, 0, 1), fistL=(-1, 0.3, 0))

    def stride(s):
        return P.pose(off=(0, 0, -0.03), hips=(-6 * s, 5, 0), chest=(4 * s, 3, 0), head=(0, -4, 0),
                      footL=(0.11, -0.27 * s, 0.12 if s > 0 else 0.24),
                      footR=(-0.11, 0.27 * s, 0.24 if s > 0 else 0.12),
                      toeL=(0, -10 if s > 0 else 35, 0), toeR=(0, 35 if s > 0 else -10, 0),
                      **platter_hand, **behind)

    def passing(s):
        return P.pose(off=(0, 0, 0.03), hips=(0, 5, 0), chest=(0, 3, 0), head=(0, -4, 0),
                      footL=(0.11, -0.02, 0.33 if s > 0 else 0.10),
                      footR=(-0.11, -0.02, 0.10 if s > 0 else 0.33),
                      **platter_hand, **behind)

    carry = [(0, stride(1)), (4, passing(-1)), (8, stride(-1)), (12, passing(1)), (16, stride(1))]

    poised = P.pose(off=(0, 0, -0.01), head=(0, -4, 0), footL=(0.14, 0, 0.10), footR=(-0.14, 0, 0.10),
                    **platter_hand, **behind)
    offer = P.pose(off=(0, -0.10, -0.08), hips=(0, 12, 0), chest=(-6, 24, 0), head=(0, 6, 0),
                   handR=(-0.22, -0.62, 0.70), elbowR=(-1, 0.2, -0.6), gripR=(0.3, -1, 0), fistR=(-1, -0.3, 0),
                   footL=(0.16, -0.30, 0.10), footR=(-0.15, 0.08, 0.10), toeR=(-10, 20, 0), **behind)
    serve = [(0, poised), (10, offer), (16, offer), (26, poised)]
    return {"carry": carry, "serve": serve}
