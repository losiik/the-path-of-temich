"""Bind Gloria's original scan to the stage rig in Blender."""

import argparse
from collections import defaultdict
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt
from mathutils.kdtree import KDTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bind_fbx_dance import animate_fit, fit_stage_floor, load_motion
from replace_dancer import make_rig


TWO_SIDES = (("R", -1), ("L", 1))
ARM_HEIGHTS = (.63, .68, .71, .74, .77, .80, .83, .86, .89, .92, .95, .98, 1.01, 1.04, 1.07, 1.10, 1.13, 1.17, 1.25, 1.34)
ARM_INNER_X = {
    "R": (.202, .164, .164, .174, .184, .181, .182, .182, .176, .170, .161, .154, .148, .139, .136, .137, .139, .139, .128, .125),
    "L": (.150, .157, .174, .178, .185, .181, .177, .174, .169, .164, .158, .150, .142, .127, .122, .119, .120, .121, .119, .118),
}
SPINE = ("pelvis", "spine01", "spine02", "spine03", "neck02", "head")


def smooth(value):
    t = np.clip(value, 0, 1)
    return t * t * (3 - 2 * t)


def transition(value, start, end):
    return smooth((value - start) / (end - start))


def arm_boundary(y, z, side):
    x = np.interp(z, ARM_HEIGHTS, ARM_INNER_X[side])
    # The sides of the chest extend forward of the resting arms.
    front = .12 * transition(-y, .046, .105)
    back = .09 * transition(y, .077, .105)
    return x + front + back


def leg_boundary(x, y, z):
    ankle = x + .023
    shin = x + (y - np.interp(z, (.20, .43, .60, .75, .88), (.075, -.002, -.04, -.04, -.025))) * .56 - .010
    blend = transition(z, .15, .235)
    return ankle * (1 - blend) + shin * blend


def source_mesh(path, collection):
    with bpy.data.libraries.load(str(path)) as (source, imported):
        imported.objects = [name for name in source.objects if name == "Gloria.001"]
    model, = imported.objects
    collection.objects.link(model)
    model.matrix_world = Matrix.Identity(4)
    low = min(v.co.z for v in model.data.vertices)
    high = max(v.co.z for v in model.data.vertices)
    model.data.transform(Matrix.Scale(1.68 / (high - low), 4) @ Matrix.Translation(Vector((0, 0, -low))))
    bpy.ops.object.select_all(action="DESELECT")
    model.select_set(True)
    bpy.context.view_layer.objects.active = model
    # Keep the original triangulation through the repairs and skinning.
    return model


def coordinates(vertices):
    values = np.empty(3 * len(vertices), dtype=np.float32)
    vertices.foreach_get("co", values)
    return values.reshape(-1, 3)


def mesh_triangles(mesh):
    mesh.calc_loop_triangles()
    count = len(mesh.loop_triangles)
    vertices = np.empty(3 * count, dtype=np.int32)
    loops = np.empty_like(vertices)
    mesh.loop_triangles.foreach_get("vertices", vertices)
    mesh.loop_triangles.foreach_get("loops", loops)
    return vertices.reshape(-1, 3), loops.reshape(-1, 3)


def mesh_uv(mesh):
    values = np.empty(2 * len(mesh.loops), dtype=np.float32)
    mesh.uv_layers.active.uv.foreach_get("vector", values)
    return values.reshape(-1, 2)


def triangle_span(points):
    return np.linalg.norm(points - points[:, (1, 2, 0)], axis=2).max(axis=1)


def repair_uvs(mesh, reference):
    """Use a single nearby skin chart for each newly reconstructed face."""
    source_xyz = coordinates(reference.vertices)
    source_xyz[:, 2] -= source_xyz[:, 2].min()
    source_xyz *= 1.68 / source_xyz[:, 2].max()
    source_faces, source_loops = mesh_triangles(reference)
    source_uv = mesh_uv(reference)[source_loops]
    source_span = triangle_span(source_uv)
    valid_span = max(.009, float(np.quantile(source_span, .99999)) * 1.25)

    xyz = coordinates(mesh.vertices)
    x, y, z = xyz.T
    faces, loops = mesh_triangles(mesh)
    uvs = mesh_uv(mesh)
    mesh_span = triangle_span(uvs[loops])
    poly_ids = np.empty(len(faces), dtype=np.int32)
    mesh.loop_triangles.foreach_get("polygon_index", poly_ids)
    tagged_faces = np.zeros(len(mesh.polygons), dtype=np.int32)
    tag = mesh.attributes.get("Gloria reconstructed surface")
    if tag:
        tag.data.foreach_get("value", tagged_faces)
    for chart, (label, distance, region, donor_region) in enumerate((
        ("right side", -x - arm_boundary(y, z, "R"), (z > .626) & (z < 1.166),
         (source_xyz[:, 0] < -.105) & (source_xyz[:, 2] > .60) & (source_xyz[:, 2] < 1.18)),
        ("left side", x - arm_boundary(y, z, "L"), (z > .626) & (z < 1.166),
         (source_xyz[:, 0] > .105) & (source_xyz[:, 2] > .60) & (source_xyz[:, 2] < 1.18)),
        ("feet", leg_boundary(x, y, z), z < .177, source_xyz[:, 2] < .20),
    ), 1):
        inside = region[faces].all(axis=1)
        tight = (abs(distance[faces]) < .000045).all(axis=1)
        # A curved cap can move away from the original split plane after
        # triangulation, so allow a wider neighborhood for atlas jumps.
        local = (abs(distance[faces]) < .035).all(axis=1)
        wrong_chart = inside & ((local & (mesh_span > valid_span)) | tight)
        repair = np.unique(np.r_[poly_ids[wrong_chart], np.flatnonzero(tagged_faces == chart)])
        if not len(repair):
            continue

        donors = np.flatnonzero(donor_region[source_faces].all(axis=1)
                                & (source_span > .00008) & (source_span < valid_span))
        source_points = source_xyz[source_faces[donors]]
        centers = source_points.mean(axis=1)
        donor_uv = source_uv[donors]
        tree = KDTree(len(donors))
        for index, center in enumerate(centers):
            tree.insert(center, index)
        tree.balance()

        for poly_id in repair:
            polygon = mesh.polygons[int(poly_id)]
            points = xyz[list(polygon.vertices)]
            center = points.mean(axis=0)
            _, donor, _ = tree.find(center)
            # Bound all corners to one source triangle's UV interior. No face
            # can interpolate across a separate chart elsewhere in the atlas.
            a, b, c = source_points[donor]
            basis = np.stack((b - a, c - a), axis=1)
            st = np.linalg.lstsq(basis, (points - center).T, rcond=None)[0].T
            barycentric = np.column_stack((-st.sum(axis=1), st))
            amount = min(1, .285 / max(.285, -barycentric.min()))
            uvs[list(polygon.loop_indices)] = (1 / 3 + amount * barycentric) @ donor_uv[donor]
        print(f"Reconstructed skin UVs, {label}: {len(repair)} faces", flush=True)
    mesh.uv_layers.active.uv.foreach_set("vector", uvs.reshape(-1))
    mesh.update()


def close_cuts(geometry, cuts, axis):
    if not cuts:
        return
    bmesh.ops.split_edges(geometry, edges=cuts)
    cut_verts = {vertex for edge in cuts if edge.is_valid for vertex in edge.verts}
    # Both copies of a cut have the same endpoints before being posed.
    points = {tuple(round(coord, 6) for coord in vertex.co) for vertex in cut_verts}
    borders = [edge for edge in geometry.edges if edge.is_boundary
               and all(tuple(round(coord, 6) for coord in vertex.co) in points for vertex in edge.verts)]
    if not borders:
        return
    faces = bmesh.ops.holes_fill(geometry, edges=borders)["faces"]
    faces = {face for face in faces if face.is_valid}
    uv = geometry.loops.layers.uv.active
    for face in faces:
        face.smooth = True
        for loop in face.loops:
            source = next((other for other in loop.vert.link_loops if other.face not in faces), None)
            if source is not None:
                loop[uv].uv = source[uv].uv
    areas = [face.calc_area() for face in faces]
    bmesh.ops.triangulate(geometry, faces=list(faces), ngon_method="BEAUTY")
    print(f"{axis}: {len(cuts)} cut edges; {len(faces)} enclosed areas, largest {max(areas, default=0):.6f} m²", flush=True)


def isolate_contacts(geometry, kind, low, high, field, role, value):
    # Flatten the curved separation surface into x=0 for one local cut.
    nodes = list(geometry.verts)
    xyz = np.array([vertex.co[:] for vertex in nodes])
    x, y, z = xyz.T
    distances = field(x, y, z)
    for vertex, distance in zip(nodes, distances):
        vertex.co.x = distance
    limit = .04
    candidates = [face for face in geometry.faces
                  if all(low <= v.co.z <= high for v in face.verts)
                  and all(abs(v.co.x) < limit for v in face.verts)]
    edges = {edge for face in candidates for edge in face.edges}
    vertices = {vertex for face in candidates for vertex in face.verts}
    cut = bmesh.ops.bisect_plane(geometry, geom=[*vertices, *edges, *candidates], dist=.000003,
                                 plane_co=(0, 0, 0), plane_no=(1, 0, 0))["geom_cut"]
    cuts = [edge for edge in cut if isinstance(edge, bmesh.types.BMEdge) and len(edge.link_faces) == 2]
    close_cuts(geometry, cuts, kind)
    for vertex in geometry.verts:
        if not low <= vertex.co.z <= high:
            continue
        distance = vertex.co.x
        if abs(distance) < .000005:
            neighbor = max((other.co.x for face in vertex.link_faces for other in face.verts), key=abs, default=0.)
            distance = neighbor
        if distance > 0:
            vertex[role] = value
    # Restore the original coordinates exactly. Invert the transform only for
    # the new boundary vertices introduced by the local operation.
    original = set(nodes)
    for vertex, position in zip(nodes, xyz):
        if vertex.is_valid:
            vertex.co = position
    added = [vertex for vertex in geometry.verts if vertex not in original]
    if added:
        a = np.array([vertex.co[:] for vertex in added])
        slope = field(np.ones(len(a)), a[:, 1], a[:, 2]) - field(np.zeros(len(a)), a[:, 1], a[:, 2])
        intercept = field(np.zeros(len(a)), a[:, 1], a[:, 2])
        for vertex, px in zip(added, (a[:, 0] - intercept) / slope):
            vertex.co.x = px


def repair_body(model):
    geometry = bmesh.new()
    geometry.from_mesh(model.data)
    print(f"Source: {len(geometry.verts)} vertices, {len(geometry.faces)} faces", flush=True)
    boundary = {vertex for edge in geometry.edges if edge.is_boundary for vertex in edge.verts}
    # Weld identical positions from adjacent UV charts, retaining per-corner UVs.
    bmesh.ops.remove_doubles(geometry, verts=list(boundary), dist=.000013)
    arm = geometry.verts.layers.int.new("Gloria arm side")
    toe = geometry.verts.layers.int.new("Gloria foot side")
    for side, sign in TWO_SIDES:
        isolate_contacts(geometry, side + " arm", .628, 1.164,
                         lambda x, y, z: sign * x - arm_boundary(y, z, side), arm, sign)
    isolate_contacts(geometry, "Feet", -.001, .173, leg_boundary, toe, 1)
    geometry.normal_update()
    geometry.to_mesh(model.data)
    geometry.free()
    model.data.validate(clean_customdata=False)
    model.data.update()


def border_rings(edges):
    links = defaultdict(list)
    for edge in edges:
        a, b = edge.verts
        links[a].append(b)
        links[b].append(a)
    if any(len(neighbors) != 2 for neighbors in links.values()):
        return []
    pending = set(links)
    rings = []
    while pending:
        start = min(pending, key=lambda vertex: vertex.index)
        ring = [start]
        previous, current = start, links[start][0]
        while current != start:
            ring.append(current)
            first, second = links[current]
            previous, current = current, second if first == previous else first
        pending.difference_update(ring)
        rings.append(ring)
    return rings


def inside_rings(points, rings):
    y, z = points.T
    inside = np.zeros(len(points), dtype=bool)
    for ring in rings:
        tail = np.roll(ring, -1, axis=0)
        for (y0, z0), (y1, z1) in zip(ring, tail):
            if z1 != z0:
                crossing = y0 + (y1 - y0) * (z - z0) / (z1 - z0)
                inside ^= ((z0 > z) != (z1 > z)) & (y < crossing)
    return inside


def rebuild_cap(geometry, faces, field, role, limb, tag, chart):
    edges = {edge for face in faces for edge in face.edges}
    border = {edge for edge in edges if sum(face in faces for face in edge.link_faces) == 1}
    rings = border_rings(border)
    if not rings:
        return False

    original = [vertex for ring in rings for vertex in ring]
    index = {vertex: i for i, vertex in enumerate(original)}
    contour = [np.array([vertex.co.yz[:] for vertex in ring]) for ring in rings]
    vertices = np.concatenate(contour)
    lo, hi = vertices.min(axis=0), vertices.max(axis=0)
    spacing = .004
    grid = np.stack(np.meshgrid(np.arange(lo[0] + spacing / 2, hi[0], spacing),
                                np.arange(lo[1] + spacing / 2, hi[1], spacing)), -1).reshape(-1, 2)
    if len(grid):
        grid = grid[inside_rings(grid, contour)]
    constraint = [tuple(index[vertex] for vertex in edge.verts) for edge in border]
    pts, _, tris, origin, _, _ = delaunay_2d_cdt(
        [Vector(point) for point in np.vstack((vertices, grid))], constraint, [], 0, 1e-8,
    )
    pts = np.array([point[:] for point in pts])
    tris = np.array(tris, dtype=np.int32)
    if not tris.size:
        return False
    tris = tris[inside_rings(pts[tris].mean(axis=1), contour)]
    lookup = {int(source): i for i, inputs in enumerate(origin) for source in inputs
              if source < len(original)}
    connectivity = defaultdict(int)
    for face in tris:
        for i, j in zip(face, np.roll(face, -1)):
            connectivity[tuple(sorted((int(i), int(j))))] += 1
    if len(set(lookup.values())) != len(original) or any(
        connectivity[tuple(sorted((lookup[a], lookup[b])))] != 1 for a, b in constraint
    ):
        return False

    beside = {v for edge in border for f in edge.link_faces if f not in faces
              for v in f.verts if v not in index}
    if not beside:
        return False
    sample = np.array([vertex.co[:] for vertex in beside])
    side = np.median(field(*sample.T)) > 0
    orientation = sum(face.normal.x * face.calc_area() for face in faces)
    reference = next(iter(faces))
    material = reference.material_index
    for vertex in original:
        vertex[role] = limb if side else 0
    tree = KDTree(len(original))
    for i, vertex in enumerate(original):
        tree.insert(Vector((0, vertex.co.y, vertex.co.z)), i)
    tree.balance()

    nodes = {index: original[source] for source, index in lookup.items()}
    y, z = pts.T
    intercept = field(np.zeros(len(y)), y, z)
    slope = field(np.ones(len(y)), y, z) - intercept
    direction = np.sign(orientation)
    needed = set(tris.ravel())
    for i in sorted(needed - nodes.keys()):
        _, _, inset = tree.find(Vector((0, y[i], z[i])))
        x = -intercept[i] / slope[i] + direction * min(.008, .35 * inset)
        vertex = geometry.verts.new((x, y[i], z[i]))
        vertex[role] = limb if side else 0
        nodes[i] = vertex

    disposable = {vertex for face in faces for vertex in face.verts if vertex not in index
                  and all(other in faces for other in vertex.link_faces)}
    bmesh.ops.delete(geometry, geom=list(faces), context="FACES_ONLY")
    if disposable:
        bmesh.ops.delete(geometry, geom=[v for v in disposable if v.is_valid], context="VERTS")
    for edge in edges - border:
        if edge.is_valid and not edge.link_faces:
            geometry.edges.remove(edge)
    for tri in tris:
        order = tri if orientation > 0 else tri[::-1]
        face = geometry.faces.new([nodes[i] for i in order])
        face[tag] = chart
        face.material_index = material
        face.smooth = True
    return True


def refine_contact_surfaces(model):
    mesh = model.data
    geometry = bmesh.new()
    geometry.from_mesh(mesh)
    geometry.verts.index_update()
    originals = list(geometry.verts)
    x, y, z = np.array([vertex.co[:] for vertex in originals]).T
    arm = geometry.verts.layers.int["Gloria arm side"]
    foot = geometry.verts.layers.int["Gloria foot side"]
    tag = geometry.faces.layers.int.new("Gloria reconstructed surface")
    contacts = [
        (lambda x, y, z: -x - arm_boundary(y, z, "R"), (z > .628) & (z < 1.164), arm, -1),
        (lambda x, y, z: x - arm_boundary(y, z, "L"), (z > .628) & (z < 1.164), arm, 1),
        (leg_boundary, z < .173, foot, 1),
    ]
    for chart, (field, region, role, limb) in enumerate(contacts, 1):
        selected = np.flatnonzero(region & (abs(field(x, y, z)) < .00008))
        seam = {originals[i] for i in selected if originals[i].is_valid}
        pending = {face for vertex in seam for face in vertex.link_faces if all(v in seam for v in face.verts)}
        rebuilt, kept = 0, 0
        while pending:
            start = pending.pop()
            if not start.is_valid:
                continue
            faces = {start}
            queue = [start]
            while queue:
                for edge in queue.pop().edges:
                    for face in edge.link_faces:
                        if face in pending:
                            pending.remove(face)
                            faces.add(face)
                            queue.append(face)
            if sum(face.calc_area() for face in faces) < .000025:
                continue
            if rebuild_cap(geometry, faces, field, role, limb, tag, chart):
                rebuilt += 1
            else:
                kept += 1
        print(f"Contact {chart}: remeshed {rebuilt}, irregular rims {kept}", flush=True)
    geometry.normal_update()
    geometry.to_mesh(mesh)
    geometry.free()
    mesh.validate(clean_customdata=False)
    mesh.update()


def fit_joints(rig):
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for side, elbow, knee, ankle in (
        ("R", (-.178, .032, 1.087), (-.049, -.076, .442), (-.054, .095, .140)),
        ("L", (.161, .022, 1.084), (.067, .055, .439), (.029, .113, .137)),
    ):
        bones = rig.data.edit_bones
        for upper, lower, where in (("upperarm01", "lowerarm01", elbow),
                                    ("upperleg01", "lowerleg01", knee),
                                    ("lowerleg01", "foot", ankle)):
            first = bones[f"{upper}.{side}"]
            second = bones[f"{lower}.{side}"]
            if lower == "foot":
                second.tail += Vector(where) - second.head
            first.tail = second.head = where
    bpy.ops.object.mode_set(mode="OBJECT")


def relax_transitions(mesh, v, values, editable, passes):
    edges = np.empty(2 * len(mesh.edges), dtype=np.int32)
    mesh.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)
    edges = edges[editable[edges].any(axis=1)]
    # Work only on the seam neighborhood. Averaging over the edges retains
    # separate weights where the resting surfaces lie close without touching.
    used = np.unique(edges)
    a, b = np.searchsorted(used, edges).T
    distance = np.linalg.norm(v[used[a]] - v[used[b]], axis=1)
    importance = 1 / np.maximum(distance, .0003)
    degree = (np.bincount(a, importance, minlength=len(used))
              + np.bincount(b, importance, minlength=len(used)))
    moving = editable[used]
    local = values[used].copy()
    for _ in range(passes):
        neighbors = (np.bincount(a, local[b] * importance, minlength=len(used))
                     + np.bincount(b, local[a] * importance, minlength=len(used)))
        local[moving] = .25 * local[moving] + .75 * neighbors[moving] / degree[moving]
    values[used] = local
    return values


def lower_leg_membership(mesh, z, left):
    edges = np.empty(2 * len(mesh.edges), dtype=np.int32)
    mesh.edges.foreach_get("vertices", edges)
    edges = edges.reshape(-1, 2)
    a, b = edges[(z[edges] < .65).all(axis=1)].T
    labels = np.arange(len(z), dtype=np.int32)
    while True:
        old_a, old_b = labels[a], labels[b]
        linked = old_a != old_b
        if not linked.any():
            break
        np.minimum.at(labels, np.maximum(old_a[linked], old_b[linked]), np.minimum(old_a[linked], old_b[linked]))
        while not np.array_equal(labels, labels[labels]):
            labels = labels[labels]
    population = np.bincount(labels, minlength=len(z))
    share = np.bincount(labels, left, minlength=len(z)) / np.maximum(population, 1)
    reliable = (population[labels] > 120) & (abs(share[labels] - .5) > .27)
    blend = reliable * (1 - transition(z, .592, .648))
    return left * (1 - blend) + (share[labels] > .5) * blend


def add_weight_group(model, name, values):
    values = np.round(values * 1000).astype(np.int16)
    used = np.flatnonzero(values)
    if not len(used):
        return
    group = model.vertex_groups.new(name=name)
    batches = defaultdict(list)
    for index, strength in zip(used.tolist(), values[used].tolist()):
        batches[strength].append(index)
    for strength, indices in batches.items():
        group.add(indices, strength / 1000, "REPLACE")


def bind_weights(model, rig):
    v = coordinates(model.data.vertices)
    x, y, z = v.T
    attributes = model.data.attributes
    names = [bone.name for bone in rig.data.bones]
    weights = np.zeros((len(v), len(names)), dtype=np.float32)
    arms = np.empty(len(v), dtype=np.int32)
    feet = np.empty(len(v), dtype=np.int32)
    attributes["Gloria arm side"].data.foreach_get("value", arms)
    attributes["Gloria foot side"].data.foreach_get("value", feet)

    def assign(chain, strength, transitions):
        remaining = np.ones(len(v))
        for index, name in enumerate(chain):
            next_weight = transitions[index] if index < len(transitions) else 0
            weights[:, names.index(name)] = (remaining - next_weight) * strength
            remaining = next_weight

    def above_joint(name, width):
        bone = rig.data.bones[name]
        direction = np.array(bone.head_local - bone.tail_local)
        direction /= np.linalg.norm(direction)
        distance = (v - np.array(bone.head_local)) @ direction
        return 1 - transition(distance, -width, width)

    arm_amount = np.zeros(len(v))
    for side, sign in TWO_SIDES:
        axis = sign * x - arm_boundary(y, z, side)
        upper = transition(axis, -.031, .022) * (1 - transition(z, 1.28, 1.38))
        upper *= 1 - transition(y, .07, .107)
        blend = transition(z, 1.067, 1.153)
        attached = (arms == sign) * (1 - blend) + upper * blend
        rest_seam = (z > .65) & (z < 1.36) & (abs(axis) < .027)
        relax_transitions(model.data, v, attached, rest_seam, 48)
        arm_amount += attached
        elbow = above_joint("lowerarm01." + side, .044)
        wrist = np.minimum(elbow, above_joint("wrist." + side, .046))
        assign([name + "." + side for name in ("upperarm01", "lowerarm01", "wrist")], attached, (elbow, wrist))

    legs = (1 - arm_amount) * (1 - transition(z, .706, .890))
    leg_field = leg_boundary(x, y, z)
    sole_blend = transition(z, .152, .173)
    width = .009 + .039 * transition(z, .63, .76)
    left = (feet == 1) * (1 - sole_blend) + transition(leg_field, -width, width) * sole_blend
    relax_transitions(model.data, v, left, (z < .85) & (abs(leg_field) < .041), 32)
    left = lower_leg_membership(model.data, z, left)
    for side, share in (("L", left), ("R", 1 - left)):
        knee = above_joint("lowerleg01." + side, .068)
        hinge = rig.data.bones["foot." + side].head_local
        above_sole = z - .32 * np.maximum(hinge.y - y, 0)
        ankle = np.minimum(knee, 1 - transition(above_sole, hinge.z - .026, hinge.z + .052))
        assign([name + "." + side for name in ("upperleg01", "lowerleg01", "foot")], legs * share, (knee, ankle))

    hair = transition(y, .052, .102) * transition(z, 1.24, 1.37)
    spine = [hair + (1 - hair) * transition(z, a, b) for a, b in
             ((.867, .995), (1.001, 1.145), (1.147, 1.285), (1.315, 1.420), (1.390, 1.475))]
    assign(SPINE, 1 - arm_amount - legs, spine)

    for index, name in enumerate(names):
        add_weight_group(model, name, weights[:, index])
    model.parent = rig
    modifier = model.modifiers.new("Деформация тела", "ARMATURE")
    modifier.object = rig

    # Preserve limb volume where a vertex follows a single limb. At the shared
    # pelvis and shoulder transitions, the linear blend avoids quaternion flips.
    volume = transition(arm_amount, .98, 1.) * (1 - transition(z, 1.108, 1.149))
    volume += transition(abs(left - .5), .488, .5) * (1 - transition(z, .63, .70)) * (1 - arm_amount)
    group_name = "Объём рук и ног"
    add_weight_group(model, group_name, volume)
    preserve = model.modifiers.new("Сохранение объёма рук и ног", "ARMATURE")
    preserve.object = rig
    preserve.vertex_group = group_name
    preserve.use_multi_modifier = True
    preserve.use_deform_preserve_volume = True


def build(static_scene, motion_file, output):
    scene = bpy.context.scene
    old = next(child for child in scene.collection.children if child.name.startswith("12"))
    collection = bpy.data.collections.new("12 · Глория у шеста")
    scene.collection.children.link(collection)
    model = source_mesh(static_scene, collection)
    for obj in list(old.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(old)
    model.name = "Gloria"
    reference = model.data.copy()
    repair_body(model)
    refine_contact_surfaces(model)
    repair_uvs(model.data, reference)
    bpy.data.meshes.remove(reference)
    rig = make_rig(collection)
    rig.name = "Gloria · Rig"
    fit_joints(rig)
    bind_weights(model, rig)
    original, samples = load_motion(motion_file)
    animate_fit(rig, original, samples)
    fit_stage_floor(rig, model)
    scene.frame_set(39)
    bpy.ops.object.select_all(action="DESELECT")
    model.select_set(True)
    bpy.context.view_layer.objects.active = model
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(output), compress=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("static_scene", type=Path)
    parser.add_argument("motion", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    build(args.static_scene, args.motion, args.output)
