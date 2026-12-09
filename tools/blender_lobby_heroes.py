# Lobby hero structures (master quality overhaul): the Start-a-Shift dispatch terminal and the Janitor Supplies kiosk.
# Run: blender -b assets/RagdollJanitor.blend --python tools/blender_lobby_heroes.py
# Collection "LobbyHeroes" -> assets/LobbyHeroes.fbx. 1 m = 1 stud, Studio = (-bx, bz + 0.4, by) (lobby floor top is 0.4).
# Objects are merged per group + colour + material: <Group>_<n>_c<HEX>_m<Material>. Groups Studio treats specially:
#   Blink   -> terminal beacon (PointLight, blinks)      Arrow1..3 -> floor chevrons (lit in sequence)
#   Bulb    -> warm kiosk bulbs (one PointLight)           everything else is static decor (CanCollide off)
# The screen (MMScreen), the sign board (ShopSign) and the pad (MatchmakingPad) stay the existing Studio parts:
# this model only builds the housing, bezel recess and frame around them.
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix

random.seed(7)
TAU = math.pi * 2
COL = "LobbyHeroes"
if COL in bpy.data.collections:
    col = bpy.data.collections[COL]
    for o in list(col.objects):
        bpy.data.objects.remove(o, do_unlink=True)
else:
    col = bpy.data.collections.new(COL)
    bpy.context.scene.collection.children.link(col)


def M(center=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    return (Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y')
            @ Matrix.Rotation(rot[0], 4, 'X') @ Matrix.Diagonal((*scale, 1)))


groups = {}
FRAME = [Matrix.Identity(4)]  # current placement frame (terminal = world, kiosk = shop frame)


def add(group, hexc, mat, builder, bevel=0.0, smooth=False):
    key = (group, hexc, mat)
    g = groups.setdefault(key, {"b": [], "bevel": bevel, "smooth": smooth})
    g["b"].append((FRAME[0].copy(), builder))
    g["bevel"] = max(g["bevel"], bevel)


# ---------------- shape builders: fn(bm, frame) ----------------
def box(size, center=(0, 0, 0), rot=(0, 0, 0)):
    return lambda bm, F: bmesh.ops.create_cube(bm, size=1.0, matrix=F @ M(center, rot, size))


def cyl(r, h, seg=20, center=(0, 0, 0), rot=(0, 0, 0), r2=None):
    return lambda bm, F: bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r,
                                               radius2=r if r2 is None else r2, depth=h, matrix=F @ M(center, rot))


def sphere(r, center=(0, 0, 0), scale=(1, 1, 1), seg=14, rings=8):
    return lambda bm, F: bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r, matrix=F @ M(center, (0, 0, 0), scale))


def prism(pts, depth, center=(0, 0, 0), rot=(0, 0, 0)):
    """2D polygon (local XY) extruded along local Z by depth (centred)."""
    def b(bm, F):
        m = F @ M(center, rot)
        lo = [bm.verts.new(m @ Vector((x, y, -depth / 2))) for x, y in pts]
        hi = [bm.verts.new(m @ Vector((x, y, depth / 2))) for x, y in pts]
        n = len(pts)
        bm.faces.new(lo[::-1])
        bm.faces.new(hi)
        for i in range(n):
            bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]))
    return b


def torus(R, r, seg=24, sides=8, center=(0, 0, 0), rot=(0, 0, 0), arc=(0.0, TAU)):
    def b(bm, F):
        mat = F @ M(center, rot)
        full = abs(arc[1] - arc[0] - TAU) < 1e-6
        n = seg if full else seg + 1
        rings = []
        for i in range(n):
            a = arc[0] + (arc[1] - arc[0]) * i / seg
            rings.append([bm.verts.new(mat @ Vector(((R + r * math.cos(TAU * j / sides)) * math.cos(a),
                                                     (R + r * math.cos(TAU * j / sides)) * math.sin(a),
                                                     r * math.sin(TAU * j / sides)))) for j in range(sides)])
        for i in range(n if full else n - 1):
            a, c = rings[i], rings[(i + 1) % n]
            for j in range(sides):
                bm.faces.new((a[j], a[(j + 1) % sides], c[(j + 1) % sides], c[j]))
        if not full:
            bm.faces.new(rings[0][::-1])
            bm.faces.new(rings[-1])
    return b


def tube(points, r, sides=8):
    def b(bm, F):
        pts = [F @ Vector(p) for p in points]
        rings = []
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
            u = t.cross(ref).normalized()
            v = t.cross(u).normalized()
            rr = r[i] if isinstance(r, (list, tuple)) else r
            rings.append([bm.verts.new(p + (u * math.cos(TAU * j / sides) + v * math.sin(TAU * j / sides)) * rr) for j in range(sides)])
        for i in range(len(rings) - 1):
            a, c = rings[i], rings[i + 1]
            for j in range(sides):
                bm.faces.new((a[j], a[(j + 1) % sides], c[(j + 1) % sides], c[j]))
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
    return b


def bucket(r_bot, r_top, h, wall, center, seg=20):
    """Open-top tapered tub with wall thickness and a floor."""
    def b(bm, F):
        cx, cy, cz = center
        def ring(r, z):
            return [bm.verts.new(F @ Vector((cx + r * math.cos(TAU * i / seg), cy + r * math.sin(TAU * i / seg), cz + z))) for i in range(seg)]
        ob, ot = ring(r_bot, 0), ring(r_top, h)
        it, ib = ring(r_top - wall, h), ring(r_bot - wall, wall)
        for a, c in ((ob, ot), (ot, it), (it, ib)):
            for i in range(seg):
                bm.faces.new((a[i], a[(i + 1) % seg], c[(i + 1) % seg], c[i]))
        bm.faces.new(ob[::-1])
        bm.faces.new(ib)
    return b


def on(base_center, base_rot, local):
    """Point `local` placed in a rotated sub-frame (for things sitting on tilted panels)."""
    return tuple(M(base_center, base_rot) @ Vector(local))


def hazard_strip(group, length, height, center, rot=(0, 0, 0), depth=0.06, tile=0.55, cols=("FFC72C", "1B2A4E")):
    """Diagonal hazard stripes on a strip `length` x `height` (local XY), facing local +Z."""
    n = max(2, int(round(length / tile)))
    w = length / n
    s = height * 0.6  # slant
    for i in range(n):
        x0 = -length / 2 + i * w
        pts = [(x0, -height / 2), (x0 + w, -height / 2), (x0 + w + s, height / 2), (x0 + s, height / 2)]
        pts = [(min(max(x, -length / 2), length / 2), y) for x, y in pts]
        add("Hero", cols[i % 2], "SmoothPlastic", prism(pts, depth, center, rot))


# ======================================================================================
# 1) START-A-SHIFT DISPATCH TERMINAL  (world frame; pad centre (0, 15), screen faces -Y towards the lobby)
# ======================================================================================
FRAME[0] = Matrix.Identity(4)
NAVY, NAVY2, BLUE, CREAM, YEL, STEEL = "14213D", "23417A", "2F6DB5", "EFE6D2", "FFC72C", "7C8698"
TX, TY = 0.0, 15.0

# hazard border on the pad (pad 9 x 6, top at z 0.24) and inner navy deck plate
for y in (TY - 2.75, TY + 2.75):
    hazard_strip(None, 9.0, 0.5, (TX, y, 0.27))
for x in (TX - 4.25, TX + 4.25):
    hazard_strip(None, 5.0, 0.5, (x, TY, 0.27), (0, 0, math.pi / 2))
add("Hero", "2A3550", "DiamondPlate", box((7.9, 4.9, 0.06), (TX, TY, 0.27)))

# animated floor chevrons leading onto the pad (lit in sequence in Studio)
for i, y in enumerate((8.4, 9.9, 11.4)):
    pts = [(-1.5, -0.35), (0, 0.55), (1.5, -0.35), (1.5, 0.25), (0, 1.15), (-1.5, 0.25)]
    add(f"Arrow{i + 1}", "4BE08A", "Neon", prism(pts, 0.05, (TX, y - 0.4, 0.03)))
    add("Hero", NAVY, "SmoothPlastic", prism([(-1.75, -0.6), (0, 0.4), (1.75, -0.6), (1.75, 0.45), (0, 1.45), (-1.75, 0.45)], 0.03, (TX, y - 0.4, 0.015)))

# cabinet: plinth, bevelled blue body, cream side cheeks, hazard band
CY = TY + 2.6
add("Hero", NAVY, "Metal", box((4.0, 2.4, 0.4), (TX, CY, 0.44)), bevel=0.08)
add("Hero", BLUE, "SmoothPlastic", box((3.4, 1.9, 2.9), (TX, CY, 2.09)), bevel=0.14)
for x in (TX - 1.78, TX + 1.78):
    add("Hero", CREAM, "SmoothPlastic", box((0.22, 2.1, 3.1), (x, CY, 2.09)), bevel=0.08)
hazard_strip(None, 3.3, 0.45, (TX, CY - 0.98, 1.0), (math.pi / 2, 0, 0))
# vent slots and an access panel with screws on the front
for i in range(5):
    add("Hero", NAVY, "SmoothPlastic", box((1.6, 0.06, 0.08), (TX, CY - 0.97, 1.6 + i * 0.18)))
add("Hero", NAVY2, "SmoothPlastic", box((2.4, 0.06, 1.0), (TX, CY - 0.97, 2.75)), bevel=0.05)
for sx in (-1.05, 1.05):
    for sz in (2.35, 3.15):
        add("Hero", STEEL, "Metal", cyl(0.06, 0.06, 8, (TX + sx, CY - 1.0, sz), (math.pi / 2, 0, 0)))

# sloped control desk with chunky buttons and a lever
DESK, DROT = (TX, CY - 0.55, 3.75), (math.radians(28), 0, 0)
add("Hero", CREAM, "SmoothPlastic", box((3.9, 1.7, 0.34), DESK, DROT), bevel=0.1)
add("Hero", NAVY, "SmoothPlastic", box((3.5, 1.3, 0.05), on(DESK, DROT, (0, 0, 0.18)), DROT))
for bx, colr, r in ((-1.2, "E5484D", 0.24), (-0.45, "3DBE6A", 0.2), (0.25, YEL, 0.2), (0.25, "3DBE6A", 0.14)):
    by = 0.15 if r != 0.14 else -0.35
    add("Hero", STEEL, "Metal", cyl(r + 0.06, 0.08, 16, on(DESK, DROT, (bx, by, 0.22)), DROT))
    add("Hero", colr, "SmoothPlastic", cyl(r, 0.16, 16, on(DESK, DROT, (bx, by, 0.32)), DROT), bevel=0.04)
add("Hero", STEEL, "Metal", cyl(0.05, 0.6, 8, on(DESK, DROT, (1.15, 0.0, 0.5)), DROT))      # lever
add("Hero", "E5484D", "SmoothPlastic", sphere(0.14, on(DESK, DROT, (1.15, 0.0, 0.82))))
add("Hero", NAVY, "SmoothPlastic", box((0.5, 0.3, 0.1), on(DESK, DROT, (1.15, 0.0, 0.22)), DROT), bevel=0.03)

# neck between cabinet and monitor
add("Hero", STEEL, "Metal", box((1.0, 0.7, 2.4), (TX, CY + 0.35, 4.6)), bevel=0.1)
add("Hero", NAVY, "SmoothPlastic", box((1.2, 0.9, 0.25), (TX, CY + 0.35, 5.55)), bevel=0.06)

# monitor: thick bevelled housing tilted back 12 deg, bezel frame in front of a recessed screen
MC, MROT = Vector((TX, TY + 2.45, 6.8)), (math.radians(-12), 0, 0)
def mon(local):
    return on(tuple(MC), MROT, local)
add("Hero", NAVY, "SmoothPlastic", box((8.0, 0.8, 4.9), mon((0, 0.32, 0)), MROT), bevel=0.22)          # back shell
add("Hero", NAVY2, "SmoothPlastic", box((7.4, 0.5, 0.45), mon((0, -0.25, 2.2)), MROT), bevel=0.12)     # bezel top
add("Hero", NAVY2, "SmoothPlastic", box((7.4, 0.5, 0.75), mon((0, -0.25, -2.05)), MROT), bevel=0.12)   # bezel bottom
for sx in (-3.45, 3.45):
    add("Hero", NAVY2, "SmoothPlastic", box((0.5, 0.5, 4.9), mon((sx, -0.25, 0)), MROT), bevel=0.12)  # bezel sides
add("Hero", "0B1224", "SmoothPlastic", box((6.9, 0.06, 3.9), mon((0, 0.0, 0.1)), MROT))              # dark recess back
hazard_strip(None, 6.6, 0.32, mon((0, -0.51, -2.1)), (math.pi / 2 + MROT[0], 0, 0), depth=0.03, tile=0.45)
# corner bolts on the bezel
for sx in (-3.45, 3.45):
    for sz in (2.2, -2.15):
        add("Hero", STEEL, "Metal", cyl(0.1, 0.08, 10, mon((sx, -0.52, sz)), (math.pi / 2 + MROT[0], 0, 0)))
# side handles
for sx in (-4.15, 4.15):
    add("Hero", STEEL, "Metal", tube([mon((sx * 0.985, 0.2, 1.3)), mon((sx * 1.04, 0.2, 1.2)), mon((sx * 1.04, 0.2, -1.2)), mon((sx * 0.985, 0.2, -1.3))], 0.09))
# beacon on top + antenna
TOP = mon((2.9, 0.3, 2.45))
add("Hero", STEEL, "Metal", cyl(0.42, 0.25, 16, (TOP[0], TOP[1], TOP[2] + 0.12)), bevel=0.04)
add("Blink", "FF8A1F", "Neon", cyl(0.32, 0.45, 16, (TOP[0], TOP[1], TOP[2] + 0.47)))
add("Blink", "FF8A1F", "Neon", sphere(0.32, (TOP[0], TOP[1], TOP[2] + 0.7), (1, 1, 0.7)))
for k in range(3):
    a = k * TAU / 3
    add("Hero", STEEL, "Metal", tube([(TOP[0] + 0.4 * math.cos(a), TOP[1] + 0.4 * math.sin(a), TOP[2] + 0.25),
                                      (TOP[0] + 0.38 * math.cos(a), TOP[1] + 0.38 * math.sin(a), TOP[2] + 1.0)], 0.035, 6))
add("Hero", STEEL, "Metal", torus(0.38, 0.035, 18, 6, (TOP[0], TOP[1], TOP[2] + 1.0)))
ANT = mon((-3.1, 0.4, 2.45))
add("Hero", STEEL, "Metal", cyl(0.05, 1.6, 8, (ANT[0], ANT[1], ANT[2] + 0.8)))
add("Hero", "E5484D", "SmoothPlastic", sphere(0.12, (ANT[0], ANT[1], ANT[2] + 1.65)))
# cable from the cabinet to the back wall
add("Hero", "1B1F2A", "SmoothPlastic", tube([(TX + 1.2, CY + 0.95, 0.5), (TX + 1.4, CY + 1.6, 0.15), (TX + 2.5, CY + 2.6, 0.12), (TX + 3.2, 23.8, 0.12), (TX + 3.2, 23.85, 2.0)], 0.12, 8))
# bollards with navy bands
for x in (TX - 4.6, TX + 4.6):
    for y in (TY - 3.3, TY + 3.3):
        add("Hero", YEL, "SmoothPlastic", cyl(0.36, 1.5, 16, (x, y, 0.75)), bevel=0.05)
        add("Hero", NAVY, "SmoothPlastic", cyl(0.375, 0.22, 16, (x, y, 1.05)))
        add("Hero", YEL, "SmoothPlastic", sphere(0.36, (x, y, 1.5), (1, 1, 0.5)))


# ======================================================================================
# 2) JANITOR SUPPLIES KIOSK  (shop frame: origin at the counter centre, front -Y, then turned +90 deg to Studio x 26.4, z 9)
# ======================================================================================
FRAME[0] = Matrix.Translation(Vector((-26.4, 9.0, 0))) @ Matrix.Rotation(math.radians(90), 4, 'Z')
WOOD, WOOD2, RED, WHITE = "C98A4B", "9C6434", "E5484D", "F7F1E3"

# counter (footprint matches the Studio collider: 8 x 3, top at 3.725)
add("Hero", NAVY, "SmoothPlastic", box((7.8, 2.8, 0.4), (0, 0.05, 0.2)), bevel=0.06)               # kick plate
add("Hero", WOOD, "Wood", box((7.6, 2.6, 3.0), (0, 0.05, 1.9)), bevel=0.06)
for i in range(7):                                                                                  # front slats
    add("Hero", WOOD2, "Wood", box((0.9, 0.12, 2.5), (-3.15 + i * 1.05, -1.3, 1.9)), bevel=0.04)
add("Hero", BLUE, "SmoothPlastic", box((7.7, 0.16, 0.42), (0, -1.36, 3.0)), bevel=0.05)            # blue band
add("Hero", CREAM, "SmoothPlastic", box((8.4, 3.4, 0.35), (0, 0.0, 3.55)), bevel=0.1)              # top slab
add("Hero", NAVY, "SmoothPlastic", box((8.5, 3.5, 0.08), (0, 0.0, 3.36)))                          # trim line
# round badge on the front (mop + bucket pictogram)
add("Hero", NAVY, "SmoothPlastic", cyl(0.95, 0.14, 28, (0, -1.42, 1.75), (math.pi / 2, 0, 0)), bevel=0.04)
add("Hero", YEL, "SmoothPlastic", cyl(0.8, 0.16, 28, (0, -1.44, 1.75), (math.pi / 2, 0, 0)))
add("Hero", BLUE, "SmoothPlastic", prism([(-0.32, -0.35), (0.32, -0.35), (0.4, 0.15), (-0.4, 0.15)], 0.06, (0.15, -1.53, 1.6), (math.pi / 2, 0, 0)))
add("Hero", NAVY, "SmoothPlastic", box((0.08, 0.06, 1.0), (-0.3, -1.53, 1.85), (0, math.radians(20), 0)))
# cash register
add("Hero", "5C6B85", "Metal", box((1.8, 1.4, 0.8), (2.5, 0.2, 4.12)), bevel=0.1)
add("Hero", NAVY, "SmoothPlastic", box((1.5, 0.2, 0.9), (2.5, 0.55, 4.85), (math.radians(-18), 0, 0)), bevel=0.06)
add("Hero", "4BE08A", "Neon", box((1.2, 0.05, 0.55), (2.5, 0.43, 4.9), (math.radians(-18), 0, 0)))
for i in range(3):
    for j in range(3):
        add("Hero", CREAM, "SmoothPlastic", box((0.22, 0.22, 0.08), (2.1 + i * 0.3, -0.25 + j * 0.25, 4.55)), bevel=0.02)
add("Hero", YEL, "SmoothPlastic", box((1.4, 0.15, 0.35), (2.5, -0.55, 3.95)), bevel=0.04)
# spray bottles and sponges on the counter
for k, (x, c) in enumerate(((-2.9, "3DBE6A"), (-2.3, BLUE), (-1.7, "E5484D"))):
    add("Hero", c, "SmoothPlastic", cyl(0.22, 0.75, 14, (x, -0.2, 4.1), r2=0.18), bevel=0.03)
    add("Hero", WHITE, "SmoothPlastic", cyl(0.1, 0.18, 10, (x, -0.2, 4.56)))
    add("Hero", NAVY, "SmoothPlastic", box((0.16, 0.38, 0.2), (x, -0.32, 4.72)), bevel=0.03)
    add("Hero", NAVY, "SmoothPlastic", box((0.08, 0.08, 0.28), (x, -0.42, 4.5), (math.radians(20), 0, 0)))
for j in range(3):
    add("Hero", YEL if j % 2 == 0 else "3DBE6A", "Fabric", box((0.8, 0.55, 0.28), (-0.6 + j * 0.06, 0.6, 3.87 + j * 0.28), (0, 0, j * 0.15)), bevel=0.06)

# back wall with navy frame, shelves on brackets and supplies
add("Hero", CREAM, "SmoothPlastic", box((11.0, 0.4, 9.0), (0, 5.2, 4.5)), bevel=0.06)
add("Hero", NAVY, "SmoothPlastic", box((11.3, 0.3, 0.4), (0, 5.05, 9.0)), bevel=0.05)
add("Hero", NAVY, "SmoothPlastic", box((11.3, 0.3, 0.4), (0, 5.05, 0.2)), bevel=0.05)
for z in (1.3, 3.9, 6.5):
    add("Hero", WOOD, "Wood", box((10.2, 1.1, 0.22), (0, 4.55, z)), bevel=0.05)
    add("Hero", NAVY2, "SmoothPlastic", box((10.3, 0.08, 0.3), (0, 3.99, z)), bevel=0.02)
    for x in (-4.4, 0, 4.4):
        add("Hero", STEEL, "Metal", prism([(0, 0), (0.9, 0), (0, -0.7)], 0.12, (x, 4.95, z - 0.11), (math.pi / 2, 0, -math.pi / 2)))
    xs = -4.6
    while xs < 4.6:
        kind = random.choice(["bottle", "bottle", "bucket", "jug", "rolls"])
        c = random.choice(["3DBE6A", BLUE, "E5484D", YEL, "9B5DE5"])
        base = z + 0.11
        if kind == "bottle":
            add("Hero", c, "SmoothPlastic", cyl(0.25, 0.9, 12, (xs, 4.55, base + 0.45)), bevel=0.04)
            add("Hero", c, "SmoothPlastic", cyl(0.12, 0.3, 10, (xs, 4.55, base + 1.05), r2=0.09))
            add("Hero", WHITE, "SmoothPlastic", cyl(0.11, 0.14, 10, (xs, 4.55, base + 1.27)))
            add("Hero", WHITE, "SmoothPlastic", box((0.36, 0.05, 0.35), (xs, 4.29, base + 0.45)))
            xs += 0.75
        elif kind == "bucket":
            add("Hero", c, "SmoothPlastic", bucket(0.38, 0.5, 0.9, 0.06, (xs + 0.15, 4.55, base)))
            add("Hero", STEEL, "Metal", torus(0.48, 0.03, 16, 6, (xs + 0.15, 4.55, base + 0.9), (math.pi / 2, 0, 0), (0, math.pi)))
            xs += 1.25
        elif kind == "jug":
            add("Hero", c, "SmoothPlastic", box((0.6, 0.45, 0.9), (xs + 0.05, 4.55, base + 0.45)), bevel=0.1)
            add("Hero", WHITE, "SmoothPlastic", cyl(0.12, 0.2, 10, (xs - 0.1, 4.55, base + 1.0)))
            xs += 0.85
        else:
            for k in range(3):
                add("Hero", WHITE, "Fabric", cyl(0.22, 0.45, 12, (xs + k * 0.44, 4.55, base + 0.23), (0, math.pi / 2, 0)), bevel=0.03)
            xs += 1.4

# posts and the striped awning with real thickness and a scalloped valance
for x in (-5.4, 5.4):
    for y in (-1.9, 5.0):
        add("Hero", YEL, "Metal", cyl(0.24, 10.2, 16, (x, y, 5.1)), bevel=0.04)
        add("Hero", NAVY, "SmoothPlastic", cyl(0.34, 0.4, 16, (x, y, 0.2)), bevel=0.05)
add("Hero", NAVY, "SmoothPlastic", box((11.2, 0.4, 0.45), (0, -1.9, 9.1)), bevel=0.08)            # front beam
A_FRONT, A_BACK = (-2.9, 9.55), (5.3, 10.9)
ang = math.atan2(A_BACK[1] - A_FRONT[1], A_BACK[0] - A_FRONT[0])
alen = math.hypot(A_BACK[0] - A_FRONT[0], A_BACK[1] - A_FRONT[1])
mid = ((A_FRONT[0] + A_BACK[0]) / 2, (A_FRONT[1] + A_BACK[1]) / 2)
NS = 6
sw = 12.0 / NS
for i in range(NS):
    x = -6.0 + sw * (i + 0.5)
    c = RED if i % 2 == 0 else WHITE
    add("Hero", c, "Fabric", box((sw, alen, 0.32), (x, mid[0], mid[1]), (ang, 0, 0)), bevel=0.06)
    # valance flap + half-round scallop under it
    add("Hero", c, "Fabric", box((sw, 0.14, 0.7), (x, A_FRONT[0] - 0.05, A_FRONT[1] - 0.45)), bevel=0.03)
    semi = [(sw / 2 * math.cos(math.pi + math.pi * k / 10), sw / 2 * 0.45 * math.sin(math.pi + math.pi * k / 10)) for k in range(11)]
    add("Hero", c, "Fabric", prism(semi, 0.14, (x, A_FRONT[0] - 0.05, A_FRONT[1] - 0.8), (math.pi / 2, 0, 0)))
add("Hero", NAVY, "SmoothPlastic", box((12.2, 0.5, 0.36), (0, A_FRONT[0] - 0.1, A_FRONT[1] + 0.05)), bevel=0.08)  # awning lip
# warm bulbs along the valance
for i in range(9):
    x = -4.8 + i * 1.2
    add("Hero", NAVY, "SmoothPlastic", cyl(0.06, 0.25, 6, (x, A_FRONT[0] + 0.25, A_FRONT[1] - 0.25)))
    add("Bulb", "FFE3A3", "Neon", sphere(0.17, (x, A_FRONT[0] + 0.25, A_FRONT[1] - 0.5)))

# sign frame (the ShopSign part in Studio: 10 x 2.2 board at ly -1.9, z 12) + braces down to the awning
add("Hero", YEL, "SmoothPlastic", box((10.7, 0.5, 0.35), (0, -1.75, 13.28)), bevel=0.1)
add("Hero", YEL, "SmoothPlastic", box((10.7, 0.5, 0.35), (0, -1.75, 10.72)), bevel=0.1)
for x in (-5.2, 5.2):
    add("Hero", YEL, "SmoothPlastic", box((0.35, 0.5, 2.9), (x, -1.75, 12.0)), bevel=0.1)
add("Hero", NAVY, "SmoothPlastic", box((10.4, 0.3, 2.6), (0, -1.55, 12.0)), bevel=0.05)
for x in (-3.5, 3.5):
    add("Hero", STEEL, "Metal", box((0.25, 0.25, 1.4), (x, -1.4, 10.1), (math.radians(-12), 0, 0)))
for x in (-4.7, -1.6, 1.6, 4.7):
    add("Hero", STEEL, "Metal", cyl(0.1, 0.1, 8, (x, -2.02, 13.28), (math.pi / 2, 0, 0)))

# hanging mops on a side rail (right post side), heads down
add("Hero", STEEL, "Metal", cyl(0.07, 4.2, 8, (5.85, 1.6, 8.3), (math.pi / 2, 0, 0)))
for k, y in enumerate((0.2, 1.6, 3.0)):
    add("Hero", STEEL, "Metal", torus(0.12, 0.03, 10, 6, (5.85, y, 8.2), (0, math.pi / 2, 0)))
    add("Hero", WOOD, "Wood", cyl(0.07, 4.0, 8, (5.85, y, 6.1)))
    add("Hero", STEEL, "Metal", cyl(0.14, 0.35, 10, (5.85, y, 4.0)))
    head = "9B5DE5" if k == 1 else WHITE
    for s in range(10):
        a = TAU * s / 10
        top = (5.85 + 0.12 * math.cos(a), y + 0.12 * math.sin(a), 3.85)
        bot = (5.85 + 0.38 * math.cos(a + 0.2), y + 0.38 * math.sin(a + 0.2), 2.2 + 0.1 * math.sin(s * 2.1))
        add("Hero", head, "Fabric", tube([top, ((top[0] + bot[0]) / 2, (top[1] + bot[1]) / 2, 3.1), bot], [0.07, 0.08, 0.06], 5))
# stacked buckets and a bottle crate on the left side
for k, c in enumerate(("2F6DB5", YEL, "3DBE6A")):
    add("Hero", c, "SmoothPlastic", bucket(0.55, 0.72, 1.0, 0.06, (-6.3, 0.5, k * 0.42)))
add("Hero", STEEL, "Metal", torus(0.7, 0.035, 18, 6, (-6.3, 0.5, 1.84), (math.pi / 2, 0, 0), (0, math.pi)))
add("Hero", WOOD2, "Wood", box((1.4, 1.4, 0.9), (-6.4, 2.4, 0.45)), bevel=0.05)
for i in range(2):
    for j in range(2):
        add("Hero", random.choice(["3DBE6A", BLUE, "E5484D"]), "SmoothPlastic", cyl(0.22, 0.9, 10, (-6.7 + i * 0.6, 2.1 + j * 0.6, 1.3)), bevel=0.03)
# wet-floor style A-board next to the kiosk
add("Hero", YEL, "SmoothPlastic", box((1.4, 0.12, 2.0), (-6.4, -2.4, 1.0), (math.radians(12), 0, 0)), bevel=0.05)
add("Hero", YEL, "SmoothPlastic", box((1.4, 0.12, 2.0), (-6.4, -1.6, 1.0), (math.radians(-12), 0, 0)), bevel=0.05)
add("Hero", NAVY, "SmoothPlastic", box((1.0, 0.04, 0.12), (-6.4, -2.53, 1.35), (math.radians(12), 0, 0)))
add("Hero", NAVY, "SmoothPlastic", box((1.0, 0.04, 0.12), (-6.4, -2.48, 1.0), (math.radians(12), 0, 0)))


# ---------------- build, merge, export ----------------
made = []
count = {}
for (group, hexc, mat), g in groups.items():
    bm = bmesh.new()
    for F, b in g["b"]:
        b(bm, F)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = g["smooth"]
    n = count.get(group, 0)
    count[group] = n + 1
    nm = f"{group}_{n}_c{hexc}_m{mat}"
    me = bpy.data.meshes.new(nm)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(nm, me)
    col.objects.link(ob)
    centre = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
    me.transform(Matrix.Translation(-centre))
    ob.location = centre
    if g["bevel"] > 0:
        m = ob.modifiers.new("Bevel", 'BEVEL')
        m.width = g["bevel"]
        m.segments = 2
        m.limit_method = 'ANGLE'
        m.angle_limit = math.radians(40)
        m.harden_normals = False
    made.append(ob)
# origin marker at Blender (0, 0, 0) so Studio can place the whole model exactly
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=0.05)
me = bpy.data.meshes.new("Hero_Origin")
bm.to_mesh(me)
bm.free()
oo = bpy.data.objects.new("Hero_Origin", me)
col.objects.link(oo)
made.append(oo)

dg = bpy.context.evaluated_depsgraph_get()
tris = 0
for o in made:
    ev = o.evaluated_get(dg)
    tris += sum(len(p.vertices) - 2 for p in ev.to_mesh().polygons)
    ev.to_mesh_clear()
print("HEROES", len(made), "objects", tris, "tris")
bpy.ops.object.select_all(action='DESELECT')
for o in made:
    o.select_set(True)
bpy.context.view_layer.objects.active = made[0]
p = os.path.join(os.path.dirname(bpy.data.filepath), "LobbyHeroes.fbx")
bpy.ops.export_scene.fbx(filepath=p, use_selection=True, object_types={'MESH'}, use_mesh_modifiers=True,
    apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y', bake_space_transform=True, add_leaf_bones=False,
    mesh_smooth_type='FACE')
bpy.ops.wm.save_mainfile()
print("EXPORTED", p)
