"""Fit the entrance hall and both corridors to the apartment's existing openings."""

import argparse
import math
from pathlib import Path
import random
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "los_room"), str(HERE.parent / "kitchen")]
from build import render_settings, textured
from modeling import Kitchen
from hall_furniture import closet, coat_station, commode, front_door, entry_hardware


HEIGHT = 2.64
ENTRY_X, BATH_X, CLOSET_X, JOIN_X, ROOMS_X = -3.18416, -2.93524, -1.42258, -1.31258, 2.04145
ROOMS_FACE_X = 1.93145
ENTRY_BACK, HALL_BACK, LIVING_Y, KITCHEN_Y = -2.5296, -2.7900, -.558, 2.046
BATH_OPEN, WC_OPEN = (-.0393, .9135), (1.1511, 1.7505)
ROOM_OPENINGS = [(-2.7177, -1.7463), (-1.5645, -.5931)]
LIVING_OPEN = (-.1411, .9402)
LIVING_ROOM_FACE = -.4278
KITCHEN_OPEN = (-2.967, -2.083)


def materials(model):
    solids = {
        "plaster": ((.76,.70,.60),.87,0),
        "crown": ((.88,.84,.75),.68,0),
        "trim": ((.46,.246,.094),.45,0),
        "aluminum": ((.49,.47,.413),.30,.83),
        "brass": ((.30,.233,.13),.35,.81),
        "black": ((.020,.018,.016),.43,.17),
        "rubber": ((.012,.013,.012),.85,0),
        "grout": ((.245,.205,.157),.88,0),
        "phone": ((.028,.024,.021),.47,.10),
        "ivory": ((.72,.66,.54),.54,0),
        "mirror": ((.94,.945,.95),.024,1),
        "tin": ((.043,.192,.226),.40,.33),
        "green": ((.24,.295,.021),.45,0),
        "bin_white": ((.66,.56,.43),.47,0),
        "yellow": ((.57,.344,.014),.47,0),
        "red": ((.39,.049,.015),.48,0),
    }
    m = {name:model.material(name, color, rough, metallic)
         for name,(color,rough,metallic) in solids.items()}
    for name,color,rough,frequency,mapping in (
        ("wood",(.43,.227,.087),.45,39,(.22,2.4,2.2)),
        ("vertical_wood",(.37,.164,.074),.46,34,(2.3,2.3,.16)),
        ("entrance_oak",(.51,.302,.143),.53,43,(2.2,2.2,.19)),
        ("closet",(.34,.133,.056),.43,40,(2.3,2.3,.16)),
        ("red_coat",(.21,.032,.039),.75,119,(1,1,1)),
        ("black_coat",(.038,.032,.028),.84,136,(1,1,1)),
        ("mat",(.088,.076,.064),.98,180,(1,1,1)),
        ("stripe",(.40,.305,.193),.94,168,(1,1,1)),
        ("shoe_light",(.55,.468,.367),.88,126,(1,1,1)),
        ("shoe_dark",(.052,.049,.042),.83,134,(1,1,1)),
    ):
        m[name]=textured(model,name,color,rough,frequency,mapping)
    m["tiles"]=[textured(model,"Прихожая · керамогранит "+str(i),c,.63,7.2,(1,1,1))
                for i,c in enumerate(((.56,.463,.337),(.58,.50,.385),(.50,.454,.375),
                                      (.61,.52,.396),(.56,.499,.391),(.48,.43,.357)))]
    m["parquet"]=[textured(model,"Паркет ёлочкой · тон "+str(i),(.40*k,.201*k,.083*k),.45,34,(.22,2.8,2.7))
                  for i,k in enumerate((.76,.86,.93,1.0,1.06,1.13,1.19))]
    m["diode"] = model.material("Тёплый круг встроенного светильника",(1,.87,.67),.36,emit=4.4)

    sample=model.sample("Тонкая вертикальная фактура обоев","kitchen_view",
                        [(30,132),(130,132),(30,610),(130,610)],(184,492))
    values=np.empty(len(sample.pixels),dtype=np.float32)
    sample.pixels.foreach_get(values)
    block=values.reshape(492,184,4)[::-1].copy()
    gray=block[:,:,:3] @ np.array([.213,.715,.072])
    fine=gray-np.mean(gray,axis=1,keepdims=True)
    block[:,:,:3]=np.clip(np.array([196,163,122])/255 + np.clip(fine*.68,-.08,.08)[:,:,None],0,1)
    tile=np.concatenate((block,block[:,::-1]),axis=1)
    tile=np.concatenate((tile,tile[::-1]),axis=0)
    paper=model.image("Бежевые обои · референс коридора",tile)
    m["paper"]=model.material("Бежевые обои с вертикальными волокнами",(.50,.36,.225),.89,
                              texture=paper,bump=.00028)
    carpet=model.sample("Потёртый терракотовый рисунок дорожки","room_view",
                        [(440,589),(766,589),(365,711),(827,711)],(620,520))
    m["rug"]=model.material("Приглушённая тканая дорожка из референса",(.34,.28,.21),.93,
                             texture=carpet,bump=.00071)
    picture=model.sample("Пейзаж с тропой","entry_view",
                         [(114,101),(210,147),(113,261),(210,279)],(384,480))
    m["painting"]=model.material("Пейзаж в рамке",(.55,.45,.32),.68,texture=picture)
    return m


def wallpaper(model,m,name,axis,at,lo,hi,z0,z1):
    if hi <= lo:
        return
    along=(lo+hi)/2
    if axis=="x":
        coords=(at,along,(z0+z1)/2)
        size=(.046,hi-lo,z1-z0)
        uv_axis=1
    else:
        coords=(along,at,(z0+z1)/2)
        size=(hi-lo,.046,z1-z0)
        uv_axis=0
    panel=model.box(name,coords,size,m["paper"],.00065)
    uv=panel.data.uv_layers.active.data
    for loop in panel.data.loops:
        vertex=panel.data.vertices[loop.vertex_index].co
        uv[loop.index].uv=((vertex[uv_axis]+coords[uv_axis])/.70,(vertex.z+coords[2])/2.68)


def wall_run(model,m,axis,at,start,end,holes=()):
    left=start
    for lo,hi in (*holes,(end,end)):
        wallpaper(model,m,"Бежевые обои на стене",axis,at,left,lo,0,HEIGHT)
        pos=(at,(left+lo)/2,.057) if axis=="x" else ((left+lo)/2,at,.057)
        size=(.047,lo-left,.083) if axis=="x" else (lo-left,.047,.083)
        if lo-left>.008:
            model.box("Дубовый плинтус у стены",pos,size,m["wood"],.004)
        wallpaper(model,m,"Обои на перемычке над дверью",axis,at,lo,hi,2.115,HEIGHT)
        left=hi


def casing(model,m,axis,at,lo,hi,top=2.12,depth=.083,width=.069):
    for side in (-1,1):
        x=lo if side<0 else hi
        coords=(at,x,top/2) if axis=="x" else (x,at,top/2)
        dims=(depth,width,top) if axis=="x" else (width,depth,top)
        model.box("Дубовая стойка проёма",coords,dims,m["trim"],.004)
        line=(at,x+side*width*.29,top/2) if axis=="x" else (x+side*width*.29,at,top/2)
        profile=(depth+.008,.014,top) if axis=="x" else (.014,depth+.008,top)
        model.box("Профиль дубового наличника",line,profile,m["wood"],.002)
    middle=(lo+hi)/2
    at3=(at,middle,top+.025) if axis=="x" else (middle,at,top+.025)
    dims=(depth+.010,hi-lo+.074,width) if axis=="x" else (hi-lo+.074,depth+.010,width)
    model.box("Верхняя дубовая обвязка проёма",at3,dims,m["wood"],.005)


def living_room_pocket_door(model,m):
    lo,hi=LIVING_OPEN
    center=(lo+hi)/2
    wall_center=(LIVING_Y+LIVING_ROOM_FACE)/2
    wall_depth=LIVING_ROOM_FACE-LIVING_Y
    top=2.12
    for edge,direction in ((lo,-1),(hi,1)):
        for face,offset in ((LIVING_Y,-1),(LIVING_ROOM_FACE,1)):
            model.box("Дубовый наличник раздвижной двери",(edge+direction*.026,face+offset*.012,top/2),
                      (.080,.025,top),m["vertical_wood"],.004)
        for side in (-1,1):
            model.box("Деревянная кромка кармана двери",(edge,wall_center+side*.047,top/2),
                      (.032,.040,top),m["vertical_wood"],.002)
        model.box("Тёмная щель кармана двери",(edge+direction*.003,wall_center,top/2),
                  (.018,.056,top),m["black"],.001)
        model.box("Торец задвинутой в стену створки",(edge-direction*.007,wall_center,1.055),
                  (.021,.033,2.053),m["vertical_wood"],.002)
        model.box("Утопленная ручка в торце створки",(edge-direction*.018,wall_center,.992),
                  (.004,.013,.087),m["brass"],.001)

    # The upper lining covers the reveal from the hallway finish to the room face.
    model.box("Верхняя дубовая обвязка проёма гостиной",(center,wall_center,top+.011),
              (hi-lo+.126,wall_depth+.053,.061),m["wood"],.004)
    model.box("Верхняя направляющая раздвижной двери",(center,wall_center,top-.021),
              (hi-lo-.024,.030,.007),m["closet"],.001)
    model.box("Дубовый стык паркета у гостиной",(center,wall_center,.013),
              (hi-lo-.018,wall_depth+.027,.016),m["wood"],.002)


def walls(model,m):
    model.in_collection("01 · Стены с бежевыми обоями")
    wall_run(model,m,"x",ENTRY_X-.014,ENTRY_BACK,-.837,((-2.2155,-1.1697),))
    wall_run(model,m,"y",ENTRY_BACK-.014,ENTRY_X,JOIN_X)
    wall_run(model,m,"y",-.837+.014,ENTRY_X,BATH_X)
    wall_run(model,m,"x",BATH_X-.014,-.837,KITCHEN_Y,(BATH_OPEN,WC_OPEN))
    wall_run(model,m,"x",CLOSET_X+.013,LIVING_Y,KITCHEN_Y)
    wall_run(model,m,"y",KITCHEN_Y+.013,BATH_X,CLOSET_X,(KITCHEN_OPEN,))
    wall_run(model,m,"y",HALL_BACK-.014,JOIN_X,ROOMS_X)
    wall_run(model,m,"y",LIVING_Y+.013,CLOSET_X,ROOMS_X,(LIVING_OPEN,))
    wall_run(model,m,"x",ROOMS_FACE_X+.013,HALL_BACK,LIVING_Y,ROOM_OPENINGS)

    model.in_collection("02 · Дубовые наличники и открытый проход")
    casing(model,m,"x",ENTRY_X+.010,-2.2155,-1.1697)
    casing(model,m,"y",KITCHEN_Y-.020,*KITCHEN_OPEN)
    living_room_pocket_door(model,m)
    for lo,hi in ROOM_OPENINGS:
        casing(model,m,"x",(ROOMS_FACE_X+ROOMS_X)/2,lo,hi,depth=.175)
    # The wide transition is an open portal; both sides retain their walking width.
    arch_lo,arch_hi,arch_z=-2.506,-.889,2.243
    wallpaper(model,m,"Перемычка над открытым проходом","x",JOIN_X,arch_lo,arch_hi,arch_z,HEIGHT)
    casing(model,m,"x",JOIN_X,arch_lo,arch_hi,arch_z,depth=.139,width=.092)
    for a,b in ((HALL_BACK,arch_lo),(arch_hi,LIVING_Y)):
        wallpaper(model,m,"Короткий простенок у открытого прохода","x",JOIN_X,a,b,0,HEIGHT)
    model.box("Тонкий стык плитки и паркета",(JOIN_X,-1.686,.017),(.036,1.62,.014),m["trim"],.002)

    hidden_from_plan=("Обои на перемычке над дверью","Верхняя дубовая обвязка проёма",
                      "Верхняя направляющая раздвижной двери","Перемычка над открытым проходом")
    headers=[obj for obj in model.meshes if obj.name.startswith(hidden_from_plan)]
    model.in_collection("10 · Верх проёмов")
    for obj in headers:
        for collection in tuple(obj.users_collection):
            collection.objects.unlink(obj)
        model.collection.objects.link(obj)


def clip_polygon(poly,axis,bound,greater):
    def inside(p):
        return p[axis]>=bound if greater else p[axis]<=bound
    output=[]
    for p,q in zip(poly,poly[1:]+poly[:1]):
        if inside(p):
            output.append(p)
        if inside(p)!=inside(q):
            t=(bound-p[axis])/(q[axis]-p[axis])
            output.append((p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t))
    return output


def floors(model,m,rng):
    model.in_collection("03 · Плитка прихожей и паркет ёлочкой")
    rectangles=((ENTRY_X,JOIN_X,ENTRY_BACK,-.837),(BATH_X,JOIN_X,-.837,LIVING_Y),
                (BATH_X,CLOSET_X,LIVING_Y,KITCHEN_Y))
    pitch=.416
    for x0,x1,y0,y1 in rectangles:
        model.box("Затирка под плиткой",((x0+x1)/2,(y0+y1)/2,.008),(x1-x0,y1-y0,.012),m["grout"],.0006)
        for col in range(-9,0):
            x=.080+col*pitch
            for row in range(-7,6):
                y=.041+row*pitch
                a,b=max(x0,x+.0014),min(x1,x+pitch-.0014)
                c,d=max(y0,y+.0014),min(y1,y+pitch-.0014)
                if b-a>.004 and d-c>.004:
                    model.box("Мелкофактурный бежевый керамогранит",((a+b)/2,(c+d)/2,.015),
                              (b-a,d-c,.010),rng.choice(m["tiles"]),.001)
    model.box("Основа паркетного рисунка",((ROOMS_X+JOIN_X)/2,(HALL_BACK+LIVING_Y)/2,.008),
              (ROOMS_X-JOIN_X,LIVING_Y-HALL_BACK,.013),m["grout"],.001)
    w,length=.077,.308
    gap=.0010
    # A herringbone repeat is two perpendicular strips on an oblique lattice.
    for row in range(-20,21):
        for col in range(-18,20):
            u=(row+col*4)*w
            v=(-row+col*4)*w
            for x0,y0,across,depth in ((u,v,length,w),(u+length-w,v+w,w,length)):
                a,b=x0+gap,y0+gap
                rect=[(a,b),(x0+across-gap,b),(x0+across-gap,y0+depth-gap),(a,y0+depth-gap)]
                poly=[((x-y)*.70710678+.12,(x+y)*.70710678-1.67) for x,y in rect]
                for axis,limit,keep in ((0,JOIN_X,True),(0,ROOMS_X,False),(1,HALL_BACK,True),(1,LIVING_Y,False)):
                    if poly:
                        poly=clip_polygon(poly,axis,limit,keep)
                if len(poly)>2:
                    model.mesh("Дубовая планка паркета ёлочкой",[(x,y,.019) for x,y in poly],
                               [tuple(range(len(poly)))],rng.choice(m["parquet"]))
    model.in_collection("04 · Коврики и картина")
    model.box("Графитовый коврик в прихожей",(-2.575,-1.715,.028),(1.105,1.132,.014),m["mat"],.0045)
    for side in (-1,1):
        for offset in (.391,.466):
            model.box("Узкая бежевая полоса коврика",(-2.575,-1.715+side*offset,.036),
                      (1.075,.034,.0022),m["stripe"],.0008)
    model.box("Основа потёртой дорожки",(.315,-1.676,.027),(2.28,1.481,.013),m["mat"],.003)
    model.pane("Терракотово-серая дорожка",(.315,-1.676,.034),(2.259,0,0),(0,1.465,0),m["rug"])
    model.box("Тёмная деревянная рама картины",(.154,HALL_BACK+.030,1.583),
              (.484,.044,.528),m["closet"],.007)
    model.box("Светлое паспарту",(.154,HALL_BACK+.057,1.583),(.417,.010,.462),m["ivory"],.002)
    model.pane("Пейзаж с тропой у комнат",(.154,HALL_BACK+.064,1.583),
               (-.355,0,0),(0,0,.389),m["painting"])


def light(scene,name,kind,at,aim,energy,color,radius):
    data=bpy.data.lights.new(name,kind)
    obj=bpy.data.objects.new(name,data)
    scene.collection.objects.link(obj)
    obj.location=at
    if aim is not None:
        obj.rotation_euler=(Vector(aim)-Vector(at)).to_track_quat("-Z","Y").to_euler()
    data.energy,data.color=energy,color
    if kind=="AREA":
        data.shape="DISK"
        data.size=radius
    else:
        data.shadow_soft_size=radius
    if kind=="SPOT":
        data.spot_size=math.radians(106)
        data.spot_blend=.77
    return obj


def ceiling(model,m,scene):
    model.in_collection("09 · Потолки и включённые точечные светильники")
    boxes=((ENTRY_X,JOIN_X,ENTRY_BACK,-.837),(BATH_X,JOIN_X,-.837,LIVING_Y),
           (BATH_X,CLOSET_X,LIVING_Y,KITCHEN_Y),(JOIN_X,ROOMS_X,HALL_BACK,LIVING_Y))
    for x0,x1,y0,y1 in boxes:
        model.box("Тёплый белый потолок",((x0+x1)/2,(y0+y1)/2,HEIGHT+.029),
                  (x1-x0,y1-y0,.060),m["plaster"],.001)
    for x in (JOIN_X+.115,ROOMS_X-.101):
        model.box("Белое поле ступенчатого потолка",(x,(HALL_BACK+LIVING_Y)/2,HEIGHT-.039),
                  (.206,LIVING_Y-HALL_BACK,.086),m["crown"],.007)
    for y in (HALL_BACK+.108,LIVING_Y-.109):
        model.box("Белое поле ступенчатого потолка",((JOIN_X+ROOMS_X)/2,y,HEIGHT-.039),
                  (ROOMS_X-JOIN_X-.355,.202,.086),m["crown"],.007)
    for x in (JOIN_X+.210,ROOMS_X-.201):
        model.box("Узкая ступень потолочного профиля",(x,(HALL_BACK+LIVING_Y)/2,HEIGHT+.002),
                  (.032,LIVING_Y-HALL_BACK-.352,.064),m["crown"],.004)
    for y in (HALL_BACK+.204,LIVING_Y-.201):
        model.box("Узкая ступень потолочного профиля",((JOIN_X+ROOMS_X)/2,y,HEIGHT+.002),
                  (ROOMS_X-JOIN_X-.418,.032,.064),m["crown"],.004)
    points=(
        (-2.315,1.37),(-2.315,.67),(-2.315,-.041),
        (-2.95,-1.557),(-2.40,-1.646),(-1.834,-1.736),
        (-.78,-1.67),(.29,-1.67),(1.35,-1.67),
    )
    for index,(x,y) in enumerate(points,1):
        model.ring("Тонкое обрамление спота",(x,y,2.634),.056,.0046,m["ivory"],None,36)
        disk=model.tube("Тёплый светящийся рассеиватель",[(x,y,2.635),(x,y,2.629)],.048,m["diode"],48)
        disk.visible_shadow=False
        light(scene,f"Встроенный тёплый спот {index:02}","SPOT",(x,y,2.615),(x,y,.22),
              32,(1,.859,.713),.057)
    for index,(x,y) in enumerate(((-2.315,.67),(-2.40,-1.646),(.29,-1.67)),1):
        light(scene,f"Рассеянный свет встроенной лампы {index:02}","POINT",(x,y,2.52),None,
              22,(1,.91,.80),.20)


def camera(scene,name,at,look,lens):
    data=bpy.data.cameras.new(name)
    obj=bpy.data.objects.new(name,data)
    scene.collection.objects.link(obj)
    obj.location=at
    obj.rotation_euler=(Vector(look)-Vector(at)).to_track_quat("-Z","Y").to_euler()
    data.lens=lens
    data.clip_start=.017
    return obj


def import_context(scene,assets):
    context=bpy.data.collections.new("Контекст просмотра · готовые комнаты")
    scene.collection.children.link(context)
    for filename in ("apartment_73_3","kitchen_furnished","living_room_furnished",
                     "sanitary_furnished","los_room_furnished","bedroom_furnished"):
        previous=set(scene.objects)
        bpy.ops.import_scene.gltf(filepath=str(assets/(filename+".glb")))
        for obj in set(scene.objects)-previous:
            for collection in tuple(obj.users_collection):
                collection.objects.unlink(obj)
            context.objects.link(obj)
            if filename=="apartment_73_3" and (
                obj.name.startswith(("Входная · ","Ванная · ","Туалет · ","Кухня · ","Ванна","Унитаз · ",
                                     "Верхняя комната · ","Нижняя комната · ","Большая комната · коробка ",
                                     "Большая комната · полотно","Большая комната · ручка",
                                     "Большая комната · основание ручки"))
                or obj.name in ("Пол · прихожая и коридор","Пол · Кухня","Пол · Ванная","Пол · Туалет",
                                "Пол · Комната 17,8 м²","Пол · Комната 14 м² · верхняя",
                                "Пол · Комната 14 м² · нижняя")
            ):
                obj.hide_render=True
                obj.hide_set(True)
            if obj.name=="LosRoomDoorLeaf":
                obj.rotation_mode="XYZ"
                obj.rotation_euler.z=math.radians(24)
            if obj.name=="BedroomDoorLeaf":
                obj.rotation_mode="XYZ"
                obj.rotation_euler.z=math.radians(-44)
    for name,at,look,energy in (
        ("Подсветка кухни для просмотра",(-2.95,3.54,2.56),(-2.94,4.27,.45),56),
        ("Подсветка гостиной для просмотра",(.43,.80,2.59),(.2,2.23,.54),46),
        ("Подсветка комнаты Лося для просмотра",(3.76,.02,2.55),(3.8,1.9,.51),36),
        ("Подсветка спальни для просмотра",(3.56,-3.93,2.54),(3.86,-4.58,.57),39),
    ):
        obj=light(scene,name,"AREA",at,look,energy,(1,.883,.764),1.25)
        scene.collection.objects.unlink(obj)
        context.objects.link(obj)


def main(args):
    rng=random.Random(9383)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    scene=bpy.context.scene
    scene.name="Прихожая и два коридора"
    model=Kitchen({"kitchen_view":args.kitchen_view,"room_view":args.room_view,"entry_view":args.entry_view})
    m=materials(model)
    walls(model,m)
    floors(model,m,rng)
    closet(model,m,CLOSET_X)
    commode(model,m)
    coat_station(model,m,ENTRY_BACK)
    front_door(model,m,ENTRY_X)
    entry_hardware(model,m,ENTRY_X)
    ceiling(model,m,scene)
    probe_data=bpy.data.lightprobes.new("Плоскость отражения зеркала в прихожей","PLANE")
    probe=bpy.data.objects.new("Отражение прихожей",probe_data)
    scene.collection.objects.link(probe)
    probe.location=(-1.674,-.508,1.473)
    probe.rotation_euler=(math.pi/2,0,0)
    probe.scale=(.195,.537,1)
    probe_data.influence_distance=.15
    probe_data.clip_start=.002
    probe_data.show_influence=False
    scene.eevee.use_raytracing=True
    scene.eevee.ray_tracing_method="SCREEN"
    import_context(scene,args.assets)
    scene.world.use_nodes=True
    bg=scene.world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value=(.23,.262,.315,1)
    bg.inputs["Strength"].default_value=.22
    poses=(
        ("01 · От входа к кухне",(-2.43,-1.61,1.52),(-2.51,1.94,1.28),16.6,"corridor-to-kitchen"),
        ("02 · От кухни к прихожей",(-2.53,2.21,1.54),(-2.29,-2.39,1.25),17.0,"corridor-from-kitchen"),
        ("03 · Межкомнатный коридор",(-1.12,-1.67,1.55),(2.10,-1.70,1.35),18.1,"corridor-to-rooms"),
        ("04 · От входа к комнатам",(-3.127,-1.685,1.55),(1.77,-1.68,1.27),13.3,"hall-from-entry"),
        ("05 · От комнат ко входу",(1.50,-1.65,1.50),(-3.30,-1.70,1.32),17.3,"hall-from-rooms"),
        ("06 · Ключница с собакой",(-2.030,-1.21,1.525),(-1.998,-.468,1.493),55,"key-holder"),
    )
    scene.frame_start,scene.frame_end=1,len(poses)
    shots=[]
    for i,(label,at,look,lens,name) in enumerate(poses,1):
        view=camera(scene,label,at,look,lens)
        scene.timeline_markers.new(label,frame=i).camera=view
        shots.append((scene,i,name))
    scene.frame_set(1)
    render_settings(scene,(1040,622))
    scene.view_settings.exposure=.61
    scene.cycles.use_preview_denoising=True
    scene.cycles.preview_samples=20
    scene.cycles.adaptive_threshold=.10

    plan=bpy.data.scenes.new("Прихожая и коридоры · план")
    for name,coll in model.collections.items():
        if not name.startswith(("09","10")):
            plan.collection.children.link(coll)
    plan.world=scene.world
    plan.camera=camera(plan,"06 · Сверху",(-.66,-.48,9.3),(-.66,-.48,0),32)
    plan.camera.rotation_euler=(0,0,-math.pi/2)
    plan.camera.data.type="ORTHO"
    plan.camera.data.ortho_scale=5.86
    light(plan,"Ровный свет плана","AREA",(-1,-1,7.5),(-1,-1,0),330,(1,.954,.878),4.8)
    render_settings(plan,(840,840))
    plan.view_settings.exposure=.35
    plan.cycles.adaptive_threshold=.10
    shots.append((plan,1,"corridors-plan"))

    bpy.context.window.scene=scene
    for screen in bpy.data.screens:
        for editor in screen.areas:
            if editor.type=="VIEW_3D":
                viewport=editor.spaces.active
                viewport.region_3d.view_perspective="CAMERA"
                viewport.shading.type="MATERIAL"
                viewport.shading.use_scene_world=True
                viewport.shading.use_scene_lights=True
                viewport.overlay.show_overlays=False
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version=0
    args.output.parent.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output))
    args.renders.mkdir(exist_ok=True,parents=True)
    for shot,frame,name in shots:
        if args.views and name not in args.views:
            continue
        bpy.context.window.scene=shot
        shot.frame_set(frame)
        shot.cycles.samples=10
        shot.render.resolution_percentage=85
        shot.render.filepath=str(args.renders/(name+".png"))
        bpy.ops.render.render(write_still=True)


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    for flag in ("kitchen_view","room_view","entry_view","assets","output","renders"):
        parser.add_argument("--"+flag.replace("_","-"),type=Path,required=True)
    parser.add_argument("--views",nargs="*")
    main(parser.parse_args(sys.argv[sys.argv.index("--")+1:]))
