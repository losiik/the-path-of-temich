"""Fit the original Nora scan to the Shpilka stage dance."""

import argparse
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bind_fbx_dance import limb
from choreography import Pose, smooth
from export_gloria_game import BEND_CHAINS, VOLUME_GROUP, bake_helpers, game_weights, reduce_textures
from rebind_gloria import add_weight_group, coordinates
from retarget_unity_dance import BakedMotion, fit_stage_floor, rotated_bone


SPINE = ("pelvis", "spine01", "spine02", "spine03", "neck02", "head")
LIMBS = (("upperarm01", "lowerarm01", "wrist"), ("upperleg01", "lowerleg01", "foot"))
PROFILE = {
    "scale": 1.69,
    "origin": (0, 0, -.017),
    "torso": ((0, .475, -.016), (0, .538, -.013), (0, .642, -.023),
              (0, .753, -.022), (0, .810, -.012), (-.003, .863, .001)),
    "L": (((.121, .773, -.019), (.259, .764, -.027), (.390, .754, -.019), (.463, .746, -.010)),
          ((.068, .474, -.012), (.127, .269, -.022), (.192, .068, -.061), (.219, .025, .022))),
    "R": (((-.121, .773, -.019), (-.259, .764, -.027), (-.390, .754, -.019), (-.463, .746, -.010)),
          ((-.068, .474, -.012), (-.127, .269, -.022), (-.192, .068, -.061), (-.219, .025, .022))),
}


def point(value, profile):
    x, z, depth = Vector(value) - Vector(profile["origin"])
    return Vector((x, -depth, z)) * profile["scale"]


def pick(objects, active):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = active


def load_nora(path, collection):
    pick([], None)
    bpy.ops.import_scene.gltf(filepath=str(path), merge_vertices=True)
    selected = list(bpy.context.selected_objects)
    model = next(obj for obj in selected if obj.type == "MESH")
    world = model.matrix_world.copy()
    model.parent = None
    model.matrix_world = Matrix.Identity(4)
    origin = Vector(PROFILE["origin"])
    origin = Vector((origin.x, -origin.z, origin.y))
    model.data.transform(Matrix.Scale(PROFILE["scale"], 4) @ Matrix.Translation(-origin) @ world)
    for obj in selected:
        if obj != model:
            bpy.data.objects.remove(obj, do_unlink=True)
    for owner in list(model.users_collection):
        owner.objects.unlink(model)
    collection.objects.link(model)
    model.name = "Nora"

    pick([model], model)
    mesh = model.data
    source_count = len(mesh.polygons)
    positions = coordinates(mesh.vertices)
    face = positions[positions[:, 2] > 1.40][::103]
    body = positions[::193]
    optimize = model.modifiers.new("Game mesh", "DECIMATE")
    optimize.ratio = min(1., 112_000 / source_count)
    bpy.context.view_layer.update()
    reduced = BVHTree.FromObject(model, bpy.context.evaluated_depsgraph_get())
    deviations = np.array([reduced.find_nearest(position)[3] for position in np.vstack((face, body))])
    face_error = deviations[:len(face)].max()
    if face_error > .0015 or np.quantile(deviations, .99) > .001:
        raise RuntimeError("The reduced Nora mesh changed the original surface")
    bpy.ops.object.modifier_apply(modifier=optimize.name)
    model.data.validate(clean_customdata=False)
    print(f"Nora mesh: {source_count} → {len(model.data.polygons)} faces; head deviation {face_error * 1000:.2f} mm", flush=True)
    return model


def build_rig(collection, name, profile):
    data = bpy.data.armatures.new(name + " rig")
    rig = bpy.data.objects.new(name + " rig", data)
    collection.objects.link(rig)
    pick([rig], rig)
    bpy.ops.object.mode_set(mode="EDIT")
    bones = data.edit_bones

    def bone(name, start, end, parent):
        joint = bones.new(name)
        joint.head, joint.tail = start, end
        joint.align_roll(Vector((0, -1, 0)))
        if parent:
            joint.parent = bones[parent]

    torso = [point(value, profile) for value in profile["torso"]]
    for i, name in enumerate(SPINE):
        tail = torso[i + 1] if i + 1 < len(torso) else torso[i] + Vector((0, 0, .13))
        bone(name, torso[i], tail, SPINE[i - 1] if i else None)
    for side in "LR":
        for chain, points, root in zip(LIMBS, profile[side], ("spine03", "pelvis")):
            parent = root
            coords = [point(p, profile) for p in points]
            for name, a, b in zip(chain, coords, coords[1:]):
                full = name + "." + side
                bone(full, a, b, parent)
                parent = full
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def bind_nora(model, rig):
    pick([model, rig], rig)
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    groups = [model.vertex_groups.get(bone.name) or model.vertex_groups.new(name=bone.name)
              for bone in rig.data.bones]
    names = {group.name: group.index for group in groups}
    weights = np.zeros((len(model.data.vertices), len(groups)), dtype=np.float32)
    for vertex in model.data.vertices:
        for item in vertex.groups:
            weights[vertex.index, item.group] = item.weight
    position = coordinates(model.data.vertices)
    bound = weights.sum(axis=1) > 1e-5
    if not bound.any():
        raise RuntimeError("The Nora mesh could not be bound to the rig")
    if not bound.all():
        anchors = np.flatnonzero(bound)
        neighbor = KDTree(len(anchors))
        for index in anchors:
            neighbor.insert(Vector(position[index]), int(index))
        neighbor.balance()
        for index in np.flatnonzero(~bound):
            nearby = [item[1] for item in neighbor.find_n(Vector(position[index]), 4)]
            weights[index] = weights[nearby].mean(axis=0)
        print(f"Filled {int((~bound).sum())} isolated skin-weight gaps", flush=True)
    weights /= weights.sum(axis=1, keepdims=True)
    height = position[:, 2] / PROFILE["scale"]
    face = np.clip((height - .819) / .033, 0, 1)
    face = face * face * (3 - 2 * face)
    weights *= (1 - face)[:, None]
    weights[:, names["head"]] += face
    model.vertex_groups.clear()
    for group_name, index in names.items():
        add_weight_group(model, group_name, weights[:, index])
        if model.vertex_groups.get(group_name) is None:
            model.vertex_groups.new(name=group_name)

    volume = np.zeros(len(weights), dtype=bool)
    for side in "LR":
        for chain in BEND_CHAINS:
            for a, b in zip(chain, chain[1:]):
                first = weights[:, names[a + "." + side]]
                second = weights[:, names[b + "." + side]]
                volume |= (first + second >= .96) & (first > .001) & (second > .001)
    add_weight_group(model, VOLUME_GROUP, volume)
    modifier = model.modifiers.new("Preserve limb volume", "ARMATURE")
    modifier.object = rig
    modifier.vertex_group = VOLUME_GROUP
    modifier.use_multi_modifier = True
    modifier.use_deform_preserve_volume = True


def sample_dance(scene, reference):
    names = list(SPINE) + [f"{name}.{side}" for side in "LR" for chain in LIMBS for name in chain]
    original = {name: reference.data.bones[name].matrix_local.copy() for name in names}
    samples = []
    for frame in range(scene.frame_start, scene.frame_end + 2, 2):
        scene.frame_set(frame)
        samples.append((frame, reference.location.copy(), {name: reference.pose.bones[name].matrix.copy() for name in names}))
    return original, samples


def retarget(rig, original, samples):
    pose = Pose(rig)
    motion = BakedMotion()
    paths = {name: bone.path_from_id("rotation_quaternion") for name, bone in pose.bones.items()}
    for bone in pose.bones.values():
        bone.rotation_mode = "QUATERNION"
    anchor = original["pelvis"].translation - pose.rest["pelvis"].translation
    inverse = {name: matrix.to_quaternion().inverted() for name, matrix in original.items()}
    for frame, location, matrices in samples:
        pose.new_frame()
        motion.record("location", frame, location + anchor)

        def rotation(name):
            delta = matrices[name].to_quaternion() @ inverse[name]
            return delta.to_matrix() @ pose.rest[name].to_3x3()

        for name in SPINE:
            rotated_bone(pose, name, rotation(name))
        for side in "LR":
            for chain in LIMBS:
                names = [name + "." + side for name in chain]
                targets = [matrices[name].translation - anchor for name in names[1:]]
                limb(pose, names, targets, [rotation(name) for name in names])
        for name, matrix in pose.overrides.items():
            motion.record(paths[name], frame, matrix.to_quaternion())
    motion.bind(rig)
    rig.animation_data.action.name = "StageDance"


def retire_dancer(collection):
    meshes = [obj.data for obj in collection.objects if obj.type == "MESH"]
    rigs = [obj.data for obj in collection.objects if obj.type == "ARMATURE"]
    materials = {mat for mesh in meshes for mat in mesh.materials if mat is not None}
    actions = {obj.animation_data.action for obj in collection.objects
               if obj.animation_data and obj.animation_data.action}
    images = {node.image for mat in materials if mat.node_tree for node in mat.node_tree.nodes
              if node.type == "TEX_IMAGE" and node.image}
    for obj in list(collection.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(collection)
    for blocks, library in ((meshes, bpy.data.meshes), (rigs, bpy.data.armatures),
                             (actions, bpy.data.actions), (materials, bpy.data.materials),
                             (images, bpy.data.images)):
        for block in blocks:
            if block.users == int(block.use_fake_user):
                library.remove(block)


def build_nora(source, blend, game):
    scene = bpy.context.scene
    previous = next(group for group in scene.collection.children if group.name.startswith("12"))
    reference = next(obj for obj in previous.objects if obj.type == "ARMATURE")
    for obj in previous.objects:
        if obj.type == "MESH":
            obj.hide_viewport = True
    original, samples = sample_dance(scene, reference)
    retire_dancer(previous)
    collection = bpy.data.collections.new("12 · Нора у шеста")
    scene.collection.children.link(collection)
    model = load_nora(source, collection)
    rig = build_rig(collection, "Nora", PROFILE)
    bind_nora(model, rig)
    retarget(rig, original, samples)
    fit_stage_floor(rig, model)
    scene.frame_set(39)
    pick([model], model)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(blend), compress=True)

    helpers = game_weights(model)
    model.modifiers.remove(model.modifiers[-1])
    bake_helpers(scene, model, rig, helpers)
    reduce_textures(model)
    scene.frame_set(1)
    pick([model, rig], rig)
    bpy.ops.export_scene.gltf(filepath=str(game), export_format="GLB", use_selection=True,
                             export_animations=True, export_animation_mode="ACTIVE_ACTIONS",
                             export_nla_strips_merged_animation_name="StageDance",
                             export_frame_range=False, export_anim_slide_to_zero=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("blend", type=Path)
    parser.add_argument("game", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    build_nora(args.source, args.blend, args.game)
