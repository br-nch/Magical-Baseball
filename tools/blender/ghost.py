"""The Ghost: a lanky, moth-eaten 1910s ballplayer, glowing a cold spectral blue.

characters.py builds him (ghost.glb) on the player's own skeleton, plus his own
blue bat (ghost_bat.glb) and tiny flat glove (ghost_glove.glb). He has no feet:
his legs trail off into wisps, and a ball and chain hangs off his left one.
Every colour is a shade of the same spectral blue with film grain painted in,
and each material glows faintly, so nothing takes team colours. Flicker and
choppy playback belong to the game.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector

import player as P
from common import Builder, mat
from seamus import Canvas

V = Vector
FACE_X, FACE_Z = (-0.225, 0.225), (1.07, 1.415)
HEAD_SCALE = 1.06


def tint(v):
    """A grey value turned spectral blue: pale and icy up top, deep navy below."""
    t = v / 255
    return (min(255, 30 + 190 * t ** 1.15), min(255, 48 + 200 * t ** 1.05), min(255, 92 + 170 * t ** 0.9))


ICE, HOLE, INK = tint(206), tint(44), tint(20)
GLOW = (214, 255, 255)


def _film(px, w, h, seed, strength=0.09):
    """Newsreel grain: speckle, the odd bright fleck and a hairline scratch."""
    rnd = random.Random(seed)
    out = []
    scratch = rnd.randrange(w)
    for y in range(h):
        for x in range(w):
            g = px(x, y)
            k = 1 + rnd.uniform(-strength, strength)
            if rnd.random() < 0.004:
                k = 1.3
            if x == scratch and rnd.random() < 0.7:
                k *= 1.15
            out.extend((min(g[0] * k / 255, 1), min(g[1] * k / 255, 1), min(g[2] * k / 255, 1), 1.0))
    return out


def _image(name, w, h, px, seed, glow=0.35, repeat=True):
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels = _film(px, w, h, seed)
    img.pack()
    m = mat(name, "ffffff", image=img)
    tex = next(n for n in m.node_tree.nodes if n.type == "TEX_IMAGE")
    if repeat:
        tex.extension = "REPEAT"
    bsdf = m.node_tree.nodes["Principled BSDF"]
    m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = glow
    return m


def blue(name, v, glow=0.35):
    """A flat spectral blue with film grain (box mapped)."""
    c = tint(v)
    return _image(name, 32, 32, lambda x, y: c, name, glow)


def stripes(name, dark, light):
    """Horizontal stripes for the pillbox cap: eight to a tile, 2.5 cm each."""
    d, l = tint(dark), tint(light)
    return _image(name, 16, 64, lambda x, y: l if (y // 4) % 2 else d, name)


def canvas_material(c, name, glow=0.35):
    return _image(name, c.w, c.h, lambda x, y: c.px[y][x], name, glow, repeat=False)


def moth_holes(c, seed, n, avoid=lambda x, z: False):
    rnd = random.Random(seed)
    placed = 0
    while placed < n:
        x, z = rnd.uniform(c.x0 + 0.03, c.x1 - 0.03), rnd.uniform(c.z0 + 0.02, c.z1 - 0.06)
        if avoid(x, z):
            continue
        r = rnd.uniform(3, 7)
        c.dot(x, z, r + 1.6, tint(140))
        c.dot(x, z, r, HOLE)
        c.dot(x + rnd.uniform(-1, 1) * r / c.ppm, z + r * 0.6 / c.ppm, r * 0.55, HOLE)
        placed += 1


def ragged_hem(c, rnd):
    """Tattered bottom edge: dark notches torn up into the cloth."""
    x = c.x0
    while x < c.x1:
        w = rnd.uniform(0.012, 0.03)
        depth = rnd.uniform(0.01, 0.045)
        c.stroke([(x + w / 2, c.z0), (x + w / 2, c.z0 + depth)], w * c.ppm / 2, HOLE)
        x += w + rnd.uniform(0.01, 0.05)


def pinstripes(c):
    for i in range(-9, 10):
        x = i * 0.034
        for j in range(c.h):
            col = int((x - c.x0) * c.ppm)
            if 0 <= col < c.w:
                c.px[j][col] = tint(160)


def jersey_front():
    c = Canvas(-0.26, 0.26, 0.56, 1.06, 300, ICE)
    pinstripes(c)
    # The lace-up collar, laces come undone.
    c.stroke([(0, 0.93), (0, 1.045)], 3.2, tint(70))
    for k in range(4):
        z = 0.96 + k * 0.022
        c.stroke([(-0.016, z), (0.016, z + 0.016)], 1.3, GLOW)
        c.stroke([(0.016, z), (-0.016, z + 0.016)], 1.3, GLOW)
        for s in (1, -1):
            c.dot(s * 0.018, z, 1.6, INK)
    c.stroke([(-0.016, 0.96), (-0.04, 0.90), (-0.03, 0.86)], 1.2, GLOW)  # a loose lace
    c.stroke([(-0.095, 1.052), (0, 1.030), (0.095, 1.052)], 3.0, tint(90))
    # The crest: crossed bats in a ring, on the heart side.
    cx, cz, r = 0.115, 0.875, 0.052
    ring = [(cx + r * math.cos(a / 16 * math.tau), cz + r * math.sin(a / 16 * math.tau)) for a in range(17)]
    c.stroke(ring, 3.0, tint(60))
    for s in (1, -1):
        c.stroke([(cx - s * 0.034, cz - 0.034), (cx + s * 0.03, cz + 0.03)], 3.2, tint(60))
    c.dot(cx, cz - 0.008, 6, tint(60))
    c.dot(cx, cz - 0.008, 4, ICE)
    moth_holes(c, "front", 7, lambda x, z: abs(x) < 0.05 and z > 0.84 or math.hypot(x - cx, z - cz) < 0.08 or z < 0.70)
    ragged_hem(c, random.Random("hem-f"))
    return c


LETTERS = {  # strokes in a unit box, for the name across his shoulders
    "D": [[(0, 0), (0, 1), (0.5, 1), (0.85, 0.78), (0.85, 0.22), (0.5, 0), (0, 0)]],
    "O": [[(0.42 + 0.42 * math.sin(a / 12 * math.tau), 0.5 + 0.5 * math.cos(a / 12 * math.tau)) for a in range(13)]],
    "L": [[(0, 1), (0, 0), (0.8, 0)]],
    "E": [[(0.8, 1), (0, 1), (0, 0), (0.8, 0)], [(0, 0.5), (0.6, 0.5)]],
    "Y": [[(0, 1), (0.42, 0.5)], [(0.84, 1), (0.42, 0.5), (0.42, 0)]],
}


def lettering(c, text, cx, z0, height, colour, r=2.6):
    w, gap = height * 0.72, height * 0.34
    x = cx - (len(text) * w + (len(text) - 1) * gap) / 2
    for ch in text:
        for line in LETTERS[ch]:
            c.stroke([(x + u * w, z0 + v * height) for u, v in line], r, colour)
        x += w + gap


def jersey_back():
    c = Canvas(-0.26, 0.26, 0.56, 1.06, 300, ICE)
    pinstripes(c)
    navy = tint(56)
    lettering(c, "DOOLEY", 0.0, 0.930, 0.048, navy)
    d = -0.035  # an unlucky 13, below the name
    c.stroke([(-0.095, 0.925 + d), (-0.065, 0.955 + d), (-0.065, 0.785 + d)], 7, navy)
    c.stroke([(-0.095, 0.785 + d), (-0.035, 0.785 + d)], 6, navy)
    c.stroke([(x, z + d) for x, z in ((0.015, 0.935), (0.045, 0.958), (0.085, 0.955), (0.100, 0.925), (0.085, 0.885),
              (0.055, 0.872), (0.090, 0.858), (0.104, 0.820), (0.085, 0.790), (0.045, 0.783),
              (0.015, 0.805))], 7, navy)
    moth_holes(c, "back", 6, lambda x, z: -0.16 < x < 0.17 and 0.72 < z < 1.0 or z < 0.70)
    ragged_hem(c, random.Random("hem-b"))
    return c


def face_image():
    """Hollow, glowing eyes, arched brows and a lopsided, gap-toothed grin."""
    w, h = 48, 40
    skin = tint(200)
    px = [[skin] * w for _ in range(h)]  # row 0 is the top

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

    for y in range(h):
        for x in range(w):
            side = (abs(x - 23.5) / 23.5) ** 3
            px[y][x] = mix(px[y][x], tint(90), min(0.6 * side, 0.6))
    rect(7, 23, 14, 31, tint(120), 0.5, True)              # hollow cheeks
    ellipse(15.5, 16.5, 6.2, 5.2, tint(70), 1.0, True)     # sunken sockets
    ellipse(15.5, 17, 4.6, 3.8, INK, 1.0, True)
    ellipse(16, 17, 2.0, 2.0, (150, 230, 255), 1.0, True)  # glowing pupils
    ellipse(16, 17, 1.0, 1.0, (255, 255, 255), 1.0, True)
    for x in range(9, 22):                                  # arched, mismatched brows
        y = int(10 - 3.2 * math.sin((x - 9) / 12 * math.pi))
        px[y][x] = px[y + 1][x] = tint(36)
        y2 = int(9 - 4.2 * math.sin((x - 9) / 12 * math.pi))
        px[y2][w - 1 - x] = px[y2 + 1][w - 1 - x] = tint(36)
    for x in range(15, 34):                                 # a lopsided grin
        y = int(32 + 2.2 * math.sin((x - 15) / 18 * math.pi) - (x - 15) * 0.12)
        px[y][x] = tint(30)
        if 18 <= x <= 31:
            px[y - 1][x] = GLOW if x not in (22, 23, 27) else tint(30)  # teeth, one gone
    img = bpy.data.images.new("ghost_face", w, h, alpha=True)
    img.pixels = _film(lambda x, y: px[h - 1 - y][x], w, h, "face", 0.05)
    img.pack()
    return img


def head(b, skin, skin_dark, hair, cap, cap_top, stache):
    """The house head, gaunt and long-chinned, under a rakishly tipped pillbox."""
    w = {"head": 1}
    rings = ((1.040, 0.070, -0.170, 0.060), (1.110, 0.170, -0.222, 0.160),
             (1.250, 0.222, -0.232, 0.220), (1.400, 0.226, -0.232, 0.228),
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
    face = bpy.data.materials["Face"]
    face.name = "GhostFace"
    tree = face.node_tree
    tex = next(n for n in tree.nodes if n.type == "TEX_IMAGE")
    tree.links.new(tex.outputs["Color"], tree.nodes["Principled BSDF"].inputs["Emission Color"])
    tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.45
    for s in (1, -1):  # big jug ears
        b.ball((s * 0.252, 0.012, 1.255), (0.030, 0.062, 0.090), skin, 12, 8, w)
        b.ball((s * 0.214, -0.020, 1.315), (0.026, 0.050, 0.075), hair, 10, 7, w)
    top, tip = (0, -0.254, 1.268), (0, -0.330, 1.210)
    left, right, under = (0.040, -0.250, 1.200), (-0.040, -0.250, 1.200), (0, -0.254, 1.188)
    for tri in ((top, tip, left), (top, right, tip), (left, tip, under), (tip, right, under)):
        b.poly(tri, skin_dark, w)
    # A grand waxed handlebar mustache, curled up at both ends.
    b.loft([{"c": (s * x, y, z), "r": r, "w": w} for s, x, y, z, r in (
        (-1, 0.170, -0.236, 1.236, 0.008), (-1, 0.196, -0.232, 1.196, 0.013), (-1, 0.172, -0.250, 1.160, 0.019),
        (-1, 0.095, -0.268, 1.165, 0.024), (-1, 0.030, -0.276, 1.178, 0.022), (1, 0.0, -0.272, 1.184, 0.018),
        (1, 0.030, -0.276, 1.178, 0.022), (1, 0.095, -0.268, 1.165, 0.024), (1, 0.172, -0.250, 1.160, 0.019),
        (1, 0.196, -0.232, 1.196, 0.013), (1, 0.170, -0.236, 1.236, 0.008))], stache, segments=6)
    b.ball((0, 0.075, 1.300), (0.232, 0.178, 0.165), hair, 20, 12, w)  # slicked hair
    # Pillbox: straight striped sides, a flat top and a short brim, tipped back and to one side.
    first = len(b.verts)
    b.loft([
        {"c": (0, -0.002, 1.385), "r": (0.250, 0.268), "w": w},
        {"c": (0, -0.002, 1.540), "r": (0.250, 0.268), "w": w},
        {"c": (0, -0.002, 1.541), "r": (0.020, 0.020), "w": w, "m": cap_top},
    ], cap, segments=16, power=1.1)
    y0, y1 = -0.236, -0.370
    lid = [(-0.200, y0, 1.405), (0.200, y0, 1.405), (0.145, y1, 1.388), (-0.145, y1, 1.388)]
    under = [(x, y, z - 0.018) for x, y, z in lid]
    b.poly(lid[::-1], cap_top, w)
    b.poly(under, cap_top, w)
    for i in range(4):
        j = (i + 1) % 4
        b.poly((lid[i], lid[j], under[j], under[i]), cap_top, w)
    tip_cap = Matrix.Rotation(-0.09, 3, "Y") @ Matrix.Rotation(-0.05, 3, "X")
    pivot = V((0.0, 0.0, 1.40))
    for i in range(first, len(b.verts)):
        b.verts[i] = pivot + tip_cap @ (b.verts[i] - pivot) + V((0.01, 0, 0.0))


def ball_and_chain(b, side, iron, ball, seam):
    """A shackle round the left wisp, three links and a ghostly baseball."""
    kn, an = P.mirror(P.KNEE, side), P.mirror(P.ANKLE, side)
    w = {"shin.L" if side == 1 else "shin.R": 1}
    at = kn.lerp(an, 0.45) + V((0, 0.004, 0))
    b.loft([{"c": at + V((0, 0, -0.020)), "r": 0.043, "w": w},  # snug on the wisp
            {"c": at + V((0, 0, -0.012)), "r": 0.052, "w": w},
            {"c": at + V((0, 0, 0.012)), "r": 0.052, "w": w},
            {"c": at + V((0, 0, 0.020)), "r": 0.045, "w": w}], iron, segments=10)
    # One unbroken chain from the shackle down to the ball, beaded into links.
    start = at + V((side * 0.040, 0.012, -0.004))
    c = start + V((side * 0.06, 0.17, -0.20))
    end = c + V((0, -0.010, 0.060))
    sag = V((0, 0, -0.035))
    pts = [start.lerp(end, t) + sag * math.sin(t * math.pi) for t in (k / 8 for k in range(9))]
    b.loft([{"c": q, "r": 0.016 if k % 2 else 0.010, "w": w} for k, q in enumerate(pts)], iron, segments=6)
    b.ball(c, (0.068, 0.068, 0.068), ball, 12, 8, w)


def mesh():
    skin = blue("GhostSkin", 196, 0.45)
    skin_dark = blue("GhostSkinDark", 150, 0.45)
    flannel = blue("GhostFlannel", 200)
    trim = blue("GhostTrim", 96)
    belt = blue("GhostBelt", 50)
    sock = blue("GhostSock", 110, 0.5)
    wisp = blue("GhostWisp", 236, 0.9)
    hair = blue("GhostHair", 46)
    stache = blue("GhostStache", 40)
    cap = stripes("GhostCap", 70, 210)
    cap_top = blue("GhostCapTop", 70)
    iron = blue("GhostIron", 60, 0.2)
    ball = blue("GhostBall", 236, 0.6)
    seam = blue("GhostSeam", 120, 0.6)

    b = Builder()
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    torso = len(b.faces)
    b.loft([  # wiry, in a baggy, untucked, moth-eaten shirt
        {"c": (0, 0, 0.50), "r": (0.122, 0.090), "w": hw, "m": belt},
        {"c": (0, 0, 0.56), "r": (0.200, 0.150), "w": hw},
        {"c": (0, 0, 0.665), "r": (0.182, 0.136), "w": hw},
        {"c": (0, -0.006, 0.79), "r": (0.180, 0.136), "w": sw},
        {"c": (0, -0.004, 0.945), "r": (0.222, 0.132), "w": cw},
        {"c": (0, 0, 1.020), "r": (0.188, 0.110), "w": cw},
        {"c": (0, 0, 1.050), "r": (0.086, 0.078), "w": cw, "m": trim},
        {"c": (0, 0, 1.085), "r": (0.072, 0.066), "w": {"head": .7, "chest": .3}, "m": skin},
    ], flannel, segments=18, power=0.9)

    def facing(faces, sign):
        out = []
        for f in faces:
            pts = [b.verts[v] for v in b.faces[f]]
            n = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
            if b.face_mats[f] == b._mi(flannel) and n.y * sign > 0.2:
                out.append(f)
        return out

    body = range(torso, len(b.faces))
    front, back = facing(body, -1), facing(body, 1)
    art = jersey_front()
    art.apply(b, front, canvas_material(art, "GhostShirtFront"))
    art = jersey_back()
    art.apply(b, back, canvas_material(art, "GhostShirtBack"), mirror=True)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        b.loft([  # baggy sleeve, then a thin bare forearm
            {"c": sh - d1 * 0.10, "r": 0.048, "w": {"chest": .8, ua: .2}},
            {"c": sh - d1 * 0.035, "r": 0.078, "w": {"chest": .4, ua: .6}},
            {"c": sh + d1 * 0.06, "r": 0.084, "w": {ua: 1}},
            {"c": el - d1 * 0.02, "r": 0.084, "w": {ua: .6, fa: .4}},
            {"c": el + d2 * 0.02, "r": 0.082, "w": {ua: .4, fa: .6}},
            {"c": el + d2 * 0.025, "r": 0.040, "w": {fa: 1}, "m": skin},
            {"c": el + d2 * 0.12, "r": 0.046, "w": {fa: 1}, "m": skin},
            {"c": wr - d2 * 0.015, "r": 0.034, "w": {fa: .7, ha: .3}, "m": skin},
            {"c": wr + d2 * 0.02, "r": 0.036, "w": {ha: 1}, "m": skin},
        ], flannel, segments=12)
        rot = d2.to_track_quat("Z", "Y").to_matrix()
        pc = P.palm(s)
        b.ball(pc, (0.060, 0.070, 0.074), skin, 12, 8, {ha: 1}, rot, power=0.85)  # long, bony hands
        b.ball(pc + V((-s * 0.033, -0.058, 0.012)), (0.026, 0.030, 0.044), skin, 10, 7, {ha: 1}, rot)

        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.loft([  # baggy knickers, a sock, and then nothing but a curling wisp
            {"c": hp + V((0, 0, 0.03)), "r": 0.085, "w": {"hips": .6, th: .4}},
            {"c": hp.lerp(kn, 0.35), "r": 0.108, "w": {th: 1}},
            {"c": hp.lerp(kn, 0.85), "r": 0.104, "w": {th: .8, sn: .2}},
            {"c": kn + V((0, 0, -0.03)), "r": 0.090, "w": {th: .4, sn: .6}},
            {"c": kn + V((0, 0, -0.05)), "r": 0.054, "w": {sn: 1}, "m": sock},
            {"c": kn.lerp(an, 0.28), "r": 0.054, "w": {sn: 1}, "m": trim},
            {"c": kn.lerp(an, 0.36), "r": 0.050, "w": {sn: 1}, "m": wisp},
            {"c": kn.lerp(an, 0.70) + V((0, 0.01, 0)), "r": 0.036, "w": {sn: 1}, "m": wisp},
            {"c": an + V((0, 0.05, 0.0)), "r": 0.022, "w": {sn: .4, ft: .6}, "m": wisp},
            {"c": an + V((s * 0.02, 0.12, 0.02)), "r": 0.012, "w": {ft: 1}, "m": wisp},
            {"c": an + V((s * 0.03, 0.15, 0.07)), "r": 0.004, "w": {ft: 1}, "m": wisp},
        ], flannel, segments=12)

    ball_and_chain(b, 1, iron, ball, seam)
    head(b, skin, skin_dark, hair, cap, cap_top, stache)
    pivot = V((0, 0, 1.06))
    for i, w in enumerate(b.weights):
        if w == {"head": 1}:
            b.verts[i] = pivot + (b.verts[i] - pivot) * 0.82 * HEAD_SCALE
    return b.make("Ghost", smooth=False)


def bat():
    """The standard bat, in ghost blue."""
    blue("BatWood", 170, 0.5)
    blue("BatWrap", 60)
    return P.build_bat()


def glove():
    """A tiny, flat, fingered pancake of a glove. Worn like the standard one:
    fingers along +Z, the pocket facing -Y."""
    leather = blue("GhostGlove", 100)
    pocket = blue("GhostGlovePocket", 60)
    b = Builder()
    b.ball((0, -0.060, 0.040), (0.098, 0.030, 0.096), leather, 16, 8, power=0.8)
    b.ball((0, -0.004, -0.005), (0.078, 0.080, 0.080), leather, 12, 8)
    for x, top in ((-0.054, 0.150), (-0.018, 0.166), (0.020, 0.162), (0.056, 0.140)):
        b.loft([{"c": (x, -0.060, 0.09), "r": (0.020, 0.016)},
                {"c": (x * 1.05, -0.062, top), "r": (0.019, 0.014)},
                {"c": (x * 1.05, -0.064, top + 0.012), "r": 0.006}], leather, segments=8)
    b.loft([{"c": (-0.075, -0.060, 0.0), "r": (0.024, 0.018)}, {"c": (-0.118, -0.062, 0.070), "r": (0.020, 0.015)},
            {"c": (-0.122, -0.064, 0.090), "r": 0.006}], leather, segments=8)
    b.ball((0, -0.088, 0.042), (0.050, 0.006, 0.050), pocket, 12, 6)
    return b.make("GhostGlove")
