# Renders a 512x512 icon for every game pass and developer product into assets/icons/<Key>.png.
# Run: blender -b --factory-startup --python tools/blender_icons.py
# Game style: chunky low-poly shapes, flat colours from the UI palette, dark outline (Freestyle).
import bpy, bmesh, math, os, sys
from mathutils import Vector

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "icons")
os.makedirs(OUT, exist_ok=True)
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

NAVY, NAVYL, YEL, GREEN, RED, BLUE, WHITE, WOOD, GOLD, GRAY, DARK = (
    "14213D", "22345E", "FFC72C", "3DBE6A", "E5484D", "3E7CB1", "F4F6FB", "C08A55", "FFB81C", "6E7686", "1B1F2A")

def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1]

mats = {}
def mat(h, emit=False, alpha=1.0, metal=0.0):
    key = (h, emit, alpha, metal)
    if key in mats: return mats[key]
    m = bpy.data.materials.new("M_" + h)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    if emit:
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        e = nt.nodes.new("ShaderNodeEmission")
        e.inputs[0].default_value = lin(h)
        nt.links.new(e.outputs[0], out.inputs[0])
    else:
        bsdf.inputs["Base Color"].default_value = lin(h)
        bsdf.inputs["Roughness"].default_value = 0.45
        bsdf.inputs["Metallic"].default_value = metal
        if alpha < 1:
            bsdf.inputs["Alpha"].default_value = alpha
            try: m.surface_render_method = "BLENDED"
            except Exception: pass
    mats[key] = m
    return m

def finish(o, h, bevel=0.0, **kw):
    o.data.materials.clear()
    o.data.materials.append(mat(h, **kw))
    if bevel:
        b = o.modifiers.new("Bevel", "BEVEL")
        b.width, b.segments = bevel, 2
    return o

def box(size, loc, h, rot=(0, 0, 0), bevel=0.06, **kw):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, h, bevel, **kw)

def cyl(r, depth, loc, h, rot=(0, 0, 0), verts=16, r2=None, bevel=0.04, **kw):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth, location=loc, rotation=rot)
    return finish(bpy.context.object, h, bevel, **kw)

def ball(r, loc, h, scale=(1, 1, 1), **kw):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=r, location=loc)
    o = bpy.context.object
    o.scale = scale
    bpy.ops.object.shade_smooth()
    return finish(o, h, **kw)

def prism(pts, depth, loc, h, rot=(0, 0, 0), bevel=0.03):
    # 2D outline in the X/Z plane, extruded towards the camera (along Y)
    me = bpy.data.meshes.new("prism")
    bm = bmesh.new()
    f = [bm.verts.new((x, -depth / 2, z)) for x, z in pts]
    b = [bm.verts.new((x, depth / 2, z)) for x, z in pts]
    bm.faces.new(f)
    bm.faces.new(list(reversed(b)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((f[j], f[i], b[i], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("prism", me)
    bpy.context.collection.objects.link(o)
    o.location, o.rotation_euler = loc, rot
    return finish(o, h, bevel)

def star_pts(r1, r2, n=5):
    return [((r1 if i % 2 == 0 else r2) * math.sin(i * math.pi / n), (r1 if i % 2 == 0 else r2) * math.cos(i * math.pi / n)) for i in range(2 * n)]

def text(s, size, loc, h, depth=0.12, rot=(math.pi / 2, 0, 0), shadow=None):
    if shadow is None: shadow = h == WHITE
    if shadow:
        text(s, size, (loc[0] + size * 0.06, loc[1] + depth + 0.02, loc[2] - size * 0.07), DARK, depth, rot, False)
    cu = bpy.data.curves.new("t", "FONT")
    cu.body, cu.size, cu.extrude = s, size, depth
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    try:
        cu.font = bpy.data.fonts.load("C:/Windows/Fonts/ariblk.ttf")
    except Exception:
        pass
    o = bpy.data.objects.new("t", cu)
    (bpy.data.collections.get("NoInk") or bpy.context.collection).objects.link(o)
    o.location, o.rotation_euler = loc, rot
    o.data.materials.append(mat(h))
    return o

def sparkle(loc, s, h=WHITE):
    prism(star_pts(s, s * 0.28, 4), 0.06, loc, h, bevel=0)

def badge(txt, loc, h=GREEN, r=0.85, size=0.75):
    cyl(r, 0.25, loc, h, rot=(math.pi / 2, 0, 0), verts=32)
    text(txt, size, (loc[0], loc[1] - 0.16, loc[2]), WHITE, depth=0.05)

# ---------------- the icons ----------------
def vip():
    # golden crown with gems
    band = cyl(1.6, 1.0, (0, 0, -0.4), GOLD, verts=24, metal=0.3)
    for i in range(5):
        a = -math.pi / 2 + (i - 2) * 0.62
        x, y = 1.6 * math.cos(a), 1.6 * math.sin(a) + 0.0
        cyl(0.42, 1.2, (x, y, 0.65), GOLD, verts=4, r2=0.0, rot=(0, 0, math.pi / 4))
        ball(0.18, (x, y, 1.35), YEL)
    for i, c in enumerate((RED, BLUE, GREEN)):
        a = -math.pi / 2 + (i - 1) * 0.62
        ball(0.22, (1.62 * math.cos(a), 1.62 * math.sin(a), -0.4), c, scale=(1, 0.6, 1))
    cyl(1.75, 0.22, (0, 0, -0.95), YEL, verts=24)
    text("VIP", 0.95, (0, -2.0, -1.75), WHITE, depth=0.15)
    sparkle((1.9, -1, 1.6), 0.35); sparkle((-2.1, -1, 0.9), 0.25)
    return "6A3FC8"

def slots():
    # wardrobe with three outfits + "+3"
    box((3.0, 1.4, 3.6), (0, 0.5, 0), WOOD)
    box((2.6, 0.2, 3.1), (0, -0.25, 0.05), "8E5E33", bevel=0.03)
    box((2.5, 0.08, 0.08), (0, -0.4, 1.3), GRAY)
    for i, c in enumerate((BLUE, GREEN, RED)):
        x = -0.8 + i * 0.8
        box((0.06, 0.06, 0.35), (x, -0.45, 1.15), GRAY, bevel=0)
        prism([(-0.35, 0.95), (0.35, 0.95), (0.35, -0.6), (-0.35, -0.6)], 0.25, (x, -0.5, 0.15), c)
        prism([(-0.55, 0.95), (-0.35, 0.95), (-0.35, 0.45), (-0.55, 0.45)], 0.2, (x, -0.5, 0.15), c)
        prism([(0.35, 0.95), (0.55, 0.95), (0.55, 0.45), (0.35, 0.45)], 0.2, (x, -0.5, 0.15), c)
    box((3.2, 1.5, 0.3), (0, 0.5, 1.95), "8E5E33")
    badge("+3", (1.55, -1.2, -1.45))
    return "1E6E8C"

def exclusive():
    # gift box with a top hat on it
    box((2.6, 2.2, 1.7), (0, 0.4, -1.35), RED)
    box((0.45, 2.3, 1.75), (0, 0.4, -1.35), YEL, bevel=0.02)
    box((2.7, 2.3, 0.4), (0, 0.4, -0.35), RED)
    box((0.5, 2.4, 0.45), (0, 0.4, -0.35), YEL, bevel=0.02)
    cyl(1.55, 0.18, (0, 0.4, -0.05), DARK, verts=24)
    cyl(1.0, 1.9, (0, 0.4, 0.95), DARK, verts=24, r2=1.08)
    cyl(1.04, 0.35, (0, 0.4, 0.3), YEL, verts=24, bevel=0.02)
    sparkle((1.9, -1, 1.6), 0.4, YEL); sparkle((-1.9, -1, 1.1), 0.3); sparkle((2.0, -1, -0.4), 0.22)
    return "B0306A"

def emotes():
    # blocky janitor noob cheering
    box((0.9, 0.9, 0.9), (0, 0, 1.15), YEL)                                     # head
    box((1.25, 0.65, 1.35), (0, 0, 0.0), BLUE)                                  # torso
    box((0.55, 0.62, 1.35), (-0.33, 0, -1.4), GREEN)
    box((0.55, 0.62, 1.35), (0.33, 0, -1.4), GREEN)
    box((0.5, 0.55, 1.35), (-1.05, 0, 0.75), YEL, rot=(0, math.radians(35), 0))  # arms up
    box((0.5, 0.55, 1.35), (1.05, 0, 0.75), YEL, rot=(0, math.radians(-35), 0))
    box((0.14, 0.05, 0.14), (-0.18, -0.46, 1.25), DARK, bevel=0)                 # face
    box((0.14, 0.05, 0.14), (0.18, -0.46, 1.25), DARK, bevel=0)
    box((0.45, 0.05, 0.1), (0, -0.46, 0.92), DARK, bevel=0)
    for (x, z, s) in ((-2.0, 1.7, 0.6), (2.1, 1.3, 0.5)):                       # music notes
        box((0.12, 0.12, s * 1.6), (x + 0.22, -0.3, z + s * 0.6), WHITE, bevel=0.02)
        ball(0.28, (x, -0.3, z), WHITE, scale=(1.2, 0.6, 0.9))
    sparkle((-1.9, -1, -0.6), 0.35, YEL); sparkle((1.9, -1, -1.0), 0.3, YEL)
    return "D9682B"

def bills(n, loc, rot=0):
    for i in range(n):
        x, y, z = loc
        box((2.4, 1.2, 0.16), (x, y, z + i * 0.19), GREEN, rot=(math.radians(70), 0, rot + (i % 2) * 0.08), bevel=0.02)
    text("$", 0.6, (loc[0], loc[1] - 0.6, loc[2] + (n - 1) * 0.19 + 0.05), "1F7A3E", depth=0.03, rot=(math.radians(70) + math.pi / 2 - math.pi / 2, 0, 0))

def coin(loc, r=0.55):
    cyl(r, 0.18, loc, GOLD, rot=(math.pi / 2, 0, 0), verts=24, metal=0.3)
    text("$", r * 1.1, (loc[0], loc[1] - 0.12, loc[2]), "B07A00", depth=0.03)

def cash_small():
    for i in range(3):
        box((2.6, 0.2, 1.3), (0, 0.3 - i * 0.12, -0.2 + i * 0.32), GREEN, rot=(0, 0, 0), bevel=0.03)
    box((2.62, 0.22, 0.3), (0, -0.05, 0.44), WHITE, bevel=0.02)                 # paper band
    text("$", 0.9, (0, -0.2, 0.42), "1F7A3E", depth=0.05)
    coin((-1.3, -0.8, -1.2)); coin((-0.6, -0.9, -1.45), 0.5); coin((1.4, -0.8, -1.3), 0.6)
    text("500", 0.8, (0.2, -1.4, 1.65), WHITE, depth=0.12)
    return "2A8C4A"

def cash_large():
    ball(1.55, (0, 0.2, -0.5), GREEN, scale=(1, 0.9, 1))                       # money bag
    cyl(0.55, 0.8, (0, 0.2, 1.05), GREEN, r2=0.85, verts=16)
    cyl(0.62, 0.25, (0, 0.2, 0.75), YEL, verts=16)
    text("$", 1.5, (0, -1.25, -0.5), WHITE, depth=0.1)
    coin((-1.6, -1.0, -1.6)); coin((1.7, -1.0, -1.5), 0.6); coin((1.25, -1.2, -1.95), 0.45)
    text("1500", 0.7, (0, -1.6, 2.2), WHITE, depth=0.12)
    return "1F6B3A"

def xp():
    prism(star_pts(2.0, 0.9), 0.5, (0, 0, 0.1), YEL, bevel=0.06)
    text("2x", 1.0, (0, -0.35, 0.3), NAVY, depth=0.08)
    prism([(-0.35, -0.6), (0.35, -0.6), (0.35, 0.3), (0.75, 0.3), (0, 1.1), (-0.75, 0.3), (-0.35, 0.3)], 0.3, (1.8, -0.6, -1.35), GREEN)
    text("XP", 0.5, (0, -0.35, -0.45), NAVY, depth=0.08)
    return "3A3F9E"

def bundle():
    # golden mop + neon bucket + bubbles
    cyl(1.0, 1.4, (-0.6, 0.2, -1.1), "2FE0FF", r2=1.2, verts=16)
    cyl(1.22, 0.15, (-0.6, 0.2, -0.38), "B8F6FF", verts=16)
    cyl(0.1, 4.0, (0.6, 0, 0.3), GOLD, rot=(0, math.radians(-25), 0), verts=10, metal=0.4)
    box((1.3, 0.6, 0.35), (1.42, 0, -1.45), GOLD, rot=(0, math.radians(-25), 0), metal=0.4)
    for i in range(6):
        cyl(0.07, 0.6, (1.0 + i * 0.17 + 0.25, 0, -1.85 + i * 0.08), YEL, rot=(0, math.radians(-25), 0), verts=6, bevel=0)
    for (x, z, r) in ((-1.4, 0.9, 0.35), (-0.4, 1.4, 0.25), (-1.9, 1.7, 0.2), (1.8, 1.2, 0.3)):
        ball(r, (x, -0.4, z), "BFEFFF", alpha=0.55)
    sparkle((2.0, -1, 1.9), 0.3, YEL)
    return "7A3FB0"

def extra_time():
    cyl(1.7, 0.5, (0, 0, 0), NAVY, rot=(math.pi / 2, 0, 0), verts=32)
    cyl(1.45, 0.52, (0, -0.02, 0), WHITE, rot=(math.pi / 2, 0, 0), verts=32)
    box((0.45, 0.45, 0.4), (0, 0, 1.95), NAVY)
    box((0.9, 0.35, 0.25), (0, 0, 2.25), RED)
    for i in range(12):
        a = i * math.pi / 6
        box((0.08, 0.08, 0.22 if i % 3 else 0.35), (1.2 * math.sin(a), -0.3, 1.2 * math.cos(a)), NAVY, rot=(0, a, 0), bevel=0)
    box((0.12, 0.08, 1.0), (0.3, -0.33, 0.4), RED, rot=(0, math.radians(38), 0), bevel=0)
    box((0.12, 0.08, 0.7), (-0.2, -0.33, 0.25), NAVY, rot=(0, math.radians(-50), 0), bevel=0)
    ball(0.15, (0, -0.35, 0), NAVY)
    badge("+60s", (1.45, -1.0, -1.45), size=0.5, r=0.9)
    return "C2463E"

def crate():
    s, t = 2.8, 0.3
    box((s, s, s), (0, 0.6, 0), "BFEFFF", bevel=0.05, alpha=0.35)
    for u in (-1, 1):                                                           # 12 wooden edges
        for v in (-1, 1):
            box((t, s + t, t), (u * s / 2, 0.6, v * s / 2), WOOD, bevel=0.03)
            box((s + t, t, t), (0, 0.6 + u * s / 2, v * s / 2), WOOD, bevel=0.03)
            box((t, t, s + t), (u * s / 2, 0.6 + v * s / 2, 0), WOOD, bevel=0.03)
    text("?", 2.2, (0, -1.0, -0.1), YEL, depth=0.25, shadow=True)
    sparkle((1.9, -1.6, 1.8), 0.35); sparkle((-2.0, -1.6, 1.2), 0.25, YEL)
    return "246B8F"

ICONS = {
    "Pass_VIP": vip, "Pass_CosmeticSlots": slots, "Pass_ExclusivePack": exclusive, "Pass_ExtraEmotes": emotes,
    "Product_CashSmall": cash_small, "Product_CashLarge": cash_large, "Product_XPBoost": xp,
    "Product_StyleBundle": bundle, "Product_ExtraTime": extra_time, "Product_ClearCrate": crate,
}

def setup(bg):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats.clear()
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            pass
    sc.render.resolution_x = sc.render.resolution_y = 512
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "Standard"
    sc.render.use_freestyle = True
    sc.render.line_thickness_mode = "ABSOLUTE"
    sc.render.line_thickness = 2.6
    fs = sc.view_layers[0].freestyle_settings
    ls = fs.linesets[0] if len(fs.linesets) else fs.linesets.new("Lines")
    if ls.linestyle is None: ls.linestyle = bpy.data.linestyles.new("Ink")
    ls.linestyle.color = lin(DARK)[:3]
    ls.select_by_visibility = True
    noink = bpy.data.collections.new("NoInk")
    sc.collection.children.link(noink)
    ls.select_by_collection, ls.collection, ls.collection_negation = True, noink, "EXCLUSIVE"
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    bgn = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bgn.inputs[0].default_value = (0.8, 0.85, 1, 1)
    bgn.inputs[1].default_value = 0.7
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 7.2
    cam.location = (0, -12, 2.1)
    cam.rotation_euler = (math.radians(82), 0, 0)
    sc.camera = cam
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sc.collection.objects.link(sun)
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(50), math.radians(-25), math.radians(-30))
    # background: flat colour card + lighter disc behind the subject (circle-crop safe)
    fwd = Vector((0, math.sin(cam.rotation_euler[0]), -math.cos(cam.rotation_euler[0])))
    centre = cam.location + fwd * ((4 - cam.location.y) / fwd.y)
    bpy.ops.mesh.primitive_plane_add(size=30, location=centre + fwd * 0.2, rotation=cam.rotation_euler)
    finish(bpy.context.object, bg, emit=True)
    h = bg
    lighter = "".join("%02X" % int(int(h[i:i + 2], 16) * 0.62 + 255 * 0.38) for i in (0, 2, 4))
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=3.4, depth=0.05, location=centre, rotation=cam.rotation_euler)
    finish(bpy.context.object, lighter, emit=True)

for key, build in ICONS.items():
    if ONLY and key not in ONLY:
        continue
    # build once to learn the background colour, then rebuild on a clean scene
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats.clear()
    bg = build()
    setup(bg)
    build()
    bpy.context.scene.render.filepath = os.path.join(OUT, key + ".png")
    bpy.ops.render.render(write_still=True)
    print("ICON", key)
