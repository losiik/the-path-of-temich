"""Reproduce the silver wallpaper motif and place the room lights at the bulbs."""

import argparse
import math
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build import DEPTH, HEIGHT, camera
from modeling import Kitchen


OLD_LIGHTS = (
    "Мягкий свет люстры",
    "Отражение света от потолка",
    "Отражённый свет у стола",
    "Отражённый свет у кровати",
)


def wallpaper_mask():
    """Trace the alternating divided hexagons and crossed links on the reference wall."""
    w, h = 3520, 2048
    px, py = w / DEPTH, h / HEIGHT
    mask = np.zeros((h, w), dtype=np.float32)

    def line(start, end):
        x0, y0 = start
        x1, y1 = end
        # Two-toned foil is about two millimetres wide with a softened print edge.
        border = .004
        left = max(0, math.floor((min(x0, x1)-border)*px))
        right = min(w, math.ceil((max(x0, x1)+border)*px))
        bottom = max(0, math.floor((min(y0, y1)-border)*py))
        top = min(h, math.ceil((max(y0, y1)+border)*py))
        if right <= left or top <= bottom:
            return
        x = (np.arange(left, right) + .5)[None, :] / px
        y = (np.arange(bottom, top) + .5)[:, None] / py
        dx, dy = x1-x0, y1-y0
        along = np.clip(((x-x0)*dx + (y-y0)*dy) / (dx*dx + dy*dy), 0, 1)
        distance = np.hypot(x-x0-along*dx, y-y0-along*dy)
        coverage = np.clip((.00225-distance)*700, 0, 1)
        tile = mask[bottom:top, left:right]
        np.maximum(tile, coverage, out=tile)

    width, rise, inset = .77, .245, .115
    for row in range(-1, 13):
        z = .097 + row*rise
        half = z + rise/2
        top = z + rise
        line((0,z), (DEPTH,z))
        for column in range(-1, 8):
            x = .11 + column*width + (.5*width if row % 2 else 0)
            if row % 2 == 0:
                # Elongated hexagonal cells with a thin line through the centre.
                for edge, flip in ((x+.035, 1), (x+width-.035, -1)):
                    tip = (edge, half)
                    line((edge+flip*inset,z), tip)
                    line(tip, (edge+flip*inset,top))
                line((x+.035,half), (x+width-.035,half))
            else:
                x += .04
                # The short crossed junctions connect the next row of hexagons.
                line((x-inset,z), (x+inset,top))
                line((x+inset,z), (x-inset,top))
                middle_left = x+.222
                middle_right = x+width-.222
                for edge, flip in ((middle_left, -1), (middle_right, 1)):
                    line((edge+flip*inset,z), (edge,half))
                    line((edge,half), (edge+flip*inset,top))
                line((middle_left,half), (middle_right,half))

    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = mask[::-1, :, None]
    return Kitchen.image("Серебряный печатный орнамент · раппорт по фото", rgba)


def wallpaper_material():
    material = bpy.data.materials.new("Синие обои · мраморный фон и серебряный орнамент")
    material.diffuse_color = (.076, .109, .147, 1)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    surface = nodes.get("Principled BSDF")
    coordinates = nodes.new("ShaderNodeTexCoord")
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = wallpaper_mask()
    texture.image.colorspace_settings.name = "Non-Color"
    texture.extension = "EXTEND"
    links.new(coordinates.outputs["UV"], texture.inputs["Vector"])

    stretch = nodes.new("ShaderNodeVectorMath")
    stretch.operation = "MULTIPLY"
    stretch.inputs[1].default_value = (1, 1.23, .72)
    links.new(coordinates.outputs["Object"], stretch.inputs[0])
    washes = nodes.new("ShaderNodeTexNoise")
    washes.inputs["Scale"].default_value = 3.15
    washes.inputs["Detail"].default_value = 3.0
    washes.inputs["Roughness"].default_value = .59
    washes.inputs["Distortion"].default_value = .27
    links.new(stretch.outputs[0], washes.inputs["Vector"])
    slate = nodes.new("ShaderNodeValToRGB")
    slate.color_ramp.elements[0].position = .19
    slate.color_ramp.elements[0].color = (.034,.058,.103,1)
    slate.color_ramp.elements[1].position = .80
    slate.color_ramp.elements[1].color = (.085,.138,.204,1)
    mid = slate.color_ramp.elements.new(.50)
    mid.color = (.051,.086,.148,1)
    links.new(washes.outputs["Fac"], slate.inputs[0])

    foil = nodes.new("ShaderNodeMixRGB")
    foil.blend_type = "MIX"
    foil.inputs[2].default_value = (.26,.31,.37,1)
    foil_variation = nodes.new("ShaderNodeMapRange")
    foil_variation.inputs["To Min"].default_value = .58
    foil_variation.inputs["To Max"].default_value = 1.0
    links.new(washes.outputs["Fac"], foil_variation.inputs["Value"])
    coverage = nodes.new("ShaderNodeMath")
    coverage.operation = "MULTIPLY"
    links.new(texture.outputs["Color"], coverage.inputs[0])
    links.new(foil_variation.outputs[0], coverage.inputs[1])
    links.new(coverage.outputs[0], foil.inputs[0])
    links.new(slate.outputs[0], foil.inputs[1])
    links.new(foil.outputs[0], surface.inputs["Base Color"])

    sheen = nodes.new("ShaderNodeMapRange")
    sheen.inputs["To Min"].default_value = .06
    sheen.inputs["To Max"].default_value = .67
    links.new(texture.outputs["Color"], sheen.inputs["Value"])
    links.new(sheen.outputs[0], surface.inputs["Metallic"])
    gloss = nodes.new("ShaderNodeMapRange")
    gloss.inputs["To Min"].default_value = .67
    gloss.inputs["To Max"].default_value = .38
    links.new(texture.outputs["Color"], gloss.inputs["Value"])
    links.new(gloss.outputs[0], surface.inputs["Roughness"])
    grain = nodes.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = 166
    grain.inputs["Detail"].default_value = 2
    links.new(coordinates.outputs["Object"], grain.inputs["Vector"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = .14
    bump.inputs["Distance"].default_value = .00034
    links.new(grain.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], surface.inputs["Normal"])
    return material


def replace_wallpaper(scene):
    wall = scene.objects["Сине-зелёная стена"]
    wall.data.materials[0] = wallpaper_material()
    uv = wall.data.uv_layers.active.data
    for loop in wall.data.loops:
        _, y, z = wall.data.vertices[loop.vertex_index].co
        uv[loop.index].uv = (y/DEPTH+.5, z/HEIGHT+.5)
    for obj in tuple(scene.objects):
        if obj.name.startswith("Тонкий геометрический рисунок синей стены"):
            bpy.data.objects.remove(obj, do_unlink=True)


def replace_lights(scene, plan):
    for name in OLD_LIGHTS:
        old = scene.objects.get(name)
        if old is not None:
            bpy.data.objects.remove(old, do_unlink=True)

    bulbs = sorted((obj for obj in scene.objects if obj.name.startswith("Тёплая лампа в открытой рамке")),
                   key=lambda obj: obj.name)
    if len(bulbs) != 6:
        raise RuntimeError("The chandelier must have six bulb meshes.")
    source = bulbs[0].data.materials[0].node_tree.nodes.get("Principled BSDF")
    source.inputs["Emission Strength"].default_value = 2.4
    for number, bulb in enumerate(bulbs, 1):
        label = f"Лампа люстры {number:02d}"
        old = scene.objects.get(label)
        if old is not None:
            bpy.data.objects.remove(old, do_unlink=True)
        bulb.visible_shadow = False
        data = bpy.data.lights.new(label, "POINT")
        light = bpy.data.objects.new(label, data)
        scene.collection.objects.link(light)
        plan.collection.objects.link(light)
        center = sum((Vector(corner) for corner in bulb.bound_box), Vector()) / 8
        light.location = bulb.matrix_world @ center
        data.color = (1, .84, .70)
        data.shadow_soft_size = .055
        data.energy = 22

    window = scene.objects["Сумеречный свет из окна"]
    window.data.energy = 8.5
    window.data.color = (.49, .63, 1)
    window.data.size = .93


def apply(scene, plan):
    replace_wallpaper(scene)
    replace_lights(scene, plan)
    scene.cycles.use_preview_denoising = True
    scene.cycles.preview_samples = 28
    scene.cycles.samples = 32
    scene.view_settings.exposure = .20
    plan.view_settings.exposure = .20
    comparison = scene.objects.get("04 · Свет и рисунок обоев")
    if comparison is None:
        comparison = camera(scene, "04 · Свет и рисунок обоев",
                            (-1.10,.96,1.52), (.92,2.52,1.72), 17.5)
        scene.timeline_markers.new("Свет и рисунок обоев", frame=12).camera = comparison
    return comparison


def main(args):
    scene = bpy.data.scenes["Комната Лося"]
    plan = bpy.data.scenes["Комната Лося · вид сверху"]
    apply(scene, plan)
    bpy.context.window.scene = scene
    scene.frame_set(1)
    args.output.parent.mkdir(exist_ok=True, parents=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output))
    args.renders.mkdir(exist_ok=True, parents=True)
    scene.cycles.samples = 18
    scene.cycles.adaptive_threshold = .065
    scene.frame_set(12)
    scene.render.filepath = str(args.renders / "los-room-wall.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for key in ("output", "renders"):
        parser.add_argument("--"+key, type=Path, required=True)
    main(parser.parse_args(sys.argv[sys.argv.index("--")+1:]))
