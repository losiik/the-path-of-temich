"""Rebuild the bedroom beside Los's room at its measured apartment position."""

import argparse
import math
from pathlib import Path
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "los_room"), str(HERE.parent / "kitchen")]
from build import exterior, render_settings, textured
from modeling import Kitchen, TAU
from bedroom_furniture import bed, bookshelf, chandelier, wardrobe


WIDTH, DEPTH, HEIGHT = 3.059708, 4.6314, 2.70
HALF = WIDTH / 2
# Interior faces and the entrance are measured from the apartment GLB.
ROOM = Matrix.Translation(Vector((3.5713049, -1.7298, 0))) @ Matrix.Rotation(math.pi, 4, "Z")
DOOR = (.021, .989)


def materials(model):
    cloth = {
        "wall": ((.52,.451,.359), .91, 62, (1,1,1)),
        "oak": ((.435,.243,.115), .43, 42, (2.4,.22,2.1)),
        "headboard": ((.50,.324,.178), .49, 39, (.24,2.3,1.9)),
        "rosewood": ((.325,.128,.057), .45, 37, (2.3,2.3,.16)),
        "linen": ((.74,.662,.535), .88, 156, (1,1,1)),
        "cream": ((.665,.556,.388), .61, 58, (1,1,1)),
    }
    m = {name:textured(model, name, rgb, rough, scale, grain)
         for name,(rgb,rough,scale,grain) in cloth.items()}
    wall_nodes = m["wall"].node_tree.nodes
    wall_ramp = next(node for node in wall_nodes if node.type=="VALTORGB").color_ramp
    for stop,gain in zip(wall_ramp.elements,(.94,1.08)):
        stop.color = (*(component*gain for component in cloth["wall"][0]),1)
    next(node for node in wall_nodes if node.type=="BUMP").inputs["Strength"].default_value=.085
    simple = {
        "white": ((.84,.816,.766), .51, 0),
        "trim": ((.83,.805,.759), .73, 0),
        "ceiling": ((.70,.653,.567), .85, 0),
        "steel": ((.46,.44,.398), .25, .92),
        "silk_metal": ((.37,.337,.27), .37, .82),
        "groove": ((.085,.057,.032), .72, 0),
        "sconce": ((.83,.782,.684), .34, 0),
        "mirror": ((.929,.943,.950), .016, 1),
        "liner": ((.227,.211,.187), .72, 0),
    }
    m.update({name:model.material(name, rgb, rough, metal) for name,(rgb,rough,metal) in simple.items()})
    m["floor"] = [
        textured(model, f"Дубовая планка · тон {i+1}", (.426*k,.202*k,.081*k),
                 .37+i*.012, 36, (2.9,.18,2.2))
        for i,k in enumerate((.80,.88,.94,1.0,1.053,1.10,1.15))
    ]
    m["books"] = [model.material("Тканевый переплёт", rgb,.78) for rgb in
                  ((.14,.11,.08),(.20,.17,.12),(.25,.125,.095),(.21,.23,.197),
                   (.29,.261,.212),(.115,.126,.159),(.34,.296,.238))]

    def mirrored_swatch(name, bounds, size):
        image = model.sample(name, "plan", bounds, size)
        w,h = size
        pixels = np.empty(w*h*4, dtype=np.float32)
        image.pixels.foreach_get(pixels)
        block = pixels.reshape(h,w,4)[::-1]
        across = np.concatenate((block,block[:,::-1]),axis=1)
        image = model.image(name + " · бесшовная ткань", np.concatenate((across,across[::-1]),axis=0))
        return image

    quilt = mirrored_swatch("Набивной цветочный рисунок с референса",
                             [(550,405),(743,405),(550,596),(743,596)],(384,384))
    m["quilt"] = model.material("Серо-голубое цветочное покрывало", (.36,.41,.42), .87,
                                texture=quilt, bump=.00042)
    quilt_tint(m["quilt"])
    m["curtains"] = textured(model,"Плотные бежевые шторы",(.465,.341,.184),.83,96,(1,1,.62))
    m["branch"] = model.material("Тонкая охристая печать на обоях", (.173,.101,.047), .94)
    return m


def quilt_tint(material):
    nodes,links=material.node_tree.nodes,material.node_tree.links
    color=nodes.get("Principled BSDF").inputs["Base Color"]
    printed=color.links[0].from_socket
    tint=nodes.new("ShaderNodeMixRGB")
    tint.blend_type="MULTIPLY"
    tint.inputs[0].default_value=1
    tint.inputs[2].default_value=(.69,.81,.97,1)
    links.new(printed,tint.inputs[1])
    links.new(tint.outputs[0],color)


def shell(model,m,rng):
    h,d,w = HEIGHT,DEPTH,HALF
    low,high=DOOR
    model.in_collection("01 · Стены, паркет и отделка")
    model.box("Подложка дубового пола",(0,d/2,-.019),(WIDTH,d,.05),m["groove"],.001)
    for row in range(29):
        x=-w+(row+.5)*WIDTH/29
        edge=0.
        while edge<d-.004:
            length=min(d-edge,rng.uniform(.31,1.28) if edge==0 else rng.uniform(.72,1.30))
            if d-edge-length < .083:
                length=d-edge
            model.box("Отдельная дубовая планка пола",(x,edge+length/2,.011),
                      (WIDTH/29-.0011,length-.0013,.012),rng.choice(m["floor"]),.0009)
            edge+=length
    model.box("Стена у изголовья",(-w-.049,d/2,h/2),(.098,d+.1,h),m["wall"],.001)
    model.box("Задняя стена за шкафом",(0,-.051,h/2),(WIDTH,.102,h),m["wall"],.001)
    for a,b in ((0,low),(high,d)):
        model.box("Стеновой участок справа от кровати",(w+.05,(a+b)/2,h/2),
                  (.10,b-a,h),m["wall"],.001)
    model.box("Перемычка над входом",(w+.05,(low+high)/2,2.404),(.10,high-low,.592),m["wall"],.001)
    for x,a,b in ((-w+.019,0,d),(w-.019,0,low),(w-.019,high,d)):
        model.box("Дубовый плинтус",(x,(a+b)/2,.049),(.036,b-a,.071),m["oak"],.004)
    for y in (.017,d-.016):
        model.box("Торцевой дубовый плинтус",(0,y,.049),(WIDTH-.07,.033,.071),m["oak"],.004)
    for z, profile in ((h-.017,.043),(h-.042,.026),(h-.057,.012)):
        for x in (-w+profile/2,w-profile/2):
            model.box("Белый потолочный карниз",(x,d/2,z),(profile,d,.023),m["trim"],.004)
        for y in (profile/2,d-profile/2):
            model.box("Белый торцевой карниз",(0,y,z),(WIDTH-2*profile,profile,.023),m["trim"],.004)
    model.in_collection("02 · Потолок")
    model.box("Тёплый белый потолок",(0,d/2,h+.028),(WIDTH+.08,d+.08,.056),m["ceiling"],.002)


def botanical_wallpaper(model,m):
    model.in_collection("03 · Растительный узор обоев")
    for wall, edge, seed in (("left",.73,2),("left",3.86,3),("left",4.29,4),
                              ("rear",.96,5),("right",.31,7)):
        rng=random.Random(seed)
        def place(across,z):
            if wall=="left":
                return (-HALF+.001,edge+across,z)
            if wall=="right":
                return (HALF-.001,edge+across,z)
            return (edge+across,.002,z)
        for segment in range(4):
            z=.22+segment*.594
            sway=rng.uniform(-.031,.031)
            model.curve("Тонкий стебель на обоях",[place(sway,z),place(sway+.025,z+.19),
                        place(sway-.021,z+.41),place(sway,z+.602)],.00107,m["branch"])
            for leaf in range(10):
                turn=(1 if leaf%2 else -1)
                base=z+.044+leaf*.052
                span=rng.uniform(.024,.068)
                h=rng.uniform(.052,.095)
                model.curve("Небольшой лист на обоях",
                             [place(sway,base),place(sway+turn*span*.65,base+.34*h),
                              place(sway+turn*span*.86,base+.69*h),place(sway+turn*span,base+h)],
                             .00093,m["branch"])


def glazing_material(model, name, weight, tint):
    material=model.material(name,tint,.19)
    nodes,links=material.node_tree.nodes,material.node_tree.links
    surface=nodes.get("Principled BSDF")
    transparent=nodes.new("ShaderNodeBsdfTransparent")
    transparent.inputs[0].default_value=(*tint,1)
    mix=nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value=weight
    links.new(transparent.outputs[0],mix.inputs[1])
    links.new(surface.outputs[0],mix.inputs[2])
    links.new(mix.outputs[0],nodes.get("Material Output").inputs["Surface"])
    return material


def windows(model,m):
    model.in_collection("04 · Окно и балконная дверь")
    d=DEPTH
    left, pivot, right = -.771,-.037,.771
    sill,top = .876,2.225
    for a,b in ((-HALF,left),(right,HALF)):
        model.box("Стена по краю балконного блока",((a+b)/2,d+.065,HEIGHT/2),
                  (b-a,.128,HEIGHT),m["wall"],.001)
    model.box("Стена над балконным блоком",((left+right)/2,d+.065,(top+HEIGHT)/2),
              (right-left,.128,HEIGHT-top),m["wall"],.001)
    model.box("Ниша под подоконником",((left+pivot)/2,d+.068,sill/2),
              (pivot-left,.132,sill),m["wall"],.001)
    for x, zmin in ((left,sill),(pivot,.025),(right,.025)):
        model.box("Белый вертикальный профиль", (x,d+.033,(top+zmin)/2),(.058,.096,top-zmin),m["white"],.003)
    for x,z,w in (((left+right)/2,top,right-left),((left+pivot)/2,sill,pivot-left),
                  ((pivot+right)/2,.041,right-pivot),((pivot+right)/2,sill+.025,right-pivot)):
        model.box("Белый горизонтальный профиль",(x,d+.034,z),(w,.097,.054),m["white"],.003)
    model.box("Матовая нижняя филёнка балконной двери",((pivot+right)/2,d+.047,.469),
              (right-pivot-.066,.041,.799),m["white"],.006)
    model.box("Белый подоконник",((left+pivot)/2,d-.029,sill+.005),
              (pivot-left+.046,.279,.043),m["white"],.004)
    model.box("Каменный порог у балкона",((pivot+right)/2,d+.021,.028),
              (right-pivot+.084,.28,.036),m["liner"],.004)
    for x in (pivot-.080,pivot+.084):
        model.curve("Вертикальная белая ручка окна и двери",[(x,d-.021,1.418),(x-.012,d-.054,1.434),
                    (x+.011,d-.058,1.492),(x+.009,d-.054,1.536)],.010,m["white"])
    glass=glazing_material(model,"Прозрачное стекло балконного блока",.043,(.96,.97,.99))
    for a,b,zmin in ((left,pivot,sill),(pivot,right,sill+.025)):
        pane=model.pane("Остекление балконного блока",((a+b)/2,d+.053,(top+zmin)/2),
                        (b-a-.053,0,0),(0,0,top-zmin-.058),glass)
        pane.visible_shadow=False

    model.in_collection("05 · Остеклённая лоджия")
    outside=d+.94
    model.box("Светлая плита лоджии",(0,d+.49,-.025),(2.18,1.0,.085),m["liner"],.006)
    model.box("Крыша остеклённой лоджии",(0,d+.49,2.35),(2.18,1,.086),m["liner"],.005)
    for x in (-1.069,1.069):
        model.box("Боковая створка лоджии",(x,d+.54,1.596),(.035,.78,1.395),m["white"],.004)
    for x in (-1.03,-.33,.342,1.03):
        model.box("Вертикальный профиль остекления лоджии",(x,outside,1.66),
                  (.036,.062,1.352),m["white"],.003)
    for z in (.914,2.310):
        model.box("Горизонтальный профиль лоджии",(0,outside,z),(2.15,.075,.050),m["white"],.002)
    model.box("Парапет лоджии",(0,outside,.437),(2.15,.105,.884),m["liner"],.006)


def curtains(model,m):
    model.in_collection("06 · Бежевые шторы")
    y,z=DEPTH-.267,2.515
    model.tube("Бронзовый карниз штор",[(-1.382,y,z),(1.382,y,z)],.015,m["silk_metal"],28)
    for side in (-1,1):
        model.egg("Круглый наконечник карниза",(side*1.382,y,z),(.066,.065,.066),m["silk_metal"])
        for x in (side*1.28,side*.018):
            model.tube("Кронштейн карниза",[(x,DEPTH+.009,z),(x,y,z)],.009,m["silk_metal"],12)
        steps, rows=100,58
        points,faces,uvs=[],[],[]
        for row in range(rows+1):
            v=row/rows
            for col in range(steps+1):
                u=col/steps
                phase=TAU*7.28*u + .41*math.sin(13*u+.84*side) + .21*math.sin(v*4+u*5)
                x=side*(.705+.556*u-.028*v+.010*math.sin(v*6+u*4))
                depth=y+.032+(.031+.011*v)*math.cos(phase)+.013*math.sin(v*6+u*5)
                zval=2.477-2.423*v+.013*v**7*math.sin(phase+.5)
                points.append((x,depth,zval))
                uvs.append((u,1-v))
        for row in range(rows):
            for col in range(steps):
                i=row*(steps+1)+col
                faces.append((i,i+1,i+steps+2,i+steps+1))
        cloth=model.mesh("Плотная бежевая штора со складками",points,faces,m["curtains"],uvs,smooth=True)
        cloth.modifiers.new("Толщина подшитого полотна","SOLIDIFY").thickness=.0022
        for i in range(8):
            x=side*(.720+i*.073)
            model.ring("Бронзовый люверс шторы",(x,y+.018,2.486),.027,.0032,m["silk_metal"],(math.pi/2,0,0),24)


def entrance(model,m):
    model.in_collection("07 · Входная дверь")
    low,high=DOOR
    for y in (low,high):
        model.box("Дубовый наличник входа",(HALF-.014,y,1.053),(.075,.067,2.106),m["rosewood"],.004)
    model.box("Верхний наличник входа",(HALF-.014,(low+high)/2,2.101),
              (.075,high-low+.071,.082),m["rosewood"],.004)
    model.box("Порог входной двери",(HALF,(low+high)/2,.02),(.155,high-low,.028),m["oak"],.004)
    hinge=bpy.data.objects.new("Петля входной двери спальни",None)
    model.collection.objects.link(hinge)
    hinge.location=(HALF-.062,high-.036,0)
    hinge.rotation_euler.z=math.radians(-135)
    start=len(model.meshes)
    w=high-low-.068
    model.box("Дубовое полотно входной двери",(w/2,0,1.046),(w,.043,2.033),m["oak"],.004)
    for side in (-1,1):
        for row in range(9):
            for col in range(4):
                material = m["floor"][(row*2+col*3+side)%len(m["floor"])]
                u=.051+(col+.5)*(w-.102)/4
                z=.145+(row+.5)*1.821/9
                model.box("Тонкий паркетный шпон двери",(u,side*.0215,z),
                          ((w-.102)/4-.001,.0012,1.821/9-.001),material,.0004)
        x,y=w-.079,side*.027
        model.tube("Розетка дверной ручки",[(x,0,1.026),(x,y,1.026)],.024,m["silk_metal"])
        model.curve("Рычаг дверной ручки",[(x,y,1.026),(x,y+side*.06,1.024),
                    (x-.056,y+side*.065,1.024),(x-.089,y+side*.055,1.023)],.010,m["steel"])
    for obj in model.meshes[start:]:
        obj.parent=hinge


def camera(scene,name,at,look,lens):
    data=bpy.data.cameras.new(name)
    cam=bpy.data.objects.new(name,data)
    scene.collection.objects.link(cam)
    cam.location=ROOM @ Vector(at)
    cam.rotation_euler=((ROOM @ Vector(look))-cam.location).to_track_quat("-Z","Y").to_euler()
    data.lens=lens
    data.clip_start=.016
    return cam


def light(scene,name,kind,at,watts,color,*,look=None,size=.065):
    data=bpy.data.lights.new(name,kind)
    obj=bpy.data.objects.new(name,data)
    scene.collection.objects.link(obj)
    obj.location=ROOM @ Vector(at)
    if kind=="POINT":
        data.shadow_soft_size=size
    else:
        obj.rotation_euler=((ROOM @ Vector(look))-obj.location).to_track_quat("-Z","Y").to_euler()
        data.shape="DISK"
        data.size=size
    data.energy,data.color=watts,color
    return obj


def mirror_preview(scene, at, width, height):
    data=bpy.data.lightprobes.new("Плоскость отражения шкафа","PLANE")
    probe=bpy.data.objects.new("Отражение спальни в шкафу",data)
    scene.collection.objects.link(probe)
    probe.location=ROOM @ Vector(at)
    probe.rotation_euler=(ROOM.to_3x3() @ Matrix.Rotation(-math.pi/2,3,"X")).to_euler()
    probe.scale=(width/2,height/2,1)
    data.influence_distance=.15
    data.clip_start=.002
    data.show_influence=False
    scene.eevee.use_raytracing=True
    scene.eevee.ray_tracing_method="SCREEN"


def main(args):
    rng=random.Random(606)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    scene=bpy.context.scene
    scene.name="Спальня"
    model=Kitchen({"plan":args.plan})
    m=materials(model)
    shell(model,m,rng)
    botanical_wallpaper(model,m)
    windows(model,m)
    curtains(model,m)
    entrance(model,m)
    bed(model,m,HALF)
    mirror=wardrobe(model,m)
    cabinet_glass=glazing_material(model,"Дымчатое стекло книжных шкафов",.12,(.91,.89,.83))
    bookshelf(model,m,cabinet_glass,rng,HALF)
    lamp_positions=chandelier(model,m)
    exterior(model,m,rng)
    bpy.context.view_layer.update()
    for coll in model.collections.values():
        for obj in coll.objects:
            if obj.parent is None:
                obj.matrix_world=ROOM @ obj.matrix_world
    scene.world.use_nodes=True
    bg=scene.world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value=(.24,.31,.51,1)
    bg.inputs["Strength"].default_value=.21
    for i,where in enumerate(lamp_positions,1):
        light(scene,f"Включённая лампа люстры {i:02}","POINT",where,24,(1,.85,.69),size=.065)
    light(scene,"Слабый сумеречный свет с лоджии","AREA",(0,DEPTH+.23,1.58),9,(.50,.68,1),
          look=(0,DEPTH-2.1,.75),size=1.10)
    mirror_preview(scene,*mirror)

    front=camera(scene,"01 · Кровать и окно в сумерках",(.77,.715,1.525),(-.055,4.27,1.53),16.7)
    reverse=camera(scene,"02 · Шкаф с зеркалом и кровать",(.87,4.25,1.55),(-.30,.50,1.48),17.4)
    scene.frame_start,scene.frame_end=1,24
    scene.timeline_markers.new("К окну и люстре",frame=1).camera=front
    scene.timeline_markers.new("К зеркальному шкафу",frame=24).camera=reverse
    scene.camera=front
    scene.frame_set(1)
    render_settings(scene,(1120,680))
    scene.view_settings.exposure=.27
    scene.cycles.use_preview_denoising=True
    scene.cycles.preview_samples=24
    scene.cycles.adaptive_threshold=.060

    plan=bpy.data.scenes.new("Спальня · вид сверху")
    for name,coll in model.collections.items():
        if not name.startswith(("02","05","10","12")):
            plan.collection.children.link(coll)
    for obj in scene.collection.objects:
        if obj.type=="LIGHT":
            plan.collection.objects.link(obj)
    plan.world=scene.world
    plan.camera=camera(plan,"03 · План спальни",(0,DEPTH/2,8.5),(0,DEPTH/2,0),32)
    plan.camera.rotation_euler=(0,0,math.pi)
    plan.camera.data.type="ORTHO"
    plan.camera.data.ortho_scale=5.23
    render_settings(plan,(720,910))
    plan.view_settings.exposure=.27
    plan.cycles.adaptive_threshold=.065

    bpy.context.window.scene=scene
    for screen in bpy.data.screens:
        for editor in screen.areas:
            if editor.type=="VIEW_3D":
                view=editor.spaces.active
                view.region_3d.view_perspective="CAMERA"
                view.shading.type="MATERIAL"
                view.shading.use_scene_world=True
                view.shading.use_scene_lights=True
                view.overlay.show_overlays=False
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version=0
    args.output.parent.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output))
    args.renders.mkdir(exist_ok=True,parents=True)
    for target, frame, name in ((scene,1,"bedroom-dusk"),(scene,24,"bedroom-mirror"),(plan,1,"bedroom-plan")):
        bpy.context.window.scene=target
        target.frame_set(frame)
        target.cycles.samples=15
        target.render.resolution_percentage=88
        target.render.filepath=str(args.renders/(name+".png"))
        bpy.ops.render.render(write_still=True)


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    for flag in ("plan","output","renders"):
        parser.add_argument("--"+flag,type=Path,required=True)
    main(parser.parse_args(sys.argv[sys.argv.index("--")+1:]))
