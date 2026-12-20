"""Goose: one hostile Canada goose in a ballcap. About 0.8 m to the top of the cap.

characters.py builds it (goose.glb) on the player's bone and animation names:
the wings are the arms (the wingtips hold the bat and wear the glove), and the
long neck swings with the head bone, so turning the head swings the whole neck.
It also has a `jaw` bone for the lower bill, which opens in its own `honk`
animation and during the pitch windup. Only the cap takes team colours.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector

import player as P
from common import Builder, mat

V = Vector
JOINTS = dict(HIPS=(0, 0.05, 0.26), SPINE=(0, 0.0, 0.32), CHEST=(0, -0.05, 0.40), NECK=(0, -0.11, 0.45),
              SHOULDER=(0.115, -0.02, 0.43), ELBOW=(0.180, 0.035, 0.335), WRIST=(0.215, 0.0, 0.230),
              THIGH=(0.062, 0.03, 0.24), KNEE=(0.068, -0.015, 0.135), ANKLE=(0.072, 0.0, 0.045),
              TOE=(0.074, -0.11, 0.012))
# The head is modelled small and scaled up about the top of the neck.
HEAD_PIVOT, HEAD_SCALE = V((0, -0.075, 0.690)), 1.32


def _grow(p):
    return HEAD_PIVOT + (V(p) - HEAD_PIVOT) * HEAD_SCALE


HEAD_TOP = _grow((0, -0.10, 0.79))
JAW = (_grow((0, -0.150, 0.693)), _grow((0, -0.215, 0.684)))  # hinge to bill tip
SHOULDERS = V((0, -0.02, 0.43))
PLAYER_SHOULDERS = V((0, 0, 0.955))
SCALE = 0.55
GLOVE_SCALE = 0.6  # wing reach over the player's arm reach
STEP = 0.45  # leg length over the player's

# Canada goose colours, painted flat with feather scallops on the back and wings.
BROWN, PALE, BUFF, INK, WHITE = (122, 104, 84), (178, 160, 136), (214, 200, 176), (24, 22, 22), (238, 236, 228)


def _image_mat(name, w, h, px, repeat=True, grain=0.06, seed=None):
    """A painted texture from px(x, y) -> rgb, with a little noise. Row 0 is the bottom."""
    rnd = random.Random(seed or name)
    flat = []
    for y in range(h):
        for x in range(w):
            c = px(x, y)
            k = 1 + rnd.uniform(-grain, grain)
            flat.extend((min(c[0] * k / 255, 1), min(c[1] * k / 255, 1), min(c[2] * k / 255, 1), 1.0))
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels = flat
    img.pack()
    m = mat(name, "ffffff", image=img)
    if repeat:
        next(n for n in m.node_tree.nodes if n.type == "TEX_IMAGE").extension = "REPEAT"
    return m


def _scallops(base, edge, dark, rows=4, cols=4):
    """Rows of overlapping feathers: a pale fringe round each, darker toward the root."""
    n = 32
    ch, cw = n / rows, n / cols

    def px(x, y):
        r = int(y // ch)
        u = ((x + (cw / 2 if r % 2 else 0)) % cw) / cw - 0.5
        v = (y % ch) / ch  # 0 at the feather tip, 1 at its root
        d = math.hypot(u * 1.25, (v - 0.85) * 0.9)
        if 0.43 < d < 0.53:
            return edge
        if d >= 0.53:
            return dark
        t = min(max(v, 0), 1)
        return tuple(base[i] * (1 - 0.18 * t) for i in range(3))
    return px


def materials():
    return dict(
        back=_image_mat("GooseBack", 32, 32, _scallops(BROWN, PALE, (92, 78, 64))),
        wing=_image_mat("GooseWing", 32, 32, _scallops((108, 92, 76), BUFF, (70, 60, 50), rows=3, cols=3)),
        breast=_image_mat("GooseBreast", 32, 32, _scallops(BUFF, (232, 222, 204), (190, 174, 150), rows=5, cols=5)),
        quill=mat("GooseQuill", "3a332e", grain="cloth"),
        black=mat("GooseBlack", "1c1a1a", grain="skin"),
        white=mat("GooseWhite", "eeece4", grain="skin"),
        bill=mat("GooseBill", "151414", grain="leather"),
        mouth=mat("GooseMouth", "b5485a", grain="skin"),
        foot=mat("GooseFoot", "2a2726", grain="leather"),
        cap=mat("TeamPrimary", "b8452f", grain="cloth"),
        trim=mat("TeamSecondary", "d6ad52", grain="cloth"),
    )


# ---------------------------------------------------------------- head
SIDE_Y, SIDE_Z = (-0.170, -0.040), (0.640, 0.765)


def head_side():
    """The side of the head: black, a white chinstrap and a flat, furious eye."""
    w, h = 52, 50  # (y, z) from the bill back, row 0 at the bottom

    def to_px(y, z):
        return (y - SIDE_Y[0]) / (SIDE_Y[1] - SIDE_Y[0]) * w, (z - SIDE_Z[0]) / (SIDE_Z[1] - SIDE_Z[0]) * h

    cx, cz = to_px(-0.098, 0.690)  # chinstrap centre
    ex, ez = to_px(-0.128, 0.713)  # eye

    def px(x, y):
        c = INK
        # Chinstrap: a white crescent from behind the eye, under the jaw.
        if ((x - cx) / 11.5) ** 2 + ((y - cz) / 10.0) ** 2 <= 1 and y < ez - 2.5:
            c = WHITE
        # Eye: dark brown iris in a thin lid, with a hard brow slanting down to the bill.
        if ((x - ex) / 4.2) ** 2 + ((y - ez) / 3.6) ** 2 <= 1:
            c = (62, 34, 22)
            if ((x - ex) / 2.3) ** 2 + ((y - ez) / 2.3) ** 2 <= 1:
                c = (8, 6, 6)
            if abs(x - (ex + 1.0)) < 1 and abs(y - (ez + 1.0)) < 1:
                c = (250, 246, 236)
        brow = ez + 4.6 - (x - ex) * 0.6  # higher at the back, low at the bill
        if abs(y - brow) < 1.3 and -7 < x - ex < 6:
            c = (96, 92, 88)
        return c
    return _image_mat("GooseHead", w, h, px, repeat=False, grain=0.04)


def head(b, M):
    hw = {"head": 1}
    first = len(b.faces)
    # A wedge of a head, longer than it is tall, flat on the sides for the painting.
    b.detail, b.boxy = True, 1.0
    b.loft([{"c": (0, -0.040, 0.705), "r": (0.022, 0.026), "w": hw},
            {"c": (0, -0.060, 0.712), "r": (0.040, 0.042), "w": hw},
            {"c": (0, -0.105, 0.712), "r": (0.042, 0.040), "w": hw},
            {"c": (0, -0.140, 0.703), "r": (0.032, 0.028), "w": hw},
            {"c": (0, -0.152, 0.697), "r": (0.022, 0.018), "w": hw}], M["black"], segments=8, power=0.8)
    b.detail, b.boxy = False, 0.55
    side = head_side()
    for i in range(first, len(b.faces)):
        pts = [b.verts[v] for v in b.faces[i]]
        n = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
        if abs(n.x) > 0.45:
            b.face_mats[i] = b._mi(side)
            b.uvs[i] = [((p.y - SIDE_Y[0]) / (SIDE_Y[1] - SIDE_Y[0]), (p.z - SIDE_Z[0]) / (SIDE_Z[1] - SIDE_Z[0]))
                        for p in pts]
    # Upper bill: a flat wedge with a hooked nail at the tip.
    up = [(0.020, -0.148, 0.706), (-0.020, -0.148, 0.706), (-0.012, -0.215, 0.692), (0.012, -0.215, 0.692)]
    lo = [(0.021, -0.150, 0.690), (-0.021, -0.150, 0.690), (-0.012, -0.217, 0.686), (0.012, -0.217, 0.686)]
    _slab(b, up, lo, M["bill"], hw)
    b.poly([(0.006, -0.215, 0.692), (-0.006, -0.215, 0.692), (0, -0.224, 0.684)], M["bill"], hw)
    # Lower bill on the jaw bone, pink inside, closed by default.
    jw = {"jaw": 1}
    top = [(0.017, -0.150, 0.689), (-0.017, -0.150, 0.689), (-0.010, -0.212, 0.685), (0.010, -0.212, 0.685)]
    bot = [(0.015, -0.148, 0.678), (-0.015, -0.148, 0.678), (-0.008, -0.208, 0.681), (0.008, -0.208, 0.681)]
    _slab(b, top, bot, M["bill"], jw, top_mat=M["mouth"])
    b.ball((0, -0.150, 0.690), (0.012, 0.012, 0.010), M["mouth"], 8, 5, hw)  # mouth corner, hides the hinge
    cap(b, M, hw)


def _slab(b, top, bot, m, w, top_mat=None):
    """A flat plate. top and bot are matching outlines, in either winding."""
    area = sum(top[i][0] * top[(i + 1) % 4][1] - top[(i + 1) % 4][0] * top[i][1] for i in range(4))
    if area > 0:  # make them clockwise seen from above
        top, bot = top[::-1], bot[::-1]
    b.poly(top[::-1], top_mat or m, w)
    b.poly(bot, m, w)
    for i in range(4):
        j = (i + 1) % 4
        b.poly((top[i], top[j], bot[j], bot[i]), m, w)


def cap(b, M, w):
    """A ballcap perched on the little head, tipped forward over the eyes."""
    first = len(b.verts)
    b.loft([{"c": (0, -0.092, 0.736), "r": (0.046, 0.056), "w": w},
            {"c": (0, -0.092, 0.764), "r": (0.043, 0.051), "w": w},
            {"c": (0, -0.090, 0.784), "r": (0.025, 0.028), "w": w}], M["cap"], segments=18, power=1.25)
    b.ball((0, -0.090, 0.786), (0.008, 0.008, 0.005), M["trim"], 8, 5, w)
    y0, y1 = -0.140, -0.186
    top = [(-0.038, y0, 0.745), (0.038, y0, 0.745), (0.028, y1, 0.738), (-0.028, y1, 0.738)]
    bot = [(x, y, z - 0.008) for x, y, z in top]
    b.poly(top[::-1], M["cap"], w)
    b.poly(bot, M["trim"], w)
    for i in range(4):
        j = (i + 1) % 4
        b.poly((top[i], top[j], bot[j], bot[i]), M["cap"], w)
    tip = Matrix.Rotation(math.radians(6), 3, "X")  # pulled down at the front
    pivot = V((0, -0.092, 0.738))
    for i in range(first, len(b.verts)):
        b.verts[i] = pivot + tip @ (b.verts[i] - pivot)


# ---------------------------------------------------------------- body
def body(b, M):
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    first = len(b.faces)
    # A fat teardrop, tail low at the back, breast pushed up and out.
    b.loft([{"c": (0, 0.265, 0.262), "r": (0.022, 0.014), "w": hw},
            {"c": (0, 0.225, 0.262), "r": (0.068, 0.046), "w": hw},
            {"c": (0, 0.155, 0.272), "r": (0.118, 0.102), "w": hw},
            {"c": (0, 0.070, 0.297), "r": (0.142, 0.132), "w": {"hips": .5, "spine": .5}},
            {"c": (0, -0.012, 0.333), "r": (0.146, 0.140), "w": sw},
            {"c": (0, -0.080, 0.380), "r": (0.122, 0.118), "w": cw},
            {"c": (0, -0.115, 0.428), "r": (0.078, 0.074), "w": cw},
            {"c": (0, -0.120, 0.452), "r": (0.050, 0.048), "w": cw}], M["back"], segments=16, power=0.95)
    for i in range(first, len(b.faces)):
        pts = [b.verts[v] for v in b.faces[i]]
        n = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
        c = sum(pts, V((0, 0, 0))) / len(pts)
        if c.y > 0.20 and n.z < 0.3:
            b.face_mats[i] = b._mi(M["white"])  # white under the tail
        elif c.y > 0.23:
            b.face_mats[i] = b._mi(M["black"])  # black tail tip
        elif n.y < -0.25 or n.z < -0.55:
            b.face_mats[i] = b._mi(M["breast"])
    # Black tail feathers fanned out at the back.
    b.loft([{"c": (0, 0.210, 0.285), "r": (0.044, 0.013), "w": hw},
            {"c": (0, 0.285, 0.292), "r": (0.056, 0.011), "w": hw},
            {"c": (0, 0.318, 0.298), "r": (0.022, 0.006), "w": hw}], M["black"], segments=6)

    # The neck: an S, swung by the head bone from its base. Black all the way up.
    rings = ((0.430, -0.112, 0.056, {"chest": 1}), (0.490, -0.132, 0.046, {"chest": .7, "head": .3}),
             (0.550, -0.126, 0.040, {"chest": .3, "head": .7}), (0.610, -0.098, 0.038, {"head": 1}),
             (0.665, -0.078, 0.038, {"head": 1}), (0.700, -0.066, 0.034, {"head": 1}))
    b.loft([{"c": (0, y, z), "r": r, "w": w} for z, y, r, w in rings], M["black"], segments=14)


def wings(b, M):
    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = (P.mirror(V(JOINTS[k]), s) for k in ("SHOULDER", "ELBOW", "WRIST"))
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d1, d2 = (el - sh).normalized(), (wr - el).normalized()
        tip = wr + d2 * 0.085
        # A flat, broad wing lying against the body, narrowing to dark primaries.
        b.loft([{"c": sh - d1 * 0.03, "r": (0.022, 0.046), "w": {"chest": .6, ua: .4}},
                {"c": sh + d1 * 0.04, "r": (0.028, 0.072), "w": {ua: 1}},
                {"c": el, "r": (0.028, 0.082), "w": {ua: .5, fa: .5}},
                {"c": el.lerp(wr, 0.6), "r": (0.025, 0.068), "w": {fa: 1}},
                {"c": wr, "r": (0.021, 0.054), "w": {fa: .4, ha: .6}, "m": M["quill"]},
                {"c": wr.lerp(tip, 0.6), "r": (0.015, 0.040), "w": {ha: 1}, "m": M["quill"]},
                {"c": tip, "r": (0.006, 0.012), "w": {ha: 1}, "m": M["quill"]}], M["wing"], segments=8)
        # Two loose primaries splayed off the tip, where the bat sits.
        across = d2.cross(V((s, 0, 0))).normalized()
        for k in (-1, 1):
            root = wr.lerp(tip, 0.45) + across * 0.010 * k
            end = tip + d2 * 0.025 + across * 0.010 * k
            b.loft([{"c": root, "r": (0.006, 0.014), "w": {ha: 1}},
                    {"c": end, "r": (0.003, 0.005), "w": {ha: 1}}], M["quill"], segments=6)


def legs(b, M):
    for s, side in ((1, "L"), (-1, "R")):
        hp, kn, an = (P.mirror(V(JOINTS[k]), s) for k in ("THIGH", "KNEE", "ANKLE"))
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.loft([{"c": hp + V((0, 0, 0.02)), "r": 0.040, "w": {"hips": .6, th: .4}},
                {"c": hp.lerp(kn, 0.6), "r": 0.034, "w": {th: 1}, "m": M["breast"]},
                {"c": kn, "r": 0.016, "w": {th: .5, sn: .5}, "m": M["foot"]},
                {"c": an, "r": 0.013, "w": {sn: .5, ft: .5}, "m": M["foot"]}], M["back"], segments=8)
        # A big flat webbed foot: three toes splayed, the web between them.
        x = s * 0.072
        heel = V((x, 0.005, 0.014))
        toes = [V((x + s * dx, -0.105, 0.008)) for dx in (-0.045, 0.0, 0.045)]
        fw = {ft: 1}
        web = [heel, toes[0], toes[1], toes[2]]
        _slab(b, [q + V((0, 0, 0.010)) for q in web], [q - V((0, 0, 0.006)) for q in web], M["foot"], fw)
        for t in toes:
            b.loft([{"c": heel + V((0, -0.01, 0.010)), "r": 0.010, "w": fw},
                    {"c": t + V((0, 0, 0.006)), "r": 0.007, "w": fw}], M["foot"], segments=6)
        b.ball(heel + V((0, 0.0, 0.025)), (0.016, 0.018, 0.024), M["foot"], 8, 5, {sn: .5, ft: .5})


def mesh():
    M = materials()
    b = Builder()
    body(b, M)
    wings(b, M)
    legs(b, M)
    first = len(b.verts)
    head(b, M)
    for i in range(first, len(b.verts)):
        b.verts[i] = _grow(b.verts[i])
    return b.make("Goose", smooth=False)


def glove():
    """The standard glove, cut down to goose size. Worn the same way."""
    ob = P.build_glove()
    for v in ob.data.vertices:
        v.co *= GLOVE_SCALE
    return ob


# ---------------------------------------------------------------- animation
def retarget(p):
    """Carry the player's hand and foot targets onto the wings and short legs."""
    p = {k: v.copy() for k, v in p.items()}

    def reach(h):
        return SHOULDERS + (h - PLAYER_SHOULDERS) * SCALE

    left, right = p["handL"], p["handR"]
    if (left - right).length < 0.16:  # both on the bat: keep the grip
        middle = (left + right) / 2
        moved = reach(middle)
        p["handL"], p["handR"] = moved + (left - middle) * SCALE, moved + (right - middle) * SCALE
    else:
        for s, side in ((1, "L"), (-1, "R")):
            h = p[f"hand{side}"]
            # A hand hanging low at the side folds its wing back along the body, like a goose's.
            rest = min(max((0.82 - h.z) / 0.14, 0), 1) * min(max((h.y + 0.28) / 0.14, 0), 1)
            p[f"hand{side}"] = reach(h).lerp(V((s * 0.165, 0.17, 0.33)), rest)
            p[f"elbow{side}"] = p[f"elbow{side}"].lerp(V((s * 1.0, 0.2, 0.6)), rest)
    for side in ("L", "R"):
        f = p[f"foot{side}"]
        p[f"foot{side}"] = V((f.x * 0.5, f.y * STEP, JOINTS["ANKLE"][2] + (f.z - 0.10) * STEP))
    p["off"] = p["off"] * STEP
    return p


def clips():
    """The honk: neck low and thrust forward, wings out, bill wide open."""
    rest = P.pose(off=(0, 0, -0.035), chest=(0, 6, 0),
                  handL=(0.36, -0.14, 0.66), handR=(-0.36, -0.14, 0.66),
                  footL=(0.19, 0, 0.10), footR=(-0.19, 0, 0.10))
    hiss = P.pose(off=(0, -0.05, -0.08), hips=(0, 6, 0), chest=(0, 14, 0), head=(0, 38, 0),
                  handL=(0.78, 0.10, 1.05), handR=(-0.78, 0.10, 1.05),
                  fistL=(0, 0, 1), fistR=(0, 0, 1), elbowL=(1, 0.3, 0.5), elbowR=(-1, 0.3, 0.5),
                  footL=(0.21, -0.06, 0.10), footR=(-0.19, 0.06, 0.10))
    lunge = P.pose(off=(0, -0.10, -0.06), hips=(0, 10, 0), chest=(0, 18, 0), head=(0, 50, 0),
                   handL=(0.82, 0.18, 1.12), handR=(-0.82, 0.18, 1.12),
                   fistL=(0, 0, 1), fistR=(0, 0, 1), elbowL=(1, 0.3, 0.5), elbowR=(-1, 0.3, 0.5),
                   footL=(0.21, -0.10, 0.10), footR=(-0.19, 0.06, 0.10))
    return {"honk": [(0, rest), (6, hiss), (10, lunge), (16, hiss), (20, lunge), (28, hiss), (40, rest)]}


# When the bill is open, in degrees: (frame, angle) keys, held flat outside them.
BILL = {"honk": ((0, 0), (5, 0), (8, 38), (12, 26), (16, 38), (22, 30), (30, 34), (38, 0)),
        "pitch": ((0, 0), (5, 0), (8, 40), (12, 28), (15, 40), (20, 0))}


def bill_open(name, frame):
    keys = BILL.get(name)
    if not keys:
        return 0.0
    for (f0, a), (f1, c) in zip(keys, keys[1:]):
        if f0 <= frame <= f1:
            return a + (c - a) * (frame - f0) / (f1 - f0)
    return 0.0


def jaw_pose(R, H, table, name, frame):
    """Key the lower bill: the head's rotation, opened about the hinge."""
    R["jaw"] = R["head"] @ Matrix.Rotation(math.radians(bill_open(name, frame)), 3, "X")
    H["jaw"] = H["head"] + R["head"] @ (table["jaw"][1] - table["head"][1])
