"""Blender modeling helpers for the kitchen."""

import math
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler, Vector


TAU = math.tau


class Kitchen:
    def __init__(self, photos):
        self.photos = {}
        for key, path in photos.items():
            image = bpy.data.images.load(str(path), check_existing=True)
            width, height = image.size
            rgba = np.empty(width * height * 4, dtype=np.float32)
            image.pixels.foreach_get(rgba)
            self.photos[key] = rgba.reshape(height, width, 4)[::-1].copy()
            bpy.data.images.remove(image)
        self.collections = {}
        self.meshes = []

    def in_collection(self, name):
        if name not in self.collections:
            collection = bpy.data.collections.new(name)
            bpy.context.scene.collection.children.link(collection)
            self.collections[name] = collection
        self.collection = self.collections[name]

    @staticmethod
    def image(name, pixels):
        height, width = pixels.shape[:2]
        result = bpy.data.images.new(name, width=width, height=height, alpha=True)
        result.colorspace_settings.name = "sRGB"
        result.pixels.foreach_set(np.ascontiguousarray(pixels[::-1], dtype=np.float32).ravel())
        result.update()
        result.pack()
        return result

    def sample(self, name, photo, corners, size):
        """Rectify the four measured corners of an intact material patch."""
        width, height = size
        x, y = np.meshgrid(np.linspace(0, 1, width), np.linspace(0, 1, height))
        p0, p1, p2, p3 = np.asarray(corners, dtype=np.float32)
        matrix = np.column_stack((p1 - p3, p2 - p3))
        g, h = np.linalg.solve(matrix, p0 - p1 - p2 + p3)
        numerator = p0 + x[..., None] * (p1 * (1 + g) - p0) + y[..., None] * (p2 * (1 + h) - p0)
        points = numerator / (1 + g * x + h * y)[..., None]
        source = self.photos[photo]
        px = np.clip(points[..., 0], 0, source.shape[1] - 1.001)
        py = np.clip(points[..., 1], 0, source.shape[0] - 1.001)
        ix, iy = px.astype(int), py.astype(int)
        u, v = (px - ix)[..., None], (py - iy)[..., None]
        top = source[iy, ix] * (1 - u) + source[iy, ix + 1] * u
        bottom = source[iy + 1, ix] * (1 - u) + source[iy + 1, ix + 1] * u
        return self.image(name, top * (1 - v) + bottom * v)

    @staticmethod
    def material(name, color, rough=.55, metal=0, texture=None, emit=0, bump=0):
        material = bpy.data.materials.new(name)
        material.use_nodes = True
        material.diffuse_color = (*color, 1)
        nodes, links = material.node_tree.nodes, material.node_tree.links
        principled = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
        principled.inputs["Base Color"].default_value = (*color, 1)
        principled.inputs["Roughness"].default_value = rough
        principled.inputs["Metallic"].default_value = metal
        if texture:
            tex = nodes.new("ShaderNodeTexImage")
            tex.image = texture
            links.new(tex.outputs["Color"], principled.inputs["Base Color"])
            if emit > 0:
                links.new(tex.outputs["Color"], principled.inputs["Emission Color"])
        elif emit > 0:
            principled.inputs["Emission Color"].default_value = (*color, 1)
        principled.inputs["Emission Strength"].default_value = emit
        if bump > 0:
            coords = nodes.new("ShaderNodeTexCoord")
            noise = nodes.new("ShaderNodeTexNoise")
            noise.inputs["Scale"].default_value = 185
            noise.inputs["Detail"].default_value = 2.2
            links.new(coords.outputs["Object"], noise.inputs["Vector"])
            normal = nodes.new("ShaderNodeBump")
            normal.inputs["Distance"].default_value = bump
            normal.inputs["Strength"].default_value = .25
            links.new(noise.outputs["Fac"], normal.inputs["Height"])
            links.new(normal.outputs["Normal"], principled.inputs["Normal"])
        return material

    def mesh(self, name, points, faces, mat, uv=None, smooth=False):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(points, [], faces)
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        self.collection.objects.link(obj)
        self.meshes.append(obj)
        mesh.materials.append(mat)
        if uv is not None:
            mapping = mesh.uv_layers.new(name="UVMap")
        for poly in mesh.polygons:
            poly.use_smooth = smooth
            if uv is not None:
                for loop in poly.loop_indices:
                    mapping.data[loop].uv = uv[mesh.loops[loop].vertex_index]
        return obj

    def box(self, name, at, size, mat, bevel=.006, rotation=None):
        verts = []
        for v in [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]:
            point = Vector([v[i] * size[i] / 2 for i in range(3)])
            if rotation:
                point.rotate(Euler(rotation))
            verts.append(point)
        pairs = [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
        obj = self.mesh(name, verts, pairs, mat)
        obj.location = at
        uv = obj.data.uv_layers.new(name="UVMap")
        for poly in obj.data.polygons:
            for corner, loop in enumerate(poly.loop_indices):
                uv.data[loop].uv = ((0,0),(1,0),(1,1),(0,1))[corner]
        if bevel:
            edge = obj.modifiers.new("Rounded edges", "BEVEL")
            edge.width = bevel
            edge.segments = 2
            edge.harden_normals = True
        return obj

    def pane(self, name, center, across, up, mat):
        center, across, up = map(Vector, (center, across, up))
        points = [center + u * across + v * up for u,v in
                  [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]]
        return self.mesh(name, points, [(0,1,2,3)], mat, [(0,0),(1,0),(1,1),(0,1)])

    def tube(self, name, points, radius, mat, sides=8):
        points = [Vector(p) for p in points]
        verts, faces = [], []
        for i, p in enumerate(points):
            axis = (points[min(i+1,len(points)-1)] - points[max(i-1,0)]).normalized()
            cross = axis.cross(Vector((0,0,1)))
            if cross.length_squared < .01:
                cross = axis.cross(Vector((0,1,0)))
            cross.normalize()
            up = axis.cross(cross).normalized()
            for j in range(sides):
                angle = TAU*j/sides
                verts.append(p + radius*(cross*math.cos(angle)+up*math.sin(angle)))
        for row in range(len(points)-1):
            first = row * sides
            faces.extend((first+j,first+(j+1)%sides,first+(j+1)%sides+sides,first+j+sides) for j in range(sides))
        faces.extend([tuple(reversed(range(sides))),tuple(range(len(verts)-sides,len(verts)))])
        return self.mesh(name, verts, faces, mat, smooth=True)

    def ring(self, name, at, radius, tube, mat, rotation=None, sides=20):
        transform = Euler(rotation).to_matrix() if rotation else None
        points = []
        for i in range(sides+1):
            angle = TAU*i/sides
            local = Vector((radius*math.cos(angle),radius*math.sin(angle),0))
            points.append(Vector(at)+(transform @ local if transform is not None else local))
        return self.tube(name, points, tube, mat, 6)

    def lathe(self, name, at, profile, mat, sides=28, rotation=None, scale=(1,1)):
        transform = Euler(rotation).to_matrix() if rotation else None
        points, uv, faces = [], [], []
        for n,(z,radius) in enumerate(profile):
            for i in range(sides):
                angle = TAU*i/sides
                local = Vector((radius*scale[0]*math.cos(angle),radius*scale[1]*math.sin(angle),z))
                points.append(Vector(at)+(transform @ local if transform is not None else local))
                uv.append((i/sides,n/(len(profile)-1)))
        for n in range(len(profile)-1):
            start=n*sides
            faces.extend((start+i,start+(i+1)%sides,start+(i+1)%sides+sides,start+i+sides) for i in range(sides))
        return self.mesh(name,points,faces,mat,uv,smooth=True)

    def egg(self, name, at, size, mat):
        profile=[(math.cos(math.pi*i/12)*size[2]/2,max(.0002,math.sin(math.pi*i/12))) for i in range(12,-1,-1)]
        return self.lathe(name,at,profile,mat,18,scale=(size[0]/2,size[1]/2))

    def curve(self, name, poles, radius, material):
        from mathutils.geometry import interpolate_bezier
        p = list(map(Vector, poles))
        pts = interpolate_bezier(p[0],p[1],p[2],p[3],15)
        return self.tube(name, pts, radius, material)


def patch(kitchen, name, photo, box, size=(256,256)):
    x0,y0,x1,y1=box
    return kitchen.sample(name,photo,[(x0,y0),(x1,y0),(x0,y1),(x1,y1)],size)
