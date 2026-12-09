# Phase 24 icon family: renders a 512x512 3D cartoon icon for every game pass and developer product into
# assets/icons/v3/<Key>.png. Same toon shading + thick inverted-hull ink as tools/blender_icons.py, plus the
# shared "soap bubble" badge behind every item (round soapy disc, white rim, a few bubbles), so the whole
# set reads as one family that matches the soap/bubble UI. Each picture shows exactly what the item gives.
# Run: blender -b --factory-startup --python tools/blender_icons3d.py
# Game style: chunky low-poly shapes, flat colours from the UI palette, dark outline (Freestyle).
import bpy, bmesh, math, os, sys
from mathutils import Vector

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "icons", "v3")
os.makedirs(OUT, exist_ok=True)
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

NAVY, NAVYL, YEL, GREEN, RED, BLUE, WHITE, WOOD, GOLD, GRAY, DARK = (
    "14213D", "22345E", "FFC72C", "3DBE6A", "E5484D", "3E7CB1", "F4F6FB", "C08A55", "FFB81C", "6E7686", "1B1F2A")

def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1]

mats = {}
def srgb_mix(h, k, to):  # k of the way from colour h towards colour to (hex)
    return "".join("%02X" % int(int(h[i:i + 2], 16) * (1 - k) + int(to[i:i + 2], 16) * k) for i in (0, 2, 4))

def mat(h, emit=False, alpha=1.0, metal=0.0):
    # cel shading: shadow / base / highlight bands from the light, flat colours, no reflections
    key = (h, alpha)
    if key in mats: return mats[key]
    m = bpy.data.materials.new("M_" + h)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL": nt.nodes.remove(n)
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    dif = nt.nodes.new("ShaderNodeBsdfDiffuse")
    s2r = nt.nodes.new("ShaderNodeShaderToRGB")
    bw = nt.nodes.new("ShaderNodeRGBToBW")
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation, mul.inputs[1].default_value = "MULTIPLY", 1.6
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.interpolation = "CONSTANT"
    cr.elements[0].position, cr.elements[0].color = 0.0, lin(srgb_mix(h, 0.38, "2A1E5C"))
    cr.elements[1].position, cr.elements[1].color = 0.2, lin(h)
    hi = cr.elements.new(0.62)
    hi.color = lin(srgb_mix(h, 0.45, "FFFFFF"))
    emi = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(dif.outputs[0], s2r.inputs[0])
    nt.links.new(s2r.outputs[0], bw.inputs[0])
    nt.links.new(bw.outputs[0], mul.inputs[0])
    nt.links.new(mul.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], emi.inputs[0])
    shader = emi.outputs[0]
    if alpha < 1:
        tr = nt.nodes.new("ShaderNodeBsdfTransparent")
        mix = nt.nodes.new("ShaderNodeMixShader")
        mix.inputs[0].default_value = alpha
        nt.links.new(tr.outputs[0], mix.inputs[1])
        nt.links.new(emi.outputs[0], mix.inputs[2])
        shader = mix.outputs[0]
        try: m.surface_render_method = "BLENDED"
        except Exception: pass
    nt.links.new(shader, out.inputs[0])
    mats[key] = m
    return m

def ink():
    # outline material for the inverted hull: flat dark colour, back faces only
    if "INK" in mats: return mats["INK"]
    m = bpy.data.materials.new("Ink")
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL": nt.nodes.remove(n)
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs[0].default_value = lin(INK)
    nt.links.new(e.outputs[0], next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL").inputs[0])
    m.use_backface_culling = True
    mats["INK"] = m
    return m

OUTLINE = 0.12  # world units, about 9 px at 512 (bold cartoon ink)
def finish(o, h, bevel=0.0, outline=OUTLINE, **kw):
    o.data.materials.clear()
    o.data.materials.append(mat(h, **kw))
    if bevel:
        b = o.modifiers.new("Bevel", "BEVEL")
        b.width, b.segments = bevel, 2
    if outline:
        o.data.materials.append(ink())
        sol = o.modifiers.new("Outline", "SOLIDIFY")
        sol.thickness, sol.offset, sol.use_flip_normals, sol.material_offset = outline, 1.0, True, 1
        sol.use_even_offset = True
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

def text(s, size, loc, h, depth=0.12, rot=(math.pi / 2, 0, 0), shadow=None, outline=0.07):
    cu = bpy.data.curves.new("t", "FONT")
    cu.body, cu.size, cu.extrude = s, size, depth
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    try:
        cu.font = bpy.data.fonts.load("C:/Windows/Fonts/ariblk.ttf")
    except Exception:
        pass
    o = bpy.data.objects.new("t", cu)
    bpy.context.collection.objects.link(o)
    o.location, o.rotation_euler = loc, rot
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    o = bpy.context.object
    return finish(o, h, outline=min(outline, size * 0.055))

def sparkle(loc, s, h=WHITE):
    prism(star_pts(s, s * 0.28, 4), 0.06, loc, h, bevel=0)

def badge(txt, loc, h=GREEN, r=0.85, size=0.75):
    cyl(r, 0.25, loc, h, rot=(math.pi / 2, 0, 0), verts=32)
    text(txt, size, (loc[0], loc[1] - 0.16, loc[2]), WHITE, depth=0.05)

SOAP, SOAPD, FOAM = "4DB0FF", "2A8BE0", "EAF6FF"
def backdrop(tint=SOAP):
    # the family badge: a soapy disc behind the item, white foam rim, a glossy highlight and loose bubbles
    # placed so that, seen from the camera (16 deg to the side), the disc is centred in the frame
    cyl(2.95, 0.2, (-0.55, 2.45, -0.3), FOAM, rot=(math.pi / 2, 0, 0), verts=48, bevel=0.05)   # foam rim
    cyl(2.62, 0.3, (-0.52, 2.2, -0.28), tint, rot=(math.pi / 2, 0, 0), verts=48, bevel=0.08, outline=0)
    ball(0.42, (-1.9, 1.95, 1.25), FOAM, scale=(1.0, 0.3, 0.55), outline=0)          # glossy highlight
    for (x, z, r) in ((2.55, -1.85, 0.32), (2.95, -1.25, 0.18), (-2.7, -1.95, 0.24)):
        ball(r, (x, 1.0, z), "D8F0FF", alpha=0.75)
        ball(r * 0.28, (x - r * 0.35, 0.95 - r, z + r * 0.35), "FFFFFF", outline=0)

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
    box((2.4, 0.35, 1.05), (0.9, -1.8, -1.85), "9B6BFF", bevel=0.15)                  # VIP plate
    text("VIP", 0.8, (0.9, -2.05, -1.85), WHITE, depth=0.1)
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
    # what the pack gives: Tuxedo Janitor outfit, Top Hat and the Royal Mop skin
    box((2.2, 1.0, 2.3), (-0.2, 0.2, -1.05), DARK)                                  # tuxedo jacket
    box((1.25, 1.0, 1.05), (-0.2, 0.2, 0.62), YEL)                                   # janitor head
    box((0.16, 0.05, 0.2), (-0.45, -0.32, 0.7), "1B1F2A", bevel=0, outline=0)       # eyes + smile
    box((0.16, 0.05, 0.2), (0.05, -0.32, 0.7), "1B1F2A", bevel=0, outline=0)
    box((0.55, 0.05, 0.1), (-0.2, -0.32, 0.4), "1B1F2A", bevel=0, outline=0)
    prism([(-0.45, 1.1), (0.45, 1.1), (0, -0.4)], 0.2, (-0.2, -0.38, -0.95), WHITE)   # shirt front
    prism([(-0.5, 0.18), (0, 0), (-0.5, -0.18)], 0.22, (-0.2, -0.52, 0.02), RED, bevel=0.02)  # bow tie
    prism([(0.5, 0.18), (0, 0), (0.5, -0.18)], 0.22, (-0.2, -0.52, 0.02), RED, bevel=0.02)
    ball(0.1, (-0.2, -0.6, 0.02), RED, outline=0.04)
    for z in (-0.75, -1.35):
        ball(0.09, (-0.2, -0.52, z), YEL, outline=0.04)                               # gold buttons
    cyl(1.15, 0.14, (-0.2, 0.2, 1.2), DARK, verts=24)                                 # top hat brim
    cyl(0.72, 1.2, (-0.2, 0.2, 1.85), DARK, verts=24, r2=0.78)
    cyl(0.75, 0.26, (-0.2, 0.2, 1.4), "9B6BFF", verts=24, bevel=0.02)                 # purple band
    cyl(0.1, 4.2, (1.55, -0.3, 0.05), GOLD, rot=(0, math.radians(-14), 0), verts=10, metal=0.4)   # royal mop
    box((1.2, 0.55, 0.38), (2.03, -0.3, -1.95), "9B6BFF", rot=(0, math.radians(-14), 0))
    for i in range(6):
        cyl(0.07, 0.55, (1.55 + i * 0.19, -0.3, -2.28 + i * 0.045), YEL, rot=(0, math.radians(-14), 0), verts=6, bevel=0)
    ball(0.22, (1.05, -0.3, 2.1), GOLD, metal=0.4)                                    # crown knob on the handle
    sparkle((-2.2, -1, 1.7), 0.35, YEL); sparkle((2.2, -1, 1.6), 0.28)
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
    badge("500", (1.55, -1.3, 1.45), h=GOLD, size=0.62, r=0.95)
    return "2A8C4A"

def cash_large():
    ball(1.55, (0, 0.2, -0.5), GREEN, scale=(1, 0.9, 1))                       # money bag
    cyl(0.55, 0.8, (0, 0.2, 1.05), GREEN, r2=0.85, verts=16)
    cyl(0.62, 0.25, (0, 0.2, 0.75), YEL, verts=16)
    text("$", 1.5, (0, -1.25, -0.5), WHITE, depth=0.1)
    coin((-1.6, -1.0, -1.6)); coin((1.7, -1.0, -1.5), 0.6); coin((1.25, -1.2, -1.95), 0.45)
    badge("1500", (1.5, -1.6, 1.55), h=GOLD, size=0.5, r=1.0)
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

INK = "201A3D"   # outline colour (dark indigo, like the reference pack)

def setup():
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
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.use_freestyle = False
    sc.render.line_thickness_mode = "ABSOLUTE"
    noink = bpy.data.collections.new("NoInk")
    sc.collection.children.link(noink)
    fs = sc.view_layers[0].freestyle_settings
    fs.crease_angle = math.radians(140)
    while len(fs.linesets): fs.linesets.remove(fs.linesets[0])
    for name, thick, kinds in (("Outer", 11.0, ("silhouette", "border", "external_contour")), ("Inner", 3.5, ("crease",))):
        ls = fs.linesets.new(name)
        ls.select_by_visibility = ls.select_by_edge_types = True
        for k in ("silhouette", "border", "crease", "external_contour", "contour"):
            setattr(ls, "select_" + k, k in kinds)
        ls.select_by_collection, ls.collection, ls.collection_negation = True, noink, "EXCLUSIVE"
        ls.linestyle = bpy.data.linestyles.new(name)
        ls.linestyle.color = lin(INK)[:3]
        ls.linestyle.thickness = thick
        ls.linestyle.caps = "ROUND"
    w = bpy.data.worlds.new("W")
    sc.world = w
    w.use_nodes = True
    next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[1].default_value = 0.0
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 6.7
    az, el = math.radians(16), math.radians(14)
    cam.location = Vector((12 * math.sin(az) * math.cos(el), -12 * math.cos(az) * math.cos(el), 12 * math.sin(el) + 0.15))
    aim = bpy.data.objects.new("Aim", None)
    sc.collection.objects.link(aim)
    aim.location = (0, 0, 0.05)
    tc = cam.constraints.new("TRACK_TO")
    tc.target, tc.track_axis, tc.up_axis = aim, "TRACK_NEGATIVE_Z", "UP_Y"
    sc.camera = cam
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sc.collection.objects.link(sun)
    sun.data.energy = 2.2
    sun.data.use_shadow = False
    sun.rotation_euler = (math.radians(40), math.radians(-35), math.radians(-25))  # light from the upper left

def drop_shadow(path, dx=8, dy=10, col=(0.06, 0.07, 0.16), a=0.35):
    # soft-less offset shadow under the icon, like the reference pack (works on light and dark UI)
    im = bpy.data.images.load(path)
    W, H = im.size
    px = list(im.pixels)
    out = [0.0] * (W * H * 4)
    for y in range(H):
        for x in range(W):
            i = (y * W + x) * 4
            sx, sy = x - dx, y + dy
            sa = px[(sy * W + sx) * 4 + 3] * a if 0 <= sx < W and 0 <= sy < H else 0.0
            fa = px[i + 3]
            oa = fa + sa * (1 - fa)
            if oa > 0:
                for c in range(3):
                    out[i + c] = (px[i + c] * fa + col[c] * sa * (1 - fa)) / oa
            out[i + 3] = oa
    im.pixels = out
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()

for key, build in ICONS.items():
    if ONLY and key not in ONLY:
        continue
    setup()
    backdrop()
    build()
    p = os.path.join(OUT, key + ".png")
    bpy.context.scene.render.filepath = p
    bpy.ops.render.render(write_still=True)
    drop_shadow(p)
    print("ICON", key)
