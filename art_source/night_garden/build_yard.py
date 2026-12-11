"""Rebuild the modular night yard. Blender background Python.

blender -b --python art_source/night_garden/build_yard.py -- LIBRARY EXPORT_DIRECTORY
See SOURCES.md for upstream assets. The prototype builder remains available.
"""

import json
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
sys.dont_write_bytecode = True
import build_night_garden as original
from build_night_garden import MeshBatch, block, color, material, tube

arguments = sys.argv[sys.argv.index("--") + 1:]
LIB, OUTPUT = map(Path, arguments[:2])
RNG = random.Random(46551)


def new_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def image_node(mat, path, data=False):
    loader = mat.node_tree.nodes.new("ShaderNodeTexImage")
    loader.image = bpy.data.images.load(str(path), check_existing=True)
    if data:
        loader.image.colorspace_settings.name = "Non-Color"
    return loader


def pbr(name, albedo, normal, arm, strength=0.8):
    mat = material(name, (255, 255, 255))
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    base = image_node(mat, albedo)
    links.new(base.outputs["Color"], shader.inputs["Base Color"])
    normals = nodes.new("ShaderNodeNormalMap")
    normals.inputs["Strength"].default_value = strength
    links.new(image_node(mat, normal, True).outputs["Color"], normals.inputs["Color"])
    links.new(normals.outputs["Normal"], shader.inputs["Normal"])
    packed = image_node(mat, arm, True)
    channels = nodes.new("ShaderNodeSeparateColor")
    links.new(packed.outputs["Color"], channels.inputs["Color"])
    links.new(channels.outputs["Green"], shader.inputs["Roughness"])
    links.new(channels.outputs["Blue"], shader.inputs["Metallic"])
    ao = nodes.new("ShaderNodeGroup")
    ao.node_tree = bpy.data.node_groups.get("glTF Material Output")
    if ao.node_tree is None:
        ao.node_tree = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        ao.node_tree.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    links.new(channels.outputs["Red"], ao.inputs["Occlusion"])
    return mat


def maps(asset, prefix=""):
    path = LIB / asset / ("textures" if prefix else "")
    return [path / f"{asset}_{prefix}{channel}_1k.jpg" for channel in ("diff", "nor_gl", "arm")]


def finish(batches):
    for batch in batches.values():
        batch.finish()


def export(name):
    bpy.ops.export_scene.gltf(
        filepath=str(OUTPUT / f"{name}.glb"), export_format="GLB",
        export_lights=False, export_cameras=False, export_vertex_color="ACTIVE",
    )


def bevel(obj, width):
    modifier = obj.modifiers.new("Edge wear", "BEVEL")
    modifier.width = width
    modifier.segments = 2
    modifier.limit_method = "ANGLE"
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=modifier.name)


def architecture():
    new_scene()
    _, wood_normal, wood_arm = maps("wooden_rough_planks")
    logs = pbr("Weathered pine", LIB/"wooden_rough_planks"/"cabin_warm_diff.jpg", wood_normal, wood_arm, 0.65)
    tiles = pbr("Weathered tile", *maps("roof_09"), 0.38)
    stone = pbr("Fieldstone plinth", *maps("rock_boulder_cracked"), 0.95)
    batches = {
        "Timber": MeshBatch("ScribedLogs", logs, uv=True),
        "Roof": MeshBatch("TileCourses", tiles, vertex_colors=True, uv=True),
        "Foundation": MeshBatch("StonePlinth", stone, vertex_colors=True, uv=True),
        "Trim": MeshBatch("Joinery", material("Dark stained pine", (103, 76, 59))),
        "WarmWood": MeshBatch("PorchPostsAndTreads", logs, uv=True),
        "WindowRecess": MeshBatch("WindowReveals", material("Window reveal", (51, 35, 29))),
        "Interior": MeshBatch("FramesAndInteriorPlants", material("Interior silhouette", (48, 40, 30), two_sided=True)),
        "WindowLight": MeshBatch("LitCurtains", material("Ochre linen", (255, 255, 255), .9, emission=(113, 62, 24)), vertex_colors=True),
        "Lamp": MeshBatch("LanternGlass", material("Lantern glass", (255, 195, 106), .34, emission=(255, 175, 74))),
    }
    original.RNG.seed(73142)
    original.make_cabin(batches)

    cloth = material("Linen curtains", (255, 255, 255), .9, emission=(98, 56, 32))
    curtain = MeshBatch("LinenCurtains", cloth, vertex_colors=True)
    batches["WindowLight"] = curtain
    glazing = material("Night window glass", (103, 128, 149), .19, .22)
    glazing.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = .072
    batches["Glazing"] = MeshBatch("WindowGlass", glazing)
    for window in (-7.92, -3.12):
        x0 = window-.73
        for i in range(34):
            x1, x2 = x0+i*.043, x0+(i+1)*.043
            a, b = 4.43+math.sin(i*1.41)*.022, 4.43+math.sin((i+1)*1.41)*.022
            light = .81 + .16 * math.cos(i*.51) + .065 * math.sin(i*1.41)
            curtain.add([(x1,a,1.10),(x2,b,1.10),(x2,b,2.22),(x1,a,2.22)],
                        [(0,1,2,3)],original.tint((196,131,73), light))
        batches["Glazing"].add([(window-.744,4.217,1.10),(window+.744,4.217,1.10),
                                (window+.744,4.217,2.22),(window-.744,4.217,2.22)],[(0,1,2,3)])

    joinery = batches["Trim"]
    doorway = batches["WarmWood"]
    hardware = MeshBatch("BlackenedHardware", material("Blackened steel", (46, 46, 42), .64, .62))
    batches["Hardware"] = hardware
    # A recessed boarded door at the back of the porch.
    block(joinery, (-.70, 5.94, 1.72), (1.97, .056, 2.53))
    for i in range(13):
        x = -1.65 + i * .145
        block(doorway, (x, 5.86, 1.65), (.139, .078, 2.15))
    for x in (-1.68, .25, -1.35, -.19):
        block(joinery, (x, 5.78, 1.65), (.072, .077, 2.18))
    for z in (.57, 2.73):
        block(joinery, (-.72, 5.77, z), (1.99, .078, .093))
    for z in (2.83, 2.98, 3.13, 3.29):
        tube(batches["Timber"], [(-1.72,5.87,z),(.32,5.87,z)], [.085,.084], 10, grain_phase=RNG.random())
    for z in (.91, 2.40):
        block(joinery, (-.77, 5.77, z), (1.12, .042, .086))
        block(hardware, (-1.22, 5.73, z), (.20, .012, .032))
    block(hardware, (-.36, 5.73, 1.57), (.12, .055, .040))

    for x in (-1.64, .27):
        for z in (2.12, 2.88):
            block(joinery, (x, 3.17, z), (.183, .187, .057))
        for y in (3.17, 5.89):
            for dx in (-.039, .039):
                block(hardware, (x+dx, y-.081, .68), (.019, .025, .019))
    for dx in (-.060, .060):
        for dy in (-.071,.071):
            tube(hardware, [(-1.6+dx,3.3+dy,2.25),(-1.6+dx,3.3+dy,2.50)], [.009,.009], 7)
    tube(hardware, [(-1.67,3.37,2.54),(-1.7,3.44,2.58),(-1.81,3.54,2.57)], [.015]*3, 8)
    for y in (4.11,4.27):
        for x in (-10.69, -1.72):
            tube(joinery, [(x,y,3.11),(x,y,.57)], [.041,.045], 10)
    # Exterior plant pots and the sill trim pick up the window spill.
    for x, y, s in [(-1.9,3.65,1.0), (.24,3.62,.76)]:
        tube(hardware, [(x,y,.08),(x,y,.33*s)], [.103*s,.147*s], 14)

    for name in ("Roof", "Foundation"):
        batch = batches[name]
        batch.uv = [(x*.27, (y+z*.55)*.34) for x,y,z in batch.vertices]
    finish(batches)
    porch = bpy.data.objects["PorchPostsAndTreads"]
    uv = porch.data.uv_layers.active.data
    for face in porch.data.polygons:
        for loop_index in face.loop_indices:
            point = porch.data.vertices[porch.data.loops[loop_index].vertex_index].co
            if abs(face.normal.z) > .58:
                uv[loop_index].uv = (point.x*.63, point.y*.48)
            else:
                across = point.x if abs(face.normal.y) > .59 else point.y
                uv[loop_index].uv = (point.z*.54, across*.27)
    for obj in bpy.context.scene.objects:
        if obj.name in {"Joinery", "PorchPostsAndTreads", "BlackenedHardware", "WindowReveals"}:
            bevel(obj, .009)
    export("cabin")


def ladder():
    new_scene()
    metal = MeshBatch("GalvanizedRails", material("Brushed aluminium", (154, 168, 178), .42, .69))
    blue = MeshBatch("PaintedSteps", material("Aged cobalt enamel", (45, 80, 129), .57, .15))
    original.make_ladder({"LadderRails":metal,"LadderSteps":blue})
    for side in (-1, 1):
        for i in range(4):
            tube(metal, [(5.14+side*.474,3.78+.063*i,.322+.272*i),
                         (5.14+side*.483,3.78+.063*i,.322+.272*i)], [.026,.026], 10)
    finish({"metal":metal,"blue":blue})
    bevel(bpy.data.objects["PaintedSteps"], .009)
    export("ladder")


def imported(asset):
    source = next((LIB/asset).glob("*_1k.gltf"))
    # Use cutout shading so foliage can light and write depth in Godot.
    gltf = json.loads(source.read_text())
    for mat in gltf.get("materials", []):
        if mat.get("alphaMode") in {"BLEND", "MASK"} or mat["name"].endswith("twigs") or asset == "grass_bermuda_01":
            # The upstream JPG lacks the separately supplied opacity map.
            slot = mat["pbrMetallicRoughness"]["baseColorTexture"]
            texture = gltf["textures"][slot["index"]].copy()
            texture["source"] = len(gltf["images"])
            gltf["images"].append({"uri":"textures/cutout.png"})
            slot["index"] = len(gltf["textures"])
            gltf["textures"].append(texture)
            mat["alphaMode"] = "MASK"
            mat["alphaCutoff"] = .40
            mat["doubleSided"] = True
    adjusted = source.with_name("_cutout.gltf")
    adjusted.write_text(json.dumps(gltf))
    bpy.ops.import_scene.gltf(filepath=str(adjusted))
    return sorted(bpy.context.selected_objects, key=lambda x:x.name)


def vegetation():
    new_scene()
    assets = [
        ("pine_sapling_small", "Conifer", 3, .24),
        ("fir_sapling", "Fir", 3, .14),
        ("wild_rooibos_bush", "Shrub", 5, .76),
        ("fern_02", "Fern", 4, 1.0),
        ("rock_07", "Rock", 1, .52),
        ("grass_bermuda_01", "Grass", 21, 1.0),
        ("tree_small_02", "Deciduous", 1, .019),
    ]
    for asset, kind, count, ratio in assets:
        for index, obj in enumerate(imported(asset)[:count], 1):
            obj.name = f"{kind}{index:02}"
            obj.location = (0, 0, 0)
            if ratio < 1:
                decimate = obj.modifiers.new("Runtime mesh", "DECIMATE")
                decimate.ratio = ratio
                bpy.context.view_layer.objects.active = obj
                bpy.ops.object.modifier_apply(modifier=decimate.name)
    export("vegetation")


def leaf_strips(batch, start, end, width, tilt):
    direction = end-start
    across = Vector((-direction.y, direction.x, 0)).normalized()*width
    across.z = tilt*width
    ridge = Vector((0,0,.13*width))
    mid = start.lerp(end,.53)
    batch.add([start-across*.06,start+across*.06,mid-across*.5,mid+across*.5,
               mid+ridge,end-across*.27,end+across*.27],
              [(0,2,4,1),(1,4,3),(2,5,4),(4,5,6,3)],
              uv=[(.44,0),(.56,0),(0,.48),(1,.48),(.5,.48),(.23,1),(.77,1)])


def pine():
    new_scene()
    bark = pbr("Photographic Scots pine bark", *maps("pine_tree_01", "bark_"), 1.0)
    branch_mat = pbr("Scots pine branch atlas", *maps("pine_tree_01", "twig_"), .40)
    branch_mat.use_backface_culling = False
    atlas = LIB/"pine_tree_01"/"textures"/"paired_twig.png"
    rgba = image_node(branch_mat, atlas)
    tree = branch_mat.node_tree
    shader = tree.nodes["Principled BSDF"]
    tree.links.new(rgba.outputs["Color"], shader.inputs["Base Color"])
    tree.links.new(rgba.outputs["Alpha"], shader.inputs["Alpha"])
    trunk = MeshBatch("PineTrunk", bark, uv=True)
    needles = MeshBatch("PineCrown", branch_mat, uv=True)
    tube(trunk, [(0,0,-.08),(-.08,.08,.28),(-.07,.09,1.20),(.10,.09,2.5),(.17,.14,3.65),(.13,.21,5.1),(.31,.28,7.7)],
         [.37,.29,.221,.19,.15,.104,.026], 22, bark=.23)
    for _i in range(11):
        a = RNG.uniform(0, math.tau)
        axis = Vector((math.cos(a),math.sin(a),0))
        tip = axis*RNG.uniform(.48,1.19)
        tube(trunk, [axis*.15+Vector((0,0,.25)),tip*.55+Vector((0,0,.04)),tip-Vector((0,0,.012))],
             [.115,.074,.016], 10, grain_phase=RNG.random(), bark=.20)
    branches = [
        (2.64, .8, 1.55), (3.22, 2.65, 3.85), (3.72, -1.13, 2.90), (3.82, .11, 3.25),
        (4.20, 1.49, 3.71), (4.48, 3.15, 3.2), (4.83, -2.35, 3.19), (5.11, -.58, 2.40),
        (5.28, 1.78, 3.13), (5.65, 2.69, 2.85), (6.11, -.65, 2.2), (6.75, .9, 1.8),
    ]
    for z,a,length in branches:
        base = Vector((.1,.12,z))
        tip = base + Vector((math.cos(a)*length,math.sin(a)*length,RNG.uniform(.35,.91)))
        elbow = base.lerp(tip,.56)+Vector((.12,.06,-.21))
        tube(trunk,[base,base.lerp(elbow,.47),elbow,tip],[.108,.075,.039,.015],11,grain_phase=RNG.random(),bark=.22)
        for n in range(12):
            t = .25+n*.059
            start = elbow.lerp(tip,(t-.56)/.44) if t > .56 else base.lerp(elbow,t/.56)
            a2 = a + (-1)**n * RNG.uniform(.43,1.38)
            stem = RNG.uniform(.52,1.13)*(1.25-t*.6)
            leaf_end = start + Vector((math.cos(a2)*stem,math.sin(a2)*stem,RNG.uniform(.05,.4)))
            tube(trunk,[start,leaf_end],[.017,.006],5,grain_phase=RNG.random())
            for k in range(5):
                offset=Vector((RNG.uniform(-.29,.29),RNG.uniform(-.29,.29),RNG.uniform(-.13,.25)))
                tip2 = leaf_end + offset + Vector((math.cos(a)*.37,math.sin(a)*.37,RNG.uniform(-.08,.15)))
                leaf_strips(needles,start.lerp(leaf_end,.25+k*.11),tip2,RNG.uniform(.47,.95),RNG.uniform(-.85,.85))
    finish({"trunk":trunk,"needles":needles})
    export("pine")


OUTPUT.mkdir(parents=True, exist_ok=True)
parts = {"architecture":architecture, "ladder":ladder, "vegetation":vegetation, "pine":pine}
for part in arguments[2:] or parts:
    parts[part]()
