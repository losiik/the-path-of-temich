"""Export the approved Blender room with packed, game-ready materials."""

import argparse
from collections import defaultdict
from math import pi
from pathlib import Path
import sys

import bpy
from mathutils import Matrix


WALLPAPER = "Синие обои · мраморный фон и серебряный орнамент"
GLASS = "Лёгкое отражение в стекле окна"
SKY = "Синие сумерки над городом"
DOOR_PIVOT = "Петля входной двери комнаты"
DOOR_MESH = "LosRoomDoorLeaf"
REAR_FLOOR_EDGE_Y = -1.6554
REAR_FINISH_Y = -1.575
TILE_SURFACES = {
    "ash": (.56, .80, False),
    "oak": (.66, .90, False),
    "dark_wood": (.47, .60, False),
    "honey": (.57, 1.28, True),
    "grey": (1.0, 1.0, True),
    "navy": (.54, .58, False),
    "cream": (.42, .52, False),
    "curtain": (.48, .68, True),
    "seat": (.53, .58, True),
}


def principled(material):
    return material.node_tree.nodes.get("Principled BSDF")


def texture_bake(scene, source, dimensions, resolution, name, output_socket, color_space):
    # Keep the real wall's local Y/Z coordinates, including its material scale.
    width, height, plane = dimensions
    half_x, half_y = width / 2, height / 2
    corners = [(-half_x, -half_y), (half_x, -half_y), (half_x, half_y), (-half_x, half_y)]
    if plane == "YZ":
        vertices = [(-.047, u, v) for u, v in corners]
    elif plane == "XZ":
        vertices = [(u, 0, v) for u, v in corners]
    else:
        vertices = [(u, v, 0) for u, v in corners]
    mesh = bpy.data.meshes.new("Material bake surface")
    mesh.from_pydata(vertices, [], [(0, 1, 2, 3)])
    uv = mesh.uv_layers.new()
    for corner, coordinates in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uv.data[corner].uv = coordinates
    obj = bpy.data.objects.new("Material bake surface", mesh)
    scene.collection.objects.link(obj)
    material = source.copy()
    mesh.materials.append(material)
    nodes, links = material.node_tree.nodes, material.node_tree.links
    emission = nodes.new("ShaderNodeEmission")
    links.new(output_socket(material), emission.inputs["Color"])
    links.new(emission.outputs[0], nodes.get("Material Output").inputs["Surface"])
    node = nodes.new("ShaderNodeTexImage")
    node.image = bpy.data.images.new(name, *resolution, alpha=False, float_buffer=False)
    node.image.colorspace_settings.name = color_space
    nodes.active = node
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.bake(type="EMIT", use_clear=True, margin=2)
    image = node.image
    image.pack()
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(mesh)
    bpy.data.materials.remove(material)
    return image


def color_socket(material):
    return principled(material).inputs["Base Color"].links[0].from_socket


def metallic_roughness_socket(material):
    nodes, links = material.node_tree.nodes, material.node_tree.links
    surface = principled(material)
    channels = nodes.new("ShaderNodeCombineColor")
    channels.inputs["Red"].default_value = 1.0
    links.new(surface.inputs["Roughness"].links[0].from_socket, channels.inputs["Green"])
    links.new(surface.inputs["Metallic"].links[0].from_socket, channels.inputs["Blue"])
    return channels.outputs[0]


def bake_game_materials(room):
    src = bpy.data.materials
    bake_scene = bpy.data.scenes.new("Material bake")
    bpy.context.window.scene = bake_scene
    bake_scene.render.engine = "CYCLES"
    bake_scene.render.threads_mode = "FIXED"
    bake_scene.render.threads = 8
    bake_scene.cycles.samples = 1
    src_wall = src[WALLPAPER]
    wall_size = (4.65, 2.70, "YZ")
    wall_res = (2304, 1344)
    wall_color = texture_bake(bake_scene, src_wall, wall_size, wall_res,
                             "Los wallpaper base color", color_socket, "sRGB")
    wall_mr = texture_bake(bake_scene, src_wall, wall_size, wall_res,
                          "Los wallpaper metallic roughness", metallic_roughness_socket, "Non-Color")

    textures = {}
    for name in sorted(TILE_SURFACES):
        w, h, vertical = TILE_SURFACES[name]
        dimensions = (w, h, "XZ" if vertical else "XY")
        textures[name] = texture_bake(bake_scene, src[name], dimensions, (320, 320),
                                      f"Los room {name}", color_socket, "sRGB")
    for mat in sorted((m for m in src if m.name.startswith("Дубовый паркет · тон")), key=lambda m: m.name):
        textures[mat.name] = texture_bake(bake_scene, mat, (.12, 1.10, "XY"), (128, 448),
                                          mat.name, color_socket, "sRGB")
    for mat in sorted((m for m in src if m.name.startswith("Тканевый переплёт")), key=lambda m: m.name):
        textures[mat.name] = texture_bake(bake_scene, mat, (.12, .23, "XZ"), (128, 192),
                                          mat.name, color_socket, "sRGB")

    src_sky = src[SKY]
    sky_color = texture_bake(
        bake_scene, src_sky, (1, 1, "XY"), (8, 320), "Los dusk sky gradient",
        lambda mat: next(node for node in mat.node_tree.nodes if node.type == "EMISSION").inputs["Color"].links[0].from_socket,
        "sRGB",
    )
    bpy.context.window.scene = room
    bpy.data.scenes.remove(bake_scene)

    for name, image in textures.items():
        material = src[name]
        node = material.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        material.node_tree.links.new(node.outputs["Color"], principled(material).inputs["Base Color"])

    nodes, links = src_wall.node_tree.nodes, src_wall.node_tree.links
    base = nodes.new("ShaderNodeTexImage")
    base.image = wall_color
    links.new(base.outputs["Color"], principled(src_wall).inputs["Base Color"])
    mr = nodes.new("ShaderNodeTexImage")
    mr.image = wall_mr
    split = nodes.new("ShaderNodeSeparateColor")
    links.new(mr.outputs["Color"], split.inputs["Color"])
    links.new(split.outputs["Green"], principled(src_wall).inputs["Roughness"])
    links.new(split.outputs["Blue"], principled(src_wall).inputs["Metallic"])

    nodes, links = src_sky.node_tree.nodes, src_sky.node_tree.links
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = sky_color
    emission = next(node for node in nodes if node.type == "EMISSION")
    links.new(tex.outputs["Color"], emission.inputs["Color"])
    emission.inputs["Strength"].default_value = 1.0

    glass = src[GLASS]
    glass.surface_render_method = "BLENDED"
    surface = principled(glass)
    surface.inputs["Base Color"].default_value = (.58, .69, .79, 1)
    surface.inputs["Alpha"].default_value = .065
    surface.inputs["Roughness"].default_value = .18
    glass.node_tree.links.new(surface.outputs[0], glass.node_tree.nodes.get("Material Output").inputs["Surface"])


def offset_from_shared_shell(name, mesh):
    """Keep the new finish just inside the original apartment's wall planes."""
    at_rear_crown = name.startswith("Профиль потолочного карниза") and all(
        vertex.co.y < REAR_FLOOR_EDGE_Y + .045 for vertex in mesh.vertices
    )
    if name == "Сине-зелёная стена":
        offset = (-.012, 0, 0)
    elif name.startswith(("Серая стена у двери", "Стена над дверью")):
        offset = (.012, 0, 0)
    elif name == "Стена за кроватью" or at_rear_crown:
        # The partition's inner face is .0744 m inside the floor outline.
        offset = (0, REAR_FINISH_Y - REAR_FLOOR_EDGE_Y, 0)
    elif name.startswith("Простенок"):
        offset = (0, -.012, 0)
    else:
        return
    for vertex in mesh.vertices:
        vertex.co.x += offset[0]
        vertex.co.y += offset[1]
        vertex.co.z += offset[2]


def export_room(path):
    room = bpy.data.scenes["Комната Лося"]
    bpy.context.window.scene = room
    room.frame_set(1)
    bake_game_materials(room)
    graph = bpy.context.evaluated_depsgraph_get()
    hinge = room.objects[DOOR_PIVOT]
    hinge_space = hinge.matrix_world.inverted()
    closed_door = Matrix.Translation(hinge.matrix_world.translation) @ Matrix.Rotation(pi / 2, 4, "Z")
    batches = defaultdict(list)
    export = bpy.data.collections.new("Los room export")
    room.collection.children.link(export)
    for coll in room.collection.children:
        if not coll.name[:2].isdigit():
            continue
        side = "LosExterior" if coll.name.startswith("10") else "LosInterior"
        for source in coll.objects:
            if source.type != "MESH":
                continue
            mesh = bpy.data.meshes.new_from_object(source.evaluated_get(graph), depsgraph=graph,
                                                   preserve_all_data_layers=True)
            if source.parent == hinge:
                mesh.transform(hinge_space @ source.matrix_world)
                name = DOOR_MESH
            else:
                mesh.transform(source.matrix_world)
                offset_from_shared_shell(source.name, mesh)
                mat = mesh.materials[0].name
                label = source.name if mat == GLASS else mat
                name = f"{side} {coll.name[:2]} - {label}"
            obj = bpy.data.objects.new(name, mesh)
            export.objects.link(obj)
            batches[name].append(obj)

    joined = []
    if DOOR_MESH not in batches:
        raise RuntimeError("The bedroom door is missing its movable leaf.")
    for name, parts in batches.items():
        bpy.ops.object.select_all(action="DESELECT")
        for part in parts:
            part.select_set(True)
        main = parts[0]
        bpy.context.view_layer.objects.active = main
        if len(parts) > 1:
            bpy.ops.object.join()
        if name == DOOR_MESH:
            main.matrix_world = closed_door
        joined.append(main)
    for part in joined:
        part.select_set(True)
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", use_selection=True,
        export_yup=True, export_animations=False,
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    export_room(parser.parse_args(sys.argv[sys.argv.index("--") + 1:]).output)
