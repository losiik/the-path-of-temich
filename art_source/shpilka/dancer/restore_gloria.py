"""Place the supplied Gloria mesh and export a lightly simplified game copy."""

import argparse
from math import pi
from pathlib import Path
import sys

import bpy
from mathutils.bvhtree import BVHTree


HEIGHT = 1.68
STAGE_POSITION = (-2.36, -.14, .350)
GAME_TRIANGLE_RATIO = .80


def restore(source, blend_output, game_output):
    scene = bpy.context.scene
    old = next(child for child in scene.collection.children if child.name.startswith("12"))
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.import_scene.gltf(filepath=str(source), merge_vertices=False)
    model = next(obj for obj in bpy.context.selected_objects if obj.type == "MESH")
    model.name = "Gloria"

    collection = bpy.data.collections.new("12 · Глория")
    scene.collection.children.link(collection)
    for owner in list(model.users_collection):
        owner.objects.unlink(model)
    collection.objects.link(model)
    for obj in list(old.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(old)

    low = min(vertex.co.z for vertex in model.data.vertices)
    high = max(vertex.co.z for vertex in model.data.vertices)
    scale = HEIGHT/(high-low)
    model.scale = (scale,)*3
    model.rotation_mode = "XYZ"
    model.rotation_euler = (0, 0, pi/2)
    model.location = STAGE_POSITION
    model.location.z -= low*scale
    bpy.context.view_layer.objects.active = model
    model.select_set(True)
    scene.frame_set(1)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_output), compress=True)

    original_faces = len(model.data.polygons)
    original = [model.data.vertices[index].co.copy() for index in range(0, len(model.data.vertices), 37)]
    reduce = model.modifiers.new("Оптимизация сетки для Godot", "DECIMATE")
    reduce.ratio = GAME_TRIANGLE_RATIO
    bpy.context.view_layer.update()
    surface = BVHTree.FromObject(model, bpy.context.evaluated_depsgraph_get())
    deviation = sorted(surface.find_nearest(point)[3]*scale for point in original)
    percentile = deviation[int(len(deviation)*.99)]
    if percentile > .0005 or deviation[-1] > .003:
        model.modifiers.remove(reduce)
    else:
        bpy.ops.object.modifier_apply(modifier=reduce.name)
    print(f"Gloria: {original_faces} → {len(model.data.polygons)} faces. "
          f"Sample deviation p99={percentile*1000:.3f} mm, max={deviation[-1]*1000:.3f} mm.", flush=True)
    bpy.ops.export_scene.gltf(
        filepath=str(game_output), export_format="GLB", use_selection=True,
        export_animations=False,
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("blend_output", type=Path)
    parser.add_argument("game_output", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    restore(args.source, args.blend_output, args.game_output)
