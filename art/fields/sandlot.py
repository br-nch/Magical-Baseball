"""The sandlot's walls, its on-field gimmicks and the neighbourhood around it."""
import math
import random

from mathutils import Vector

from kit import beam, box, flat, mesh, ngon, rock, shade, texture

M = {}
WALL_HEIGHT = 3.0     # matches the gameplay collision
TALL_UNTIL = -5 / 45   # t along the fence, -1 is the left-field pole
S = 1 / math.sqrt(2)


# outfield corners as (degrees from dead center, metres from home); negative is left
# ---- field size: change these and regenerate; everything else follows ----
# base: home to first (m), mound: home to rubber (m), lines: average of the two foul poles (m), center: dead center (m)
SIZE = {"base": 20.0, "mound": 13.5, "lines": 45.0, "center": 58.0}    # the original small sandlot, 66 ft bases
# SIZE = {"base": 20.0, "mound": 13.5, "lines": 78.0, "center": 91.0}  # adult slowpitch, 66 ft bases
# SIZE = {"base": 27.43, "mound": 18.44, "lines": 100.6, "center": 122.0}  # MLB: 90 ft, 60.5 ft, ~330 / 400 ft
K = SIZE["base"] / 20.0  # the infield and everything laid out from it scale with the bases
# the park's character: corners as (degrees from center, metres) at the original sandlot size;
# each is pushed out by the same amount down the lines and blends to the center's amount
SHAPE = ((-45, 40.0), (-16, 52.0), (-10, 57.5), (-5, 57.75), (0, 58.0), (11, 57.5), (22, 57.0), (34, 56.0), (45, 50.0))
_grow_lines, _grow_center = SIZE["lines"] - 45.0, SIZE["center"] - 58.0
GROW = _grow_center  # how far the outfield scenery moves back


def grown(small, slowpitch):
    """A measurement that grows with the park: its value at the small sandlot and at slowpitch size."""
    return small + (slowpitch - small) * GROW / 33.0


TALL_HEIGHT = grown(6.0, 9.0)  # the left-field quirk
CORNERS = tuple((deg, r + _grow_lines + (_grow_center - _grow_lines) * math.cos(math.radians(2 * deg)))
                for deg, r in SHAPE)
LEFT_POLE, RIGHT_POLE = CORNERS[0][1], CORNERS[-1][1]
OFF, BACK = 9.5, 8.0 * K  # benches: metres outside each line; backstop: metres behind home
NEAR = OFF * math.sqrt(2) - BACK  # half width of the backstop


def polar(deg, r):
    a = math.radians(deg)
    return Vector((r * math.sin(a), r * math.cos(a), 0))


def fence(t, inset=0.0):
    """t runs -1 (left-field pole) to 1 (right-field pole)."""
    deg = t * 45
    i = 0
    while i < len(CORNERS) - 2 and deg > CORNERS[i + 1][0]:
        i += 1
    p, q = polar(*CORNERS[i]), polar(*CORNERS[i + 1])
    ray = polar(deg, 1.0)
    d = q - p
    r = (p.x * d.y - p.y * d.x) / (ray.x * d.y - ray.y * d.x) - inset
    return (r * ray.x, r * ray.y)


def materials():
    specs = {
        "grass": ("6f9a3e", "noise", 3.0, 0.11), "grass_b": ("658f39", "noise", 3.0, 0.11),
        "rough": ("77923f", "noise", 5.0, 0.16), "dirt": ("80502b", "noise", 2.5, 0.10),
        "track": ("704527", "noise", 2.5, 0.13), "chalk": ("e9e3cf", "noise", 1.0, 0.05),
        "dough": ("c48a48", "noise", 2.0, 0.09), "frosting": ("cf6f82", "noise", 2.0, 0.06),
        "car_blue": ("47668a", "noise", 3.0, 0.05), "car_tan": ("b7a27c", "noise", 3.0, 0.05),
        "bag": ("ded8c4", "noise", 0.6, 0.09),
        "planks": ("8f6c49", "planks", 2.0, 0.07), "planks_grey": ("8b857a", "planks", 2.0, 0.07),
        "tin": ("8f9a9c", "corrugated", 3.1, 0.06), "tin_roof": ("7b6a60", "corrugated", 2.4, 0.08),
        "chain": ("9aa1a3", "chain", 1.0, 0.05), "steel": ("71777a", "noise", 1.0, 0.1),
        "tin_old": ("85929a", "corrugated", 3.1, 0.07), "tin_clean": ("93a0a1", "corrugated_clean", 3.1, 0.05),
        "rust": ("8a5236", "noise", 0.6, 0.2), "brick": ("9c4f3c", "brick", 1.6, 0.07),
        "white": ("d9d3c1", "siding", 2.0, 0.04), "yellow": ("d6b25c", "siding", 2.0, 0.04),
        "blue": ("7894a6", "siding", 2.0, 0.04), "green": ("7f9a76", "siding", 2.0, 0.04),
        "shingle": ("5d4a44", "shingle", 1.6, 0.08), "shingle_red": ("8a4a3a", "shingle", 1.6, 0.08),
        "glass": ("2f3f4b", "noise", 1.0, 0.12), "trim": ("e4dfce", "noise", 1.0, 0.04),
        "board": ("2f4d3b", "noise", 2.0, 0.06), "trunk": ("5f4532", "planks", 1.0, 0.12),
        "leaf": ("4d7233", "noise", 2.0, 0.22), "leaf_b": ("66843a", "noise", 2.0, 0.22),
        "car": ("a8412f", "noise", 3.0, 0.05), "tire": ("26262a", "noise", 0.5, 0.1),
        "asphalt": ("5c5a58", "noise", 3.0, 0.1), "flag_faded": ("9d5a4e", "noise", 0.8, 0.09), "flag_cloth": ("c9c2b0", "noise", 0.8, 0.07),
        "figure": ("3b5f9e", "noise", 1.0, 0.03), "figure_head": ("d8a986", "noise", 1.0, 0.03),
    }
    for name, (col, pattern, tile, amount) in specs.items():
        M[name] = texture(name, col, pattern, tile, amount)
    return M


def build():
    rng = random.Random(11)
    walls(rng)
    backstop()
    behind_home(rng)
    flag()
    scoreboard()
    donut()
    home_run_sign()
    seating()
    neighbourhood(rng)


# where the defence starts, (x, y) on the ground. Outfielders sit about three quarters
# of the way to their own stretch of fence, a touch shallower under the tall wall.
SPOTS = {"P": (0.0, SIZE["mound"]), "C": (0.0, -1.3), "1B": (13.1 * K, 17.1 * K), "2B": (5.6 * K, 24.7 * K),
         "SS": (-5.6 * K, 24.7 * K), "3B": (-13.1 * K, 17.1 * K)}
OUTFIELD = {"LF": (-26, 0.75), "CF": (-2, 0.77), "RF": (25, 0.76)}  # (degrees, share of fence)


def fielder_spots():
    spots = dict(SPOTS)
    for name, (deg, share) in OUTFIELD.items():
        p = Vector((*fence(deg / 45), 0)) * share
        spots[name] = (round(p.x, 2), round(p.y, 2))
    return spots


# lettering as brush paths on a 2 x 4 grid; each path is one pull of the brush
STROKES = {
    "+": [[(0, 2), (2, 2)], [(1, 1), (1, 3)]],
    "1": [[(.2, 3.1), (1.2, 4), (1.2, 0)]],
    "R": [[(0, 0), (0, 4), (1.4, 4), (2, 3.4), (2, 2.6), (1.4, 2), (0, 2)], [(.9, 2), (2, 0)]],
    "U": [[(0, 4), (0, .7), (.6, 0), (1.4, 0), (2, .7), (2, 4)]],
    "N": [[(0, 0), (0, 4), (2, 0), (2, 4)]],
}


def sign_frame():
    """(origin on the fence under the donut, rightwards as seen from home, out toward home)."""
    i = next(i for i in range(len(CORNERS) - 1) if CORNERS[i][0] <= 27 <= CORNERS[i + 1][0])
    a, b = polar(*CORNERS[i]), polar(*CORNERS[i + 1])
    right = (b - a).normalized()
    return Vector((*fence(27 / 45), 0)), right, Vector((right.y, -right.x, 0))


def home_run_sign():
    """Somebody's kid's work: three whitewashed planks, two cans of paint and a plywood arrow."""
    rng = random.Random(5)
    origin, right, out = sign_frame()
    yaw = math.atan2(right.y, right.x)
    lean = math.radians(-2.5)  # nailed up a bit crooked
    mid = 1.95

    def at(u, v, off):
        du, dv = u, v - mid
        u, v = du * math.cos(lean) - dv * math.sin(lean), du * math.sin(lean) + dv * math.cos(lean) + mid
        return origin + right * u + out * off + Vector((0, 0, v))

    def plate(name, pts, off, m):
        mesh(name, [at(u, v, off) for u, v in pts], [list(range(len(pts)))], M[m])

    for z, du, length, skew, wood in ((mid - 0.64, 0.14, 5.3, 1.6, "white"), (mid, -0.1, 5.65, -0.7, "white"),
                                      (mid + 0.63, 0.02, 5.45, -1.4, "planks_grey")):
        ob = box("hr_sign_board", at(du, z, 0.16), (length, 0.1, 0.62), M[wood if z < mid + 0.5 else "white"], yaw)
        ob.rotation_euler.y = -lean - math.radians(skew)

    coats = [0]  # each new mark sits a hair proud of the last

    def brush(pts, width, m):
        """A flat painted line with round ends and joints."""
        coats[0] += 1
        off = 0.225 + coats[0] * 0.0006
        r = width / 2
        for (u0, v0), (u1, v1) in zip(pts, pts[1:]):
            d = math.hypot(u1 - u0, v1 - v0)
            nu, nv = -(v1 - v0) / d * r, (u1 - u0) / d * r
            plate("hr_sign_paint", [(u0 - nu, v0 - nv), (u1 - nu, v1 - nv), (u1 + nu, v1 + nv), (u0 + nu, v0 + nv)],
                  off, m)
        for k, (u, v) in enumerate(pts):
            plate("hr_sign_paint", [(u + r * math.cos(math.tau * i / 10), v + r * math.sin(math.tau * i / 10))
                                    for i in range(10)], off + 0.0001 * (k % 2 + 1), m)

    # big and confident at first, then squeezed in as the room runs out
    # (glyph, left edge, width, height, height of its middle, tilt in degrees, paint)
    for glyph, u, w, h, v, tilt, paint in (
            ("+", -2.48, 0.9, 1.0, 0.0, 9, "car"), ("1", -1.34, 0.6, 1.46, 0.08, -7, "car"),
            ("R", -0.34, 0.86, 1.34, 0.04, 5, "tire"), ("U", 0.72, 0.72, 1.08, -0.11, -5, "tire"),
            ("N", 1.91, 0.5, 0.9, -0.02, 9, "tire")):
        tilt = math.radians(tilt)
        shake = 0.35 if glyph == "U" else 1.0  # too much and it reads as an L
        for path in STROKES[glyph]:
            pts = []
            for px, py in path:
                lx, ly = (px / 2 - 0.5) * w, (py / 4 - 0.5) * h
                pts.append((u + w / 2 + lx * math.cos(tilt) - ly * math.sin(tilt) + rng.uniform(-0.05, 0.05) * shake,
                            mid + v + lx * math.sin(tilt) + ly * math.cos(tilt) + rng.uniform(-0.05, 0.05) * shake))
            wobbly = [pts[0]]  # an unsteady hand
            for (u0, v0), (u1, v1) in zip(pts, pts[1:]):
                wobbly.append(((u0 + u1) / 2 + rng.uniform(-0.045, 0.045) * shake, (v0 + v1) / 2 + rng.uniform(-0.045, 0.045) * shake))
                wobbly.append((u1, v1))
            brush(wobbly, rng.uniform(0.16, 0.21), paint)

    for du, top, length, paint in ((-1.06, 1.3, 0.34, "car"), (1.08, 1.34, 0.22, "tire")):  # drips
        brush([(du, mid - 0.45), (du + 0.01, top - length)], 0.05, paint)

    # the arrow, cut from one piece and propped on the top edge, pointing into the hole
    plate("hr_sign_arrow", [(-0.18, 2.85), (0.34, 2.85), (0.2, 3.3), (0.25, 3.7), (0.86, 3.44),
                            (0.14, 4.44), (-0.6, 3.7), (-0.2, 3.66), (-0.27, 3.2)], 0.2, "car")
    for u, v in ((-2.55, mid - 0.64), (2.55, mid - 0.64), (-2.55, mid + 0.64), (2.55, mid + 0.64)):
        box("hr_sign_nail", at(u, v, 0.23), (0.09, 0.05, 0.09), M["steel"], yaw)


def along_fence(t0, t1, step):
    """(centre, yaw, width) for panels along the fence, breaking cleanly at its corners."""
    for (d0, r0), (d1, r1) in zip(CORNERS, CORNERS[1:]):
        if d0 < t0 * 45 - 0.01 or d1 > t1 * 45 + 0.01:
            continue
        a, b = polar(d0, r0), polar(d1, r1)
        n = max(1, round((b - a).length / step))
        for i in range(n):
            p, q = a.lerp(b, i / n), a.lerp(b, (i + 1) / n)
            yield (p + q) / 2, math.atan2(b.y - a.y, b.x - a.x), (q - p).length


def walls(rng):
    # left field: a tall wall of roofing tin on timber posts
    past_pole = []  # the neighbours' wall doesn't stop just because the field does
    a, b = Vector((*FOUL_LEFT[1], 0)), Vector((*FOUL_LEFT[0], 0))
    n = round((b - a).length / 2.4)
    for i in range(n):
        p, q = a.lerp(b, i / n), a.lerp(b, (i + 1) / n)
        past_pole.append(((p + q) / 2, math.atan2(b.y - a.y, b.x - a.x), (q - p).length))
    for c, yaw, w in past_pole + list(along_fence(-1, TALL_UNTIL, 2.4)):
        h = TALL_HEIGHT + rng.uniform(-0.05, 0.15)
        sheet = box("left_wall", (c.x, c.y, h / 2), (w + 0.05, 0.14, h), M[rng.choice(("tin", "tin_old", "tin_clean"))], yaw)
        offset = rng.random()
        for loop_index, loop in enumerate(sheet.data.uv_layers[0].data):  # so no two sheets rust alike
            co = sheet.data.vertices[sheet.data.loops[loop_index].vertex_index].co
            loop.uv = (co.x / 2.4 + offset, co.z / h + 0.5)  # one texture per sheet height
        back = Vector((c.x, c.y, 0)).normalized()
        foot = c + back * grown(2.0, 3.0)
        beam("brace", (foot.x, foot.y, 0), (c.x + back.x * 0.2, c.y + back.y * 0.2, h * 0.8), 0.14, 0.14, M["trunk"])
        box("post", (c.x + back.x * 0.2, c.y + back.y * 0.2, h / 2), (0.25, 0.25, h), M["trunk"], yaw)
    # everywhere else: weathered board fence, a few boards replaced
    for c, yaw, w in along_fence(TALL_UNTIL, 1, 1.2):
        h = WALL_HEIGHT + rng.uniform(-0.04, 0.12)
        box("plank", (c.x, c.y, h / 2), (w + 0.02, 0.18, h),
            M["planks_grey" if rng.random() < 0.15 else "planks"], yaw)

    foul_boundary(rng)


# out of play in foul ground: a loose, far-off edge of yard fences and hedges (x, y)
def beside_line(sx, along, out):
    """(x, y) a distance along a foul line and out to the foul side of it; sx -1 is third base."""
    return ((along + out) * S * sx, (along - out) * S)


FOUL_LEFT = tuple(beside_line(-1, a, o) for a, o in ((LEFT_POLE, 0), (LEFT_POLE - grown(1.8, 4.5), 8.5), (grown(28.3, 45) * K, 15.6), (17 * K, 17),
                                                      (7.1 * K, 21.2), (-3.2 * K, 17.3)))
FOUL_RIGHT = tuple(beside_line(1, a, o) for a, o in ((RIGHT_POLE, 0), (RIGHT_POLE - grown(5.4, 11), 6.4), (grown(34.6, 52) * K, 12), (grown(21.2, 25.4) * K, 15.6),
                                                      (9.9 * K, 21.2), (-3.2 * K, 17.3)))


def foul_boundary(rng):
    for sx, pole in ((-1, LEFT_POLE * S), (1, RIGHT_POLE * S)):
        beam("foul_pole", (sx * pole, pole, 0), (sx * pole, pole, grown(9, 14)), 0.12, 0.1, M["rust"], 6)
    for line, kinds in ((FOUL_LEFT, ("tin", "hedge", "fence", "bushes", "hedge")),
                        (FOUL_RIGHT, ("hedge", "bushes", "fence", "hedge", "fence"))):
        for (a, b), kind in zip(zip(line, line[1:]), kinds):
            a, b = Vector((*a, 0)), Vector((*b, 0))
            d = b - a
            yaw = math.atan2(d.y, d.x)
            if kind == "fence":  # somebody's back fence, boards a bit uneven
                k = int(d.length / 0.8) + 1
                for i in range(k):
                    c = a + d * (i + 0.5) / k
                    h = 1.7 + rng.uniform(-0.12, 0.18)
                    box("yard_board", (c.x, c.y, h / 2), (d.length / k * 0.86, 0.1, h),
                        M["planks_grey" if rng.random() < 0.2 else "planks"], yaw)
            elif kind != "tin":  # the tin run is built with the outfield wall
                k = int(d.length / (1.3 if kind == "hedge" else 3.2)) + 1
                for i in range(k):
                    c = a + d * (i + 0.5) / k
                    r = rng.uniform(0.8, 1.05) if kind == "hedge" else rng.uniform(0.7, 1.4)
                    rock(kind, (c.x + rng.uniform(-0.2, 0.2), c.y + rng.uniform(-0.2, 0.2), r * 0.7),
                         (r, r, r), M["leaf" if rng.random() < 0.6 else "leaf_b"], 1000 + i + int(a.x))


def chain_run(a, b, height, posts, kick=1.1):
    """Chain link on steel posts above a plank kickboard, from a to b on the ground."""
    a, b = Vector((*a, 0)), Vector((*b, 0))
    d = b - a
    yaw = math.atan2(d.y, d.x)
    for i in range(posts + 1):
        c = a + d * i / posts
        beam("backstop_post", (c.x, c.y, 0), (c.x, c.y, height + 0.1), 0.08, 0.08, M["steel"], 5)
    for i in range(posts):
        p, q = a + d * i / posts, a + d * (i + 1) / posts
        mesh("chain_panel", [(p.x, p.y, kick), (q.x, q.y, kick), (q.x, q.y, height), (p.x, p.y, height)],
             [(0, 1, 2, 3)], M["chain"])
    mid = a + d / 2
    box("kickboard", (mid.x, mid.y, kick / 2), (d.length, 0.18, kick), M["board"], yaw)
    box("kick_cap", (mid.x, mid.y, kick), (d.length, 0.3, 0.1), M["trim"], yaw)
    beam("backstop_rail", (a.x, a.y, height), (b.x, b.y, height), 0.07, 0.07, M["steel"], 5)


def backstop():
    chain_run((-NEAR, -BACK), (NEAR, -BACK), 3.2, 4)
    for sx in (-1, 1):  # short angled wings, then open grass
        chain_run((sx * NEAR, -BACK), (sx * (NEAR + 2.6), -BACK + 2.6), 2.6, 2)


def car(x, y, yaw, paint):
    c, s = math.cos(yaw), math.sin(yaw)

    def p(lx, ly, lz):
        return (x + lx * c - ly * s, y + lx * s + ly * c, lz)

    box("car_body", p(0, 0, 0.8), (1.9, 4.1, 0.7), M[paint], yaw)
    box("car_cabin", p(0, -0.2, 1.45), (1.75, 2.1, 0.65), M["glass"], yaw)
    box("car_roof", p(0, -0.2, 1.82), (1.8, 1.8, 0.12), M[paint], yaw)
    for lx in (-0.95, 0.95):
        for ly in (-1.35, 1.35):
            beam("wheel", p(lx - 0.14, ly, 0.4), p(lx + 0.14, ly, 0.4), 0.42, 0.42, M["tire"], 8)


def behind_home(rng):
    import bpy
    before = set(bpy.context.scene.collection.objects)
    _behind_home(rng)
    for ob in set(bpy.context.scene.collection.objects) - before:
        ob.location.y -= BACK - 8.0


def _behind_home(rng):
    """What the camera sees past the catcher: stands, a snack shack, the lot, the street."""
    # covered wooden grandstand, five rows, solid skirt and a painted back wall
    for row in range(5):
        y, z = -10.0 - row * 0.95, 0.55 + row * 0.42
        for x0 in (-7.9, 0.4):  # two blocks with an aisle
            box("seat", (x0 + 3.75, y, z), (7.5, 0.5, 0.12), M["planks"])
            box("stand_skirt", (x0 + 3.75, y - 0.35, z / 2 - 0.05), (7.5, 0.2, z), M["planks_grey" if row % 2 else "planks"])
        box("aisle_step", (0, y - 0.1, z / 2 - 0.1), (0.9, 0.9, z), M["trunk"])
    box("stand_back", (0, -15.0, 2.1), (17.0, 0.25, 4.2), M["board"])
    box("stand_back_cap", (0, -15.0, 4.25), (17.2, 0.45, 0.14), M["trim"])
    for sx in (-1, 1):
        mesh("stand_side", [(sx * 8.1, -9.7, 0), (sx * 8.1, -15.0, 0), (sx * 8.1, -15.0, 3.2), (sx * 8.1, -9.7, 1.0)],
             [(0, 1, 2, 3)], M["board"])
    for x in (-8.2, -2.8, 2.8, 8.2):
        beam("roof_post", (x, -12.9, 0), (x, -12.9, 4.6), 0.11, 0.11, M["trim"], 5)
    mesh("stand_roof", [(-8.8, -12.4, 4.5), (8.8, -12.4, 4.5), (8.8, -15.4, 5.1), (-8.8, -15.4, 5.1)],
         [(0, 1, 2, 3)], M["tin_roof"])
    box("roof_fascia", (0, -12.4, 4.38), (17.6, 0.12, 0.3), M["board"])

    # snack shack with a serving window and awning, and an equipment shed
    box("shack", (-14.0, -11.5, 1.7), (5.0, 3.6, 3.4), M["white"], 0.45)
    box("shack_roof", (-14.0, -11.5, 3.55), (5.6, 4.2, 0.3), M["shingle_red"], 0.45)
    c, sn = math.cos(0.45), math.sin(0.45)
    front = lambda lx, ly, z: (-14.0 + lx * c - ly * sn, -11.5 + lx * sn + ly * c, z)
    box("shack_window", front(0, 1.82, 1.9), (2.8, 0.1, 1.2), M["glass"], 0.45)
    box("shack_counter", front(0, 2.0, 1.25), (3.2, 0.5, 0.12), M["planks"], 0.45)
    box("shack_awning", front(0, 2.3, 2.75), (3.6, 1.1, 0.12), M["board"], 0.45)
    box("shed", (14.5, -11.0, 1.3), (3.6, 3.0, 2.6), M["planks_grey"], -0.5)
    box("shed_roof", (14.5, -11.0, 2.75), (4.2, 3.6, 0.22), M["tin_roof"], -0.5)
    for x, y in ((-11.0, -16.0), (12.0, -15.0)):  # picnic tables
        box("table_top", (x, y, 0.8), (2.2, 1.0, 0.1), M["planks"], 0.2)
        for dy in (-0.8, 0.8):
            box("table_seat", (x, y + dy, 0.45), (2.2, 0.35, 0.08), M["planks_grey"], 0.2)
        for dx in (-0.8, 0.8):
            box("table_leg", (x + dx, y, 0.4), (0.12, 0.9, 0.8), M["trunk"], 0.2)
    for x in (-11.5, 11.5):  # wooden floodlight poles
        beam("light_pole", (x, -16.5, 0), (x, -16.5, 11), 0.24, 0.17, M["trunk"], 6)
        box("light_bar", (x, -16.4, 11), (2.4, 0.25, 0.2), M["steel"])
        for dx in (-0.8, 0, 0.8):
            box("lamp", (x + dx, -16.2, 10.75), (0.55, 0.35, 0.45), M["trim"])

    # gravel lot, street, and houses facing the field
    flat("gravel_lot", [(-22, -18), (22, -18), (22, -29), (-22, -29)], 0.02, M["track"])
    for x, paint in ((-16.5, "car"), (-9.0, "car_blue"), (-5.5, "car_tan"), (8.0, "car_tan"), (15.5, "car_blue")):
        car(x + rng.uniform(-0.3, 0.3), -23.5 + rng.uniform(-0.6, 0.6), rng.uniform(-0.08, 0.08), paint)
    flat("street", [(-90, -32), (90, -32), (90, -39), (-90, -39)], 0.03, M["asphalt"])
    for i in range(-12, 13):
        box("street_dash", (i * 6.0, -35.5, 0.045), (2.4, 0.18, 0.01), M["yellow"])
    flat("sidewalk", [(-90, -39), (90, -39), (90, -41), (-90, -41)], 0.035, M["track"])
    for x, w, h, wall, roof in ((-40, 8, 5.6, "yellow", "shingle"), (-27, 7, 3.4, "white", "shingle_red"),
                                (-13, 9, 5.8, "blue", "shingle"), (2, 8, 3.4, "brick", "shingle"),
                                (16, 7, 5.6, "green", "shingle_red"), (30, 9, 3.4, "yellow", "shingle"),
                                (43, 7, 5.4, "white", "shingle")):
        house(x, -48 + rng.uniform(-1.5, 1.5), math.pi, w, 6, h, wall, roof)
    poles = [(x, -30.5) for x in (-66, -44, -22, 0, 22, 44, 66)]
    for x, y in poles:
        beam("utility_pole", (x, y, 0), (x, y, 9), 0.2, 0.15, M["trunk"], 6)
    for (ax, ay), (bx, by) in zip(poles, poles[1:]):
        mid = ((ax + bx) / 2, ay, 8.2)
        beam("wire", (ax, ay, 8.9), mid, 0.04, 0.04, M["tire"], 3)
        beam("wire", mid, (bx, by, 8.9), 0.04, 0.04, M["tire"], 3)

    # trees and hills closing the horizon behind and beside home
    for i in range(70):
        x = -105 + i * 3.0 + rng.uniform(-1.5, 1.5)
        tree(x, -62 + rng.uniform(-6, 5), rng.uniform(1.0, 1.6), rng.choice(("leaf", "leaf", "leaf_b")), 500 + i * 3)
    for sx in (-1, 1):
        for i in range(22):
            y = -55 + i * 4.0 + rng.uniform(-1.5, 1.5)
            tree(sx * (68 + rng.uniform(-6, 8)), y, rng.uniform(1.0, 1.5), rng.choice(("leaf", "leaf_b")),
                 800 + i * 3 + sx)
    for i, (x, y, r, h) in enumerate(((-55, -125, 50, 17), (25, -140, 65, 21), (110, -70, 45, 16),
                                       (-115, -30, 45, 18), (112, 40, 40, 15))):
        rock("hill_far", (x, y, -2), (r, r * 0.45, h), M["leaf_b"], 900 + i)


# a gentle rise in left-center that carries on under the fence; 0 turns it off
HILL = {"height": grown(1.3, 1.5), "deg": 17, "r": grown(50.0, 83.0), "half_width": grown(11.0, 15.0),
        "toward_home": grown(13.0, 17.0), "away": grown(18.0, 22.0)}


def ground_height(x, y):
    a = math.radians(HILL["deg"])
    out = x * math.sin(a) + y * math.cos(a) - HILL["r"]
    across = x * math.cos(a) - y * math.sin(a)
    d = math.hypot(across / HILL["half_width"], out / HILL["away" if out > 0 else "toward_home"])
    return 0.0 if d >= 1 else HILL["height"] * (1 - d * d) ** 2


def flag():
    """A faded flag hung between the upstairs windows of a house past right field."""
    t = 0.78
    x, y = fence(t, -15)  # the house: see neighbourhood()
    yaw = -t * math.pi / 4
    c, sn = math.cos(yaw), math.sin(yaw)

    def p(u, v, off=0.0):
        ly = -3.06 - off
        return (x + u * c - ly * sn, y + u * sn + ly * c, 4.2 + v)

    def cloth(pts, m, off):
        mesh("flag", [p(u, v - 0.06 * abs(u), off) for u, v in pts], [list(range(len(pts)))], M[m])

    cloth([(-0.8, -0.42), (-0.4, -0.45), (-0.4, 0.42), (-0.8, 0.42)], "flag_faded", 0.02)
    cloth([(-0.4, -0.45), (0.4, -0.45), (0.4, 0.42), (-0.4, 0.42)], "flag_cloth", 0.02)
    cloth([(0.4, -0.45), (0.8, -0.42), (0.8, 0.42), (0.4, 0.42)], "flag_faded", 0.02)
    # only the suggestion of a leaf
    cloth([(0, -0.24), (0.09, -0.08), (0.25, -0.04), (0.14, 0.07), (0, 0.27), (-0.14, 0.07), (-0.25, -0.04),
           (-0.09, -0.08)], "flag_faded", 0.04)


def scoreboard():
    cx, cy = polar(7.3, 62.5 + GROW).to_2d()
    for x in (-4.6, 4.6):
        beam("board_leg", (cx + x, cy + 0.4, 0), (cx + x, cy + 0.4, 8.2), 0.25, 0.22, M["trunk"])
    box("board", (cx, cy, 6.4), (11, 0.3, 4.0), M["board"])
    box("board_top", (cx, cy, 8.6), (11.6, 0.9, 0.25), M["tin_roof"])
    for row in (7.0, 5.6):  # hung number plates, one per inning
        box("team_plate", (cx - 4.2, cy - 0.2, row), (2.0, 0.06, 0.8), M["trim"])
        for i in range(9):
            box("inning_slot", (cx - 2.4 + i * 0.82, cy - 0.2, row), (0.62, 0.06, 0.8), M["glass"])


def seating():
    for sx in (-1, 1):
        yaw = math.atan2(1, sx)
        along, out = Vector((sx * S, S, 0)), Vector((sx * S, -S, 0))

        def at(u, v, z, along=along, out=out):
            return tuple(along * u * K + out * v + Vector((0, 0, z)))

        # a plank bench on worn dirt, a short screen in front, gear lying around
        flat("bench_dirt", [at(u, v, 0)[:2] for u, v in ((5.0, 8.2), (8.0, 7.4), (14.5, 7.8), (16.0, 10.4),
                                                        (12.0, 11.6), (6.0, 11.2))], 0.017, M["dirt"])
        box("bench", at(10.5, OFF + 0.6, 0.5), (6.5, 0.5, 0.12), M["planks_grey"], yaw)
        for u in (7.8, 10.5, 13.2):
            box("bench_leg", at(u, OFF + 0.6, 0.23), (0.14, 0.45, 0.46), M["trunk"], yaw)
        screen = [at(u, 8.0, 0)[:2] for u in (8.0, 13.0)]
        chain_run(screen[0], screen[1], 1.9, 2, kick=0.12)
        for k in range(5):
            beam("bat", at(14.0 + k * 0.2, 9.6, 0.05), at(14.0 + k * 0.2, 9.85, 0.95), 0.03, 0.06, M["planks"], 5)
            rock("helmet", at(8.4 + k * 0.9, OFF + 0.55, 0.72), (0.2, 0.2, 0.17),
                 M["car_blue" if sx < 0 else "car"], k)
        beam("cooler", at(6.6, 9.8, 0), at(6.6, 9.8, 0.85), 0.33, 0.33, M["yellow"], 8)

        # solid wooden bleachers further up the line
        for row in range(5):
            v, z = OFF + 7.5 + row * 0.9, 0.5 + row * 0.42
            box("seat", at(25, v, z), (10, 0.45, 0.1), M["planks"], yaw)
            box("stand_skirt", at(25, v + 0.32, z / 2 - 0.05), (10, 0.2, z), M["planks_grey" if row % 2 else "planks"], yaw)
            for u in (20.0, 30.0):
                box("riser", at(u, v + 0.05, z / 2), (0.2, 0.9, z), M["board"], yaw)
        for u in (20.0, 23.3, 26.7, 30.0):
            box("rail_post", at(u, OFF + 11.6, 1.8), (0.12, 0.12, 3.6), M["steel"], yaw)
        box("rail", at(25, OFF + 11.6, 3.5), (10.2, 0.1, 0.1), M["steel"], yaw)

        # houses and trees beyond
        for u, v, w, h, wall, roof in ((8, OFF + 17, 8, 5.4, "white" if sx < 0 else "blue", "shingle"),
                                       (24, OFF + 19, 7, 3.4, "green" if sx < 0 else "white", "shingle_red")):
            p = at(u, v, 0)
            house(p[0], p[1], yaw + (math.pi if sx < 0 else 0), w, 6, h, wall, roof)
        for i, u in enumerate((-2, 15, 31)):
            p = at(u, OFF + 13 + (i % 2) * 3, 0)
            tree(p[0], p[1], 1.1, "leaf", 600 + i * 4 + sx)
        # further down the line: more backyards, set in feet from home so they keep clear of the bigger field
        if GROW < 15:
            continue  # no room for them beside the small park
        pole = LEFT_POLE if sx < 0 else RIGHT_POLE
        for k, (share, out, w, h, wall, roof) in enumerate(((0.5, 27, 8, 3.4, "yellow", "shingle"),
                                                             (0.74, 25, 7, 5.6, "blue", "shingle_red"))):
            if sx > 0 and share < 0.6:
                continue  # the driveway is there
            x, y = beside_line(sx, pole * share, out)
            house(x, y, yaw + (math.pi if sx < 0 else 0), w, 6, h, wall, roof)
            tx, ty = beside_line(sx, pole * share + 7, out - 6)
            tree(tx, ty, 1.2, "leaf_b", 640 + k * 4 + sx)


def house(x, y, yaw, w, d, h, wall, roof, chimney=True):
    """A gabled house whose front faces local -Y."""
    c, s = math.cos(yaw), math.sin(yaw)

    def p(lx, ly, lz):
        return (x + lx * c - ly * s, y + lx * s + ly * c, lz)

    box("house", p(0, 0, h / 2), (w, d, h), M[wall], yaw)
    e, rise = 0.45, d * 0.32
    hw, hd = w / 2 + e, d / 2 + e
    mesh("roof", [p(-hw, -hd, h), p(hw, -hd, h), p(hw, 0, h + rise), p(-hw, 0, h + rise),
                  p(-hw, hd, h), p(hw, hd, h)],
         [(0, 1, 2, 3), (3, 2, 5, 4)], M[roof])
    mesh("gable", [p(-w / 2, -d / 2, h), p(-w / 2, d / 2, h), p(-w / 2, 0, h + rise * 0.9),
                   p(w / 2, -d / 2, h), p(w / 2, d / 2, h), p(w / 2, 0, h + rise * 0.9)],
         [(1, 0, 2), (3, 4, 5)], M[wall])
    front = -d / 2 - 0.04
    storeys = (1.6, 4.2) if h > 4.5 else (1.6,)
    for z in storeys:
        for lx in (-w * 0.3, w * 0.3):
            box("window_frame", p(lx, front, z), (1.35, 0.08, 1.35), M["trim"], yaw)
            box("window", p(lx, front - 0.04, z), (1.1, 0.06, 1.1), M["glass"], yaw)
            box("mullion", p(lx, front - 0.08, z), (0.08, 0.04, 1.1), M["trim"], yaw)
    box("door", p(0, front, 1.1), (1.1, 0.1, 2.2), M["trunk"], yaw)
    if chimney:
        box("chimney", p(w * 0.28, d * 0.18, h + rise), (0.7, 0.7, 1.8), M["brick"], yaw)


def tree(x, y, size, leaf, seed):
    if seed % 4 == 0:  # fir: stacked faceted cones
        beam("trunk", (x, y, 0), (x, y, 1.8 * size), 0.4 * size, 0.3 * size, M["trunk"], 5)
        for k, (z, r) in enumerate(((1.4, 2.6), (3.2, 2.0), (4.8, 1.4))):
            beam("foliage", (x, y, z * size), (x, y, (z + 2.8) * size), r * size, 0.05, M[leaf], 6)
        return
    beam("trunk", (x, y, 0), (x, y, 2.6 * size), 0.45 * size, 0.28 * size, M["trunk"], 5)
    rock("foliage", (x, y, 3.9 * size), (2.6 * size, 2.6 * size, 2.2 * size), M[leaf], seed)
    rock("foliage", (x + 0.9 * size, y - 0.4 * size, 5.4 * size), (1.7 * size,) * 3, M[leaf], seed + 1)


def neighbourhood(rng):
    def beyond(t, out):
        return fence(t, -out)

    # backyards past the fence, fronts turned toward the field
    for t, out, w, d, h, wall, roof in (
            (-1.15, 14, 8, 6, 5.6, "white", "shingle"), (-0.66, 6.5, 9, 6, 6.4, "blue", "shingle_red"),
            (-0.32, 20, 9, 7, 5.8, "yellow", "shingle"), (0.42, 18, 8, 6, 3.4, "green", "shingle"),
            (0.78, 15, 7, 6, 5.6, "white", "shingle_red"), (1.15, 14, 9, 6, 3.4, "yellow", "shingle")):
        x, y = beyond(t, out)
        house(x, y, -t * math.pi / 4, w, d, h, wall, roof)

    # one brick workshop with a tin roof, hard against right field
    x, y = beyond(0.16, 11)
    box("workshop", (x, y, 2.6), (10, 6, 5.2), M["brick"], -0.12)
    box("workshop_roof", (x, y, 5.35), (10.6, 6.6, 0.3), M["tin_roof"], -0.12)
    for dx in (-3.2, 0, 3.2):
        box("workshop_window", (x + dx * math.cos(-0.12), y - 3.05 + dx * math.sin(-0.12), 3.6),
            (1.6, 0.1, 1.0), M["glass"], -0.12)

    # driveway, garage and a parked car beyond the right-field corner
    flat("driveway", [beside_line(1, a, o) for a, o in ((44, 17), (60, 17), (60, 28), (44, 28))], 0.02, M["asphalt"])
    gx, gy = beside_line(1, 52, 32)
    house(gx, gy, -3 * math.pi / 4, 7, 6, 2.9, "white", "shingle", chimney=False)
    cx, cy = beside_line(1, 50, 22.5)
    car(cx, cy, -math.pi / 4 + 0.1, "car")

    # utility poles and sagging wires along the left side
    poles = [(grown(x0, x1), grown(y0, y1)) for x0, y0, x1, y1 in (
        (-58, -5, -88, -5), (-56, 20, -86, 25), (-54, 45, -80, 55), (-46, 68, -64, 88), (-26, 82, -38, 114))]
    for x, y in poles:
        beam("utility_pole", (x, y, 0), (x, y, 11), 0.22, 0.17, M["trunk"], 6)
        box("crossarm", (x, y, 10.4), (2.2, 0.15, 0.15), M["trunk"])
    for (ax, ay), (bx, by) in zip(poles, poles[1:]):
        for dx in (-0.9, 0.9):
            mid = ((ax + bx) / 2 + dx, (ay + by) / 2, 9.7)
            beam("wire", (ax + dx, ay, 10.55), mid, 0.05, 0.05, M["tire"], 3)
            beam("wire", mid, (bx + dx, by, 10.55), 0.05, 0.05, M["tire"], 3)

    # water tower on the horizon
    tx, ty = grown(46, 70), grown(96, 142)
    for dx in (-3, 3):
        for dy in (-3, 3):
            beam("tower_leg", (tx + dx, ty + dy, 0), (tx + dx * 0.6, ty + dy * 0.6, 14), 0.25, 0.2, M["rust"])
    beam("tank", (tx, ty, 14), (tx, ty, 19.5), 4.2, 4.2, M["steel"], 10)
    beam("tank_cap", (tx, ty, 19.5), (tx, ty, 21.8), 4.5, 0.2, M["rust"], 10)

    # trees: a ragged far line plus a few in the yards
    for i in range(46):
        t = -1.9 + i * 3.8 / 45
        x, y = beyond(t, 31 + rng.uniform(-4, 5))
        tree(x, y, rng.uniform(0.85, 1.45), rng.choice(("leaf", "leaf", "leaf_b")), i * 3)
    for i, (t, out, size) in enumerate(((-0.52, 9, 1.3), (0.6, 8, 1.0), (-0.92, 7, 0.9))):
        x, y = beyond(t, out)
        tree(x, y, size, "leaf_b", 200 + i)
    for i in range(40):  # shrubs hugging the back of the fence
        t = rng.uniform(TALL_UNTIL, 1)
        x, y = beyond(t, rng.uniform(1.0, 2.2))
        rock("shrub", (x, y, 0.5), (0.9, 0.9, 0.8), M["leaf"], 300 + i)

    # hills behind everything
    for i, (small, big) in enumerate((((-70, 125, 45, 16), (-82, 165, 50, 18)), ((0, 140, 60, 22), (0, 182, 66, 24)),
                                      ((72, 122, 40, 14), (88, 160, 44, 16)))):
        x, y, r, h = (grown(a, b) for a, b in zip(small, big))
        rock("hill", (x, y, -2), (r, r * 0.45, h), M["leaf_b"], 400 + i)


DONUT = {}


def donut():
    """A donut shop behind right field whose rooftop sign leans over the fence."""
    deg = 27
    face = -polar(deg, 1.0)  # toward home
    side = Vector((-face.y, face.x, 0))
    fx, fy = fence(deg / 45)
    centre = Vector((fx, fy, 8.2)) + face * 0.7
    DONUT.update(centre=centre.copy(), hole=3.0 - 1.15, tube=1.15)
    up = (Vector((0, 0, 1)) + face * 0.22).normalized()  # tipped forward
    front = up.cross(side).normalized()
    if front.dot(face) < 0:
        front = -front
    major, minor, n, m = 3.0, 1.15, 14, 8

    def point(i, j, swell=1.0):
        a, b = math.tau * i / n, math.tau * j / m
        ring = side * math.cos(a) + up * math.sin(a)
        return centre + ring * (major + minor * swell * math.cos(b)) + front * (minor * swell * math.sin(b))

    for name, js, swell in (("dough", range(m), 1.0), ("frosting", range(0, m // 2), 1.07)):
        verts = [point(i, j, swell) for i in range(n) for j in range(m)]
        faces = [(i * m + j, ((i + 1) % n) * m + j, ((i + 1) % n) * m + (j + 1) % m, i * m + (j + 1) % m)
                 for i in range(n) for j in js]
        mesh("donut_" + name, verts, faces, M[name])
    rng = random.Random(4)
    for k in range(70):
        i, j = rng.uniform(0, n), rng.uniform(0.6, m / 2 - 0.6)
        p = point(i, j, 1.16)
        way = (side * rng.uniform(-1, 1) + up * rng.uniform(-1, 1)).normalized() * 0.2
        beam("donut_sprinkle", p - way, p + way, 0.07, 0.07, M[rng.choice(("chalk", "yellow", "blue"))], 4)

    shop = Vector((fx, fy, 0)) - face * 5.0
    yaw = math.atan2(side.y, side.x)
    box("donut_shop", (shop.x, shop.y, 2.1), (9, 6, 4.2), M["white"], yaw)
    box("donut_shop_roof", (shop.x, shop.y, 4.35), (9.6, 6.6, 0.3), M["frosting"], yaw)
    for dx in (-2.6, 2.6):
        w = shop + side * dx + face * 3.05
        box("donut_shop_window", (w.x, w.y, 2.3), (2.4, 0.1, 1.6), M["glass"], yaw)
    foot = Vector((fx, fy, 4.4)) - face * 2.6
    beam("donut_pylon", foot, centre - up * (major + 0.3), 0.3, 0.24, M["steel"], 6)
