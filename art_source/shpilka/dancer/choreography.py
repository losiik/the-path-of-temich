"""A looping dance with planted steps, a dip, and alternating grips."""

import math

from mathutils import Matrix, Vector


DURATION = 8.0
FPS = 24
STAGE = Vector((-2.74,-.14,.350))
STRIDE = .50


def smooth(t):
    t = min(1, max(0, t))
    return t*t*(3-2*t)


def phrase(t, start, end, fade):
    return smooth((t-start)/fade) * smooth((end-t)/fade)


def motion(t):
    beat = t/DURATION * math.tau
    sweep = .88*math.sin(beat)-.24*math.sin(beat*2)+.18*math.sin(beat*3)
    theta = -.98 + beat + sweep
    time = t % DURATION
    change = phrase(time, 2.45, 5.35, .76)
    dip = phrase(time, 3.18, 4.82, .76)
    lean = phrase(time, 5.10, 7.30, .65)
    radius = .50 + .045*math.sin(2*beat+.3)-.12*change+.097*lean
    sway = .028*math.sin(beat*2) + .19*math.sin(beat*3+.4)
    crouch = .036 + .12*dip + .012*math.cos(t*math.tau/STRIDE)
    return Vector((radius*math.cos(theta), radius*math.sin(theta), -crouch)), theta + sway - 1.25*change


def planted_foot(t, side, height):
    phase = 0 if side > 0 else STRIDE/2
    interval = STRIDE
    held = .57
    index = math.floor((t-phase)/interval)
    fraction = (t-phase)/interval-index

    def plant(number):
        middle = phase+(number+held*.49)*interval
        root, turn = motion(middle)
        rotation = Matrix.Rotation(turn,3,"Z")
        foot = Vector((root.x,root.y,height)) + rotation @ Vector((side*.102,-.017,0))
        return foot, turn

    foot, angle = plant(index)
    if fraction < held:
        return foot,angle
    end,end_angle = plant(index+1)
    t_step = (fraction-held)/(1-held)
    blend = smooth(t_step)
    foot = foot.lerp(end,blend)
    foot.z += .059*math.sin(math.pi*t_step)**1.35
    return foot, angle+(end_angle-angle)*blend


def bend_joint(start, end, upper, lower, bend):
    vector = end-start
    axis = vector.normalized()
    distance = min(upper+lower-.0006,max(abs(upper-lower)+.0006,vector.length))
    projected = (upper*upper-lower*lower+distance*distance)/(2*distance)
    side = (bend-axis*bend.dot(axis)).normalized()
    height = math.sqrt(max(0,upper*upper-projected*projected))
    return start+axis*projected+side*height, start+axis*distance


class Pose:
    def __init__(self, rig):
        self.bones = {bone.name: bone for bone in rig.pose.bones}
        self.rest = {name: pose.bone.matrix_local.copy() for name,pose in self.bones.items()}
        self.parents = {name: pose.parent.name if pose.parent else None for name,pose in self.bones.items()}
        self.relative = {name: self.rest[parent].inverted() @ self.rest[name] if parent else self.rest[name]
                         for name,parent in self.parents.items()}
        self.previous_rotation = {}
        self.new_frame()

    def new_frame(self):
        self.overrides = {}
        self.cache = {}

    def matrix(self,name):
        if name not in self.cache:
            parent = self.parents[name]
            inherited = self.matrix(parent) @ self.relative[name] if parent else self.relative[name]
            self.cache[name] = inherited @ self.overrides.get(name,Matrix.Identity(4))
        return self.cache[name]

    def set_matrix(self,name,desired):
        self.overrides[name] = self.matrix(name).inverted() @ desired
        self.cache.clear()

    def orient(self,name,axis,angle):
        current = self.matrix(name)
        rotation = Matrix.Rotation(angle,3,axis) @ current.to_3x3()
        self.set_matrix(name, Matrix.Translation(current.translation) @ rotation.to_4x4())

    def aim(self,name,end_name,goal):
        current = self.matrix(name)
        rest_vector = self.rest[end_name].translation-self.rest[name].translation
        original_axis = (current @ self.rest[name].inverted()).to_3x3() @ rest_vector
        desired_axis = goal-current.translation
        if desired_axis.length_squared > 1e-10:
            swivel = original_axis.rotation_difference(desired_axis).to_matrix()
            self.set_matrix(name,Matrix.Translation(current.translation) @ (swivel @ current.to_3x3()).to_4x4())

    def solve(self,upper,lower,end,target,bend):
        start = self.matrix(upper).translation
        a = (self.rest[lower].translation-self.rest[upper].translation).length
        b = (self.rest[end].translation-self.rest[lower].translation).length
        hinge, adjusted = bend_joint(start,target,a,b,bend)
        self.aim(upper,lower,hinge)
        self.aim(lower,end,adjusted)

    def plant_angle(self,foot,angle):
        own = Matrix.Rotation(angle,3,"Z") @ self.rest[foot].to_3x3()
        self.set_matrix(foot,Matrix.Translation(self.matrix(foot).translation) @ own.to_4x4())

    def hand(self, side, contact, pole, outward, height, free_wrist, free_point, bend):
        wrist = "wrist." + side
        middle = "finger3-1." + side
        sign = 1 if side == "R" else -1
        palm = self.rest[middle].translation - self.rest[wrist].translation
        reach = palm.normalized()
        across = self.rest["finger2-1."+side].translation - self.rest["finger5-1."+side].translation
        normal = reach.cross(across).normalized()
        rest_basis = Matrix((reach, normal.cross(reach), normal)).transposed()

        upward = Vector((0,0,1))
        along = (upward.cross(outward)*sign + upward*.12).normalized()
        thumb = outward.cross(along).normalized()*sign
        grip_basis = Matrix((along, thumb, along.cross(thumb))).transposed()
        grip_rotation = grip_basis @ rest_basis.transposed()
        knuckle = pole + outward*.044 + along*.010 + upward*height
        gripped_wrist = knuckle - grip_rotation @ palm

        target = free_wrist.lerp(gripped_wrist, contact)
        self.solve("upperarm01."+side,"lowerarm01."+side,wrist,target,bend)
        self.aim(wrist,middle,self.matrix(wrist).translation+free_point)
        matrix = self.matrix(wrist)
        rotation = matrix.to_quaternion().slerp(
            (grip_rotation @ self.rest[wrist].to_3x3()).to_quaternion(), contact
        )
        self.set_matrix(wrist, Matrix.Translation(matrix.translation) @ rotation.to_matrix().to_4x4())

        for finger in range(1,6):
            for joint, curl in enumerate((.33,.58,.34), 1):
                name = f"finger{finger}-{joint}.{side}"
                axis = self.matrix(name).to_3x3().col[1].cross(-outward).normalized()
                if axis.length_squared > 1e-8:
                    self.orient(name,axis,curl*contact*(.58 if finger == 1 else 1))

    def keyframe(self,frame):
        for name, transform in self.overrides.items():
            bone = self.bones[name]
            rotation = transform.to_quaternion()
            if name in self.previous_rotation:
                rotation.make_compatible(self.previous_rotation[name])
            self.previous_rotation[name] = rotation.copy()
            bone.rotation_mode = "QUATERNION"
            bone.rotation_quaternion = rotation
            bone.keyframe_insert("rotation_quaternion",frame=frame,group=name)


def animate(rig):
    rig.animation_data_clear()
    pose = Pose(rig)
    scene = rig.users_scene[0]
    end_frame = int(DURATION*FPS)+1
    scene.render.fps = FPS
    scene.frame_start,scene.frame_end = 1,end_frame-1
    rig.rotation_mode = "XYZ"
    for frame in range(1,end_frame+1,2):
        t = (frame-1)/FPS
        phase = t/DURATION*math.tau
        offset, yaw = motion(t)
        rig.location = STAGE+offset
        rig.rotation_euler.z = yaw
        rig.keyframe_insert("location",frame=frame,group="Поворот вокруг шеста")
        rig.keyframe_insert("rotation_euler",frame=frame,group="Поворот вокруг шеста")
        to_body = Matrix.Rotation(-yaw,3,"Z")
        pose.new_frame()
        change = phrase(t, 2.45, 5.35, .76)
        dip = phrase(t, 3.18, 4.82, .76)
        lean = phrase(t, 5.10, 7.30, .65)
        pose.orient("spine03","X", .085*math.sin(phase*2+.55)-.22*dip)
        pose.orient("spine02","Y", .104*math.cos(phase*2+.28)+.24*lean)
        pose.orient("spine01","Z", .15*math.sin(phase*2-.5)-.28*change)
        pose.orient("head","Z", -.24+.32*math.sin(phase+.8))
        pose.orient("neck02","X", .085*math.cos(phase*2-.8))

        pole = to_body @ -offset
        outward = to_body @ Vector((offset.x,offset.y,0)).normalized()
        right_release = phrase(t, 3.13, 4.85, .55)
        left_grip = phrase(t, 2.57, 5.19, .48)
        left_rise = .5+.5*math.sin(phase*2-.95)
        pose.hand("R", 1-right_release, pole, outward, 1.38 + .13*math.sin(phase) - .18*dip,
                  Vector((-.29,-.29,1.33+.31*right_release)),
                  Vector((.01,-.05,.10)), Vector((-.52,.11,-.80)))
        pose.hand("L", left_grip, pole, outward, 1.30 - .27*dip,
                  Vector((.27+.21*(1-left_rise),-.15+.21*math.cos(phase*2),1.01+.59*left_rise)),
                  Vector((.05,-.067,-.047+.136*left_rise)), Vector((.70,.20,-.61)))

        for side,suffix in ((1,"L"),(-1,"R")):
            height = pose.rest["foot."+suffix].translation.z
            foot, turn = planted_foot(t,side,height)
            foot_local = to_body @ (foot-offset)
            pose.solve("upperleg01."+suffix,"lowerleg01."+suffix,"foot."+suffix,
                       foot_local,Vector((side*.11,-1,.0)))
            pose.plant_angle("foot."+suffix,turn-yaw)
        pose.keyframe(frame)
    rig.animation_data.action.name = "Танец у шеста · 8 секунд"
    for layer in rig.animation_data.action.layers:
        for strip in layer.strips:
            bag = strip.channelbag(rig.animation_data.action_slot)
            if bag is not None:
                for curve in bag.fcurves:
                    for point in curve.keyframe_points:
                        point.interpolation = "LINEAR"
