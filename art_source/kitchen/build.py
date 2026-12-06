"""Rebuild the editable Blender kitchen and render selected views."""

import argparse
from pathlib import Path
import sys

import bpy
from mathutils import Vector


SOURCE_DIR = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0,str(SOURCE_DIR))
from modeling import Kitchen
import cabinetry
import dining
import finishes


VIEW_NAMES=("front","return","corner","left","right","table")


def aim(obj, where):
    obj.rotation_euler = (Vector(where)-obj.location).to_track_quat("-Z","Y").to_euler()


def area(scene,name,at,target,power,color,size):
    light=bpy.data.lights.new(name,"AREA")
    light.energy=power
    light.color=color
    light.shape="DISK"
    light.size=size
    obj=bpy.data.objects.new(name,light)
    scene.collection.objects.link(obj)
    obj.location=at
    aim(obj,target)


def controls(scene):
    scene.world.color=(.10,.10,.10)
    scene.world.use_nodes=True
    world=next(n for n in scene.world.node_tree.nodes if n.type=="BACKGROUND")
    world.inputs["Color"].default_value=(.105,.117,.138,1)
    world.inputs["Strength"].default_value=.31
    area(scene,"Warm chandelier bounce",(-2.77,3.93,2.11),(-2.77,3.94,.08),105,(1,.79,.55),.55)
    area(scene,"Soft bounce near doorway",(-3.17,2.13,2.36),(-2.63,3.86,1.10),48,(1,.89,.72),1.22)
    area(scene,"Window reflection",(-2.86,4.90,1.42),(-2.12,3.32,1.02),12,(.53,.70,1),.98)
    area(scene,"Under-cabinet left LED",(-4.52,2.98,1.547),(-4.65,2.98,.83),21,(.67,.85,1),.58)
    area(scene,"Under-cabinet right LED",(-4.52,3.85,1.545),(-4.66,3.85,.86),26,(.68,.87,1),.60)
    for direction,loc,focus,lens in [
        ("left",(-2.90,2.13,1.62),(-4.55,3.75,1.43),16),
        ("front",(-2.67,1.91,1.59),(-2.91,4.45,1.29),17),
        ("right",(-4.12,3.78,1.60),(-1.55,3.72,1.31),16),
        ("return",(-2.84,4.86,1.63),(-2.07,2.32,1.26),19),
        ("corner",(-2.44,4.76,1.64),(-3.89,2.56,1.26),17),
        ("table",(-3.80,2.91,2.28),(-2.58,4.04,.79),24),
    ]:
        data=bpy.data.cameras.new(f"Kitchen {direction}")
        data.lens=lens
        data.clip_start=.025
        camera=bpy.data.objects.new(f"Kitchen {direction}",data)
        scene.collection.objects.link(camera)
        camera.location=loc
        aim(camera,focus)
        if direction=="front":
            scene.camera=camera
    scene.render.engine="CYCLES"
    scene.cycles.samples=20
    scene.cycles.use_denoising=True
    scene.render.resolution_x=1360
    scene.render.resolution_y=850
    scene.render.resolution_percentage=100
    scene.render.image_settings.file_format="PNG"
    scene.view_settings.view_transform="AgX"
    scene.view_settings.exposure=-.08


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--shell",type=Path,required=True)
    parser.add_argument("--photos",type=Path,required=True)
    parser.add_argument("--blend",type=Path,required=True)
    parser.add_argument("--reverse",type=Path,required=True)
    parser.add_argument("--corner",type=Path,required=True)
    parser.add_argument("--renders",type=Path,required=True)
    parser.add_argument("--views",nargs="+",choices=VIEW_NAMES,default=VIEW_NAMES)
    options=parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(options.shell))
    shell=list(bpy.context.selected_objects)
    for obj in shell:
        if obj.name.startswith("Кухня · ") or obj.name=="Пол · Кухня":
            obj.hide_render=True
            obj.hide_set(True)
    k=Kitchen({"left":options.photos/"kitchen-cabinets.png","front":options.photos/"kitchen-window.png",
               "right":options.photos/"kitchen-fridge.png","reverse":options.reverse,"corner":options.corner})
    m=finishes.materials(k)
    glass=next(n for n in m["glass_prop"].node_tree.nodes if n.type=="BSDF_PRINCIPLED")
    glass.inputs["Transmission Weight"].default_value=.78
    glass.inputs["IOR"].default_value=1.44
    glass.inputs["Base Color"].default_value=(.81,.87,.86,1)
    finishes.room_surfaces(k,m)
    finishes.entrance(k,m)
    cabinetry.build(k,m)
    finishes.window(k,m)
    dining.build(k,m)
    scene=bpy.context.scene
    controls(scene)
    options.renders.mkdir(parents=True,exist_ok=True)
    options.blend.parent.mkdir(parents=True,exist_ok=True)
    view=bpy.data.objects["Kitchen front"]
    for screen in bpy.data.screens:
        for layout in screen.areas:
            if layout.type=="VIEW_3D":
                layout.spaces.active.region_3d.view_perspective="CAMERA"
                layout.spaces.active.shading.type="MATERIAL"
                layout.spaces.active.overlay.show_overlays=False
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(options.blend))
    for direction in options.views:
        scene.camera=bpy.data.objects[f"Kitchen {direction}"]
        scene.render.filepath=str(options.renders/f"kitchen-{direction}.png")
        bpy.ops.render.render(write_still=True)
    scene.camera=view


if __name__=="__main__":
    main()
