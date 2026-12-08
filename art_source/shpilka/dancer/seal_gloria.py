"""Stitch the scan's UV borders and seal the inner surfaces of moving limbs."""

from collections import defaultdict
from statistics import median

import bmesh
import bpy
import numpy as np


def stitch(geometry, arm, leg, distance):
    borders = defaultdict(set)
    for edge in geometry.edges:
        if edge.is_boundary:
            for vertex in edge.verts:
                # Preserve actual limb separation in the lower body.
                side = vertex[leg] if vertex.co.z < .756 else 0
                borders[(vertex[arm],side)].add(vertex)
    for vertices in borders.values():
        bmesh.ops.remove_doubles(geometry,verts=list(vertices),dist=distance)


def skin_material(mesh, geometry, caps):
    shader = next(node for node in mesh.materials[0].node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    color = shader.inputs["Base Color"]
    texture = color.links[0].from_node.image
    width,height = texture.size
    pixels = np.empty(width*height*4,dtype=np.float32)
    texture.pixels.foreach_get(pixels)
    uv = geometry.loops.layers.uv.active
    samples = []
    for cap in caps:
        for loop in list(cap.loops)[::8]:
            neighbor = next((other for other in loop.vert.link_loops if other.face not in caps),None)
            if neighbor is None:
                continue
            u,v = neighbor[uv].uv
            x = min(width-1,max(0,int(u*width)))
            y = min(height-1,max(0,int(v*height)))
            offset = 4*(y*width+x)
            rgb = pixels[offset:offset+3]
            if max(rgb) > .09:
                samples.append(rgb)
    material = bpy.data.materials.new("Глория · внутренние швы")
    material.use_nodes = True
    if samples:
        linear = []
        for channel in zip(*samples):
            c = float(median(channel))
            linear.append(c/12.92 if c <= .04045 else ((c+.055)/1.055)**2.4)
        material.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*linear,1)
    material.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .58
    mesh.materials.append(material)
    return len(mesh.materials)-1


def seal_contact_mesh(mesh):
    geometry = bmesh.new()
    geometry.from_mesh(mesh)
    arm = geometry.verts.layers.int["arm_side"]
    leg = geometry.verts.layers.int["leg_side"]
    original_borders = sum(edge.is_boundary for edge in geometry.edges)
    stitch(geometry,arm,leg,.00006)
    stitch(geometry,arm,leg,.00042)
    border = [edge for edge in geometry.edges if edge.is_boundary]
    caps = bmesh.ops.holes_fill(geometry,edges=border)["faces"]

    # The long caps are seen only from inside the armpits and leg contacts.
    # Their skin-colored material avoids stretching UVs across the cut.
    interior = {face for face in caps if face.is_valid and face.calc_area() > .00035}
    patches = [face for face in caps if face.is_valid and face not in interior]
    bmesh.ops.face_attribute_fill(geometry,faces=patches,use_data=True,use_normals=False)
    interior = {face for face in interior if face.is_valid}
    if interior:
        material = skin_material(mesh,geometry,interior)
        for face in interior:
            face.material_index = material
            face.smooth = True
        bmesh.ops.triangulate(geometry,faces=list(interior),ngon_method="BEAUTY")
        for _ in range(2):
            spans = [
                edge for edge in geometry.edges
                if edge.calc_length() > .037 and len(edge.link_faces) == 2
                and all(face.material_index == material for face in edge.link_faces)
            ]
            bmesh.ops.subdivide_edges(geometry,edges=spans,cuts=1,use_grid_fill=True)
    bmesh.ops.recalc_face_normals(geometry,faces=list(geometry.faces))
    rest_borders = sum(edge.is_boundary for edge in geometry.edges)
    geometry.to_mesh(mesh)
    geometry.free()
    mesh.validate(clean_customdata=False)
    mesh.update()
    print(f"Sealed Gloria mesh: {original_borders} → {rest_borders} boundary edges",flush=True)
