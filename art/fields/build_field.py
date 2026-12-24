"""Builds the sandlot, exports it as .glb and renders previews.

Run:  blender -b --factory-startup -P art/fields/build_field.py
Units are metres. Home plate is at the origin, +X is the first-base side and
center field is Blender +Y, which the glTF export turns into Godot -Z.

This file holds the playing field. kit.py has the mesh and texture helpers and
sandlot.py has the walls, the gimmicks and everything beyond them.
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True

bpy.ops.wm.read_factory_settings(use_empty=True)

import kit
import sandlot
from kit import box, flat, mesh, ngon

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
PREVIEWS = os.path.join(HERE, "previews")
GLB = os.path.join(ROOT, "assets", "models", "fields", "sandlot.glb")

scene = bpy.context.scene
S = 1 / math.sqrt(2)
D = sandlot.SIZE["base"] * S
MOUND = sandlot.SIZE["mound"]
K = sandlot.K
M = sandlot.materials()

# ground, mown in uneven stripes
flat("ground", [(-240, -170), (240, -170), (240, 240), (-240, 240)], -0.02, M["rough"])
# mown inside the field of play only: fence (plus a little) and the loose foul boundary
lawn = ([tuple(p) for p in reversed(sandlot.FOUL_LEFT)] + [sandlot.fence(t / 30 - 1, -2.0) for t in range(61)]
        + [tuple(p) for p in sandlot.FOUL_RIGHT] + [(0, -sandlot.BACK - 1.0)])


def clip(poly, lo, hi):
    """Cut a polygon to the strip lo <= x <= hi."""
    for keep, edge in ((lambda p: p[0] >= lo, lo), (lambda p: p[0] <= hi, hi)):
        out = []
        for a, b in zip(poly, poly[1:] + poly[:1]):
            if keep(a):
                out.append(a)
            if keep(a) != keep(b):
                t = (edge - a[0]) / (b[0] - a[0])
                out.append((edge, a[1] + t * (b[1] - a[1])))
        poly = out
    return poly


reach = int(max(abs(x) for x, _ in lawn) / 4.5) + 1
for i in range(-reach, reach):
    strip = clip(lawn, i * 4.5, (i + 1) * 4.5)
    if len(strip) >= 3:
        flat("grass", strip, -0.01 - 0.002 * (i % 2), M["grass" if i % 2 else "grass_b"])

arc = sorted({i / 30 * 2 - 1 for i in range(31)} | {deg / 45 for deg, _ in sandlot.CORNERS})
flat("warning_track", [sandlot.fence(t) for t in arc] + [sandlot.fence(t, 3.0) for t in reversed(arc)], 0.03, M["track"])

# infield skin, hand-raked and a bit lopsided
skin = [(0, -2.3), (15.6, 13.2), (14.6, 21.5), (9.5, 28.6), (3.5, 32.8), (-4.0, 33.4), (-10.5, 29.0),
        (-15.0, 22.0), (-15.8, 13.4)]
flat("infield_dirt", [(x * K, y * K) for x, y in skin], 0.005, M["dirt"])
flat("infield_grass", [(0, 2.9), (D - 1.8, D), (0, 2 * D - 1.8), (-D + 1.8, D)], 0.01, M["grass"])
flat("home_circle", ngon(0, 0, 3.8, 10), 0.015, M["dirt"])
for sx in (-1, 1):
    flat("on_deck", ngon(sx * 7.5, -3.0, 1.1, 8), 0.016, M["dirt"])
    u, v = 19.0 * K, 3.2  # coach's box beside first and third
    for du, dv, lu, lv in ((0, -0.8, 3.0, 0.08), (0, 0.8, 3.0, 0.08), (-1.5, 0, 0.08, 1.6), (1.5, 0, 0.08, 1.6)):
        box("coach_box", (sx * (u + du + v + dv) * S, (u + du - v - dv) * S, 0.026), (lu, lv, 0.01), M["chalk"],
            math.atan2(1, sx))

# mound: two faceted tiers
rings = [(2.8, 0.02), (1.8, 0.19), (0.8, 0.26)]
n = 10
verts = [(x, y, z) for r, z in rings for x, y in ngon(0, MOUND, r, n)]
faces = [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i)
         for k in range(len(rings) - 1) for i in range(n)]
faces.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
mesh("mound", verts, faces, M["dirt"])
box("rubber", (0, MOUND, 0.29), (0.7, 0.18, 0.06), M["chalk"])

# chalk, bases, plate
for sx, length in ((-1, sandlot.LEFT_POLE), (1, sandlot.RIGHT_POLE)):
    end = length * S
    box("foul_line", (sx * end / 2, end / 2, 0.025), (length, 0.11, 0.01), M["chalk"], math.atan2(1, sx))
    for bx in (0.45, 1.65):
        box("batbox", (sx * bx, 0.1, 0.026), (0.07, 1.9, 0.01), M["chalk"])
    for by in (-0.85, 1.05):
        box("batbox", (sx * 1.05, by, 0.026), (1.27, 0.07, 0.01), M["chalk"])
for name, p in (("base_1", (D, D)), ("base_2", (0, 2 * D)), ("base_3", (-D, D))):
    box(name, (*p, 0.07), (0.6, 0.6, 0.12), M["bag"], math.pi / 4)
mesh("home_plate", [(x, y, 0.035) for x, y in ((-0.3, 0.2), (-0.3, 0), (0, -0.3), (0.3, 0), (0.3, 0.2))],
     [(0, 1, 2, 3, 4)], M["chalk"])

sandlot.build()
for ob in scene.collection.objects:  # painted contact shadow where the track meets the wall
    if ob.name.startswith("warning_track"):
        kit.shade(ob, lambda co: 0.68 if math.hypot(co.x, co.y) > sandlot.LEFT_POLE - 6 and any(
            (Vector((*sandlot.fence(t), 0)) - Vector((co.x, co.y, 0))).length < 0.5 for t in arc) else 1.0)
hx, hy = sandlot.polar(sandlot.HILL["deg"], sandlot.HILL["r"]).to_2d()
dx, dy = sandlot.fence(27 / 45)
kit.drape(sandlot.ground_height, (hx - 28, hx + 28), (hy - 28, hy + 28), rigid={"donut": (dx, dy), "hr_sign": sandlot.fence(27 / 45)})
kit.merge_by_material(keep=("base_", "home_plate", "flagpole", "left_wall", "rubber"))

# collision and layout data for the game, written from the same numbers as the model
JSON = os.path.join(ROOT, "assets", "models", "fields", "sandlot.json")
data = json.load(open(JSON)) if os.path.exists(JSON) else {}
godot = lambda x, y: [round(x, 2), round(-y, 2)]
tall_to = next(i for i, (deg, _) in enumerate(sandlot.CORNERS) if abs(deg - sandlot.TALL_UNTIL * 45) < 0.01)
c = sandlot.DONUT["centre"]
hc = sandlot.polar(sandlot.HILL["deg"], sandlot.HILL["r"])
data.update({
    "units": "metres, Godot axes: +X first base, -Z center field",
    "fence_corners_xz": [godot(*sandlot.polar(deg, r).to_2d()) for deg, r in sandlot.CORNERS],
    "base_distance": sandlot.SIZE["base"], "mound_distance": sandlot.SIZE["mound"],
    "wall_height": sandlot.WALL_HEIGHT,
    "tall_wall": {"height": sandlot.TALL_HEIGHT, "from_corner": 0, "to_corner": tall_to,
                  "continues_past_left_pole_xz": [godot(*sandlot.FOUL_LEFT[1]), godot(*sandlot.FOUL_LEFT[0])]},
    "hill": {"height": sandlot.HILL["height"], "center_xz": godot(hc.x, hc.y), "deg_from_center": sandlot.HILL["deg"],
             "half_width": sandlot.HILL["half_width"], "toward_home": sandlot.HILL["toward_home"],
             "away": sandlot.HILL["away"],
             "formula": "h=height*(1-d*d)^2 for d<1; d=hypot(across/half_width, out/(away if out>0 else toward_home))"},
    "fielder_spots_xz": {k: godot(x, y) for k, (x, y) in sandlot.fielder_spots().items()},
})
data["donut"].update({"hole_center_xyz": [round(c.x, 2), round(c.z, 2), round(-c.y, 2)],
                      "hole_radius": round(sandlot.DONUT["hole"], 2), "tube_radius": sandlot.DONUT["tube"]})
data["foul_boundary"]["backstop"].update({"behind_home": round(sandlot.BACK, 2), "half_width": round(sandlot.NEAR, 2)})
data["foul_boundary"].update({"left_xz": [godot(x, y) for x, y in sandlot.FOUL_LEFT],
                              "right_xz": [godot(x, y) for x, y in sandlot.FOUL_RIGHT]})
with open(JSON, "w") as f:
    json.dump(data, f, indent=1)

os.makedirs(PREVIEWS, exist_ok=True)
os.makedirs(os.path.dirname(GLB), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_apply=True)

# ---- preview only (not exported): 1.8 m stand-ins for scale, sun, cameras ----
spots = [(x, y, 0.3 if name == "P" else 0) for name, (x, y) in sandlot.fielder_spots().items()]
for x, y, z in spots + [(0.9, 0, 0)]:  # and the batter
    z += sandlot.ground_height(x, y)
    box("figure", (x, y, z + 0.65), (0.55, 0.35, 1.3), M["figure"])
    box("figure_head", (x, y, z + 1.55), (0.42, 0.42, 0.45), M["figure_head"])

sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3.4
sun.data.color = (1.0, 0.88, 0.68)  # late afternoon
sun.rotation_euler = (math.radians(52), math.radians(-28), math.radians(-20))
scene.collection.objects.link(sun)
# a painted sky: warm horizon, deeper blue overhead, soft flat clouds
W, H = 512, 256
rng = np.random.default_rng(5)
up = np.clip((np.arange(H) / H - 0.5) * 2, 0, 1)[:, None, None]
sky = np.array([0.86, 0.85, 0.74]) * (1 - up ** 0.45) + np.array([0.33, 0.55, 0.83]) * up ** 0.45
sky = np.repeat(sky, W, axis=1)
n = sum(w * kit.smooth_noise(rng, c, W)[::2] for c, w in (((24, 8), 1.0), ((56, 20), 0.5), ((128, 48), 0.25)))
cloud = np.clip((n - 0.2) * 1.8, 0, 1) * np.clip((up[:, 0, 0] - 0.02) * 9, 0, 1)[:, None]
sky = sky * (1 - cloud[..., None]) + np.array([0.98, 0.95, 0.88]) * cloud[..., None]
sky_img = kit._image("sandlot_sky", np.dstack([sky, np.ones((H, W))]))
sky_img.filepath_raw, sky_img.file_format = os.path.join(os.path.dirname(GLB), "sandlot_sky.png"), "PNG"
sky_img.save()

world = bpy.data.worlds.new("sky")
scene.world = world
world.use_nodes = True
nt = world.node_tree
env = nt.nodes.new("ShaderNodeTexEnvironment")
env.image = sky_img
nt.links.new(env.outputs["Color"], nt.nodes["Background"].inputs["Color"])
nt.nodes["Background"].inputs["Strength"].default_value = 0.9

scene.render.engine = "BLENDER_EEVEE"
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x, scene.render.resolution_y = 640, 360
scene.eevee.taa_render_samples = 8
scene.render.filter_size = 1.0
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
grown = sandlot.grown
# game_* match BroadcastCamera in the gameplay branch (vertical fov 58)
for name, pos, look, lens in (("game_pitch", (0, -5.4, 3.0), (0, 12, 0.8), None),
                              ("game_fielding", (0, -12, 9.5), (0, 3, 0.5), None),
                              ("game_overview", (0, -22, 22), (0, 25, 0), None),
                              ("facing_backstop", (0, 19, 4.6), (0, -6, 1.6), 30),
                              ("foul_third", (6, 2, 5.5), (-24, 8, 0.5), 24),
                              ("hill", (0, 14, 4.0), (grown(18, 27), grown(48, 80), 1.5), 28),
                              ("sign", (grown(10, 20), grown(30, 60), 4.0), (dx, dy, 4.6), 45),
                              ("batter_view", (0, -7, 3.4), (0, 16, 2.0), 26),
                              ("overview", (0, grown(-52, -70), grown(44, 62)), (0, grown(24, 38), 0), 32),
                              ("shape", (0, grown(31, 45), grown(205, 290)), (0, grown(31.01, 45.01), 0), 50)):
    if name == "shape":  # plan view, with the old round fence drawn in white for comparison
        old = []
        for i in range(41):
            a = math.radians(i / 40 * 90 - 45)
            r = 48 + 10 * math.cos(2 * a)
            old.append((r * math.sin(a), r * math.cos(a), 9.0))
        for i, (p0, p1) in enumerate(zip(old, old[1:])):
            if i % 2 == 0:
                kit.beam("old_fence", p0, p1, 0.25, 0.25, M["chalk"])
    cam.location = pos
    cam.rotation_euler = (Vector(look) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    if lens:
        cam.data.sensor_fit, cam.data.lens = "AUTO", lens
    else:
        cam.data.sensor_fit, cam.data.angle = "VERTICAL", math.radians(58)
    scene.render.filepath = os.path.join(PREVIEWS, name + ".png")
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(scene.render.filepath)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    big = px.reshape(h, w, 4).repeat(3, axis=0).repeat(3, axis=1)
    big = (big + np.roll(big, 1, 0) + np.roll(big, 1, 1) + np.roll(big, (1, 1), (0, 1))) / 4  # soft upscale
    out = bpy.data.images.new(name + "_big", w * 3, h * 3)
    out.pixels.foreach_set(big.ravel())
    out.filepath_raw, out.file_format = scene.render.filepath, "PNG"
    out.save()
