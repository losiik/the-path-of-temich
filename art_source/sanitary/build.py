"""Fit the bathroom and WC photo references to the apartment's existing plan."""

import argparse
import math
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parent / "kitchen"))
sys.path.insert(0, str(HERE))
from modeling import Kitchen, patch
from fixtures import bathroom, toilet
from laundry import furnish_laundry


BACK, ENTRY = -4.85, -2.9735358
BATH = (-.681, 1.018)
WC = (1.104, 1.799)
CEILING = 2.64
DOORS = {"bath": (-.0393, .9135), "wc": (1.1511, 1.7505)}


def photo_material(model, name, photo, corners, size, gain, roughness, bump=0):
    texture = model.sample(name, photo, corners, size)
    if gain != 1:
        pixels = np.empty(len(texture.pixels), dtype=np.float32)
        texture.pixels.foreach_get(pixels)
        channels = pixels.reshape(-1, 4)
        channels[:, :3] = np.clip(channels[:, :3] * gain, 0, 1)
        texture.pixels.foreach_set(pixels)
        texture.update()
        texture.pack()
    return model.material(name, (.37, .33, .28), roughness, texture=texture, bump=bump)


def materials(model):
    values = {
        "plaster": ((.57, .515, .432), .89, 0, .0011),
        "ceiling": ((.68, .64, .56), .93, 0, .0005),
        "grout": ((.27, .244, .205), .89, 0, .001),
        "wall_bath": ((.54, .483, .382), .41, 0, .00022),
        "wall_wc": ((.65, .624, .556), .36, 0, .00020),
        "porcelain": ((.83, .82, .76), .22, 0, .00012),
        "apron": ((.69, .655, .570), .39, 0, .00055),
        "drawer": ((.55, .524, .463), .38, 0, .00026),
        "louver": ((.68, .626, .511), .56, 0, .00035),
        "chrome": ((.54, .552, .548), .24, .93, 0),
        "mirror": ((.92, .942, .95), .018, 1, 0),
        "steel": ((.305, .312, .313), .35, .76, .0002),
        "washer": ((.076, .081, .085), .37, .27, .00032),
        "rubber": ((.021, .021, .019), .78, 0, .00028),
        "recess": ((.014, .013, .011), .86, 0, 0),
        "door_end": ((.28, .120, .043), .57, 0, .0003),
        "wood": ((.48, .248, .103), .52, 0, .0005),
        "paper": ((.80, .784, .724), .91, 0, .00042),
        "teal": ((.05, .245, .272), .62, 0, .0007),
        "red": ((.40, .037, .025), .46, 0, 0),
        "orange": ((.51, .239, .068), .5, 0, .00025),
        "sponge": ((.58, .48, .145), .93, 0, .002),
        "clear_plastic": ((.61, .65, .55), .26, 0, .0006),
        "glass": ((.70, .80, .81), .115, 0, 0),
        "water": ((.49, .62, .60), .065, 0, 0),
    }
    m = {key: model.material(key, color, rough, metal, bump=bump)
         for key, (color, rough, metal, bump) in values.items()}
    for key, transmission in (("clear_plastic", .53), ("glass", .88), ("water", .72)):
        surface = next(n for n in m[key].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        surface.inputs["Transmission Weight"].default_value = transmission
        surface.inputs["IOR"].default_value = 1.33 if key == "water" else 1.46

    textures = [
        ("wood_photo", "Honey oak photographed from the door", "wc",
         [(1188, 449), (1325, 490), (1157, 1973), (1266, 2019)], (256, 960), 1.04, .52, .0004),
        ("floor_bath", "Bathroom mosaic porcelain from the photo", "bath",
         [(662, 2048), (818, 2061), (640, 2225), (831, 2241)], (384, 384), 1.03, .55, .00044),
        ("floor_wc", "WC beige stoneware from the photo", "wc",
         [(643, 1980), (796, 1948), (655, 2182), (857, 2130)], (384, 384), 1.12, .53, .00044),
        ("border", "Narrow decorative bath tile strip", "bath",
         [(524, 1299), (1117, 1293), (527, 1326), (1110, 1328)], (720, 48), 1.18, .43, .0002),
        ("towel", "Petrol blue leaf towel from the photo", "bath",
         [(546, 580), (946, 580), (553, 1079), (1006, 1031)], (614, 780), (1.09, 1.24, 1.57), .92, .00078),
        ("curtain", "Printed shower curtain from the photo", "bath",
         [(312, 621), (489, 623), (385, 1510), (509, 1513)], (416, 990), 1.14, .74, .00036),
    ]
    for key, label, reference, corners, size, gain, roughness, bump in textures:
        m[key] = photo_material(model, label, reference, corners, size, gain, roughness, bump)
    m["wallpaper"] = photo_material(
        model, "Corridor paper with fine vertical lines", "wc",
        [(24, 1320), (115, 1323), (28, 1801), (188, 1803)], (160, 380), .94, .94, .001,
    )
    return m


def floor(model, m, bounds, key):
    low, high = bounds
    width = high - low
    model.box("Subfloor and joints", ((ENTRY + BACK) / 2, (low + high) / 2, .009),
              (ENTRY - BACK, width, .015), m["grout"], 0)
    columns = 6
    rows = 5 if key == "bath" else 2
    pitch_x, pitch_y = (ENTRY - BACK) / columns, width / rows
    for column in range(columns):
        x = BACK + (column + .5) * pitch_x
        for row in range(rows):
            y = low + (row + .5) * pitch_y
            tile = model.box(
                "Bathroom mosaic floor tile" if key == "bath" else "Beige WC floor tile",
                (x, y, .020), (pitch_x - .0032, pitch_y - .0032, .012),
                m["floor_" + key], .0014,
            )
            mapping = tile.data.uv_layers.active.data
            if (column + row) % 2:
                for loop in mapping:
                    loop.uv = (1 - loop.uv.x, 1 - loop.uv.y)


def wall_tiles(model, m, bounds, key):
    low, high = bounds
    width = high - low
    center_y, center_x = (low + high) / 2, (BACK + ENTRY) / 2
    for name, pos, size in [
        ("Back wall bed", (BACK + .004, center_y, CEILING / 2), (.01, width, CEILING)),
        ("Left wall bed", (center_x, low + .004, CEILING / 2), (ENTRY - BACK, .01, CEILING)),
        ("Right wall bed", (center_x, high - .004, CEILING / 2), (ENTRY - BACK, .01, CEILING)),
    ]:
        model.box(name, pos, size, m["grout"], 0)
    material = m["wall_" + key]
    top = 2.30 if key == "bath" else 2.49
    panel_z = .68 if key == "bath" else .075
    rows = [(0.025, panel_z)]
    if key == "bath":
        rows.append((panel_z, panel_z + .055))
    start = rows[-1][1]
    while start < top - .003:
        rows.append((start, min(top, start + (.30 if key == "bath" else .318))))
        start = rows[-1][1]
    for side in ("back", "left", "right"):
        start = low if side == "back" else BACK
        end = high if side == "back" else ENTRY + .034
        across = end - start
        divisions = round(across / (.295 if key == "bath" else .325))
        plane = BACK + .013 if side == "back" else (low + .013 if side == "left" else high - .013)
        def place(at, z):
            return (plane, at, z) if side == "back" else (at, plane, z)
        for row, (lower, upper) in enumerate(rows):
            center_z = (lower + upper) / 2
            if key == "bath" and row == 1:
                normal_offset = .004 if side != "right" else -.004
                position = list(place((start + end) / 2, center_z))
                position[0 if side == "back" else 1] += normal_offset
                tangent = (0, across, 0) if side == "back" else (across, 0, 0)
                model.pane("Photographed ornamental tile border", position, tangent, (0, 0, upper - lower), m["border"])
                continue
            tile_width = across / divisions
            for col in range(divisions):
                length = tile_width - .0027
                height = upper - lower - .0024
                size = (.008, length, height) if side == "back" else (length, .008, height)
                model.box("Beige wall tile", place(start + (col + .5) * tile_width, center_z),
                          size, material, .0009)
        length = across + .008
        size = (.012, length, CEILING - top) if side == "back" else (length, .012, CEILING - top)
        model.box("Plaster above wall tiles", place((start + end) / 2, (top + CEILING) / 2),
                  size, m["plaster"], .001)
    return model.box("Painted ceiling", (center_x, center_y, CEILING),
                     (ENTRY - BACK, width, .034), m["ceiling"], .002)


def doorway(model, m, key, bounds):
    low, high = DOORS[key]
    middle = (low + high) / 2
    height = 2.095
    facing_x = ENTRY + .063
    for y in (low, high):
        model.box("Honey-oak door jamb", (ENTRY, y, height / 2), (.176, .042, height),
                  m["wood_photo"], .006)
        for side in (-1, 1):
            model.box("Oak casing moulding", (ENTRY + side * .107, y, height / 2),
                      (.027, .076, height + .031), m["wood_photo"], .008)
    model.box("Top of oak frame", (ENTRY, middle, height), (.187, high - low + .076, .076),
              m["wood_photo"], .006)
    model.box("Solid wood threshold", (ENTRY + .045, middle, .027), (.122, high - low, .042),
              m["door_end"], .009)
    model.box("Worn pale stone threshold", (ENTRY - .076, middle, .027), (.144, high - low - .037, .027),
              m["floor_wc"], .004)
    for start, end in [(bounds[0], low - .035), (high + .035, bounds[1])]:
        if end > start:
            model.box("Hall wallpaper at the opening", (facing_x + .056, (start + end) / 2, height / 2),
                      (.013, end - start, height), m["wallpaper"], .001)
    model.box("Wallpaper over the frame", (facing_x + .056, sum(bounds) / 2, 2.385),
              (.016, bounds[1] - bounds[0], .51), m["wallpaper"], .001)

    hinge = low + .028 if key == "bath" else high - .028
    swing = math.radians(9 if key == "bath" else -8)
    heading = Vector((math.cos(swing), math.sin(swing), 0))
    cross = Vector((-heading.y, heading.x, 0))
    start = Vector((ENTRY + .077, hinge, 0))
    leaf_w = high - low - .058
    def pt(distance, depth, z):
        return start + heading * distance + cross * depth + Vector((0, 0, z))
    model.box("Open honey oak door", pt(leaf_w / 2, 0, 1.047), (leaf_w, .039, 2.025),
              m["wood_photo"], .006, (0, 0, swing))
    for direction in (-1, 1):
        face = cross * direction
        for z, h in ((.53, .681), (1.52, .765)):
            model.box("Shallow routed oak door panel", pt(leaf_w / 2, .020 * direction, z),
                      (leaf_w - .10, .008, h), m["wood_photo"], .006, (0, 0, swing))
        at = pt(leaf_w - .075, .020 * direction, 1.018)
        model.tube("Brushed lever rosette", [at, at + face * .012], .021, m["steel"], 24)
        model.curve("Curved nickel door lever", [at + face * .011, at + face * .078,
                    at + face * .072 - heading * .072, at + face * .060 - heading * .096], .010, m["chrome"])
    for z in (.23, 1.84):
        model.tube("Door pivot hinge", [pt(.018, 0, z - .039), pt(.018, 0, z + .039)],
                   .010, m["steel"], 18)
    if key == "wc":
        switch_y = low - .15
        model.box("Ivory switch plate by WC", (facing_x + .070, switch_y, .83),
                  (.026, .18, .071), m["porcelain"], .004)
        for dy in (-.054, 0, .054):
            model.box("Off-white toggle", (facing_x + .086, switch_y + dy, .829),
                      (.012, .049, .050), m["apron"], .002)


def camera(scene, name, position, focus, lens):
    data = bpy.data.cameras.new(name)
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = position
    obj.rotation_euler = (Vector(focus) - obj.location).to_track_quat("-Z", "Y").to_euler()
    data.lens = lens
    data.clip_start = .019
    return obj


def area(scene, name, position, target, power, color, size, *, visible_in_gloss=True):
    data = bpy.data.lights.new(name, "AREA")
    data.energy, data.color, data.shape, data.size = power, color, "DISK", size
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = position
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()
    obj.visible_glossy = visible_in_gloss
    if not visible_in_gloss:
        data.specular_factor = 0


def mirror_preview(scene):
    """Share one aligned real-time reflection plane between the coplanar doors."""
    probe = bpy.data.objects.get("Shared vanity reflection plane")
    if probe is None:
        data = bpy.data.lightprobes.new("Vanity mirror reflection plane", "PLANE")
        probe = bpy.data.objects.new("Shared vanity reflection plane", data)
        scene.collection.objects.link(probe)
    probe.data.influence_distance = .12
    probe.data.clip_start = .002
    probe.data.show_influence = False
    probe.location = (-3.641, .842, 1.554)
    probe.rotation_euler = (math.pi / 2, 0, 0)
    probe.scale = (.424, .404, 1)
    # Keep the doors and their backing out of their own reflection capture.
    for obj in scene.objects:
        if obj.name.endswith(("full-height mirror", "cabinet door backing")) or obj.name == "White wall-mounted vanity cabinet":
            obj.hide_probe_plane = True
    bpy.data.materials["mirror"].use_backface_culling = True
    scene.eevee.use_raytracing = True
    scene.eevee.ray_tracing_method = "SCREEN"


def plan_labels(scene):
    font = bpy.data.fonts.load("C:/Windows/Fonts/segoeuib.ttf")
    letter = bpy.data.materials.new("Charcoal plan lettering")
    letter.diffuse_color = (.104, .061, .031, 1)
    labels = [
        ("Ванная", (-3.91, .21, 2.76), .143),
        ("Туалет", (-3.57, 1.48, 2.76), .125),
        ("К кухне ↑", (-2.28, 2.00, 2.76), .115),
        ("Коридор", (-2.26, -.28, 2.76), .109),
    ]
    for string, location, size in labels:
        data = bpy.data.curves.new(string, "FONT")
        data.body, data.font, data.align_x, data.size = string, font, "CENTER", size
        data.materials.append(letter)
        data.extrude = .0002
        obj = bpy.data.objects.new(string, data)
        scene.collection.objects.link(obj)
        obj.location = location
        obj.color = (.12, .065, .035, 1)


def main():
    parser = argparse.ArgumentParser()
    for flag in ("shell", "bath", "wc", "output", "renders"):
        parser.add_argument("--" + flag, type=Path, required=True)
    review_views = ("bathroom", "toilet", "vanity", "bucket", "laundry", "bathroom-plan")
    parser.add_argument("--views", nargs="+", choices=review_views, default=review_views)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(args.shell))
    for obj in bpy.context.selected_objects:
        if obj.name.startswith(("Ванна", "Туалет ·", "Унитаз ·")) or obj.name in ("Пол · Ванная", "Пол · Туалет"):
            obj.hide_render = True
            obj.hide_set(True)
    model = Kitchen({"bath": args.bath, "wc": args.wc})
    m = materials(model)
    ceilings = []
    for key, bounds, furnisher, label in [
        ("bath", BATH, bathroom, "Ванная"),
        ("wc", WC, toilet, "Туалет"),
    ]:
        model.in_collection(f"{label} · отделка и дверь")
        floor(model, m, bounds, key)
        ceilings.append(wall_tiles(model, m, bounds, key))
        doorway(model, m, key, bounds)
        model.in_collection(f"{label} · сантехника и предметы")
        furnisher(model, m)
    model.in_collection("Ванная · полотенцесушитель и стирка")
    furnish_laundry(model, m)

    scene = bpy.context.scene
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (.31, .285, .23, 1)
    background.inputs["Strength"].default_value = .18
    mirror_preview(scene)
    area(scene, "Warm hallway bounce at the bathroom", (-2.16, .465, 2.27),
         (-4.62, .30, .88), 61, (1, .80, .62), .77)
    area(scene, "Bounce under the bathroom ceiling", (-3.80, .23, 2.57),
         (-4.45, .34, .58), 18, (1, .95, .88), .63)
    area(scene, "Soft reflected light at the vanity", (-3.04, -.12, 1.45),
         (-3.61, .79, .64), 8, (.78, .87, 1), .42, visible_in_gloss=False)
    area(scene, "Warm hallway light toward the WC", (-2.13, 1.45, 2.18),
         (-4.60, 1.43, .80), 46, (1, .81, .59), .55)
    area(scene, "Soft fill in the WC", (-3.42, 1.45, 2.32),
         (-4.54, 1.45, .64), 9, (1, .93, .79), .42)

    bath_view = camera(scene, "Ванная · из коридора", (-2.29, .398, 1.54), (-4.35, .42, 1.115), 17.4)
    wc_view = camera(scene, "Туалет · из коридора", (-2.24, 1.395, 1.57), (-4.40, 1.461, .875), 17.3)
    vanity_view = camera(scene, "Ванная · отражение в зеркале", (-3.604, -.093, 1.535),
                         (-3.634, .857, 1.446), 23.5)
    bucket_view = camera(scene, "Ванная · ведро у стиралки", (-3.55, .316, .615),
                         (-3.972, -.198, .125), 30)
    laundry_view = camera(scene, "Ванная · полотенцесушитель", (-2.97, .390, 1.51),
                           (-3.573, -.563, 1.275), 25.5)
    scene.camera = vanity_view
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.cycles.preview_samples = 12
    scene.cycles.use_preview_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 840, 1160
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = -.02
    for screen in bpy.data.screens:
        for area_ui in screen.areas:
            if area_ui.type == "VIEW_3D":
                viewport = area_ui.spaces.active
                viewport.region_3d.view_perspective = "CAMERA"
                viewport.shading.type = "MATERIAL"
                viewport.shading.use_scene_world = True
                viewport.shading.use_scene_lights = True
                viewport.shading.use_scene_world_render = True
                viewport.shading.use_scene_lights_render = True
                viewport.overlay.show_overlays = False
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.renders.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output))

    room_views = {"bathroom": bath_view, "toilet": wc_view, "vanity": vanity_view,
                  "bucket": bucket_view, "laundry": laundry_view}
    for name in args.views:
        if name not in room_views:
            continue
        scene.camera = room_views[name]
        scene.render.filepath = str(args.renders / f"{name}.png")
        bpy.ops.render.render(write_still=True)

    if "bathroom-plan" not in args.views:
        return
    for ceiling in ceilings:
        ceiling.hide_render = True
    bpy.data.objects["Frosted bathroom ceiling fixture"].hide_render = True
    plan_labels(scene)
    plan = camera(scene, "План · порядок дверей", (-3.50, .62, 6), (-3.50, .62, 0), 35)
    plan.rotation_euler = (0, 0, 0)
    plan.data.type = "ORTHO"
    plan.data.ortho_scale = 3.78
    scene.camera = plan
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_cavity = True
    scene.display.shading.cavity_type = "BOTH"
    scene.render.resolution_x, scene.render.resolution_y = 1040, 900
    scene.render.filepath = str(args.renders / "bathroom-plan.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
