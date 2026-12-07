"""Build the Shpilka lounge at game scale, with saved views and a mirror check."""

import argparse
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "kitchen")]
from modeling import Kitchen
from furnishings import bar, casino, lounge, vip, cylinder, curtain, light
from temych_preview import add_temych


WIDTH, DEPTH, HEIGHT = 10.0, 8.0, 3.25
ENTRANCE = (-1.53, .05)
STAGE = (-2.74, -.14)
MIRROR_X = -4.89


def textured_stone(material):
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes.get("Principled BSDF")
    coords = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 2.6
    noise.inputs["Detail"].default_value = 3.0
    noise.inputs["Roughness"].default_value = .67
    links.new(coords.outputs["Object"], noise.inputs["Vector"])
    warp = nodes.new("ShaderNodeVectorMath")
    warp.operation = "SCALE"
    warp.inputs["Scale"].default_value = .41
    links.new(noise.outputs["Color"], warp.inputs[0])
    shifted = nodes.new("ShaderNodeVectorMath")
    shifted.operation = "ADD"
    links.new(coords.outputs["Object"], shifted.inputs[0])
    links.new(warp.outputs[0], shifted.inputs[1])
    fissures = nodes.new("ShaderNodeTexVoronoi")
    fissures.feature = "DISTANCE_TO_EDGE"
    fissures.inputs["Scale"].default_value = 3.2
    links.new(shifted.outputs[0], fissures.inputs["Vector"])
    color = nodes.new("ShaderNodeValToRGB")
    ramp = color.color_ramp
    ramp.elements[0].position = .0
    ramp.elements[0].color = (.116, .063, .056, 1)
    ramp.elements[1].position = .044
    ramp.elements[1].color = (.035, .022, .023, 1)
    ramp.elements.new(.009).color = (.060, .032, .032, 1)
    links.new(fissures.outputs["Distance"], color.inputs["Fac"])
    links.new(color.outputs["Color"], shader.inputs["Base Color"])
    shader.inputs["Coat Weight"].default_value = .34


def worn_finish(material, shade, worn, scale):
    nodes, links = material.node_tree.nodes, material.node_tree.links
    coords = nodes.new("ShaderNodeTexCoord")
    grain = nodes.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = scale
    grain.inputs["Detail"].default_value = 4
    grain.inputs["Roughness"].default_value = .67
    links.new(coords.outputs["Object"],grain.inputs["Vector"])
    tone = nodes.new("ShaderNodeValToRGB")
    tone.color_ramp.elements[0].position = .26
    tone.color_ramp.elements[0].color = (*worn,1)
    tone.color_ramp.elements[1].position = .63
    tone.color_ramp.elements[1].color = (*shade,1)
    links.new(grain.outputs["Fac"],tone.inputs["Fac"])
    links.new(tone.outputs["Color"],nodes.get("Principled BSDF").inputs["Base Color"])


def fabric(material, scale, distance):
    nodes, links = material.node_tree.nodes, material.node_tree.links
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 2.0
    coords = nodes.new("ShaderNodeTexCoord")
    links.new(coords.outputs["Object"], noise.inputs["Vector"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = distance
    bump.inputs["Strength"].default_value = .23
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], nodes.get("Principled BSDF").inputs["Normal"])


def materials(model):
    swatches = {
        "wall": ((.116, .028, .028), .76, 0), "ceiling": ((.052, .026, .027), .77, 0),
        "wood": ((.085, .039, .026), .47, 0), "dark": ((.024, .015, .020), .43, 0),
        "black": ((.009, .008, .012), .42, 0), "grout": ((.047, .027, .027), .70, 0),
        "stone": ((.055, .029, .028), .285, 0), "brass": ((.58, .303, .098), .38, .78),
        "chrome": ((.93, .92, .91), .17, .98), "mirror": ((.94, .94, .94), .018, 1),
        "leather": ((.038, .016, .020), .38, 0), "burgundy": ((.135, .021, .034), .43, 0),
        "velvet": ((.21, .016, .026), .68, 0), "seam": ((.09, .033, .031), .57, 0),
        "pattern": ((.21, .071, .036), .46, .22), "paper": ((.66, .49, .31), .76, 0),
        "scuff": ((.050, .029, .030), .71, 0),
        "bottle_green": ((.10, .22, .09), .27, .16), "bottle_amber": ((.54, .24, .061), .26, .12),
        "bottle_clear": ((.50, .56, .61), .19, .45), "bottle_wine": ((.22, .023, .039), .31, .12),
        "bottle_blue": ((.076, .21, .39), .31, .17),
    }
    result = {key: model.material(key, *value) for key, value in swatches.items()}
    for key, rgb, strength in (
        ("red_led", (1, .007, .025), 5.5), ("warm_led", (1, .31, .088), 3.2),
        ("pink_led", (1, .032, .33), 4.1), ("cyan_led", (.13, .52, 1), 1.8),
        ("sign_glass", (1, .003, .13), 2.4), ("sign_core", (1, .16, .44), 5.1),
        ("screen", (.094, .028, .179), .73), ("cream_led", (1, .67, .37), 1.6),
    ):
        result[key] = model.material(key, rgb, .29, emit=strength)
    textured_stone(result["stone"])
    worn_finish(result["wall"],(.104,.018,.024),(.155,.045,.040),4.6)
    worn_finish(result["leather"],(.034,.012,.018),(.081,.037,.038),15)
    worn_finish(result["brass"],(.52,.25,.078),(.23,.081,.037),11)
    for key, scale, distance in (("wall", 85, .009), ("velvet", 162, .0025),
                                 ("leather", 125, .0014), ("burgundy", 122, .002)):
        fabric(result[key], scale, distance)
    result["velvet"].node_tree.nodes.get("Principled BSDF").inputs["Sheen Weight"].default_value = .36
    return result


def architecture(model, m, rng):
    model.in_collection("01 · Зал 10 × 8 м и вход")
    model.box("Основание плитки", (0, 0, -.076), (10.02, 8.02, .10), m["grout"], .001)
    verts, faces = [], []
    for col in range(13):
        for row in range(10):
            x0, y0 = -5 + col * .8, -4 + row * .8
            x1, y1 = min(x0 + .8, 5), y0 + .8
            i = len(verts)
            verts.extend([(x0+.0017,y0+.0017,0),(x1-.0017,y0+.0017,0),
                          (x1-.0017,y1-.0017,0),(x0+.0017,y1-.0017,0)])
            faces.append((i, i+1, i+2, i+3))
    model.mesh("Пол · полированный тёмный мрамор", verts, faces, m["stone"])
    verts,faces = [],[]
    for x0,x1,y0,y1 in ((-.95,1.24,-3.95,-.6),(1.72,2.77,-2.9,1.52),(-3.92,-3.21,-3.45,-2.58)):
        for _ in range(37):
            x,y = rng.uniform(x0,x1),rng.uniform(y0,y1)
            angle, length = rng.uniform(-1.5,1.5),rng.uniform(.02,.13)
            d = Vector((math.cos(angle),math.sin(angle),0))*length
            width = Vector((-d.y,d.x,0))*rng.uniform(.015,.047)
            p = Vector((x,y,.0013))
            i = len(verts)
            verts.extend((p-d/2,p+width,p+d/2,p-width))
            faces.append((i,i+3,i+2,i+1))
    model.mesh("Неглубокие потёртости на проходах",verts,faces,m["scuff"])
    for x in (-5.08, 5.08):
        model.box("Продольная стена", (x, 0, HEIGHT/2), (.16, 8.16, HEIGHT), m["wall"], .005)
        model.box("Тёмный цоколь", (x*.979, 0, .081), (.07, 8.12, .16), m["wood"], .006)
    model.box("Стена за VIP-кабинами", (0, 4.08, HEIGHT/2), (10.32, .16, HEIGHT), m["wall"], .005)
    for a, b in ((-5.0, ENTRANCE[0]), (ENTRANCE[1], 5.0)):
        model.box("Стена у центрального входа", ((a+b)/2, -4.08, HEIGHT/2), (b-a, .16, HEIGHT), m["wall"], .005)
        model.box("Плинтус у входа", ((a+b)/2, -3.985, .081), (b-a, .065, .16), m["wood"], .006)
    x = sum(ENTRANCE)/2
    model.box("Перемычка над входом", (x,-4.08,2.77), (1.58,.16,.96), m["wall"], .006)
    for edge in ENTRANCE:
        model.box("Тёмная дубовая стойка входа", (edge,-4.07,1.16), (.104,.29,2.32), m["wood"], .016)
        model.box("Латунная вставка в стойку", (edge,-3.915,1.16), (.026,.011,2.28), m["brass"], .003)
    model.box("Переплёт дверной рамы", (x,-4.07,2.30), (1.68,.29,.12), m["wood"], .012)
    model.box("Мраморная ступень входа", (x,-4.26,-.016), (1.54,.56,.035), m["stone"], .004)
    model.box("Пол короткого тамбура",(x,-4.70,-.041),(1.72,1.45,.08),m["stone"],.004)
    model.box("Тёмная перегородка тамбура",(x,-5.43,1.37),(1.71,.14,2.74),m["dark"],.005)
    for edge in ENTRANCE:
        model.box("Боковая стена тамбура",(edge,-4.72,1.37),(.16,1.44,2.74),m["dark"],.005)


def neon_sign(model,m):
    model.in_collection("08 · Неоновая вывеска")
    from mathutils.geometry import interpolate_bezier
    # Centre lines traced from the supplied lettering and heel reference.
    paths = [
        [(161,505),(125,539,53,543,63,483),(83,411,212,303,274,331),
         (367,366,184,557,177,628),(163,716,265,613,305,560),
         (358,487,403,391,428,376),(391,452,299,562,309,616),
         (324,688,421,568,453,513),(499,434,526,375,546,360),
         (509,428,411,554,431,604),(450,648,510,568,547,491)],
        [(506,601),(528,557,575,472,602,485),(632,502,567,560,576,583),
         (587,616,639,548,671,486),(650,533,628,576,647,583),
         (674,593,714,513,736,478),(720,512,685,577,709,576),
         (726,577,742,555,748,540),(727,590,762,581,793,527),
         (815,490,830,460,840,460),(825,494,795,561,826,563),
         (844,564,861,539,877,513)],
        [(902,453),(879,472,848,530,870,547),(898,571,950,529,929,506),
         (905,485,886,509,900,511),(944,519,964,487,991,443),
         (974,474,961,507,949,550),(961,524,985,481,1006,479),
         (1039,433,1062,433,1045,459),(1011,475,989,488,990,501),
         (1003,561,1023,550,1051,522)],
        [(1158,433),(1139,412,1105,412,1072,462),(1037,518,1058,554,1091,523),
         (1123,495,1143,450,1158,433),(1141,473,1105,521,1135,525),
         (1152,526,1168,503,1182,486)],
        [(324,788),(351,684,626,651,804,632),(932,617,1065,632,1179,648),
         (1236,658,1243,594,1273,529),(1294,482,1337,458,1361,444),
         (1401,419,1378,369,1347,337),(1285,350,1254,468,1209,549),
         (1192,580,1167,591,1145,579),(1116,594,1064,609,1048,621),
         (1077,636,1121,632,1179,648)],
        [(1361,444),(1340,475,1342,553,1336,653)],
    ]

    def at(x,y,offset):
        return Vector((2.02-(x-720)*.00235,-3.973+offset,2.19+(542-y)*.00235))

    for path in paths:
        start = at(*path[0],.024)
        points = [start]
        for ax,ay,bx,by,x,y in path[1:]:
            end = at(x,y,.024)
            points.extend(interpolate_bezier(start,at(ax,ay,.024),at(bx,by,.024),end,10)[1:])
            start = end
        model.tube("Малиновое стекло рукописной вывески",points,.025,m["sign_glass"],12)
        model.tube("Розово-белая сердцевина неона",[p+Vector((0,.019,0)) for p in points],.011,m["sign_core"],9)
    for x,y in ((176,384),(95,532),(329,642),(475,713),(1119,428),(1182,652),(1341,374)):
        p = at(x,y,.010)
        model.tube("Латунный крепёж неона",[p,p+Vector((0,.037,0))],.020,m["brass"],12)
    for x in (1.13,2.80):
        light(model,"Розовый отсвет вывески",(x,-3.71,2.13),(x,-4,2.13),14,(1,.023,.24),.83)


def stage(model, m):
    model.in_collection("03 · Круглая сцена, шест и зеркальная стена")
    x, y = STAGE
    center = (x, y, 0)
    cylinder(model,"Нижняя круглая ступень",center,1.50,.093,m["wood"],96)
    cylinder(model,"Круглая сцена · латунный борт",(x,y,.092),1.31,.228,m["brass"],96)
    cylinder(model,"Круглая сцена · тёмный мрамор",(x,y,.321),1.307,.028,m["stone"],96)
    for radius,z in ((1.486,.079),(1.312,.317)):
        model.ring("Красный свет по кругу сцены",(x,y,z),radius,.012,m["red_led"],sides=120)
    cylinder(model,"Крепление шеста к сцене",(x,y,.35),.087,.025,m["chrome"],36)
    cylinder(model,"Шест Ø 45 мм",(x,y,.372),.0225,2.74,m["chrome"],36)
    cylinder(model,"Верхнее крепление шеста",(x,y,3.11),.093,.040,m["chrome"],48)
    model.box("Подиум вдоль стены зеркал",(-4.52,.04,.12),(.88,4.7,.24),m["stone"],.016)
    model.box("Красная кромка подиума",(-4.073,.04,.17),(.015,4.68,.019),m["red_led"],.004)
    model.box("Подложка зеркальной стены",(MIRROR_X-.036,.04,1.68),(.07,4.20,2.61),m["black"],.006)
    for row in range(5):
        for col in range(8):
            cy = .04 - 4.16/2 + (col+.5)*.52
            cz = .40 + (row+.5)*.512
            model.pane("Серебряное зеркало сцены",(MIRROR_X,cy,cz),(0,.514,0),(0,0,.506),m["mirror"])
    for yedge in (-2.06,2.14):
        model.box("Латунная кромка зеркал",(MIRROR_X+.009,yedge,1.69),(.036,.024,2.62),m["brass"],.004)
    model.box("Карниз над зеркалами",(MIRROR_X-.01,.04,3.01),(.17,4.28,.11),m["wood"],.007)
    for sign, yedge in ((-1,-2.33),(1,2.40)):
        curtain(model,m,(-4.72,yedge,2.98),.69,2.76,sign,math.pi/2)
        model.curve("Низкая дуга красной подсветки",[(x-.26,y+sign*1.41,.039),
                    (-3.05,y+sign*1.96,.039),(-4.29,y+sign*2.08,.039),
                    (-4.65,y+sign*2.09,.039)],.013,m["red_led"])
    data = bpy.data.lightprobes.new("Плоскость отражения сцены", "PLANE")
    probe = bpy.data.objects.new("Плоскость отражения сцены", data)
    model.collection.objects.link(probe)
    probe.location = (MIRROR_X+.012,.04,1.68)
    probe.rotation_euler.y = math.pi/2
    probe.scale = (1.29,2.1,1)
    data.influence_distance, data.clip_start = .20, .006
    data.show_influence = False


def ceiling(model, m, rng):
    model.in_collection("09 · Потолок, прожекторы и зеркальный шар")
    model.box("Шоколадный потолок",(0,0,HEIGHT+.06),(10.32,8.32,.12),m["ceiling"],.007)
    for x in (-4.66, 4.66):
        model.box("Глубокий потолочный карниз",(x,0,3.142),(.66,8.02,.216),m["wood"],.010)
        model.box("Красная лента на карнизе",(x-math.copysign(.34,x),0,3.245),(.024,7.44,.029),m["red_led"],.004)
    for y in (-3.69,3.69):
        model.box("Поперечная потолочная балка",(0,y,3.142),(8.70,.60,.216),m["wood"],.010)
        model.box("Красная лента на балке",(0,y-math.copysign(.309,y),3.245),(8.64,.025,.029),m["red_led"],.004)
    for x in (-2.03,1.81):
        model.box("Кессонная балка",(x,0,3.178),(.29,6.8,.145),m["ceiling"],.005)
        model.box("Чёрный трек прожекторов",(x,0,3.094),(.075,6.46,.036),m["black"],.003)
        for y in (-2.41,-.80,.92,2.47):
            cylinder(model,"Корпус трекового прожектора",(x,y,2.951),.081,.13,m["black"],20)
            cylinder(model,"Розовая линза трекового прожектора",(x,y,2.947),.064,.009,m["pink_led"],20)
    model.tube("Подвес зеркального шара",[(.40,.23,3.23),(.40,.23,2.98)],.011,m["brass"],10)
    sphere_tiles(model,m,(.40,.23,2.70),.273,rng)
    for x, y in ((-3.73,-2.95),(2.14,-2.84),(2.56,1.87)):
        model.tube("Латунная трубка подвеса",[(x,y,3.24),(x,y,2.87)],.010,m["brass"],10)
        model.lathe("Фигурный латунный плафон",(x,y,2.62),[(0,.045),(.036,.125),(.068,.150),
                    (.123,.142),(.210,.078),(.248,.028)],m["brass"],22)
        model.egg("Янтарный свет плафона",(x,y,2.686),(.235,.235,.094),m["warm_led"])
        for i in range(12):
            a = math.tau*i/12
            model.tube("Ребро стеклянного плафона",[(x+.048*math.cos(a),y+.048*math.sin(a),2.626),
                       (x+.151*math.cos(a),y+.151*math.sin(a),2.693),
                       (x+.028*math.cos(a),y+.028*math.sin(a),2.87)],.004,m["chrome"],5)


def sphere_tiles(model, m, center, radius, rng):
    c = Vector(center)
    for row in range(17):
        lat = math.pi*((row+.5)/17-.5)
        count = max(6, round(35*math.cos(lat)))
        points,faces = [],[]
        for i in range(count):
            phi = math.tau*(i+.5*(row%2))/count
            index = len(points)
            for dx,dy in ((-1,-1),(1,-1),(1,1),(-1,1)):
                t = phi+dx*math.pi/count*.927
                p = lat+dy*math.pi/34*.927
                points.append(c+Vector((math.cos(p)*math.cos(t),math.cos(p)*math.sin(t),math.sin(p)))*radius)
            faces.append(tuple(range(index,index+4)))
        model.mesh("Зеркальная мозаика шара",points,faces,m["mirror"] if rng.random()>.15 else m["chrome"])


def lighting(model, m):
    model.in_collection("10 · Свет зала")
    light(model,"Красная заливка зала",(.30,-.45,3.13),(.25,.55,0),76,(1,.18,.27),2.55)
    light(model,"Медный свет от входа",(-.40,-3.65,2.66),(0,1.2,.95),42,(1,.33,.15),2.1)
    light(model,"Рассеянный розовый свет у сцены",(.39,-.37,2.73),(-2.87,-.13,1.07),47,(1,.30,.45),1.65)
    light(model,"Розовый круг сцены",(-2.91,-.44,3.09),(*STAGE,.35),66,(1,.052,.25),.57)
    light(model,"Второй прожектор сцены",(-3.41,1.34,2.96),(*STAGE,.78),45,(.75,.057,1),.52)
    light(model,"Малиновая окантовка зеркал",(-4.30,-.04,3.10),(-4.89,.12,1.5),31,(1,.11,.24),1.75)
    light(model,"Малиновый свет на пол",(1.37,-2.8,2.99),(1.16,-1.7,.0),31,(1,.056,.21),1.48)
    light(model,"Подсветка корпуса автомата",(-4.33,-2.90,1.95),None,7,(.45,.11,1),.13,"POINT")
    for x, y in ((-3.73,-2.95),(2.14,-2.84),(2.56,1.87)):
        light(model,"Тёплое свечение подвеса",(x,y,2.57),None,13,(1,.49,.21),.16,"POINT")


def camera(scene, name, at, aim, lens, collection=None):
    data = bpy.data.cameras.new(name)
    obj = bpy.data.objects.new(name, data)
    (collection or scene.collection).objects.link(obj)
    obj.location = at
    obj.rotation_euler = (Vector(aim)-Vector(at)).to_track_quat("-Z","Y").to_euler()
    data.lens = lens
    data.clip_start = .04
    scene.camera = obj
    return obj


def configure(scene, size):
    scene.unit_settings.system = "METRIC"
    scene.render.engine = "CYCLES"
    scene.render.resolution_x,scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.threads_mode, scene.render.threads = "FIXED", 8
    scene.render.image_settings.file_format = "PNG"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.cycles.preview_samples = 12
    scene.cycles.adaptive_threshold = .085
    scene.cycles.max_bounces = 8
    scene.cycles.glossy_bounces = 5
    scene.eevee.use_raytracing = True
    scene.eevee.ray_tracing_method = "SCREEN"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = .20


def build(args):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    scene = bpy.context.scene
    scene.name = "Шпилька · зал"
    scene["Чистая площадь зала, м²"] = WIDTH*DEPTH
    scene["Высота игровой модели Темыча, м"] = 1.68
    scene.world.use_nodes = True
    bg = scene.world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (.20,.10,.13,1)
    bg.inputs["Strength"].default_value = .18
    model = Kitchen({})
    rng = random.Random(1903)
    m = materials(model)
    architecture(model,m,rng)
    stage(model,m)
    lounge(model,m)
    vip(model,m)
    bar(model,m,rng)
    casino(model,m,args.font,args.reel_photos)
    neon_sign(model,m)
    ceiling(model,m,rng)
    lighting(model,m)
    model.in_collection("11 · Точки уровня")
    for name, pos, angle in (("PlayerSpawn",(-.70,-3.49,.02),0),
                             ("CasinoInteract",(-3.70,-2.89,.02),math.pi/2),
                             ("StageCenter",(*STAGE,.35),0)):
        obj = bpy.data.objects.new(name,None)
        model.collection.objects.link(obj)
        obj.location = pos
        obj.rotation_euler.z = angle
        obj.empty_display_type, obj.empty_display_size = "ARROWS", .25
    configure(scene,(1120,680))
    views = []
    for frame, name, slug, at, look, lens in (
        (1,"01 · От входа к VIP","entrance",(-.75,-4.45,1.64),(.08,2.81,1.34),17.8),
        (2,"02 · От бара к сцене","stage",(3.35,-.28,1.81),(-3.70,.02,1.30),18.6),
        (3,"03 · Казино друзей","casino",(-2.52,-3.58,1.54),(-4.52,-2.77,1.10),22.0),
    ):
        cam = camera(scene,name,at,look,lens)
        scene.timeline_markers.new(name,frame=frame).camera = cam
        views.append((scene,frame,slug))
    scene.frame_start,scene.frame_end = 1,3
    scene.frame_set(1)

    plan = bpy.data.scenes.new("Шпилька · вид сверху")
    plan.world = scene.world
    for name, coll in model.collections.items():
        if not name.startswith(("09","11")):
            plan.collection.children.link(coll)
    bpy.context.window.scene = plan
    model.in_collection("Свет для плана")
    light(model,"Мягкий свет сверху",(0,0,9.1),(0,0,0),450,(1,.82,.71),6.2)
    plan.camera = camera(plan,"04 · План зала",(0,0,13),(0,0,0),40)
    plan.camera.rotation_euler = (0,0,0)
    plan.camera.data.type = "ORTHO"
    plan.camera.data.ortho_scale = 11.15
    configure(plan,(1100,945))
    views.append((plan,1,"plan"))

    proof = bpy.data.scenes.new("Шпилька · Темыч и зеркало")
    proof.world = scene.world
    for coll in scene.collection.children:
        proof.collection.children.link(coll)
    bpy.context.window.scene = proof
    model.in_collection("Темыч · сверка масштаба 1,68 м")
    add_temych(model.collection,args.character,args.character_texture,(-3.58,-.26,.352))
    light(model,"Мягкий свет для проверки отражения",(-1.85,-1.40,2.88),(-3.52,-.22,1.24),40,(1,.44,.38),1.08)
    camera(proof,"05 · Зеркало с Темычем",(-.83,1.11,1.62),(-4.63,.02,1.44),24.5)
    configure(proof,(1040,686))
    views.append((proof,1,"mirror"))

    bpy.context.window.scene = scene
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                space = area.spaces.active
                space.region_3d.view_perspective = "CAMERA"
                space.shading.type = "MATERIAL"
                space.shading.use_scene_world = True
                space.shading.use_scene_lights = True
                space.overlay.show_overlays = False
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    args.output.parent.mkdir(exist_ok=True,parents=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output))
    args.renders.mkdir(exist_ok=True,parents=True)
    for shot, frame, name in views:
        if args.views and name not in args.views:
            continue
        bpy.context.window.scene = shot
        shot.frame_set(frame)
        shot.cycles.samples = args.samples
        shot.render.resolution_percentage = args.preview_scale
        shot.render.filepath = str(args.renders/(name+".png"))
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ("character","character-texture","font","output","renders"):
        parser.add_argument("--"+name,type=Path,required=True)
    parser.add_argument("--reel-photos",type=Path,nargs=3,required=True)
    parser.add_argument("--views",nargs="*")
    parser.add_argument("--samples",type=int,default=19)
    parser.add_argument("--preview-scale",type=int,default=100)
    build(parser.parse_args(sys.argv[sys.argv.index("--")+1:]))
