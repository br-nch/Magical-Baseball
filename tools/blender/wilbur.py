"""Wilbur: a gangly, goat-faced farm boy who is only about half a man.

characters.py builds him (wilbur.glb) on the player's own skeleton, with the
standard bat and glove. An homage to Wilbur Whateley of The Dunwich Horror,
drawn fresh: his right arm has swollen into a ribbed, fleshy cannon with a
little clutch of tentacles for a hand, and below the knee his legs bend back
like a goat's and end in long clawed toes. More tentacles dangle from under
his untucked jersey. The jersey and cap take team colours; everything that
isn't uniform is his own.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector

import player as P
from common import Builder, mat

V = Vector
FACE_X, FACE_Z = (-0.215, 0.215), (1.02, 1.415)
TAU = math.tau


def painted(name, w, h, colour_at, seed):
    """A small hand-painted tile, repeated over the box-mapped UVs."""
    rnd = random.Random(seed)
    flat = []
    for y in range(h):
        for x in range(w):
            c = colour_at(x, y, rnd)
            flat.extend((c[0] / 255, c[1] / 255, c[2] / 255, 1.0))
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels = flat
    img.pack()
    m = mat(name, "ffffff", image=img)
    next(n for n in m.node_tree.nodes if n.type == "TEX_IMAGE").extension = "REPEAT"
    return m


def _mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def flesh(name, base, dark, vein, seed):
    """Mottled, veiny hide with the odd pale pustule. Tiles seamlessly."""
    spots = random.Random(seed + "spots")
    dots = [(spots.randrange(32), spots.randrange(32), spots.uniform(1.0, 2.0)) for _ in range(5)]

    def at(x, y, rnd):
        u, v = x / 32, y / 32
        blotch = (math.sin(TAU * (u + 0.3)) * math.cos(TAU * 2 * v) + 0.6 * math.sin(TAU * (2 * u + v))
                  + 0.4 * math.cos(TAU * (3 * u - 2 * v + 0.2))) / 2
        c = _mix(base, dark, max(0, min(1, 0.45 + 0.4 * blotch)))
        ridge = abs(math.sin(TAU * (u * 2 + 0.25 * math.sin(TAU * v * 2)) + 1.3 * math.sin(TAU * (v + u))))
        if ridge < 0.12:
            c = _mix(c, vein, 0.7)
        for dx, dy, r in dots:
            d = math.hypot(min(abs(x - dx), 32 - abs(x - dx)), min(abs(y - dy), 32 - abs(y - dy)))
            if d < r:
                c = _mix(c, (226, 214, 150), 0.8)
            elif d < r + 1:
                c = _mix(c, dark, 0.5)
        k = 1 + rnd.uniform(-0.05, 0.05)
        return tuple(min(255, ch * k) for ch in c)
    return painted(name, 32, 32, at, seed)


def scales(name, base, edge, seed):
    """Rows of overlapping scales for the goat-legs: a hide, not fur."""
    def at(x, y, rnd):
        row = y // 6
        sx = (x + (4 if row % 2 else 0)) % 8
        sy = y % 6
        d = math.hypot(sx - 3.5, (sy - 6) * 1.2)
        c = base if d < 4.2 else edge
        if 3.4 < d < 4.2:
            c = _mix(base, edge, 0.6)
        if sy > 4:
            c = _mix(c, (230, 224, 190), 0.15)
        k = 1 + rnd.uniform(-0.06, 0.06)
        return tuple(min(255, ch * k) for ch in c)
    return painted(name, 32, 30, at, seed)


def face_image():
    """Wide-set yellow eyes with goat's slot pupils, a heavy brow, bags under
    the eyes, and thick downturned lips."""
    w, h = 48, 40
    skin = (204, 190, 140)
    px = [[skin] * w for _ in range(h)]  # row 0 is the top

    def rect(x0, y0, x1, y1, c, t=1.0, mirrored=False):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                for xx in ((x, w - 1 - x) if mirrored else (x,)):
                    px[y][xx] = _mix(px[y][xx], c, t)

    def ellipse(cx, cy, rx, ry, c, t=1.0, mirrored=False):
        for y in range(h):
            for x in range(w):
                if ((x + .5 - cx) / rx) ** 2 + ((y + .5 - cy) / ry) ** 2 <= 1:
                    for xx in ((x, w - 1 - x) if mirrored else (x,)):
                        px[y][xx] = _mix(px[y][xx], c, t)

    for y in range(h):  # sallow, going greenish-grey at the edges and the jaw
        for x in range(w):
            side = (abs(x - 23.5) / 23.5) ** 2.5
            low = max(0, (y - 26) / 14)
            px[y][x] = _mix(px[y][x], (132, 132, 96), min(0.55 * side + 0.35 * low, 0.6))
    rect(6, 6, 41, 9, (150, 130, 92), 0.45)             # heavy brow ridge
    rect(8, 10, 19, 11, (52, 40, 30), 1.0, True)        # low, flat brows
    rect(7, 9, 10, 10, (52, 40, 30), 1.0, True)
    ellipse(14.5, 15, 6.2, 4.6, (132, 104, 80), 0.75, True)  # wide-set, bulging eyes
    ellipse(14.5, 15, 5.4, 4.0, (226, 186, 46), 1.0, True)
    rect(10, 14, 19, 15, (24, 18, 14), 1.0, True)       # horizontal slot pupils
    rect(12, 13, 17, 16, (24, 18, 14), 1.0, True)
    rect(16, 12, 17, 12, (255, 250, 220), 1.0, True)    # a wet glint
    rect(9, 11, 20, 11, (90, 70, 50), 0.5, True)        # heavy upper lids
    rect(9, 20, 19, 21, (128, 102, 96), 0.55, True)     # bags
    rect(10, 22, 18, 22, (150, 126, 110), 0.35, True)
    lip = (120, 72, 80)
    rect(14, 30, 33, 32, lip)                           # thick lips, turned down
    rect(12, 32, 14, 33, lip, 0.9, True)
    rect(15, 31, 32, 31, (70, 38, 46))
    rect(13, 33, 13, 33, (70, 38, 46), 0.8, True)
    rect(17, 33, 30, 34, (150, 98, 100), 0.6)
    img = bpy.data.images.new("wilbur_face", w, h, alpha=True)
    flat = []
    for row in reversed(px):
        for c in row:
            flat.extend([c[0] / 255, c[1] / 255, c[2] / 255, 1.0])
    img.pixels = flat
    img.pack()
    return img


def tentacle(b, start, direction, length, radius, m, w, curl=V((0, 0, 0)), tip=None, sides=8):
    """A tapering feeler that curls toward `curl` along its length."""
    d = direction.normalized()
    pts = []
    for k in range(5):
        t = k / 4
        pts.append({"c": start + d * length * t + curl * (t * t), "r": max(radius * (1 - 0.8 * t), 0.004),
                    "w": w})
    if tip:
        pts[-1]["m"] = tip
    b.loft(pts, m, segments=sides)


def head(b, skin, skin_dark, hair, cap, brim, lip):
    """A long goatish head: no chin to speak of, the lower face pushed forward
    into a short muzzle, long drooping ears and a cap jammed down on top."""
    w = {"head": 1}
    rings = ((1.020, 0.090, -0.235, 0.040), (1.100, 0.150, -0.262, 0.140),
             (1.250, 0.200, -0.244, 0.212), (1.400, 0.206, -0.226, 0.224),
             (1.450, 0.150, -0.154, 0.160), (1.480, 0.075, -0.074, 0.092))
    loops = []
    for z, half, front, back in rings:
        ridge = 0.024 * min(half / 0.2, 1)
        sweep = 0.060 * min(half / 0.2, 1)
        loops.append([b.vert(p, w) for p in (
            (0, front - ridge, z), (half * 0.84, front + sweep, z), (half, front * 0.3, z),
            (half * 0.68, back * 0.92, z), (-half * 0.68, back * 0.92, z),
            (-half, front * 0.3, z), (-half * 0.84, front + sweep, z))])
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
    bpy.data.materials["Face"].name = "WilburFace"
    # A long, broad, flat-bridged nose running down into the muzzle.
    top, tip = (0, -0.262, 1.290), (0, -0.322, 1.170)
    left, right, under = (0.050, -0.262, 1.160), (-0.050, -0.262, 1.160), (0, -0.290, 1.148)
    for tri in ((top, tip, left), (top, right, tip), (left, tip, under), (tip, right, under)):
        b.poly(tri, skin_dark, w)
    for s in (1, -1):
        # Long ears, drooping out and down like a goat's.
        rot = Matrix.Rotation(s * 2.1, 3, "Y") @ Matrix.Rotation(0.3, 3, "X")
        b.ball((s * 0.270, 0.020, 1.230), (0.030, 0.050, 0.115), skin, 12, 8, w, rot)
        b.ball((s * 0.272, 0.002, 1.226), (0.012, 0.030, 0.085), skin_dark, 10, 6, w, rot)
        # Wiry black tufts sticking out from under the cap.
        for k, (y, z) in enumerate(((-0.06, 1.37), (0.06, 1.36))):
            base = V((s * 0.20, y, z))
            tentacle(b, base, V((s * 1.0, 0.1 * k, -0.35)), 0.075, 0.022, hair, w, sides=4)
    # A thin, scraggly tuft on the end of the muzzle.
    tentacle(b, V((0, -0.245, 1.050)), V((0, -0.15, -1)), 0.085, 0.020, hair, w, curl=V((0, 0.02, 0)), sides=4)
    b.ball((0, 0.070, 1.300), (0.214, 0.172, 0.170), hair, 20, 12, w)
    # Cap, jammed down low over the brow.
    b.loft([
        {"c": (0, -0.004, 1.372), "r": (0.234, 0.258), "w": w},
        {"c": (0, 0.000, 1.480), "r": (0.218, 0.236), "w": w},
        {"c": (0, 0.012, 1.560), "r": (0.135, 0.140), "w": w},
    ], cap, segments=18, power=1.25)
    b.ball((0, 0.018, 1.565), (0.026, 0.026, 0.016), brim, 10, 6, w)
    y0, y1 = -0.236, -0.380
    top = [(-0.190, y0, 1.405), (0.190, y0, 1.405), (0.145, y1, 1.380), (-0.145, y1, 1.380)]
    bot = [(x, y, z - 0.020) for x, y, z in top]
    b.poly(top[::-1], brim, w)
    b.poly(bot, brim, w)
    for i in range(4):
        j = (i + 1) % 4
        b.poly((top[i], top[j], bot[j], bot[i]), brim, w)


def cannon_arm(b, jersey, trim, flesh_m, dark_m, rib, lip, hole, eye, pupil):
    """The right arm: a torn sleeve, a swollen upper arm and a forearm that
    has grown into a ribbed barrel, offset to the outside of the wrist so the
    bat stays clear. A clutch of tentacles underneath is the hand."""
    s, side = -1, "R"
    sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
    ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
    d1, d2 = (el - sh).normalized(), (wr - el).normalized()
    lateral = V((s, 0, 0))
    out = (lateral - d2 * d2.dot(lateral)).normalized()  # the outside of the forearm
    b.loft([  # the sleeve, burst at the seams
        {"c": sh - d1 * 0.10, "r": 0.055, "w": {"chest": .8, ua: .2}},
        {"c": sh - d1 * 0.035, "r": 0.092, "w": {"chest": .4, ua: .6}},
        {"c": sh + d1 * 0.03, "r": 0.104, "w": {ua: 1}},
        {"c": sh + d1 * 0.06, "r": 0.108, "w": {ua: 1}, "m": trim},
    ], jersey, segments=12, cap_end=False)
    b.loft([  # bulging flesh out of the sleeve, down to a knotted elbow
        {"c": sh + d1 * 0.02, "r": 0.090, "w": {ua: 1}},
        {"c": sh + d1 * 0.09, "r": 0.112, "w": {ua: 1}},
        {"c": sh.lerp(el, 0.6), "r": 0.100, "w": {ua: 1}},
        {"c": el - d1 * 0.02, "r": 0.092, "w": {ua: .6, fa: .4}},
        {"c": el + d2 * 0.03, "r": 0.098, "w": {ua: .3, fa: .7}},
    ], flesh_m, segments=14)
    end = wr + d2 * 0.17
    centre = [el.lerp(end, t) + out * (0.075 * t) for t in (0.10, 0.22, 0.30, 0.38, 0.52, 0.62, 0.70, 0.82, 0.92, 0.98, 1.0)]
    barrel = [  # (radius, material): flesh between bony reinforcing rings
        (0.105, flesh_m), (0.118, flesh_m), (0.124, rib), (0.112, flesh_m), (0.120, flesh_m),
        (0.130, rib), (0.118, flesh_m), (0.122, flesh_m), (0.138, rib), (0.145, lip), (0.100, lip)]
    b.loft([{"c": c, "r": r, "w": {fa: 1}, "m": m} for c, (r, m) in zip(centre, barrel)],
           flesh_m, segments=14, cap_end=False)
    # The bore: a dark throat sunk into the muzzle.
    b.loft([{"c": end, "r": 0.100, "w": {fa: 1}},
            {"c": end - d2 * 0.05 + out * 0.075, "r": 0.075, "w": {fa: 1}},
            {"c": end - d2 * 0.09 + out * 0.075, "r": 0.040, "w": {fa: 1}}], hole, segments=14, cap_start=False)
    muzzle = end + out * 0.075
    # Feelers round the lip.
    perp = d2.cross(out)
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        rim = muzzle + (out * math.cos(a) + perp * math.sin(a)) * 0.13
        tentacle(b, rim - d2 * 0.01, d2 + (rim - muzzle).normalized() * 0.6, 0.07, 0.024,
                 flesh_m, {fa: 1}, curl=(rim - muzzle).normalized() * 0.03, tip=dark_m, sides=6)
    # Two eyes that have opened in the hide.
    for t, a in ((0.45, 0.8), (0.70, -1.0)):
        c = el.lerp(end, t) + out * (0.075 * t)
        n = (out * math.cos(a) + perp * math.sin(a))
        r = 0.115 if t < 0.6 else 0.12
        rot = n.to_track_quat("Z", "Y").to_matrix()
        b.ball(c + n * r, (0.046, 0.034, 0.020), eye, 10, 6, {fa: 1}, rot)
        b.ball(c + n * (r + 0.017), (0.036, 0.008, 0.008), pupil, 8, 4, {fa: 1}, rot)
    # The hand: a knot of flesh under the barrel with curling tentacle fingers.
    rot = d2.to_track_quat("Z", "Y").to_matrix()
    pc = P.palm(s)
    b.ball(pc - d2 * 0.02, (0.062, 0.068, 0.070), flesh_m, 12, 8, {ha: 1}, rot, power=0.85)
    for k, (dx, dy) in enumerate(((0.03, -0.05), (-0.015, -0.06), (-0.045, -0.03))):
        start = pc + rot @ V((dx, dy, 0.02))
        tentacle(b, start, d2 * 0.8 + V((0, -0.5, 0)) + rot @ V((dx, 0, 0)) * 4, 0.07, 0.022, flesh_m,
                 {ha: 1}, curl=V((0, 0.05, 0)) - d2 * 0.03, tip=dark_m, sides=6)


def goat_leg(b, s, pants, hem, hide, hoof, flesh_m):
    """A trouser leg torn off at the knee, then a backward-bent goat's shank
    and a foot of three long clawed toes."""
    side = "L" if s == 1 else "R"
    hp, kn = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s)
    th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
    x = kn.x
    b.loft([
        {"c": hp + V((0, 0, 0.03)), "r": 0.090, "w": {"hips": .6, th: .4}},
        {"c": hp.lerp(kn, 0.4), "r": 0.104, "w": {th: 1}},
        {"c": hp.lerp(kn, 0.85), "r": 0.094, "w": {th: .8, sn: .2}},
        {"c": kn + V((0, 0, -0.02)), "r": 0.092, "w": {th: .5, sn: .5}, "m": hem},
        {"c": kn + V((0, 0, -0.035)), "r": 0.060, "w": {sn: 1}, "m": hide},
        {"c": V((x, 0.035, 0.27)), "r": (0.058, 0.064), "w": {sn: 1}, "m": hide},
        {"c": V((x * 1.02, 0.085, 0.185)), "r": 0.044, "w": {sn: 1}, "m": hide},   # the hock
        {"c": V((x * 1.04, 0.040, 0.115)), "r": 0.036, "w": {sn: .6, ft: .4}, "m": hide},
        {"c": V((x * 1.05, -0.020, 0.060)), "r": 0.038, "w": {ft: 1}, "m": hide},
    ], pants, segments=12)
    base = V((x * 1.05, -0.030, 0.040))
    for dx, length in ((-0.05, 0.13), (0.0, 0.16), (0.05, 0.13)):
        d = V((dx * s * 1.2 + dx, -1, -0.12))
        tentacle(b, base + V((dx * 0.4, 0, 0)), d, length, 0.026, hide, {ft: 1}, curl=V((0, 0, -0.02)), sides=4)
        tip = base + V((dx * 0.4, 0, 0)) + d.normalized() * length
        b.loft([{"c": tip - d.normalized() * 0.012, "r": 0.012, "w": {ft: 1}},
                {"c": tip + d.normalized() * 0.03 + V((0, 0, -0.018)), "r": 0.003, "w": {ft: 1}}], hoof, segments=4)
    tentacle(b, V((x * 1.05, 0.020, 0.070)), V((0, 1, -0.4)), 0.06, 0.015, hide, {ft: 1}, tip=hoof, sides=4)  # dewclaw


def mesh():
    skin = mat("WilburSkin", "ccbe8c", grain="skin")
    skin_dark = mat("WilburSkinDark", "a8986a", grain="skin")
    jersey = mat("TeamPrimary", "b8452f", grain="cloth")
    trim = mat("TeamSecondary", "d6ad52", grain="cloth")
    pants = mat("WilburPants", "cfc6ac", grain="cloth")
    hem = mat("WilburPantsHem", "a39a80", grain="cloth")
    belt = mat("WilburBelt", "3a2a1c", grain="leather")
    hair = mat("WilburHair", "1c1814", grain="wood")
    flesh_m = flesh("WilburFlesh", (138, 108, 128), (88, 64, 92), (98, 120, 96), "flesh")
    dark_m = mat("WilburFleshDark", "4c3450", grain="skin")
    rib = mat("WilburRib", "d4c6a6", grain="wood")
    lip = mat("WilburMuzzle", "a85c6c", grain="skin")
    hole = mat("WilburBore", "160a10")
    eye = mat("WilburEye", "e0c84a")
    pupil = mat("WilburPupil", "140e0a")
    hide = scales("WilburHide", (118, 124, 98), (66, 70, 54), "hide")
    hoof = mat("WilburClaw", "2a2420", grain="leather")

    b = Builder()
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    b.loft([  # seat of the pants
        {"c": (0, 0, 0.50), "r": (0.130, 0.095), "w": hw},
        {"c": (0, 0, 0.56), "r": (0.180, 0.130), "w": hw},
        {"c": (0, 0, 0.66), "r": (0.170, 0.125), "w": hw, "m": belt},
    ], pants, segments=18, power=0.9)
    b.loft([  # a narrow, round-shouldered body in an untucked jersey
        {"c": (0, -0.004, 0.540), "r": (0.205, 0.158), "w": hw, "m": trim},
        {"c": (0, -0.004, 0.562), "r": (0.205, 0.158), "w": hw, "m": trim},
        {"c": (0, -0.006, 0.71), "r": (0.186, 0.144), "w": {"hips": .5, "spine": .5}},
        {"c": (0, 0.000, 0.79), "r": (0.182, 0.144), "w": sw},
        {"c": (0, 0.012, 0.945), "r": (0.226, 0.148), "w": cw},
        {"c": (0, 0.010, 1.020), "r": (0.196, 0.122), "w": cw},
        {"c": (0, 0, 1.045), "r": (0.086, 0.078), "w": cw, "m": trim},
        {"c": (0, -0.010, 1.085), "r": (0.074, 0.070), "w": {"head": .7, "chest": .3}, "m": skin},
    ], jersey, segments=18, power=0.9)
    for z, y in ((0.64, -0.160), (0.74, -0.152), (0.84, -0.150), (0.94, -0.146)):  # buttoned one off
        b.box((0.012, y, z + 0.035), (0.020, 0.012, 0.020), trim, sw if z < 0.85 else cw)
    # Feelers hanging out from under the jersey, mostly round the back.
    for k, a in enumerate((0.15, 0.85, 1.35, 1.8, 2.3, 2.95)):
        at = V((math.cos(a) * 0.18, math.sin(a) * 0.14, 0.550))
        out = V((at.x, at.y, 0)).normalized()
        tentacle(b, at, V((out.x * 0.3, out.y * 0.3, -1)), 0.10 + 0.03 * (k % 2), 0.030, flesh_m, hw,
                 curl=out * 0.035, sides=6)

    # Left arm: thin, sallow, ordinary enough, in a short sleeve.
    sh, el, wr = P.SHOULDER, P.ELBOW, P.WRIST
    d1, d2 = (el - sh).normalized(), (wr - el).normalized()
    b.loft([
        {"c": sh - d1 * 0.10, "r": 0.045, "w": {"chest": .8, "upper_arm.L": .2}},
        {"c": sh - d1 * 0.035, "r": 0.076, "w": {"chest": .4, "upper_arm.L": .6}},
        {"c": sh + d1 * 0.04, "r": 0.080, "w": {"upper_arm.L": 1}},
        {"c": sh + d1 * 0.12, "r": 0.074, "w": {"upper_arm.L": 1}},
        {"c": sh + d1 * 0.135, "r": 0.076, "w": {"upper_arm.L": 1}, "m": trim},
        {"c": sh + d1 * 0.14, "r": 0.044, "w": {"upper_arm.L": 1}, "m": trim},
        {"c": el, "r": 0.040, "w": {"upper_arm.L": .5, "forearm.L": .5}, "m": skin},
        {"c": el + d2 * 0.08, "r": 0.044, "w": {"forearm.L": 1}, "m": skin},
        {"c": wr - d2 * 0.015, "r": 0.034, "w": {"forearm.L": .7, "hand.L": .3}, "m": skin},
        {"c": wr + d2 * 0.02, "r": 0.036, "w": {"hand.L": 1}, "m": skin},
    ], jersey, segments=12)
    rot = d2.to_track_quat("Z", "Y").to_matrix()
    pc = P.palm(1)
    b.ball(pc, (0.062, 0.072, 0.074), skin, 12, 8, {"hand.L": 1}, rot, power=0.85)
    b.ball(pc + V((-0.033, -0.058, 0.012)), (0.026, 0.030, 0.044), skin, 10, 7, {"hand.L": 1}, rot)

    cannon_arm(b, jersey, trim, flesh_m, dark_m, rib, lip, hole, eye, pupil)
    for s in (1, -1):
        goat_leg(b, s, pants, hem, hide, hoof, flesh_m)

    head(b, skin, skin_dark, hair, jersey, trim, None)
    pivot = V((0, 0, 1.06))
    for i, w in enumerate(b.weights):
        if w == {"head": 1}:
            b.verts[i] = pivot + (b.verts[i] - pivot) * 0.82
    return b.make("Wilbur", smooth=False)


def clips(standard):
    """Batting, one-handed: the cannon is far too big to bring up to the
    shoulder, so his human (left) hand takes the bat on its own, where the
    right hand would hold it, and the cannon hangs back by his hip, swinging
    round with the hips as a counterweight. characters.py moves bat_socket
    onto hand.L to match."""
    out = {}
    for name in ("bat_idle", "swing"):
        keys = []
        for f, p in standard[name]:
            p = {k: v.copy() for k, v in p.items()}
            p["handL"], p["gripL"], p["fistL"] = p["handR"], p["gripR"], p["fistR"]
            p["elbowL"] = V((0.3, -0.5, -1))
            turn = P.rot(p["hips"][0])
            p["handR"] = p["off"] + turn @ V((-0.46, 0.13, 0.60))
            p["elbowR"] = turn @ V((-1, 0.6, 0.1))
            p["gripR"] = turn @ V((-0.2, -0.3, -1))
            p["fistR"] = turn @ V((-1, 0, 0))
            keys.append((f, p))
        out[name] = keys
    return out
