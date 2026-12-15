"""Home Run: a yellow, balding, paunchy everyman dad, and an offense-first catcher.

characters.py builds him (home_run.glb) on the player's own skeleton. His skin,
the sparse brown fringe and the shoes are fixed colours; the jersey and pants use
TeamPrimary and TeamSecondary. He wears the standard bat and glove.
"""
import math

import bpy
from mathutils import Vector

import player as P
from common import Builder, mat

V = Vector
FACE_X, FACE_Z = (-0.235, 0.235), (1.06, 1.42)


def face_image():
    """Painted face: big round eyes, a heavy nose shadow, five o'clock shadow and a wide grin."""
    w, h = 48, 40
    skin = (244, 206, 36)
    ink, white = (40, 30, 22), (250, 250, 242)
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
            top = max(0, (8 - y) / 8)
            px[y][x] = mix(px[y][x], (178, 134, 22), min(0.5 * side + 0.25 * top, 0.6))
    rect(22, 13, 25, 24, (252, 224, 80), 0.5)                    # lit nose bridge
    rect(9, 23, 15, 28, (232, 150, 50), 0.35, True)              # ruddy cheeks
    # Five o'clock shadow over the jaw and upper lip.
    for y in range(26, 40):
        rect(8, y, 39, y, (120, 96, 40), 0.10 + 0.012 * (y - 26))
    rect(10, 33, 37, 39, (110, 88, 40), 0.25)
    # Bags under the eyes; brows lifted at the outer ends for a friendly look.
    rect(11, 22, 20, 22, (190, 140, 24), 0.7, True)
    for x in range(10, 21):
        y = 7 + abs(x - 15) // 3
        rect(x, y, x, y + 1, ink, 0.95, True)
    # Big round eyes with small pupils, set close.
    ellipse(15.3, 15.0, 5.6, 5.2, ink, 1.0, True)
    ellipse(15.3, 15.0, 4.7, 4.3, white, 1.0, True)
    ellipse(17.2, 15.6, 1.7, 1.8, ink, 1.0, True)
    rect(17, 14, 17, 14, white, 1.0, True)
    # A wide, easy smile: a curved lip line with a lighter lower lip.
    for x in range(12, 36):
        t = (x - 23.5) / 11.5
        top = int(31 - 3.8 * t * t)
        bot = int(34 + 1.0 - 2.4 * t * t)
        rect(x, top, x, bot, (92, 34, 30))
        if abs(t) < 0.8:
            rect(x, top + 1, x, top + 2, white, 1.0)
        rect(x, top - 1, x, top - 1, ink, 0.5)
    rect(16, 36, 31, 36, (222, 150, 40), 0.5)
    # Chin line.
    rect(20, 36, 27, 36, (150, 112, 26), 0.35)
    img = bpy.data.images.new("home_run_face", w, h, alpha=True)
    flat = []
    for row in reversed(px):
        for c in row:
            flat.extend([c[0] / 255, c[1] / 255, c[2] / 255, 1.0])
    img.pixels = flat
    img.pack()
    return img


def head(b, skin, skin_dark, hair, ink, white):
    """The house head, rounder and balder, with a big jaw and a sagging chin."""
    w = {"head": 1}
    rings = ((1.020, 0.110, -0.200, 0.100), (1.100, 0.210, -0.240, 0.185),
             (1.240, 0.252, -0.244, 0.232), (1.390, 0.248, -0.240, 0.238),
             (1.455, 0.180, -0.172, 0.180), (1.490, 0.085, -0.082, 0.100))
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
    bpy.data.materials["Face"].name = "HomeRunFace"
    for s in (1, -1):
        b.ball((s * 0.266, 0.012, 1.240), (0.034, 0.056, 0.076), skin, 12, 8, w)      # ears
        b.ball((s * 0.292, 0.006, 1.240), (0.012, 0.030, 0.042), skin_dark, 10, 6, w)
        # The fringe: a thin horseshoe of hair above the ears and round the back.
        b.ball((s * 0.236, 0.040, 1.300), (0.026, 0.070, 0.070), hair, 10, 7, w)
    b.loft([{"c": (0.0, 0.215, z), "r": (r, 0.026), "w": w} for z, r in
            ((1.330, 0.190), (1.280, 0.215), (1.220, 0.205))], hair, segments=10)
    # A big, round nose, sticking out.
    b.ball((0, -0.268, 1.222), (0.046, 0.050, 0.052), skin_dark, 10, 7, w)
    b.ball((0, -0.288, 1.200), (0.032, 0.028, 0.030), skin, 8, 6, w)
    # Double chin and a heavy jaw.
    b.ball((0, -0.100, 1.050), (0.130, 0.100, 0.040), skin, 12, 7, w)
    # Two lonely wisps on top.
    for dx, lean in ((-0.020, -0.4), (0.030, 0.5)):
        b.loft([{"c": (dx + lean * 0.01 * k, 0.020, 1.488 + 0.026 * k), "r": 0.006, "w": w}
                for k in range(4)], hair, segments=5)


def mesh():
    skin = mat("HomeRunSkin", "f4ce24", grain="skin")
    skin_dark = mat("HomeRunSkinDark", "d6aa12", grain="skin")
    hair = mat("HomeRunHair", "4a3220", grain="wood")
    jersey = mat("TeamPrimary", "3a64a8", grain="cloth")
    trim = mat("TeamSecondary", "f0efe6", grain="cloth")
    shoe = mat("HomeRunShoes", "2a2830", grain="leather")
    belt = mat("HomeRunBelt", "3a2a1c", grain="leather")
    ink = mat("HomeRunInk", "281e16", grain="cloth")
    white = mat("HomeRunWhite", "f6f4ea", grain="cloth")

    b = Builder()
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    b.loft([  # seat of the pants, with a belt sinking under the belly
        {"c": (0, 0, 0.47), "r": (0.150, 0.110), "w": hw},
        {"c": (0, 0, 0.56), "r": (0.200, 0.150), "w": hw},
        {"c": (0, 0, 0.60), "r": (0.200, 0.152), "w": hw, "m": belt},
        {"c": (0, 0, 0.64), "r": (0.198, 0.150), "w": hw, "m": belt},
    ], trim, segments=18, power=0.9)
    b.loft([  # an untucked jersey over a big round belly
        {"c": (0, -0.020, 0.560), "r": (0.226, 0.204), "w": hw, "m": trim},
        {"c": (0, -0.040, 0.600), "r": (0.248, 0.236), "w": hw, "m": trim},
        {"c": (0, -0.050, 0.700), "r": (0.262, 0.258), "w": {"hips": .5, "spine": .5}},
        {"c": (0, -0.040, 0.800), "r": (0.255, 0.240), "w": sw},
        {"c": (0, -0.014, 0.930), "r": (0.248, 0.170), "w": cw},
        {"c": (0, 0, 1.015), "r": (0.205, 0.120), "w": cw},
        {"c": (0, 0, 1.042), "r": (0.098, 0.086), "w": cw, "m": trim},
        {"c": (0, 0, 1.075), "r": (0.088, 0.082), "w": {"head": .7, "chest": .3}, "m": skin},
    ], jersey, segments=18, power=0.9)

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = P.mirror(P.SHOULDER, s), P.mirror(P.ELBOW, s), P.mirror(P.WRIST, s)
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        b.loft([  # short sleeve, thick bare forearm
            {"c": sh - d1 * 0.10, "r": 0.056, "w": {"chest": .8, ua: .2}},
            {"c": sh - d1 * 0.035, "r": 0.092, "w": {"chest": .4, ua: .6}},
            {"c": sh + d1 * 0.05, "r": 0.095, "w": {ua: 1}},
            {"c": sh + d1 * 0.12, "r": 0.090, "w": {ua: 1}},
            {"c": sh + d1 * 0.125, "r": 0.070, "w": {ua: 1}, "m": skin},
            {"c": el, "r": 0.062, "w": {ua: .5, fa: .5}, "m": skin},
            {"c": el + d2 * 0.08, "r": 0.070, "w": {fa: 1}, "m": skin},
            {"c": el + d2 * 0.16, "r": 0.060, "w": {fa: 1}, "m": skin},
            {"c": wr - d2 * 0.015, "r": 0.047, "w": {fa: .7, ha: .3}, "m": skin},
            {"c": wr + d2 * 0.02, "r": 0.046, "w": {ha: 1}, "m": skin},
        ], jersey, segments=12)
        rot = d2.to_track_quat("Z", "Y").to_matrix()
        pc = P.palm(s)
        b.ball(pc, (0.074, 0.082, 0.078), skin, 12, 8, {ha: 1}, rot, power=0.85)
        b.ball(pc + V((-s * 0.037, -0.064, 0.012)), (0.032, 0.036, 0.044), skin, 10, 7, {ha: 1}, rot)

        hp, kn, an = P.mirror(P.THIGH, s), P.mirror(P.KNEE, s), P.mirror(P.ANKLE, s)
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.loft([  # baseball pants to the knee, then stirrup socks
            {"c": hp + V((0, 0, 0.02)), "r": 0.098, "w": {"hips": .6, th: .4}, "m": trim},
            {"c": hp.lerp(kn, 0.4), "r": 0.110, "w": {th: 1}},
            {"c": kn + V((0, 0, -0.01)), "r": 0.096, "w": {th: .5, sn: .5}},
            {"c": kn + V((0, 0, -0.06)), "r": 0.088, "w": {sn: 1}},
            {"c": kn + V((0, 0, -0.065)), "r": 0.058, "w": {sn: 1}, "m": jersey},
            {"c": an + V((0, 0, 0.025)), "r": 0.054, "w": {sn: 1}, "m": jersey},
        ], trim, segments=12, cap_start=False)
        fx = s * 0.142
        b.ball((fx, -0.055, 0.068), (0.088, 0.152, 0.068), shoe, 16, 10, {ft: 1}, power=0.85)
        b.ball((fx, -0.138, 0.070), (0.092, 0.082, 0.070), shoe, 14, 9, {ft: 1})
        b.ball((fx, -0.065, 0.022), (0.096, 0.170, 0.022), white, 16, 6, {ft: 1}, power=0.8)

    head(b, skin, skin_dark, hair, ink, white)
    pivot = V((0, 0, 1.06))
    for i, w in enumerate(b.weights):
        if w == {"head": 1}:
            b.verts[i] = pivot + (b.verts[i] - pivot) * 0.86
    return b.make("HomeRun", smooth=False)
