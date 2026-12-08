"""Fit the authored pole choreography to Gloria's original mesh."""

import argparse
from math import radians
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from choreography import Pose, STAGE, bend_joint, smooth
from replace_dancer import make_rig, separate_touching_limbs, skin
from retarget_unity_dance import BakedMotion, fit_stage_floor, rotated_bone
from seal_gloria import seal_contact_mesh


FPS = 30
FIRST = 1450
LAST = 2098
TRANSITION = 24
MOTION_SCALE = .074
GAME_TRIANGLE_RATIO = .12
STAGE_TURN = Matrix.Rotation(radians(-68), 3, "Z")
CORE = {
    "pelvis": "LowerBody",
    "spine01": "UpperBody",
    "spine02": "UpperBody2",
    "spine03": "UpperBody2",
    "neck02": "Neck",
    "head": "Head",
}
FINGERS = ("Thumb", "IndexFinger", "MiddleFinger", "RingFinger", "LittleFinger")


def source_bones(side):
    return (f"Arm_{side}", f"Elbow_{side}", f"Wrist_{side}",
            f"LegD_{side}", f"KneeD_{side}", f"AnkleD_{side}",
            f"MiddleFinger1_{side}", f"ToeTip_{side}")


def load_motion(path):
    window = bpy.context.window
    original_scene = window.scene
    source = bpy.data.scenes.new("FBX motion source")
    window.scene = source
    bpy.ops.import_scene.fbx(filepath=str(path), use_anim=True)
    rig = next(obj for obj in source.objects if obj.type == "ARMATURE")
    for obj in list(source.objects):
        if obj.type == "MESH":
            bpy.data.objects.remove(obj, do_unlink=True)

    required = set(CORE.values())
    for side in "LR":
        required.update(source_bones(side))
        required.update(f"{finger}{i}_{side}" for finger in FINGERS for i in range(1,4)
                        if f"{finger}{i}_{side}" in rig.data.bones)
    rest = {name: rig.matrix_world @ rig.data.bones[name].matrix_local for name in required}
    curves = []
    for frame in range(FIRST,LAST+1,2):
        source.frame_set(frame)
        curves.append({name: rig.matrix_world @ rig.pose.bones[name].matrix for name in required})
    for offset in range(2,TRANSITION+1,2):
        alpha = smooth(offset/TRANSITION)
        curves.append({name: curves[(LAST-FIRST)//2][name].lerp(curves[0][name], alpha) for name in required})
    window.scene = original_scene
    for obj in list(source.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.scenes.remove(source)
    print(f"Read {len(curves)} poses from the FBX",flush=True)
    return rest, curves


def mesh_for_binding(model):
    # Apply a single uniform size change before any measurements or weighting.
    model.matrix_world = Matrix.Identity(4)
    bottom = min(vertex.co.z for vertex in model.data.vertices)
    top = max(vertex.co.z for vertex in model.data.vertices)
    model.data.transform(Matrix.Scale(1.68/(top-bottom),4) @ Matrix.Translation(Vector((0,0,-bottom))))
    bpy.context.view_layer.objects.active = model
    model.select_set(True)
    probes = [model.data.vertices[index].co.copy() for index in range(0,len(model.data.vertices),53)]
    reduce = model.modifiers.new("Оптимизация сетки для анимации", "DECIMATE")
    reduce.ratio = GAME_TRIANGLE_RATIO
    bpy.context.view_layer.update()
    bvh = BVHTree.FromObject(model,bpy.context.evaluated_depsgraph_get())
    deviation = max(bvh.find_nearest(point)[3] for point in probes)
    if deviation > .0008:
        raise RuntimeError(f"Simplification changed Gloria by {deviation*1000:.2f} mm")
    del bvh
    bpy.ops.object.modifier_apply(modifier=reduce.name)
    print(f"Mesh reduction checked: maximum sampled deviation {deviation*1000:.3f} mm",flush=True)
    separate_touching_limbs(model.data)
    print(f"Prepared {len(model.data.polygons)} faces for binding",flush=True)


def steer_bone(pose, name, following, target, rotation):
    direct = pose.rest[following].translation-pose.rest[name].translation
    relative = pose.rest[name].to_3x3().inverted() @ direct
    corrected = (rotation @ relative).rotation_difference(target-pose.matrix(name).translation)
    rotated_bone(pose,name,corrected.to_matrix() @ rotation)


def limb(pose, names, targets, rotations, torso=(), previous=0):
    upper, lower, end = names
    shoulder = pose.matrix(upper).translation
    elbow, terminal = targets
    first = (pose.rest[lower].translation-pose.rest[upper].translation).length
    second = (pose.rest[end].translation-pose.rest[lower].translation).length
    for inverse, center, radii in torso:
        relative = inverse @ terminal-center
        distance = Vector(tuple(v/r for v,r in zip(relative,radii))).length
        if .0001 < distance < 1:
            terminal = inverse.inverted() @ (center+relative/distance)
    hinge, reached = bend_joint(shoulder, terminal, first, second, elbow-shoulder)
    if torso:
        axis = (reached-shoulder).normalized()

        def candidate(angle):
            return shoulder + Matrix.Rotation(angle,3,axis) @ (hinge-shoulder)

        def score(angle):
            point = candidate(angle)
            samples = [shoulder.lerp(point,t) for t in (.44,.72,1.)]
            samples.extend(point.lerp(reached,t) for t in (.22,.44,.67,.85))
            clearance = .006*angle*angle+.009*(angle-previous)**2
            for inverse,center,radii in torso:
                for sample in samples:
                    relative = inverse @ sample-center
                    distance = sum((v/r)**2 for v,r in zip(relative,radii))
                    clearance += max(0,1-distance)**2
            return clearance

        turn = min((previous,0.,*(radians(angle) for angle in range(-120,121,15))),key=score)
        previous += max(-.28,min(.28,turn-previous))
        hinge = candidate(previous)
    steer_bone(pose,upper,lower,hinge,rotations[0])
    steer_bone(pose,lower,end,reached,rotations[1])
    rotated_bone(pose,end,rotations[2])
    return previous


def torso_regions(pose):
    return tuple(
        (pose.rest[bone] @ pose.matrix(bone).inverted(), Vector(center), radii)
        for bone,center,radii in (
            ("spine03",(0,-.038,1.228),(.191,.183,.154)),
            ("spine02",(0,-.022,1.047),(.173,.157,.177)),
            ("pelvis",(0,-.024,.874),(.184,.158,.138)),
        )
    )


def fit_pole_contact(wrist, elbow, location):
    radial = wrist+location-STAGE
    radial.z = 0
    reach = radial.length
    if reach >= .078:
        return wrist
    toward_elbow = elbow-wrist
    toward_elbow.z = 0
    outward = (radial+toward_elbow.normalized()*.018).normalized()
    contact = 1-smooth((reach-.035)/.043)
    return wrist+(outward*.045-radial)*contact


def animate_fit(rig, source_rest, samples):
    pose = Pose(rig)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 1
    scene.frame_end = (len(samples)-1)*2
    rig.rotation_mode = "QUATERNION"
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
    paths = {name: bone.path_from_id("rotation_quaternion") for name,bone in pose.bones.items()}
    rest_inverse = {name: value.to_quaternion().inverted() for name,value in source_rest.items()}
    motion = BakedMotion()
    pelvis_anchor = pose.rest["pelvis"].translation
    hip_rest = (source_rest["LegD_L"].translation+source_rest["LegD_R"].translation)*.5
    elbow_angles = {"L":0.,"R":0.}

    for index, sample in enumerate(samples):
        frame = index*2+1
        if index == len(samples)-1:
            elbow_angles = {"L":0.,"R":0.}
        hips = (sample["LegD_L"].translation+sample["LegD_R"].translation)*.5
        location = STAGE + STAGE_TURN @ hips*MOTION_SCALE - pelvis_anchor
        location.z += pelvis_anchor.z-hip_rest.z*MOTION_SCALE
        motion.record("location",frame,location)

        def world_target(name):
            return STAGE + STAGE_TURN @ sample[name].translation*MOTION_SCALE - location

        def rotation(name,target):
            delta = sample[name].to_quaternion() @ rest_inverse[name]
            return STAGE_TURN @ delta.to_matrix() @ pose.rest[target].to_3x3()

        pose.new_frame()
        for target, name in CORE.items():
            rotated_bone(pose,target,rotation(name,target))

        torso = torso_regions(pose)
        for side in "LR":
            arm, elbow, hand, leg, knee, ankle, knuckle, toe = source_bones(side)
            arm_names = [name+"."+side for name in ("upperarm01","lowerarm01","wrist")]
            lower_names = [name+"."+side for name in ("upperleg01","lowerleg01","foot")]
            wrist = arm_names[-1]
            wrist_rotation = rotation(hand,wrist)
            palm = pose.rest["finger3-1."+side].translation-pose.rest[wrist].translation
            palm_local = pose.rest[wrist].to_3x3().inverted() @ palm
            reach = STAGE_TURN @ (sample[knuckle].translation-sample[hand].translation)
            align = (wrist_rotation @ palm_local).rotation_difference(reach)
            wrist_rotation = align.to_matrix() @ wrist_rotation
            elbow_target = world_target(elbow)
            hand_target = fit_pole_contact(world_target(hand),elbow_target,location)
            elbow_angles[side] = limb(
                pose,arm_names,(elbow_target,hand_target),
                (rotation(arm,arm_names[0]),rotation(elbow,arm_names[1]),wrist_rotation),
                torso,elbow_angles[side],
            )

            foot = lower_names[-1]
            foot_rotation = rotation(ankle,foot)
            ankle_target = world_target(ankle)
            ankle_target.z += .035
            limb(pose,lower_names,(world_target(knee),ankle_target),
                 (rotation(leg,lower_names[0]),rotation(knee,lower_names[1]),foot_rotation))

            for finger,name in enumerate(FINGERS,1):
                for joint in range(1,4):
                    source_name = f"{name}{joint}_{side}"
                    fitted = f"finger{finger}-{joint}.{side}"
                    if source_name in sample:
                        rotated_bone(pose,fitted,rotation(source_name,fitted))
        for name,value in pose.overrides.items():
            motion.record(paths[name],frame,value.to_quaternion())

    motion.bind(rig)
    rig.animation_data.action.name = "Express Pole Dance · FBX"
    rig["Исходный скелет"] = "pole dance animation.fbx"
    rig["Кадры исходного клипа"] = f"{FIRST}–{LAST} @ {FPS} fps"
    scene.frame_set(1)


def build(source, blend_output, game_output):
    scene = bpy.context.scene
    collection = next(child for child in scene.collection.children if child.name.startswith("12"))
    model = next(obj for obj in collection.objects if obj.type == "MESH")
    model.name = "Gloria"
    original, samples = load_motion(source)
    mesh_for_binding(model)
    seal_contact_mesh(model.data)
    rig = make_rig(collection)
    rig.name = "Gloria · Express Pole Rig"
    skin(model,rig)
    # Match the linear skinning used by the game renderer.
    model.modifiers[-1].use_deform_preserve_volume = False
    finish(rig,model,original,samples,blend_output,game_output)


def finish(rig, model, original, samples, blend_output, game_output):
    animate_fit(rig,original,samples)
    fit_stage_floor(rig,model)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in (rig,model):
        obj.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=str(game_output), export_format="GLB", use_selection=True,
        export_animations=True, export_animation_mode="ACTIVE_ACTIONS",
        export_nla_strips_merged_animation_name="StageDance",
        export_frame_range=False, export_anim_slide_to_zero=True,
    )
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_output), compress=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source",type=Path)
    parser.add_argument("blend",type=Path)
    parser.add_argument("game_model",type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    build(args.source,args.blend,args.game_model)
