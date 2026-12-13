"""Seamus O'Tawny, an Irish two-way player in a knockoff Los Angeles uniform.

characters.py builds him (seamus.glb) on the player's own skeleton. The white
jersey, its blue script and the blue cap are his own fixed colours and are all
painted into textures; only the pants use TeamPrimary and TeamSecondary.
"""
import math

import bpy
from mathutils import Vector

import player as P
from common import Builder, _grain, mat

V = Vector
BLUE, WHITE = (30, 78, 152), (238, 236, 228)


# ---------------------------------------------------------------- painting
class Canvas:
    """A small painted texture over a rectangle of the model, seen head on."""

    def __init__(self, x0, x1, z0, z1, ppm, colour):
        self.x0, self.x1, self.z0, self.z1 = x0, x1, z0, z1
        self.w, self.h = round((x1 - x0) * ppm), round((z1 - z0) * ppm)
        self.ppm = ppm
        self.px = [[colour] * self.w for _ in range(self.h)]  # row 0 is the bottom

    def dot(self, x, z, r, colour):
        """x, z in metres; r in pixels."""
        cx, cy = (x - self.x0) * self.ppm, (z - self.z0) * self.ppm
        for j in range(int(cy - r - 1), int(cy + r + 2)):
            for i in range(int(cx - r - 1), int(cx + r + 2)):
                if 0 <= i < self.w and 0 <= j < self.h and math.hypot(i + .5 - cx, j + .5 - cy) <= r:
                    self.px[j][i] = colour

    def stroke(self, points, r, colour):
        for (ax, az), (bx, bz) in zip(points, points[1:]):
            n = int(math.hypot(bx - ax, bz - az) * self.ppm * 2) + 1
            for k in range(n + 1):
                self.dot(ax + (bx - ax) * k / n, az + (bz - az) * k / n, r, colour)

    def material(self, name, grain="cloth"):
        g = list(_grain(grain).pixels)
        flat = []
        for y, row in enumerate(self.px):
            for x, c in enumerate(row):
                s = g[((y % 32) * 32 + x % 32) * 4]
                flat.extend((c[0] / 255 * s, c[1] / 255 * s, c[2] / 255 * s, 1.0))
        img = bpy.data.images.new(name, self.w, self.h, alpha=True)
        img.pixels = flat
        img.pack()
        return mat(name, "ffffff", image=img)

    def apply(self, b, faces, m, mirror=False):
        for f in faces:
            pts = [b.verts[v] for v in b.faces[f]]
            b.face_mats[f] = b._mi(m)
            us = [(p.x - self.x0) / (self.x1 - self.x0) for p in pts]
            b.uvs[f] = [(1 - u if mirror else u, (p.z - self.z0) / (self.z1 - self.z0))
                        for u, p in zip(us, pts)]


def jersey_front():
    c = Canvas(-0.26, 0.26, 0.54, 1.06, 300, WHITE)
    c.stroke([(0, 0.54), (0, 1.045)], 2.2, BLUE)                      # placket piping
    c.stroke([(-0.085, 1.050), (0, 1.000), (0.085, 1.050)], 2.6, BLUE)  # collar
    for z in (0.625, 0.745, 0.805, 0.985):
        c.dot(0.014, z, 2.0, (150, 150, 160))
    # "Dodgy", written by hand: letter strokes on a baseline, ten units to an x-height.
    letters = (
        [(1, 17), (0, 0)], [(-1, 15), (3, 19), (9, 18), (13, 13), (12, 6), (7, 1), (0, 0), (-2, 2)],
        [(20, 8), (17, 7), (15, 3), (17, 0), (20, 1), (22, 5), (20, 8), (22, 7), (25, 8)],
        [(33, 7), (30, 8), (27, 5), (27, 1), (30, 0), (33, 3)], [(36, 18), (33, 4), (33, 1), (35, 0), (38, 2)],
        [(46, 7), (43, 8), (40, 5), (40, 1), (43, 1), (46, 4)], [(47, 8), (45, -3), (42, -7), (39, -6), (41, -3), (49, 2)],
        [(52, 8), (50, 2), (52, 0), (55, 2), (58, 8)], [(58, 8), (55, -4), (51, -8), (47, -7)],
        [(47, -7), (38, -9), (24, -8), (14, -6)],
    )
    unit = 0.0068

    def at(x, y):  # slanted, and climbing a little toward the tail
        x, y = x + y * 0.22, y + (x - 29) * 0.11
        return ((x - 30) * unit, 0.890 + y * unit)

    for stroke in letters:
        c.stroke([at(*p) for p in stroke], 2.9, BLUE)
    # A little shamrock under the tail.
    green, sx, sz = (46, 140, 72), 0.135, 0.790
    for dx, dz in ((0, 0.016), (-0.015, -0.006), (0.015, -0.006)):
        c.dot(sx + dx, sz + dz, 4.6, green)
    c.stroke([(sx, sz - 0.004), (sx + 0.008, sz - 0.032)], 1.4, green)
    return c


FONT = {  # 5 x 7 block letters for the name on his back
    "O": "01110 10001 10001 10001 10001 10001 01110", "'": "00100 00100 01000 00000 00000 00000 00000",
    "T": "11111 00100 00100 00100 00100 00100 00100", "A": "01110 10001 10001 11111 10001 10001 10001",
    "W": "10001 10001 10001 10101 10101 11011 10001", "N": "10001 11001 11001 10101 10011 10011 10001",
    "Y": "10001 10001 01010 00100 00100 00100 00100",
}


def jersey_back():
    c = Canvas(-0.26, 0.26, 0.54, 1.06, 200, WHITE)
    name = "O'TAWNY"
    x = (c.w - (len(name) * 12 - 2)) // 2
    for ch in name:
        for row, bits in enumerate(FONT[ch].split()):
            for col, bit in enumerate(bits):
                if bit == "1":
                    for j in range(3):
                        for i in range(2):
                            c.px[90 - row * 3 - j][x + col * 2 + i] = BLUE
        x += 12
    return c


def cap_front():
    """LA in our own slightly crooked lettering, side by side."""
    c = Canvas(-0.17, 0.17, 1.40, 1.60, 400, BLUE)
    tilt = math.radians(10)

    def at(x, z):
        return (x * math.cos(tilt) - z * math.sin(tilt), 1.487 + x * math.sin(tilt) + z * math.cos(tilt))

    for stroke in (
            [(-0.052, 0.042), (-0.052, -0.040), (-0.012, -0.040)],
            [(0.004, -0.040), (0.033, 0.042), (0.062, -0.040)], [(0.016, -0.012), (0.050, -0.012)]):
        c.stroke([at(*p) for p in stroke], 4.2, WHITE)
    return c


def face_image():
    """Painted face: green eyes, ginger brows, freckles and a lopsided grin."""
    w, h = 48, 40
    skin, ink = (232, 176, 140), (60, 34, 26)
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
            px[y][x] = mix(px[y][x], (140, 82, 66), min(0.5 * side + 0.45 * top, 0.7))
    rect(22, 13, 25, 24, (244, 192, 156), 0.6)
    rect(8, 23, 15, 27, (222, 112, 100), 0.35, True)   # ruddy cheeks
    rect(12, 12, 20, 16, (150, 88, 68), 0.35, True)
    for y in range(34, 40):                             # ginger chin stubble
        rect(12, y, 35, y, (186, 92, 40), 0.25 + 0.06 * (y - 34))
    ginger = (176, 78, 30)
    rect(12, 11, 20, 12, ginger, 1.0, True)             # brows, one cocked
    rect(11, 12, 13, 13, ginger, 0.8, True)
    rect(28, 9, 35, 10, ginger)
    rect(28, 11, 33, 12, skin, 0.7)
    rect(13, 17, 20, 20, (240, 234, 222), 1.0, True)    # eyes
    rect(13, 16, 20, 16, ink, 1.0, True)
    rect(16, 17, 19, 20, (58, 130, 82), 1.0, True)
    rect(17, 18, 18, 19, ink, 1.0, True)
    rect(16, 17, 16, 17, (252, 252, 244))
    rect(31, 17, 31, 17, (252, 252, 244))
    for x, y in ((10, 22), (13, 21), (12, 24), (16, 23), (18, 25), (9, 25), (20, 22),
                 (27, 22), (29, 25), (31, 23), (35, 21), (37, 24), (34, 25), (39, 22), (22, 20), (26, 21)):
        rect(x, y, x, y, (176, 100, 62), 0.75)           # freckles
    lip = (104, 36, 34)
    rect(17, 31, 30, 31, lip)                            # grin, hitched up on one side
    rect(30, 30, 32, 30, lip)
    rect(33, 29, 33, 29, lip)
    rect(18, 32, 29, 32, (242, 236, 224))
    rect(19, 33, 28, 33, lip, 0.8)
    rect(16, 30, 16, 30, lip, 0.8)
    img = bpy.data.images.new("seamus_face", w, h, alpha=True)
    flat = []
    for row in reversed(px):
        for c in row:
            flat.extend([c[0] / 255, c[1] / 255, c[2] / 255, 1.0])
    img.pixels = flat
    img.pack()
    return img


# ---------------------------------------------------------------- mesh
def stripe(b, faces, s, m):
    """Split each outward-facing panel of a leg in three and colour the middle."""
    for f in list(faces):
        ids = b.faces[f]
        pts = [b.verts[v] for v in ids]
        normal = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
        if len(ids) != 4 or normal.x * s < 0.8:
            continue
        a, c, d, e = ids  # lower pair a, c then upper pair d, e
        cut = []
        for lo, hi in ((a, c), (e, d)):
            cut.append([b.vert(b.verts[lo].lerp(b.verts[hi], t), b.weights[lo]) for t in (0.34, 0.66)])
        (l1, l2), (u1, u2) = cut
        b.faces[f] = [a, l1, u1, e]
        for quad, colour in (([l1, l2, u2, u1], m), ([l2, c, d, u2], b.mats[b.face_mats[f]])):
            b.face(quad, colour)


def mesh():
    skin = mat("SeamusSkin", "e8b08c", grain="skin")
    skin_dark = mat("SeamusSkinDark", "cc8a6a", grain="skin")
    jersey = mat("SeamusJersey", "eeece4", grain="cloth")
    blue = mat("SeamusBlue", "1e4e98", grain="cloth")
    shade = mat("SeamusBrim", "183a6c", grain="cloth")
    pants = mat("TeamPrimary", "b8452f", grain="cloth")
    trim = mat("TeamSecondary", "d6ad52", grain="cloth")
    shoe = mat("SeamusShoes", "2c2a30", grain="leather")
    hair = mat("SeamusHair", "b4541e", grain="wood")

    b = Builder()
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    b.loft([  # seat of the pants, under the loose jersey
        {"c": (0, 0, 0.50), "r": (0.130, 0.095), "w": hw},
        {"c": (0, 0, 0.56), "r": (0.180, 0.130), "w": hw},
        {"c": (0, 0, 0.66), "r": (0.170, 0.125), "w": hw},
    ], pants, segments=18, power=0.9)
    torso = len(b.faces)
    b.loft([
        {"c": (0, -0.004, 0.555), "r": (0.214, 0.162), "w": hw, "m": blue},
        {"c": (0, -0.004, 0.578), "r": (0.212, 0.160), "w": hw, "m": blue},
        {"c": (0, -0.006, 0.71), "r": (0.192, 0.146), "w": {"hips": .5, "spine": .5}},
        {"c": (0, -0.006, 0.79), "r": (0.190, 0.144), "w": sw},
        {"c": (0, -0.004, 0.945), "r": (0.240, 0.140), "w": cw},
        {"c": (0, 0, 1.020), "r": (0.200, 0.115), "w": cw},
        {"c": (0, 0, 1.045), "r": (0.092, 0.082), "w": cw, "m": blue},
        {"c": (0, 0, 1.085), "r": (0.082, 0.076), "w": {"head": .7, "chest": .3}, "m": skin},
    ], jersey, segments=18, power=0.9)

    def facing(faces, m, sign):
        out = []
        for f in faces:
            pts = [b.verts[v] for v in b.faces[f]]
            n = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
            if b.face_mats[f] == b._mi(m) and n.y * sign > 0.35:
                out.append(f)
        return out

    body = range(torso, len(b.faces))
    front, back = facing(body, jersey, -1), facing(body, jersey, 1)
    art = jersey_front()
    art.apply(b, front, art.material("SeamusFrontText"))
    art = jersey_back()
    art.apply(b, back, art.material("SeamusBackText"), mirror=True)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        b.loft([  # white sleeve with a blue band, then a bare arm
            {"c": sh - d1 * 0.10, "r": 0.050, "w": {"chest": .8, ua: .2}},
            {"c": sh - d1 * 0.035, "r": 0.080, "w": {"chest": .4, ua: .6}},
            {"c": sh + d1 * 0.04, "r": 0.084, "w": {ua: 1}},
            {"c": sh + d1 * 0.12, "r": 0.078, "w": {ua: 1}},
            {"c": sh + d1 * 0.155, "r": 0.079, "w": {ua: 1}, "m": blue},
            {"c": sh + d1 * 0.16, "r": 0.052, "w": {ua: 1}, "m": blue},
            {"c": el, "r": 0.050, "w": {ua: .5, fa: .5}, "m": skin},
            {"c": el + d2 * 0.07, "r": 0.064, "w": {fa: 1}, "m": skin},
            {"c": el + d2 * 0.16, "r": 0.054, "w": {fa: 1}, "m": skin},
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
        b.loft([  # long, straight pants down over the shoes
            {"c": hp + V((0, 0, 0.02)), "r": 0.082, "w": {"hips": .6, th: .4}},
            {"c": hp.lerp(kn, 0.4), "r": 0.090, "w": {th: 1}},
            {"c": kn, "r": 0.080, "w": {th: .5, sn: .5}},
            {"c": an + V((0, 0, 0.015)), "r": 0.076, "w": {sn: 1}},
        ], pants, segments=14, cap_start=False)
        stripe(b, range(leg, len(b.faces)), s, trim)
        fx = s * 0.142
        b.ball((fx, -0.055, 0.068), (0.086, 0.148, 0.068), shoe, 16, 10, {ft: 1}, power=0.85)
        b.ball((fx, -0.135, 0.070), (0.090, 0.080, 0.070), shoe, 14, 9, {ft: 1})
        b.ball((fx, -0.065, 0.022), (0.094, 0.168, 0.022), jersey, 16, 6, {ft: 1}, power=0.8)

    # The house head and cap, with his own face, and the monogram painted on.
    saved = P.face_image
    P.face_image = face_image
    head = len(b.faces)
    P.head_mesh(b, skin, skin_dark, None, None, hair, None, blue, shade)
    P.face_image = saved
    bpy.data.materials["Face"].name = "SeamusFace"
    b.faces.pop()  # the prototype's raised emblem
    b.face_mats.pop()
    crown = [f for f in facing(range(head, len(b.faces)), blue, -1)
             if all(b.verts[v].z > 1.38 and b.verts[v].y > -0.33 for v in b.faces[f])]
    art = cap_front()
    art.apply(b, crown, art.material("SeamusCapText"))

    pivot = V((0, 0, 1.06))
    for i, w in enumerate(b.weights):
        if w == {"head": 1}:
            b.verts[i] = pivot + (b.verts[i] - pivot) * 0.82
    return b.make("Seamus", smooth=False)
