"""Transfer a Unity Humanoid .anim clip to the fitted Gloria armature."""

import argparse
from array import array
from bisect import bisect_right
from collections import defaultdict
from math import cos, radians, sin
from pathlib import Path
import re
import sys

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from bpy_extras.anim_utils import action_ensure_channelbag_for_slot

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from choreography import Pose, STAGE, smooth


UNITY_AXES = Matrix(((-1, 0, 0), (0, 0, -1), (0, 1, 0)))
STAGE_TURN = Matrix.Rotation(radians(158), 3, "Z")
SOURCE_POLE = Vector((.006, 0, .026))
HUMAN_SCALE = .76
LOOP_SECONDS = 1.25
UP = Vector((0, 0, 1))
FORWARD = Vector((0, -1, 0))
IK_OFFSET = {
    "Foot": Quaternion((.5, .5, -.5, .5)),
    "LeftHand": Quaternion((0, .7071068, 0, .7071068)),
    "RightHand": Quaternion((.7071068, 0, .7071068, 0)),
}
KEY = re.compile(
    r"^        time: (.+)\n        value: (.+)\n"
    r"        inSlope: (.+)\n        outSlope: (.+)$", re.MULTILINE,
)


class Curve:
    def __init__(self, keys):
        self.times = [key[0] for key in keys]
        self.keys = keys

    def at(self, time):
        index = bisect_right(self.times, time)
        if index == 0:
            return self.keys[0][1]
        if index >= len(self.keys):
            return self.keys[-1][1]
        start, a, _, tangent_a = self.keys[index-1]
        end, b, tangent_b, _ = self.keys[index]
        span = end-start
        x = (time-start)/span
        x2, x3 = x*x, x*x*x
        return ((2*x3-3*x2+1)*a + (x3-2*x2+x)*span*tangent_a
                + (-2*x3+3*x2)*b + (x3-x2)*span*tangent_b)


class Clip:
    def __init__(self, path):
        data = path.read_text(encoding="utf-8-sig")
        self.fps = round(float(re.search(r"^  m_SampleRate: (.+)$", data, re.M)[1]))
        self.duration = float(re.search(r"^    m_StopTime: (.+)$", data, re.M)[1])
        self.curves = {}
        curves = data.split("  m_FloatCurves:\n", 1)[1].split("  m_PPtrCurves:", 1)[0]
        for record in curves.split("  - curve:")[1:]:
            attribute = re.search(r"^    attribute: (.+)$", record, re.M)[1].strip()
            keys = KEY.findall(record)
            if keys and not attribute.strip('"').startswith("blendShape."):
                self.curves[attribute] = Curve([tuple(map(float, key)) for key in keys])

    def at(self, name, time):
        return self.curves[name].at(time)

    def translation(self, name, time):
        return Vector([self.at(f"{name}T.{axis}", time) for axis in "xyz"])

    def rotation(self, name, time):
        return Quaternion([self.at(f"{name}Q.{axis}", time) for axis in "wxyz"]).normalized()


def rotation_in_blender(rotation):
    return UNITY_AXES @ rotation.to_matrix() @ UNITY_AXES.transposed()


class Sample:
    def __init__(self, clip, time):
        self.root = clip.translation("Root", time)
        self.rotation = clip.rotation("Root", time)
        self.goals = {name: (clip.translation(name, time), clip.rotation(name, time))
                      for side in ("Left", "Right") for name in (side+"Hand", side+"Foot")}
        self.muscles = {name: curve.at(time) for name, curve in clip.curves.items() if " " in name}

    def blend(self, other, factor):
        self.root = self.root.lerp(other.root, factor)
        self.rotation = self.rotation.slerp(other.rotation, factor)
        for name, (position, rotation) in self.goals.items():
            end, turn = other.goals[name]
            self.goals[name] = (position.lerp(end, factor), rotation.slerp(turn, factor))
        for name, value in self.muscles.items():
            self.muscles[name] = value+(other.muscles[name]-value)*factor
        return self


class BakedMotion:
    def __init__(self):
        self.tracks = defaultdict(lambda: array("f"))
        self.previous_rotations = {}

    def record(self, path, frame, values):
        if isinstance(values, Quaternion):
            previous = self.previous_rotations.get(path)
            if previous is not None:
                values.make_compatible(previous)
            self.previous_rotations[path] = values.copy()
        for axis, value in enumerate(values):
            self.tracks[path, axis].extend((frame, value))

    def bind(self, rig):
        data = rig.animation_data_create()
        action = bpy.data.actions.new("Pole Dance Motion 4")
        data.action = action
        data.action_slot = action.slots.new(rig.id_type, rig.name)
        bag = action_ensure_channelbag_for_slot(action, data.action_slot)
        linear = bpy.types.Keyframe.bl_rna.properties["interpolation"].enum_items["LINEAR"].value
        for (path, axis), values in self.tracks.items():
            curve = bag.fcurves.new(data_path=path, index=axis)
            points = curve.keyframe_points
            points.add(len(values)//2)
            points.foreach_set("co", values)
            points.foreach_set("interpolation", [linear]*len(points))
            curve.update()


def rotated_bone(pose, name, rotation):
    at = pose.matrix(name).translation
    pose.set_matrix(name, Matrix.Translation(at) @ rotation.to_4x4())


def body_muscles(pose, keys):
    for source, bone in (
        ("Spine", "spine01"), ("Chest", "spine02"), ("UpperChest", "spine03"),
        ("Neck", "neck02"), ("Head", "head"),
    ):
        if source in ("Neck", "Head"):
            pitch, tilt, turn = ("Nod Down-Up", "Tilt Left-Right", "Turn Left-Right")
            limits = (.54, .48, .62)
        else:
            pitch, tilt, turn = ("Front-Back", "Left-Right", "Twist Left-Right")
            limits = (.36, .34, .34)
        around = Matrix.Rotation(-keys[source+" "+turn]*limits[2], 3, "Z")
        lean = Matrix.Rotation(-keys[source+" "+tilt]*limits[1], 3, "Y")
        bow = Matrix.Rotation(keys[source+" "+pitch]*limits[0], 3, "X")
        rotated_bone(pose, bone, around @ lean @ bow @ pose.matrix(bone).to_3x3())


def palm_alignment(pose, side):
    wrist = pose.rest["wrist."+side].translation
    forward = (pose.rest["finger3-1."+side].translation-wrist).normalized()
    across = pose.rest["finger2-1."+side].translation-pose.rest["finger5-1."+side].translation
    across = (across - forward*across.dot(forward)).normalized()
    actual = Matrix((forward, across, forward.cross(across))).transposed()
    thumb = Vector((1 if side == "R" else -1, 0, 0))
    canonical = Matrix((FORWARD, thumb, FORWARD.cross(thumb))).transposed()
    return canonical @ actual.transposed() @ pose.rest["wrist."+side].to_3x3()


def fit_arm(pose, sample, side, body, pelvis, alignment):
    long_side = "Left" if side == "L" else "Right"
    target, orientation = sample.goals[long_side+"Hand"]
    target = pelvis + UNITY_AXES @ target * HUMAN_SCALE
    reference = body @ target
    flat = Vector((reference.x, reference.y, 0))
    pole_offset = flat-Vector((STAGE.x, STAGE.y, 0))
    if .0001 < pole_offset.length < .128 and reference.z > STAGE.z+.47:
        # Match the wrist to the narrow club pole when the recorded hand grips it.
        hold = (1-smooth((pole_offset.length-.065)/.063))*smooth(pole_offset.length/.020)
        adjusted = pole_offset.normalized()*(.053-pole_offset.length)*hold
        target += body.to_3x3().transposed() @ adjusted

    sign = 1 if side == "L" else -1
    elevation = .95*sample.muscles[long_side+" Arm Down-Up"]
    sweep = .9*sample.muscles[long_side+" Arm Front-Back"]
    strength = .45+.25*sample.muscles[long_side+" Forearm Stretch"]
    bend = Vector((sign*(.32+strength*cos(elevation)*cos(sweep)),
                   -.31-strength*sin(sweep)*cos(elevation),
                   -.36+strength*sin(elevation)))
    wrist = "wrist."+side
    pose.solve("upperarm01."+side, "lowerarm01."+side, wrist, target, bend)
    aim = rotation_in_blender(orientation @ IK_OFFSET[long_side+"Hand"])
    turned = aim @ alignment
    rotated_bone(pose, wrist, turned)
    for finger, name in enumerate(("Thumb","Index","Middle","Ring","Little"), 1):
        for joint in range(1, 4):
            bone = f"finger{finger}-{joint}.{side}"
            stretch = sample.muscles[f"{long_side}Hand.{name}.{joint} Stretched"]
            curl = max(-.13, min(1.1, (.10-stretch)*.81))
            axis = aim @ Vector((sign, 0, 0))
            pose.orient(bone, axis, curl*sign)


def fit_leg(pose, sample, side, body, pelvis, soles):
    long_side = "Left" if side == "L" else "Right"
    target, orientation = sample.goals[long_side+"Foot"]
    turned = rotation_in_blender(orientation @ IK_OFFSET["Foot"])
    world_turned = body.to_3x3() @ turned
    sole_height = min((world_turned @ co).z for co in soles)
    goal = body @ (pelvis + UNITY_AXES @ target*HUMAN_SCALE)
    # Unity's normalized foot goals are measured at the foot contact point;
    # lift the ankle by the heel profile of Gloria's shoe.
    height = max(0, goal.z-STAGE.z-.078)
    goal.z = STAGE.z+height-sole_height
    target = body.inverted() @ goal
    sign = 1 if side == "L" else -1
    spread = sample.muscles[long_side+" Upper Leg In-Out"]
    twist = sample.muscles[long_side+" Upper Leg Twist In-Out"]
    bend = Vector((sign*(.16+.44*spread+.56*twist), -1, .16))
    foot = "foot."+side
    pose.solve("upperleg01."+side, "lowerleg01."+side, foot, target, bend)
    rotated_bone(pose, foot, turned @ pose.rest[foot].to_3x3())


def transfer(rig, mesh, clip):
    rig.animation_data_clear()
    rig.rotation_mode = "QUATERNION"
    for bone in rig.pose.bones:
        bone.matrix_basis = Matrix.Identity(4)
    pose = Pose(rig)
    pelvis = pose.rest["pelvis"].translation
    arm_basis = {side: palm_alignment(pose, side) for side in "LR"}
    foot_shape = {}
    for side in "LR":
        ankle = pose.rest["foot."+side].translation
        sign = 1 if side == "L" else -1
        corners = [v.co-ankle for v in mesh.data.vertices if v.co.x*sign > 0 and v.co.z < .044]
        # Use the extrema of each shoe's contact patch, with no dense mesh evaluation per frame.
        foot_shape[side] = [max(corners, key=lambda co: co.dot(Vector((x,y,z))))
                            for x in (-1,1) for y in (-1,1) for z in (-1,1)]

    scene = bpy.context.scene
    frames = round(clip.duration*clip.fps)
    end = frames+round(LOOP_SECONDS*clip.fps)
    scene.render.fps = clip.fps
    scene.frame_start, scene.frame_end = 1, end
    first = Sample(clip, 0)
    motion = BakedMotion()
    paths = {name: bone.path_from_id("rotation_quaternion") for name, bone in pose.bones.items()}
    for bone in pose.bones.values():
        bone.rotation_mode = "QUATERNION"
    for index in range(end+1):
        frame = index+1
        sample = Sample(clip, min(index, frames)/clip.fps)
        if index > frames:
            sample.blend(first, smooth((index-frames)/(end-frames)))
        root_rotation = STAGE_TURN @ rotation_in_blender(sample.rotation)
        rotation = root_rotation.to_quaternion()
        position = STAGE + STAGE_TURN @ UNITY_AXES @ (sample.root-SOURCE_POLE)*HUMAN_SCALE
        position.z += .068
        location = position-root_rotation @ pelvis
        motion.record("location", frame, location)
        motion.record("rotation_quaternion", frame, rotation)
        body = Matrix.Translation(location) @ root_rotation.to_4x4()
        pose.new_frame()
        body_muscles(pose, sample.muscles)
        for side in "LR":
            fit_arm(pose, sample, side, body, pelvis, arm_basis[side])
            fit_leg(pose, sample, side, body, pelvis, foot_shape[side])
        for name, transform in pose.overrides.items():
            motion.record(paths[name], frame, transform.to_quaternion())

    motion.bind(rig)
    print(f"Retargeted {end+1} poses at {clip.fps} fps", flush=True)
    rig["Источник движений"] = "6114-pole-dance-motion-4 / pole dance.anim"
    scene.frame_set(1)


def fit_stage_floor(rig, mesh):
    scene = bpy.context.scene
    track = action_ensure_channelbag_for_slot(rig.animation_data.action, rig.animation_data.action_slot)
    height_curve = track.fcurves.find("location", index=2)
    coordinates = np.empty(len(mesh.data.vertices)*3, dtype=np.float32)
    base = coordinates.reshape(-1, 3)
    last = scene.frame_end+1
    frames = list(range(1, last, 3)) + [last]
    lifts = []
    for frame in frames:
        scene.frame_set(frame)
        posed = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
        posed.data.vertices.foreach_get("co", coordinates)
        z_axis = np.array(posed.matrix_world[2])
        lowest = np.min(base @ z_axis[:3]) + z_axis[3]
        lifts.append(max(0, STAGE.z - lowest - .002))
    # Keep the seam cyclic and spread each correction gently into nearby frames.
    lifts[0] = lifts[-1] = max(lifts[0], lifts[-1])
    keys = height_curve.keyframe_points
    values = np.empty(len(keys)*2, dtype=np.float32)
    keys.foreach_get("co", values)
    corrections = np.interp(values[::2], frames, lifts)
    cycle = corrections[:-1]
    corrected = np.maximum.reduce((cycle, np.roll(cycle, 2)*.79, np.roll(cycle, -2)*.79))
    values[1:-1:2] += corrected
    values[-1] += corrected[0]
    keys.foreach_set("co", values)
    height_curve.update()
    scene = bpy.context.scene
    scene.frame_set(1)


def export(clip_path, blend_path, game_path):
    scene = bpy.context.scene
    rig, mesh = scene.objects["GloriaRig"], scene.objects["Gloria"]
    transfer(rig, mesh, Clip(clip_path))
    fit_stage_floor(rig, mesh)
    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=str(game_path), export_format="GLB", use_selection=True,
        export_animations=True, export_animation_mode="ACTIVE_ACTIONS",
        export_nla_strips_merged_animation_name="StageDance",
        export_frame_range=False, export_anim_slide_to_zero=True,
    )
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), compress=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("clip", type=Path)
    parser.add_argument("blend", type=Path)
    parser.add_argument("game_model", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    export(args.clip, args.blend, args.game_model)
