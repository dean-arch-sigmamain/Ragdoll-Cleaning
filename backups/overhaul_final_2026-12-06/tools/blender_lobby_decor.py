# Phase 3 lobby detail (run: blender -b assets/RagdollJanitor.blend --python tools/blender_lobby_decor.py)
# Collection "LobbyDecor", merged per group + colour. Groups that Studio treats specially:
#   ShopSign / MMScreen  -> get a SurfaceGui with text in Studio
#   MMPad                -> matchmaking ProximityPrompt
#   Lamp                 -> PointLight with NightLight attribute
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix

random.seed(11)
COL = "LobbyDecor"
if COL in bpy.data.collections:
    c = bpy.data.collections[COL]
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)
else:
    c = bpy.data.collections.new(COL)
    bpy.context.scene.collection.children.link(c)

parts = {}
def box(group, hexc, center, size, rot=(0, 0, 0)):
    def build(bm):
        m = Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X') @ Matrix.Diagonal((*size, 1))
        bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    parts.setdefault((group, hexc), []).append(build)

def cyl(group, hexc, center, r, h, seg=8):
    def build(bm):
        bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=h, matrix=Matrix.Translation(Vector(center)))
    parts.setdefault((group, hexc), []).append(build)

NAVY_PANEL = "1E2F5C"
# ---------- Industrial wall panels with bolts (cut around door, map board, shelves, windows) ----------
def panels(wall, lo, hi, holes):
    a = lo + 3.5
    while a < hi - 3:
        for z in (4.5, 10.5):
            if any(h0 - 3 < a < h1 + 3 and z0 - 2.6 < z < z1 + 2.6 for (h0, h1, z0, z1) in holes):
                continue
            if wall == "back":
                box("Static", NAVY_PANEL, (a, 23.96, z), (5.6, 0.08, 5.2))
            elif wall == "left":
                box("Static", NAVY_PANEL, (-31.96, a, z), (0.08, 5.6, 5.2))
            elif wall == "right":
                box("Static", NAVY_PANEL, (31.96, a, z), (0.08, 5.6, 5.2))
            else:
                box("Static", NAVY_PANEL, (a, -23.96, z), (5.6, 0.08, 5.2))
        a += 6.4
panels("back", -32, 32, [(-5, 5, 0, 13.3), (-28.5, -11.5, 2.5, 11.5), (14.5, 29.5, 0, 9)])
panels("left", -24, 24, [(-12.2, -3.8, 0, 7)])
panels("right", -24, 24, [])
panels("front", -32, 32, [(-5, 5, 0, 12), (-47.5, 3.5, 5, 11)])
# a bolted beam along the top of every wall
box("Static", "6E7686", (0, 23.9, 14.2), (64, 0.3, 0.5))
box("Static", "6E7686", (0, -23.9, 14.2), (64, 0.3, 0.5))
box("Static", "6E7686", (-31.9, 0, 14.2), (0.3, 48, 0.5))
box("Static", "6E7686", (31.9, 0, 14.2), (0.3, 48, 0.5))

# ---------- Cage wall lamps (Studio adds the PointLights) ----------
for (x, y, rz) in ((-31.6, -16, 0), (-31.6, 14, 0), (31.6, -16, 0), (31.6, 14, 0), (-12, 23.6, 1), (12, 23.6, 1), (-12, -23.6, 1), (12, -23.6, 1)):
    sx, sy = (0.8, 1.4) if rz == 0 else (1.4, 0.8)
    box("Lamp", "FFF4D6", (x, y, 12.0), (sx, sy, 0.9))
    box("Static", "14213D", (x, y, 12.0), (sx + 0.2, sy + 0.2, 0.15))

# The supplies kiosk and the shift terminal moved to tools/blender_lobby_heroes.py (overhaul, 2026-12-06).
# Set LEGACY_HEROES = True to build the old primitive versions again.
LEGACY_HEROES = False
if LEGACY_HEROES:
    # ---------- Janitor Supplies store (group "Shop") ----------
    # Built in its own local frame around the counter (SX, SY), front towards -Y, then turned +90 deg
    # and moved to the right-hand wall (Studio x 26.4, z 9) so the front faces the middle of the lobby.
    SX, SY = -20, -2
    SHOP_AT, SHOP_ROT = (-26.4, 9.0), math.radians(90)
    def shop_xf(center, rot=(0, 0, 0)):
        lx, ly = center[0] - SX, center[1] - SY
        c, s_ = math.cos(SHOP_ROT), math.sin(SHOP_ROT)
        return (SHOP_AT[0] + lx * c - ly * s_, SHOP_AT[1] + lx * s_ + ly * c, center[2]), (rot[0], rot[1], rot[2] + SHOP_ROT)
    def sbox(group, hexc, center, size, rot=(0, 0, 0)):
        p, r = shop_xf(center, rot)
        box("Shop" if group == "Static" else group, hexc, p, size, r)
    sbox("Static", "8A93A6", (SX, SY + 5.2, 4.5), (11, 0.4, 9))                     # back wall of the stall
    for z in (1.2, 4.0, 6.8):                                                       # shelves full of supplies
        sbox("Static", "C08A55", (SX, SY + 4.5, z), (10, 1.2, 0.25))
        for i in range(6):
            col = random.choice(["3DBE6A", "E5484D", "3E7CB1", "FFC72C"])
            sbox("Static", col, (SX - 4.2 + i * 1.7, SY + 4.5, z + 0.75), (0.7, 0.7, 1.25))
    for x in (SX - 5.4, SX + 5.4):                                                 # stall posts
        sbox("Static", "FFC72C", (x, SY - 1.9, 5.0), (0.4, 0.4, 10))
        sbox("Static", "FFC72C", (x, SY + 5.0, 5.0), (0.4, 0.4, 10))
    for i in range(6):                                                              # striped awning
        col = "E5484D" if i % 2 == 0 else "FFFFFF"
        sbox("Static", col, (SX - 5.0 + i * 2.0, SY - 0.6, 10.5), (2.0, 3.2, 0.25), (math.radians(18), 0, 0))  # slopes down towards the front
    sbox("ShopSign", "14213D", (SX, SY - 1.9, 12.0), (10.0, 0.4, 2.2))              # SHOP sign board
    sbox("Static", "FFC72C", (SX, SY - 1.85, 12.0), (10.6, 0.3, 2.7))
    # cash register on the counter
    sbox("Static", "6E7686", (SX + 2.4, SY, 4.2), (1.8, 1.4, 0.9))
    sbox("Static", "14213D", (SX + 2.4, SY + 0.3, 5.0), (1.4, 0.15, 0.8), (math.radians(20), 0, 0))
    sbox("Static", "3DBE6A", (SX + 2.4, SY + 0.23, 5.0), (1.1, 0.05, 0.5), (math.radians(20), 0, 0))
    sbox("Static", "FFC72C", (SX + 2.4, SY - 0.5, 3.8), (1.4, 0.4, 0.15))           # cash drawer
    # boxes next to the counter
    for (x, y, s) in ((SX - 6.3, SY - 1, 1.6), (SX - 6.0, SY + 0.8, 1.3), (SX - 6.2, SY, 1.0)):
        sbox("Static", "C08A55", (x, y, s / 2 if s > 1.2 else 1.6 + s / 2), (s, s, s), (0, 0, random.uniform(-0.3, 0.3)))

    # ---------- Matchmaking terminal: pad + screen in front of the shift door ----------
    MX, MY = 0, 15
    box("MMPad", "3DBE6A", (MX, MY, 0.12), (9, 6, 0.24))
    box("Static", "14213D", (MX, MY, 0.14), (8, 5, 0.25))
    box("Static", "6E7686", (MX, MY + 2.6, 2.5), (0.6, 0.6, 5))                    # screen post
    box("Static", "14213D", (MX, MY + 2.6, 6.4), (7.6, 0.6, 4.4))                  # screen housing
    box("MMScreen", "22345E", (MX, MY + 2.25, 6.4), (7.0, 0.1, 3.8))               # screen face (SurfaceGui)
    for x in (MX - 4.6, MX + 4.6):                                                  # hazard bollards
        for y in (MY - 3.2, MY + 3.2):
            cyl("Static", "FFC72C", (x, y, 0.8), 0.35, 1.6)

# ---------- Cleaning props around the room ----------
for (x, y) in ((-27, 18), (6, -18), (-10, 6)):
    cyl("Static", "3E7CB1", (x, y, 0.8), 1.0, 1.6, 10)                            # mop bucket
    cyl("Static", "FFC72C", (x, y, 1.65), 1.05, 0.12, 10)
    box("Static", "C08A55", (x + 0.3, y, 3.2), (0.18, 0.18, 4.6), (0, 0.25, 0))  # mop stick
for (x, y) in ((-3, -20), (3, -20), (25, 8)):
    cyl("Static", "FF7A1A", (x, y, 1.0), 0.6, 2.0, 8)                             # cones
    box("Static", "FF7A1A", (x, y, 0.08), (1.6, 1.6, 0.16))
for (x, y, z) in ((30, 18, 0.8), (30, 18, 2.4), (28.3, 18.2, 0.8)):
    box("Static", "C08A55", (x, y, z), (1.6, 1.6, 1.6), (0, 0, random.uniform(-0.2, 0.2)))

made = []
for (group, hexc), builders in parts.items():
    bm = bmesh.new()
    for b in builders:
        b(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(f"L_{group}_{hexc}")
    bm.to_mesh(me)
    bm.free()
    idx = sum(1 for k in made if k.startswith(group + "_"))
    ob = bpy.data.objects.new(f"{group}_Decor{idx}_c{hexc}", me)
    c.objects.link(ob)
    centre = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
    me.transform(Matrix.Translation(-centre))
    ob.location = centre
    made.append(ob.name)
tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in c.objects)
print("DECOR", len(made), "objects", tris, "tris")
bpy.ops.object.select_all(action='DESELECT')
for o in c.objects:
    o.select_set(True)
bpy.context.view_layer.objects.active = c.objects[0]
p = os.path.join(os.path.dirname(bpy.data.filepath), "LobbyDecor.fbx")
bpy.ops.export_scene.fbx(filepath=p, use_selection=True, object_types={'MESH'}, use_mesh_modifiers=True,
    apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y', bake_space_transform=True, add_leaf_bones=False, mesh_smooth_type='FACE')
bpy.ops.wm.save_mainfile()
print("EXPORTED", p)
