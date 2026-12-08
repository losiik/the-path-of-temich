"""Fit the uploaded Gloria mesh to the Shpilka pole choreography."""

import argparse
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from choreography import animate, smooth


HEIGHT = 1.68
TRIANGLE_BUDGET = 65000
COLLECTION = "12 · Глория у шеста"

# Joint positions in metres, after normalizing the source mesh to HEIGHT.
TORSO = (
    ("pelvis", (0, -.024, .830)),
    ("spine01", (0, -.021, .925)),
    ("spine02", (-.006, -.004, 1.062)),
    ("spine03", (-.009, -.002, 1.208)),
    ("neck02", (-.013, .007, 1.373)),
    ("head", (-.014, -.013, 1.471)),
)
ARM = {
    "R": ((-.154, .032, 1.330), (-.192, .042, 1.087), (-.206, .010, .863)),
    "L": (( .148, .023, 1.326), ( .177, .020, 1.088), ( .194, -.010, .858)),
}
LEG = {
    "R": ((-.077, -.044, .813), (-.057, -.100, .438), (-.054, .096, .138)),
    "L": (( .076, -.016, .817), ( .067,  .024, .434), ( .029, .113, .137)),
}


def load_mesh(source, collection):
    if source.suffix.lower() == ".blend":
        with bpy.data.libraries.load(str(source)) as (library, loaded):
            loaded.objects = library.objects
        mesh = next(obj for obj in loaded.objects if obj.type == "MESH")
        collection.objects.link(mesh)
    else:
        bpy.ops.import_scene.gltf(filepath=str(source), merge_vertices=True)
        mesh = next(obj for obj in bpy.context.selected_objects if obj.type == "MESH")
        for owner in list(mesh.users_collection):
            owner.objects.unlink(mesh)
        collection.objects.link(mesh)
    bpy.context.view_layer.objects.active = mesh
    mesh.select_set(True)
    if len(mesh.data.polygons) > TRIANGLE_BUDGET:
        reduce = mesh.modifiers.new("Оптимизация сетки для игры", "DECIMATE")
        reduce.ratio = TRIANGLE_BUDGET / len(mesh.data.polygons)
        bpy.ops.object.modifier_apply(modifier=reduce.name)
    mesh.data.transform(mesh.matrix_world)
    mesh.matrix_world = Matrix.Identity(4)
    bottom = min(vertex.co.z for vertex in mesh.data.vertices)
    scale = HEIGHT / (max(vertex.co.z for vertex in mesh.data.vertices) - bottom)
    for vertex in mesh.data.vertices:
        vertex.co.z -= bottom
        vertex.co *= scale
    mesh.data.update()
    mesh.name = "Gloria"
    return mesh


def make_rig(collection):
    armature = bpy.data.armatures.new("Скелет Глории")
    rig = bpy.data.objects.new("GloriaRig", armature)
    collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    bones = armature.edit_bones

    def bone(name, start, end, parent):
        joint = bones.new(name)
        joint.head, joint.tail = start, end
        if parent:
            joint.parent = bones[parent]

    parent = None
    for (name, start), (_, end) in zip(TORSO, (*TORSO[1:], ("", (-.014, -.013, 1.642)))):
        bone(name, start, end, parent)
        parent = name
    for side, sign in (("R", -1), ("L", 1)):
        shoulder, elbow, wrist = map(Vector, ARM[side])
        palm = wrist + Vector((sign*.008, -.017, -.059))
        bone("upperarm01."+side, shoulder, elbow, "spine03")
        bone("lowerarm01."+side, elbow, wrist, "upperarm01."+side)
        bone("wrist."+side, wrist, palm, "lowerarm01."+side)
        for finger, across in enumerate((-.024, -.014, 0, .011, .019), 1):
            point = palm + Vector((sign*across, across*.55, .013 if finger == 1 else 0))
            parent = "wrist."+side
            for joint in range(1, 4):
                length = (.011, .009, .008)[joint-1]
                tip = point + Vector((-sign*.002, -.003, -length))
                name = f"finger{finger}-{joint}.{side}"
                bone(name, point, tip, parent)
                point, parent = tip, name
        hip, knee, ankle = map(Vector, LEG[side])
        bone("upperleg01."+side, hip, knee, "pelvis")
        bone("lowerleg01."+side, knee, ankle, "upperleg01."+side)
        bone("foot."+side, ankle, ankle+Vector((0,-.139,-.086)), "lowerleg01."+side)
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def band(z, start, end):
    return smooth((z-start)/(end-start))


def remove_contact_bridges(geometry, arm_side, leg_side):
    bridges = [
        edge for edge in geometry.edges
        if (edge.calc_length() < .001 and edge.verts[0][arm_side] != edge.verts[1][arm_side])
        or (edge.calc_length() < .004 and edge.verts[0][leg_side] != edge.verts[1][leg_side]
            and max(vertex.co.z for vertex in edge.verts) < .76)
    ]
    bmesh.ops.delete(geometry, geom=bridges, context="EDGES")


def separate_touching_limbs(mesh):
    """Open the contacts that the static scan joins across the arms and shoes."""
    geometry = bmesh.new()
    geometry.from_mesh(mesh)
    arm_side = geometry.verts.layers.int.new("arm_side")
    leg_side = geometry.verts.layers.int.new("leg_side")

    def split_at_x(z_limit=None):
        faces = [
            face for face in geometry.faces
            if (z_limit is None or all(vertex.co.z < z_limit for vertex in face.verts))
            and min(vertex.co.x for vertex in face.verts) <= .00001
            and max(vertex.co.x for vertex in face.verts) >= -.00001
        ]
        if not faces:
            return []
        edges = {edge for face in faces for edge in face.edges}
        vertices = {vertex for edge in edges for vertex in edge.verts}
        cut = bmesh.ops.bisect_plane(
            geometry, geom=[*vertices, *edges, *faces],
            dist=.00001, plane_co=(0, 0, 0), plane_no=(1, 0, 0),
        )
        edges = [edge for edge in cut["geom_cut"] if isinstance(edge, bmesh.types.BMEdge)]
        split = bmesh.ops.split_edges(geometry, edges=edges)
        return [edge for edge in split["edges"] if edge.is_boundary]

    def positive_part(vertex):
        if abs(vertex.co.x) > .00002:
            return vertex.co.x > 0
        return any(face.calc_center_median().x > .00002 for face in vertex.link_faces)

    def finish_cut(edges, membership, sides):
        for side in sides:
            boundary = [edge for edge in edges if all(vertex[membership] == side for vertex in edge.verts)]
            faces = bmesh.ops.holes_fill(geometry, edges=boundary)["faces"]
            if faces:
                bmesh.ops.face_attribute_fill(geometry, faces=faces, use_data=True, use_normals=True)

    def arm_boundary(y, z):
        hip = .161 + .019*band(z, .78, .96) - .028*band(z, 1.12, 1.32)
        return (hip + .15*(1-band(z, .635, .680)) + .15*band(z, 1.325, 1.394)
                + .12*band(y, .073, .109) + .13*(1-band(y, -.115, -.067)))

    for sign in (-1, 1):
        for vertex in geometry.verts:
            x, y, z = vertex.co
            vertex.co.x = x*sign - arm_boundary(y, z)
        edges = split_at_x()
        for vertex in geometry.verts:
            if positive_part(vertex):
                vertex[arm_side] = sign
        finish_cut(edges, arm_side, (0, sign))
        for vertex in geometry.verts:
            _, y, z = vertex.co
            vertex.co.x = sign*(vertex.co.x + arm_boundary(y, z))
        print(f"Separated resting arm contact {sign:+}",flush=True)

    # Cut the contact between the legs without taking the centre seam
    # through the face, hair or torso.
    edges = split_at_x(z_limit=.76)
    for vertex in geometry.verts:
        vertex[leg_side] = 1 if positive_part(vertex) else -1
    finish_cut(edges, leg_side, (-1, 1))
    print("Separated resting shoe and leg contacts",flush=True)
    # Some points of contact are split into coincident vertices on opposite
    # sides. Remove the degenerate bridges so they cannot stretch in motion.
    remove_contact_bridges(geometry, arm_side, leg_side)
    geometry.normal_update()
    geometry.to_mesh(mesh)
    geometry.free()
    mesh.update()


def blend_joints(weights, names, transitions, strength):
    left = 1.
    for name, right in zip(names, (*transitions, 0.)):
        weights[name] = (left-right)*strength
        left = right


def skin(mesh, rig):
    groups = {bone.name: mesh.vertex_groups.new(name=bone.name) for bone in rig.data.bones}
    arm_sides = mesh.data.attributes["arm_side"].data
    leg_sides = mesh.data.attributes["leg_side"].data
    for vertex in mesh.data.vertices:
        x, y, z = vertex.co
        arm_side = arm_sides[vertex.index].value
        leg = "R" if leg_sides[vertex.index].value < 0 else "L"
        arm_name = "R" if arm_side < 0 else "L"
        hair = band(y,.064,.108)*band(z,1.255,1.377)
        shoulder = band(abs(x), .093, .186)*band(z, 1.222, 1.294)*(1-band(z, 1.313, 1.39))
        shoulder *= 1-hair
        arm = (1-band(z, 1.175, 1.250)) if arm_side else 0
        arm += (1-arm)*shoulder
        if not arm_side:
            arm_name = "R" if x < 0 else "L"
        legs = (1-arm)*(1-band(z, .710, .894))
        legs *= 1-band(z, .637, .743)*(1-band(abs(x), .008, .070))
        weights = {}
        spine_weights = [band(z,a,b) for a,b in (
            (.865,.982), (.982,1.127), (1.127,1.283), (1.306,1.411), (1.386,1.477))]
        spine_weights = [weight+(1-weight)*hair for weight in spine_weights]
        blend_joints(weights, [name for name, _ in TORSO], spine_weights,
                     1-arm-legs)
        blend_joints(weights, [name+"."+arm_name for name in ("upperarm01","lowerarm01","wrist","finger3-1")],
                     [1-band(z, 1.017, 1.158), 1-band(z, .818, .907), .56*(1-band(z, .704, .777))],
                     arm)
        blend_joints(weights, [name+"."+leg for name in ("upperleg01","lowerleg01","foot")],
                     [1-band(z, .378, .501), 1-band(z, .128, .188)], legs)

        influences = sorted(((value, name) for name, value in weights.items() if value > .001),
                            reverse=True)[:4]
        total = sum(value for value, _ in influences)
        for value, name in influences:
            groups[name].add([vertex.index], value/total, "REPLACE")
    mesh.parent = rig
    modifier = mesh.modifiers.new("Скелет Глории", "ARMATURE")
    modifier.object = rig
    modifier.use_deform_preserve_volume = True


def reduce_textures(mesh):
    for material in mesh.data.materials:
        for node in material.node_tree.nodes:
            if node.type != "TEX_IMAGE" or node.image is None:
                continue
            image = node.image
            cap = 1024 if "_rm." in image.name else 2048
            resize = cap / max(image.size)
            if resize < 1:
                image.scale(*(round(size*resize) for size in image.size))
                image.pack()


def replace(source, blend_output, game_model):
    scene = bpy.context.scene
    old = next(child for child in scene.collection.children if child.name.startswith("12"))
    collection = bpy.data.collections.new(COLLECTION)
    scene.collection.children.link(collection)
    mesh = load_mesh(source, collection)
    separate_touching_limbs(mesh.data)
    reduce_textures(mesh)
    rig = make_rig(collection)
    skin(mesh, rig)
    for obj in list(old.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(old)
    animate(rig)
    scene.frame_set(28)

    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=str(game_model), export_format="GLB", use_selection=True,
        export_animations=True, export_animation_mode="ACTIVE_ACTIONS",
        export_nla_strips_merged_animation_name="StageDance",
        export_frame_range=False, export_anim_slide_to_zero=True,
    )
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_output), compress=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    parser.add_argument("blend_output", type=Path)
    parser.add_argument("game_model", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    replace(args.source, args.blend_output, args.game_model)
