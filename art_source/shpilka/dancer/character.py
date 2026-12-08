"""An original adult character built on the MakeHuman CC0 mesh and weights."""

import json
import math
import random

import bpy
from mathutils import Vector
from mathutils.geometry import interpolate_bezier
from portrait import add_portrait, eyelashes, fit_portrait, sculpt_face


def load_body(folder):
    vertices, uv, faces = [], [], []
    body = False
    for line in (folder / "base.obj").read_text(encoding="utf-8").splitlines():
        parts = line.split()
        if not parts:
            continue
        if parts[0] == "v":
            vertices.append(Vector(tuple(map(float, parts[1:4]))))
        elif parts[0] == "vt":
            uv.append(tuple(map(float, parts[1:3])))
        elif parts[0] == "g":
            body = parts[1] == "body"
        elif parts[0] == "f" and body:
            faces.append([tuple(int(index)-1 for index in corner.split("/")[:2]) for corner in parts[1:]])
    for line in (folder / "female.target").read_text(encoding="utf-8").splitlines():
        parts = line.split()
        if len(parts) == 4 and parts[0].isdigit():
            vertices[int(parts[0])] += Vector(tuple(map(float, parts[1:])))
    used = sorted({index for face in faces for index, _ in face})
    ground = min(vertices[i].y for i in used)
    factor = 1.68 / (max(vertices[i].y for i in used) - ground)
    coords = [Vector((v.x, -v.z, v.y-ground)) * factor for v in vertices]
    return coords, used, faces, uv


def add_rig(folder, collection, coords):
    spec = json.loads((folder / "rig.mhskel").read_text(encoding="utf-8"))
    joints = {name: sum((coords[i] for i in indexes), Vector()) / len(indexes)
              for name, indexes in spec["joints"].items()}
    data = bpy.data.armatures.new("Скелет танцовщицы · MakeHuman CC0")
    rig = bpy.data.objects.new("Танцовщица · скелет", data)
    collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    rig.display_type = "WIRE"
    data.display_type = "STICK"
    bpy.ops.object.mode_set(mode="EDIT")
    for name, definition in spec["bones"].items():
        bone = data.edit_bones.new(name)
        bone.head = joints[definition["head"]]
        bone.tail = joints[definition["tail"]]
        if bone.length < .0002:
            bone.tail.z += .002
        plane = spec["planes"].get(definition.get("rotation_plane"))
        if plane:
            a, b, c = (joints[key] for key in plane)
            normal = (b-a).cross(c-b)
            if normal.length_squared > 1e-10:
                bone.align_roll(normal.normalized())
    for name, definition in spec["bones"].items():
        if definition["parent"]:
            data.edit_bones[name].parent = data.edit_bones[definition["parent"]]
    bpy.ops.object.mode_set(mode="OBJECT")
    rig.select_set(False)
    return rig


def bind(obj, rig):
    obj.parent = rig
    modifier = obj.modifiers.new("Деформация скелетом", "ARMATURE")
    modifier.object = rig
    modifier.use_deform_preserve_volume = True


def rigid_attachment(obj, rig, bone="head"):
    group = obj.vertex_groups.new(name=bone)
    group.add(list(range(len(obj.data.vertices))), 1, "REPLACE")
    bind(obj, rig)


def add_swimsuit_surface(mat):
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    skin = nodes.get("Principled BSDF")
    output = nodes.get("Material Output")
    if output.inputs["Surface"].links[0].from_node.type == "MIX_SHADER":
        # Replace the previous garment graph in an existing dancer scene.
        keep = {output, skin}
        upstream = [link.from_node for link in mat.node_tree.links if link.to_node == skin]
        while upstream:
            node = upstream.pop()
            if node not in keep:
                keep.add(node)
                upstream.extend(link.from_node for socket in node.inputs for link in socket.links)
        for node in list(nodes):
            if node not in keep:
                nodes.remove(node)

    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.label = "Чёрная ткань"
    shader.inputs["Base Color"].default_value = (.012, .011, .015, 1)
    shader.inputs["Roughness"].default_value = .46
    shader.inputs["Sheen Weight"].default_value = .22

    def operation(kind, *values):
        node = nodes.new("ShaderNodeMath")
        node.operation = kind
        for socket, value in zip(node.inputs, values):
            if isinstance(value, (int, float)):
                socket.default_value = value
            else:
                links.new(value, socket)
        return node.outputs[0]

    rest = nodes.new("ShaderNodeAttribute")
    rest.attribute_name = "Swimwear cut"
    axes = nodes.new("ShaderNodeSeparateXYZ")
    links.new(rest.outputs["Vector"], axes.inputs[0])
    x, y, z = (axes.outputs[axis] for axis in "XYZ")
    hip = operation("ABSOLUTE", x)
    lift = operation("POWER", operation("DIVIDE", hip, .165), 1.60)
    band_height = operation("MULTIPLY_ADD", lift, .058, .868)
    band = operation("SUBTRACT", .009, operation("ABSOLUTE", operation("SUBTRACT", z, band_height)))

    front = nodes.new("ShaderNodeMapRange")
    front.inputs["From Min"].default_value = -.06
    front.inputs["From Max"].default_value = .035
    front.inputs["To Min"].default_value = .101
    front.inputs["To Max"].default_value = .028
    links.new(y, front.inputs["Value"])
    panel_height = operation("MAXIMUM", 0, operation("SUBTRACT", z, .77))
    panel_taper = operation("MINIMUM", 1, operation("DIVIDE", panel_height, .096))
    panel_width = operation("MULTIPLY_ADD", front.outputs[0], panel_taper, .017)
    panel = operation("MINIMUM", operation("SUBTRACT", panel_width, hip), operation("SUBTRACT", z, .748))
    panel = operation("MINIMUM", panel, operation("SUBTRACT", band_height, z))

    soften = nodes.new("ShaderNodeMapRange")
    soften.inputs["From Min"].default_value = -.0008
    soften.inputs["From Max"].default_value = .0012
    links.new(operation("MAXIMUM", panel, band), soften.inputs["Value"])
    blend = nodes.new("ShaderNodeMixShader")
    links.new(soften.outputs[0],blend.inputs[0])
    links.new(skin.outputs[0],blend.inputs[1])
    links.new(shader.outputs[0],blend.inputs[2])
    links.new(blend.outputs[0],output.inputs["Surface"])


def fit_body(mesh):
    coverage = mesh.attributes.get("Swimwear cut")
    if coverage is not None:
        mesh.attributes.remove(coverage)
    for vertex in mesh.vertices:
        x, y, z = vertex.co
        if y >= -.056 or not (1.095 < z < 1.31) or abs(x) > .152:
            continue
        front = min(1, (-y - .056)/.066)
        volume = math.exp(-((abs(x)-.073)/.051)**2 - ((z-1.190)/.054)**2)
        vertex.co.y -= .012 * front * volume
    coverage = mesh.attributes.new("Swimwear cut", "FLOAT_VECTOR", "POINT")
    coverage.data.foreach_set("vector", [value for vertex in mesh.vertices for value in vertex.co])
    mesh.update()


def make_body(model, folder, rig, coords, used, faces, uv, face_reference, projection):
    redirect = {vertex: index for index, vertex in enumerate(used)}
    polygons = [[redirect[vertex] for vertex, _ in face] for face in faces]
    mesh = bpy.data.meshes.new("Топология тела и кромки купальника")
    mesh.from_pydata([coords[i] for i in used], [], polygons, shade_flat=False)
    uv_layer = mesh.uv_layers.new(name="UVMap")
    uv_layer.data.foreach_set("uv", [coordinate for face in faces for _, i in face for coordinate in uv[i]])
    mesh.update()
    base = model.material("Кожа · MakeHuman diffuse CC0", (.52,.31,.215), .48)
    shader = base.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Subsurface Weight"].default_value = .10
    shader.inputs["Subsurface Radius"].default_value = (.005,.0027,.0015)
    skin_path = folder / "skin.png"
    if skin_path.exists():
        tex = base.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(skin_path), check_existing=True)
        base.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    if face_reference:
        add_portrait(mesh, base, face_reference, projection)
    add_swimsuit_surface(base)
    fit_body(mesh)
    mesh.materials.append(base)
    obj = bpy.data.objects.new("Танцовщица · модель", mesh)
    model.collection.objects.link(obj)
    weights = json.loads((folder / "weights.mhw").read_text(encoding="utf-8"))["weights"]
    for bone, values in weights.items():
        group = obj.vertex_groups.new(name=bone)
        for i, weight in values:
            if i in redirect:
                group.add([redirect[i]],weight,"REPLACE")
    bind(obj,rig)
    smooth = obj.modifiers.new("Мягкие края силуэта", "SUBSURF")
    smooth.levels, smooth.render_levels = 1, 1
    return obj


def make_eyes(model, rig, face_reference):
    sclera = model.material("Глаза · слоновая кость", (.61,.52,.45),.23)
    if face_reference:
        iris = model.material("Серо-голубые радужки", (.095,.154,.207), .28)
        limbal_ring = model.material("Тёмная кайма радужки", (.035,.061,.083), .29)
    else:
        iris = model.material("Серо-карие радужки", (.119,.106,.066), .23)
    pupil = model.material("Зрачки", (.010,.007,.006),.21)
    for bone in ("eye.L", "eye.R"):
        center = rig.data.bones[bone].head_local.copy()
        eye_width = .030 if face_reference else .024
        eye = model.egg("Глаз", center,(eye_width,.024,.024),sclera)
        rigid_attachment(eye,rig)
        at = center+Vector((0,-.0114,0))
        if face_reference:
            edge = model.egg("Кайма радужки",at+Vector((0,.0010,0)),(.0106,.0042,.0106),limbal_ring)
            rigid_attachment(edge,rig)
        obj = model.egg("Радужка",at,(.010,.0038,.010),iris)
        rigid_attachment(obj,rig)
        obj = model.egg("Зрачок",at+Vector((0,-.0021,0)),(.0042,.0020,.0042),pupil)
        rigid_attachment(obj,rig)


def hair_material(model):
    mat = model.material("Волосы · тёмные корни и медовый блонд", (.47,.234,.074), .40)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    uv = nodes.new("ShaderNodeTexCoord")
    axis = nodes.new("ShaderNodeSeparateXYZ")
    links.new(uv.outputs["UV"], axis.inputs[0])
    color = nodes.new("ShaderNodeValToRGB")
    color.color_ramp.elements[0].position = .03
    color.color_ramp.elements[0].color = (.022,.011,.006,1)
    color.color_ramp.elements[1].position = .82
    color.color_ramp.elements[1].color = (.63,.385,.186,1)
    color.color_ramp.elements.new(.44).color = (.168,.085,.033,1)
    links.new(axis.outputs["Y"],color.inputs[0])
    links.new(color.outputs["Color"],shader.inputs["Base Color"])
    shader.inputs["Anisotropic"].default_value = .43
    return mat


def scalp_point(t, angle):
    front = max(0,math.cos(angle))
    alpha = max(.01,t*(1.75-.69*front+.10*math.sin(2*angle)*front))
    return Vector((.005+.097*math.sin(alpha)*math.sin(angle),
                   -.056-.116*math.sin(alpha)*math.cos(angle),1.584+.129*math.cos(alpha)))


def make_hair(model, rig):
    rng = random.Random(389)
    material = hair_material(model)
    points, faces, uv = [], [], []
    rings, lanes = 18, 60
    for row in range(rings):
        t = row/(rings-1)
        for col in range(lanes+1):
            angle = col * math.tau/lanes
            points.append(scalp_point(t,angle))
            uv.append((col/lanes,t*.45))
    for row in range(rings-1):
        for col in range(lanes):
            i = row*(lanes+1)+col
            faces.append((i,i+lanes+1,i+lanes+2,i+1))
    rigid_attachment(model.mesh("Основание волос с боковым пробором",points,faces,material,uv,smooth=True),rig)

    points,faces,uv = [],[],[]
    scalp_center = Vector((.005,-.056,1.584))
    for i in range(108):
        angle = math.tau*(i+rng.uniform(-.24,.24))/108
        radius = rng.uniform(.0018,.0038)
        for row in range(22):
            t = row/21
            drift = .63*(1-t)**1.37 + .042*math.sin(t*7+i)
            for side in (-1,1):
                point = scalp_point(.27+.77*t,angle+drift+side*radius*(.37+.63*t))
                points.append(point+(point-scalp_center).normalized()*(.0011+.0005*math.sin(t*8+i)))
                uv.append((max(0,side),.08+t*.51+rng.uniform(-.013,.013)))
            if row:
                index = len(points)-4
                faces.append((index,index+2,index+3,index+1))
    rigid_attachment(model.mesh("Перелив отдельных прядей от пробора",points,faces,material,uv,smooth=True),rig)
    for i in range(32):
        angle = math.radians(54+i*8.15)
        side = 1 if math.sin(angle) >= 0 else -1
        rear = -math.cos(angle)
        width = rng.uniform(.020,.041)
        path = interpolate_bezier(
            Vector((.052*math.sin(angle)+.016,-.052-.079*math.cos(angle),1.683+rng.uniform(-.010,.012))),
            Vector((.107*math.sin(angle),-.036+.121*rear,1.614)),
            Vector((.105*math.sin(angle)+side*.023,.005+.108*rear,1.459)),
            Vector((.114*math.sin(angle)+side*.021,.023+.104*rear,1.324+rng.uniform(-.041,.054))), 22)
        lane = Vector((math.cos(angle),math.sin(angle),0))
        normal = Vector((math.sin(angle),-math.cos(angle),0))
        points,faces,uv = [],[],[]
        for row, center in enumerate(path):
            t = row/(len(path)-1)
            for col in range(6):
                u = col/5
                bulge = math.sin(math.pi*u) * (.004 + .002*math.sin(row*.33+i))
                taper = (.45+.8*math.sin(math.pi*t*.82))*(1-.98*t**5)
                points.append(center+lane*((u-.5)*width*taper)+normal*bulge)
                uv.append((u,t))
                if row and col:
                    idx = row*6+col
                    faces.append((idx-7,idx-1,idx,idx-6))
        locks = model.mesh("Волнистая прядь светлых волос",points,faces,material,uv,smooth=True)
        thickness = locks.modifiers.new("Толщина пряди", "SOLIDIFY")
        thickness.thickness = .0018
        rigid_attachment(locks,rig)


def make_character(model, folder, face_reference=None):
    coords, used, faces, uv = load_body(folder)
    projection = None
    if face_reference:
        projection = fit_portrait([coords[i] for i in used])
        sculpt_face(coords)
    rig = add_rig(folder, model.collection, coords)
    body = make_body(model,folder,rig,coords,used,faces,uv,face_reference,projection)
    if face_reference:
        rigid_attachment(eyelashes(model, body), rig)
    make_eyes(model,rig,face_reference)
    make_hair(model,rig)
    rig["Высота исходной стойки, м"] = 1.68
    rig["Mesh and rig source"] = "MakeHuman Community CC0: https://www.makehumancommunity.org/mpfb/faq/build_other_chargen.html"
    return rig
