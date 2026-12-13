"""The Knight: a broad catcher sealed in plate, with a tabard in team colours.

characters.py builds him (knight.glb) on wider joints than the player's and adds
a "crouch" clip. Rivets, plate edges and dents are painted into one texture, so
the armour is a few big facets. The tabard and belt use TeamPrimary and
TeamSecondary.
"""
import math
import random

import bpy
from mathutils import Vector

import player as P
from common import Builder, mat
from seamus import Canvas

V = Vector
JOINTS = dict(SHOULDER=(0.300, 0, 0.955), ELBOW=(0.480, 0.015, 0.790), WRIST=(0.635, 0, 0.630),
              THIGH=(0.140, 0, 0.58), KNEE=(0.165, -0.012, 0.345), ANKLE=(0.180, 0, 0.10))
TILES, SIZE = 4, 64
STEEL, LIGHT, SEAM = (150, 158, 172), (206, 214, 226), (58, 62, 74)


def plate_image():
    """Four plates in a row: each has a lit top edge, a dark seam and two rivets.
    Tile 0 is clean, 1 dented, 2 scratched, 3 layered lames for the joints."""
    rnd = random.Random("knight")
    w = SIZE * TILES
    px = [[STEEL] * w for _ in range(SIZE)]  # row 0 is the bottom

    def shade(c, k):
        return tuple(min(max(v * k, 0), 255) for v in c)

    for t in range(TILES):
        ox = t * SIZE
        for y in range(SIZE):
            for x in range(SIZE):
                sheen = 0.90 + 0.20 * math.exp(-((x - 24) / 14) ** 2) + 0.08 * (y / SIZE - 0.5)
                c = shade(STEEL, sheen + rnd.uniform(-0.035, 0.035))
                if y >= SIZE - 4:
                    c = LIGHT
                if y < 4:
                    c = SEAM
                elif y < 7:
                    c = LIGHT
                if x < 2 or x >= SIZE - 2:
                    c = shade(c, 0.72)
                if t == 3 and y % 16 < 3:
                    c = SEAM
                elif t == 3 and y % 16 < 5:
                    c = LIGHT
                px[y][ox + x] = c

        def disc(cx, cy, r, colour):
            for y in range(SIZE):
                for x in range(SIZE):
                    if math.hypot(x + .5 - cx, y + .5 - cy) <= r:
                        px[y][ox + x] = colour

        if t != 3:
            for cx in (11, 53):
                disc(cx, 12.5, 4.6, SEAM)
                disc(cx, 14, 4.0, STEEL)
                disc(cx - 1, 15.5, 1.8, (236, 240, 248))
        if t == 1:  # dents: shadow above, light catching the lower lip
            for cx, cy, r in ((40, 40, 9), (20, 27, 5)):
                disc(cx, cy - 2, r, LIGHT)
                disc(cx, cy, r, (104, 110, 124))
                disc(cx + 1, cy - 1.5, r * 0.6, (132, 140, 154))
        if t == 2:  # scratches
            for x0, y0, n in ((14, 46, 20), (22, 40, 14), (36, 22, 16)):
                for i in range(n):
                    px[y0 - i // 2][ox + x0 + i] = LIGHT
                    px[y0 - i // 2 - 1][ox + x0 + i] = SEAM
    img = bpy.data.images.new("knight_plate", w, SIZE, alpha=True)
    flat = []
    for row in px:
        for c in row:
            flat.extend((c[0] / 255, c[1] / 255, c[2] / 255, 1.0))
    img.pixels = flat
    img.pack()
    return img


def helm_front():
    """No face: an eye slit, a ridge down the middle and breathing holes."""
    c = Canvas(-0.20, 0.20, 1.04, 1.52, 250, STEEL)
    c.stroke([(0, 1.06), (0, 1.50)], 4.0, LIGHT)
    c.stroke([(0.013, 1.06), (0.013, 1.50)], 1.5, SEAM)
    c.stroke([(-0.19, 1.340), (0.19, 1.340)], 4.0, LIGHT)   # brow band
    c.stroke([(-0.125, 1.290), (0.125, 1.290)], 6.0, (16, 14, 20))  # the slit
    c.stroke([(-0.125, 1.266), (0.125, 1.266)], 2.0, LIGHT)
    for s in (1, -1):
        for row, col in ((0, 0), (0, 1), (0, 2), (1, 0), (1, 1), (1, 2), (2, 0), (2, 1)):
            c.dot(s * (0.040 + col * 0.030), 1.205 - row * 0.032, 2.6, (24, 22, 30))
        for x, z in ((0.155, 1.34), (0.085, 1.34), (0.14, 1.09), (0.06, 1.09)):
            c.dot(s * x, z, 3.2, SEAM)
            c.dot(s * x - 0.003, z + 0.004, 1.6, (236, 240, 248))
    return c


def mesh():
    steel = mat("KnightPlate", "ffffff", image=plate_image())
    mail = mat("KnightMail", "4c505c", grain="leather")
    boot = mat("KnightBoot", "626874", grain="leather")
    tabard = mat("TeamPrimary", "b8452f", grain="cloth")
    trim = mat("TeamSecondary", "d6ad52", grain="cloth")

    b = Builder()
    hw, sw, cw, head = {"hips": 1}, {"spine": 1}, {"chest": 1}, {"head": 1}
    b.loft([  # a barrel of a cuirass
        {"c": (0, 0, 0.485), "r": (0.165, 0.130), "w": hw, "m": mail},
        {"c": (0, 0, 0.575), "r": (0.240, 0.185), "w": hw},
        {"c": (0, -0.004, 0.700), "r": (0.235, 0.190), "w": {"hips": .5, "spine": .5}},
        {"c": (0, -0.008, 0.800), "r": (0.265, 0.215), "w": sw},
        {"c": (0, -0.004, 0.940), "r": (0.320, 0.220), "w": cw},
        {"c": (0, 0, 1.030), "r": (0.270, 0.180), "w": cw},
        {"c": (0, 0, 1.075), "r": (0.140, 0.125), "w": cw, "m": mail},
    ], steel, segments=18, power=0.9)

    # The helm: a sealed bucket.
    helm = len(b.faces)
    b.loft([
        {"c": (0, -0.004, 1.040), "r": (0.175, 0.170), "w": head},
        {"c": (0, -0.008, 1.160), "r": (0.205, 0.215), "w": head},
        {"c": (0, -0.004, 1.400), "r": (0.205, 0.210), "w": head},
        {"c": (0, 0.004, 1.480), "r": (0.170, 0.175), "w": head},
        {"c": (0, 0.008, 1.520), "r": (0.085, 0.090), "w": head},
    ], steel, segments=18, power=0.9)
    front = []
    for f in range(helm, len(b.faces)):
        pts = [b.verts[v] for v in b.faces[f]]
        if (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized().y < -0.35:
            front.append(f)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        b.loft([
            {"c": sh - d1 * 0.08, "r": 0.075, "w": {"chest": .7, ua: .3}},
            {"c": sh + d1 * 0.08, "r": 0.090, "w": {ua: 1}},
            {"c": el, "r": 0.074, "w": {ua: .5, fa: .5}},
        ], mail, segments=12)
        b.loft([
            {"c": el + d2 * 0.01, "r": 0.078, "w": {fa: 1}},
            {"c": el.lerp(wr, 0.65), "r": 0.094, "w": {fa: 1}},
            {"c": wr, "r": 0.070, "w": {fa: .7, ha: .3}},
        ], steel, segments=12)
        b.ball(sh + V((s * 0.015, 0, 0.012)), (0.135, 0.150, 0.110), steel, 14, 8, {ua: .6, "chest": .4})
        b.ball(el, (0.090, 0.095, 0.088), steel, 12, 8, {ua: .5, fa: .5})
        rot = d2.to_track_quat("Z", "Y").to_matrix()
        pc = P.palm(s)
        b.ball(pc, (0.082, 0.092, 0.086), boot, 12, 8, {ha: 1}, rot, power=0.85)
        b.ball(pc + V((-s * 0.042, -0.070, 0.012)), (0.034, 0.038, 0.048), boot, 10, 7, {ha: 1}, rot)

        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.loft([
            {"c": hp + V((0, 0, 0.02)), "r": 0.100, "w": {"hips": .6, th: .4}},
            {"c": hp.lerp(kn, 0.4), "r": 0.116, "w": {th: 1}},
            {"c": kn, "r": 0.084, "w": {th: .5, sn: .5}},
        ], steel, segments=12)
        b.loft([
            {"c": kn, "r": 0.080, "w": {th: .5, sn: .5}},
            {"c": kn.lerp(an, 0.35), "r": 0.108, "w": {sn: 1}},
            {"c": an + V((0, 0, 0.01)), "r": 0.078, "w": {sn: 1}},
        ], steel, segments=12)
        b.ball(kn + V((0, -0.065, 0)), (0.074, 0.050, 0.080), steel, 12, 8, {th: .5, sn: .5})
        fx = an.x
        b.ball((fx, -0.050, 0.070), (0.100, 0.150, 0.070), boot, 16, 10, {ft: 1}, power=0.85)
        b.ball((fx, -0.140, 0.062), (0.092, 0.080, 0.062), steel, 14, 9, {ft: 1})

    # The tabard: a front and a back flap over the plate, split so each half
    # of the hem follows its own leg.
    def flap(face_y, rows):
        """rows: (z, half width, y). face_y is -1 for the front, 1 for the back."""
        grid = []
        for z, half, y in rows:
            row = []
            for x in (-half, 0, half):
                if z >= 0.9:
                    w = cw
                elif z >= 0.75:
                    w = sw
                elif z >= 0.6:
                    w = hw
                else:
                    share = 0.65 if z < 0.45 else 0.4
                    if x == 0:
                        w = {"hips": 1 - share, "thigh.L": share / 2, "thigh.R": share / 2}
                    else:
                        w = {"hips": 1 - share, f"thigh.{'L' if x > 0 else 'R'}": share}
                row.append(b.vert((x, face_y * y, z), w))
            grid.append(row)
        for i, (top, low) in enumerate(zip(grid, grid[1:])):
            colour = trim if i == len(grid) - 2 else tabard
            for k in (0, 1):
                quad = (low[k], low[k + 1], top[k + 1], top[k])
                b.face(quad if face_y < 0 else tuple(reversed(quad)), colour)

    flap(-1, ((1.045, 0.120, 0.180), (0.950, 0.160, 0.245), (0.800, 0.160, 0.238), (0.690, 0.165, 0.222),
              (0.575, 0.170, 0.222), (0.400, 0.185, 0.232), (0.345, 0.190, 0.238)))
    flap(1, ((1.045, 0.120, 0.170), (0.950, 0.160, 0.238), (0.800, 0.160, 0.228), (0.690, 0.165, 0.212),
             (0.575, 0.170, 0.212), (0.400, 0.185, 0.228), (0.345, 0.190, 0.234)))
    b.loft([{"c": (0, -0.004, 0.655), "r": (0.262, 0.245), "w": hw},
            {"c": (0, -0.004, 0.725), "r": (0.262, 0.245), "w": {"hips": .5, "spine": .5}}],
           trim, segments=18, power=0.9, cap_start=False, cap_end=False)

    # Lay one plate on every steel face: loft and ball quads run round, then up.
    rnd = random.Random("plates")
    si = b._mi(steel)
    for f, ids in enumerate(b.faces):
        if b.face_mats[f] != si:
            continue
        tile = rnd.choices((0, 1, 2), (6, 2, 2))[0]
        if len(ids) == 4:
            z = [b.verts[v].z for v in ids]
            uv = [(0, 0), (1, 0), (1, 1), (0, 1)]
            if z[0] + z[1] > z[2] + z[3]:
                uv = [(u, 1 - v) for u, v in uv]
        else:  # caps and poles: the plain middle of a plate
            tile = 0
            uv = [(0.5 + 0.22 * math.cos(math.tau * i / len(ids)),
                   0.55 + 0.22 * math.sin(math.tau * i / len(ids))) for i in range(len(ids))]
        b.uvs[f] = [((tile + 0.01 + 0.98 * u) / TILES, v) for u, v in uv]
    art = helm_front()
    art.apply(b, front, art.material("KnightHelm", "skin"))
    return b.make("Knight", smooth=False)


def clips():
    """The catcher's squat, mitt held up as a target."""
    def squat(dz):
        return P.pose(off=(0, 0.06, -0.25 + dz), chest=(0, 14, 0), head=(0, -6, 0),
                      handL=(0.10, -0.30, 0.66 + dz), elbowL=(1, 0.2, -0.6), gripL=(0, -1, 0), fistL=(0.1, -0.1, 1),
                      handR=(-0.34, 0.02, 0.44 + dz), fistR=(0, -0.3, -1),
                      footL=(0.27, -0.04, 0.10), footR=(-0.27, -0.04, 0.10),
                      toeL=(22, 0, 0), toeR=(-22, 0, 0), kneeL=(0.7, -1, 0), kneeR=(-0.7, -1, 0))
    return {"crouch": [(0, squat(0)), (20, squat(-0.012)), (40, squat(0))]}
