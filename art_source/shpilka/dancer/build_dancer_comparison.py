"""Build the two alternate stage dancers from the supplied meshes."""

import argparse
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bind_fbx_dance import limb
from choreography import Pose, smooth
from export_gloria_game import VOLUME_GROUP, bake_helpers, game_weights, reduce_textures
from rebind_gloria import add_weight_group, coordinates
from retarget_unity_dance import BakedMotion, fit_stage_floor, rotated_bone


SPINE = ("pelvis", "spine01", "spine02", "spine03", "neck02", "head")
LIMBS = (("upperarm01", "lowerarm01", "wrist"), ("upperleg01", "lowerleg01", "foot"))
DONORS = {
    "Nora": {
        "scale": 1.69,
        "origin": (0, 0, -.017),
        "torso": ((0,.475,-.016), (0,.538,-.013), (0,.642,-.023), (0,.753,-.022),
                  (0,.810,-.012), (-.003,.861,.001)),
        "L": (((.121,.773,-.019), (.259,.764,-.027), (.390,.754,-.019), (.463,.746,-.010)),
              ((.068,.474,-.012), (.127,.269,-.022), (.192,.068,-.061), (.219,.025,.022))),
        "R": (((-.121,.773,-.019), (-.259,.764,-.027), (-.390,.754,-.019), (-.463,.746,-.010)),
              ((-.068,.474,-.012), (-.127,.269,-.022), (-.192,.068,-.061), (-.219,.025,.022))),
        "collar": (0,.827,-.014),
    },
    "Samantha": {
        "scale": 1.01,
        "origin": (.027, 0, -.314),
        "torso": ((.018,.205,-.330), (.026,.292,-.365), (.024,.435,-.365), (.031,.585,-.337),
                  (.044,.697,-.295), (.058,.799,-.246)),
        "L": (((.156,.672,-.339), (.228,.363,-.419), (.365,.076,-.426), (.420,.038,-.452)),
              ((.134,.223,-.302), (.315,.410,-.105), (.103,.109,.239), (.064,.041,.469))),
        "R": (((-.103,.680,-.349), (-.161,.381,-.329), (-.335,.081,-.406), (-.424,.032,-.434)),
              ((-.083,.224,-.327), (-.254,.431,-.128), (-.071,.102,.167), (.023,.041,.368))),
        "collar": (.053,.738,-.284),
    },
}


def point(value, profile):
    x, z, depth = Vector(value) - Vector(profile["origin"])
    return Vector((x, -depth, z)) * profile["scale"]


def pick(objects, active):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = active


def cut_mesh(model, height, keep_top):
    geometry = bmesh.new()
    geometry.from_mesh(model.data)
    for v in geometry.verts:
        v.co.z -= height(v.co.x, v.co.y)
    bmesh.ops.bisect_plane(geometry, geom=[*geometry.verts, *geometry.edges, *geometry.faces],
                         plane_co=(0, 0, 0), plane_no=(0, 0, 1), dist=.00002,
                         clear_inner=keep_top, clear_outer=not keep_top)
    for v in geometry.verts:
        v.co.z += height(v.co.x, v.co.y)
    geometry.normal_update()
    geometry.to_mesh(model.data)
    geometry.free()
    model.data.validate(clean_customdata=False)
    model.data.update()


def simplify(model, target):
    n = len(model.data.polygons)
    if n <= target:
        return
    pick([model], model)
    modifier = model.modifiers.new("Game mesh", "DECIMATE")
    modifier.ratio = target / n
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    model.data.validate(clean_customdata=False)


def trimmed_head(path, collection):
    with bpy.data.libraries.load(str(path)) as (source, imported):
        imported.objects = [name for name in source.objects if name == "Gloria.001"]
    head, = imported.objects
    collection.objects.link(head)
    head.matrix_world = Matrix.Identity(4)
    low = min(v.co.z for v in head.data.vertices)
    high = max(v.co.z for v in head.data.vertices)
    head.data.transform(Matrix.Scale(1.68 / (high - low), 4) @ Matrix.Translation(Vector((0, 0, -low))))
    # Keep the low tips of Gloria's hair behind the narrower neck opening.
    cut_mesh(head, lambda x, y: 1.372 - .119 * smooth((y - .044) / .062), keep_top=True)
    simplify(head, 41_000)
    head.name = "Gloria head template"
    reduce_textures(head)
    return head


def import_body(path, profile, collection):
    pick([], None)
    bpy.ops.import_scene.gltf(filepath=str(path), merge_vertices=True)
    selected = list(bpy.context.selected_objects)
    body = next(obj for obj in selected if obj.type == "MESH")
    transformation = body.matrix_world.copy()
    body.parent = None
    body.matrix_world = Matrix.Identity(4)
    origin = Vector(profile["origin"])
    origin = Vector((origin.x, -origin.z, origin.y))
    body.data.transform(Matrix.Scale(profile["scale"], 4) @ Matrix.Translation(-origin) @ transformation)
    for obj in selected:
        if obj != body:
            bpy.data.objects.remove(obj, do_unlink=True)
    for owner in list(body.users_collection):
        owner.objects.unlink(body)
    collection.objects.link(body)
    collar = point(profile["collar"], profile)
    shoulder = .11 if path.stem == "Samantha" else .04
    cut_mesh(body, lambda x, y: collar.z + .007 - shoulder * smooth((y - collar.y - .039) / .058),
             keep_top=False)
    simplify(body, 72_000)
    if path.stem == "Samantha":
        pick([body], body)
        modifier = body.modifiers.new("Smooth low-poly body", "SUBSURF")
        modifier.levels = 1
        bpy.ops.object.modifier_apply(modifier=modifier.name)
    body.name = path.stem + " body"
    reduce_textures(body)
    return body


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
    collar = point(profile["collar"], profile)
    torso[-1] = collar + Vector((-.003, -.012, .094))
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


def separate_foot_weights(position, edges, bones, weights, profile):
    raw_depth = profile["origin"][2] - position[:, 1] / profile["scale"]
    raw_height = position[:, 2] / profile["scale"]
    distal = (raw_depth > .025) & (raw_height < .245)
    # Follow the separate surfaces of the crossed feet through the UV splits.
    _, points, lookup = np.unique(np.rint(position * 100_000).astype(np.int32), axis=0,
                                  return_index=True, return_inverse=True)
    a, b = lookup[edges[distal[edges].all(axis=1)]].T
    labels = np.arange(len(points))
    while True:
        left, right = labels[a], labels[b]
        pending = left != right
        if not pending.any():
            break
        np.minimum.at(labels, np.maximum(left[pending], right[pending]), np.minimum(left[pending], right[pending]))
        while not np.array_equal(labels, labels[labels]):
            labels = labels[labels]
    size = np.bincount(labels)
    center = np.bincount(labels, position[points, 0]) / np.maximum(size, 1)
    group = labels[lookup]
    valid = distal & (size[group] > 28)
    depth = np.clip((raw_depth - .025) / .070, 0, 1)
    amount = depth * depth * (3 - 2 * depth)
    for side, opposite in (("L", "R"), ("R", "L")):
        select = valid & ((center[group] > 0) == (side == "L"))
        for i, bone in enumerate(bones):
            if bone.name.endswith("." + opposite) or "." not in bone.name:
                weights[select, i] *= 1 - amount[select]


def bind_seated_body(body, rig, profile):
    position = coordinates(body.data.vertices)
    bones = list(rig.data.bones)
    limits = {"pelvis": .126, "spine01": .116, "spine02": .112, "spine03": .108,
              "neck02": .061, "head": .047, "upperarm01": .041, "lowerarm01": .035,
              "wrist": .040, "upperleg01": .084, "lowerleg01": .052, "foot": .039}
    distances = []
    for bone in bones:
        root = np.array(bone.head_local)
        axis = np.array(bone.tail_local) - root
        relative = position - root
        along = np.clip(relative @ axis / (axis @ axis), 0, 1)
        distance = np.linalg.norm(relative - along[:, None] * axis, axis=1)
        kind, _, side = bone.name.partition(".")
        score = distance - limits[kind] * .53
        if side:
            lateral = position[:, 0] * (1 if side == "L" else -1)
            # The two crossed feet overlap horizontally in the reference;
            # judge those by depth and reach rather than by their x sign.
            score += np.maximum(-lateral - .028, 0) * (position[:, 1] > -.50)
        distances.append(score)
    distances = np.stack(distances, axis=1)
    weights = np.exp(-(distances - distances.min(axis=1, keepdims=True)) / .016)
    weights /= weights.sum(axis=1, keepdims=True)

    # Relax the weights along the actual mesh surface. The two legs and arms
    # can be close in space without their opposing surfaces being connected.
    edge = np.empty(len(body.data.edges) * 2, dtype=np.int32)
    body.data.edges.foreach_get("vertices", edge)
    edges = edge.reshape(-1, 2)
    a, b = edges.T
    n = len(position)
    edge_strength = 1 / np.maximum(.003, np.linalg.norm(position[a] - position[b], axis=1))
    degree = (np.bincount(a, edge_strength, minlength=n) + np.bincount(b, edge_strength, minlength=n))
    degree = np.maximum(1e-8, degree)
    anchors = weights.copy()
    for _ in range(12):
        neighbors = np.stack([
            np.bincount(a, values[b] * edge_strength, minlength=n)
            + np.bincount(b, values[a] * edge_strength, minlength=n)
            for values in weights.T
        ], axis=1) / degree[:, None]
        weights = .38 * anchors + .62 * neighbors
    separate_foot_weights(position, edges, bones, weights, profile)
    weakest = np.argpartition(weights, -4, axis=1)[:, :-4]
    np.put_along_axis(weights, weakest, 0, axis=1)
    weights /= np.maximum(weights.sum(axis=1, keepdims=True), 1e-8)
    body.vertex_groups.clear()
    for bone, values in zip(bones, weights.T):
        add_weight_group(body, bone.name, values)
        if body.vertex_groups.get(bone.name) is None:
            body.vertex_groups.new(name=bone.name)
    body.parent = rig
    modifier = body.modifiers.new("Seated pose deformation", "ARMATURE")
    modifier.object = rig
    print(f"{body.name}: fitted seated weights for {len(position)} vertices", flush=True)


def bind_body(body, rig, name, profile):
    if name == "Samantha":
        bind_seated_body(body, rig, profile)
        volume = body.vertex_groups.new(name=VOLUME_GROUP)
        volume.add(list(range(len(body.data.vertices))), 1, "REPLACE")
        return
    pick([body, rig], rig)
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    groups = {bone.name: body.vertex_groups.get(bone.name) or body.vertex_groups.new(name=bone.name)
              for bone in rig.data.bones}
    unbound = [vertex for vertex in body.data.vertices if sum(group.weight for group in vertex.groups) < 1e-5]
    if len(unbound) > len(body.data.vertices) / 10:
        raise RuntimeError(f"Automatic weights failed for {body.name}: {len(unbound)} unbound vertices")
    for vertex in unbound:
        target = min(rig.data.bones, key=lambda bone: (vertex.co - bone.head_local).length_squared)
        groups[target.name].add([vertex.index], 1, "REPLACE")
    volume = body.vertex_groups.new(name=VOLUME_GROUP)
    volume.add(list(range(len(body.data.vertices))), 1, "REPLACE")
    print(f"{body.name}: {len(body.data.vertices)} vertices, {len(unbound)} filled weight gaps", flush=True)


def attach_head(template, rig, collection, profile):
    model = template.copy()
    model.data = template.data.copy()
    model.name = collection.name + " · Gloria head"
    model.hide_viewport = False
    collection.objects.link(model)
    collar = point(profile["collar"], profile)
    offset = collar - Vector((-.013, .007, 1.372))
    model.data.transform(Matrix.Translation(offset))
    model.parent = rig
    neck = model.vertex_groups.new(name="neck02")
    head = model.vertex_groups.new(name="head")
    for vertex in model.data.vertices:
        height = vertex.co.z - collar.z
        # Hair moves with the head, while the seam at the neck follows the body.
        amount = max(smooth((height - .004) / .087), smooth((vertex.co.y - collar.y - .031) / .045))
        if amount > 0:
            head.add([vertex.index], amount, "REPLACE")
        if amount < 1:
            neck.add([vertex.index], 1 - amount, "REPLACE")
    modifier = model.modifiers.new("Neck and head", "ARMATURE")
    modifier.object = rig
    return model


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


def export_variant(scene, source, template, original, samples, folder):
    name = source.stem
    profile = DONORS[name]
    collection = bpy.data.collections.new(name + " comparison")
    scene.collection.children.link(collection)
    body = import_body(source, profile, collection)
    rig = build_rig(collection, name, profile)
    bind_body(body, rig, name, profile)
    head = attach_head(template, rig, collection, profile)
    retarget(rig, original, samples)
    helpers = game_weights(body)
    head.hide_viewport = True
    bake_helpers(scene, body, rig, helpers)
    head.hide_viewport = False
    fit_stage_floor(rig, body)
    pick([body, head, rig], rig)
    path = folder / ("shpilka_dancer_" + name.lower() + ".glb")
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True,
                             export_animations=True, export_animation_mode="ACTIVE_ACTIONS",
                             export_nla_strips_merged_animation_name="StageDance", export_frame_range=False,
                             export_anim_slide_to_zero=True)
    print(f"Saved {path.name}", flush=True)
    for obj in (body, head, rig):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(collection)


def main(gloria, folder, requested):
    scene = bpy.context.scene
    root = next(c for c in scene.collection.children if c.name.startswith("12"))
    reference = next(obj for obj in root.objects if obj.type == "ARMATURE")
    original, samples = sample_dance(scene, reference)
    # Keep the club and reference model out of the donor skinning evaluations.
    for child in list(scene.collection.children):
        scene.collection.children.unlink(child)
    shared = bpy.data.collections.new("Shared Gloria head")
    scene.collection.children.link(shared)
    template = trimmed_head(gloria, shared)
    template.hide_viewport = True
    for name in requested:
        export_variant(scene, folder / (name + ".glb"), template, original, samples, folder)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("gloria", type=Path)
    parser.add_argument("folder", type=Path)
    parser.add_argument("names", nargs="*", choices=tuple(DONORS))
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    main(args.gloria, args.folder, args.names or list(DONORS))
