"""The sandlot's walls, its on-field gimmicks and the neighbourhood around it."""
import math
import random

from mathutils import Vector

from kit import beam, box, flat, mesh, ngon, rock, shade, texture

M = {}
WALL_HEIGHT = 3.0     # matches the gameplay collision
TALL_HEIGHT = 6.0     # the left-field quirk
TALL_UNTIL = -16 / 45  # t along the fence, -1 is the left-field pole
S = 1 / math.sqrt(2)


# outfield corners as (degrees from dead center, metres from home); negative is left
CORNERS = ((-45, 40.0), (-16, 52.0), (-10, 57.5), (0, 58.0), (11, 57.5), (22, 57.0), (34, 56.0), (45, 50.0))
LEFT_POLE, RIGHT_POLE = CORNERS[0][1], CORNERS[-1][1]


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
        "rough": ("77923f", "noise", 5.0, 0.16), "dirt": ("b5824f", "noise", 2.5, 0.10),
        "track": ("9d6b43", "noise", 2.5, 0.13), "chalk": ("e9e3cf", "noise", 1.0, 0.05),
        "dough": ("c48a48", "noise", 2.0, 0.09), "frosting": ("cf6f82", "noise", 2.0, 0.06),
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
        "asphalt": ("5c5a58", "noise", 3.0, 0.1), "flag": ("b0392f", "noise", 1.0, 0.05),
        "figure": ("3b5f9e", "noise", 1.0, 0.03), "figure_head": ("d8a986", "noise", 1.0, 0.03),
    }
    for name, (col, pattern, tile, amount) in specs.items():
        M[name] = texture(name, col, pattern, tile, amount)
    return M


def build():
    rng = random.Random(11)
    walls(rng)
    backstop()
    flag()
    scoreboard()
    donut()
    seating()
    neighbourhood(rng)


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
    for c, yaw, w in along_fence(-1, TALL_UNTIL, 2.4):
        h = TALL_HEIGHT + rng.uniform(-0.05, 0.15)
        sheet = box("left_wall", (c.x, c.y, h / 2), (w + 0.05, 0.14, h), M[rng.choice(("tin", "tin_old", "tin_clean"))], yaw)
        offset = rng.random()
        for loop_index, loop in enumerate(sheet.data.uv_layers[0].data):  # so no two sheets rust alike
            co = sheet.data.vertices[sheet.data.loops[loop_index].vertex_index].co
            loop.uv = (co.x / 2.4 + offset, co.z / h + 0.5)  # one texture per sheet height
        back = Vector((c.x, c.y, 0)).normalized()
        foot = c + back * 2.0
        beam("brace", (foot.x, foot.y, 0), (c.x + back.x * 0.2, c.y + back.y * 0.2, h * 0.8), 0.14, 0.14, M["trunk"])
        box("post", (c.x + back.x * 0.2, c.y + back.y * 0.2, h / 2), (0.25, 0.25, h), M["trunk"], yaw)
    # everywhere else: weathered board fence, a few boards replaced
    for c, yaw, w in along_fence(TALL_UNTIL, 1, 1.2):
        h = WALL_HEIGHT + rng.uniform(-0.04, 0.12)
        box("plank", (c.x, c.y, h / 2), (w + 0.02, 0.18, h),
            M["planks_grey" if rng.random() < 0.15 else "planks"], yaw)

    # foul territory: waist-high boards
    off, back = 8.0, 9.0
    near = off * math.sqrt(2) - back

    def run(a, b):
        a, b = Vector((*a, 0)), Vector((*b, 0))
        d = b - a
        k = int(d.length / 1.8) + 1
        for i in range(k):
            c = a + d * (i + 0.5) / k
            box("scrap", (c.x, c.y, 0.55), (d.length / k - 0.04, 0.16, 1.1 + rng.uniform(-0.06, 0.06)),
                M["planks"], math.atan2(d.y, d.x))

    for sx, pole_r in ((-1, LEFT_POLE), (1, RIGHT_POLE)):
        pole = pole_r * S
        far = (sx * (pole + off * S * 0.4), pole - off * S * 0.4)
        run((sx * near, -back), far)
        run(far, (sx * pole, pole))
        x, y = sx * pole, pole
        beam("foul_pole", (x, y, 0), (x, y, 9), 0.12, 0.1, M["rust"], 6)


def backstop():
    off, back = 8.0, 9.0
    near = off * math.sqrt(2) - back
    xs = [-near + i * near / 2 for i in range(5)]
    for x in xs:
        beam("backstop_post", (x, -back, 0), (x, -back, 5.0), 0.07, 0.07, M["steel"], 5)
    for a, b in zip(xs, xs[1:]):
        mesh("chain_panel", [(a, -back, 1.0), (b, -back, 1.0), (b, -back, 4.9), (a, -back, 4.9)],
             [(0, 1, 2, 3)], M["chain"])
    for z in (1.1, 5.0):
        beam("backstop_rail", (-near, -back, z), (near, -back, z), 0.05, 0.05, M["steel"], 5)


# a gentle rise in left-center that carries on under the fence; 0 turns it off
HILL = {"height": 1.3, "deg": -22, "r": 50.0, "half_width": 11.0, "toward_home": 13.0, "away": 18.0}


def ground_height(x, y):
    a = math.radians(HILL["deg"])
    out = x * math.sin(a) + y * math.cos(a) - HILL["r"]
    across = x * math.cos(a) - y * math.sin(a)
    d = math.hypot(across / HILL["half_width"], out / HILL["away" if out > 0 else "toward_home"])
    return 0.0 if d >= 1 else HILL["height"] * (1 - d * d) ** 2


def flag():
    """A Canadian flag flying just behind the center-field fence."""
    x, y, top, h = -3.5, 63.0, 13.0, 2.4
    beam("flagpole", (x, y, 0), (x, y, top + 0.2), 0.2, 0.1, M["trim"], 6)
    x0, zc = x + 0.15, top - h / 2

    def panel(name, pts, m, lift=0.0):
        ob = mesh(name, [(x0 + u * h, y - lift, zc + v * h) for u, v in pts], [list(range(len(pts)))], M[m])
        shade(ob, lambda co: 1.0)

    for u0, u1, m in ((0, 0.5, "flag"), (0.5, 1.5, "chalk"), (1.5, 2.0, "flag")):
        panel("flag_bar", [(u0, -0.5), (u1, -0.5), (u1, 0.5), (u0, 0.5)], m)
    half = [(0.08, 0.28), (0.17, 0.32), (0.13, 0.07), (0.25, 0.18), (0.29, 0.10), (0.40, 0.12), (0.35, -0.03),
            (0.41, -0.07), (0.18, -0.22), (0.21, -0.30), (0.025, -0.26), (0.025, -0.43)]
    leaf = [(0, 0.44)] + half + [(-u, v) for u, v in reversed(half)]
    for lift in (0.03, -0.03):
        panel("flag_leaf", [(1.0 + u, v) for u, v in leaf], "flag", lift)


def scoreboard():
    cx, cy = 8.0, 62.0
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
            return tuple(along * u + out * v + Vector((0, 0, z)))

        # a player bench under a tin lean-to
        box("bench", at(10, 10, 0.45), (6, 0.6, 0.12), M["planks_grey"], yaw)
        for u in (7.4, 10, 12.6):
            box("bench_leg", at(u, 10, 0.2), (0.15, 0.5, 0.4), M["planks_grey"], yaw)
        for u in (6.6, 13.4):
            for v in (9.2, 11.4):
                box("leanto_post", at(u, v, 1.2), (0.16, 0.16, 2.4), M["trunk"], yaw)
        box("leanto_roof", at(10, 10.3, 2.5), (7.4, 3.0, 0.12), M["tin_roof"], yaw)
        # small wooden bleachers
        for row in range(4):
            v = 10.2 + row * 0.9
            box("seat", at(24, v, 0.5 + row * 0.45), (9, 0.4, 0.1), M["planks"], yaw)
            box("step", at(24, v - 0.35, 0.22 + row * 0.45), (9, 0.3, 0.08), M["planks_grey"], yaw)
            for u in (19.8, 24, 28.2):
                box("riser", at(u, v, 0.25 + row * 0.225), (0.15, 0.7, 0.5 + row * 0.45), M["trunk"], yaw)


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
            (-1.15, 14, 8, 6, 5.6, "white", "shingle"), (-0.7, 17, 7, 6, 3.4, "blue", "shingle_red"),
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
    flat("driveway", [(40, 20), (52, 20), (52, 38), (40, 38)], 0.02, M["asphalt"])
    house(55, 30, -math.pi / 2, 7, 6, 2.9, "white", "shingle", chimney=False)
    box("car_body", (46, 27, 0.85), (1.9, 4.2, 0.7), M["car"], 0.1)
    box("car_cabin", (46, 27.2, 1.5), (1.75, 2.2, 0.65), M["glass"], 0.1)
    box("car_roof", (46, 27.2, 1.87), (1.8, 1.9, 0.12), M["car"], 0.1)
    for dx in (-0.95, 0.95):
        for dy in (-1.35, 1.35):
            beam("wheel", (46 + dx - 0.15, 27 + dy, 0.4), (46 + dx + 0.15, 27 + dy, 0.4), 0.42, 0.42, M["tire"], 8)

    # utility poles and sagging wires along the left side
    poles = [(-58, -5), (-56, 20), (-54, 45), (-46, 68), (-26, 82)]
    for x, y in poles:
        beam("utility_pole", (x, y, 0), (x, y, 11), 0.22, 0.17, M["trunk"], 6)
        box("crossarm", (x, y, 10.4), (2.2, 0.15, 0.15), M["trunk"])
    for (ax, ay), (bx, by) in zip(poles, poles[1:]):
        for dx in (-0.9, 0.9):
            mid = ((ax + bx) / 2 + dx, (ay + by) / 2, 9.7)
            beam("wire", (ax + dx, ay, 10.55), mid, 0.05, 0.05, M["tire"], 3)
            beam("wire", mid, (bx + dx, by, 10.55), 0.05, 0.05, M["tire"], 3)

    # water tower on the horizon
    tx, ty = 46, 96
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
    for i, (x, y, r, h) in enumerate(((-70, 125, 45, 16), (0, 140, 60, 22), (72, 122, 40, 14))):
        rock("hill", (x, y, -2), (r, r * 0.45, h), M["leaf_b"], 400 + i)


def donut():
    """A donut shop behind right field whose rooftop sign leans over the fence."""
    deg = 27
    face = -polar(deg, 1.0)  # toward home
    side = Vector((-face.y, face.x, 0))
    fx, fy = fence(deg / 45)
    centre = Vector((fx, fy, 8.2)) + face * 0.7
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
