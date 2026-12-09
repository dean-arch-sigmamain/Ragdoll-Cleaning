# Preview renders for CosmeticsV2 (QA only, not saved into the .blend).
# Run after blender_cosmetics.py: blender -b assets/RagdollJanitor.blend --python tools/blender_cosmetics_preview.py -- <outdir>
import bpy, sys, math, os, re
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out, exist_ok=True)
col = bpy.data.collections["CosmeticsV2"]
scene = bpy.context.scene
for c in scene.collection.children:
    if c.name != "CosmeticsV2":
        bpy.context.view_layer.layer_collection.children[c.name].exclude = True

def hexcol(h):
    v = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x ** 2.2 for x in v] + [1]

items = {}
for o in col.objects:
    m = re.match(r"K_(\w+?)_(\w+)_c([0-9A-F]{6})_m(\w+?)(?:_t(\d+))?$", o.name)
    if o.name.endswith("_Origin"):
        items[o.name[2:-7]] = o.location.copy()
        o.hide_render = True
        continue
    if m:
        o.color = hexcol(m.group(3))
        if m.group(5):
            o.color[3] = 1 - int(m.group(5)) / 100 * 0.8

TORSO = {"TuxedoJanitor", "SqueegeePack", "SprayTank", "GoldenPlungerPack"}
proxies = []
def proxy(name, size, loc, color):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.scale = size
    o.name = name
    o.color = color
    m = o.modifiers.new("b", 'BEVEL'); m.width = 0.08; m.segments = 3
    proxies.append(o)
    return o

skin, shirt = hexcol("F2C230"), hexcol("3E7CB1")
for cid, loc in items.items():
    if cid in TORSO:
        proxy("PT", (2.1, 1.1, 2), loc, shirt)
        proxy("PH", (1.2, 1.2, 1.2), loc + Vector((0, 0, 1.6)), skin)
    else:
        proxy("PH", (1.2, 1.2, 1.2), loc, skin)
        proxy("PT", (2.1, 1.1, 2), loc - Vector((0, 0, 1.6)), shirt)

scene.render.engine = 'BLENDER_WORKBENCH'
scene.display.shading.light = 'STUDIO'
scene.display.shading.color_type = 'OBJECT'
scene.display.shading.show_object_outline = True
scene.display.shading.show_specular_highlight = True
scene.display.shading.show_cavity = True
scene.display.shading.cavity_type = 'BOTH'
scene.render.film_transparent = False
scene.world = scene.world or bpy.data.worlds.new("W")
scene.display.shading.background_type = 'VIEWPORT'
scene.display.shading.background_color = (0.85, 0.9, 0.97)
scene.render.resolution_x = scene.render.resolution_y = 360
cam = bpy.data.objects.new("PCam", bpy.data.cameras.new("PCam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.lens = 50
for cid, loc in items.items():
    focus = loc + (Vector((0, 0, 0.3)) if cid in TORSO else Vector((0, 0, 0.45)))
    dist = 6.0 if cid in TORSO else 4.2
    for tag, yaw, pitch in (("front", -30, 12), ("back", 150, 18)):
        y, p = math.radians(yaw), math.radians(pitch)
        d = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p)))
        cam.location = focus + d * dist
        cam.rotation_euler = (focus - cam.location).to_track_quat('-Z', 'Y').to_euler()
        scene.render.filepath = os.path.join(out, f"{cid}_{tag}.png")
        bpy.ops.render.render(write_still=True)
print("PREVIEWS", len(items))
