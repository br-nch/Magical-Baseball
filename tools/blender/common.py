"""Shared helpers for the procedural art scripts (run inside Blender).

Models are authored Z-up facing -Y; the glTF exporter turns that into
Godot's Y-up facing +Z.
"""
import math
import os

import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MODELS = os.path.join(ROOT, "assets", "models")
PREVIEWS = os.path.join(ROOT, "art", "previews")


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, hex_color, rough=0.75, metal=0.0):
    existing = bpy.data.materials.get(name)
    if existing:
        return existing
    rgb = [_linear(int(hex_color[i:i + 2], 16) / 255) for i in (0, 2, 4)]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = 1.0
    bsdf.inputs["Specular IOR Level"].default_value = 0.0
    m.diffuse_color = (*rgb, 1)
    return m


def low(segments):
    """Side count: square limbs, chamfered boxes for the big forms."""
    return 4 if segments <= 12 else 6 if segments <= 14 else 8


class Builder:
    """Collects faces from several shapes into one mesh, with skin weights."""

    def __init__(self):
        self.verts, self.faces, self.face_mats, self.weights, self.mats = [], [], [], [], []
        self.uvs = {}
        self.boxy = 0.55  # below 1 squares off cross-sections

    def _mi(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def vert(self, co, weights=None):
        self.verts.append(Vector(co))
        self.weights.append(weights or {})
        return len(self.verts) - 1

    def face(self, idx, m):
        self.faces.append(list(idx))
        self.face_mats.append(self._mi(m))

    def loft(self, rings, m, segments=14, cap_start=True, cap_end=True, power=1.0):
        """rings: dicts with c (centre), r (radius or (side, front)), optional w
        (bone weights) and m (material for the band ending at this ring).
        power < 1 makes the cross-section boxier."""
        segments, power = low(segments), power * self.boxy
        centres = [Vector(r["c"]) for r in rings]
        loops = []
        side_prev = None
        for i, ring in enumerate(rings):
            a = centres[max(i - 1, 0)]
            b = centres[min(i + 1, len(rings) - 1)]
            tangent = (b - a).normalized()
            ref = side_prev or Vector((1, 0, 0))
            side = ref - tangent * ref.dot(tangent)
            if side.length < 1e-4:
                side = Vector((0, 1, 0)) - tangent * tangent.y
            side.normalize()
            side_prev = side
            front = tangent.cross(side).normalized()
            rad = ring["r"]
            rx, ry = rad if isinstance(rad, (tuple, list)) else (rad, rad)
            loop = []
            for s in range(segments):
                ang = 2 * math.pi * (s + 0.5) / segments  # flat front and back
                cs, sn = math.cos(ang), math.sin(ang)
                px = math.copysign(abs(cs) ** power, cs) * rx
                py = math.copysign(abs(sn) ** power, sn) * ry
                loop.append(self.vert(centres[i] + side * px + front * py, ring.get("w")))
            loops.append(loop)
        for i in range(len(loops) - 1):
            band = rings[i + 1].get("m", m)
            for s in range(segments):
                t = (s + 1) % segments
                self.face((loops[i][s], loops[i][t], loops[i + 1][t], loops[i + 1][s]), band)
        if cap_start:
            self.face(list(reversed(loops[0])), rings[0].get("m", m))
        if cap_end:
            self.face(loops[-1], rings[-1].get("m", m))

    def ball(self, centre, radii, m, segments=14, stacks=9, w=None, rot=None, power=1.0):
        segments, stacks, power = low(segments), 4, power * self.boxy
        c = Vector(centre)
        rot = rot or Matrix.Identity(3)
        loops = []

        def shaped(v):
            return math.copysign(abs(v) ** power, v)

        for j in range(1, stacks):
            phi = math.pi * j / stacks - math.pi / 2
            loop = []
            for s in range(segments):
                th = 2 * math.pi * (s + 0.5) / segments
                p = Vector((shaped(math.cos(phi) * math.cos(th)) * radii[0],
                            shaped(math.cos(phi) * math.sin(th)) * radii[1],
                            shaped(math.sin(phi)) * radii[2]))
                loop.append(self.vert(c + rot @ p, w))
            loops.append(loop)
        bottom = self.vert(c + rot @ Vector((0, 0, -radii[2])), w)
        top = self.vert(c + rot @ Vector((0, 0, radii[2])), w)
        for s in range(segments):
            t = (s + 1) % segments
            self.face((bottom, loops[0][t], loops[0][s]), m)
            self.face((top, loops[-1][s], loops[-1][t]), m)
            for j in range(len(loops) - 1):
                self.face((loops[j][s], loops[j][t], loops[j + 1][t], loops[j + 1][s]), m)

    def poly(self, points, m, w=None):
        self.face([self.vert(p, w) for p in points], m)

    def box(self, centre, size, m, w=None, rot=None):
        c = Vector(centre)
        rot = rot or Matrix.Identity(3)
        h = Vector(size) / 2
        ids = [self.vert(c + rot @ Vector((sx * h.x, sy * h.y, sz * h.z)), w)
               for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
            self.face([ids[i] for i in f], m)

    def make(self, name, smooth=False, sharp_angle=68):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.verts, [], self.faces)
        for m in self.mats:
            me.materials.append(m)
        for poly, mi in zip(me.polygons, self.face_mats):
            poly.material_index = mi
            poly.use_smooth = smooth
        me.update()
        if self.uvs:
            layer = me.uv_layers.new(name="UVMap")
            for i, poly in enumerate(me.polygons):
                for loop, uv in zip(poly.loop_indices, self.uvs.get(i, [])):
                    layer.data[loop].uv = uv
        if smooth:
            me.set_sharp_from_angle(angle=math.radians(sharp_angle))
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        groups = {}
        for i, w in enumerate(self.weights):
            for bone, val in w.items():
                if bone not in groups:
                    groups[bone] = ob.vertex_groups.new(name=bone)
                groups[bone].add([i], val, "REPLACE")
        return ob


def export_glb(path, objects, animations=False):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    kwargs = dict(filepath=path, export_format="GLB", use_selection=True,
                  export_animations=animations, export_apply=False)
    if animations:
        kwargs.update(export_animation_mode="NLA_TRACKS", export_force_sampling=True,
                      export_anim_slide_to_zero=True)
    bpy.ops.export_scene.gltf(**kwargs)


def look_at(ob, target):
    ob.rotation_euler = (Vector(target) - ob.location).to_track_quat("-Z", "Y").to_euler()


def studio(res=(900, 900), sky="9fd0f0"):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = res
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("sky")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    rgb = [_linear(int(sky[i:i + 2], 16) / 255) for i in (0, 2, 4)]
    bg.inputs["Color"].default_value = (*rgb, 1)
    bg.inputs["Strength"].default_value = 0.75
    for name, energy, rot in (("sun", 2.6, (62, 0, 22)), ("fill", 0.7, (65, 0, -60))):
        light = bpy.data.lights.new(name, "SUN")
        light.energy = energy
        light.angle = math.radians(8)
        ob = bpy.data.objects.new(name, light)
        ob.rotation_euler = [math.radians(a) for a in rot]
        scene.collection.objects.link(ob)
    cam = bpy.data.cameras.new("cam")
    cam_ob = bpy.data.objects.new("cam", cam)
    scene.collection.objects.link(cam_ob)
    scene.camera = cam_ob
    return cam_ob


def shoot(cam, pos, target, path, lens=60):
    cam.location = Vector(pos)
    cam.data.lens = lens
    cam.data.clip_end = 1000
    look_at(cam, target)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
