"""Grok: a boxy, putty-painted factory robot in a team jersey and a ballcap
her antenna pokes through, with 1-bit kawaii pixel art on her face screen.

characters.py builds her (grok.glb) on the player's skeleton with wider
shoulders. Her right forearm is a two-wheel ball launcher (a pitching machine
from the elbow down) and her left is a real, working hand. So:
  - she has no glove: she catches with the left hand, which is glove-sized,
  - the launcher is one rigid barrel on forearm.R, pivoting only at the elbow;
    throws leave from its muzzle, straight on from the elbow through the wrist,
  - she swings one-handed, left hand only: her bat_socket hangs off hand.L, not
    hand.R, and her swing and batting stance keep the launcher tucked at her side,
  - her fielder's throw is a custom clip: aim the launcher, fire, recoil.
The uniform (jersey and cap) uses TeamPrimary and TeamSecondary; panel seams,
rivets, the face screen and the hazard stripes are painted textures.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector

import player as P
from common import Builder, mat

V = Vector
# Wider, squarer shoulders than the player's; the rest is the player's frame.
JOINTS = dict(SHOULDER=(0.255, 0, 0.965), ELBOW=(0.415, 0.015, 0.785), WRIST=(0.570, 0, 0.615),
              THIGH=(0.125, 0, 0.58), KNEE=(0.140, -0.012, 0.345), ANKLE=(0.150, 0, 0.10))
PUTTY = (214, 204, 178)
HEAD_TOP = V((0, 0, 1.42))
MUZZLE = 0.19  # the muzzle's mouth, metres past the right wrist along the forearm
HOLD = 0.21    # where a held ball sits, half out of the mouth (ModelDB.HOLD_REACH in the game)
RIGID = True   # the launcher is all forearm: the ball is placed along the forearm, not the hand


def _image(name, w, h, px, repeat=True):
    img = bpy.data.images.new(name, w, h, alpha=True)
    flat = []
    for y in range(h):
        for x in range(w):
            c = px(x, y)
            flat.extend((c[0] / 255, c[1] / 255, c[2] / 255, 1.0))
    img.pixels = flat
    img.pack()
    m = mat(name, "ffffff", image=img)
    if repeat:
        next(n for n in m.node_tree.nodes if n.type == "TEX_IMAGE").extension = "REPEAT"
    return m


def steel_image():
    """Chipped putty-coloured enamel: soft grime, a pair of rivets and the odd
    chip down to bare metal. It tiles every 20 cm, so no panel seams (they
    read as bricks)."""
    n = 32
    rnd = random.Random("grok-steel")
    coarse = [[rnd.uniform(-1, 1) for _ in range(5)] for _ in range(5)]
    chips = {(rnd.randrange(2, 30), rnd.randrange(2, 30)) for _ in range(3)}

    def blotch(x, y):
        u, v = x / n * 4, y / n * 4
        i, j = int(u), int(v)
        fu, fv = u - i, v - j
        a = coarse[j % 4][i % 4] * (1 - fu) + coarse[j % 4][(i + 1) % 4] * fu
        b = coarse[(j + 1) % 4][i % 4] * (1 - fu) + coarse[(j + 1) % 4][(i + 1) % 4] * fu
        return a * (1 - fv) + b * fv

    def px(x, y):
        k = 1 + 0.05 * blotch(x, y) + rnd.uniform(-0.02, 0.02)
        c = PUTTY
        for rx, ry in ((5, 27), (26, 27)):
            d = math.hypot(x - rx, y - ry)
            if d < 1.5:
                c, k = (190, 180, 156), 1.10 if x <= rx and y >= ry else 0.86
        if (x, y) in chips or (x - 1, y) in chips:
            c, k = (110, 110, 114), 1
        return tuple(min(255, v * k) for v in c)
    return _image("GrokSteel", n, n, px)


def hazard_image():
    """Yellow and black safety stripes on the launcher."""
    def px(x, y):
        return (232, 178, 36) if ((x + y) // 8) % 2 else (38, 34, 30)
    return _image("GrokHazard", 32, 32, px)


# 1-bit sprites for the face screen ('#' is a lit cell)
EYE = """
##................
..#...########....
...############...
...##############.
..##..######..###.
.#...########.....
.....###..####....
.....###..####....
.....#########....
......#######.....
..................
.......######.....
"""
WINK = """
.................#
................#.
.......######..#..
.....##########.#.
...###......#####.
..##..........###.
.##.............#.
#.................
"""
BROW_L = """
.....########...
..###........##.
.#..............
#...............
"""
BROW_R = """
.....#######....
.####.......###.
#..............#
"""
LIPS = """
.................#
.......###..###.#.
....############..
..##############..
.#..............#.
..###..#########..
...##..########...
....##########....
......######......
"""
HEART = """
##.##
#####
.###.
..#..
"""

def _sprite(lit, art, x0, y0):
    for y, row in enumerate(art.strip("\n").split("\n")):
        for x, ch in enumerate(row):
            if ch == "#":
                lit.add((x0 + x, y0 + y))

def face_image():
    """The face screen: a monochrome LCD showing 1-bit anime pixel art, a
    glamorous face with a side-swept fringe, one heavy-lidded winged eye, a
    wink, a glossy smirk, a beauty mark, blush and a heart, in dark ink on a
    lit panel like a pocket LCD. The hair is a polygon supersampled and
    thresholded down to the 64x44 cell grid; the features are hand-placed
    sprites. Every art pixel is one cell of the panel with a thin gap round
    it, and the glass has a faint vignette and a diagonal glare."""
    cols, rows, cell, S = 64, 44, 4, 4
    hair = [(0, 0), (64, 0), (64, 34), (61.2, 34), (60.6, 16), (58, 9), (53, 6.5), (49, 8.5), (45, 5.5), (39, 5),
            (34, 7.5), (30, 5), (24, 9), (20.5, 6.5), (14, 11.5), (9.5, 9), (5.5, 13), (3.4, 17), (2.8, 34), (0, 34)]
    parts = (((23, 1.5), (18, 9.5)), ((37, 1), (32, 6.5)), ((51, 1), (47, 7.5)), ((9, 3), (5, 11)))

    def inside(x, y):
        hit = False
        for (x0, y0), (x1, y1) in zip(hair, hair[1:] + hair[:1]):
            if (y0 > y) != (y1 > y) and x < x0 + (y - y0) * (x1 - x0) / (y1 - y0):
                hit = not hit
        return hit

    def near(x, y, a, b, r):
        (ax, ay), (bx, by) = a, b
        t = max(0, min(1, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)))
        return (x - ax - t * (bx - ax)) ** 2 + (y - ay - t * (by - ay)) ** 2 < r * r

    lit = set()  # inked cells. The hair: a side-swept fringe and two locks, 4x4 supersampled
    for y in range(rows):
        for x in range(cols):
            n = sum(inside(px, py) and not any(near(px, py, a, b, .45) for a, b in parts)
                    for px, py in ((x + (i + .5) / S, y + (j + .5) / S) for i in range(S) for j in range(S)))
            if n * 255 >= 110 * S * S:
                lit.add((x, y))
    _sprite(lit, BROW_L, 10, 11)
    _sprite(lit, EYE, 8, 17)
    _sprite(lit, BROW_R, 39, 13)
    _sprite(lit, WINK, 38, 19)
    _sprite(lit, LIPS, 23, 31)
    _sprite(lit, HEART, 54, 28)
    lit.add((27, 29))                      # beauty mark
    for x0 in (11, 14, 17, 43, 46, 49):    # blush
        lit.update({(x0 + 1, 28), (x0, 29)})
    for cx, cy, r in ((58, 39, 2), (7, 38, 1)):
        lit.update({(cx + k, cy) for k in range(-r, r + 1)} | {(cx, cy + k) for k in range(-r, r + 1)})

    on, off, gap = (14, 34, 34), (150, 228, 200), (104, 168, 146)  # dark ink on a lit panel, like a pocket LCD
    w, h = cols * cell, rows * cell
    flat = []
    for y in range(h):
        top = h - 1 - y  # Blender rows run bottom up
        for x in range(w):
            cx, cy = x // cell, top // cell
            c = gap if x % cell == cell - 1 or top % cell == cell - 1 else (on if (cx, cy) in lit else off)
            u, v = x / w, top / h
            k = 1 - 0.30 * ((u - .5) ** 2 + (v - .5) ** 2) * 2.2  # vignette
            g = u * 0.75 + v * 0.45  # glare: a soft band across the glass
            glare = 16 * max(0, 1 - abs(g - 0.36) / 0.07) + 7 * max(0, 1 - abs(g - 0.50) / 0.03)
            flat.extend(tuple(min(255, ch * k + glare) / 255 for ch in c) + (1.0,))
    img = bpy.data.images.new("grok_face", w, h, alpha=True)
    img.pixels = flat
    img.pack()
    m = mat("GrokFace", "ffffff", image=img)
    tree = m.node_tree
    tex = next(n for n in tree.nodes if n.type == "TEX_IMAGE")
    tex.interpolation = "Closest"
    bsdf = tree.nodes["Principled BSDF"]
    tree.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 0.5
    bsdf.inputs["Roughness"].default_value = 0.25  # glass
    bsdf.inputs["Specular IOR Level"].default_value = 0.5
    return m


def lamp():
    m = mat("GrokLamp", "ff9a2a")
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.45, 0.06, 1)
    bsdf.inputs["Emission Strength"].default_value = 2.0
    return m


def frame_along(d):
    """Columns: across (outward-ish), forward (-Y), along d."""
    d = d.normalized()
    fwd = V((0, -1, 0))
    fwd = (fwd - d * fwd.dot(d)).normalized()
    side = fwd.cross(d).normalized()
    return Matrix((side, fwd, d)).transposed(), side, fwd


def quad(b, corners, m, w):
    """A quad with a full 0..1 UV (corners: bottom-left, bottom-right, top-right, top-left)."""
    b.uvs[len(b.faces)] = [(0, 0), (1, 0), (1, 1), (0, 1)]
    b.poly(corners, m, w)


def mesh():
    steel = steel_image()
    hazard = hazard_image()
    face = face_image()
    glow = lamp()
    joint = mat("GrokJoint", "4a4c54", grain="leather")
    rubber = mat("GrokRubber", "232327", grain="leather")
    jersey = mat("TeamPrimary", "b8452f", grain="cloth")
    trim = mat("TeamSecondary", "d6ad52", grain="cloth")

    b = Builder()
    hw, sw, cw, hd = {"hips": 1}, {"spine": 1}, {"chest": 1}, {"head": 1}

    # Pelvis block, a corrugated waist, and the chassis under a team jersey.
    b.loft([{"c": (0, 0, 0.46), "r": (0.150, 0.115), "w": hw},
            {"c": (0, 0, 0.53), "r": (0.200, 0.150), "w": hw},
            {"c": (0, 0, 0.64), "r": (0.200, 0.150), "w": hw},
            {"c": (0, 0, 0.67), "r": (0.150, 0.115), "w": hw}], steel, segments=12)
    for k, z in enumerate((0.64, 0.68, 0.72, 0.76)):
        b.loft([{"c": (0, 0, z), "r": 0.105 if k % 2 else 0.120, "w": sw},
                {"c": (0, 0, z + 0.045), "r": 0.105 if k % 2 else 0.120, "w": sw}], joint, segments=12)
    b.loft([{"c": (0, -0.004, 0.765), "r": (0.255, 0.170), "w": sw},
            {"c": (0, -0.004, 0.790), "r": (0.265, 0.180), "w": {"spine": .5, "chest": .5}, "m": trim},
            {"c": (0, -0.004, 0.805), "r": (0.270, 0.182), "w": cw, "m": trim},
            {"c": (0, -0.004, 0.990), "r": (0.330, 0.200), "w": cw},
            {"c": (0, 0, 1.050), "r": (0.300, 0.185), "w": cw},
            {"c": (0, 0, 1.065), "r": (0.150, 0.110), "w": cw, "m": trim}], jersey, segments=12)
    # A boxy power pack out the back of the jersey, with two vent slats.
    b.box((0, 0.170, 0.920), (0.240, 0.070, 0.200), steel, cw)
    for z in (0.895, 0.945):
        b.box((0, 0.208, z), (0.180, 0.012, 0.018), joint, cw)
    # A little chest hatch under the jersey's collar: a serial plate.
    b.box((0, -0.165, 1.000), (0.090, 0.012, 0.040), steel, cw)

    # Neck and head: a putty box with a dark face screen, bolt ears, an antenna.
    b.loft([{"c": (0, 0, 1.040), "r": 0.075, "w": cw}, {"c": (0, 0, 1.110), "r": 0.075, "w": hd}],
           joint, segments=12)
    b.loft([{"c": (0, 0.004, 1.090), "r": (0.225, 0.205), "w": hd},
            {"c": (0, 0.004, 1.150), "r": (0.245, 0.215), "w": hd},
            {"c": (0, 0.004, 1.385), "r": (0.245, 0.215), "w": hd}], steel, segments=12)
    fy = -0.215 * 0.826  # the flat front of that box
    b.box((0, fy - 0.006, 1.255), (0.330, 0.016, 0.230), joint, hd)  # screen bezel
    quad(b, [(-0.150, fy - 0.0145, 1.155), (0.150, fy - 0.0145, 1.155),
             (0.150, fy - 0.0145, 1.355), (-0.150, fy - 0.0145, 1.355)], face, hd)
    b.box((0.120, fy - 0.003, 1.118), (0.016, 0.008, 0.010), mat("GrokPowerLed", "52f0a0"), hd)  # power light
    for s in (1, -1):
        b.ball((s * 0.212, 0.0, 1.255), (0.030, 0.055, 0.055), joint, 12, 8, hd)
        b.ball((s * 0.236, 0.0, 1.255), (0.012, 0.030, 0.030), glow, 10, 6, hd)
    # Ballcap on top, team colours; the antenna comes straight through it.
    b.loft([{"c": (0, 0.010, 1.370), "r": (0.252, 0.245), "w": hd},
            {"c": (0, 0.014, 1.470), "r": (0.232, 0.226), "w": hd},
            {"c": (0, 0.020, 1.535), "r": (0.140, 0.140), "w": hd}], jersey, segments=18, power=1.25)
    b.ball((0, 0.024, 1.540), (0.030, 0.030, 0.018), trim, 10, 6, hd)
    y0, y1 = -0.205, -0.360
    top = [(-0.200, y0, 1.410), (0.200, y0, 1.410), (0.155, y1, 1.390), (-0.155, y1, 1.390)]
    bot = [(x, y, z - 0.022) for x, y, z in top]
    b.poly(top[::-1], jersey, hd)
    b.poly(bot, trim, hd)
    for i in range(4):
        j = (i + 1) % 4
        b.poly((top[i], top[j], bot[j], bot[i]), jersey, hd)
    b.loft([{"c": (0.095, 0.060, 1.47), "r": 0.012, "w": hd},
            {"c": (0.105, 0.070, 1.66), "r": 0.008, "w": hd}], joint, segments=8)
    b.ball((0.105, 0.070, 1.68), (0.026, 0.026, 0.026), glow, 10, 6, hd)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        # Shoulder block, a hydraulic upper arm and a ball elbow.
        b.box(sh + V((s * 0.035, 0, 0.035)), (0.170, 0.190, 0.130), steel, {ua: 1},
              Matrix.Rotation(-s * 0.35, 3, "Y"))
        b.loft([{"c": sh, "r": 0.050, "w": {ua: 1}}, {"c": el - d1 * 0.03, "r": 0.050, "w": {ua: 1}}],
               joint, segments=10)
        b.ball(el, (0.062, 0.062, 0.062), joint, 12, 8, {ua: 1})
        rot, out, fwd = frame_along(d2)
        if s == 1:
            # The real hand: a steel forearm and a big three-fingered hand.
            b.loft([{"c": el + d2 * 0.03, "r": 0.060, "w": {fa: 1}},
                    {"c": el + d2 * 0.10, "r": 0.070, "w": {fa: 1}},
                    {"c": wr - d2 * 0.02, "r": 0.058, "w": {fa: 1}}], steel, segments=12)
            b.ball(wr, (0.045, 0.045, 0.045), joint, 10, 6, {ha: 1})
            b.box(wr + d2 * 0.065, (0.110, 0.060, 0.100), steel, {ha: 1}, rot)
            for k in (-1, 0, 1):
                across = out * (k * 0.036)
                b.box(wr + d2 * 0.140 + across + fwd * 0.005, (0.030, 0.034, 0.060), joint, {ha: 1}, rot)
                b.box(wr + d2 * 0.172 + across + fwd * 0.040, (0.030, 0.050, 0.030), steel, {ha: 1}, rot)
            inner = -out if out.x * s > 0 else out
            b.box(wr + d2 * 0.060 + inner * 0.062 + fwd * 0.030, (0.030, 0.030, 0.070), joint, {ha: 1},
                  Matrix.Rotation(0.5, 3, fwd) @ rot)
        else:
            # The launcher: one rigid octagonal barrel from the elbow to the
            # muzzle (all on forearm.R, so it only pivots at the elbow), a feed
            # hopper on top and a pair of rubber throwing wheels near the end.
            mz = wr + d2 * MUZZLE
            b.loft([{"c": el + d2 * 0.02, "r": 0.080, "w": {fa: 1}},
                    {"c": el + d2 * 0.10, "r": 0.095, "w": {fa: 1}},
                    {"c": mz - d2 * 0.035, "r": 0.090, "w": {fa: 1}},
                    {"c": mz - d2 * 0.030, "r": 0.100, "w": {fa: 1}, "m": hazard},
                    {"c": mz, "r": 0.104, "w": {fa: 1}, "m": hazard},
                    {"c": mz + d2 * 0.002, "r": 0.082, "w": {fa: 1}, "m": rubber}], steel, segments=16)
            up = V((0, 0, 1)) - d2 * d2.z
            up.normalize()
            hop = el + d2 * 0.08 + up * 0.090
            b.loft([{"c": hop, "r": 0.040, "w": {fa: 1}},
                    {"c": hop + up * 0.070, "r": 0.060, "w": {fa: 1}},
                    {"c": hop + up * 0.120, "r": 0.085, "w": {fa: 1}},
                    {"c": hop + up * 0.126, "r": 0.076, "w": {fa: 1}, "m": rubber}], hazard, segments=12)
            across = up.cross(d2).normalized()
            frame = Matrix((across, up, d2)).transposed()
            wheel = el.lerp(mz, 0.62)
            b.box(wheel, (0.140, 0.140, 0.130), joint, {fa: 1}, frame)
            for k in (1, -1):
                c = wheel + across * k * 0.090
                b.ball(c, (0.022, 0.100, 0.100), rubber, 14, 8, {fa: 1}, frame)
                b.ball(c + across * k * 0.020, (0.008, 0.034, 0.034), steel, 10, 6, {fa: 1}, frame)

        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.ball(hp, (0.070, 0.070, 0.070), joint, 12, 8, {th: 1})
        b.loft([{"c": hp, "r": 0.060, "w": {th: 1}}, {"c": kn, "r": 0.058, "w": {th: 1}}],
               joint, segments=10)
        b.ball(kn, (0.068, 0.068, 0.068), joint, 12, 8, {sn: 1})
        b.loft([{"c": kn + V((0, 0, -0.04)), "r": (0.085, 0.095), "w": {sn: 1}},
                {"c": kn.lerp(an, 0.55), "r": (0.098, 0.108), "w": {sn: 1}},
                {"c": an + V((0, 0, 0.04)), "r": (0.088, 0.098), "w": {sn: 1}}], steel, segments=12)
        fx = s * 0.150
        b.box((fx, -0.050, 0.070), (0.160, 0.270, 0.090), steel, {ft: 1})
        b.box((fx, -0.055, 0.016), (0.172, 0.285, 0.032), rubber, {ft: 1})
        b.box((fx, -0.150, 0.118), (0.120, 0.070, 0.020), hazard, {ft: 1})
    return b.make("Grok", smooth=False)


# ---------------------------------------------------------------- clips

def ready():
    return P.pose(off=(0, 0, -0.035), chest=(0, 6, 0),
                  handL=(0.36, -0.14, 0.66), handR=(-0.36, -0.14, 0.66),
                  footL=(0.19, 0, 0.10), footR=(-0.19, 0, 0.10))


def one_hand(p):
    """Batting with the left hand alone: the launcher stays tucked at his
    right side, barrel forward, turning with the chest. His bat_socket is on
    the left hand, which sits lower on the handle than the right, so the hand
    moves up the handle by the gap: the bat ends up where it always was."""
    p = {k: v.copy() for k, v in p.items()}
    r = P.rot(*p["chest"])
    c = V((0, 0, 0.85)) + p["off"]
    p["handL"] = p["handL"] + p["gripL"].normalized() * 0.075
    p["handR"] = c + r @ V((-0.30, -0.12, -0.10))
    p["elbowR"] = r @ V((-1, 0.6, -0.3))
    p["fistR"] = r @ V((0, -1, 0.25))
    p["gripR"] = r @ V((-1, 0, 0))
    return p


def retarget(p, name):
    if name in ("swing", "bat_idle"):
        return one_hand(p)
    return p


def clips():
    """The fielder's throw: square up, aim the launcher at the target, fire on
    frame 10 (0.33 s, like everyone's), take the recoil, settle."""
    rd = ready()
    aim = P.pose(off=(0, -0.02, -0.06), hips=(-6, 4, 0), chest=(-10, 4, 0), head=(-8, 0, 0),
                 handR=(-0.22, -0.44, 0.98), elbowR=(-1, 0.3, -0.4), fistR=(0, -1, 0.04), gripR=(-1, 0, 0),
                 handL=(0.10, -0.32, 0.90), elbowL=(1, 0.2, -0.6), fistL=(-0.4, -0.6, 0.6),
                 footL=(0.19, -0.14, 0.10), footR=(-0.19, 0.08, 0.10), toeL=(8, 0, 0), toeR=(-14, 0, 0))
    recoil = P.pose(off=(0, 0.03, -0.06), hips=(-6, 0, 0), chest=(-10, -5, 0), head=(-8, -5, 0),
                    handR=(-0.23, -0.34, 1.06), elbowR=(-1, 0.3, -0.4), fistR=(0, -0.72, 0.68), gripR=(-1, 0, 0),
                    handL=(0.12, -0.26, 0.88), elbowL=(1, 0.2, -0.6),
                    footL=(0.19, -0.14, 0.10), footR=(-0.19, 0.08, 0.10), toeL=(8, 0, 0), toeR=(-14, 0, 0))
    settle = P.mix(aim, rd, 0.35)
    return {"throw": [(0, rd), (6, aim), (10, aim), (12, recoil), (18, settle), (26, rd)]}
