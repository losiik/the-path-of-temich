"""Make a lightweight static copy of the game player for a Blender scale check."""

from functools import lru_cache
import json
import math
import mmap
import struct

import bpy
from mathutils import Matrix, Quaternion, Vector
import numpy as np


def add_temych(collection, path, texture, at):
    with path.open("rb") as file, mmap.mmap(file.fileno(), 0, access=mmap.ACCESS_READ) as data:
        length = struct.unpack_from("<I",data,12)[0]
        glb = json.loads(data[20:20+length])
        binary = 28+length

        def accessor(index):
            entry = glb["accessors"][index]
            view = glb["bufferViews"][entry["bufferView"]]
            dtype = np.dtype({5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[entry["componentType"]])
            count = {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[entry["type"]]
            offset = binary+view.get("byteOffset",0)+entry.get("byteOffset",0)
            return np.ndarray((entry["count"],count),dtype,buffer=data,offset=offset,
                              strides=(view.get("byteStride",count*dtype.itemsize),dtype.itemsize))

        object_id, source = next((i,n) for i,n in enumerate(glb["nodes"]) if "skin" in n)
        primitive = glb["meshes"][source["mesh"]]["primitives"][0]
        attrs = primitive["attributes"]
        points = accessor(attrs["POSITION"])
        grid = np.round(points/.006).astype(np.int32)+300
        keys = (grid[:,0]*701 + grid[:,1])*701 + grid[:,2]
        _, representatives, mapping = np.unique(keys,return_index=True,return_inverse=True)
        faces = accessor(primitive["indices"]).reshape(-1,3)
        indices = mapping[faces].astype(np.int32)
        valid = ((indices[:,0]!=indices[:,1]) & (indices[:,1]!=indices[:,2]) & (indices[:,2]!=indices[:,0]))
        indices = indices[valid]
        _, kept = np.unique(np.sort(indices,axis=1),axis=0,return_index=True)
        uvs = accessor(attrs["TEXCOORD_0"])[faces[valid][kept]].reshape(-1,2)
        positions = points[representatives]
        joints = accessor(attrs["JOINTS_0"])[representatives]
        weights = accessor(attrs["WEIGHTS_0"])[representatives].astype(np.float32)
        weights /= np.maximum(weights.sum(axis=1,keepdims=True),1e-8)
        skin = glb["skins"][source["skin"]]
        idle = next(animation for animation in glb["animations"] if animation["name"] == "Idle-loop")
        transforms = {}
        for channel in idle["channels"]:
            sampler = idle["samplers"][channel["sampler"]]
            target = channel["target"]
            index = 1 if sampler.get("interpolation") == "CUBICSPLINE" else 0
            sample = accessor(sampler["output"])[index].tolist()
            transforms.setdefault(target["node"],{})[target["path"]] = sample
        parents = {child:i for i,parent in enumerate(glb["nodes"]) for child in parent.get("children",[])}

        @lru_cache(maxsize=None)
        def world(node_id):
            source_node = glb["nodes"][node_id]
            props = source_node | transforms.get(node_id,{})
            if "matrix" in props:
                local = Matrix(np.array(props["matrix"]).reshape(4,4).T)
            else:
                x,y,z,w = props.get("rotation",(0,0,0,1))
                local = Matrix.LocRotScale(Vector(props.get("translation",(0,0,0))),
                           Quaternion((w,x,y,z)),Vector(props.get("scale",(1,1,1))))
            return world(parents[node_id]) @ local if node_id in parents else local

        bind = accessor(skin["inverseBindMatrices"])
        model_inverse = world(object_id).inverted()
        joint_matrices = np.array([model_inverse @ world(joint) @ Matrix(bind[i].reshape(4,4).T)
                                   for i,joint in enumerate(skin["joints"])],dtype=np.float32)
        homogeneous = np.column_stack((positions,np.ones(len(positions),dtype=np.float32)))
        posed = np.zeros_like(positions)
        for weight in range(4):
            matrices = joint_matrices[joints[:,weight],:3]
            posed += np.einsum("nij,nj->ni",matrices,homogeneous)*weights[:,weight,None]
        del points, faces, bind

    geometry = posed[:,(0,2,1)]*np.array((1,-1,1),dtype=np.float32)*1.68
    geometry[:,2] -= geometry[:,2].min()
    mesh = bpy.data.meshes.new("Точная копия пропорций игровой модели Темыча")
    mesh.from_pydata(geometry.tolist(),[],indices[kept].tolist(),shade_flat=False)
    layer = mesh.uv_layers.new(name="UVMap")
    uvs[:,1] = 1-uvs[:,1]
    layer.data.foreach_set("uv",uvs.ravel())
    mesh.update()
    material = bpy.data.materials.new("Одежда и лицо Темыча")
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .58
    image = material.node_tree.nodes.new("ShaderNodeTexImage")
    image.image = bpy.data.images.load(str(texture),check_existing=True)
    material.node_tree.links.new(image.outputs["Color"],shader.inputs["Base Color"])
    mesh.materials.append(material)
    obj = bpy.data.objects.new("Темыч · игровая модель в натуральном масштабе",mesh)
    collection.objects.link(obj)
    obj.location = at
    obj.rotation_euler.z = -math.pi/2
    obj["Масштаб Model в Godot"] = 1.68
