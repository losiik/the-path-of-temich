"""Model Los's bedroom in the apartment's existing coordinates."""

import argparse
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "kitchen"))
sys.path.insert(0, str(HERE))
from modeling import Kitchen, TAU
from furnishings import bed, chandelier, desk, dresser, printer, shelves


ORIGIN = Vector((3.5713049, -1.6554, 0))
HALF_WIDTH, DEPTH, HEIGHT = 1.52985, 4.65, 2.70


def textured(model, name, color, roughness, scale, grain_scale=None):
    material = model.material(name, color, roughness)
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes.get("Principled BSDF")
    coordinates = nodes.new("ShaderNodeTexCoord")
    mapping = nodes.new("ShaderNodeVectorMath")
    mapping.operation = "MULTIPLY"
    mapping.inputs[1].default_value = grain_scale or (1, 1, 1)
    links.new(coordinates.outputs["Object"], mapping.inputs[0])
    grain = nodes.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = scale
    grain.inputs["Detail"].default_value = 2.5
    links.new(mapping.outputs[0], grain.inputs["Vector"])
    variation = nodes.new("ShaderNodeValToRGB")
    variation.color_ramp.elements[0].position = .13
    variation.color_ramp.elements[0].color = (*(c * .73 for c in color), 1)
    variation.color_ramp.elements[1].position = .88
    variation.color_ramp.elements[1].color = (*(min(c * 1.23, 1) for c in color), 1)
    links.new(grain.outputs["Fac"], variation.inputs[0])
    links.new(variation.outputs["Color"], shader.inputs["Base Color"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = .18
    bump.inputs["Distance"].default_value = .00055 if grain_scale else .0012
    links.new(grain.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return material


def materials(model):
    surfaces = {
        "grey": ((.46, .43, .405), .87, 52, None),
        "blue": ((.046, .114, .145), .88, 42, None),
        "oak": ((.39, .186, .069), .44, 43, (2.9, .18, 2.6)),
        "ash": ((.55, .391, .255), .51, 45, (2.7, .15, 2.9)),
        "honey": ((.41, .177, .058), .46, 37, (2.6, 2.3, .15)),
        "dark_wood": ((.112, .065, .038), .46, 42, (2.8, .21, 2.4)),
        "navy": ((.033, .059, .131), .94, 122, None),
        "cream": ((.65, .49, .325), .87, 132, None),
        "curtain": ((.032, .095, .118), .91, 128, None),
        "seat": ((.032, .029, .028), .71, 142, None),
        "welt": ((.70, .62, .49), .66, 150, None),
    }
    m = {key: textured(model, key, color, rough, scale, grain)
         for key, (color, rough, scale, grain) in surfaces.items()}
    simple = {
        "white": ((.83, .80, .74), .52, 0),
        "trim": ((.80, .76, .68), .61, 0),
        "black": ((.021, .023, .026), .40, .15),
        "rubber": ((.010, .011, .012), .8, 0),
        "graphite": ((.052, .057, .061), .45, .26),
        "screen": ((.014, .016, .020), .29, .20),
        "steel": ((.41, .41, .405), .30, .82),
        "bronze": ((.25, .17, .091), .38, .82),
        "cloth_line": ((.055, .144, .17), .85, 0),
        "paper": ((.66, .55, .39), .82, 0),
        "letter": ((.61, .554, .44), .63, .12),
        "blue_spool": ((.024, .17, .46), .44, .12),
        "army": ((.19, .211, .108), .61, .19),
        "airframe": ((.58, .54, .49), .37, .39),
    }
    for key, (color, rough, metal) in simple.items():
        m[key] = model.material(key, color, rough, metal)
    m["floors"] = [
        textured(model, f"Дубовый паркет · тон {i + 1}",
                 (.42 * gain, .189 * gain, .065 * gain), .36 + i * .017, 36, (2.95, .18, 2.0))
        for i, gain in enumerate((.76, .85, .91, .99, 1.04, 1.11, 1.17))
    ]
    m["book"] = [
        textured(model, f"Тканевый переплёт {i + 1}", color, .86, 85)
        for i, color in enumerate(((.068, .087, .108), (.228, .089, .052), (.29, .185, .091),
                                   (.17, .21, .22), (.16, .168, .102), (.37, .298, .20),
                                   (.085, .09, .101), (.29, .071, .052)))
    ]
    m["bulb"] = model.material("Тёплое стекло ламп", (1, .83, .58), .29, emit=4.0)
    m["lcd"] = model.material("Синий экран принтера", (.038, .138, .30), .4, emit=.45)
    return m


def architecture(model, m, rng):
    w, d, h = HALF_WIDTH, DEPTH, HEIGHT
    model.in_collection("01 · Стены, паркет и окно")
    model.box("Основа пола", (0, d/2, -.028), (2*w + .02, d + .02, .055), m["dark_wood"], .001)
    rows = 30
    stride = 2*w / rows
    for row in range(rows):
        x = -w + (row + .5) * stride
        edge = 0.0
        while edge < d - .001:
            length = min(d - edge, rng.uniform(.26, .95) if edge == 0 else rng.uniform(.72, 1.43))
            if d - edge - length < .065:
                length = d - edge
            model.box("Отдельная паркетная планка", (x, edge + length/2, .007),
                      (stride - .0013, length - .0015, .014), rng.choice(m["floors"]), .0011)
            edge += length

    left = -w - .047
    model.box("Сине-зелёная стена", (w + .047, d/2, h/2), (.094, d + .16, h), m["blue"], .001)
    model.box("Стена за кроватью", (0, -.048, h/2), (2*w, .096, h), m["grey"], .001)
    opening_low, opening_high = .094, 1.105
    for low, high in ((0, opening_low), (opening_high, d)):
        model.box("Серая стена у двери", (left, (low+high)/2, h/2),
                  (.094, high-low, h), m["grey"], .001)
    model.box("Стена над дверью", (left, (opening_low+opening_high)/2, 2.405),
              (.094, opening_high-opening_low, .59), m["grey"], .001)

    sill, lintel, window_width = .883, 2.219, 1.19
    for side in (-1, 1):
        model.box("Простенок по краям окна", (side*(w+window_width/2)/2, d+.076, h/2),
                  (w-window_width/2, .152, h), m["grey"], .001)
    for low, high in ((0, sill), (lintel, h)):
        model.box("Простенок под или над окном", (0, d+.076, (low+high)/2),
                  (window_width, .152, high-low), m["grey"], .001)

    for x, low, high in ((w-.014, 0, d), (-w+.014, 0, opening_low), (-w+.014, opening_high, d)):
        model.box("Дубовый плинтус", (x, (low+high)/2, .057), (.029, high-low, .089), m["honey"], .004)
    for y in (.014, d-.014):
        model.box("Дубовый плинтус", (0, y, .057), (2*w-.058, .029, .089), m["honey"], .004)
    for z, profile in ((h-.016, .041), (h-.044, .024), (h-.060, .012)):
        for x in (-w+profile/2, w-profile/2):
            model.box("Профиль потолочного карниза", (x, d/2, z), (profile, d, .028), m["trim"], .005)
        for y in (profile/2, d-profile/2):
            model.box("Профиль потолочного карниза", (0, y, z), (2*w-2*profile, profile, .028), m["trim"], .005)

    for stripe in range(7):
        for column in range(9):
            y = .12 + column*.47 + rng.uniform(-.11, .13)
            z = .31 + stripe*.315 + rng.uniform(-.10, .12)
            if rng.random() < .28:
                continue
            length = rng.uniform(.115, .40)
            coords = [(w-.0007, y, z), (w-.0007, y+length*.48, z+length*.30),
                      (w-.0007, y+length, z+length*.04)]
            model.tube("Тонкий геометрический рисунок синей стены", coords, .00065, m["cloth_line"], 4)

    model.in_collection("02 · Потолок")
    model.box("Матовый потолок", (0, d/2, h + .028), (2*w + .08, d + .08, .056), m["trim"], .003)
    return opening_low, opening_high, sill, lintel, window_width


def window_and_curtains(model, m, sill, lintel, width):
    d = DEPTH
    model.in_collection("03 · Оконная рама и шторы")
    center, height = (sill+lintel)/2, lintel-sill
    for x in (-width/2+.028, 0, width/2-.028):
        model.box("Белый вертикальный оконный профиль", (x, d+.065, center), (.053, .105, height), m["white"], .004)
    for z in (sill+.032, lintel-.031):
        model.box("Белый горизонтальный оконный профиль", (0, d+.065, z), (width, .108, .058), m["white"], .004)
    for x in (-.507, -.047, .047, .507):
        model.box("Узкая резинка стеклопакета", (x, d+.025, center), (.007, .017, height-.109), m["graphite"], .001)
    model.box("Белый подоконник", (0, d-.012, sill-.006), (width+.13, .315, .049), m["white"], .006)
    for x in (-.076, .075):
        model.curve("Короткая белая ручка окна", [(x,d+.012,1.51),(x,d-.026,1.51),
                    (x,d-.025,1.555),(x,d-.027,1.612)], .012, m["white"])

    glass = bpy.data.materials.new("Лёгкое отражение в стекле окна")
    glass.use_nodes = True
    nodes = glass.node_tree.nodes
    links = glass.node_tree.links
    mix = nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = .025
    clear = nodes.new("ShaderNodeBsdfTransparent")
    gloss = nodes.new("ShaderNodeBsdfGlossy")
    gloss.inputs["Roughness"].default_value = .07
    links.new(clear.outputs[0], mix.inputs[1])
    links.new(gloss.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], nodes.get("Material Output").inputs["Surface"])
    for x in (-.275, .275):
        model.pane("Оконное стекло", (x,d+.06,center), (.494,0,0), (0,0,height-.105), glass)

    y = d-.271
    rod_z = 2.505
    model.tube("Бронзовый карниз штор", [(-.925,y,rod_z),(.925,y,rod_z)], .014, m["bronze"], 24)
    for x in (-.923, .923):
        model.egg("Шар на конце карниза", (x,y,rod_z), (.057,.052,.054), m["bronze"])
        model.tube("Кронштейн карниза", [(x*.90,d+.004,rod_z),(x*.90,y,rod_z)], .011, m["bronze"], 12)
    for side in (-1, 1):
        verts, faces, uvs = [], [], []
        width_segments, drop_segments = 70, 38
        for row in range(drop_segments+1):
            v = row/drop_segments
            gust = math.sin(v*3.2)
            for col in range(width_segments+1):
                u = col/width_segments
                fold = 6.7 * TAU*u + .47*math.sin(13*u+.8) + .31*math.sin(v*4+u*5)
                x = side*(.400 + .417*u - .04*v + .019*math.sin(5.5*v+u))
                depth = y + .021 + (.025+.016*v)*math.cos(fold) + .014*gust*math.sin(u*math.pi)
                z = 2.458 - 1.646*v + .013*(v**6)*math.sin(fold+1)
                verts.append((x,depth,z))
                uvs.append((u,1-v))
        for row in range(drop_segments):
            for col in range(width_segments):
                i = row*(width_segments+1)+col
                faces.append((i,i+1,i+width_segments+2,i+width_segments+1))
        curtain = model.mesh("Плотная штора со складками", verts, faces, m["curtain"], uvs, smooth=True)
        solid = curtain.modifiers.new("Толщина подшитого полотна", "SOLIDIFY")
        solid.thickness = .0028
        for ring in range(7):
            x = side*(.403 + .067*ring)
            model.ring("Кольцо шторы", (x,y,rod_z-.002), .024, .0030, m["bronze"],
                       (0, math.pi/2, 0), 22)


def door_and_signs(model, m, low, high):
    model.in_collection("04 · Дверь с наклейками")
    w = HALF_WIDTH
    for y in (low, high):
        model.box("Дубовый наличник двери", (-w+.022,y,1.051), (.054,.073,2.102), m["honey"], .005)
    model.box("Дубовая верхняя обвязка двери", (-w+.022,(low+high)/2,2.106),
              (.054,high-low+.073,.075), m["honey"], .006)
    model.box("Порог двери комнаты", (-w,(low+high)/2,.022), (.21,high-low,.027), m["honey"], .003)
    pivot = bpy.data.objects.new("Петля входной двери комнаты", None)
    model.collection.objects.link(pivot)
    pivot.location = (-w+.052,low+.046,0)
    pivot.rotation_euler.z = math.radians(24)
    pieces = len(model.meshes)
    width = high-low-.094
    model.box("Полотно медового цвета", (width/2,0,1.045), (width,.041,2.034), m["honey"], .008)
    for side in (-1, 1):
        x, y = width-.075, side*.023
        model.tube("Круглая розетка дверной ручки", [(x,y,1.013),(x,y+side*.012,1.013)],
                   .023, m["bronze"], 20)
        model.curve("Изогнутая дверная ручка", [(x,y+side*.01,1.015),(x,y+side*.068,1.02),
                    (x-.046,y+side*.065,1.008),(x-.092,y+side*.055,1.013)], .010, m["steel"])
    for z in (.30,1.76):
        model.tube("Стальная петля", [(.017,0,z-.058),(.017,0,z+.058)], .013, m["steel"], 16)

    stickers = [
        ("НЕ ВЛЕЗАЙ! УБЬЁТ", [(855,249),(936,252),(855,292),(935,292)], (290,144), .53, 1.67, .318,.148),
        ("Три значка", [(854,297),(937,299),(853,325),(936,326)], (302,102), .53, 1.54, .318,.103),
        ("Высокое напряжение · Опасная зона", [(854,331),(938,333),(853,356),(937,357)], (310,98), .53, 1.419, .318,.095),
    ]
    for label, corners, size, x, z, width, height in stickers:
        texture = model.sample(label, "bed", corners, size)
        material = model.material(label, (.60,.55,.49), .63, texture=texture)
        for side in (-1,1):
            model.pane(label, (x,side*.0215,z), (-side*width,0,0),(0,0,height), material)
    for piece in model.meshes[pieces:]:
        piece.parent = pivot


def wall_art(model, m):
    model.in_collection("05 · Картины и комод")
    for name, y, z, w, h, corners in (
        ("Горный ручей", 2.91, 1.66, .60, .77, [(1149,127),(1254,84),(1148,303),(1254,306)]),
        ("Тропа в лесу", 2.24, 1.64, .31, .56, [(1057,194),(1105,182),(1057,308),(1106,303)]),
    ):
        x = -HALF_WIDTH
        model.box("Рама · "+name, (x+.014,y,z), (.048,w+.058,h+.059), m["ash"], .006)
        model.box("Паспарту · "+name, (x+.040,y,z), (.008,w+.018,h+.019), m["trim"], .001)
        texture = model.sample(name, "bed", corners, (360,500))
        mat = model.material(name, (.37,.33,.28), .66, texture=texture)
        model.pane(name, (x+.046,y,z), (0,w,0),(0,0,h), mat)
    dresser(model, m)


def exterior(model, m, rng):
    model.in_collection("10 · Двор в сумерках")
    sky = bpy.data.materials.new("Синие сумерки над городом")
    sky.use_nodes = True
    nodes = sky.node_tree.nodes
    links = sky.node_tree.links
    uv = nodes.new("ShaderNodeTexCoord")
    split = nodes.new("ShaderNodeSeparateXYZ")
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = .20
    ramp.color_ramp.elements[0].color = (.15,.19,.33,1)
    ramp.color_ramp.elements[1].position = .95
    ramp.color_ramp.elements[1].color = (.018,.053,.129,1)
    emission = nodes.new("ShaderNodeEmission")
    emission.inputs["Strength"].default_value = .65
    links.new(uv.outputs["UV"], split.inputs[0])
    links.new(split.outputs["Y"], ramp.inputs[0])
    links.new(ramp.outputs[0], emission.inputs[0])
    links.new(emission.outputs[0], nodes.get("Material Output").inputs["Surface"])
    model.pane("Градиент сумеречного неба", (0,53,4), (124,0,0),(0,0,36), sky)
    concrete = [model.material("Фасад в вечерней дымке", color, .91, emit=.045)
                for color in ((.10,.129,.19),(.17,.185,.257),(.074,.10,.163))]
    panes = [model.material("Вечерние окна соседних домов", color, .60, emit=strength)
             for color, strength in (((.061,.12,.19),.14),((.45,.31,.15),.88),
                                      ((.86,.55,.28),1.25),((.21,.35,.48),.43))]
    for bx, by, top, size in ((-8.0,28,3.8,5.5),(-1.3,31,3.7,6.1),(5.4,36,5.2,6),
                              (12.0,41,9.3,7),(-14,38,7.4,6.6)):
        base = -6
        model.box("Силуэт многоэтажного дома", (bx,by,(top+base)/2), (size,2.25,top-base),
                  rng.choice(concrete), .018)
        for floor in range(10):
            z = base + (floor+.59)*(top-base)/10
            for col in range(7):
                x = bx + (col-3)*size*.124
                mat = rng.choices(panes, weights=(.70,.13,.06,.11))[0]
                model.pane("Окно соседнего дома", (x,by-1.128,z), (.43,0,0),(0,0,.49), mat)
    tree = model.material("Сумеречный силуэт листвы", (.029,.046,.054), .96, emit=.19)
    for j in range(19):
        x = -14+j*1.6
        model.egg("Тёмные кроны во дворе", (x, 18+rng.uniform(-1.0,3.8), rng.uniform(-5,-1.75)),
                  (rng.uniform(1.7,3.3),rng.uniform(1.6,3),rng.uniform(2.2,4.4)), tree)


def camera(scene, name, at, aim, lens):
    data = bpy.data.cameras.new(name)
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = Vector(at) + ORIGIN
    obj.rotation_euler = (Vector(aim)-Vector(at)).to_track_quat("-Z","Y").to_euler()
    data.lens = lens
    data.clip_start = .019
    return obj


def area(scene, name, at, aim, watts, color, size):
    data = bpy.data.lights.new(name, "AREA")
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = Vector(at) + ORIGIN
    obj.rotation_euler = (Vector(aim)-Vector(at)).to_track_quat("-Z","Y").to_euler()
    data.energy, data.color, data.shape, data.size = watts, color, "DISK", size
    return obj


def render_settings(scene, size):
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.cycles.preview_samples = 12
    scene.cycles.max_bounces = 7
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 8
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = -.32


def build(args):
    rng = random.Random(4637)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    scene = bpy.context.scene
    scene.name = "Комната Лося"
    model = Kitchen({"bed": args.bed})
    m = materials(model)
    low, high, sill, lintel, width = architecture(model, m, rng)
    window_and_curtains(model, m, sill, lintel, width)
    door_and_signs(model, m, low, high)
    wall_art(model, m)
    desk(model, m)
    shelves(model, m, rng)
    bed(model, m)
    printer(model, m)
    chandelier(model, m)
    exterior(model, m, rng)
    for coll in model.collections.values():
        for obj in coll.objects:
            if obj.parent is None:
                obj.location += ORIGIN

    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (.20,.25,.43,1)
    background.inputs["Strength"].default_value = .23
    area(scene,"Мягкий свет люстры",(0,2.46,2.40),(0,2.42,.18),142,(1,.86,.72),1.23)
    area(scene,"Отражение света от потолка",(0,2.46,2.36),(0,2.46,2.70),34,(1,.82,.64),.66)
    area(scene,"Сумеречный свет из окна",(0,4.78,1.75),(0,2.60,.62),28,(.46,.65,1),1.1)
    area(scene,"Отражённый свет у стола",(-.95,2.59,2.48),(.18,4.29,1.25),37,(1,.91,.80),.88)
    area(scene,"Отражённый свет у кровати",(.77,2.32,2.43),(0,.62,1.0),37,(1,.89,.76),.92)
    front = camera(scene,"01 · От кровати к окну",(.08,.14,1.48),(.03,4.42,1.37),18)
    reverse = camera(scene,"02 · От окна к кровати",(-1.02,4.17,1.57),(.14,.55,1.30),18.6)
    scene.camera = front
    scene.frame_start, scene.frame_end = 1, 24
    scene.timeline_markers.new("К столу и окну", frame=1).camera = front
    scene.timeline_markers.new("К кровати и двери", frame=24).camera = reverse
    scene.frame_set(1)
    render_settings(scene, (1120, 670))

    plan = bpy.data.scenes.new("Комната Лося · вид сверху")
    for label, coll in model.collections.items():
        if not label.startswith(("02", "09", "10")):
            plan.collection.children.link(coll)
    for light in scene.collection.objects:
        if light.type == "LIGHT" and "потолка" not in light.name:
            plan.collection.objects.link(light)
    plan.world = scene.world
    plan.camera = camera(plan,"03 · План мебели",(0,DEPTH/2,8.2),(0,DEPTH/2,0),35)
    plan.camera.rotation_euler = (0, 0, 0)
    plan.camera.data.type = "ORTHO"
    plan.camera.data.ortho_scale = 5.19
    render_settings(plan, (715, 930))

    bpy.context.window.scene = scene
    for screen in bpy.data.screens:
        for editor in screen.areas:
            if editor.type == "VIEW_3D":
                viewport = editor.spaces.active
                viewport.region_3d.view_perspective = "CAMERA"
                viewport.shading.type = "MATERIAL"
                viewport.shading.use_scene_world = True
                viewport.shading.use_scene_lights = True
                viewport.overlay.show_overlays = False

    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    args.output.parent.mkdir(exist_ok=True, parents=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(args.output))
    args.renders.mkdir(exist_ok=True, parents=True)
    for shot, view, name in ((scene,front,"los-room-dusk"),(scene,reverse,"los-room-bed"),(plan,plan.camera,"los-room-plan")):
        bpy.context.window.scene = shot
        shot.frame_set(24 if view == reverse else 1)
        shot.camera = view
        shot.render.filepath = str(args.renders / (name+".png"))
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for key in ("bed","output","renders"):
        parser.add_argument("--"+key, type=Path, required=True)
    build(parser.parse_args(sys.argv[sys.argv.index("--")+1:]))
