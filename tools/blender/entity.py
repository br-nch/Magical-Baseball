"""The Entity: far too tall, pale, hunched, in a uniform made for someone else.

characters.py builds it (entity.glb) on the player's bone and animation names.
"""
import math

import bpy
from mathutils import Matrix, Vector

import player as P
from common import Builder, _linear, mat

V = Vector
# The hunch is built into the rest pose: chest pushed back, neck craning forward.
JOINTS = dict(HIPS=(0, 0.03, 1.20), SPINE=(0, 0.15, 1.37), CHEST=(0, 0.23, 1.55), NECK=(0, 0.06, 1.84),
              SHOULDER=(0.225, 0.11, 1.72), ELBOW=(0.40, 0.10, 1.22), WRIST=(0.53, 0.0, 0.76),
              THIGH=(0.10, 0.02, 1.16), KNEE=(0.125, -0.09, 0.65), ANKLE=(0.14, 0.02, 0.10),
              TOE=(0.145, -0.21, 0.035))
HEAD_SHIFT = V((0, -0.09, -0.19))  # head carried low and far forward
HEAD_TOP = V((0, -0.17, 2.30)) + HEAD_SHIFT
PLAYER_SHOULDERS = V((0, 0, 0.955))
SHOULDERS = V((0, 0.10, 1.72))


def retarget(p, shoulders=SHOULDERS, gain=(1.2, 1.7, 1.6, 2.5), stride=1.8, lift=2.0):
    """Carry the player's hand and foot targets onto the long limbs."""
    p = {k: v.copy() for k, v in p.items()}

    def reach(h):
        d = h - PLAYER_SHOULDERS
        return shoulders + V((d.x * gain[0], d.y * gain[1], d.z * (gain[3] if d.z < 0 else gain[2])))

    left, right = p["handL"], p["handR"]
    if (left - right).length < 0.16:  # both on the bat or in the glove: keep the grip
        middle = (left + right) / 2
        moved = reach(middle)
        p["handL"], p["handR"] = moved + (left - middle), moved + (right - middle)
    else:
        p["handL"], p["handR"] = reach(left), reach(right)
    for side in ("L", "R"):
        f = p[f"foot{side}"]
        p[f"foot{side}"] = V((f.x * 1.1, f.y * stride, 0.10 + (f.z - 0.10) * lift))
    p["off"] = p["off"] * stride
    return p


def _glow(name, hex_color, strength):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    rgb = [_linear(int(hex_color[i:i + 2], 16) / 255) for i in (0, 2, 4)]
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
    bsdf.inputs["Emission Strength"].default_value = strength
    m.diffuse_color = (*rgb, 1)
    return m


def _sheet(b, rows, m, holes=(), wrap=True):
    """Cloth seen from both sides. rows: lists of (point, weights)."""
    n = len(rows[0])
    for inside in (False, True):
        ids = []
        for row in rows:
            middle = sum((V(p) for p, _ in row), V((0, 0, 0))) / n
            ids.append([b.vert(V(p).lerp(middle, 0.035) if inside else p, w) for p, w in row])
        for j in range(len(rows) - 1):
            for i in range(n if wrap else n - 1):
                if (j, i) in holes:
                    continue
                k = (i + 1) % n
                face = (ids[j][i], ids[j][k], ids[j + 1][k], ids[j + 1][i])
                b.face(list(reversed(face)) if inside else face, m)


def _jersey(b, m, trim):
    """An oversized jersey hanging open down the front, torn along the bottom."""
    # Bottom to top: (height, half width, half depth, centre y, half the front opening, weights)
    rings = ((1.17, 0.270, 0.200, 0.07, 0.80, {"hips": 1}),
             (1.30, 0.245, 0.182, 0.10, 0.68, {"spine": 1}),
             (1.43, 0.228, 0.170, 0.15, 0.50, {"spine": .5, "chest": .5}),
             (1.57, 0.250, 0.178, 0.20, 0.30, {"chest": 1}),
             (1.73, 0.278, 0.165, 0.14, 0.09, {"chest": 1}),
             (1.83, 0.180, 0.125, 0.09, 0.04, {"chest": 1}),
             (1.865, 0.090, 0.090, 0.05, 0.04, {"chest": 1}))
    n = 21
    # Ragged hem: a few long tongues of cloth between short notches.
    hem = (0.02, -0.07, 0.03, -0.01, -0.11, 0.05, -0.02, -0.06, 0.04, -0.13, 0.01,
           -0.04, 0.06, -0.10, 0.00, -0.05, 0.04, -0.12, 0.02, -0.03, -0.08)
    rows = []
    for j, (z, rx, ry, yc, gap, w) in enumerate(rings):
        row = []
        for i in range(n):
            a = gap + (math.tau - 2 * gap) * i / (n - 1)
            fold = 1 + (0.030 if i % 2 else -0.020) * (1 if j < 4 else 0.3)
            x, y = rx * math.sin(a) * fold, yc - ry * math.cos(a) * fold
            weights = dict(w)
            if j == 0:  # the hem swings a little with the legs
                weights = {"hips": .85, ("thigh.L" if x > 0 else "thigh.R"): .15}
            row.append((V((x, y, z + (hem[i] if j == 0 else 0))), weights))
        rows.append(row)
    _sheet(b, rows, m, holes={(1, 6), (2, 13), (1, 14)}, wrap=False)
    # Piping down both open edges, and buttons left on one side only.
    for i, inward in ((0, 1), (n - 1, -1)):
        edge = [rows[j][i] for j in range(len(rows))]
        for (p0, w0), (p1, w1) in zip(edge, edge[1:]):
            b.loft([{"c": p0 + V((0, -0.004, 0)), "r": 0.013, "w": w0},
                    {"c": p1 + V((0, -0.004, 0)), "r": 0.013, "w": w1}], trim, segments=6)
    for j in (1, 2, 3):
        pos, w = rows[j][n - 1]
        b.box(pos + V((-0.030, -0.012, 0.02)), (0.026, 0.016, 0.026), trim, w)
    b.loft([{"c": (0, 0.05, 1.858), "r": 0.096, "w": {"chest": 1}},
            {"c": (0, 0.045, 1.890), "r": 0.068, "w": {"chest": 1}}], trim, segments=14,
           cap_start=False, cap_end=False)


def _sleeve(b, m, trim, sh, el, s, side):
    """Wide, torn and hanging past the elbow's reach."""
    along = (el - sh).normalized()
    across = along.orthogonal().normalized()
    other = along.cross(across)
    n = 10
    torn = (0.06, -0.09, 0.03, -0.04, 0.08, -0.07, 0.02, -0.11, 0.05, -0.02)
    ua = f"upper_arm.{side}"
    rows = []
    for t, r, w in ((-0.04, 0.085, {"chest": .7, ua: .3}), (0.25, 0.092, {ua: 1}), (0.88, 0.098, {ua: 1})):
        row = []
        for i in range(n):
            a = i / n * math.tau
            p = sh.lerp(el, t) + (across * math.cos(a) + other * math.sin(a)) * r
            if t > 0.8:
                p = p + along * torn[i]
            row.append((p, w))
        rows.append(row)
    _sheet(b, rows, m)
    band = []  # piping, cut on the same angles as the sleeve so it sits flush
    for t in (0.58, 0.68):
        r = 0.092 + (t - 0.25) / 0.63 * 0.006 + 0.004
        band.append([(sh.lerp(el, t) + (across * math.cos(i / n * math.tau) + other * math.sin(i / n * math.tau)) * r,
                      {ua: 1}) for i in range(n)])
    _sheet(b, band, trim)


def mesh():
    skin = mat("EntitySkin", "cfccc0", grain="skin")
    shadow = mat("EntityShadow", "77726c", grain="skin")
    dark = mat("EntityDark", "140d0f")
    eye = _glow("EntityEye", "ff1a12", 3.0)
    jersey = mat("TeamPrimary", "8c2f28", grain="cloth")
    trim = mat("TeamSecondary", "c9c2a8", grain="cloth")
    pants = mat("Pants", "77705f", grain="cloth")

    rope = mat("Rope", "b59a68", grain="wood")
    J = {k: V(v) for k, v in JOINTS.items()}
    hips, spine, chest, neck = J["HIPS"], J["SPINE"], J["CHEST"], J["NECK"]
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}
    b = Builder()

    # A starved body under far too much jersey.
    b.loft([{"c": hips + V((0, 0, -0.09)), "r": (0.040, 0.035), "w": hw},
            {"c": hips + V((0, 0, -0.02)), "r": (0.120, 0.080), "w": hw},
            {"c": hips + V((0, 0, 0.05)), "r": (0.096, 0.068), "w": hw},
            {"c": spine, "r": (0.092, 0.075), "w": sw},
            {"c": chest, "r": (0.155, 0.110), "w": cw},
            {"c": neck + V((0, 0.03, -0.08)), "r": (0.085, 0.060), "w": cw}], skin, segments=14)
    for t, rx in ((0.10, 0.128), (0.42, 0.150), (0.74, 0.165)):  # ribs
        c = spine.lerp(chest, t)
        b.loft([{"c": c + V((0, -0.008, -0.018)), "r": (rx, rx * 0.68), "w": cw},
                {"c": c + V((0, -0.008, 0.012)), "r": (rx, rx * 0.68), "w": cw}], skin, segments=14)
    _jersey(b, jersey, trim)
    # Long neck, slung forward and down to a small head.
    b.loft([{"c": neck + V((0, 0.03, -0.04)), "r": 0.055, "w": cw},
            {"c": (0, -0.09, 1.86), "r": 0.040, "w": {"chest": .5, "head": .5}},
            {"c": V((0, -0.14, 2.09)) + HEAD_SHIFT, "r": 0.043, "w": {"head": 1}}], skin, segments=12)

    head = {"head": 1}
    first_head_vert = len(b.verts)
    b.loft([{"c": (0, -0.165, 2.045), "r": (0.040, 0.045), "w": head},
            {"c": (0, -0.175, 2.09), "r": (0.078, 0.085), "w": head},
            {"c": (0, -0.165, 2.19), "r": (0.108, 0.108), "w": head},
            {"c": (0, -0.150, 2.29), "r": (0.112, 0.115), "w": head},
            {"c": (0, -0.140, 2.37), "r": (0.070, 0.078), "w": head}], skin, segments=18)
    for s in (1, -1):
        b.ball((s * 0.043, -0.262, 2.200), (0.033, 0.018, 0.027), dark, 14, 8, head)
        b.ball((s * 0.043, -0.281, 2.198), (0.010, 0.007, 0.010), eye, 10, 6, head)
        b.ball((s * 0.060, -0.232, 2.135), (0.020, 0.018, 0.038), shadow, 10, 6, head)  # hollow cheek
    b.box((0, -0.268, 2.112), (0.076, 0.012, 0.008), dark, head)  # a long lipless mouth
    for s in (1, -1):
        b.box((s * 0.044, -0.263, 2.117), (0.020, 0.012, 0.008), dark, head,
              Matrix.Rotation(math.radians(-s * 24), 3, "Y"))

    for i in range(first_head_vert, len(b.verts)):
        b.verts[i] = b.verts[i] + HEAD_SHIFT

    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = (P.mirror(J[n], s) for n in ("SHOULDER", "ELBOW", "WRIST"))
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        b.loft([{"c": sh + V((-s * 0.05, 0, 0)), "r": 0.045, "w": {"chest": .8, ua: .2}},
                {"c": sh, "r": 0.044, "w": {"chest": .4, ua: .6}},
                {"c": el, "r": 0.036, "w": {ua: .5, fa: .5}},
                {"c": el.lerp(wr, 0.10), "r": 0.023, "w": {fa: 1}},
                {"c": el.lerp(wr, 0.45), "r": 0.031, "w": {fa: 1}},
                {"c": wr, "r": 0.019, "w": {fa: .5, ha: .5}}], skin, segments=12)
        _sleeve(b, jersey, trim, sh, el, s, side)
        along = (wr - el).normalized()
        palm = wr + along * 0.065
        b.loft([{"c": wr, "r": 0.022, "w": {ha: 1}},
                {"c": palm, "r": (0.030, 0.050), "w": {ha: 1}},
                {"c": palm + along * 0.04, "r": (0.020, 0.040), "w": {ha: 1}}], skin, segments=10)
        for dy, length in ((-0.040, 0.15), (-0.013, 0.19), (0.015, 0.18), (0.042, 0.13)):
            root = palm + along * 0.035 + V((0, dy, 0))
            mid = root + along * length * 0.55 + V((0, dy * 0.4, 0))
            end = mid + along * length * 0.45 + V((-s * 0.035, dy * 0.2, 0))
            b.loft([{"c": root, "r": 0.013, "w": {ha: 1}}, {"c": mid, "r": 0.010, "w": {ha: 1}},
                    {"c": end, "r": 0.003, "w": {ha: 1}}], skin, segments=8)

        hp, kn, an = (P.mirror(J[n], s) for n in ("THIGH", "KNEE", "ANKLE"))
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        # Pants that give up a hand's width below the knee.
        b.loft([{"c": hp + V((-s * 0.005, 0, 0.02)), "r": 0.084, "w": {"hips": .6, th: .4}},
                {"c": hp.lerp(kn, 0.3), "r": 0.066, "w": {th: 1}},
                {"c": hp.lerp(kn, 0.9), "r": 0.050, "w": {th: .8, sn: .2}},
                {"c": kn, "r": 0.055, "w": {th: .5, sn: .5}},
                {"c": kn.lerp(an, 0.16), "r": 0.050, "w": {sn: 1}}], pants, segments=12, cap_end=False)
        torn = (0.05, -0.04, 0.02, -0.06, 0.01, -0.02, 0.06, -0.05, 0.00, -0.03)
        along = (an - kn).normalized()
        rows = []
        for t, r in ((0.16, 0.050), (0.28, 0.058)):
            row = []
            for i in range(10):
                a = i / 10 * math.tau
                q = kn.lerp(an, t) + V((math.cos(a) * r, math.sin(a) * r, 0))
                if t > 0.2:
                    q = q + along * torn[i]
                row.append((q, {sn: 1}))
            rows.append(row)
        _sheet(b, rows, pants)
        b.loft([{"c": kn.lerp(an, 0.20), "r": 0.032, "w": {sn: 1}},
                {"c": kn.lerp(an, 0.55), "r": 0.040, "w": {sn: 1}},
                {"c": an, "r": 0.020, "w": {sn: .5, ft: .5}}], skin, segments=10)
        # Long bare feet.
        toe = P.mirror(J["TOE"], s)
        b.loft([{"c": an + V((0, 0.035, -0.05)), "r": 0.030, "w": {ft: 1}},
                {"c": an + V((0, -0.01, -0.045)), "r": 0.050, "w": {ft: 1}},
                {"c": toe + V((0, 0.04, 0.0)), "r": (0.055, 0.028), "w": {ft: 1}}], skin, segments=10)
        for dx in (-0.032, 0.0, 0.032):
            b.loft([{"c": toe + V((dx, 0.05, 0)), "r": 0.017, "w": {ft: 1}},
                    {"c": toe + V((dx * 1.5, -0.075, -0.022)), "r": 0.005, "w": {ft: 1}}], skin, segments=8)

    seat = lambda z, rx, ry, w, m=pants: {"c": V((0, hips.y, z)), "r": (rx, ry), "w": w, "m": m}
    b.loft([seat(1.090, 0.110, 0.060, hw), seat(1.120, 0.180, 0.092, hw), seat(1.165, 0.184, 0.108, hw),
            seat(1.235, 0.160, 0.105, hw), seat(1.262, 0.135, 0.092, hw)], pants, segments=16)
    b.loft([seat(1.222, 0.170, 0.115, hw, rope), seat(1.252, 0.150, 0.102, hw, rope)], rope, segments=16)
    knot = V((0.085, hips.y - 0.100, 1.238))  # tied off to one side
    b.ball(knot, (0.028, 0.020, 0.022), rope, 10, 6, hw)
    for dx, drop in ((-0.004, 0.085), (0.022, 0.065)):
        b.loft([{"c": knot, "r": 0.010, "w": hw},
                {"c": knot + V((dx, -0.014, -drop)), "r": 0.008, "w": hw}], rope, segments=6)
    return b.make("Entity")
