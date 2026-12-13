"""Tratchuar, a whimsical old shortstop in the house style, with a kitschy star wand.

characters.py builds him (tratchuar.glb) on the player's own skeleton, plus a
"wand_catch" animation, and exports the wand (tratchuar_wand.glb).
"""
import math

import bpy
from mathutils import Vector

import player as P
from common import Builder, _grain, mat

V = Vector
FACE_X, FACE_Z = (-0.175, 0.175), (1.075, 1.415)


def face_image():
    """Painted face: big white brows, twinkly half-shut eyes, rosy cheeks."""
    w, h = 40, 40
    skin, ink = (222, 164, 128), (58, 36, 40)
    px = [[skin] * w for _ in range(h)]

    def paint(x, y, c, t=1.0):
        if 0 <= x < w and 0 <= y < h:
            px[y][x] = tuple(px[y][x][i] + (c[i] - px[y][x][i]) * t for i in range(3))

    def rect(x0, y0, x1, y1, c, t=1.0):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                paint(x, y, c, t)
                paint(w - 1 - x, y, c, t)  # mirrored

    for y in range(h):
        for x in range(w):
            side = (abs(x - 19.5) / 19.5) ** 3
            top = max(0, (13 - y) / 13)
            paint(x, y, (128, 76, 68), min(0.5 * side + 0.5 * top, 0.7))
    rect(8, 13, 17, 18, (150, 90, 80), 0.45)     # eye sockets
    rect(6, 23, 12, 27, (214, 96, 92), 0.55)     # rosy cheeks
    rect(7, 24, 11, 26, (214, 96, 92), 0.35)
    rect(10, 16, 15, 18, (240, 236, 224))        # eyes
    rect(12, 16, 14, 18, (64, 120, 168))
    rect(13, 17, 13, 18, ink)
    rect(9, 15, 16, 15, ink)                     # merry upper lids
    rect(8, 16, 9, 16, ink, 0.8)
    paint(12, 16, (255, 255, 255))
    paint(26, 16, (255, 255, 255))
    rect(10, 19, 15, 19, (160, 96, 84), 0.6)
    rect(6, 14, 7, 15, (150, 90, 74), 0.5)       # crow's feet
    rect(8, 10, 17, 12, (244, 242, 236))         # bushy brows
    rect(9, 9, 14, 9, (244, 242, 236))
    rect(6, 12, 9, 13, (232, 230, 226))
    rect(10, 13, 17, 13, (150, 130, 130), 0.6)
    rect(12, 5, 19, 5, (158, 98, 80), 0.6)       # forehead creases
    rect(14, 7, 19, 7, (158, 98, 80), 0.5)
    img = bpy.data.images.new("tratchuar_face", w, h, alpha=True)
    flat = []
    for row in reversed(px):
        for c in row:
            flat.extend([c[0] / 255, c[1] / 255, c[2] / 255, 1.0])
    img.pixels = flat
    img.pack()
    return img


def star(b, centre, outer, inner, depth, face, edge, w=None, spin=0.0, turn=False):
    """A chunky five-point star facing -Y, domed front and back."""
    c = V(centre)
    first = len(b.verts)
    ring = []
    for i in range(10):
        a = spin + i * math.pi / 5
        r = outer if i % 2 == 0 else inner
        ring.append(c + V((r * math.sin(a), 0, r * math.cos(a))))
    for side in (-1, 1):
        front = c + V((0, side * depth, 0))
        lip = [p + V((0, side * depth * 0.35, 0)) for p in ring]
        for i in range(10):
            j = (i + 1) % 10
            tri = (front, lip[j], lip[i]) if side < 0 else (front, lip[i], lip[j])
            b.poly(tri, face, w)
    for i in range(10):
        j = (i + 1) % 10
        d = V((0, depth * 0.35, 0))
        b.poly((ring[i] - d, ring[j] - d, ring[j] + d, ring[i] + d), edge, w)
    if turn:  # face sideways instead of forward
        for i in range(first, len(b.verts)):
            q = b.verts[i] - c
            b.verts[i] = c + V((-q.y, q.x, q.z))


ROBE, GOLD = "3f4fa8", "c8901a"  # his own colours, the same on every team
# Painted stars as (column, height, radius). Columns 0-7 are the robe panels
# (7 is the front), 8-15 the sides of the hat (8 is the front).
STARS = ((6, 0.45, 0.058), (0, 0.29, 0.046), (7, 0.25, 0.030), (1, 0.50, 0.040),
         (3, 0.33, 0.052), (4, 0.55, 0.044), (5, 0.30, 0.036),
         (8, 1.570, 0.050), (10, 1.535, 0.034), (12, 1.590, 0.042), (14, 1.535, 0.034))
PX, COL, ROWS = 160, 96, 160  # pixels per metre, column width, height


def column_base(col):
    return 0.10 if col < 8 else 1.40


def star_image():
    """Robe cloth with its stars painted on: one upright strip per flat panel."""
    w = COL * 16
    rgb = lambda h: [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    cloth, gold = rgb(ROBE), rgb("e0a826")
    grain = list(_grain("cloth").pixels)
    outlines = []
    for col, z, r in STARS:
        cx, cy = col * COL + COL / 2, (z - column_base(col)) * PX
        outlines.append([(cx + (r if i % 2 == 0 else r * 0.45) * PX * math.sin(i * math.pi / 5),
                          cy + (r if i % 2 == 0 else r * 0.45) * PX * math.cos(i * math.pi / 5))
                         for i in range(10)])

    def inside(x, y, pts):
        hit = False
        for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
            if (ay > y) != (by > y) and x < ax + (y - ay) / (by - ay) * (bx - ax):
                hit = not hit
        return hit

    flat = []
    for y in range(ROWS):
        for x in range(w):
            colour = cloth
            for pts in outlines:
                if abs(x - pts[0][0]) < COL / 2 and inside(x + 0.5, y + 0.5, pts):
                    colour = gold
            g = grain[((y % 32) * 32 + x % 32) * 4]
            flat.extend((colour[0] * g, colour[1] * g, colour[2] * g, 1.0))
    img = bpy.data.images.new("tratchuar_robe", w, ROWS, alpha=True)
    img.pixels = flat
    img.pack()
    return img


def paint_stars(b, faces, col):
    """Map flat faces onto one strip of the star cloth, without stretching."""
    if not faces:
        return
    m = mat("TratchuarStars", "ffffff", image=star_image()) if "TratchuarStars" not in bpy.data.materials \
        else bpy.data.materials["TratchuarStars"]
    for f in faces:
        pts = [b.verts[v] for v in b.faces[f]]
        centre = sum(pts, V()) / len(pts)
        normal = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        side = V((0, 0, 1)).cross(normal).normalized()
        b.face_mats[f] = b._mi(m)
        b.uvs[f] = [((col * COL + COL / 2 + (p - centre).dot(side) * PX) / (COL * 16),
                     (p.z - column_base(col)) * PX / ROWS) for p in pts]


def _materials():
    return dict(
        skin=mat("TratchuarSkin", "dea480", grain="skin"),
        robe=mat("TratchuarRobe", ROBE, grain="cloth"),
        trim=mat("TratchuarGold", GOLD, grain="cloth"),
        beard=mat("Beard", "ece9e0", grain="skin"),
        gold=mat("StarGold", "e0a826", grain="skin"),
        slipper=mat("Slipper", "6b3a78", grain="leather"),
        sash=mat("Sash", "a8485a", grain="cloth"),
        pink=mat("WandPink", "f0609a"),
        white=mat("WandWhite", "fbf6ff"),
        teal=mat("WandTeal", "46d0c8"),
    )


def mesh():
    m = _materials()
    skin, robe, trim, beard = m["skin"], m["robe"], m["trim"], m["beard"]
    hw, sw, cw, head = {"hips": 1}, {"spine": 1}, {"chest": 1}, {"head": 1}
    b = Builder()

    def cloth_ring(z, rx, ry, y, weights_for, n=8, ripple=0.0):
        ids = []
        for i in range(n):
            a = (i + 0.5) / n * math.tau  # a flat panel front and back
            f = 1 + ripple * (1 if i % 2 else -1)
            x = rx * math.sin(a) * f
            ids.append(b.vert((x, y - ry * math.cos(a) * f, z), weights_for(x)))
        return ids

    def skirt(thigh, shin):
        def weights(x):
            left = min(max(0.5 + x / 0.20, 0), 1)  # the middle follows both legs
            out = {}
            for side, share in (("L", left), ("R", 1 - left)):
                if thigh * share > 0:
                    out[f"thigh.{side}"] = thigh * share
                if shin * share > 0:
                    out[f"shin.{side}"] = shin * share
            if 1 - thigh - shin > 0:
                out["hips"] = 1 - thigh - shin
            return out
        return weights

    fixed = lambda w: (lambda x: w)
    # The robe, hem to collar, flaring at the bottom.
    rings = [
        cloth_ring(0.135, 0.300, 0.250, 0.005, skirt(0.35, 0.55)),
        cloth_ring(0.215, 0.282, 0.232, 0.004, skirt(0.40, 0.50)),
        cloth_ring(0.660, 0.195, 0.155, 0.0, fixed(hw)),
        cloth_ring(0.930, 0.232, 0.160, 0.0, fixed(cw)),
        cloth_ring(1.045, 0.125, 0.105, 0.0, fixed(cw)),
    ]
    first = len(b.faces)
    for j, (lo, hi) in enumerate(zip(rings, rings[1:])):
        for i in range(8):
            k = (i + 1) % 8
            b.face((lo[i], lo[k], hi[k], hi[i]), trim if j == 0 else robe)
    b.face(rings[-1], robe)
    # Sash.
    b.loft([{"c": (0, 0, 0.625), "r": (0.222, 0.180), "w": hw},
            {"c": (0, 0, 0.710), "r": (0.210, 0.170), "w": sw}], m["sash"], segments=16,
           cap_start=False, cap_end=False)
    for i in range(8):  # stars painted on the cloth; panel 7 is the front one
        paint_stars(b, [f for f in range(first, len(b.faces) - 1)
                        if (f - first) % 8 == i and b.face_mats[f] == b._mi(robe)], i)

    # A long friendly head with a painted face.
    head_rings = ((1.075, 0.075, -0.170, 0.060), (1.130, 0.150, -0.205, 0.140),
                  (1.250, 0.180, -0.212, 0.178), (1.385, 0.174, -0.204, 0.185),
                  (1.455, 0.125, -0.140, 0.140))
    loops = []
    for z, half, front, back in head_rings:
        loops.append([b.vert(p, head) for p in (
            (0, front - 0.022, z), (half * 0.84, front + 0.040, z), (half, front * 0.2, z),
            (half * 0.66, back * 0.92, z), (-half * 0.66, back * 0.92, z),
            (-half, front * 0.2, z), (-half * 0.84, front + 0.040, z))])
    faces = []
    for i, (lo, hi) in enumerate(zip(loops, loops[1:])):
        for k in range(7):
            j = (k + 1) % 7
            if k in (0, 6):
                faces.append(len(b.faces))
            b.face((lo[k], lo[j], hi[j], hi[k]), skin)
    b.face(list(reversed(loops[0])), skin)
    b.face(loops[-1], skin)
    saved = P.FACE_X, P.FACE_Z, P.face_image
    P.FACE_X, P.FACE_Z, P.face_image = FACE_X, FACE_Z, face_image
    P.paint_face(b, faces)
    P.FACE_X, P.FACE_Z, P.face_image = saved
    bpy.data.materials["Face"].name = "TratchuarFace"
    # Big rosy wedge nose and ears.
    top, tip = (0, -0.228, 1.285), (0, -0.318, 1.205)
    left, right, under = (0.052, -0.222, 1.192), (-0.052, -0.222, 1.192), (0, -0.232, 1.172)
    for tri in ((top, tip, left), (top, right, tip), (left, tip, under), (tip, right, under)):
        b.poly(tri, mat("TratchuarNose", "d08468", grain="skin"), head)
    for s in (1, -1):
        b.ball((s * 0.190, 0.005, 1.235), (0.028, 0.045, 0.065), skin, 12, 8, head)
    # Hair and beard: a few big flat wedges.
    def wedge(outline, depth, ridge, weights):
        """A faceted slab seen from the front: outline of (x, y, z), with a raised centre."""
        front = [b.vert((x, y, z), weights(z)) for x, y, z in outline]
        back = [b.vert((x, y + depth, z), weights(z)) for x, y, z in outline]
        peak = b.vert(ridge, weights(ridge[2]))
        n = len(outline)
        for i in range(n):
            k = (i + 1) % n
            b.face((peak, front[i], front[k]), beard)
            b.face((front[i], back[i], back[k], front[k]), beard)
        b.face(list(reversed(back)), beard)

    def down_the_front(z):
        if z > 1.12:
            return head
        return {"head": .5, "chest": .5} if z > 1.02 else cw if z > 0.80 else sw

    wedge(((-0.172, -0.196, 1.180), (0.0, -0.205, 1.150), (0.172, -0.196, 1.180),
           (0.190, -0.215, 1.040), (0.095, -0.220, 0.890), (0.0, -0.225, 0.720),
           (-0.095, -0.220, 0.890), (-0.190, -0.215, 1.040)),
          0.075, (0.0, -0.292, 1.030), down_the_front)
    for s in (1, -1):  # mustache: one sharp wing a side
        wedge(((s * 0.004, -0.262, 1.195), (s * 0.110, -0.255, 1.172), (s * 0.245, -0.222, 1.165),
               (s * 0.130, -0.248, 1.100), (s * 0.010, -0.262, 1.118))[::s],
              0.040, (s * 0.075, -0.305, 1.150), lambda z: head)
    b.loft([{"c": (0, 0.135, 0.990), "r": (0.095, 0.045), "w": cw},
            {"c": (0, 0.135, 1.150), "r": (0.205, 0.100), "w": {"head": .6, "chest": .4}},
            {"c": (0, 0.075, 1.420), "r": (0.185, 0.145), "w": head}], beard, segments=12)

    # The hat: wide brim, gold band, tall crown that gives up and flops over.
    n = 8
    for under_side in (False, True):
        inner, outer = [], []
        for i in range(n):
            a = (i + 0.5) / n * math.tau
            x, y = math.sin(a), -math.cos(a)
            lift = 0.045 * max(0.0, -y) ** 2
            drop = 0.008 if under_side else 0.0
            inner.append(b.vert((x * 0.185, y * 0.190, 1.405 - drop), head))
            outer.append(b.vert((x * 0.345, y * 0.335, 1.368 + lift - drop), head))
        for i in range(n):
            k = (i + 1) % n
            quad = (inner[i], outer[i], outer[k], inner[k])
            b.face(list(reversed(quad)) if under_side else quad, robe)
    crown = len(b.faces)
    b.loft([{"c": (0, 0.000, 1.400), "r": (0.205, 0.240), "w": head},
            {"c": (0, 0.000, 1.478), "r": (0.180, 0.188), "w": head, "m": trim},
            {"c": (0, 0.020, 1.700), "r": (0.085, 0.088), "w": head},
            {"c": (0.050, 0.050, 1.860), "r": 0.045, "w": head},
            {"c": (0.200, 0.070, 1.825), "r": 0.006, "w": head}], robe, segments=16)
    for f in range(crown, len(b.faces)):
        c = sum((b.verts[v] for v in b.faces[f]), V()) / len(b.faces[f])
        if b.face_mats[f] == b._mi(robe) and 1.49 < c.z < 1.69:
            paint_stars(b, [f], 8 + round(math.atan2(c.x, -c.y) / (math.tau / 8)) % 8)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        flare = el.lerp(wr, 0.78)
        # Bell sleeves with a gold cuff.
        b.loft([{"c": sh + V((-s * 0.07, 0, -0.01)), "r": 0.092, "w": {"chest": .8, ua: .2}},
                {"c": el, "r": 0.068, "w": {ua: .5, fa: .5}},
                {"c": flare, "r": 0.108, "w": {fa: 1}, "m": robe}], robe, segments=14, cap_end=False)
        b.loft([{"c": el.lerp(wr, 0.66), "r": 0.090, "w": {fa: 1}},
                {"c": flare, "r": 0.111, "w": {fa: 1}}], trim, segments=14, cap_start=False, cap_end=False)
        b.loft([{"c": el.lerp(wr, 0.65), "r": 0.040, "w": {fa: 1}},
                {"c": wr, "r": 0.036, "w": {fa: .5, ha: .5}}], skin, segments=10)
        pc = P.palm(s)
        b.ball(pc, (0.062, 0.068, 0.070), skin, 12, 8, {ha: 1})

        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.loft([{"c": hp, "r": 0.070, "w": {"hips": .5, th: .5}},
                {"c": kn, "r": 0.055, "w": {th: .5, sn: .5}},
                {"c": an, "r": 0.042, "w": {sn: .5, ft: .5}}], m["slipper"], segments=10)
        # Curly-toed slippers with a bobble.
        x = an.x
        b.ball((x, -0.045, 0.052), (0.075, 0.140, 0.055), m["slipper"], 14, 8, {ft: 1})
        b.loft([{"c": (x, -0.140, 0.050), "r": 0.055, "w": {ft: 1}},
                {"c": (x, -0.245, 0.055), "r": 0.028, "w": {ft: 1}},
                {"c": (x, -0.265, 0.130), "r": 0.006, "w": {ft: 1}}], m["slipper"], segments=10)
    return b.make("Tratchuar", smooth=False)


def wand():
    """Held like the bat: origin in the hands, length along +Z."""
    m = _materials()
    b = Builder()
    # Candy-striped stick.
    zs = [-0.11 + i * 0.058 for i in range(11)]
    b.loft([{"c": (0, 0, z), "r": 0.027, "m": m["pink"] if i % 2 else m["white"]}
            for i, z in enumerate(zs)], m["white"], segments=14)
    b.ball((0, 0, -0.125), (0.040, 0.040, 0.035), m["teal"], 12, 8)
    b.ball((0, 0, 0.480), (0.048, 0.048, 0.030), m["teal"], 12, 8)
    star(b, (0, 0, 0.665), 0.215, 0.100, 0.050, m["gold"], m["pink"], turn=True)
    for x in (-0.052, 0.052):
        b.ball((x, 0, 0.665), (0.012, 0.045, 0.045), m["pink"], 12, 6)
    # Ribbons.
    for dx, drop, col in ((-0.075, 0.20, "pink"), (0.070, 0.24, "teal"), (0.020, 0.17, "white")):
        b.loft([{"c": (0, -0.020, 0.470), "r": (0.016, 0.004)},
                {"c": (dx * 0.8, -0.030, 0.470 - drop * 0.45), "r": (0.020, 0.004)},
                {"c": (dx, -0.020, 0.470 - drop), "r": (0.012, 0.004)}], m[col], segments=14)
    return b.make("TratchuarWand", smooth=False)


def clips():
    """An extra reach: wand thrust up and out, held, then a beckoning flick."""
    ready = P.animations()["catch"][0][1]
    up = P.pose(off=(-0.02, 0, 0.0), chest=(-8, -6, -10), head=(-14, -10, 0),
                handR=(-0.60, -0.16, 1.22), elbowR=(-1, 0.3, -0.6), gripR=(-0.55, -0.20, 0.82),
                fistR=(0, -1, 0), handL=(0.44, -0.06, 0.78), fistL=(0.4, -0.2, -0.6),
                footL=(0.17, 0, 0.10), footR=(-0.24, -0.02, 0.10), toeR=(-20, 0, 0))
    flick = P.pose(off=(0, 0, -0.04), chest=(4, -2, -4), head=(0, 0, 0),
                   handR=(-0.36, -0.36, 1.06), elbowR=(-1, 0.2, -0.8), gripR=(-0.15, -0.35, 0.92),
                   fistR=(0, -1, 0), handL=(0.40, -0.10, 0.74), fistL=(0.4, -0.2, -0.6),
                   footL=(0.18, 0, 0.10), footR=(-0.21, 0, 0.10))
    return {"wand_catch": [(0, ready), (7, up), (20, up), (26, flick), (36, ready)]}
