"""The wall-mounted drying rack, hanging laundry, and detergent on the washer."""

from collections import Counter
import math

import bpy
from mathutils import Vector


TAU = math.tau
RACK_X = -3.571
WALL_Y = -.663
RACK_Y = -.625
BAR_Y = -.569
RUNGS = (1.277, 1.451, 1.624, 1.801)


def drying_rack(model, materials):
    chrome = materials["chrome"]
    for sign in (-1, 1):
        x = RACK_X + sign*.25
        model.tube("Chrome vertical rail", [(x,RACK_Y,1.235),(x,RACK_Y,1.835)],
                   .014,chrome,24)
        for z in (1.237,1.832):
            model.tube("Polished end cap",[(x,RACK_Y,z-.003),(x,RACK_Y,z+.003)],
                       .0148,chrome,24)
        for z in (1.310,1.752):
            model.tube("Round mounting plate against the tile",[(x,WALL_Y,z),(x,WALL_Y+.005,z)],
                       .025,chrome,28)
            model.tube("Short chrome wall bracket",[(x,WALL_Y+.005,z),(x,RACK_Y,z)],
                       .011,chrome,18)
    for i, z in enumerate(RUNGS, 1):
        left, right = RACK_X-.25, RACK_X+.25
        points = [(left,RACK_Y,z),(left,BAR_Y-.023,z),(left+.022,BAR_Y-.005,z),
                  (left+.057,BAR_Y,z),(right-.057,BAR_Y,z),(right-.022,BAR_Y-.005,z),
                  (right,BAR_Y-.023,z),(right,RACK_Y,z)]
        model.tube(f"Curved chrome drying rung {i}",points,.0105,chrome,20)


def sock(model, name, center, length, fabric, trim, *, ripped=False, lean=1):
    x,z = center
    columns, rows = 36, 40
    points, faces, bands = [], [], []
    for row in range(rows+1):
        t = row/rows
        toe = math.exp(-((t-.805)/.185)**2)
        round_end = max(.095, min(1.0, math.sqrt(max(0,(1-t)/.125))))
        width = (.032 + .007*toe + .003*math.sin(math.pi*t))*round_end
        depth = (.014 + .006*toe)*round_end
        middle_x = x + lean*(.026*toe + .012*t)
        middle_y = BAR_Y + .027*t
        for column in range(columns):
            angle = TAU*column/columns
            crease = 1+.067*math.sin(5*angle + t*8)+.035*math.cos(9*angle - t*4)
            points.append((middle_x+width*math.cos(angle)*crease,
                           middle_y+depth*math.sin(angle)*crease,
                           z+.015-length*t+.009*t*math.cos(angle)))
    for row in range(rows):
        t = (row+.5)/rows
        for column in range(columns):
            angle = TAU*(column+.5)/columns
            hole_distance = min(abs(angle-math.pi/2),abs(angle-3*math.pi/2))
            jag = 1+.18*math.sin(15*angle+44*t)+.12*math.cos(8*angle-18*t)
            if ripped and ((t-.777)/.088)**2+(hole_distance/.54)**2 < jag:
                continue
            a = row*columns+column
            b = row*columns+(column+1)%columns
            faces.append((a,a+columns,b+columns,b))
            bands.append(1 if t<.079 or .125<t<.154 or t>.93 else 0)
    faces.append(tuple((rows+1)*columns-i-1 for i in range(columns)))
    bands.append(1)
    item = model.mesh(name,points,faces,fabric,smooth=True)
    item.data.materials.append(trim)
    for face, band in zip(item.data.polygons,bands):
        face.material_index = band
    item.modifiers.new("Knit thickness","SOLIDIFY").thickness = .00135
    if ripped:
        edges = Counter(tuple(sorted((a,b))) for face in faces for a,b in zip(face,face[1:]+face[:1]))
        for i, ((a,b), count) in enumerate(edges.items()):
            if count!=1 or not rows*.67<a//columns<rows*.88 or i%3:
                continue
            point = (Vector(points[a])+Vector(points[b]))*.5
            end = point + Vector((-.003+ .002*(i%3), .0018, -.004-.0015*(i%4)))
            model.tube("Loose fibers at the sock tear", [point,end],.00065,trim,5)


def label_mesh(model, name, wording, font, at, size, material, yaw=0):
    text = bpy.data.curves.new(name,"FONT")
    text.body,text.font,text.align_x,text.align_y,text.size = wording,font,"CENTER","CENTER",size
    text.resolution_u = 3
    text.materials.append(material)
    temporary = bpy.data.objects.new(name,text)
    model.collection.objects.link(temporary)
    mesh = bpy.data.meshes.new_from_object(temporary.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(temporary,do_unlink=True)
    bpy.data.curves.remove(text)
    label = bpy.data.objects.new(name,mesh)
    model.collection.objects.link(label)
    model.meshes.append(label)
    label.location = at
    label.rotation_euler = (math.pi/2,0,math.pi+yaw)


def boxers(model, fabric, elastic, lettering, font):
    x, z = RACK_X + .078, RUNGS[2]
    points, faces, bands = [], [], []
    columns, rows = 42, 24
    for side in (-1,1):
        begin = len(points)
        for row in range(rows+1):
            t = row/rows
            for col in range(columns+1):
                u = 2*col/columns-1
                crotch = .079*math.exp(-(u/.175)**2)
                wave = .007*math.sin(5*math.pi*u+.72*t)*math.sin(math.pi*t*.72)
                points.append((x+u*(.128+.022*t)+.009*t,
                               BAR_Y + side*(.013+.011*t)+wave+.019*t,
                               z+.018-t*.232+(crotch+.010*u)*t**3))
        for row in range(rows):
            for col in range(columns):
                a = begin+row*(columns+1)+col
                face = (a,a+1,a+columns+2,a+columns+1)
                faces.append(face if side==1 else face[::-1])
                bands.append(1 if row<3 or row==rows-1 else 0)
    panel_stride = (rows+1)*(columns+1)
    for row in range(rows):
        for col in (0,columns):
            low = row*(columns+1)+col
            high = low+columns+1
            edge = (low,high,high+panel_stride,low+panel_stride)
            faces.append(edge if col==0 else edge[::-1])
            bands.append(1 if row<3 else 0)
    shorts = model.mesh("Los's navy cotton boxer shorts",points,faces,fabric,smooth=True)
    shorts.data.materials.append(elastic)
    for face, band in zip(shorts.data.polygons,bands):
        face.material_index = band
    shorts.modifiers.new("Cotton thickness","SOLIDIFY").thickness = .0017
    for sign in (-1,1):
        model.curve("Stitched boxer front seam",[(x+sign*.026,BAR_Y+.023,z-.026),
                    (x+sign*.041,BAR_Y+.034,z-.064),
                    (x+sign*.048,BAR_Y+.040,z-.118),
                    (x+sign*.024,BAR_Y+.040,z-.145)],.00125,elastic)
    label_mesh(model,"Los's waistband label","ЛОСЬ",font,(x,BAR_Y+.017,z+.004),.015,lettering)


def powder_boxes(model, font):
    paper = model.material("Milk-white printed detergent card",(.85,.823,.732),.57,bump=.00045)
    red = model.material("Red printed detergent labels",(.58,.035,.039),.44)
    green = model.material("Green printed detergent ink",(.1,.30,.15),.53)
    blue = model.material("Blue detergent cartons",(.070,.153,.280),.48,bump=.00042)
    pale = model.material("Powder box pale lettering",(.91,.892,.794),.62)
    ink = model.material("Powder box dark lettering",(.033,.045,.063),.63)
    variants = [
        ("Каждый день", -3.741,-.438,.117,.077,.168,-.15,paper,green,pale,ink,"350 г"),
        ("Красная цена",-3.566,-.293,.130,.074,.191,.11,paper,red,pale,ink,"400 г"),
        ("Каждый день", -3.412,-.432,.109,.067,.137,-.21,blue,pale,green,pale,"350 г"),
    ]
    for brand,x,y,width,depth,height,yaw,card,block,brand_ink,copy_ink,weight in variants:
        z=.864+height/2
        front = Vector((-math.sin(yaw),math.cos(yaw),0))
        right = Vector((-math.cos(yaw),-math.sin(yaw),0))
        center = Vector((x,y,z))
        face = center+front*(depth/2)
        model.box(f"{brand} · carton of automatic laundry powder",center,
                  (width,depth,height),card,.0038,(0,0,yaw))
        model.box("Printed colored panel on the detergent carton",
                  face+front*.001+Vector((0,0,height*.226)),(width*.942,.0017,height*.39),
                  block,.0008,(0,0,yaw))
        top, bottom = brand.upper().split()
        for label, down, size, material in [
            (top,.279,.018,brand_ink),(bottom,.145,.019,brand_ink),
            ("ПОРОШОК",-.079,.011,copy_ink),("АВТОМАТ",-.205,.010,copy_ink),
            (weight,-.369,.010,copy_ink),
        ]:
            label_mesh(model,f"{brand} · {label}",label,font,face+front*.0024+Vector((0,0,height*down)),size,material,yaw)
        for band in (-1,1):
            model.box("Thin colored detail along the powder carton edge",
                      face+front*.0016+right*band*width*.435+Vector((0,0,-height*.25)),
                      (.003,.0014,height*.29),block,.00055,(0,0,yaw))
        model.box("Folded top flap of the powder carton",center+Vector((0,0,height/2)),
                  (width*.973,depth*.76,.003),block,.0009,(0,0,yaw))


def furnish_laundry(model, materials):
    drying_rack(model,materials)
    font = bpy.data.fonts.load("C:/Windows/Fonts/segoeuib.ttf",check_existing=True)
    cotton = [
        ((.53,.506,.426),(.37,.352,.298)),
        ((.069,.074,.087),(.139,.15,.167)),
        ((.085,.170,.242),(.187,.252,.296)),
        ((.259,.067,.074),(.365,.135,.143)),
        ((.408,.408,.384),(.526,.523,.485)),
        ((.143,.190,.141),(.211,.261,.202)),
    ]
    placements = [
        (-.174,RUNGS[3],.203,True,1),(-.052,RUNGS[3],.187,False,-1),
        (.126,RUNGS[3],.170,True,1),(-.187,RUNGS[1],.222,False,1),
        (-.075,RUNGS[1],.195,True,-1),(.141,RUNGS[0],.158,False,-1),
    ]
    for i, ((cloth,cuff),(offset,z,length,ripped,lean)) in enumerate(zip(cotton,placements),1):
        fabric = model.material(f"Sock {i} dyed knit",cloth,.93,bump=.00093)
        trim = model.material(f"Sock {i} ribbing and worn fibers",cuff,.91,bump=.00085)
        sock(model,f"Sock {i} {'with a torn hole' if ripped else 'intact'}",
             (RACK_X+offset,z),length,fabric,trim,ripped=ripped,lean=lean)
    navy = model.material("Washed navy boxer fabric",(.034,.057,.105),.93,bump=.0011)
    waistband = model.material("Charcoal boxer waistband and seams",(.055,.058,.068),.89,bump=.00075)
    lettering = model.material("Woven white waistband letters",(.61,.603,.56),.88)
    boxers(model,navy,waistband,lettering,font)
    powder_boxes(model,font)
