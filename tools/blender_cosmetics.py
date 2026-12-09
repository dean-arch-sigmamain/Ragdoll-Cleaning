# Cosmetics v2 (master quality overhaul): real modelled accessories instead of Studio primitive Parts.
# Run: blender -b assets/RagdollJanitor.blend --python tools/blender_cosmetics.py
# Collection "CosmeticsV2". 1 Blender metre = 1 stud. Every cosmetic is modelled around the centre of the body
# part it sits on (Head = 1.2 stud cube, Torso = 2.1 x 1.1 x 2 studs), character facing -Y (Studio -Z),
# Studio = (-bx, bz, by). Cosmetic n is moved n*6 m along X; its marker K_<Id>_Origin sits on that centre so
# Studio can rebuild the offsets exactly. Part names: K_<Id>_<Part>_c<HEX>_m<Material>[_t<transparency %>].
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

COL = "CosmeticsV2"
if COL in bpy.data.collections:
    col = bpy.data.collections[COL]
    for o in list(col.objects):
        bpy.data.objects.remove(o, do_unlink=True)
else:
    col = bpy.data.collections.new(COL)
    bpy.context.scene.collection.children.link(col)

made = []
slot = [0]
TAU = math.pi * 2


def M(center=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    return (Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y')
            @ Matrix.Rotation(rot[0], 4, 'X') @ Matrix.Diagonal((*scale, 1)))


def part(cid, name, hexc, mat, builders, smooth=False, bevel=0.0, transp=0):
    bm = bmesh.new()
    for b in builders if isinstance(builders, (list, tuple)) else [builders]:
        b(bm)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = smooth
    nm = f"K_{cid}_{name}_c{hexc}_m{mat}" + (f"_t{int(transp * 100)}" if transp else "")
    me = bpy.data.meshes.new(nm)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(nm, me)
    col.objects.link(ob)
    centre = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
    me.transform(Matrix.Translation(-centre))
    ob.location = centre + Vector((slot[0] * 6.0, 0, 0))
    if bevel > 0:
        m = ob.modifiers.new("Bevel", 'BEVEL')
        m.width = bevel
        m.segments = 2
        m.limit_method = 'ANGLE'
        m.angle_limit = math.radians(40)
    made.append(ob)
    return ob


def origin(cid):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=0.05)
    me = bpy.data.meshes.new(f"K_{cid}_Origin")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(f"K_{cid}_Origin", me)
    col.objects.link(ob)
    ob.location = Vector((slot[0] * 6.0, 0, 0))
    made.append(ob)


# ---------------- shape builders (all return fn(bm)) ----------------
def box(size, center=(0, 0, 0), rot=(0, 0, 0)):
    return lambda bm: bmesh.ops.create_cube(bm, size=1.0, matrix=M(center, rot, size))


def cyl(r, h, seg=24, center=(0, 0, 0), rot=(0, 0, 0), r2=None, caps=True):
    return lambda bm: bmesh.ops.create_cone(bm, cap_ends=caps, segments=seg, radius1=r,
                                            radius2=r if r2 is None else r2, depth=h, matrix=M(center, rot))


def sphere(r, center=(0, 0, 0), scale=(1, 1, 1), seg=20, rings=12, rot=(0, 0, 0)):
    return lambda bm: bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r, matrix=M(center, rot, scale))


def dome(r, center=(0, 0, 0), scale=(1, 1, 1), seg=24, rings=12, cut=0.0):
    """Upper part of a sphere (z >= cut*r), bottom closed."""
    def b(bm):
        tmp = bmesh.new()
        bmesh.ops.create_uvsphere(tmp, u_segments=seg, v_segments=rings, radius=r)
        bmesh.ops.bisect_plane(tmp, geom=tmp.verts[:] + tmp.edges[:] + tmp.faces[:], plane_co=(0, 0, cut * r),
                               plane_no=(0, 0, 1), clear_inner=True)
        edges = [e for e in tmp.edges if e.is_boundary]
        bmesh.ops.holes_fill(tmp, edges=edges)
        bmesh.ops.transform(tmp, matrix=M(center, (0, 0, 0), scale), verts=tmp.verts)
        me = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me)
        tmp.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    return b


def torus(R, r, seg=32, sides=10, center=(0, 0, 0), rot=(0, 0, 0), arc=(0.0, TAU), scale=(1, 1, 1), section=(1, 1)):
    """Ring of radius R around local Z, tube radius r. arc limits the sweep (open ends capped)."""
    def b(bm):
        mat = M(center, rot, scale)
        full = abs(arc[1] - arc[0] - TAU) < 1e-6
        n = seg if full else seg + 1
        rings = []
        for i in range(n):
            a = arc[0] + (arc[1] - arc[0]) * i / seg
            ring = []
            for j in range(sides):
                t = TAU * j / sides
                rr = R + r * math.cos(t) * section[0]
                ring.append(bm.verts.new(mat @ Vector((rr * math.cos(a), rr * math.sin(a), r * math.sin(t) * section[1]))))
            rings.append(ring)
        for i in range(n if full else n - 1):
            a, c = rings[i], rings[(i + 1) % n]
            for j in range(sides):
                bm.faces.new((a[j], a[(j + 1) % sides], c[(j + 1) % sides], c[j]))
        if not full:
            bm.faces.new(rings[0][::-1])
            bm.faces.new(rings[-1])
    return b


def tube(points, radii, sides=10, cap=True):
    """Swept circle along a 3D polyline; radii per point (tapers)."""
    def b(bm):
        pts = [Vector(p) for p in points]
        rings = []
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            ref = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
            u = t.cross(ref).normalized()
            v = t.cross(u).normalized()
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rings.append([bm.verts.new(p + (u * math.cos(TAU * j / sides) + v * math.sin(TAU * j / sides)) * r)
                          for j in range(sides)])
        for i in range(len(rings) - 1):
            a, c = rings[i], rings[i + 1]
            for j in range(sides):
                bm.faces.new((a[j], a[(j + 1) % sides], c[(j + 1) % sides], c[j]))
        if cap:
            bm.faces.new(rings[0][::-1])
            bm.faces.new(rings[-1])
    return b


def band(half, rc, z0, z1, thick, seg=6, out_round=0.0):
    """Rounded-square ring hugging a cube head: inner half-width `half`, corner radius rc, from z0 to z1."""
    def b(bm):
        path = []  # (point, outward normal) around the rounded square, inner edge
        corners = [(1, 1), (-1, 1), (-1, -1), (1, -1)]
        start = [0, math.pi / 2, math.pi, 3 * math.pi / 2]
        for (sx, sy), a0 in zip(corners, start):
            cx, cy = sx * (half - rc), sy * (half - rc)
            for k in range(seg + 1):
                a = a0 + (math.pi / 2) * k / seg
                n = Vector((math.cos(a), math.sin(a), 0))
                path.append((Vector((cx, cy, 0)) + n * rc, n))
        prof = [(0, z0), (thick, z0 + out_round), (thick, z1 - out_round), (0, z1)]
        rings = [[bm.verts.new(p + n * dx + Vector((0, 0, dz))) for dx, dz in prof] for p, n in path]
        N = len(rings)
        for i in range(N):
            a, c = rings[i], rings[(i + 1) % N]
            for j in range(len(prof)):
                bm.faces.new((a[j], a[(j + 1) % len(prof)], c[(j + 1) % len(prof)], c[j]))
    return b


def arcshell(R, a0, a1, z0, z1, thick, seg=20, center=(0, 0, 0)):
    """Curved shell: part of a vertical cylinder of radius R (angles in radians, 0 = +X), with thickness."""
    def b(bm):
        cx, cy, cz = center
        inner, outer = [], []
        for i in range(seg + 1):
            a = a0 + (a1 - a0) * i / seg
            for lst, rr in ((inner, R), (outer, R + thick)):
                lst.append((bm.verts.new((cx + rr * math.cos(a), cy + rr * math.sin(a), cz + z0)),
                            bm.verts.new((cx + rr * math.cos(a), cy + rr * math.sin(a), cz + z1))))
        for i in range(seg):
            for lst in (inner, outer):
                lo0, hi0 = lst[i]
                lo1, hi1 = lst[i + 1]
                bm.faces.new((lo0, lo1, hi1, hi0))
            bm.faces.new((inner[i][1], inner[i + 1][1], outer[i + 1][1], outer[i][1]))
            bm.faces.new((inner[i][0], outer[i][0], outer[i + 1][0], inner[i + 1][0]))
        for i in (0, seg):
            bm.faces.new((inner[i][0], inner[i][1], outer[i][1], outer[i][0]))
    return b


def hollow_bucket(r_bot, r_top, h, wall, center, seg=28):
    """Open-top tapered tub with real wall thickness and a floor."""
    def b(bm):
        cx, cy, cz = center
        def ring(r, z):
            return [bm.verts.new((cx + r * math.cos(TAU * i / seg), cy + r * math.sin(TAU * i / seg), cz + z)) for i in range(seg)]
        ob, ot = ring(r_bot, 0), ring(r_top, h)
        it, ib = ring(r_top - wall, h), ring(r_bot - wall, wall)
        for a, c in ((ob, ot), (ot, it), (it, ib)):
            for i in range(seg):
                bm.faces.new((a[i], a[(i + 1) % seg], c[(i + 1) % seg], c[i]))
        bm.faces.new(ob[::-1])
        bm.faces.new(ib)
    return b


def nxt():
    slot[0] += 1


HT = 0.6  # head top / face plane distance from the head centre

# ---------------- cosmetics ----------------
def safety_goggles():
    cid = "SafetyGoggles"
    origin(cid)
    z = 0.12
    # elastic strap hugging the cube head, with a stitched centre line
    part(cid, "Strap", "2E3442", "SmoothPlastic", band(0.6, 0.12, z - 0.09, z + 0.09, 0.05, out_round=0.02), smooth=True)
    part(cid, "Stitch", "FFC72C", "SmoothPlastic", band(0.6, 0.12, z - 0.012, z + 0.012, 0.058), smooth=True)
    # chunky yellow safety frame: two rounded eye cups joined by a nose bridge
    cups = []
    for sx in (-1, 1):
        cups.append(torus(0.2, 0.065, 28, 10, (sx * 0.27, -0.72, z), (math.pi / 2, 0, 0), scale=(1.12, 1, 0.92)))
        cups.append(cyl(0.255, 0.12, 28, (sx * 0.27, -0.65, z), (math.pi / 2, 0, 0), r2=0.25))
    part(cid, "Frame", "FFC233", "SmoothPlastic", cups + [box((0.2, 0.12, 0.1), (0, -0.7, z + 0.02))], smooth=True)
    part(cid, "Vents", "E0A21E", "SmoothPlastic",
         [box((0.06, 0.02, 0.05), (sx * (0.27 + dx), -0.77 + 0.0, z + 0.2)) for sx in (-1, 1) for dx in (-0.08, 0, 0.08)])
    # domed lenses, see-through blue
    part(cid, "Lens", "9ADCFF", "Glass",
         [sphere(0.2, (sx * 0.27, -0.75, z), (1.12, 0.35, 0.92), 20, 10) for sx in (-1, 1)], smooth=True, transp=0.35)
    # stylised glints
    part(cid, "Glint", "FFFFFF", "Neon",
         [box((0.05, 0.012, 0.13), (sx * 0.27 - 0.08, -0.818, z + 0.04), (0, math.radians(-30), 0)) for sx in (-1, 1)] +
         [box((0.025, 0.012, 0.05), (sx * 0.27 - 0.01, -0.82, z + 0.1), (0, math.radians(-30), 0)) for sx in (-1, 1)], transp=0.15)
    nxt()


def hazmat_visor():
    cid = "HazmatSuit"
    origin(cid)
    R = 0.88  # clears the cube head corners (0.85)
    yel, dark = "E8D33A", "B9A21F"
    va = math.radians(62)  # visor half-angle around the front (-Y = -90 deg)
    f0, f1 = -math.pi / 2 - va, -math.pi / 2 + va
    # hood: back/side shell, strips above and below the visor, rounded top
    part(cid, "Hood", yel, "Fabric", [arcshell(R, f1, f0 + TAU, -0.62, 0.48, 0.07, 36),
                                      arcshell(R, f0, f1, 0.36, 0.48, 0.07, 20),
                                      arcshell(R, f0, f1, -0.62, -0.38, 0.07, 20),
                                      dome(R + 0.07, (0, 0, 0.48), (1, 1, 0.55), 32, 16)], smooth=True)
    # curved visor window, thick clear plastic
    part(cid, "Visor", "A6E4FF", "Glass", arcshell(R + 0.01, f0, f1, -0.38, 0.36, 0.05, 24), smooth=True, transp=0.35)
    # rubber gasket around the window
    gas = [arcshell(R + 0.06, f0, f1, 0.33, 0.41, 0.05, 24), arcshell(R + 0.06, f0, f1, -0.41, -0.33, 0.05, 24)]
    for a in (f0, f1):
        gas.append(box((0.1, 0.1, 0.82), (math.cos(a) * (R + 0.08), math.sin(a) * (R + 0.08), -0.01), (0, 0, a)))
    part(cid, "Gasket", "2E3442", "SmoothPlastic", gas, smooth=True)
    # respirator filters at the chin + neck seal ring
    filt = []
    for sx in (-1, 1):
        filt.append(cyl(0.16, 0.14, 20, (sx * 0.38, -0.86, -0.5), (math.radians(80), 0, sx * math.radians(25))))
    part(cid, "Filters", "4A4F5C", "SmoothPlastic", filt, smooth=True, bevel=0.02)
    part(cid, "FilterCaps", "E5484D", "SmoothPlastic",
         [cyl(0.11, 0.05, 20, (sx * 0.4, -0.95, -0.52), (math.radians(80), 0, sx * math.radians(25))) for sx in (-1, 1)], smooth=True)
    part(cid, "NeckSeal", dark, "SmoothPlastic", torus(R + 0.05, 0.07, 36, 10, (0, 0, -0.62)), smooth=True)
    # biohazard-ish hazard tag on the forehead strip
    part(cid, "Tag", "1B1B22", "SmoothPlastic", box((0.34, 0.03, 0.09), (0, -(R + 0.08), 0.42)), bevel=0.01)
    nxt()


def neon_bucket():
    cid = "NeonBucket"
    origin(cid)
    base = HT - 0.02
    tilt = (math.radians(-8), math.radians(6), 0)
    def T(p):  # tilt around the bucket base, a jaunty angle
        return tuple(M((0, 0, base), tilt) @ Vector((p[0], p[1], p[2] - base)))
    rb, rt, h = 0.5, 0.62, 0.78
    # translucent glowing plastic tub with real wall thickness
    def tub(bm):
        tmp = bmesh.new()
        hollow_bucket(rb, rt, h, 0.06, (0, 0, 0), 32)(tmp)
        bmesh.ops.transform(tmp, matrix=M((0, 0, base), tilt), verts=tmp.verts)
        me = bpy.data.meshes.new("tmp"); tmp.to_mesh(me); tmp.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)
    part(cid, "Tub", "2AD99A", "Glass", tub, smooth=True, transp=0.2)
    # neon rim, base ring and two neon stripes: controlled glow, not the whole bucket
    part(cid, "Rim", "5CFFC8", "Neon", torus(rt + 0.005, 0.05, 40, 10, T((0, 0, base + h)), tilt), smooth=True)
    part(cid, "Stripes", "B8FF3D", "Neon", [torus(rb + (rt - rb) * k + 0.012, 0.02, 40, 6, T((0, 0, base + h * k)), tilt)
                                             for k in (0.32, 0.5)], smooth=True)
    part(cid, "Base", "1B2B4B", "SmoothPlastic", torus(rb + 0.01, 0.045, 40, 8, T((0, 0, base + 0.03)), tilt), smooth=True)
    # metal wire handle on two lugs
    lug = [cyl(0.07, 0.08, 14, T((sx * (rt - 0.02), 0, base + h - 0.12)), (tilt[0], math.pi / 2 + tilt[1], 0)) for sx in (-1, 1)]
    part(cid, "Lugs", "1B2B4B", "SmoothPlastic", lug, smooth=True)
    part(cid, "Handle", "D9DEE7", "Metal", torus(rt + 0.02, 0.025, 28, 8, T((0, 0, base + h - 0.12)),
                                                 (math.pi / 2 + tilt[0], tilt[1], 0), arc=(math.radians(5), math.radians(175)),
                                                 scale=(1, 1.05, 1)), smooth=True)
    # soapy water + bubbles spilling over
    part(cid, "Suds", "E9FBFF", "SmoothPlastic",
         [cyl(rt - 0.07, 0.04, 32, T((0, 0, base + h - 0.1)), tilt)] +
         [sphere(r, T(c)) for r, c in ((0.13, (0.18, 0.1, base + h - 0.02)), (0.1, (-0.2, -0.15, base + h - 0.03)),
                                       (0.08, (0.02, -0.28, base + h)), (0.11, (-0.1, 0.25, base + h - 0.02)))], smooth=True)
    part(cid, "Bubbles", "BDEBFF", "Glass", [sphere(r, T(c), seg=16, rings=10) for r, c in
                                             ((0.09, (0.35, -0.2, base + h + 0.18)), (0.06, (0.5, -0.05, base + h + 0.36)),
                                              (0.05, (0.22, 0.05, base + h + 0.45)))], smooth=True, transp=0.35)
    nxt()


def clean_cap():
    cid = "CleanCap"
    origin(cid)
    blue, dark = "3E7CB1", "2C5A85"
    b0 = HT - 0.13  # crown base: a round six-panel crown that covers the cube head corners (0.85 radius)
    part(cid, "Crown", blue, "Fabric", dome(0.9, (0, 0.04, b0), (1, 1, 0.6), 40, 16), smooth=True)
    seams = [torus(0.9, 0.018, 32, 6, (0, 0.04, b0), (math.pi / 2, 0, a), arc=(0.05, math.pi - 0.05), scale=(1, 0.6, 1))
             for a in (0, math.pi / 3, 2 * math.pi / 3)]
    part(cid, "Seams", dark, "Fabric", seams, smooth=True)
    part(cid, "Band", dark, "Fabric", torus(0.9, 0.05, 40, 8, (0, 0.04, b0 + 0.02)), smooth=True)
    part(cid, "Button", dark, "Fabric", sphere(0.08, (0, 0.04, b0 + 0.55), (1, 1, 0.6)), smooth=True)
    def brim(bm):
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0, matrix=M((0, -1.0, b0 + 0.02), (math.radians(-6), 0, 0), (1.2, 0.7, 0.07)))
        bmesh.ops.subdivide_edges(tmp, edges=[e for e in tmp.edges if abs((e.verts[0].co - e.verts[1].co).x) > 0.5], cuts=6)
        for v in tmp.verts:  # round the front edge and bend the sides down like a worn-in cap
            v.co.z -= (v.co.x ** 2) * 0.2
            if v.co.y < -1.0:
                v.co.y += (v.co.x ** 2) * 0.45
        me = bpy.data.meshes.new("tmp"); tmp.to_mesh(me); tmp.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)
    part(cid, "Brim", dark, "Fabric", brim, bevel=0.03)
    # white bubble logo on the front panel
    lz, ly = b0 + 0.24, -0.78
    part(cid, "Logo", "FFFFFF", "SmoothPlastic", [cyl(0.15, 0.04, 24, (0, ly, lz), (math.radians(65), 0, 0)),
                                                   cyl(0.06, 0.04, 18, (0.17, ly + 0.05, lz + 0.13), (math.radians(60), 0, 0))], smooth=True)
    part(cid, "LogoDrop", "3DBE6A", "SmoothPlastic", cyl(0.08, 0.05, 18, (0, ly - 0.01, lz), (math.radians(65), 0, 0)), smooth=True)
    nxt()


def duck_hat():
    cid = "RubberDuckHat"
    origin(cid)
    y = "FFD23F"
    part(cid, "Body", y, "SmoothPlastic", [sphere(0.5, (0, 0.08, HT + 0.32), (1.05, 1.2, 0.72), 28, 16),
                                           sphere(0.18, (0, 0.62, HT + 0.5), (0.8, 1.2, 1), 16, 10)], smooth=True)  # tail flick
    part(cid, "Head", y, "SmoothPlastic", sphere(0.32, (0, -0.32, HT + 0.84), (1, 1, 1), 24, 14), smooth=True)
    part(cid, "Wings", "F2C230", "SmoothPlastic", [sphere(0.24, (sx * 0.47, 0.12, HT + 0.36), (0.35, 1.1, 0.7)) for sx in (-1, 1)], smooth=True)
    part(cid, "Beak", "FF8A1A", "SmoothPlastic", [sphere(0.17, (0, -0.62, HT + 0.8), (1.0, 1.1, 0.32)),
                                                   sphere(0.14, (0, -0.58, HT + 0.73), (0.9, 0.9, 0.26))], smooth=True)
    part(cid, "Eyes", "1B1B22", "SmoothPlastic", [sphere(0.065, (sx * 0.15, -0.58, HT + 0.95)) for sx in (-1, 1)], smooth=True)
    part(cid, "Glints", "FFFFFF", "SmoothPlastic", [sphere(0.022, (sx * 0.15 - 0.02, -0.63, HT + 0.98)) for sx in (-1, 1)], smooth=True)
    part(cid, "Cheeks", "FF9AA2", "SmoothPlastic", [sphere(0.06, (sx * 0.24, -0.55, HT + 0.84), (1, 0.4, 0.6)) for sx in (-1, 1)], smooth=True)
    nxt()


def top_hat():
    cid = "TopHat"
    origin(cid)
    blk = "1B1B22"
    part(cid, "Crown", blk, "Fabric", [cyl(0.5, 0.86, 32, (0, 0, HT + 0.5), r2=0.54), cyl(0.54, 0.04, 32, (0, 0, HT + 0.95))],
         smooth=True, bevel=0.03)
    # brim with upturned sides
    def brim(bm):
        tmp = bmesh.new()
        bmesh.ops.create_cone(tmp, cap_ends=True, segments=40, radius1=0.9, radius2=0.9, depth=0.06, matrix=M((0, 0, HT + 0.07)))
        for v in tmp.verts:
            v.co.z += (abs(v.co.x) / 0.9) ** 2 * 0.12
        me = bpy.data.meshes.new("tmp"); tmp.to_mesh(me); tmp.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)
    part(cid, "Brim", blk, "Fabric", [brim, torus(0.9, 0.04, 40, 8, (0, 0, HT + 0.07))], smooth=True)
    part(cid, "Band", "E5484D", "Fabric", cyl(0.515, 0.17, 32, (0, 0, HT + 0.2), r2=0.52), smooth=True)
    part(cid, "Buckle", "FFC72C", "Metal", [box((0.2, 0.05, 0.19), (0, -0.53, HT + 0.2))], bevel=0.02)
    part(cid, "BuckleHole", blk, "SmoothPlastic", box((0.1, 0.06, 0.09), (0, -0.54, HT + 0.2)))
    # a tiny feather of mop strings tucked into the band
    part(cid, "MopTuft", "EDEFF2", "Fabric", [tube([(0.42, -0.25, HT + 0.22), (0.5 + 0.03 * k, -0.2, HT + 0.5), (0.58 + 0.06 * k, -0.12 + 0.04 * k, HT + 0.72)],
                                                   [0.035, 0.03, 0.012], 6) for k in range(-1, 2)], smooth=True)
    nxt()


def crown_of_suds():
    cid = "CrownOfSuds"
    origin(cid)
    gold = "FFC72C"
    part(cid, "Band", gold, "Metal", band(0.6, 0.15, HT - 0.22, HT + 0.08, 0.07, out_round=0.02), smooth=True)
    spikes = []
    for i in range(8):
        a = TAU * i / 8 + math.pi / 8
        rx, ry = math.cos(a), math.sin(a)
        k = 0.63 / max(abs(rx), abs(ry)) * 0.98  # sit on the rounded-square band
        p = (rx * k, ry * k, HT + 0.08)
        spikes.append(cyl(0.11, 0.34, 4, (p[0], p[1], p[2] + 0.17), (0, 0, a + math.pi / 4), r2=0.01))
    part(cid, "Points", gold, "Metal", spikes, bevel=0.015)
    tips = []
    for i in range(8):
        a = TAU * i / 8 + math.pi / 8
        rx, ry = math.cos(a), math.sin(a)
        k = 0.63 / max(abs(rx), abs(ry)) * 0.98
        tips.append(sphere(0.055, (rx * k, ry * k, HT + 0.43)))
    part(cid, "PointTips", "FFE58A", "Metal", tips, smooth=True)
    part(cid, "Gems", "3E9BE5", "Glass", [sphere(0.075, (sx * 0.33, -0.68, HT - 0.07), (1, 0.5, 1.2)) for sx in (-1, 0, 1)], smooth=True, transp=0.1)
    # foam piled inside the crown, bubbles floating up
    part(cid, "Foam", "F4FBFF", "SmoothPlastic", [sphere(r, c) for r, c in ((0.36, (0, 0, HT + 0.12)), (0.25, (0.25, 0.2, HT + 0.18)),
                                                                          (0.24, (-0.27, 0.15, HT + 0.16)), (0.22, (0.15, -0.28, HT + 0.14)),
                                                                          (0.2, (-0.2, -0.25, HT + 0.15)), (0.18, (0, 0.02, HT + 0.44)))], smooth=True)
    part(cid, "Bubbles", "BDEBFF", "Glass", [sphere(r, c, seg=16, rings=10) for r, c in ((0.12, (0.32, -0.1, HT + 0.7)), (0.08, (-0.25, 0.2, HT + 0.75)),
                                                                                 (0.06, (0.05, 0.3, HT + 0.92)))], smooth=True, transp=0.35)
    nxt()


def sweatband():
    cid = "Sweatband"
    origin(cid)
    part(cid, "Band", "E5484D", "Fabric", band(0.6, 0.14, 0.18, 0.44, 0.07, out_round=0.04), smooth=True)
    part(cid, "Stripes", "FFFFFF", "Fabric", [band(0.6, 0.14, z, z + 0.035, 0.074) for z in (0.23, 0.37)], smooth=True)
    part(cid, "Logo", "FFFFFF", "SmoothPlastic", [cyl(0.08, 0.03, 20, (0, -0.675, 0.31), (math.pi / 2, 0, 0))], smooth=True)
    nxt()


def head_lamp():
    cid = "HeadLamp"
    origin(cid)
    part(cid, "Strap", "2E3442", "Fabric", [band(0.6, 0.12, 0.2, 0.38, 0.05, out_round=0.02),
                                            torus(0.62, 0.05, 28, 8, (0, 0, HT + 0.02), (0, math.pi / 2, 0), arc=(math.radians(-80), math.radians(80)),
                                                  scale=(1, 1, 1))], smooth=True)
    part(cid, "Housing", "FFC72C", "SmoothPlastic", [box((0.42, 0.18, 0.32), (0, -0.72, 0.3))], bevel=0.06)
    part(cid, "Reflector", "D9DEE7", "Metal", [torus(0.12, 0.035, 24, 8, (0, -0.82, 0.3), (math.pi / 2, 0, 0))], smooth=True)
    part(cid, "Lens", "FFF4B0", "Neon", [cyl(0.11, 0.04, 24, (0, -0.815, 0.3), (math.pi / 2, 0, 0))], smooth=True)
    part(cid, "Switch", "E5484D", "SmoothPlastic", [box((0.08, 0.06, 0.05), (0.13, -0.72, 0.48))], bevel=0.015)
    nxt()


def mustache():
    cid = "Mustache"
    origin(cid)
    pts = []
    for sx in (-1, 1):
        p = [(0.0 * sx, -0.66, -0.16), (0.12 * sx, -0.68, -0.2), (0.27 * sx, -0.67, -0.21), (0.38 * sx, -0.64, -0.15),
             (0.42 * sx, -0.62, -0.06), (0.36 * sx, -0.62, -0.02)]
        pts.append(tube(p, [0.075, 0.085, 0.07, 0.05, 0.035, 0.02], 10))
    part(cid, "Hair", "5A3A1E", "Fabric", pts + [sphere(0.085, (0, -0.665, -0.17), (1.3, 0.8, 0.9))], smooth=True)
    nxt()


def tuxedo():
    cid = "TuxedoJanitor"
    origin(cid)
    fy = -0.56
    # white shirt front (V) with buttons, black lapels, red bow tie
    def shirt(bm):
        v = [bm.verts.new(p) for p in ((-0.42, fy, 1.0), (0.42, fy, 1.0), (0.0, fy, -0.15))]
        w = [bm.verts.new((p.co.x, p.co.y + 0.025, p.co.z)) for p in v]
        bm.faces.new(v[::-1]); bm.faces.new(w)
        for i in range(3):
            j = (i + 1) % 3
            bm.faces.new((v[i], v[j], w[j], w[i]))
    part(cid, "Shirt", "F4F1EA", "Fabric", shirt)
    part(cid, "Buttons", "1B1B22", "SmoothPlastic", [sphere(0.045, (0, fy - 0.02, z), (1, 0.5, 1)) for z in (0.45, 0.2, 0.0)], smooth=True)
    lap = []
    for sx in (-1, 1):
        lap.append(box((0.16, 0.04, 0.9), (sx * 0.3, fy - 0.01, 0.55), (0, sx * math.radians(-22), 0)))
    part(cid, "Lapels", "2A2A35", "Fabric", lap, bevel=0.015)
    bow = []
    for sx in (-1, 1):
        bow.append(cyl(0.2, 0.26, 3, (sx * 0.15, fy - 0.07, 0.9), (0, math.pi / 2 * sx, math.pi / 2), r2=0.05))
    part(cid, "BowTie", "E5484D", "SmoothPlastic", bow, bevel=0.03)
    part(cid, "Knot", "B5262D", "SmoothPlastic", box((0.12, 0.1, 0.14), (0, fy - 0.08, 0.9)), bevel=0.03)
    part(cid, "Pocket", "FFFFFF", "Fabric", box((0.2, 0.03, 0.1), (-0.62, fy - 0.01, 0.62), (0, 0, math.radians(8))), bevel=0.01)
    nxt()


def squeegee_pack():
    cid = "SqueegeePack"
    origin(cid)
    by = 0.62
    part(cid, "Holster", "2E3442", "Fabric", [box((0.7, 0.18, 0.9), (0.15, by + 0.06, 0.0))], bevel=0.06)
    part(cid, "Straps", "2E3442", "Fabric", [box((0.14, 1.25, 0.06), (sx * 0.55, 0, 0.98)) for sx in (-1, 1)], bevel=0.02)
    part(cid, "Buckle", "FFC72C", "Metal", [box((0.24, 0.06, 0.16), (0.15, by + 0.17, 0.1))], bevel=0.02)
    a = math.radians(20)
    d = Vector((math.sin(-a), 0, math.cos(a)))
    s = Vector((0.15, by + 0.18, -0.3))
    part(cid, "Handle", "A9B4C6", "Metal", [tube([tuple(s), tuple(s + d * 2.0)], 0.07, 12)], smooth=True)
    part(cid, "Grip", "3DBE6A", "Rubber", [tube([tuple(s + d * 0.05), tuple(s + d * 0.6)], 0.09, 12)], smooth=True)
    top = s + d * 2.05
    part(cid, "Head", "FFC72C", "SmoothPlastic", [box((1.25, 0.16, 0.22), tuple(top), (0, a, 0))], bevel=0.05)
    part(cid, "Blade", "1B1B22", "Rubber", [box((1.3, 0.07, 0.12), tuple(top + Vector((math.sin(-a), 0, math.cos(a))) * 0.15), (0, a, 0))], bevel=0.02)
    nxt()


def spray_tank():
    cid = "SprayTank"
    origin(cid)
    by = 0.98
    part(cid, "Tank", "3DBE6A", "SmoothPlastic", [cyl(0.4, 1.0, 32, (0, by, 0)), sphere(0.4, (0, by, 0.5), (1, 1, 0.7), 32, 16),
                                                   sphere(0.4, (0, by, -0.5), (1, 1, 0.6), 32, 16)], smooth=True)
    part(cid, "Label", "FFFFFF", "SmoothPlastic", cyl(0.405, 0.36, 32, (0, by, 0.05)), smooth=True)
    part(cid, "LabelMark", "3E9BE5", "SmoothPlastic", sphere(0.12, (0, by + 0.4, 0.05), (1, 0.25, 1)), smooth=True)
    part(cid, "Bands", "1B2B4B", "SmoothPlastic", [torus(0.41, 0.03, 32, 6, (0, by, z)) for z in (0.36, -0.3)], smooth=True)
    part(cid, "Valve", "D9DEE7", "Metal", [cyl(0.09, 0.22, 16, (0, by, 0.88)), cyl(0.15, 0.05, 16, (0, by, 0.98))], smooth=True)
    part(cid, "Gauge", "FFFFFF", "SmoothPlastic", cyl(0.11, 0.04, 20, (0.3, by - 0.05, 0.62), (0, math.pi / 2, 0)), smooth=True)
    part(cid, "GaugeRim", "E5484D", "SmoothPlastic", torus(0.11, 0.025, 20, 6, (0.32, by - 0.05, 0.62), (0, math.pi / 2, 0)), smooth=True)
    hose = [(0.08, by, 0.95), (0.3, by - 0.1, 1.2), (0.75, by - 0.5, 1.25), (1.0, 0.1, 1.1), (1.08, -0.35, 0.85)]
    part(cid, "Hose", "1B1B22", "Rubber", tube(hose, 0.05, 10), smooth=True)
    part(cid, "Wand", "FFC72C", "SmoothPlastic", [tube([(1.08, -0.35, 0.85), (1.12, -0.62, 0.62)], 0.07, 12)], smooth=True)
    part(cid, "Straps", "2E3442", "Fabric", [box((0.14, 1.25, 0.06), (sx * 0.55, 0.0, 0.98)) for sx in (-1, 1)], bevel=0.02)
    nxt()


def plunger_pack():
    cid = "GoldenPlungerPack"
    origin(cid)
    by = 0.68
    part(cid, "Harness", "6B3A1E", "Fabric", [cyl(0.38, 0.08, 28, (0, by - 0.05, 0.25), (math.pi / 2, 0, 0)),
                                             box((0.14, 1.25, 0.06), (-0.55, 0.0, 0.98)), box((0.14, 1.25, 0.06), (0.55, 0.0, 0.98))],
         smooth=True, bevel=0.02)
    for sx in (-1, 1):
        a = math.radians(20) * sx
        d = Vector((math.sin(a), 0, math.cos(a)))
        s = Vector((-sx * 0.25, by + 0.05, -0.45))
        part(cid, f"Stick{sx}", "FFC72C", "Metal", [tube([tuple(s), tuple(s + d * 2.0)], 0.07, 12)], smooth=True)
        cup = s + d * 2.15
        part(cid, f"Cup{sx}", "FFB300", "Metal", [dome(0.36, tuple(cup - d * 0.1), (1, 1, 0.75), 28, 12)], smooth=True)
        part(cid, f"CupLip{sx}", "FFE58A", "Metal", [torus(0.36, 0.04, 28, 8, tuple(cup - d * 0.12), (0, a, 0))], smooth=True)
        part(cid, f"Gem{sx}", "E5484D", "Glass", sphere(0.07, tuple(s + d * 0.08)), smooth=True, transp=0.1)
    nxt()


for f in (safety_goggles, hazmat_visor, neon_bucket, clean_cap, duck_hat, top_hat, crown_of_suds, sweatband, head_lamp,
          mustache, tuxedo, squeegee_pack, spray_tank, plunger_pack):
    f()

tris = 0
dg = bpy.context.evaluated_depsgraph_get()
for o in made:
    e = o.evaluated_get(dg)
    tris += sum(len(p.vertices) - 2 for p in e.to_mesh().polygons)
    e.to_mesh_clear()
print("COSMETICS", slot[0], "items", len(made), "objects", tris, "tris")

bpy.ops.object.select_all(action='DESELECT')
for o in made:
    o.select_set(True)
bpy.context.view_layer.objects.active = made[0]
p = os.path.join(os.path.dirname(bpy.data.filepath), "CosmeticsV2.fbx")
bpy.ops.export_scene.fbx(filepath=p, use_selection=True, object_types={'MESH'}, use_mesh_modifiers=True,
    apply_scale_options='FBX_SCALE_ALL', axis_forward='-Z', axis_up='Y', bake_space_transform=True, add_leaf_bones=False,
    mesh_smooth_type='FACE')
bpy.ops.wm.save_mainfile()
print("EXPORTED", p)
