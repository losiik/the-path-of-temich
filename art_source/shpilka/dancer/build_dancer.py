"""Add the animated dancer to a separate copy of the Shpilka Blender scene."""

import argparse
from pathlib import Path
import sys

import bpy

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE),str(HERE.parent),str(HERE.parents[1] / "kitchen")]
from build_shpilka import camera, configure
from character import make_character
from choreography import animate
from furnishings import light
from modeling import Kitchen


def build(args):
    scene = bpy.data.scenes["Шпилька · зал"]
    bpy.context.window.scene = scene
    scene.name = "Шпилька · Танец у шеста"
    scene.timeline_markers.clear()
    model = Kitchen({})
    model.in_collection("12 · Танцовщица и восьмисекундный цикл")
    rig = make_character(model,args.source,args.face_reference)
    animate(rig)
    model.in_collection("13 · Мягкий свет на сцене")
    light(model,"Мягкий свет на лице",(-.72,-1.34,2.52),(-2.70,-.16,1.42),
          53,(1,.80,.71),1.27)
    light(model,"Розовый контровой свет",(-3.70,.96,2.90),(-2.75,-.10,1.40),
          35,(1,.14,.56),.83)
    model.in_collection("14 · Камеры танца")
    wide = camera(scene,"Танец · вся сцена",(.39,-1.92,1.68),(-2.91,-.14,1.29),32,model.collection)
    detail = camera(scene,"Танец · крупный план",(-.67,-1.97,1.73),(-2.30,-.20,1.51),46,model.collection)
    scene.camera = wide
    configure(scene,(1120,780))
    scene.cycles.samples = 26
    scene.view_settings.exposure = .38
    scene.frame_set(args.pose)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                viewport = area.spaces.active
                viewport.region_3d.view_perspective = "CAMERA"
                viewport.shading.type = "MATERIAL"
                viewport.shading.use_scene_world = True
                viewport.shading.use_scene_lights = True
                viewport.overlay.show_overlays = False
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output))
    args.previews.mkdir(parents=True,exist_ok=True)
    scene.cycles.samples = args.samples
    scene.render.resolution_percentage = 82
    for shot, frame, name in ((wide,args.pose,"pole-dance"),(detail,args.pose,"dancer-closeup")):
        scene.camera = shot
        scene.frame_set(frame)
        scene.render.filepath = str(args.previews / (name+".png"))
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--source",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--previews",type=Path,required=True)
    parser.add_argument("--face-reference",type=Path)
    parser.add_argument("--pose",type=int,default=28)
    parser.add_argument("--samples",type=int,default=16)
    build(parser.parse_args(sys.argv[sys.argv.index("--")+1:]))
