"""The wall-mounted dog silhouette and its four sets of keys."""

import math

import bpy


# Contours traced in the enlarged detail photograph. Inner loops are punched
# through the steel, so the oak can be seen through the collar and body.
DOG = (
    (346,103),(336,108),(310,101),(291,93),(279,79),(259,62),(238,52),(218,49),
    (203,54),(193,64),(190,81),(195,96),(207,108),(226,114),(250,110),(265,114),
    (250,127),(230,146),(207,164),(185,173),(167,183),(159,199),(162,219),(170,242),
    (182,263),(201,281),(224,295),(248,303),(259,306),(236,312),(212,314),(187,319),
    (176,328),(173,338),(183,348),(201,355),(223,357),(243,353),(244,359),(232,370),
    (222,381),(226,393),(246,405),(275,409),(298,396),(321,376),(346,360),(369,350),
    (392,345),(409,347),(418,353),(411,362),(396,371),(375,378),(364,391),(371,405),
    (394,413),(423,413),(454,406),(473,387),(486,369),(485,358),(493,355),(497,360),
    (487,377),(472,391),(465,406),(482,414),(512,415),(531,406),(535,388),(530,365),
    (520,338),(511,313),(512,289),(517,261),(514,238),(508,217),(502,194),(511,181),
    (523,163),(530,147),(528,133),(520,119),(504,104),(491,95),(481,91),(473,96),
    (474,107),(486,126),(492,141),(491,157),(484,172),(474,183),(455,183),(436,184),
    (413,191),(392,202),(371,216),(369,194),(365,174),(359,155),(351,138),(350,126),
    (368,130),(392,136),(415,142),(435,137),(451,125),(461,106),(464,92),(460,80),
    (444,72),(424,71),(401,73),(380,80),(361,90),
)
HOLES = (
    ((325,225),(326,241),(322,253),(326,267),(337,279),(340,291),(332,304),
     (324,305),(312,291),(303,279),(283,278),(295,268),(308,253),(320,237)),
    ((411,225),(421,228),(425,239),(420,247),(409,247),(404,239)),
    ((464,214),(477,213),(485,220),(490,231),(486,241),(475,250),(464,249),
     (455,243),(453,232),(457,222)),
)


def _smooth(points):
    results = []
    for i, p in enumerate(points):
        a = points[i-1]
        b = points[(i+1) % len(points)]
        c = points[(i+2) % len(points)]
        for t in (0, .25, .50, .75):
            results.append(tuple(
                (2*y + (-x+z)*t + (2*x-5*y+4*z-w)*t*t + (-x+3*y-3*z+w)*t*t*t)/2
                for x,y,z,w in zip(a,p,b,c)
            ))
    return results


def _circle(x, y, radius, count=24):
    return [(x+radius*math.cos(i*math.tau/count),y+radius*math.sin(i*math.tau/count))
            for i in range(count)]


def _plate(model, name, outline, holes, at, material, thickness, round_edge, angle=0):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "2D"
    data.fill_mode = "BOTH"
    data.extrude = thickness / 2
    data.bevel_depth = round_edge
    data.bevel_resolution = 2
    data.materials.append(material)
    for index, path in enumerate((outline, *holes)):
        area = sum(x*y2-x2*y for (x,y),(x2,y2) in zip(path,path[1:]+path[:1]))
        if (area > 0) != (index == 0):
            path = list(reversed(path))
        spline = data.splines.new("POLY")
        spline.points.add(len(path)-1)
        for vertex,(x,y) in zip(spline.points,path):
            vertex.co = (x,y,0,1)
        spline.use_cyclic_u = True
    obj = bpy.data.objects.new(name, data)
    model.collection.objects.link(obj)
    obj.location = at
    obj.rotation_euler = (math.pi/2,angle,0)
    # Keep the contour as ordinary mesh geometry for exporting the hallway.
    graph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(graph), depsgraph=graph)
    cutout = bpy.data.objects.new(name,mesh)
    model.collection.objects.link(cutout)
    cutout.location = obj.location
    cutout.rotation_euler = obj.rotation_euler
    model.meshes.append(cutout)
    bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.curves.remove(data)
    return cutout


def _key(model, name, x, y, z, angle, length, material):
    shaft = length-.021
    outline = [(-.003,0),(-.009,.006),(-.012,.013),(-.010,.020),(-.004,.024),
               (.004,.024),(.010,.020),(.012,.012),(.009,.005),(.004,0),
               (.004,-shaft*.27),(.009,-shaft*.32),(.009,-shaft*.45),(.004,-shaft*.45),
               (.004,-shaft*.57),(.008,-shaft*.62),(.008,-shaft*.76),(.004,-shaft*.76),
               (.004,-shaft),(-.003,-shaft-.003),(-.005,-shaft*.88),(-.004,-.007)]
    return _plate(model,name,outline,(_circle(0,.013,.0046),),(x,y,z),
                  material,.0019,.00032,angle)


def dog_key_holder(model, m):
    x,y,z = -1.996,-.469,1.487
    scale = .000354
    coated = model.material("Чёрная сталь ключницы · порошковая краска",(.017,.015,.013),.57,.27)

    def trace(path):
        return [((px-290)*scale,(414-py)*scale) for px,py in _smooth(path)]

    _plate(model,"Ключница · силуэт собаки из чёрной стали",trace(DOG),
           tuple(trace(loop) for loop in HOLES),(x,y-.002,z),coated,.0028,.00036)
    ball = [(x1-290,y1-414) for x1,y1 in _circle(94,356,42)]
    _plate(model,"Круглый элемент у лап собаки",[(a*scale,-b*scale) for a,b in ball],
           (), (x,y-.002,z),coated,.0028,.00035)
    model.box("Тонкая металлическая рейка под силуэтом",(x,y-.002,z-.002),
              (.193,.008,.015),coated,.0021)

    for i,(dx,rows) in enumerate((
        (-.083,((-.006,.53,.069,"brass"),(.003,.71,.062,"aluminum"))),
        (-.040,((-.004,-.25,.056,"aluminum"),(.004,.19,.075,"brass"),(-.005,.42,.055,"aluminum"))),
        (.016,((.004,.09,.078,"aluminum"),(-.005,-.14,.083,"brass"),(.002,.31,.069,"aluminum"))),
        (.070,((-.004,-.26,.072,"aluminum"),(.006,.16,.062,"brass"))),
    )):
        kx=x+dx
        hook_z=z-.004
        model.curve("Крючок ключницы",[(kx,y-.003,hook_z),(kx,y-.021,hook_z-.008),
                    (kx,y-.035,hook_z-.026),(kx,y-.037,hook_z-.011)],.0042,coated)
        ring_z=hook_z-.029+(i%2)*.002
        model.ring("Кольцо ключей на стене",(kx,y-.041,ring_z),.012,.00185,m["aluminum"],(math.pi/2,0,0),28)
        for j,(offset,angle,length,color) in enumerate(rows):
            _key(model,"Свисающий ключ на собачьей ключнице",kx+offset,
                 y-.038-j*.0028,ring_z-.015-(j%2)*.003,angle,length,m[color])
        if i==3:
            fob=(kx+.022,y-.051,ring_z-.021)
            model.box("Тёмный брелок на ключах",fob,(.035,.010,.038),m["phone"],.004,(0,-.55,0))
            for row in range(3):
                model.box("Шероховатая кнопка брелока",(fob[0]+.002*row,fob[1]-.006,fob[2]-.009+row*.008),
                          (.012,.0018,.004),m["aluminum"],.001,(0,-.55,0))
