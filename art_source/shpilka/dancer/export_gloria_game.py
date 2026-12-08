"""Export Gloria's club dance with joint-volume preservation for Godot."""

import argparse
from collections import defaultdict
from pathlib import Path
import sys

import bpy
import numpy as np
from bpy_extras.anim_utils import action_ensure_channelbag_for_slot
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from blend_gloria_skin import blend_skin_glb
from finish_gloria_skin import finish_gloria_skin, finish_skin_normals
from rebind_gloria import add_weight_group, coordinates
from retarget_unity_dance import BakedMotion


SUBDIVISIONS = 8
VOLUME_GROUP = "Объём рук и ног"
BEND_CHAINS = (
    ("upperarm01", "lowerarm01", "wrist"),
    ("upperleg01", "lowerleg01", "foot"),
)
VALIDATION_FRAMES = (1, 39, 92, 134, 183, 235, 291, 323, 381, 435, 457, 497, 552, 608, 647, 659, 672)


def reduce_mesh(model):
    mesh = model.data
    probes = [mesh.vertices[index].co.copy() for index in range(0, len(mesh.vertices), 73)]
    old_count = len(mesh.polygons)
    deformers = list(model.modifiers)
    for modifier in deformers:
        modifier.show_viewport = False
    caps = np.empty(len(mesh.polygons), dtype=np.int32)
    mesh.attributes["Gloria reconstructed surface"].data.foreach_get("value", caps)
    protected = {vertex for polygon in np.flatnonzero(caps) for vertex in mesh.polygons[int(polygon)].vertices}
    weights = model.vertex_groups.new(name="Keep restored contacts")
    weights.add(list(protected), 1., "REPLACE")
    modifier = model.modifiers.new("Game mesh reduction", "DECIMATE")
    modifier.vertex_group = weights.name
    modifier.invert_vertex_group = True
    modifier.ratio = min(1., 190_000 / old_count)
    bpy.context.view_layer.objects.active = model
    model.select_set(True)
    bpy.ops.object.modifier_move_to_index(modifier=modifier.name, index=0)
    bpy.context.view_layer.update()
    reduced = BVHTree.FromObject(model, bpy.context.evaluated_depsgraph_get())
    error = np.array([reduced.find_nearest(point)[3] for point in probes])
    if np.quantile(error, .99) > .001 or error.max() > .005:
        raise RuntimeError(f"Mesh reduction distorts the surface by up to {error.max():.4f} m")
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    if len(model.data.polygons) > 250_000:
        raise RuntimeError(f"Game mesh still contains {len(model.data.polygons)} faces")
    temporary_group = model.vertex_groups.get("Keep restored contacts")
    if temporary_group is not None:
        model.vertex_groups.remove(temporary_group)
    for modifier in model.modifiers:
        modifier.show_viewport = True
    bpy.context.view_layer.update()
    print(f"Triangles: {old_count} → {len(model.data.polygons)}; max sampled rest deviation {error.max()*1000:.2f} mm", flush=True)


def capture_poses(scene, model, indexes):
    poses = {}
    for frame in VALIDATION_FRAMES:
        scene.frame_set(frame)
        evaluated = model.evaluated_get(bpy.context.evaluated_depsgraph_get())
        poses[frame] = coordinates(evaluated.data.vertices)[indexes]
    return poses


def game_weights(model):
    names = [group.name for group in model.vertex_groups]
    weights = np.zeros((len(model.data.vertices), len(names)), dtype=np.float32)
    for vertex in model.data.vertices:
        for item in vertex.groups:
            weights[vertex.index, item.group] = item.weight
    volume = weights[:, names.index(VOLUME_GROUP)].copy()
    weights[:, names.index(VOLUME_GROUP)] = 0
    weights /= np.maximum(weights.sum(axis=1, keepdims=True), 1e-8)
    groups = {name: weights[:, i] for i, name in enumerate(names) if name != VOLUME_GROUP}
    helpers = {}
    for side in "LR":
        for chain in BEND_CHAINS:
            for first, second in zip(chain, chain[1:]):
                a, b = f"{first}.{side}", f"{second}.{side}"
                wa, wb = groups[a], groups[b]
                amount = wa + wb
                eligible = (amount >= .96) & (wa > .001) & (wb > .001) & (volume > .001)
                blend = np.divide(wb, amount, out=np.zeros_like(wb), where=eligible)
                knots = blend * SUBDIVISIONS
                preserve = amount * volume * eligible
                wa *= 1 - volume * eligible
                wb *= 1 - volume * eligible
                for step in range(SUBDIVISIONS + 1):
                    weight = preserve * np.maximum(0, 1 - np.abs(knots - step))
                    if step == 0:
                        wa += weight
                    elif step == SUBDIVISIONS:
                        wb += weight
                    elif weight.max() >= .0005:
                        name = f"volume_{second}_{side}_{step}"
                        groups[name] = weight
                        helpers[name] = a, b, step / SUBDIVISIONS
    model.vertex_groups.clear()
    matrix = np.stack(list(groups.values()), axis=1)
    excess = np.argpartition(matrix, -4, axis=1)[:, :-4]
    np.put_along_axis(matrix, excess, 0, axis=1)
    matrix /= np.maximum(matrix.sum(axis=1, keepdims=True), 1e-8)
    for name, weight in zip(groups, matrix.T):
        add_weight_group(model, name, weight)
    return helpers


def dual_quaternion(matrix):
    real = matrix.to_quaternion().normalized()
    translation = Quaternion((0, *matrix.translation)) @ real
    return np.array(real), np.array(translation) * .5


def blend_joints(first, second, t):
    a, da = first
    b, db = second
    sign = -1 if np.dot(a, b) < 0 else 1
    real = a * (1 - t) + b * (t * sign)
    dual = da * (1 - t) + db * (t * sign)
    norm = np.linalg.norm(real)
    rotation = Quaternion(real / norm)
    translation = Quaternion(dual / norm) @ rotation.conjugated()
    return Matrix.Translation(Vector((translation.x, translation.y, translation.z)) * 2) @ rotation.to_matrix().to_4x4()


def bake_helpers(scene, model, rig, helpers):
    active = bpy.context.view_layer.objects
    active.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (first, _, _) in helpers.items():
        source = rig.data.edit_bones[first]
        bone = rig.data.edit_bones.new(name)
        bone.head, bone.tail, bone.roll = source.head, source.tail, source.roll
    bpy.ops.object.mode_set(mode="OBJECT")

    rests = {bone.name: bone.matrix_local.copy() for bone in rig.data.bones}
    inverse = {name: matrix.inverted() for name, matrix in rests.items()}
    source_names = {name for a, b, _ in helpers.values() for name in (a, b)}
    motion = BakedMotion()
    channels = {}
    for name in helpers:
        pose = rig.pose.bones[name]
        pose.rotation_mode = "QUATERNION"
        channels[name] = pose.path_from_id("location"), pose.path_from_id("rotation_quaternion")
    model.hide_viewport = True
    for frame in range(scene.frame_start, scene.frame_end + 2):
        scene.frame_set(frame)
        deform = {name: dual_quaternion(rig.pose.bones[name].matrix @ inverse[name]) for name in source_names}
        for name, (a, b, t) in helpers.items():
            joint = inverse[name] @ blend_joints(deform[a], deform[b], t) @ rests[name]
            location, rotation = channels[name]
            motion.record(location, frame, joint.translation)
            motion.record(rotation, frame, joint.to_quaternion())
    model.hide_viewport = False

    data = rig.animation_data
    bag = action_ensure_channelbag_for_slot(data.action, data.action_slot)
    linear = bpy.types.Keyframe.bl_rna.properties["interpolation"].enum_items["LINEAR"].value
    for (path, axis), values in motion.tracks.items():
        curve = bag.fcurves.new(data_path=path, index=axis)
        keys = curve.keyframe_points
        keys.add(len(values) // 2)
        keys.foreach_set("co", values)
        keys.foreach_set("interpolation", [linear] * len(keys))
        curve.update()


def reduce_textures(model):
    textures = {node.image for material in model.data.materials for node in material.node_tree.nodes
                if node.type == "TEX_IMAGE" and node.image}
    for image in textures:
        factor = 2048 / max(image.size)
        if factor < 1:
            image.scale(*(round(n * factor) for n in image.size))
            image.pack()


def export_game(output):
    scene = bpy.context.scene
    group = next(group for group in scene.collection.children if group.name.startswith("12"))
    rig = next(obj for obj in group.objects if obj.type == "ARMATURE")
    model = next(obj for obj in group.objects if obj.type == "MESH")
    finish_gloria_skin(model)
    reduce_mesh(model)
    model.data.validate(clean_customdata=False)
    finish_skin_normals(model.data)
    points = np.arange(0, len(model.data.vertices), 3)
    reference = capture_poses(scene, model, points)
    helpers = game_weights(model)
    model.modifiers.remove(model.modifiers[-1])
    bake_helpers(scene, model, rig, helpers)
    measured = capture_poses(scene, model, points)
    deviations = np.stack([np.linalg.norm(measured[frame] - pose, axis=1) for frame, pose in reference.items()])
    print(f"Volume joints: {len(helpers)}; pose error p99={np.quantile(deviations,.99)*1000:.2f} mm, max={deviations.max()*1000:.2f} mm", flush=True)
    if np.quantile(deviations, .99) > .003 or deviations.max() > .018:
        frames, points_at = np.unravel_index(np.argpartition(deviations.ravel(), -8)[-8:], deviations.shape)
        for frame, local in zip(frames, points_at):
            vertex = model.data.vertices[int(points[local])]
            print(VALIDATION_FRAMES[frame], tuple(vertex.co), float(deviations[frame, local]),
                  [(model.vertex_groups[item.group].name, item.weight) for item in vertex.groups], flush=True)
        raise RuntimeError("Godot skinning deviates from the Blender dance")
    reduce_textures(model)
    scene.frame_set(1)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in (rig, model):
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=str(output), export_format="GLB", use_selection=True,
        export_animations=True, export_animation_mode="ACTIVE_ACTIONS",
        export_nla_strips_merged_animation_name="StageDance", export_frame_range=False,
        export_anim_slide_to_zero=True,
    )
    blend_skin_glb(output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    export_game(parser.parse_args(sys.argv[sys.argv.index("--") + 1:]).output)
