# Emberwing dragon: model, rig, weights, baked textures, FBX export.
# Run headless:  blender -b --python dragon/tools/blender_dragon.py
# Blender units = studs (1 m = 1 stud); Roblox ScaleTo fixes the import unit on the way in.
# Dragon faces +Y, Z up. +X is the dragon's right side ("R").
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

ROOT = r"C:\Users\deand\Nieuwe Gimma"
OUT = os.path.join(ROOT, "dragon", "assets")
UP = os.path.join(ROOT, "assets", "dragon")  # Open Cloud approved upload folder
os.makedirs(OUT, exist_ok=True); os.makedirs(UP, exist_ok=True)
PREVIEW = os.environ.get("DRAGON_PREVIEW", "1") == "1"
BAKE = os.environ.get("DRAGON_BAKE", "1") == "1"

bpy.ops.wm.read_factory_settings(use_empty=True)
scn = bpy.context.scene
col = bpy.data.collections.new("Dragon"); scn.collection.children.link(col)
V = Vector

# ---------------------------------------------------------------- bones
# name: (head, tail, parent, side)   side: -1 left, 0 centre, 1 right
BONES = {}
def bone(name, h, t, parent, side=0): BONES[name] = (V(h), V(t), parent, side)
bone("Root", (0, -1, 6.8), (0, 1, 6.8), None)
bone("Pelvis", (0, -1, 6.8), (0, -7, 6.4), "Root")
bone("Tail1", (0, -7, 6.4), (0, -11.5, 5.8), "Pelvis")
bone("Tail2", (0, -11.5, 5.8), (0, -16.5, 5.0), "Tail1")
bone("Tail3", (0, -16.5, 5.0), (0, -21.5, 4.2), "Tail2")
bone("Tail4", (0, -21.5, 4.2), (0, -27, 3.4), "Tail3")
bone("Chest", (0, 1, 6.8), (0, 4.5, 7.8), "Root")
bone("Neck1", (0, 4.5, 7.8), (0, 6.8, 9.8), "Chest")
bone("Neck2", (0, 6.8, 9.8), (0, 8.6, 11.6), "Neck1")
bone("Neck3", (0, 8.6, 11.6), (0, 10.4, 13.0), "Neck2")
bone("Head", (0, 10.4, 13.0), (0, 16.9, 13.2), "Neck3")
bone("Jaw", (0, 11.2, 12.6), (0, 16.0, 12.2), "Head")
for s, S in ((1, "R"), (-1, "L")):
    bone("FrontLeg%s1" % S, (2.6 * s, 3.0, 6.0), (3.2 * s, 3.6, 3.3), "Chest", s)
    bone("FrontLeg%s2" % S, (3.2 * s, 3.6, 3.3), (3.0 * s, 4.0, 1.1), "FrontLeg%s1" % S, s)
    bone("FrontLeg%s3" % S, (3.0 * s, 4.0, 1.1), (3.0 * s, 5.4, 0.3), "FrontLeg%s2" % S, s)
    bone("BackLeg%s1" % S, (2.5 * s, -7.0, 6.0), (3.2 * s, -5.4, 3.6), "Pelvis", s)
    bone("BackLeg%s2" % S, (3.2 * s, -5.4, 3.6), (3.0 * s, -8.0, 1.8), "BackLeg%s1" % S, s)
    bone("BackLeg%s3" % S, (3.0 * s, -8.0, 1.8), (3.0 * s, -6.4, 0.3), "BackLeg%s2" % S, s)
    bone("Wing%s1" % S, (2.2 * s, 3.5, 9.0), (7 * s, 2, 11.5), "Chest", s)
    bone("Wing%s2" % S, (7 * s, 2, 11.5), (12 * s, 3, 12.2), "Wing%s1" % S, s)
    bone("Wing%s3" % S, (12 * s, 3, 12.2), (20 * s, -5, 9.5), "Wing%s2" % S, s)

# ---------------------------------------------------------------- helpers
def link(ob):
    col.objects.link(ob); return ob

def apply_mods(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear(); old = ob.data; ob.data = me; bpy.data.meshes.remove(old)

def skin(name, pts, edges, subdiv=2, root=0):
    """pts: list of ((x,y,z), radius). Skin modifier + subdivision, applied."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([p for p, r in pts], edges, []); me.update()
    ob = link(bpy.data.objects.new(name, me))
    ob.modifiers.new("Skin", 'SKIN')
    if not me.skin_vertices: me.skin_vertices.new()
    for i, (p, r) in enumerate(pts):
        d = me.skin_vertices[0].data[i]
        d.radius = r if isinstance(r, tuple) else (r, r)
        d.use_root = (i == root)
    if subdiv:
        m = ob.modifiers.new("Sub", 'SUBSURF'); m.levels = m.render_levels = subdiv
    apply_mods(ob)
    return ob

def chain(pts):
    return [(i, i + 1) for i in range(len(pts) - 1)]

def bm_obj(name, bm):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    return link(bpy.data.objects.new(name, me))

def add_cone(bm, base, tip, r, segs=6):
    base, tip = V(base), V(tip); d = tip - base
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=0.01, depth=d.length)
    rot = d.normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((base + tip) / 2) @ rot, verts=res["verts"])

def cones(name, specs, segs=6):
    bm = bmesh.new()
    for b, t, r in specs: add_cone(bm, b, t, r, segs)
    return bm_obj(name, bm)

def membrane(name, pts, thick=0.14, cuts=3):
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new(p) for p in pts])
    bmesh.ops.triangulate(bm, faces=[f], quad_method='BEAUTY', ngon_method='BEAUTY')
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    ob = bm_obj(name, bm)
    m = ob.modifiers.new("Solid", 'SOLIDIFY'); m.thickness = thick; m.offset = 0
    apply_mods(ob)
    return ob

def mirror_pts(pts): return [((-p[0], p[1], p[2]), r) for p, r in pts]

# ---------------------------------------------------------------- spine profile
SPINE = [  # (y, z, radius)
    (-27.0, 3.4, 0.18), (-21.5, 4.2, 0.55), (-16.5, 5.0, 0.95), (-11.5, 5.8, 1.5), (-7.0, 6.6, 3.0),
    (-3.0, 7.0, 3.7), (1.0, 7.2, 3.8), (4.5, 7.9, 3.1), (6.8, 9.8, 2.0), (8.6, 11.6, 1.5),
    (10.4, 13.0, 1.3), (12.0, 13.8, 1.55), (14.0, 13.7, 1.3), (15.6, 13.4, 0.95), (16.9, 13.2, 0.6)]
def spine_at(y):
    for (y0, z0, r0), (y1, z1, r1) in zip(SPINE, SPINE[1:]):
        if y0 <= y <= y1:
            t = (y - y0) / (y1 - y0); return z0 + (z1 - z0) * t, r0 + (r1 - r0) * t
    return SPINE[-1][1], SPINE[-1][2]

PARTS = []  # (object, material name, allowed bones)

# Main body: spine + neck + head + four legs as one skin graph.
pts = [((0, y, z), r) for y, z, r in SPINE]
edges = chain(pts)
hip_i, sh_i = 4, 7
for s in (1, -1):
    leg = [((2.8 * s, 3.2, 5.2), 1.6), ((3.3 * s, 3.6, 3.3), 1.05), ((3.0 * s, 4.0, 1.1), 0.75), ((3.0 * s, 5.0, 0.55), 0.7)]
    n = len(pts); pts += leg; edges += [(sh_i, n)] + [(n + i, n + i + 1) for i in range(3)]
    leg = [((2.8 * s, -7.0, 5.0), 2.2), ((3.3 * s, -5.4, 3.5), 1.4), ((3.0 * s, -8.0, 1.8), 0.75), ((3.0 * s, -6.6, 0.55), 0.7)]
    n = len(pts); pts += leg; edges += [(hip_i, n)] + [(n + i, n + i + 1) for i in range(3)]
body = skin("Body", pts, edges, subdiv=2, root=5)
PARTS.append((body, "Scales", [b for b in BONES if not b.startswith("Wing") and b != "Jaw"]))

jaw_pts = [((0, 11.2, 12.7), 0.9), ((0, 13.8, 12.35), 0.72), ((0, 16.2, 12.35), 0.45)]
PARTS.append((skin("Jaw", jaw_pts, chain(jaw_pts), subdiv=2), "Scales", ["Jaw"]))

for s in (1, -1):
    horn = [((0.9 * s, 11.6, 14.9), 0.4), ((1.4 * s, 10.2, 16.0), 0.3), ((1.8 * s, 8.6, 16.4), 0.17), ((2.0 * s, 7.3, 16.1), 0.05)]
    PARTS.append((skin("Horn", horn, chain(horn), subdiv=1), "Horn", ["Head"]))

# Eyes
bm = bmesh.new()
for s in (1, -1):
    r = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.38)
    bmesh.ops.translate(bm, vec=V((1.22 * s, 13.4, 14.45)), verts=r["verts"])
PARTS.append((bm_obj("Eyes", bm), "Eye", ["Head"]))

# Teeth, cheek spikes
teeth = []
for s in (1, -1):
    for i in range(5):
        y = 12.8 + i * 0.8; z, r = spine_at(y)
        teeth.append(((0.62 * s * (1 - i * 0.06), y, z - r + 0.25), (0.62 * s * (1 - i * 0.06), y + 0.1, z - r - 0.35), 0.13))
    teeth.append(((1.3 * s, 11.4, 13.4), (2.4 * s, 9.9, 13.2), 0.22))
PARTS.append((cones("Teeth", teeth, 5), "Horn", ["Head"]))

# Back spikes along the spine
spikes = []
y = -25.0
while y <= 11.5:
    z, r = spine_at(y)
    h = 0.35 + 0.32 * r
    spikes.append(((0, y, z + r * 0.85), (0, y - 0.7, z + r * 0.85 + h), 0.2 + 0.12 * r))
    y += 1.9
PARTS.append((cones("Spikes", spikes, 5), "Horn", [b for b in BONES if not b.startswith(("Wing", "Front", "Back")) and b != "Jaw"]))

# Claws: three per foot
claws = []
for s in (1, -1):
    for fy in (5.0, -6.6):
        for dx in (-0.38, 0, 0.38):
            claws.append(((3.0 * s + dx, fy + 0.2, 0.55), (3.0 * s + dx * 1.4, fy + 1.35, 0.02), 0.2))
PARTS.append((cones("Claws", claws, 5), "Claw", [b for b in BONES if b.endswith("3") and ("Leg" in b)]))

# Tail spade
spade = [(0, -26.0, 3.5), (1.5, -28.0, 3.3), (0, -30.5, 3.0), (-1.5, -28.0, 3.3)]
PARTS.append((membrane("Spade", spade, thick=0.3, cuts=1), "Horn", ["Tail4"]))

# Wings: finger bones (skin) + membrane
for s, S in ((1, "R"), (-1, "L")):
    Sh, El, Wr = V((2.2 * s, 3.5, 9.0)), V((7 * s, 2, 11.5)), V((12 * s, 3, 12.2))
    F1, F2, F3, B = V((22 * s, 0.5, 12.8)), V((20 * s, -5, 9.5)), V((14.5 * s, -9, 7.6)), V((2.4 * s, -6.5, 7.8))
    arm = [(Sh, 0.5), (El, 0.36), (Wr, 0.3), (F1, 0.15), (F2, 0.13), (F3, 0.12)]
    PARTS.append((skin("WingBones", [(tuple(p), r) for p, r in arm], [(0, 1), (1, 2), (2, 3), (2, 4), (2, 5)], subdiv=1),
                  "WingBone", ["Chest", "Wing%s1" % S, "Wing%s2" % S, "Wing%s3" % S]))
    PARTS.append((cones("Thumb", [(tuple(Wr), tuple(Wr + V((0.6 * s, 1.4, 0.6))), 0.18)], 5), "Claw", ["Wing%s2" % S]))
    sc = lambda a, b, k=0.42: (a + b) / 2 + (Wr - (a + b) / 2) * k
    outline = [Sh, El, Wr, F1, sc(F1, F2), F2, sc(F2, F3), F3, sc(F3, B, 0.22), B]
    PARTS.append((membrane("Membrane", [tuple(p) for p in outline]), "Membrane",
                  ["Chest", "Pelvis", "Wing%s1" % S, "Wing%s2" % S, "Wing%s3" % S]))

# ---------------------------------------------------------------- weights
def seg_dist(p, a, b):
    ab = b - a; t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (a + ab * t - p).length

def weight(ob, allowed, sharp=4.0, maxinf=3):
    for n in allowed:
        if n not in ob.vertex_groups: ob.vertex_groups.new(name=n)
    for v in ob.data.vertices:
        p = v.co
        ds = []
        for n in allowed:
            h, t, _, side = BONES[n]
            if side and p.x * side < 0.8: continue  # keep left bones off the right side and v.v.
            ds.append((seg_dist(p, h, t), n))
        if not ds:
            ds = [(seg_dist(p, BONES[n][0], BONES[n][1]), n) for n in allowed if BONES[n][3] == 0]
        ds.sort(); ds = ds[:maxinf]
        ws = [(1.0 / (d + 0.3)) ** sharp for d, _ in ds]; tot = sum(ws)
        for (d, n), w in zip(ds, ws):
            if w / tot > 0.02: ob.vertex_groups[n].add([v.index], w / tot, 'REPLACE')

# ---------------------------------------------------------------- materials
def lin(c): return tuple(((x / 255) ** 2.2) for x in c) + (1.0,)

def new_mat(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    return m, nt, bsdf

def sock(node, name, kind=None, out=False):
    for s in (node.outputs if out else node.inputs):
        if s.name in (name, {"Fac": "Factor"}.get(name)) and (kind is None or s.type == kind): return s
    raise KeyError(name)

def mix(nt, fac, a, b):
    n = nt.nodes.new("ShaderNodeMix"); n.data_type = 'RGBA'
    L = nt.links
    if isinstance(fac, float): sock(n, "Factor", "VALUE").default_value = fac
    else: L.new(fac, sock(n, "Factor", "VALUE"))
    for s, v in ((sock(n, "A", "RGBA"), a), (sock(n, "B", "RGBA"), b)):
        if isinstance(v, tuple): s.default_value = v
        else: L.new(v, s)
    return sock(n, "Result", "RGBA", out=True)

def ramp(nt, inp, stops):
    n = nt.nodes.new("ShaderNodeValToRGB"); e = n.color_ramp.elements
    e[0].position, e[0].color = stops[0]; e[1].position, e[1].color = stops[-1]
    for p, c in stops[1:-1]: x = e.new(p); x.color = c
    nt.links.new(inp, n.inputs[0]); return n.outputs[0]

def coords(nt):
    return sock(nt.nodes.new("ShaderNodeTexCoord"), "Object", out=True)

def bump(nt, bsdf, height, strength, dist=0.2):
    b = nt.nodes.new("ShaderNodeBump"); sock(b, "Strength").default_value = strength; sock(b, "Distance").default_value = dist
    nt.links.new(height, sock(b, "Height")); nt.links.new(sock(b, "Normal", out=True), sock(bsdf, "Normal"))

MATS = {}
# Scales: crimson voronoi scales with dark seams, darker back, golden banded belly.
m, nt, bsdf = new_mat("Scales"); L = nt.links
vor = nt.nodes.new("ShaderNodeTexVoronoi"); sock(vor, "Scale").default_value = 1.15
L.new(coords(nt), sock(vor, "Vector"))
d = sock(vor, "Distance", out=True)
seam = ramp(nt, d, [(0.0, (1, 1, 1, 1)), (0.55, (0.75, 0.75, 0.75, 1)), (0.85, (0.18, 0.18, 0.18, 1))])
var = ramp(nt, sock(vor, "Color", out=True), [(0.0, lin((120, 22, 18))), (1.0, lin((168, 40, 26)))])
geo = sock(nt.nodes.new("ShaderNodeNewGeometry"), "Normal", out=True)
sep = nt.nodes.new("ShaderNodeSeparateXYZ"); L.new(geo, sep.inputs[0])
mr = nt.nodes.new("ShaderNodeMapRange"); sock(mr, "From Min").default_value = -1.0
L.new(sock(sep, "Z", out=True), sock(mr, "Value"))
nz = sock(mr, "Result", out=True)  # normal.z remapped to 0..1
back = ramp(nt, nz, [(0.0, (0, 0, 0, 1)), (0.72, (0, 0, 0, 1)), (0.95, (1, 1, 1, 1))])
belly_f = ramp(nt, nz, [(0.0, (1, 1, 1, 1)), (0.22, (1, 1, 1, 1)), (0.3, (0, 0, 0, 1)), (1.0, (0, 0, 0, 1))])
wave = nt.nodes.new("ShaderNodeTexWave"); wave.wave_type = 'BANDS'; wave.bands_direction = 'Y'
sock(wave, "Scale").default_value = 0.09; L.new(coords(nt), sock(wave, "Vector"))
bands = ramp(nt, sock(wave, "Fac", out=True), [(0.0, lin((120, 76, 40))), (0.25, lin((226, 170, 96))), (1.0, lin((236, 188, 112)))])
top = mix(nt, back, mix(nt, seam, (0.0, 0.0, 0.0, 1.0), var), lin((70, 14, 14)))
scaled = mix(nt, seam, (0.02, 0.0, 0.0, 1.0), top)
col_out = mix(nt, belly_f, scaled, bands)
L.new(col_out, sock(bsdf, "Base Color")); sock(bsdf, "Roughness").default_value = 0.55
bump(nt, bsdf, d, 0.6)
MATS["Scales"] = m

def simple(name, c1, c2, scale=3.0, rough=0.5, bump_s=0.25):
    m, nt, bsdf = new_mat(name)
    noise = nt.nodes.new("ShaderNodeTexNoise"); sock(noise, "Scale").default_value = scale
    nt.links.new(coords(nt), sock(noise, "Vector"))
    f = sock(noise, "Fac", out=True)
    nt.links.new(ramp(nt, f, [(0.3, lin(c1)), (0.7, lin(c2))]), sock(bsdf, "Base Color"))
    sock(bsdf, "Roughness").default_value = rough
    bump(nt, bsdf, f, bump_s, 0.1)
    MATS[name] = m
simple("Horn", (206, 190, 158), (240, 226, 196), 4.0, 0.4)
simple("Claw", (34, 28, 30), (70, 60, 58), 6.0, 0.35)
simple("Eye", (255, 150, 10), (255, 214, 60), 8.0, 0.15, 0.0)
simple("WingBone", (70, 16, 16), (104, 26, 22), 3.0, 0.5)
# Membrane: ember orange with darker vein streaks
m, nt, bsdf = new_mat("Membrane")
w = nt.nodes.new("ShaderNodeTexWave"); w.wave_type = 'BANDS'; w.bands_direction = 'Y'
sock(w, "Scale").default_value = 0.35; sock(w, "Distortion").default_value = 6.0
nt.links.new(coords(nt), sock(w, "Vector"))
nt.links.new(ramp(nt, sock(w, "Fac", out=True), [(0.0, lin((130, 36, 16))), (0.12, lin((172, 54, 24))), (1.0, lin((194, 74, 30)))]), sock(bsdf, "Base Color"))
sock(bsdf, "Roughness").default_value = 0.6
MATS["Membrane"] = m

# ---------------------------------------------------------------- join
for ob, mat, allowed in PARTS:
    ob.data.materials.append(MATS[mat])
    weight(ob, allowed)
    for p in ob.data.polygons: p.use_smooth = True
body = PARTS[0][0]
for ob in bpy.data.objects: ob.select_set(ob.type == 'MESH')
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
body.name = body.data.name = "DragonMesh"
bm = bmesh.new(); bm.from_mesh(body.data)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
bm.to_mesh(body.data); bm.free()
tris = sum(len(p.vertices) - 2 for p in body.data.polygons)
print("TRIS", tris, "VERTS", len(body.data.vertices))

# ---------------------------------------------------------------- armature
arm_data = bpy.data.armatures.new("DragonRig")
arm = link(bpy.data.objects.new("DragonRig", arm_data))
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
for n, (h, t, parent, side) in BONES.items():
    eb = arm_data.edit_bones.new(n); eb.head, eb.tail = h, t
for n, (h, t, parent, side) in BONES.items():
    if parent: arm_data.edit_bones[n].parent = arm_data.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
body.parent = arm
body.modifiers.new("Armature", 'ARMATURE').object = arm

# ---------------------------------------------------------------- UV + bake
bpy.ops.object.select_all(action='DESELECT')
body.select_set(True); bpy.context.view_layer.objects.active = body
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
bpy.ops.object.mode_set(mode='OBJECT')

if BAKE:
    scn.render.engine = 'CYCLES'; scn.cycles.samples = 4; scn.cycles.device = 'CPU'
    bk = scn.render.bake; bk.margin = 6
    def bake_to(img_name, kind, noncolor=False):
        img = bpy.data.images.new(img_name, 1024, 1024)
        if noncolor: img.colorspace_settings.name = 'Non-Color'
        for m in MATS.values():
            n = m.node_tree.nodes.get("BakeTarget") or m.node_tree.nodes.new("ShaderNodeTexImage")
            n.name = "BakeTarget"; n.image = img; m.node_tree.nodes.active = n
        if kind == 'DIFFUSE':
            bk.use_pass_direct = bk.use_pass_indirect = False; bk.use_pass_color = True
            bpy.ops.object.bake(type='DIFFUSE')
        else:
            bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')
        for folder in (OUT, UP):
            img.filepath_raw = os.path.join(folder, img_name + ".png"); img.file_format = 'PNG'; img.save()
    bake_to("DragonColor", 'DIFFUSE')
    bake_to("DragonNormal", 'NORMAL', noncolor=True)

# ---------------------------------------------------------------- export + save
bpy.ops.object.select_all(action='DESELECT')
body.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.fbx(filepath=os.path.join(UP, "Dragon.fbx"), use_selection=True, object_types={'MESH', 'ARMATURE'},
    use_mesh_modifiers=False, apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y',
    add_leaf_bones=False, use_armature_deform_only=True, bake_anim=False, mesh_smooth_type='FACE',
    path_mode='COPY', embed_textures=False)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "Dragon.blend"))

# ---------------------------------------------------------------- previews
if PREVIEW:
    scn.render.engine = 'CYCLES'; scn.cycles.samples = 24; scn.cycles.use_denoising = True
    scn.render.resolution_x, scn.render.resolution_y = 900, 560
    world = bpy.data.worlds.new("W"); scn.world = world; world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.55, 0.62, 0.75, 1); bg.inputs[1].default_value = 0.8
    sun = link(bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", 'SUN'))); sun.data.energy = 4
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    cam = link(bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))); scn.camera = cam
    target = link(bpy.data.objects.new("Target", None)); target.location = (0, -5, 7)
    c = cam.constraints.new('TRACK_TO'); c.target = target; c.track_axis = 'TRACK_NEGATIVE_Z'; c.up_axis = 'UP_Y'
    for name, loc in (("front34", (34, 38, 22)), ("side", (58, -3, 12)), ("top", (0.1, -4, 70)), ("head", (9, 24, 16))):
        cam.location = loc
        if name == "head": target.location = (0, 12.5, 13.5)
        scn.render.filepath = os.path.join(OUT, "preview_%s.png" % name)
        bpy.ops.render.render(write_still=True)
print("DONE")
