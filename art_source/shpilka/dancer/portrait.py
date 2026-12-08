"""Fit the supplied frontal portrait to the dancer's rest mesh."""

import bpy
import numpy as np
from mathutils import Vector


PORTRAIT_UV = "Portrait UV"
PORTRAIT_WEIGHT = "Portrait blend"

# Landmarks pair the orthographic rest view with the supplied portrait.
# Coordinates in both images start at the upper left.
LANDMARKS = (
    ((194, 214), (399, 230)), ((306, 179), (650, 182)), ((426, 219), (899, 236)),
    ((202, 306), (390, 433)), ((241, 300), (485, 431)), ((278, 316), (586, 468)),
    ((332, 316), (721, 465)), ((368, 301), (829, 430)), ((408, 307), (924, 433)),
    ((214, 332), (409, 520)), ((243, 331), (502, 515)), ((273, 337), (570, 538)),
    ((339, 337), (731, 538)), ((369, 331), (800, 515)), ((399, 332), (904, 519)),
    ((306, 354), (650, 586)), ((306, 401), (652, 682)),
    ((282, 409), (597, 714)), ((329, 409), (711, 715)), ((307, 421), (656, 751)),
    ((171, 395), (351, 654)), ((439, 395), (973, 654)),
    ((189, 455), (387, 813)), ((425, 455), (930, 810)),
    ((257, 466), (538, 850)), ((306, 449), (652, 803)), ((354, 467), (779, 849)),
    ((306, 464), (654, 846)), ((306, 482), (654, 892)), ((306, 550), (655, 1047)),
    ((216, 506), (467, 969)), ((394, 506), (853, 968)),
)


def _rest_view(coords):
    points = np.asarray(coords, dtype=np.float64)
    return np.column_stack((.5 + points[:, 0] / .292, .5 - (points[:, 2] - 1.58) / .292))


def _kernel(a, b):
    distances = np.sum((a[:, None] - b[None, :]) ** 2, axis=2)
    return distances * np.log(distances + 1e-12)


def _affine(points):
    return np.column_stack((np.ones(len(points)), points))


def _smoothstep(a, b, values):
    t = np.clip((values - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def fit_portrait(coords):
    source, target = np.asarray(LANDMARKS, dtype=np.float64).transpose(1, 0, 2)
    source /= 612
    target /= 1280
    affine = _affine(source)
    radial = _kernel(source, source) + np.eye(len(source)) * .00002
    system = np.block([[radial, affine], [affine.T, np.zeros((3, 3))]])
    coeffs = np.linalg.solve(system, np.vstack((target, np.zeros((3, 2)))))
    points = _rest_view(coords)
    projected = _kernel(points, source) @ coeffs[:-3] + _affine(points) @ coeffs[-3:]
    x, y = projected.T
    portrait_edge = np.sqrt(((x - .510) / .241) ** 2 + ((y - .489) / .340) ** 2)
    # The frontal image must fade out across the temples, jaw and back of the head.
    mask = (1 - _smoothstep(.84, 1.09, portrait_edge))
    mask *= _smoothstep(.025, .078, -np.asarray(coords)[:, 1])
    mask *= _smoothstep(.105, .225, points[:, 1]) * (1 - _smoothstep(.86, .94, points[:, 1]))
    return np.column_stack((x, 1 - y)), mask


def sculpt_face(coords):
    x, y, z = np.asarray(coords, dtype=np.float64).T
    front = _smoothstep(.047, .092, -y)
    eyes = np.exp(-((abs(x) - .030) / .024) ** 2 - ((z - 1.567) / .019) ** 2)
    lips = np.exp(-(x / .030) ** 4 - ((z - 1.5045) / .012) ** 2)
    cheeks = np.exp(-((abs(x) - .049) / .021) ** 2 - ((z - 1.540) / .018) ** 2)
    jaw = np.exp(-((abs(x) - .046) / .023) ** 2 - ((z - 1.491) / .029) ** 2)
    bridge = np.exp(-(x / .019) ** 2 - ((z - 1.548) / .032) ** 2)
    for i, point in enumerate(coords):
        half = 1 if x[i] >= 0 else -1
        point.x += front[i] * (
            .32 * (x[i] - half * .030) * eyes[i]
            + half * (.0021 * cheeks[i] - .0032 * jaw[i])
            - .075 * x[i] * bridge[i]
        )
        point.y -= front[i] * (.0015 * lips[i] + .0013 * cheeks[i] + .0007 * bridge[i])
        point.z += front[i] * (.24 * (z[i] - 1.5045) * lips[i] + .0011 * cheeks[i])


def add_portrait(mesh, material, texture_path, projection):
    uv, weight = projection
    corners = np.empty(len(mesh.loops), dtype=np.int32)
    mesh.loops.foreach_get("vertex_index", corners)
    layer = mesh.uv_layers.new(name=PORTRAIT_UV)
    layer.data.foreach_set("uv", uv[corners].astype(np.float32).ravel())
    mesh.uv_layers.active_index = 0
    attr = mesh.attributes.new(PORTRAIT_WEIGHT, "FLOAT", "POINT")
    attr.data.foreach_set("value", weight.astype(np.float32))

    nodes, links = material.node_tree.nodes, material.node_tree.links
    skin = nodes["Principled BSDF"].inputs["Base Color"]
    face = nodes.new("ShaderNodeTexImage")
    face.label = "Портрет · проекция на лицо"
    face.image = bpy.data.images.load(str(texture_path), check_existing=True)
    face.extension = "CLIP"
    mapping = nodes.new("ShaderNodeUVMap")
    mapping.uv_map = PORTRAIT_UV
    links.new(mapping.outputs["UV"], face.inputs["Vector"])
    coverage = nodes.new("ShaderNodeAttribute")
    coverage.attribute_name = PORTRAIT_WEIGHT
    mix = nodes.new("ShaderNodeMixRGB")
    mix.label = "Плавный переход к основному тону кожи"
    mix.inputs[1].default_value = skin.default_value
    if skin.is_linked:
        links.new(skin.links[0].from_socket, mix.inputs[1])
    links.new(face.outputs["Color"], mix.inputs[2])
    links.new(coverage.outputs["Fac"], mix.inputs[0])
    links.new(mix.outputs[0], skin)


def eyelashes(model, body):
    """Anchor a tapered lash mesh at the upper edge of each eyelid."""
    bpy.context.view_layer.update()
    face = body.evaluated_get(bpy.context.evaluated_depsgraph_get())
    forward = Vector((0, 1, 0))
    vertices, polygons = [], []
    for side in (-1, 1):
        for strand in range(27):
            t = strand / 26
            x = side * (.0158 + .0301 * t)
            lid = None
            for step in range(40):
                z = 1.578 - step * .00040
                hit, point, _, _ = face.ray_cast(Vector((x, -1, z)), forward)
                if hit and point.y > -.1185:
                    break
                if hit:
                    lid = point
            else:
                continue
            if lid is None:
                continue
            lash_length = (.0015 + .0031 * np.sin(np.pi * t * .88)) * (1 - .18 * (strand % 3))
            root = lid + Vector((0, -.00058, -.00018))
            first = len(vertices)
            for row, u in enumerate((0, .38, .73, 1)):
                center = root + Vector((side * (t - .31) * lash_length * u ** 1.2,
                                        -1.05 * lash_length * u,
                                        lash_length * (.42 * u + .58 * u ** 2)))
                radius = .00026 * (1 - .94 * u)
                vertices.extend((
                    center + Vector((radius, 0, 0)),
                    center + Vector((0, radius, radius * .55)),
                    center + Vector((-radius, 0, 0)),
                    center + Vector((0, -radius, -radius * .55)),
                ))
                if row:
                    start = first + 4 * (row - 1)
                    for j in range(4):
                        k = (j + 1) % 4
                        polygons.append((start + j, start + k, start + k + 4, start + j + 4))
    material = model.material("Ресницы · тёмно-коричневые", (.028, .015, .012), .60)
    return model.mesh("Ресницы", vertices, polygons, material, [(0, 0)] * len(vertices), smooth=True)
