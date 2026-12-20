"""Blobber: an all-consuming green ooze out of a pulp horror paperback.

A deliberate style break: one smooth, high-resolution, glossy skin of clear
green goo instead of faceted, painted panels. His only face is a round white
mask with a smiley face, pressed into the front of the goo, and it stays the
same size however big he gets. What he has eaten floats inside him: a couple
of baseballs, a bone and somebody's cap. He bats with a pseudopod grown out
of his right hand.

characters.py builds him (blobber.glb) on the gremlin-sized version of the
player's skeleton, with two extra bones for the bat:
  pseudopod      on bat_socket, +Y along the club. Its Y scale is the club's
                 length: 1.0 out (bat_idle, swing), tucked away to a nub in
                 every other animation. Scale it on top of the animation to
                 grow the club separately from the body.
  pseudopod_tip  at the end of the club (rides along with the stretch).
and belly_socket on the spine, the middle of the goo, for things he eats.
  mask           on the head, holding the smiley mask high on the front of the
                 goo, above the arms. The goo itself is all on the body bones,
                 so turning the head slides the mask round the body (it looks
                 at the pitcher while he bats) without twisting the goo. Set
                 its scale to 1 / (his body scale) so it keeps its size as he grows.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector, noise

import player as P
from common import Builder, _linear

V = Vector
JOINTS = dict(
    HIPS=(0, 0, 0.30), SPINE=(0, 0, 0.42), CHEST=(0, 0, 0.55), NECK=(0, 0, 0.74),
    SHOULDER=(0.27, 0, 0.58), ELBOW=(0.43, 0.015, 0.42), WRIST=(0.57, 0, 0.27),
    THIGH=(0.14, 0, 0.28), KNEE=(0.17, -0.012, 0.18), ANKLE=(0.19, 0, 0.08), TOE=(0.20, -0.15, 0.03))
HEAD_TOP = V((0, 0, 1.0))
BELLY = V((0, 0, 0.40))
MASK = V((0, -0.255, 0.79))  # centre of the smiley mask, high on the front of the goo, above the arms
MASK_R = 0.13
POD = 0.72  # club length out from the palm at scale 1 (the standard bat reaches 0.67)
TUCKED = (0.55, 0.06, 0.55)  # pseudopod scale when he isn't batting
GOO = "4fc226"
ALPHA = 0.38


def _v(name):
    return V(JOINTS[name])


def palm_r():
    wr, el = P.mirror(_v("WRIST"), -1), P.mirror(_v("ELBOW"), -1)
    return wr + (wr - el).normalized() * 0.065


def extra_bones(table):
    """The club and belly bones, added to the bone table."""
    pc = palm_r()
    table["pseudopod"] = ("bat_socket", pc, pc + V((0, -POD, 0)))
    table["pseudopod_tip"] = ("pseudopod", pc + V((0, -POD, 0)), pc + V((0, -POD - 0.08, 0)))
    table["belly_socket"] = ("spine", BELLY, BELLY + V((0, 0, 0.08)))
    table["mask"] = ("head", MASK, MASK + V((0, -0.08, 0)))
    table["head"] = ("chest", _v("NECK"), HEAD_TOP)
    return table


def pod_scale(clip):
    return (1.0, 1.0, 1.0) if clip in ("bat_idle", "swing", "bunt") else TUCKED


def retarget(p):
    """Like the gremlin: hands low and out in front of the round body."""
    p = {k: v.copy() for k, v in p.items()}
    for side in ("L", "R"):
        h, f = p[f"hand{side}"], p[f"foot{side}"]
        if h.y < 0.1:
            h.y -= 0.20 * max(1 - (h.x / 0.55) ** 2, 0)
        h.x *= 1.12
        h.z -= 0.34
        f.x *= 1.25
    return p


# ---------------------------------------------------------------- materials
def _texture(name, w, h, px):
    img = bpy.data.images.new(name, w, h, alpha=True)
    flat = []
    for y in range(h):
        for x in range(w):
            c = px(x, y)
            flat.extend((c[0] / 255, c[1] / 255, c[2] / 255, 1.0))
    img.pixels = flat
    img.pack()
    return img


def goo_material():
    """Clear, wet and faintly glowing: one flat colour, alpha blended in glTF."""
    m = bpy.data.materials.new("BlobberGoo")
    m.use_nodes = True
    tree = m.node_tree
    bsdf = tree.nodes["Principled BSDF"]
    rgb = [_linear(int(GOO[i:i + 2], 16) / 255) for i in (0, 2, 4)]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
    bsdf.inputs["Emission Strength"].default_value = 0.22
    bsdf.inputs["Roughness"].default_value = 0.06
    bsdf.inputs["Specular IOR Level"].default_value = 0.7
    bsdf.inputs["Alpha"].default_value = ALPHA
    m.surface_render_method = "BLENDED"
    m.use_backface_culling = True
    m.diffuse_color = (*rgb, ALPHA)
    return m


def solid(name, hex_color, rough=0.6):
    """Opaque things he has eaten, tinted green by the goo around them."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    rgb = [_linear(int(hex_color[i:i + 2], 16) / 255) for i in (0, 2, 4)]
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Specular IOR Level"].default_value = 0.3
    m.diffuse_color = (*rgb, 1)
    return m


# ---------------------------------------------------------------- shapes
def shell(goo):
    """Everything made of goo, as overlapping blobs to be melted into two skins:
    the heap, and the arms with the club. The arms are rooted deep inside the
    heap rather than melted into it, so raising them never stretches a web."""
    b, arms = Builder(), Builder()
    for x in (b, arms):
        x.detail, x.boxy = True, 1.0
    hw, sw, cw = {"hips": 1}, {"spine": 1}, {"chest": 1}

    # The heap: slumped, wider at the bottom, its peak sagging a little to one side.
    b.loft([{"c": c, "r": r, "w": w} for c, r, w in (
        ((0, 0.00, 0.010), (0.50, 0.46), {"root": .9, "hips": .1}),
        ((0, 0.00, 0.050), (0.48, 0.44), {"root": .7, "hips": .3}),
        ((0, 0.00, 0.160), (0.44, 0.40), {"root": .35, "hips": .65}),
        ((0, 0.00, 0.320), (0.41, 0.37), {"hips": .5, "spine": .5}),
        ((0, -0.01, 0.460), (0.385, 0.35), sw),
        ((0, -0.01, 0.600), (0.345, 0.32), {"spine": .3, "chest": .7}),
        ((0.01, 0.00, 0.730), (0.285, 0.27), cw),
        ((0.03, 0.01, 0.850), (0.205, 0.20), cw),
        ((0.05, 0.02, 0.930), (0.120, 0.12), cw),
        ((0.06, 0.02, 0.965), (0.030, 0.03), cw),
    )], goo, segments=28)
    # A puddle he leaves wherever he stands.
    b.ball((0.02, 0.0, 0.008), (0.56, 0.52, 0.016), goo, 32, 6, {"root": 1})

    j = {k: _v(k) for k in JOINTS}
    for s, side in ((1, "L"), (-1, "R")):
        sh, el, wr = (P.mirror(j[k], s) for k in ("SHOULDER", "ELBOW", "WRIST"))
        ua, fa, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
        d = (wr - el).normalized()
        arms.loft([  # a drooping arm of goo, thick where it leaves the heap
            {"c": sh - (el - sh) * 0.9, "r": 0.10, "w": cw},
            {"c": sh - (el - sh) * 0.4, "r": 0.115, "w": {"chest": .7, ua: .3}},
            {"c": sh, "r": 0.105, "w": {"chest": .3, ua: .7}},
            {"c": sh.lerp(el, 0.5), "r": 0.085, "w": {ua: 1}},
            {"c": el, "r": 0.074, "w": {ua: .5, fa: .5}},
            {"c": el.lerp(wr, 0.5), "r": 0.066, "w": {fa: 1}},
            {"c": wr, "r": 0.066, "w": {fa: .5, ha: .5}},
        ], goo, segments=16)
        pc = wr + d * 0.065
        arms.ball(pc, (0.082, 0.088, 0.078), goo, 18, 12, {ha: 1})  # a mitten of goo
        # Drips hanging off the elbow and the hand.
        for at, r, length, wt in ((el + V((0, 0, -0.05)), 0.030, 0.10, {ua: .5, fa: .5}),
                                  (pc + V((s * 0.02, 0.02, -0.06)), 0.024, 0.08, {ha: 1})):
            arms.loft([{"c": at, "r": r, "w": wt}, {"c": at + V((0, 0, -length * 0.6)), "r": r * 0.55, "w": wt},
                    {"c": at + V((0, 0, -length)), "r": r * 0.85, "w": wt},
                    {"c": at + V((0, 0, -length - r)), "r": 0.004, "w": wt}], goo, segments=10)

        hp, kn, an = (P.mirror(j[k], s) for k in ("THIGH", "KNEE", "ANKLE"))
        th, sn, ft = f"thigh.{side}", f"shin.{side}", f"foot.{side}"
        b.loft([{"c": hp, "r": 0.15, "w": {"hips": .5, th: .5}}, {"c": kn, "r": 0.12, "w": {th: .5, sn: .5}},
                {"c": an, "r": 0.10, "w": {sn: .5, ft: .5}}], goo, segments=14)
        b.ball((s * 0.20, -0.07, 0.05), (0.13, 0.17, 0.06), goo, 18, 8, {ft: 1})  # a slopping foot

    # Drips off the front of the heap, and a sag that will drip next.
    for x, z, length, wt in ((-0.16, 0.62, 0.12, {"chest": 1}), (0.20, 0.50, 0.09, sw), (0.02, 0.40, 0.07, sw)):
        y = -0.33 * math.sqrt(max(1 - (x / 0.40) ** 2, 0)) + 0.02
        at = V((x, y, z))
        b.loft([{"c": at, "r": 0.040, "w": wt}, {"c": at + V((0, -0.010, -length * 0.6)), "r": 0.020, "w": wt},
                {"c": at + V((0, -0.012, -length)), "r": 0.028, "w": wt},
                {"c": at + V((0, -0.012, -length - 0.03)), "r": 0.004, "w": wt}], goo, segments=10)

    # The pseudopod club out of the right hand: thin at the wrist, a fat knob at the end.
    pc = palm_r()
    hand, pod, tip = {"hand.R": 1}, {"pseudopod": 1}, {"pseudopod": .5, "pseudopod_tip": .5}
    rings = ((0.00, 0.060, hand), (0.05, 0.046, {"hand.R": .3, "pseudopod": .7}), (0.12, 0.036, pod),
             (0.24, 0.038, pod), (0.36, 0.045, pod), (0.47, 0.056, pod), (0.57, 0.068, pod),
             (0.65, 0.072, pod), (0.70, 0.060, pod), (POD, 0.036, tip), (POD + 0.012, 0.006, tip))
    arms.loft([{"c": pc + V((0.004 * math.sin(t * 9), -t, 0.004 * math.cos(t * 7))), "r": r, "w": w}
               for t, r, w in rings], goo, segments=16)
    return b, arms


def lumpy(ob, amount=0.018):
    """A slow, gentle wobble over the melted surface so it sags like goo."""
    me = ob.data
    me.update()
    for v in me.vertices:
        n = noise.noise(v.co * 2.2 + V((0.3, 5.1, 2.2)))
        if v.co.z > 0.03:
            v.co += v.normal * n * amount


def relax(ob):
    """Even out the long thin triangles decimation leaves, so the goo stays smooth."""
    bpy.context.view_layer.objects.active = ob
    mod = ob.modifiers.new("relax", "SMOOTH")
    mod.factor, mod.iterations = 0.5, 6
    bpy.ops.object.modifier_apply(modifier=mod.name)


def box_uvs(ob, tiles=2.5):
    me = ob.data
    layer = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        axis = max(range(3), key=lambda k: abs(poly.normal[k]))
        for loop, vi in zip(poly.loop_indices, poly.vertices):
            co = me.vertices[vi].co
            a, c = [x for k, x in enumerate(co) if k != axis]
            layer.data[loop].uv = (a * tiles, c * tiles)


def innards():
    """What he has eaten, floating inside. Opaque, so it shows through the goo."""
    hide = solid("BlobberBall", "e6dcc2", 0.7)
    seam = solid("BlobberSeam", "a82e27", 0.7)
    bone = solid("BlobberBone", "d9cfae", 0.8)
    cap = solid("BlobberCap", "c22a22", 0.9)
    b = Builder()
    b.detail, b.boxy = True, 1.0

    # Two swallowed baseballs: the pitches he ate.
    for c, wt in (((0.14, 0.06, 0.40), {"spine": 1}), ((-0.15, -0.04, 0.24), {"hips": 1})):
        c = V(c)
        b.ball(c, (0.075, 0.075, 0.075), hide, 16, 10, wt)
        pts = []
        for i in range(17):
            t = math.tau * i / 16
            q = V((math.cos(t) + 0.45 * math.cos(3 * t), math.sin(t) - 0.45 * math.sin(3 * t), 1.34 * math.sin(2 * t)))
            pts.append(c + q.normalized() * 0.0765)
        b.loft([{"c": q, "r": 0.005, "w": wt} for q in pts], seam, segments=4, cap_start=False, cap_end=False)

    # A long bone, tumbling slowly.
    rot = Matrix.Rotation(math.radians(38), 3, "Y") @ Matrix.Rotation(math.radians(20), 3, "X")
    mid = V((0.02, 0.10, 0.52))
    ends = [mid + rot @ V((0, 0, k * 0.17)) for k in (-1, 1)]
    b.loft([{"c": ends[0], "r": 0.020, "w": {"spine": .5, "chest": .5}},
            {"c": ends[1], "r": 0.018, "w": {"spine": .5, "chest": .5}}], bone, segments=8)
    for e in ends:
        for k in (-1, 1):
            b.ball(e + rot @ V((k * 0.022, 0, 0)), (0.026, 0.024, 0.026), bone, 10, 7, {"spine": .5, "chest": .5})

    # Somebody's ballcap, upside down near the top.
    cw = {"chest": 1}
    tilt = Matrix.Rotation(math.radians(160), 3, "X") @ Matrix.Rotation(math.radians(25), 3, "Y")
    cc = V((-0.11, 0.12, 0.70))
    first = len(b.verts)
    b.ball((0, 0, 0), (0.085, 0.090, 0.060), cap, 16, 10, cw)
    b.verts[first:] = [V((p.x, p.y, max(p.z, 0))) for p in b.verts[first:]]
    b.ball((0, -0.085, 0.0), (0.070, 0.055, 0.005), cap, 14, 4, cw)
    for i in range(first, len(b.verts)):
        b.verts[i] = cc + tilt @ b.verts[i]
    return b


def mask_image():
    """A plain white mask with a smiley face: two tall black eyes and a wide grin."""
    n = 256
    px = []
    for y in range(n):
        for x in range(n):
            u, v = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1  # -1..1, v up
            r = math.hypot(u, v)
            c = 0.94 - 0.10 * max(r - 0.80, 0) / 0.2  # a touch of shade at the rim
            for ex in (-0.33, 0.33):
                if ((u - ex) / 0.10) ** 2 + ((v - 0.25) / 0.20) ** 2 <= 1:
                    c = 0.04
            # The grin: a thick arc under the eyes, rounded at the ends.
            a = math.atan2(v + 0.02, u)
            d = abs(math.hypot(u, v + 0.02) - 0.55)
            if -math.pi * 0.86 < a < -math.pi * 0.14 and d < 0.055:
                c = 0.04
            for end in (-math.pi * 0.86, -math.pi * 0.14):
                ex, ey = 0.55 * math.cos(end), 0.55 * math.sin(end) - 0.02
                if math.hypot(u - ex, v - ey) < 0.055:
                    c = 0.04
            px.extend((c, c, c * 0.985, 1.0))
    img = bpy.data.images.new("blobber_mask", n, n, alpha=True)
    img.pixels = px
    img.pack()
    return img


def mask():
    """A shallow white dish, facing forward and tipped up a little. All on the
    mask bone, so the game can keep it one size while the goo grows."""
    m = bpy.data.materials.new("BlobberMask")
    m.use_nodes = True
    tree = m.node_tree
    bsdf = tree.nodes["Principled BSDF"]
    tex = tree.nodes.new("ShaderNodeTexImage")
    tex.image = mask_image()
    tex.extension = "EXTEND"
    tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.35
    bsdf.inputs["Specular IOR Level"].default_value = 0.4
    b = Builder()
    b.detail, b.boxy = True, 1.0
    w = {"mask": 1}
    rings, segs, depth, thick = 10, 48, 0.035, 0.012
    tilt = Matrix.Rotation(math.radians(-32), 3, "X")  # the goo leans back here

    def at(u, v, back=0.0):
        """u, v across the face (-1..1); the dish bulges toward -Y in the middle."""
        bulge = depth * (1 - (u * u + v * v))
        return MASK + tilt @ V((u * MASK_R, -bulge + back, v * MASK_R))

    first = len(b.faces)
    front = [b.vert(at(0, 0), w)]
    loops = []
    for i in range(1, rings + 1):
        rr = i / rings
        loops.append([b.vert(at(rr * math.cos(t), rr * math.sin(t)), w)
                      for t in (math.tau * k / segs for k in range(segs))])
    back = [b.vert(at(math.cos(t), math.sin(t), thick), w) for t in (math.tau * k / segs for k in range(segs))]
    for k in range(segs):
        j = (k + 1) % segs
        b.face((front[0], loops[0][j], loops[0][k]), m)
        for i in range(rings - 1):
            b.face((loops[i][k], loops[i][j], loops[i + 1][j], loops[i + 1][k]), m)
        b.face((loops[-1][k], loops[-1][j], back[j], back[k]), m)
    b.face(back, m)
    # Planar UVs straight on, so the face is painted on undistorted.
    for f in range(first, len(b.faces)):
        uv = []
        for vi in b.faces[f]:
            p = tilt.inverted() @ (b.verts[vi] - MASK)
            uv.append((0.5 + p.x / MASK_R / 2, 0.5 + p.z / MASK_R / 2))
        b.uvs[f] = uv
    return b


def mesh():
    import characters as C
    goo = goo_material()
    parts = []
    for name, b, ratio in zip(("Blobber", "BlobberArms"), shell(goo), (0.16, 0.30)):
        ob = C.fuse(b.make(name, smooth=True, sharp_angle=180), 0.0055, ratio)
        lumpy(ob)
        relax(ob)
        box_uvs(ob)
        for poly in ob.data.polygons:
            poly.use_smooth = True
            poly.material_index = 0
        if not ob.data.materials:
            ob.data.materials.append(goo)
        parts.append(ob)
    parts.append(innards().make("BlobberInnards", smooth=True, sharp_angle=60))
    parts.append(mask().make("BlobberMask", smooth=True, sharp_angle=60))
    return C.join(parts, "Blobber")
