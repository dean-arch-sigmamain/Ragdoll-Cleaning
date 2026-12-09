# Phase 24 icon family, 2D (Dean chose 2D over the 3D test set): the flat cartoon icons of blender_icons2d.py
# (thick ink outline, cel-shaded rim, drop shadow), each placed on the shared soap-bubble badge (soapy blue disc,
# foam rim, glossy highlight, loose bubbles) that matches the soap/bubble UI. -> assets/icons/v3_2d/<Key>.png
# Run: blender -b --factory-startup --python tools/blender_icons2d_v3.py [-- Key Key ...]
# Each shape is a flat polygon with a thick dark outline, a darker rim on the lower right (cel shading),
# an optional light highlight, and the whole icon gets a small drop shadow. Drawn top-down, orthographic.
import bpy, bmesh, math, os, sys
from mathutils import Vector

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "icons", "v3_2d")
os.makedirs(OUT, exist_ok=True)
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

INK = "201A3D"
YEL, GOLD, GREEN, RED, BLUE, CYAN, WHITE, WOOD, PURPLE, DARK, NAVY, PINK, ORANGE = (
    "FFC72C", "FFB320", "3DBE6A", "E5484D", "3E7CB1", "38D6F5", "F4F6FB", "C98A4B", "9B6BFF", "2B2D42", "14213D", "FF6FA8", "FF8A2A")
OUTLINE = 0.13

def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1]

def mix(h, k, to):
    return "".join("%02X" % int(int(h[i:i + 2], 16) * (1 - k) + int(to[i:i + 2], 16) * k) for i in (0, 2, 4))

mats = {}
def mat(h):
    if h in mats: return mats[h]
    m = bpy.data.materials.new("M_" + h)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != "OUTPUT_MATERIAL": nt.nodes.remove(n)
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs[0].default_value = lin(h)
    nt.links.new(e.outputs[0], next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL").inputs[0])
    mats[h] = m
    return m

layer = [0]
def z():
    layer[0] += 1
    return layer[0] * 0.004

def mesh_obj(bm, colors):
    me = bpy.data.meshes.new("s")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("s", me)
    bpy.context.collection.objects.link(o)
    for c in colors: o.data.materials.append(mat(c))
    return o

def face_bm(pts, zz):
    bm = bmesh.new()
    vs = [bm.verts.new((x, y, zz)) for x, y in pts]
    f = bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm, faces=[f])
    return bm, f

def offset(pts, d):
    """Polygon grown outwards by d (mitred corners, capped for sharp tips)."""
    area = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    sgn = 1 if area > 0 else -1
    out, n = [], len(pts)
    for i in range(n):
        (x0, y0), (x1, y1), (x2, y2) = pts[i - 1], pts[i], pts[(i + 1) % n]
        def nrm(ax, ay, bx, by):
            dx, dy = bx - ax, by - ay
            l = math.hypot(dx, dy) or 1
            return sgn * dy / l, -sgn * dx / l
        n1, n2 = nrm(x0, y0, x1, y1), nrm(x1, y1, x2, y2)
        bx, by = n1[0] + n2[0], n1[1] + n2[1]
        bl = math.hypot(bx, by)
        if bl < 1e-6:
            out.append((x1 + n1[0] * d, y1 + n1[1] * d))
            continue
        bx, by = bx / bl, by / bl
        cos_h = max(0.35, bx * n1[0] + by * n1[1])
        out.append((x1 + bx * d / cos_h, y1 + by * d / cos_h))
    return out

def shape(pts, col, shade=True, outline=OUTLINE, rim=0.16):
    """One flat part: ink outline + darker body + lighter inner body shifted up-left (cel shading)."""
    if outline:
        bm, f = face_bm(offset(pts, outline), z())
        mesh_obj(bm, [INK])
    bm, f = face_bm(pts, z())
    mesh_obj(bm, [mix(col, 0.32, "2A1E5C") if shade else col])
    if shade:
        bm, f = face_bm(pts, z())
        ring = bmesh.ops.inset_region(bm, faces=[f], thickness=rim, use_even_offset=True)["faces"]
        bmesh.ops.delete(bm, geom=ring, context="FACES")
        bmesh.ops.translate(bm, verts=bm.verts, vec=(-rim * 0.55, rim * 0.55, 0))
        mesh_obj(bm, [col])

def shine(pts, col, k=0.55):
    """Flat highlight shape, no outline."""
    bm, f = face_bm(pts, z())
    mesh_obj(bm, [mix(col, k, "FFFFFF")])

# ---- point generators ----
def circle_pts(cx, cy, r, n=48, ry=None, a0=0.0, a1=2 * math.pi):
    ry = ry or r
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / n), cy + ry * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n)]

def rrect_pts(cx, cy, w, h, r, rot=0.0):
    r = min(r, w / 2, h / 2)
    pts = []
    for (qx, qy, a) in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(7):
            t = math.radians(a + 90 * i / 6)
            pts.append((qx + r * math.cos(t), qy + r * math.sin(t)))
    c, s = math.cos(rot), math.sin(rot)
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in pts]

def star_pts(cx, cy, r1, r2, n=5, rot=0.0):
    return [(cx + (r1 if i % 2 == 0 else r2) * math.sin(rot + i * math.pi / n), cy + (r1 if i % 2 == 0 else r2) * math.cos(rot + i * math.pi / n)) for i in range(2 * n)]

def move(pts, dx, dy, rot=0.0, cx=0.0, cy=0.0):
    c, s = math.cos(rot), math.sin(rot)
    return [(cx + (x - cx) * c - (y - cy) * s + dx, cy + (x - cx) * s + (y - cy) * c + dy) for x, y in pts]

def circle(cx, cy, r, col, **kw): shape(circle_pts(cx, cy, r), col, **kw)
def rrect(cx, cy, w, h, r, col, rot=0.0, **kw): shape(rrect_pts(cx, cy, w, h, r, rot), col, **kw)
def sparkle(cx, cy, s, col=WHITE): shape(star_pts(cx, cy, s, s * 0.3, 4), col, shade=False, outline=0.1)

FONT = None
def text(s, size, cx, cy, col, outline=0.1, rot=0.0, _ink=False):
    global FONT
    if outline and not _ink:
        text(s, size, cx, cy, INK, outline, rot, True)
    cu = bpy.data.curves.new("t", "FONT")
    cu.body, cu.size = s, size
    if _ink: cu.offset = outline
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    try:
        FONT = FONT or bpy.data.fonts.load("C:/Windows/Fonts/ariblk.ttf")
        cu.font = FONT
    except Exception:
        pass
    o = bpy.data.objects.new("t", cu)
    bpy.context.collection.objects.link(o)
    o.location, o.rotation_euler = (cx, cy, 0), (0, 0, rot)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    o = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    me = o.data
    bm = bmesh.new()
    bm.from_mesh(me)
    zz = z()
    for v in bm.verts: v.co.z = zz
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat(col))

def badge(txt, cx, cy, col=GREEN, r=0.85, size=0.62):
    circle(cx, cy, r, col)
    text(txt, size, cx, cy - 0.02, WHITE, outline=0.07)

# ================= the icons (canvas about -3..3) =================
def vip():
    crown = [(-2.0, -0.9), (-2.25, 1.35), (-1.1, 0.35), (0, 1.75), (1.1, 0.35), (2.25, 1.35), (2.0, -0.9)]
    shape(crown, GOLD)
    shine([(-1.85, -0.2), (-2.0, 1.0), (-1.55, 0.6), (-1.5, -0.2)], GOLD)
    rrect(0, -1.15, 4.4, 0.9, 0.3, GOLD)
    for x, c in ((-1.3, RED), (0, BLUE), (1.3, GREEN)):
        circle(x, -1.15, 0.28, c)
        circle(x - 0.08, -1.07, 0.08, WHITE, shade=False, outline=0)
    for x, y in ((-2.25, 1.35), (0, 1.75), (2.25, 1.35)):
        circle(x, y + 0.15, 0.3, YEL)
    # VIP tag
    rrect(1.55, -2.1, 2.1, 0.95, 0.3, PURPLE, rot=math.radians(-8))
    text("VIP", 0.62, 1.55, -2.12, WHITE, outline=0.07, rot=math.radians(-8))
    sparkle(-2.3, 2.3, 0.45); sparkle(2.5, 2.5, 0.32, YEL)

def slots():
    rrect(-0.35, 0.1, 3.6, 4.4, 0.35, WOOD)
    rrect(-0.35, 0.0, 3.0, 3.6, 0.2, "6B3F22", shade=False)
    rrect(-0.35, 1.25, 2.9, 0.16, 0.08, "B8C0D0", shade=False, outline=0.06)
    for i, c in enumerate((BLUE, GREEN, RED)):
        x = -1.25 + i * 0.9
        shirt = [(-0.42, 0.95), (-0.15, 1.1), (0.15, 1.1), (0.42, 0.95), (0.6, 0.55), (0.38, 0.45), (0.38, -0.75), (-0.38, -0.75), (-0.38, 0.45), (-0.6, 0.55)]
        shape(move(shirt, x, 0.15), c)
    rrect(-0.35, 2.35, 3.9, 0.5, 0.2, "A86C36")
    badge("+3", 1.55, -1.6, r=0.95, size=0.75)
    sparkle(-2.55, 2.4, 0.35, YEL)

def exclusive():
    rrect(0, -1.2, 3.4, 2.2, 0.25, RED)
    rrect(0, -0.05, 3.8, 0.75, 0.22, RED)
    rrect(0, -1.2, 0.6, 2.2, 0.05, YEL, shade=False, outline=0.1)
    rrect(0, -0.05, 0.65, 0.75, 0.05, YEL, shade=False, outline=0.1)
    shape(circle_pts(0, 0.45, 1.95, ry=0.42), DARK)           # brim
    shape([(-1.25, 0.5), (-1.15, 2.55), (1.15, 2.55), (1.25, 0.5)], DARK)  # crown of the hat
    shine([(-1.0, 0.8), (-0.95, 2.3), (-0.65, 2.3), (-0.7, 0.8)], DARK, 0.35)
    rrect(0, 0.85, 2.5, 0.45, 0.08, YEL)
    sparkle(-2.4, 1.9, 0.45); sparkle(2.35, 2.4, 0.35, YEL); sparkle(2.5, 0.6, 0.25)

def emotes():
    rrect(-1.35, 0.95, 0.75, 1.9, 0.2, YEL, rot=math.radians(-35))   # arms up
    rrect(1.35, 0.95, 0.75, 1.9, 0.2, YEL, rot=math.radians(35))
    rrect(-0.42, -1.75, 0.8, 1.7, 0.15, GREEN)
    rrect(0.42, -1.75, 0.8, 1.7, 0.15, GREEN)
    rrect(0, -0.25, 1.9, 1.75, 0.2, BLUE)
    rrect(0, 1.45, 1.35, 1.25, 0.25, YEL)
    for x in (-0.28, 0.28): circle(x, 1.55, 0.12, DARK, shade=False, outline=0)
    shape(circle_pts(0, 1.2, 0.38, n=16, ry=0.25, a0=math.pi, a1=2 * math.pi), DARK, shade=False, outline=0)
    for (x, y, s) in ((-2.35, 2.0, 1.0), (2.35, 1.6, 0.8)):
        rrect(x + 0.32 * s, y + 0.55 * s, 0.16 * s, 1.2 * s, 0.05, WHITE, shade=False, outline=0.08)
        shape(circle_pts(x, y, 0.38 * s, ry=0.28 * s), WHITE, outline=0.1)
    sparkle(-2.3, -1.4, 0.4, YEL); sparkle(2.3, -1.0, 0.35, YEL)

def bill(cx, cy, rot=0.0):
    rrect(cx, cy, 3.2, 1.55, 0.18, GREEN, rot=rot)
    shape(move(circle_pts(0, 0, 0.45), cx, cy), "2FA35A", shade=False, outline=0.07)
    text("$", 0.6, cx, cy - 0.02, WHITE, outline=0.06, rot=rot)

def coin(cx, cy, r=0.62):
    circle(cx, cy, r, GOLD)
    text("$", r * 1.05, cx, cy - 0.02, "B57800", outline=0)

def cash_small():
    bill(0.2, -0.6, math.radians(-6))
    bill(0.0, 0.05, math.radians(4))
    bill(0.15, 0.7, math.radians(-3))
    coin(-1.6, -1.6); coin(-0.6, -1.95, 0.55); coin(1.75, -1.6, 0.68)
    badge("500", 1.75, 1.85, col=GOLD, r=0.95, size=0.55)

def cash_large():
    shape([(-0.6, 1.0), (-1.0, 1.9), (1.0, 1.9), (0.6, 1.0)], GREEN)                # neck
    shape(circle_pts(0, -0.45, 1.95, ry=1.75), GREEN)                               # bag
    shine(circle_pts(-0.9, 0.35, 0.55, ry=0.32), GREEN, 0.5)
    rrect(0, 1.0, 1.7, 0.42, 0.18, YEL)
    text("$", 1.9, 0, -0.55, WHITE, outline=0.11)
    coin(-1.9, -1.75); coin(1.95, -1.55, 0.7); coin(1.25, -2.15, 0.52)
    badge("1500", 1.8, 1.85, col=GOLD, r=1.0, size=0.45)

def xp():
    shape(star_pts(-0.15, 0.25, 2.55, 1.15), YEL)
    shine(star_pts(-0.15, 0.25, 1.7, 0.75)[:3] + [(-0.15, 0.25)], YEL, 0.4)
    text("2x", 1.05, -0.15, 0.4, NAVY, outline=0)
    text("XP", 0.55, -0.15, -0.45, NAVY, outline=0)
    shape([(1.4, -2.6), (2.2, -2.6), (2.2, -1.35), (2.75, -1.35), (1.8, -0.2), (0.85, -1.35), (1.4, -1.35)], GREEN)

def bundle():
    shape([(-2.3, 0.2), (-2.0, -2.1), (0.4, -2.1), (0.7, 0.2)], CYAN)               # bucket
    shine([(-1.95, 0.0), (-1.75, -1.8), (-1.45, -1.8), (-1.6, 0.0)], CYAN, 0.5)
    shape(circle_pts(-0.8, 0.2, 1.55, ry=0.4), "8CEBFF")
    rrect(0.95, 0.3, 0.32, 5.0, 0.15, GOLD, rot=math.radians(28))                 # mop stick
    hx, hy = 0.95 + 2.5 * math.sin(math.radians(28)), 0.3 - 2.5 * math.cos(math.radians(28))
    for i in range(5):
        rrect(hx - 0.6 + i * 0.27, hy - 0.45 + i * 0.14, 0.2, 0.9, 0.09, YEL, rot=math.radians(28), shade=False, outline=0.07)
    rrect(hx, hy, 1.5, 0.6, 0.18, GOLD, rot=math.radians(28))                     # mop head
    for (x, y, r) in ((-1.7, 1.4, 0.42), (-0.6, 2.0, 0.3), (-2.4, 2.35, 0.25), (1.9, 1.9, 0.34)):
        circle(x, y, r, "BFEFFF", shade=False, outline=0.08)
        circle(x - r * 0.35, y + r * 0.35, r * 0.25, WHITE, shade=False, outline=0)
    sparkle(2.5, 0.7, 0.35, YEL)

def extra_time():
    rrect(0, 2.3, 0.55, 0.6, 0.1, DARK)
    rrect(0, 2.6, 1.2, 0.45, 0.15, RED)
    circle(0, 0, 2.2, DARK)
    circle(0, 0, 1.75, WHITE, shade=False, outline=0)
    for i in range(12):
        a = i * math.pi / 6
        L = 0.32 if i % 3 == 0 else 0.18
        rrect(1.45 * math.sin(a), 1.45 * math.cos(a), 0.12, L, 0.05, DARK, rot=-a, shade=False, outline=0)
    rrect(0.3, 0.5, 0.16, 1.2, 0.08, RED, rot=math.radians(-32), shade=False, outline=0)
    rrect(-0.3, 0.2, 0.18, 0.8, 0.08, DARK, rot=math.radians(55), shade=False, outline=0)
    circle(0, 0, 0.18, DARK, shade=False, outline=0)
    badge("+60", 1.7, -1.7, r=0.98, size=0.62)

def crate():
    rrect(0, 0, 4.3, 4.3, 0.25, WOOD)
    rrect(0, 0, 3.3, 3.3, 0.12, "9FE3F7")
    shine([(-1.6, 0.6), (-1.6, 1.6), (-0.6, 1.6)], "9FE3F7", 0.6)
    shine([(-1.6, -0.4), (-1.6, 0.2), (0.2, 1.6), (0.8, 1.6)], "9FE3F7", 0.45)
    text("?", 2.6, 0.1, -0.1, YEL, outline=0.12)
    sparkle(-2.5, 2.4, 0.42); sparkle(2.5, 2.5, 0.32, YEL); sparkle(2.6, -2.4, 0.25)

ICONS = {
    "Pass_VIP": vip, "Pass_CosmeticSlots": slots, "Pass_ExclusivePack": exclusive, "Pass_ExtraEmotes": emotes,
    "Product_CashSmall": cash_small, "Product_CashLarge": cash_large, "Product_XPBoost": xp,
    "Product_StyleBundle": bundle, "Product_ExtraTime": extra_time, "Product_ClearCrate": crate,
}

# ================= Phase 5: janitor-noob gamepass icons =================
# Everything stays inside a centred disc (radius 3.25 of the 3.45 half-canvas) so a circle crop loses nothing.
LBLUE, SKIN = "4DB0FF", "FFD23F"

def disc(col=None):
    soap_badge()

SOAP, FOAM = "4DB0FF", "EAF6FF"
def soap_badge():
    circle(0, 0, 3.3, FOAM, rim=0.12)                                   # foam rim
    circle(0, 0, 2.95, SOAP, rim=0.3, outline=0.08)                      # soapy disc
    shine(circle_pts(-0.4, 0.55, 2.2, ry=1.95), SOAP, 0.12)              # soft light dome
    shine(circle_pts(-1.45, 1.75, 0.62, ry=0.3), SOAP, 0.8)              # glossy highlight
    for (x, y, r) in ((2.75, -2.05, 0.36), (3.15, -1.45, 0.2), (-2.8, -2.15, 0.27)):
        circle(x, y, r, "D8F0FF", shade=False, outline=0.07)
        circle(x - r * 0.35, y + r * 0.35, r * 0.28, WHITE, shade=False, outline=0)

def mop(x0, y0, x1, y1, stick=WOOD, head="E9EEF6"):
    a = math.atan2(y1 - y0, x1 - x0)
    L = math.hypot(x1 - x0, y1 - y0)
    rrect((x0 + x1) / 2, (y0 + y1) / 2, L, 0.22, 0.1, stick, rot=a)
    # mop head at (x1, y1): a block across the stick plus a fringe of strands past the end
    ux, uy = math.cos(a), math.sin(a)
    for k in (-0.42, -0.21, 0, 0.21, 0.42):
        rrect(x1 + ux * 0.45 - uy * k, y1 + uy * 0.45 + ux * k, 0.8, 0.2, 0.09, head, rot=a, outline=0.07)
    rrect(x1, y1, 0.4, 1.15, 0.12, head, rot=a)

def noob(cx=0.0, cy=-0.35, s=1.0, torso=BLUE, legs=GREEN, arms="down", hat="cap", hatcol=LBLUE, face=True):
    P = lambda x, y: (cx + x * s, cy + y * s)
    def R(x, y, w, h, r, col, rot=0.0, **kw):
        X, Y = P(x, y); rrect(X, Y, w * s, h * s, r * s, col, rot=rot, **kw)
    R(-0.45, -1.55, 0.85, 1.5, 0.15, legs)
    R(0.45, -1.55, 0.85, 1.5, 0.15, legs)
    if arms == "down":
        R(-1.35, -0.05, 0.75, 1.65, 0.2, SKIN); R(1.35, -0.05, 0.75, 1.65, 0.2, SKIN)
    elif arms == "up":
        R(-1.45, 0.95, 0.75, 1.7, 0.2, SKIN, rot=math.radians(-35)); R(1.45, 0.95, 0.75, 1.7, 0.2, SKIN, rot=math.radians(35))
    elif arms == "hold":   # right arm out holding something
        R(-1.35, -0.05, 0.75, 1.65, 0.2, SKIN); R(1.5, 0.25, 0.75, 1.6, 0.2, SKIN, rot=math.radians(50))
    R(0, -0.05, 1.95, 1.75, 0.2, torso)
    R(0, 1.45, 1.4, 1.25, 0.28, SKIN)
    if face:
        for x in (-0.3, 0.3):
            X, Y = P(x, 1.55); circle(X, Y, 0.12 * s, DARK, shade=False, outline=0)
        X, Y = P(0, 1.22)
        shape(circle_pts(X, Y, 0.4 * s, n=16, ry=0.26 * s, a0=math.pi, a1=2 * math.pi), DARK, shade=False, outline=0)
    if hat == "cap":
        R(0, 2.2, 1.5, 0.55, 0.25, hatcol); R(0.45, 1.98, 1.25, 0.24, 0.1, hatcol)
    elif hat == "crown":
        X, Y = P(0, 2.05)
        crown = [(-0.8, 0), (-0.95, 0.85), (-0.42, 0.42), (0, 1.0), (0.42, 0.42), (0.95, 0.85), (0.8, 0)]
        shape([(X + a * s, Y + b * s) for a, b in crown], GOLD)
        for a, b in ((-0.95, 0.85), (0, 1.0), (0.95, 0.85)):
            circle(X + a * s, Y + (b + 0.1) * s, 0.15 * s, YEL)
    elif hat == "tophat":
        X, Y = P(0, 2.05)
        shape(circle_pts(X, Y, 1.05 * s, ry=0.22 * s), DARK)
        shape([(X - 0.6 * s, Y), (X - 0.55 * s, Y + 1.25 * s), (X + 0.55 * s, Y + 1.25 * s), (X + 0.6 * s, Y)], DARK)
        R(0, 2.35, 1.15, 0.24, 0.05, RED)
    return P

def pass_vip():
    disc("FFE08A")
    P = noob(torso=GOLD, hat="crown", arms="hold")
    X, Y = P(1.95, 0.85); mop(X, Y, X + 0.6, Y - 2.6, stick=GOLD)
    rrect(-1.6, -2.35, 1.9, 0.85, 0.3, PURPLE, rot=math.radians(8))
    text("VIP", 0.58, -1.6, -2.37, WHITE, outline=0.07, rot=math.radians(8))
    sparkle(-2.2, 1.9, 0.42); sparkle(2.2, 2.1, 0.32, WHITE)

def pass_slots():
    disc("BFE3FF")
    P = noob(hat="cap", hatcol=RED)
    X, Y = P(0, 1.6)   # sunglasses
    for dx in (-0.32, 0.32): rrect(X + dx, Y, 0.55, 0.32, 0.12, DARK, outline=0.06)
    X, Y = P(0, 0.62)  # bow tie
    shape([(X, Y), (X - 0.4, Y + 0.22), (X - 0.4, Y - 0.22)], PINK, outline=0.06)
    shape([(X, Y), (X + 0.4, Y + 0.22), (X + 0.4, Y - 0.22)], PINK, outline=0.06)
    badge("x4", 1.9, -1.55, col=GREEN, r=0.85, size=0.62)
    sparkle(-2.2, 1.9, 0.38, YEL); sparkle(2.1, 1.9, 0.3, WHITE)

def pass_exclusive():
    disc("D9C6FF")
    P = noob(torso=DARK, hat="tophat", arms="hold", legs=DARK)
    X, Y = P(0, 0.3)  # white shirt + red bow tie
    shape([(X - 0.35, Y + 0.5), (X + 0.35, Y + 0.5), (X, Y - 0.6)], WHITE, outline=0.05)
    shape([(X, Y + 0.35), (X - 0.3, Y + 0.52), (X - 0.3, Y + 0.18)], RED, outline=0.04)
    shape([(X, Y + 0.35), (X + 0.3, Y + 0.52), (X + 0.3, Y + 0.18)], RED, outline=0.04)
    X, Y = P(1.95, 0.85); mop(X, Y, X + 0.6, Y - 2.6, stick=GOLD, head=PURPLE)
    sparkle(-2.25, 1.6, 0.42, YEL); sparkle(2.3, 2.0, 0.32, WHITE); sparkle(-1.9, -1.9, 0.28, WHITE)

def pass_emotes():
    disc("C6F2D5")
    P = noob(arms="up", hat="cap")
    X, Y = P(-2.0, 1.7); mop(X, Y, X - 0.35, Y - 2.9)
    for (x, y, sc) in ((-2.2, -0.9, 0.8), (2.2, 0.3, 0.9)):
        rrect(x + 0.3 * sc, y + 0.5 * sc, 0.15 * sc, 1.1 * sc, 0.05, WHITE, shade=False, outline=0.08)
        shape(circle_pts(x, y, 0.36 * sc, ry=0.27 * sc), WHITE, outline=0.1)
    sparkle(2.0, -1.9, 0.35, YEL); sparkle(-1.2, 2.5, 0.3, YEL)

ICONS.update({"Pass5_VIP": pass_vip, "Pass5_CosmeticSlots": pass_slots, "Pass5_ExclusivePack": pass_exclusive, "Pass5_ExtraEmotes": pass_emotes})

def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats.clear()
    layer[0] = 0
    global FONT
    FONT = None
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
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    sc.collection.objects.link(cam)
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 7.3
    cam.location = (0, 0, 10)
    sc.camera = cam

def drop_shadow(path, dx=9, dy=11, col=(0.06, 0.07, 0.16), a=0.35):
    im = bpy.data.images.load(path)
    W, H = im.size
    px = im.pixels[:]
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

FAMILY = {
    "Pass_VIP": pass_vip, "Pass_CosmeticSlots": pass_slots, "Pass_ExclusivePack": pass_exclusive, "Pass_ExtraEmotes": pass_emotes,
    "Product_CashSmall": cash_small, "Product_CashLarge": cash_large, "Product_XPBoost": xp,
    "Product_StyleBundle": bundle, "Product_ExtraTime": extra_time, "Product_ClearCrate": crate,
}
for key, build in FAMILY.items():
    if ONLY and key not in ONLY:
        continue
    setup()
    if key.startswith("Product_"): soap_badge()   # the pass drawings call disc() themselves
    build()
    p = os.path.join(OUT, key + ".png")
    bpy.context.scene.render.filepath = p
    bpy.ops.render.render(write_still=True)
    drop_shadow(p)
    print("ICON", key)
