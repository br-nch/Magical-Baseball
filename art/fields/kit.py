"""Small helpers for faceted, low-res-textured field geometry."""
import math
import random

import bmesh
import bpy
import numpy as np
from mathutils import Vector

TEXELS = 64


def _image(name, rgba):
    img = bpy.data.images.new(name, rgba.shape[1], rgba.shape[0], alpha=True)
    img.pixels.foreach_set(rgba.astype(np.float32).ravel())
    img.pack()
    return img


def smooth_noise(rng, cells, size=TEXELS):
    """Tileable value noise in -1..1, the soft blotches of a hand-painted texture."""
    cy, cx = cells if isinstance(cells, tuple) else (cells, cells)
    g = rng.uniform(-1, 1, (cy, cx))

    def axis(n):
        t = np.arange(size) * n / size
        i = t.astype(int)
        f = t - i
        return i % n, (i + 1) % n, f * f * (3 - 2 * f)

    y0, y1, fy = axis(cy)
    x0, x1, fx = axis(cx)
    top = g[y0][:, x0] * (1 - fx) + g[y0][:, x1] * fx
    bot = g[y1][:, x0] * (1 - fx) + g[y1][:, x1] * fx
    return top * (1 - fy[:, None]) + bot * fy[:, None]


def texture(name, hexcol, pattern="noise", tile=2.0, amount=0.08):
    """A material with a small painted texture repeating every `tile` metres."""
    base = np.array([int(hexcol[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    rng = np.random.default_rng(sum(map(ord, name)))
    broad, mid = smooth_noise(rng, 4), smooth_noise(rng, 12)
    shade = 1 + amount * (1.3 * broad + 0.9 * mid) + rng.uniform(-amount, amount, (TEXELS, TEXELS)) * 0.4
    alpha = np.ones((TEXELS, TEXELS))
    y, x = np.mgrid[0:TEXELS, 0:TEXELS]
    if pattern == "planks":  # upright boards: lit left edge, dark seam, painted grain
        board = x // 8
        shade *= rng.uniform(0.82, 1.12, 8)[board]
        shade *= 1 + 0.13 * smooth_noise(rng, (4, 32))
        shade[x % 8 == 0] *= 0.55
        shade[x % 8 == 1] *= 1.14
        shade[x % 8 == 7] *= 0.82
    elif pattern == "siding":  # horizontal clapboard, each board shading the next
        shade *= 0.86 + 0.2 * ((y % 8) / 7)[...]
    elif pattern.startswith("corrugated"):
        shade *= 1 + 0.2 * np.sin(x * np.pi / 2.6667)
    elif pattern == "brick":
        off = (y // 8 % 2) * 8
        shade *= rng.uniform(0.82, 1.14, (8, 4))[y // 8, ((x + off) % 64) // 16]
        shade[y % 8 == 7] *= 1.1
        shade[(y % 8 == 0) | ((x + off) % 16 == 0)] = 1.3
    elif pattern == "shingle":
        off = (y // 8 % 2) * 4
        shade *= 0.78 + 0.34 * ((y % 8) / 7)
        shade[(x + off) % 8 == 0] *= 0.8
    elif pattern == "chain":
        alpha = (((x + y) % 16 < 2) | ((x - y) % 16 < 2)).astype(float)
    rgb = base * shade[..., None]
    rgb[..., 0] *= 1 + 0.05 * broad  # warm and cool patches, as a painter would
    rgb[..., 2] *= 1 - 0.07 * broad
    if pattern == "corrugated":  # irregular rust, heavier toward the ground
        r = 0.8 * smooth_noise(rng, 6) + 0.5 * smooth_noise(rng, 20) + (0.75 - 2.4 * y / TEXELS)
        a = np.clip((r - 0.25) * 1.6, 0, 0.7)[..., None]
        rgb = rgb * (1 - a) + np.array([0.50, 0.28, 0.15]) * (1 + 0.2 * mid[..., None]) * a
    img = _image(name, np.dstack([np.clip(rgb, 0, 1), alpha]))

    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 1.0
    bsdf.inputs["Specular IOR Level"].default_value = 0.0
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image, node.interpolation = img, "Closest" if pattern == "chain" else "Linear"
    paint = nt.nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Color"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    nt.links.new(node.outputs["Color"], mix.inputs[6])
    nt.links.new(paint.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    if pattern == "chain":
        clip = nt.nodes.new("ShaderNodeMath")
        clip.operation = "ROUND"
        nt.links.new(node.outputs["Alpha"], clip.inputs[0])
        nt.links.new(clip.outputs[0], bsdf.inputs["Alpha"])
    m["tile"] = tile
    return m


def shade(ob, fn):
    """Bake shading into vertex colours; fn(vertex_co) gives 0..1 brightness."""
    col = ob.data.color_attributes["Color"]
    for loop, c in zip(ob.data.loops, col.data):
        v = fn(ob.data.vertices[loop.vertex_index].co)
        c.color = (v, v, v * 1.0 + (1 - v) * 0.12, 1)  # shadows lean cool


def mesh(name, verts, faces, m):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.materials.append(m)
    uv = me.uv_layers.new(name="UVMap")
    tile = m["tile"]
    for poly in me.polygons:  # box projection, one texel size everywhere
        n = poly.normal
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if abs(n.z) >= max(abs(n.x), abs(n.y)):
                u, v = co.x, co.y
            elif abs(n.x) > abs(n.y):
                u, v = co.y, co.z
            else:
                u, v = co.x, co.z
            uv.data[li].uv = (u / tile, v / tile)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    zs = [v[2] for v in verts]
    lo, span = min(zs), max(zs) - min(zs)
    if span > 0.6:
        shade(ob, lambda co: 0.55 + 0.45 * min(1.0, (co.z - lo) / min(span, 2.5)))
    else:
        shade(ob, lambda co: 1.0)
    return ob


def flat(name, pts, z, m):
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1]))
    if area < 0:
        pts = pts[::-1]
    return mesh(name, [(x, y, z) for x, y in pts], [list(range(len(pts)))], m)


def ngon(cx, cy, r, n):
    return [(cx + r * math.cos(math.tau * i / n), cy + r * math.sin(math.tau * i / n)) for i in range(n)]


def box(name, center, size, m, yaw=0.0):
    hx, hy, hz = (s / 2 for s in size)
    v = [(sx * hx, sy * hy, sz * hz) for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)]
    f = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    ob = mesh(name, v, f, m)
    ob.location = center
    ob.rotation_euler.z = yaw
    return ob


def beam(name, a, b, r1, r2, m, n=4):
    """A tapered n-sided prism from a to b."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    side = d.orthogonal().normalized()
    other = d.cross(side)
    ring = [side * math.cos(math.tau * i / n) + other * math.sin(math.tau * i / n) for i in range(n)]
    v = [a + p * r1 for p in ring] + [b + p * r2 for p in ring]
    f = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    f += [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
    return mesh(name, v, f, m)


def rock(name, center, size, m, seed=0):
    """A lumpy icosahedron, used for foliage, shrubs and dirt mounds."""
    t = (1 + 5 ** 0.5) / 2
    pts = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t),
           (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4),
             (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8),
             (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    rng = random.Random(seed)
    v = []
    for p in pts:
        q = Vector(p).normalized() * rng.uniform(0.8, 1.2)
        v.append(Vector((q.x * size[0], q.y * size[1], q.z * size[2])) + Vector(center))
    return mesh(name, v, faces, m)


def drape(height, x_range, y_range, cell=2.0, rigid=None):
    """Lay everything over the terrain: cut big ground faces into a grid, then lift each vertex."""
    scene = bpy.context.scene
    bpy.context.view_layer.update()
    for ob in [o for o in scene.collection.objects if o.type == "MESH"]:
        to_world = ob.matrix_world.copy()
        world = [to_world @ v.co for v in ob.data.vertices]
        if (max(v.x for v in world) < x_range[0] or min(v.x for v in world) > x_range[1]
                or max(v.y for v in world) < y_range[0] or min(v.y for v in world) > y_range[1]):
            continue
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bm.transform(to_world)
        for axis, (lo, hi) in enumerate((x_range, y_range)):
            normal = Vector((1, 0, 0) if axis == 0 else (0, 1, 0))
            at = lo
            while at <= hi:
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
                                       plane_co=normal * at, plane_no=normal)
                at += cell
        fixed = next((at for prefix, at in (rigid or {}).items() if ob.name.startswith(prefix)), None)
        for v in bm.verts:  # rigid groups ride up together instead of bending
            v.co.z += height(*fixed) if fixed else height(v.co.x, v.co.y)
        bm.normal_update()
        bm.transform(to_world.inverted())
        bm.to_mesh(ob.data)
        bm.free()


def merge_by_material(keep):
    """Join the scenery into one mesh per material so Godot draws it cheaply."""
    groups = {}
    for ob in list(bpy.context.scene.collection.objects):
        if ob.type == "MESH" and not ob.name.startswith(keep):
            groups.setdefault(ob.data.materials[0].name, []).append(ob)
    for name, obs in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for ob in obs:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        if len(obs) > 1:
            bpy.ops.object.join()
        obs[0].name = "scenery_" + name
