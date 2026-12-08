# Renders the shop / hatch egg art (a glossy egg with chunky block spots per Config/Eggs
# entry, to transparent PNGs in assets/ui/eggs/<Id>.png (512 px). Upload with Open Cloud; ids go into
# src/shared/Source/Game/AssetsIds/Ui.luau (EggRegular / EggPremium).
# Run: "C:\Program Files\Blender Foundation\Blender 5.1\blender.exe" -b --factory-startup --python tools/build/render/eggs_render.py -- <out_dir>
import math
import random
import sys

import bmesh
import bpy

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "."

EGGS = {
    # shell, spot, highlight (sRGB hex); spots are snowflake-blue on the ice egg, purple gems on the gold egg
    "Regular": ("#BFE3FF", "#2E8CFF", "#FFFFFF"),
    "Premium": ("#FFB020", "#9B30FF", "#FFF6C8"),
}
VOXEL = 0.1
HEIGHT = 2.2
WIDTH = 1.6


def srgb(hexcode):
    hexcode = hexcode.lstrip("#")
    c = [int(hexcode[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return [((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c] + [1.0]


def inside(x, y, z):
    # egg: an ellipsoid whose radius shrinks towards the top
    t = z / HEIGHT  # 0..1
    if t < 0 or t > 1:
        return False
    r = (WIDTH / 2) * math.sqrt(max(0.0, 1 - (2 * t - 1) ** 2)) * (1.08 - 0.22 * t)
    return x * x + y * y <= r * r


def material(name, rgba, roughness, coat):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Coat Weight"].default_value = coat
    return mat


def egg_radius(t):
    # t = 0 bottom .. 1 top: an egg is wider below its middle
    return (WIDTH / 2) * math.sqrt(max(0.0, 1 - (2 * t - 1) ** 2)) * (1.1 - 0.25 * t)


def build(shell, spot, light, seed):
    rng = random.Random(seed)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=48, radius=1)
    egg = bpy.context.active_object
    egg.name = "Egg"
    for v in egg.data.vertices:
        t = (v.co.z + 1) / 2
        r = egg_radius(t)
        horizontal = math.hypot(v.co.x, v.co.y)
        k = r / horizontal if horizontal > 1e-6 else 0
        v.co.x *= k
        v.co.y *= k
        v.co.z = t * HEIGHT
    bpy.ops.object.shade_smooth()
    egg.data.materials.append(material("Shell", shell, 0.28, 0.6))
    spot_mat = material("Spot", spot, 0.3, 0.6)
    # chunky stud-style spots: rounded blocks pressed into the shell, facing out
    placed = []
    tries = 0
    while len(placed) < 9 and tries < 600:
        tries += 1
        t = rng.uniform(0.18, 0.86)
        a = rng.uniform(-3.3, -1.15)  # the side the camera sees (camera azimuth -2.23 rad)
        if any(abs(t - pt) < 0.13 and abs(a - pa) < 0.45 for pt, pa in placed):
            continue
        placed.append((t, a))
        r = egg_radius(t)
        size = rng.uniform(0.16, 0.26)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(r * math.cos(a), r * math.sin(a), t * HEIGHT))
        block = bpy.context.active_object
        block.scale = (0.12, size, size)
        block.rotation_euler = (rng.uniform(-0.3, 0.3), -(t - 0.5) * 1.2, a)
        bevel = block.modifiers.new("Bevel", "BEVEL")
        bevel.width = 0.035
        bevel.segments = 3
        block.data.materials.append(spot_mat)
        block.parent = egg
    # a soft highlight streak
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5, location=(-0.42, -0.42, HEIGHT * 0.72))
    shine = bpy.context.active_object
    shine.scale = (0.1, 0.1, 0.32)
    shine.rotation_euler = (0, 0.35, math.radians(-45))
    m = material("Shine", light, 0.1, 0.0)
    m.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = light
    m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.6
    shine.data.materials.append(m)
    shine.parent = egg
    return egg


def scene_setup():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.85, 0.9, 1.0, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.35
    scene.world = world
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = HEIGHT * 1.18
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (-4.2, -5.4, HEIGHT * 0.5 + 1.1)
    target = (0, 0, HEIGHT * 0.5)
    d = [target[i] - cam.location[i] for i in range(3)]
    cam.rotation_euler = (math.atan2(math.hypot(d[0], d[1]), -d[2]), 0, math.atan2(d[1], d[0]) - math.pi / 2)
    scene.camera = cam
    key = bpy.data.lights.new("Key", "SUN")
    key.energy = 4.5
    key.angle = math.radians(12)
    k = bpy.data.objects.new("Key", key)
    k.rotation_euler = (math.radians(50), 0, math.radians(-35))
    bpy.context.collection.objects.link(k)
    rim = bpy.data.lights.new("Rim", "SUN")
    rim.energy = 1.4
    r = bpy.data.objects.new("Rim", rim)
    r.rotation_euler = (math.radians(70), 0, math.radians(150))
    bpy.context.collection.objects.link(r)


for obj in list(bpy.data.objects):
    bpy.data.objects.remove(obj)
scene_setup()
for index, (egg_id, (shell, spot, light)) in enumerate(EGGS.items()):
    egg = build(srgb(shell), srgb(spot), srgb(light), seed=7 + index)
    bpy.context.scene.render.filepath = f"{OUT}/{egg_id}.png"
    bpy.ops.render.render(write_still=True)
    for child in list(egg.children):
        bpy.data.objects.remove(child)
    bpy.data.objects.remove(egg)
print("eggs rendered to", OUT)
