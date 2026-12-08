"""Export the animated dancer and her baked materials for Godot."""

import argparse
from array import array
from pathlib import Path
import sys

import bpy


def select(scene, objects, active):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    scene.view_layers[0].objects.active = active


def finish_material(material, image, roughness):
    nodes, links = material.node_tree.nodes, material.node_tree.links
    nodes.clear()
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.inputs["Roughness"].default_value = roughness
    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    links.new(shader.outputs[0], output.inputs["Surface"])


def bake_body(scene, body):
    material = body.data.materials[0]
    nodes, links = material.node_tree.nodes, material.node_tree.links
    output = nodes.get("Material Output")
    skin_mix = output.inputs["Surface"].links[0].from_node
    color = nodes.new("ShaderNodeMixRGB")
    links.new(skin_mix.inputs[0].links[0].from_socket, color.inputs[0])
    for index in (1, 2):
        source = skin_mix.inputs[index].links[0].from_node.inputs["Base Color"]
        if source.is_linked:
            links.new(source.links[0].from_socket, color.inputs[index])
        else:
            color.inputs[index].default_value = source.default_value
    emission = nodes.new("ShaderNodeEmission")
    links.new(color.outputs[0], emission.inputs[0])
    links.new(emission.outputs[0], output.inputs["Surface"])
    image = bpy.data.images.new("Dancer skin and swimwear", 2048, 2048, alpha=False)
    target = nodes.new("ShaderNodeTexImage")
    target.image = image
    nodes.active = target
    body.data.uv_layers.active_index = 0
    body.data.uv_layers[0].active_render = True
    select(scene, [body], body)
    bpy.ops.object.bake(type="EMIT", margin=8)
    image.pack()
    finish_material(material, image, .48)


def bake_hair(material):
    ramp = next(node.color_ramp for node in material.node_tree.nodes if node.type == "VALTORGB")
    image = bpy.data.images.new("Dancer hair gradient", 8, 256, alpha=False)
    pixels = array("f")
    for row in range(image.size[1]):
        r, g, b, _ = ramp.evaluate((row + .5) / image.size[1])
        # Blender's byte image buffer stores sRGB.
        pixel = tuple(1.055 * channel ** (1 / 2.4) - .055 for channel in (r, g, b))
        pixels.extend((*pixel, 1) * image.size[0])
    image.pixels.foreach_set(pixels)
    image.pack()
    finish_material(material, image, .40)


def export_dancer(destination):
    scene = bpy.context.scene
    group = next(group for group in scene.collection.children if group.name.startswith("12"))
    rig = next(obj for obj in group.objects if obj.type == "ARMATURE")
    body = next(obj for obj in group.objects if obj.type == "MESH" and "Swimwear cut" in obj.data.attributes)
    hair = next(mat for mat in bpy.data.materials if mat.name.startswith("Волосы ·"))
    for layer in scene.view_layers[0].layer_collection.children:
        layer.exclude = layer.collection != group
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 1
    rig.data.pose_position = "REST"
    bake_body(scene, body)
    bake_hair(hair)
    rig.data.pose_position = "POSE"
    select(scene, group.objects, rig)
    bpy.ops.export_scene.gltf(
        filepath=str(destination), export_format="GLB", use_selection=True,
        export_apply=True, export_animations=True, export_animation_mode="ACTIVE_ACTIONS",
        export_nla_strips_merged_animation_name="StageDance",
        export_frame_range=False, export_anim_slide_to_zero=True,
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    export_dancer(parser.parse_args(sys.argv[sys.argv.index("--") + 1:]).output)
