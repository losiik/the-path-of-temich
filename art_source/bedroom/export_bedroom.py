"""Export the approved bedroom with its textures, movable door and mirror."""

import argparse
from collections import defaultdict
from math import pi
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "los_room")]
from build_bedroom import DEPTH, HALF, ROOM
from export_godot import color_socket, principled, texture_bake


PIVOT = "Петля входной двери спальни"
LEAF = "BedroomDoorLeaf"
MIRROR = "BedroomMirror"
SKY = "Синие сумерки над городом"
QUILT = "Серо-голубое цветочное покрывало"
GLASS = ("Прозрачное стекло балконного блока", "Дымчатое стекло книжных шкафов")
SURFACES = {
    "wall": (1.0, 1.0, "YZ"),
    "oak": (.54, .82, "XY"),
    "headboard": (.85, .58, "XZ"),
    "rosewood": (.63, 1.45, "XZ"),
    "linen": (.53, .59, "XY"),
    "cream": (.42, .65, "XZ"),
    "Плотные бежевые шторы": (.46, .71, "XZ"),
}


def bake_textures(room):
    mats = bpy.data.materials
    bake_scene = bpy.data.scenes.new("Bedroom texture bake")
    bpy.context.window.scene = bake_scene
    bake_scene.render.engine = "CYCLES"
    bake_scene.render.threads_mode = "FIXED"
    bake_scene.render.threads = 8
    bake_scene.cycles.samples = 1
    textures = {}
    for name, dimensions in SURFACES.items():
        textures[name] = texture_bake(bake_scene, mats[name], dimensions, (320, 320),
                                      f"Bedroom {name}", color_socket, "sRGB")
    for mat in list(mats):
        if mat.name.startswith("Дубовая планка · тон"):
            textures[mat.name] = texture_bake(bake_scene, mat, (.12, 1.12, "XY"), (128, 448),
                                              mat.name, color_socket, "sRGB")
    textures[QUILT] = texture_bake(bake_scene, mats[QUILT], (1, 1, "XY"), (768, 768),
                                    "Bedroom blue-grey floral cover", color_socket, "sRGB")
    sky = mats[SKY]
    sky_image = texture_bake(
        bake_scene, sky, (1, 1, "XY"), (8, 320), "Bedroom dusk sky",
        lambda mat: next(node for node in mat.node_tree.nodes if node.type == "EMISSION").inputs["Color"].links[0].from_socket,
        "sRGB",
    )
    bpy.context.window.scene = room
    bpy.data.scenes.remove(bake_scene)
    for name, image in textures.items():
        material = mats[name]
        node = material.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        material.node_tree.links.new(node.outputs["Color"], principled(material).inputs["Base Color"])

    nodes, links = sky.node_tree.nodes, sky.node_tree.links
    node = nodes.new("ShaderNodeTexImage")
    node.image = sky_image
    emission = next(node for node in nodes if node.type == "EMISSION")
    links.new(node.outputs["Color"], emission.inputs["Color"])
    emission.inputs["Strength"].default_value = 1

    for name, opacity in zip(GLASS, (.064, .14)):
        material = mats[name]
        material.surface_render_method = "BLENDED"
        surface = principled(material)
        surface.inputs["Alpha"].default_value = opacity
        material.node_tree.links.new(surface.outputs[0], material.node_tree.nodes.get("Material Output").inputs["Surface"])
    mats["mirror"].name = "Bedroom silvered mirror"


def finish_position(source):
    """Inset visual finishes from the structural faces used by the game shell."""
    at = ROOM.inverted() @ source.matrix_world.translation
    name = source.name
    if name.startswith(("Стена у изголовья", "Стеновой участок справа", "Перемычка над входом",
                        "Белый потолочный карниз", "Дубовый плинтус")):
        local = Vector((.012 if at.x < 0 else -.012, 0, 0))
    elif name.startswith(("Задняя стена за шкафом", "Белый торцевой карниз", "Торцевой дубовый плинтус",
                          "Стена по краю балконного блока", "Стена над балконным блоком", "Ниша под подоконником")):
        local = Vector((0, .012 if at.y < DEPTH/2 else -.012, 0))
    elif name.startswith(("Тонкий стебель на обоях", "Небольшой лист на обоях")):
        # These curves were authored directly into the mesh coordinates.
        center = sum((Vector(v) for v in source.bound_box), Vector()) / 8
        panel = ROOM.inverted() @ (source.matrix_world @ center)
        if abs(panel.x) > HALF - .045:
            local = Vector((.012 if panel.x < 0 else -.012, 0, 0))
        else:
            local = Vector((0, .012, 0))
    else:
        return source.matrix_world
    return Matrix.Translation(ROOM.to_3x3() @ local) @ source.matrix_world


def export_bedroom(path):
    room = bpy.data.scenes["Спальня"]
    bpy.context.window.scene = room
    room.frame_set(1)
    bake_textures(room)
    graph = bpy.context.evaluated_depsgraph_get()
    hinge = room.objects[PIVOT]
    hinge_space = hinge.matrix_world.inverted()
    # Hang the interactive leaf on the other jamb so it can swing in and leave
    # a clear route between the doorway and the wardrobe.
    closed_at = hinge.matrix_world.translation + Vector((0, .90, 0))
    closed_pose = Matrix.Translation(closed_at) @ Matrix.Rotation(-pi/2, 4, "Z")
    batches = defaultdict(list)
    export = bpy.data.collections.new("Bedroom geometry for Godot")
    room.collection.children.link(export)
    for coll in room.collection.children:
        if not coll.name[:2].isdigit():
            continue
        group = "BedroomExterior" if coll.name.startswith("10") else "BedroomInterior"
        for source in coll.objects:
            if source.type != "MESH":
                continue
            mesh = bpy.data.meshes.new_from_object(source.evaluated_get(graph), depsgraph=graph,
                                                   preserve_all_data_layers=True)
            if source.parent == hinge:
                mesh.transform(hinge_space @ source.matrix_world)
                name = LEAF
            else:
                mesh.transform(finish_position(source))
                mat = mesh.materials[0].name
                label = source.name if mat in GLASS else mat
                name = MIRROR if mat == "Bedroom silvered mirror" else f"{group} {coll.name[:2]} - {label}"
            obj = bpy.data.objects.new(name, mesh)
            export.objects.link(obj)
            batches[name].append(obj)

    if not {LEAF, MIRROR}.issubset(batches):
        raise RuntimeError("The bedroom is missing its separate door or mirror geometry.")
    joined = []
    for name, parts in batches.items():
        bpy.ops.object.select_all(action="DESELECT")
        for part in parts:
            part.select_set(True)
        main = parts[0]
        bpy.context.view_layer.objects.active = main
        if len(parts) > 1:
            bpy.ops.object.join()
        if name == LEAF:
            main.matrix_world = closed_pose
        joined.append(main)
    for part in joined:
        part.select_set(True)
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                              export_yup=True, export_animations=False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    export_bedroom(parser.parse_args(sys.argv[sys.argv.index("--") + 1:]).output)
