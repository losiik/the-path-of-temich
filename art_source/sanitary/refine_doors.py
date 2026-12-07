"""Rebuild the doors in the approved Blender scene using the corridor photograph."""

import argparse
import math
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from build import DOORS, area, camera
from modeling import Kitchen


OLD_DOOR_PARTS = (
    "Honey-oak door jamb", "Oak casing moulding", "Top of oak frame",
    "Solid wood threshold", "Hall wallpaper", "Wallpaper over the frame",
    "Open honey oak door", "Shallow routed oak door panel", "Brushed lever rosette",
    "Curved nickel door lever", "Door pivot hinge", "Ivory switch plate by WC",
    "Off-white toggle",
)


def oak_material(model):
    patch = model.sample(
        "Чистый участок полотна с фото коридора", "hall",
        [(786, 385), (850, 400), (799, 960), (867, 925)], (384, 640),
    )
    pixels = np.empty(len(patch.pixels), dtype=np.float32)
    patch.pixels.foreach_get(pixels)
    pixels = pixels.reshape(640, 384, 4)[::-1]
    lightness = pixels[:, :, :3] @ np.array([.213, .715, .072])
    # Keep the timber grain and remove the broad lighting gradient from the photo.
    padded = np.pad(lightness, ((0, 13), (0, 0)), mode="edge")
    trend = sum(padded[row:row+640] for row in range(14)) / 14
    grain = np.clip((lightness - trend) * .40, -.020, .020)
    rgb = np.array([188, 137, 78]) / 255.0
    clean = np.ones_like(pixels)
    clean[:, :, :3] = np.clip(rgb + grain[:, :, None], 0, 1)
    texture = model.image("Медовый дуб · цвет с фото коридора", clean)
    bpy.data.images.remove(patch)
    base = tuple(((rgb + .055) / 1.055) ** 2.4)
    return model.material("Медовый дуб · двери ванной и туалета", base, .58, texture=texture)


def panel_leaf(model, label, width, oak):
    bottom, top = .041, 2.054
    stile = min(width * .136, .097)
    points, faces, uvs = [], [], []
    for sign in (-1, 1):
        first = len(points)
        # A continuous face, with gradual bevels into one recessed central panel.
        profiles = [
            (0., bottom, top, .016), (.003, bottom + .003, top - .003, .021),
            (stile, bottom + .169, top - .114, .021),
            (stile + .007, bottom + .176, top - .121, .016),
            (stile + .017, bottom + .186, top - .131, .0105),
        ]
        for inset, low, high, depth in profiles:
            for across, z in ((inset, low), (width-inset, low),
                              (width-inset, high), (inset, high)):
                points.append((across, sign * depth, z))
                uvs.append((across / width, (z - bottom) / (top - bottom)))
        for ring in range(len(profiles) - 1):
            outer = first + 4 * ring
            for i in range(4):
                j = (i + 1) % 4
                face = (outer+i, outer+j, outer+4+j, outer+4+i)
                faces.append(face if sign < 0 else face[::-1])
        center = tuple(range(first + 16, first + 20))
        faces.append(center if sign < 0 else center[::-1])

    for i in range(4):
        j = (i + 1) % 4
        faces.append((j, i, 20+i, 20+j))
    return model.mesh(label + " · филёнчатое полотно", points, faces, oak, uvs)


def doorway(model, key, label, wall_x, oak, metal, lever):
    low, high = DOORS[key]
    midpoint = (low + high) / 2
    header_bottom, header_top = 2.057, 2.131
    for sign, edge in ((-1, low), (1, high)):
        model.box("Дубовая дверная коробка", (wall_x - .044, edge, 1.055),
                  (.125, .036, 2.11), oak, .003)
        model.box("Вертикальный дубовый наличник", (wall_x + .009, edge + sign * .007, 1.0395),
                  (.023, .074, 2.035), oak, .003)
    model.box("Верх дверной коробки", (wall_x - .044, midpoint, 2.083),
              (.125, high - low + .037, .054), oak, .003)
    model.box("Верхний дубовый наличник", (wall_x + .009, midpoint, (header_bottom + header_top) / 2),
              (.023, high - low + .088, header_top - header_bottom), oak, .003)
    model.box("Дубовый порог", (wall_x - .019, midpoint, .026),
              (.118, high - low, .038), oak, .003)

    is_bath = key == "bath"
    pivot = bpy.data.objects.new(label + " · ось двери", None)
    model.collection.objects.link(pivot)
    pivot.empty_display_type = "PLAIN_AXES"
    pivot.empty_display_size = .08
    pivot.location = (wall_x - .028, low + .025 if is_bath else high - .025, 0)
    width = high - low - .050
    panel_leaf(model, label, width, oak).parent = pivot
    for side in (-1, 1):
        at = width - .066
        model.tube("Круглая накладка ручки", [(at, side*.021, 1.018), (at, side*.029, 1.018)],
                   .021, metal, 28).parent = pivot
        model.curve("Изогнутая дверная ручка", [
            (at, side*.029, 1.018), (at + .002, side*.076, 1.018),
            (at - .060, side*.069, 1.009), (at - .088, side*.057, 1.014),
        ], .009, lever).parent = pivot
        model.tube("Накладка скважины", [(at, side*.021, .925), (at, side*.025, .925)],
                   .012, metal, 24).parent = pivot
    for z in (.236, 1.84):
        model.tube("Ось дверной петли", [(.007, 0, z-.036), (.007, 0, z+.036)], .008, metal, 24).parent = pivot

    for frame, angle in ((1, 90 if is_bath else -90), (24, 9 if is_bath else -8)):
        pivot.rotation_euler.z = math.radians(angle)
        pivot.keyframe_insert(data_path="rotation_euler", index=2, frame=frame)


def switches(model, wall_x):
    y = (DOORS["bath"][1] + DOORS["wc"][0]) / 2
    ivory = model.material("Тёплый белый пластик выключателей", (.8, .768, .671), .43)
    keys = model.material("Клавиши · сатиновый пластик", (.87, .84, .751), .49)
    model.box("Рамка тройного выключателя", (wall_x + .007, y, .83),
              (.016, .118, .068), ivory, .005)
    for offset in (-.034, 0, .034):
        model.box("Клавиша выключателя", (wall_x + .016, y + offset, .83),
                  (.010, .030, .047), keys, .003)


def review_scene(interior):
    preview = bpy.data.scenes.new("Двери · сверка с фото")
    for collection in interior.collection.children:
        preview.collection.children.link(collection)
    for obj in interior.collection.objects:
        if obj.type in {"MESH", "EMPTY"}:
            preview.collection.objects.link(obj)
    preview.world = interior.world.copy()
    background = preview.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (.31, .31, .31, 1)

    preview.camera = camera(preview, "Две двери и выключатели · вид из коридора",
                            (-1.85, -.80, 1.48), (-2.94, .94, 1.22), 19)
    area(preview, "Рассеянный свет у двери ванной", (-1.83, -.05, 1.48),
         (-2.94, .34, 1.08), 90, (1, 1, .97), 1.86)
    area(preview, "Рассеянный свет у двери туалета", (-1.83, 1.47, 1.46),
         (-2.94, 1.37, 1.08), 65, (1, 1, .97), 1.74)
    preview.view_settings.view_transform = "Standard"
    preview.view_settings.exposure = -2.4
    preview.render.engine = "CYCLES"
    preview.cycles.device = "CPU"
    preview.cycles.samples = 12
    preview.cycles.use_denoising = True
    preview.render.threads_mode = "FIXED"
    preview.render.threads = 7
    preview.render.resolution_x, preview.render.resolution_y = 960, 800
    preview.render.image_settings.file_format = "PNG"
    return preview


def main(args):
    scene = bpy.context.scene
    model = Kitchen({"hall": args.reference})
    oak = oak_material(model)
    metal = bpy.data.materials["steel"]
    lever = model.material("Тёмный металл дверной ручки", (.13, .112, .084), .31, .82)
    wall = next(obj for obj in scene.objects if obj.name.startswith("Стены с оконными"))
    inverse = wall.matrix_world.inverted()
    hit, at, _, _ = wall.ray_cast(inverse @ Vector((-1.7, 1.0323, .83)),
                                  inverse.to_3x3() @ Vector((-1, 0, 0)))
    if not hit:
        raise RuntimeError("The wall between the doors is missing from the apartment plan.")
    wall_x = (wall.matrix_world @ at).x
    for key, label in (("bath", "Ванная"), ("wc", "Туалет")):
        model.collection = bpy.data.collections[f"{label} · отделка и дверь"]
        for obj in list(model.collection.objects):
            if obj.name.startswith(OLD_DOOR_PARTS):
                bpy.data.objects.remove(obj, do_unlink=True)
        doorway(model, key, label, wall_x, oak, metal, lever)
    switches(model, wall_x)

    scene.name = "Ванная и туалет"
    review = review_scene(scene)
    for shot in (scene, review):
        shot.frame_start, shot.frame_end = 1, 24
        shot.timeline_markers.new("Двери закрыты", frame=1)
        shot.timeline_markers.new("Двери открыты", frame=24)
        shot.frame_set(1)
    bpy.context.window.scene = review
    for screen in bpy.data.screens:
        for editor in screen.areas:
            if editor.type == "VIEW_3D":
                viewport = editor.spaces.active
                viewport.region_3d.view_perspective = "CAMERA"
                viewport.shading.type = "MATERIAL"
                viewport.shading.use_scene_world = True
                viewport.shading.use_scene_lights = True
                viewport.overlay.show_overlays = False

    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output))
    review.render.filepath = str(args.preview)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for argument in ("reference", "output", "preview"):
        parser.add_argument("--" + argument, required=True, type=Path)
    main(parser.parse_args(sys.argv[sys.argv.index("--") + 1:]))
