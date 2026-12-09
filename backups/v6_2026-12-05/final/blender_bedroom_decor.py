# Phase 3 detail pass for the Messy Bedroom (run: blender -b assets/RagdollJanitor.blend --python tools/blender_bedroom_decor.py)
# Builds collection "BedroomDecor": low-poly decor merged per group + colour, so Studio gets few MeshParts.
# Name = <Group>_<Label>_c<HEX>. Group "Static" stays put; "Bed"/"Desk"/"Chair"/"Nightstand" are welded to that furniture in Studio.
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix

random.seed(7)
COL = "BedroomDecor"
if COL in bpy.data.collections:
    c = bpy.data.collections[COL]
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)
else:
    c = bpy.data.collections.new(COL)
    bpy.context.scene.collection.children.link(c)

parts = {}  # (group, hex) -> list of bmesh-ready geometry (verts, faces)

def add(group, hexc, bm_build):
    parts.setdefault((group, hexc), []).append(bm_build)

def box(group, hexc, center, size, rot=(0, 0, 0)):
    def build(bm):
        m = Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X') @ Matrix.Diagonal((*size, 1))
        bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    add(group, hexc, build)

def cloth(group, hexc, center, sx, sy, nx, ny, amp, thick=0.12, rot=(0, 0, 0), hang=None):
    """Rumpled sheet: a grid with random height; hang=(edge_x, drop) folds one side down."""
    def build(bm):
        verts = []
        for j in range(ny + 1):
            row = []
            for i in range(nx + 1):
                u, v = i / nx, j / ny
                x, y = (u - 0.5) * sx, (v - 0.5) * sy
                z = random.uniform(-amp, amp) if 0 < i < nx and 0 < j < ny else random.uniform(-amp, amp) * 0.4
                if hang and i == nx:  # last column drops over the edge
                    x, z = x + 0.05, -hang + random.uniform(-0.2, 0.2)
                row.append(bm.verts.new((x, y, z)))
            verts.append(row)
        faces = []
        for j in range(ny):
            for i in range(nx):
                faces.append(bm.faces.new((verts[j][i], verts[j][i + 1], verts[j + 1][i + 1], verts[j + 1][i])))
        ext = bmesh.ops.extrude_face_region(bm, geom=faces)
        moved = [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]
        bmesh.ops.translate(bm, verts=moved, vec=(0, 0, -thick))
        allv = [v for row in verts for v in row] + moved
        m = Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
        bmesh.ops.transform(bm, matrix=m, verts=allv)
    add(group, hexc, build)

def flat_poly(group, hexc, pts, z, thick, rotz, at):
    """Flat clothing piece from a 2D outline."""
    def build(bm):
        vs = [bm.verts.new((p[0], p[1], 0)) for p in pts]
        f = bm.faces.new(vs)
        ext = bmesh.ops.extrude_face_region(bm, geom=[f])
        moved = [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]
        bmesh.ops.translate(bm, verts=moved, vec=(0, 0, thick))
        m = Matrix.Translation(Vector((at[0], at[1], z))) @ Matrix.Rotation(rotz, 4, 'Z')
        bmesh.ops.transform(bm, matrix=m, verts=vs + moved)
    add(group, hexc, build)

# ---------- Wallpaper: lighter vertical stripes + a chair rail, cut around openings ----------
STRIPE = "B4D6BC"
RAIL = "F4EBDD"
holes = {
    "back": [(6, 14, 4, 10), (-8.2, -3.8, 4.6, 10.4), (-19.5, -12.8, 0, 9.3)],   # window, poster A, wardrobe
    "front": [(3, 9, 4.5, 9.5), (11, 17, 4.5, 9.5), (-12.7, -7.3, 0, 9.2)],  # windows, door
    "left": [(-5.9, -2.1, 6.4, 9.6), (11.8, 16, 0, 9.3)],                     # poster B, wardrobe side
    "right": [],
}
def wall_strip(wall, a, z0, z1, width, hexc, depth=0.04):
    if z1 - z0 < 0.2:
        return
    zc, h = (z0 + z1) / 2, z1 - z0
    if wall == "back":
        box("Static", hexc, (a, 15.98, zc), (width, depth, h))
    elif wall == "front":
        box("Static", hexc, (a, -15.98, zc), (width, depth, h))
    elif wall == "left":
        box("Static", hexc, (-19.98, a, zc), (depth, width, h))
    else:
        box("Static", hexc, (19.98, a, zc), (depth, width, h))

def stripes(wall, lo, hi):
    a = lo + 1.0
    while a < hi - 0.5:
        segs = [(0.6, 12.0)]
        for (h0, h1, z0, z1) in holes[wall]:
            if h0 - 0.4 < a < h1 + 0.4:
                new = []
                for s0, s1 in segs:
                    if z1 <= s0 or z0 >= s1:
                        new.append((s0, s1))
                    else:
                        new.append((s0, z0)); new.append((z1, s1))
                segs = new
        for s0, s1 in segs:
            if s0 < 4.0 < s1:  # chair rail splits the stripe
                wall_strip(wall, a, s0, 3.85, 0.7, STRIPE); wall_strip(wall, a, 4.15, s1, 0.7, STRIPE)
            else:
                wall_strip(wall, a, s0, s1, 0.7, STRIPE)
        a += 2.0
stripes("back", -20, 20); stripes("front", -20, 20); stripes("left", -16, 16); stripes("right", -16, 16)
# chair rail (skips the door and wardrobe)
box("Static", RAIL, (3.6, 15.95, 4.0), (32.8, 0.12, 0.3))
box("Static", RAIL, (5.0, -15.95, 4.0), (30.0, 0.12, 0.3))
box("Static", RAIL, (-16.0, -15.95, 4.0), (7.6, 0.12, 0.3))
box("Static", RAIL, (-19.95, -2.0, 4.0), (0.12, 27.6, 0.3))
box("Static", RAIL, (19.95, 0.0, 4.0), (0.12, 32.0, 0.3))

# ---------- Windows: sills + curtains on the back window ----------
box("Static", "F4EBDD", (10, 15.5, 4.0), (8.6, 1.0, 0.25))
box("Static", "F4EBDD", (6, -15.5, 4.5), (6.4, 1.0, 0.25))
box("Static", "F4EBDD", (14, -15.5, 4.5), (6.4, 1.0, 0.25))
for side, x in (("L", 5.2), ("R", 14.8)):
    cloth("Static", "E5484D", (x, 15.55, 7.4), 1.6, 6.6, 2, 6, 0.15, thick=0.1, rot=(math.radians(90), 0, 0))
box("Static", "8B5A2B", (10, 15.6, 10.6), (11, 0.15, 0.15))  # curtain rod

# ---------- Floor mess: clothes, socks, papers ----------
# Phase 6: off. Loose clothes and paper sheets on the floor looked like trash you could pick up,
# so the floor now only holds real (grabbable) trash. Flip to True to bring them back.
FLOOR_MESS = False
if FLOOR_MESS:
    shirt = [(-1.1, -0.9), (1.1, -0.9), (1.1, 0.5), (1.9, 0.2), (2.2, 0.9), (1.0, 1.3), (-1.0, 1.3), (-2.2, 0.9), (-1.9, 0.2), (-1.1, 0.5)]
    pants = [(-0.9, 1.4), (0.9, 1.4), (1.0, -1.6), (0.25, -1.6), (0.0, 0.2), (-0.25, -1.6), (-1.0, -1.6)]
    flat_poly("Static", "E5484D", shirt, 0.02, 0.12, math.radians(25), (4.5, -5.0))
    flat_poly("Static", "FFC72C", shirt, 0.02, 0.12, math.radians(-60), (-13.0, 4.5))
    flat_poly("Static", "22345E", pants, 0.02, 0.14, math.radians(110), (7.0, 1.5))
    flat_poly("Static", "7A4FB5", pants, 0.02, 0.14, math.radians(-20), (15.5, -6.0))
    for (x, y, r, col) in ((-1.0, 6.5, 0.4, "FFFFFF"), (-0.2, 7.1, 1.9, "FFFFFF"), (9.0, -9.5, 0.9, "E5484D"), (17.0, 1.0, 2.6, "3DBE6A")):
        box("Static", col, (x, y, 0.15), (0.45, 1.1, 0.3), (0, 0, r))
        box("Static", col, (x + 0.45 * math.cos(r + 1.57), y + 0.45 * math.sin(r + 1.57), 0.15), (0.45, 0.5, 0.3), (0, 0, r))
    for i in range(9):
        x, y = random.uniform(-12, 2), random.uniform(2, 11)
        box("Static", "FFFFFF", (x, y, 0.02 + i * 0.004), (1.1, 1.5, 0.03), (0, 0, random.uniform(0, 3.14)))
else:
    for _ in range(9 * 3):  # use up the same random numbers, so the bed/chair cloth keeps its exact shape
        random.random()

# ---------- Wardrobe (static): handles, box on top, sleeve sticking out ----------
box("Static", "FFC72C", (-16.3, 11.8, 4.6), (0.15, 0.2, 1.2))
box("Static", "FFC72C", (-15.7, 11.8, 4.6), (0.15, 0.2, 1.2))
box("Static", "C08A55", (-16.6, 13.6, 9.6), (2.6, 2.0, 1.2), (0, 0, 0.15))
box("Static", "E5484D", (-15.95, 11.75, 2.2), (0.5, 0.3, 1.4), (0, 0.2, 0))  # sleeve caught in the doors

# ---------- Bed: rumpled duvet hanging off the side, skewed pillows, half-off sheet ----------
cloth("Bed", "3DBE6A", (12.4, 5.6, 3.35), 7.4, 7.2, 6, 6, 0.28, thick=0.25, rot=(0, 0, math.pi), hang=1.6)
box("Bed", "FFFFFF", (13.5, 10.7, 3.4), (2.6, 1.8, 0.7), (0.1, 0.0, 0.35))
box("Bed", "FFC72C", (10.4, 10.2, 3.45), (2.2, 1.6, 0.7), (-0.2, 0.15, -0.5))
cloth("Bed", "F4EBDD", (8.45, 4.0, 1.8), 2.6, 4.4, 2, 4, 0.1, thick=0.08, rot=(0, math.radians(90), 0))

# ---------- Desk: open drawer unit, laptop screen, papers, mug, lamp ----------
box("Desk", "A06A36", (-3.8, 12.5, 2.85), (2.6, 2.6, 1.1))          # drawer housing under the top
box("Desk", "C08A55", (-3.8, 10.9, 2.75), (2.3, 1.6, 0.8))           # drawer pulled out
box("Desk", "FFC72C", (-3.8, 10.05, 2.8), (0.8, 0.15, 0.2))          # handle
box("Desk", "22345E", (-6.0, 13.0, 4.65), (2.2, 0.15, 1.5), (math.radians(-15), 0, 0))  # laptop screen
box("Desk", "8FD3FF", (-6.0, 12.9, 4.65), (1.9, 0.05, 1.2), (math.radians(-15), 0, 0))
for i in range(4):
    box("Desk", "FFFFFF", (-8.3 + i * 0.2, 12.0 + i * 0.15, 3.82 + i * 0.03), (1.1, 1.5, 0.03), (0, 0, random.uniform(-0.6, 0.6)))
box("Desk", "E5484D", (-4.3, 12.9, 4.15), (0.55, 0.55, 0.7))           # mug
box("Desk", "FFFFFF", (-4.3, 12.9, 4.52), (0.45, 0.45, 0.05))

# ---------- Chair: hoodie over the back ----------
cloth("Chair", "7A4FB5", (-6.0, 8.3, 4.3), 2.6, 1.0, 3, 2, 0.12, thick=0.15, rot=(math.radians(90), 0, 0))

# ---------- Nightstand: drawer line + knob, book stack ----------
box("Nightstand", "8B5A2B", (17.0, 11.28, 1.8), (2.2, 0.05, 0.08))
box("Nightstand", "FFC72C", (17.0, 11.25, 1.3), (0.3, 0.15, 0.3))
box("Nightstand", "3E7CB1", (16.0, 12.5, 2.75), (0.9, 1.2, 0.3), (0, 0, 0.2))
box("Nightstand", "E5484D", (16.0, 12.5, 3.05), (0.8, 1.1, 0.3), (0, 0, -0.15))

# ---------- Build: one object per (group, colour) ----------
made = []
for (group, hexc), builders in parts.items():
    bm = bmesh.new()
    for b in builders:
        b(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(f"{group}_{hexc}")
    bm.to_mesh(me)
    bm.free()
    idx = sum(1 for k in made if k.startswith(group + "_"))
    ob = bpy.data.objects.new(f"{group}_Decor{idx}_c{hexc}", me)
    c.objects.link(ob)
    # origin at geometry centre so Studio pivots are sane
    centre = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
    me.transform(Matrix.Translation(-centre))
    ob.location = centre
    made.append(ob.name)

tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in c.objects)
print("DECOR", len(made), "objects", tris, "tris")

# export only the decor
bpy.ops.object.select_all(action='DESELECT')
for o in c.objects:
    o.select_set(True)
bpy.context.view_layer.objects.active = c.objects[0]
p = os.path.join(os.path.dirname(bpy.data.filepath), "BedroomDecor.fbx")
bpy.ops.export_scene.fbx(filepath=p, use_selection=True, object_types={'MESH'}, use_mesh_modifiers=True,
    apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y', bake_space_transform=True, add_leaf_bones=False, mesh_smooth_type='FACE')
bpy.ops.wm.save_mainfile()
print("EXPORTED", p)
