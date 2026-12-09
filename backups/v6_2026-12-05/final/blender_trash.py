# Phase 6 floor-trash set (run: blender -b assets/RagdollJanitor.blend --python tools/blender_trash.py)
# Builds collection "TrashV6": one small low-poly model per trash type, each made of a few single-colour
# parts named T_<Item>_<Part>_c<HEX> (Studio welds them to T_<Item>_Body and recolours from the suffix).
# 1 Blender metre = 1 stud. Items stand in a row along X, 3 m apart. No clothing on purpose: only things
# that read as rubbish at a glance.
import bpy, bmesh, math, random, os
from mathutils import Vector, Matrix

random.seed(61)
COL = "TrashV6"
if COL in bpy.data.collections:
    c = bpy.data.collections[COL]
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)
else:
    c = bpy.data.collections.new(COL)
    bpy.context.scene.collection.children.link(c)

made = []
slot = [0]

def obj(item, part, hexc, build):
    bm = bmesh.new()
    build(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(f"{item}_{part}")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(f"T_{item}_{part}_c{hexc}", me)
    c.objects.link(ob)
    centre = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
    me.transform(Matrix.Translation(-centre))
    ob.location = centre + Vector((slot[0] * 3.0, 0, 0))
    made.append(ob)

def M(center=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    return (Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y')
            @ Matrix.Rotation(rot[0], 4, 'X') @ Matrix.Diagonal((*scale, 1)))

def cube(size, center=(0, 0, 0), rot=(0, 0, 0)):
    return lambda bm: bmesh.ops.create_cube(bm, size=1.0, matrix=M(center, rot, size))

def cyl(r, h, seg=12, center=(0, 0, 0), rot=(0, 0, 0), r2=None):
    return lambda bm: bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2,
                                            depth=h, matrix=M(center, rot))

def blob(r, center=(0, 0, 0), jitter=0.25, sub=1, scale=(1, 1, 1)):
    def b(bm):
        res = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r, matrix=M(center, (0, 0, 0), scale))
        for v in res["verts"]:
            v.co += (v.co - Vector(center)).normalized() * random.uniform(-jitter, jitter) * r
    return b

def multi(*builders):
    def b(bm):
        for f in builders:
            f(bm)
    return b

def item(fn):
    fn()
    slot[0] += 1

# ---------------- items ----------------
def crumpled_paper():
    obj("CrumpledPaper", "Body", "F4F1E6", blob(0.45, (0, 0, 0.42), 0.35, 1))
    obj("CrumpledPaper", "Ink", "3E7CB1", blob(0.2, (0.18, -0.3, 0.55), 0.3, 1, (1, 0.35, 0.6)))  # scribble peeking out

def paper_sheet():
    # a sheet bent like a tent with ruled blue lines and a red margin: clearly paper, not cloth
    def sheet(bm):
        verts = []
        for j in range(3):
            for i in range(5):
                x, y = (i / 4 - 0.5) * 1.4, (j / 2 - 0.5) * 1.0
                z = 0.03 + 0.28 * math.sin(i / 4 * math.pi)
                verts.append(bm.verts.new((x, y, z)))
        faces = []
        for j in range(2):
            for i in range(4):
                faces.append(bm.faces.new((verts[j * 5 + i], verts[j * 5 + i + 1], verts[(j + 1) * 5 + i + 1], verts[(j + 1) * 5 + i])))
        ext = bmesh.ops.extrude_face_region(bm, geom=faces)
        bmesh.ops.translate(bm, verts=[e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)], vec=(0, 0, -0.03))
    obj("PaperSheet", "Body", "FFFFFF", sheet)
    lines = []
    for k in range(3):
        y = -0.25 + k * 0.25
        lines.append(cube((0.5, 0.05, 0.02), (-0.33, y, 0.03 + 0.28 * math.sin(0.25 * math.pi) * 0.75 + 0.02), (0, -0.55, 0)))
        lines.append(cube((0.5, 0.05, 0.02), (0.33, y, 0.03 + 0.28 * math.sin(0.25 * math.pi) * 0.75 + 0.02), (0, 0.55, 0)))
    obj("PaperSheet", "Lines", "8FB8E8", multi(*lines))

def cardboard_box():
    s = 1.1
    walls = [cube((s, 0.08, s * 0.8), (0, -s / 2, s * 0.4)), cube((s, 0.08, s * 0.8), (0, s / 2, s * 0.4)),
             cube((0.08, s, s * 0.8), (-s / 2, 0, s * 0.4)), cube((0.08, s, s * 0.8), (s / 2, 0, s * 0.4)),
             cube((s, s, 0.08), (0, 0, 0.04))]
    obj("CardboardBox", "Body", "C9904F", multi(*walls))
    flaps = [cube((s, 0.06, 0.45), (0, -s / 2 - 0.16, s * 0.8 + 0.12), (math.radians(-55), 0, 0)),
             cube((s, 0.06, 0.45), (0, s / 2 + 0.12, s * 0.8 + 0.16), (math.radians(40), 0, 0)),
             cube((0.06, s, 0.4), (-s / 2 - 0.12, 0, s * 0.8 + 0.12), (0, math.radians(45), 0))]
    obj("CardboardBox", "Flaps", "B57A3A", multi(*flaps))
    obj("CardboardBox", "Tape", "E8D9A8", cube((0.2, s + 0.02, 0.02), (0, 0, s * 0.8 * 0.5), (0, math.radians(90), 0)))

def soda_can():
    # lying on its side, a dent squashing one end
    rot = (0, math.radians(90), 0)
    obj("SodaCan", "Body", "E5484D", cyl(0.3, 0.9, 14, (0, 0, 0.3), rot))
    obj("SodaCan", "Rims", "C8CDD6", multi(cyl(0.27, 0.06, 14, (0.47, 0, 0.3), rot), cyl(0.27, 0.06, 14, (-0.47, 0, 0.3), rot)))
    obj("SodaCan", "Band", "FFFFFF", cyl(0.305, 0.2, 14, (0.05, 0, 0.3), rot))

def plastic_bottle():
    rot = (0, math.radians(90), 0)
    obj("PlasticBottle", "Body", "8FD3FF", multi(cyl(0.28, 1.0, 12, (0, 0, 0.28), rot), cyl(0.28, 0.35, 12, (0.67, 0, 0.28), rot, 0.12)))
    obj("PlasticBottle", "Label", "3DBE6A", cyl(0.29, 0.45, 12, (-0.05, 0, 0.28), rot))
    obj("PlasticBottle", "Cap", "2B6CD9", cyl(0.13, 0.16, 10, (0.92, 0, 0.28), rot))

def candy_wrapper():
    obj("CandyWrapper", "Body", "9B6BFF", multi(cube((0.6, 0.32, 0.18), (0, 0, 0.1))))
    ends = [cyl(0.2, 0.32, 6, (0.44, 0, 0.1), (0, math.radians(90), 0), 0.02),
            cyl(0.2, 0.32, 6, (-0.44, 0, 0.1), (0, math.radians(-90), 0), 0.02)]
    obj("CandyWrapper", "Ends", "FFC72C", multi(*ends))

def snack_bag():
    def bag(bm):
        bmesh.ops.create_cube(bm, size=1.0, matrix=M((0, 0, 0.16), (0, 0, 0), (0.85, 1.15, 0.3)))
        for v in bm.verts:
            if abs(v.co.y) > 0.5:  # pinch the sealed ends flat
                v.co.z = 0.16 + (v.co.z - 0.16) * 0.15
                v.co.x *= 1.08
    obj("SnackBag", "Body", "FF8A2A", bag)
    obj("SnackBag", "Seals", "C0392B", multi(cube((0.95, 0.12, 0.06), (0, 0.6, 0.16)), cube((0.95, 0.12, 0.06), (0, -0.6, 0.16))))
    obj("SnackBag", "Logo", "FFD23F", cyl(0.22, 0.04, 10, (0, 0, 0.31)))

def banana_peel():
    obj("BananaPeel", "Body", "FFD23F", cyl(0.17, 0.55, 8, (0, 0, 0.3)))
    petals = []
    for k in range(4):
        a = k * math.pi / 2 + 0.3
        petals.append(cube((0.26, 0.7, 0.06), (math.cos(a) * 0.38, math.sin(a) * 0.38, 0.16), (math.radians(25), 0, a - math.pi / 2)))
    obj("BananaPeel", "Peel", "F2C230", multi(*petals))
    tips = [cube((0.16, 0.12, 0.06), (math.cos(k * math.pi / 2 + 0.3) * 0.68, math.sin(k * math.pi / 2 + 0.3) * 0.7, 0.03),
                 (0, 0, k * math.pi / 2 + 0.3)) for k in range(4)]
    obj("BananaPeel", "Tips", "6B4A2B", multi(cube((0.12, 0.12, 0.12), (0, 0, 0.62)), *tips))

def apple_core():
    obj("AppleCore", "Body", "F3E3B5", cyl(0.14, 0.5, 10, (0, 0, 0.42), (0, 0, 0), 0.14))
    obj("AppleCore", "Ends", "E5484D", multi(cyl(0.3, 0.2, 12, (0, 0, 0.1), (0, 0, 0), 0.16), cyl(0.16, 0.2, 12, (0, 0, 0.74), (0, 0, 0), 0.3)))
    obj("AppleCore", "Stem", "6B4A2B", cube((0.05, 0.05, 0.22), (0.02, 0, 0.94), (0, math.radians(15), 0)))

def pizza_box():
    obj("PizzaBox", "Body", "F4EBDD", cube((1.7, 1.7, 0.22), (0, 0, 0.11)))
    obj("PizzaBox", "Logo", "E5484D", cyl(0.42, 0.03, 14, (0, 0, 0.235)))
    obj("PizzaBox", "Grease", "C98A4B", blob(0.18, (0.5, -0.5, 0.225), 0.2, 1, (1.4, 1, 0.08)))

def broken_mug():
    def mug(bm):
        res = bmesh.ops.create_cone(bm, cap_ends=False, segments=12, radius1=0.32, radius2=0.32, depth=0.65, matrix=M((0, 0, 0.33)))
        # knock a chunk out of the rim
        doomed = [f for f in bm.faces if f.calc_center_median().x > 0.18 and f.calc_center_median().y > 0.05]
        bmesh.ops.delete(bm, geom=doomed[:2], context='FACES')
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.06)
        bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.32, radius2=0.32, depth=0.06, matrix=M((0, 0, 0.03)))
    obj("BrokenMug", "Body", "3E7CB1", mug)
    obj("BrokenMug", "Handle", "2F5F8A", multi(cube((0.08, 0.1, 0.4), (-0.46, 0, 0.35)), cube((0.18, 0.1, 0.08), (-0.38, 0, 0.53)),
                                             cube((0.18, 0.1, 0.08), (-0.38, 0, 0.17))))
    obj("BrokenMug", "Shard", "3E7CB1", cube((0.28, 0.2, 0.05), (0.62, 0.35, 0.03), (0, 0, 0.6)))

for f in (crumpled_paper, paper_sheet, cardboard_box, soda_can, plastic_bottle, candy_wrapper, snack_bag,
          banana_peel, apple_core, pizza_box, broken_mug):
    item(f)

tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in made)
print("TRASH", slot[0], "items", len(made), "parts", tris, "tris")

bpy.ops.object.select_all(action='DESELECT')
for o in made:
    o.select_set(True)
bpy.context.view_layer.objects.active = made[0]
p = os.path.join(os.path.dirname(bpy.data.filepath), "TrashV6.fbx")
bpy.ops.export_scene.fbx(filepath=p, use_selection=True, object_types={'MESH'}, use_mesh_modifiers=True,
    apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y', bake_space_transform=True, add_leaf_bones=False, mesh_smooth_type='FACE')
bpy.ops.wm.save_mainfile()
print("EXPORTED", p)
