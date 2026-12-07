"""Furniture, curtains and slot cabinet for the Shpilka lounge."""

import math

import bpy
from mathutils import Matrix, Vector


def cylinder(model, name, at, radius, height, material, sides=32):
    rim = min(.012, height*.15, radius*.12)
    return model.lathe(name, at, [(0, .0001), (0, radius-rim), (rim, radius),
                       (height-rim, radius), (height, radius-rim), (height, .0001)], material, sides)


def light(model, name, at, aim, energy, color, size, kind="AREA"):
    data = bpy.data.lights.new(name, kind)
    obj = bpy.data.objects.new(name, data)
    model.collection.objects.link(obj)
    obj.location = at
    data.energy, data.color = energy, color
    if kind == "AREA":
        data.shape, data.size = "DISK", size
        data.specular_factor = .16
        obj.visible_glossy = False
    else:
        data.shadow_soft_size = size
    if aim is not None:
        obj.rotation_euler = (Vector(aim)-Vector(at)).to_track_quat("-Z","Y").to_euler()
    return obj


def curtain(model, m, at, width, height, tie_side, angle=0):
    origin = Vector(at)
    rotation = Matrix.Rotation(angle, 3, "Z")
    cols, rows = 48, 37
    pts, faces = [], []
    for row in range(rows):
        t = row/(rows-1)
        gathered = math.exp(-((t-.72)/.28)**2)
        for col in range(cols):
            u = col/(cols-1)-.5
            outer_x = u*width*(1-.59*gathered) + tie_side*.25*width*gathered
            fold = math.sin(math.tau*(u*8+.042*math.sin(5*t)))
            depth = .060*fold*(1-.62*gathered)+.08*math.sin(math.pi*t)
            z = -height*t + .018*t*t*fold
            pts.append(origin+rotation @ Vector((outer_x,depth,z)))
    for row in range(rows-1):
        for col in range(cols-1):
            a = row*cols+col
            faces.append((a,a+1,a+cols+1,a+cols))
    cloth = model.mesh("Бордовая бархатная штора",pts,faces,m["velvet"],smooth=True)
    cloth.modifiers.new("Толщина бархата","SOLIDIFY").thickness = .004
    knot = origin+rotation @ Vector((tie_side*.25*width,-.015,-height*.72))
    model.ring("Латунный подхват шторы",knot,width*.23,.007,m["brass"],sides=26)
    end = knot+rotation @ Vector((tie_side*.095,-.08,-.178))
    model.tube("Шнур подхвата",[knot,end],.008,m["brass"],8)
    model.egg("Кисть на шнуре",end,(.037,.037,.089),m["brass"])


def sofa(model, m, at, width, seats, angle=0):
    origin, rotation = Vector(at), Matrix.Rotation(angle,3,"Z")

    def pos(x,y,z):
        return origin+rotation @ Vector((x,y,z))

    def box(name, coords, size, mat, radius=.04, tilt=0):
        return model.box(name,pos(*coords),size,m[mat],radius,(tilt,0,angle))

    box("Утопленный латунный цоколь дивана",(0,.01,.071),(width-.11,.67,.092),"brass",.018)
    box("Мягкое основание дивана",(0,0,.229),(width,.77,.298),"leather",.077)
    box("Спинка дивана",(0,.325,.532),(width,.19,.52),"leather",.052)
    for side in (-1,1):
        box("Мягкий подлокотник",(side*(width/2-.080),-.012,.453),(.161,.72,.36),"leather",.057)
    span = (width-.31)/seats
    for i in range(seats):
        x = (i+.5-seats/2)*span
        box("Кожаная подушка сиденья",(x,-.072,.384),(span-.012,.54,.145),"leather",.065)
        box("Кожаная подушка спинки",(x,.245,.579),(span-.011,.17,.358),"leather",.065,-.14)
        model.tube("Тонкий шов сиденья",[pos(x-span*.43,-.340,.399),
                   pos(x+span*.43,-.340,.399)],.0024,m["seam"],6)
        if i in (0,seats-1):
            box("Винная декоративная подушка",(x,.136,.584),(.288,.128,.272),"burgundy",.054,-.25)


def candle(model, m, x, y, z):
    cylinder(model,"Янтарный свет свечи",(x,y,z+.016),.030,.068,m["warm_led"],12)
    for height in (.016,.086):
        model.ring("Латунный обод подсвечника",(x,y,z+height),.037,.004,m["brass"],sides=16)
    for i in range(7):
        a = i*math.tau/7
        px, py = x+.034*math.cos(a),y+.034*math.sin(a)
        model.tube("Ажурная стойка подсвечника",[(px,py,z+.016),(px,py,z+.086)],.0022,m["brass"],5)
    light(model,"Свеча на столике",(x,y,z+.10),None,2.6,(1,.52,.22),.048,"POINT")


def table(model,m,x,y,z,radius):
    cylinder(model,"Ножка низкого столика",(x,y,z+.020),.039,.38,m["brass"])
    model.ring("Кольцо основания столика",(x,y,z+.035),radius*.69,.014,m["brass"],sides=35)
    cylinder(model,"Круглая мраморная столешница",(x,y,z+.384),radius,.038,m["stone"],48)
    model.ring("Латунная кромка столешницы",(x,y,z+.404),radius,.006,m["brass"],sides=48)
    candle(model,m,x,y,z+.423)


def lounge(model,m):
    model.in_collection("04 · Мягкая зона вокруг сцены")
    sofa(model,m,(.08,-.10,.01),2.27,3,-math.pi/2)
    sofa(model,m,(-2.51,-2.38,.01),1.80,2,math.pi)
    sofa(model,m,(-2.68,1.97,.01),1.68,2)
    for x,y in ((-.85,-1.70),(-.95,1.48),(-3.72,-2.00)):
        table(model,m,x,y,0,.241)


def damask_panel(model,m,x,y,w,z):
    model.box("Тёмная панель с латунным орнаментом",(x,y,z),(w,.066,1.77),m["dark"],.004)
    for side in (-1,1):
        model.box("Латунный край стенной панели",(x+side*(w/2-.02),y-.037,z),
                  (.014,.01,1.736),m["brass"],.002)
    for a in range(9):
        for b in range(7):
            px,pz = x+(a-4)*w/10,z+(b-3)*.232
            pts = []
            for i in range(21):
                t = i*math.tau/20
                xcurve = .034*math.sin(t)*(1+.4*math.cos(3*t))
                zcurve = .084*math.cos(t)
                pts.append((px+xcurve,y-.0375,pz+zcurve))
            model.tube("Узор из тонких лепестков",pts,.0032,m["pattern"],4)


def vip(model,m):
    model.in_collection("05 · VIP с тремя кабинками")
    model.box("Подъём VIP-зоны",(0,3.184,.084),(9.64,1.62,.168),m["wood"],.014)
    model.box("Каменная поверхность VIP-подиума",(0,3.184,.168),(9.62,1.60,.025),m["stone"],.007)
    model.box("Низкая ступень перед VIP",(0,2.28,.046),(3.10,.253,.092),m["stone"],.010)
    model.box("Янтарная кромка ступени",(0,2.151,.063),(3.032,.013,.012),m["warm_led"],.002)
    model.box("Карниз VIP-кабин",(0,2.375,2.967),(9.61,.172,.182),m["wood"],.010)
    model.box("Неон под карнизом VIP",(0,2.473,2.89),(9.48,.014,.018),m["red_led"],.003)
    for cx in (-3.15,0,3.15):
        damask_panel(model,m,cx,3.938,2.94,1.835)
        sofa(model,m,(cx,3.60,.180),2.40,3)
        table(model,m,cx,2.89,.180,.31)
        light(model,"Янтарный свет VIP-кабины",(cx,3.11,2.64),(cx,3.54,.56),30,(1,.33,.13),.79)
        for side in (-1,1):
            xx = cx+side*1.35
            curtain(model,m,(xx,2.50,2.90),.43,2.733,side)
            cylinder(model,"Латунная стойка VIP",(xx,2.49,.18),.018,.92,m["brass"],16)
            model.egg("Навершие ограды",(xx,2.49,1.11),(.071,.071,.071),m["brass"])
            model.tube("Латунный поручень VIP",[(xx,2.49,1.06),(cx+side*.61,2.49,1.06)],.015,m["brass"],9)


def stool(model,m,x,y,z=0):
    cylinder(model,"Основание барного стула",(x,y,z+.018),.203,.049,m["black"],24)
    cylinder(model,"Латунная стойка барного стула",(x,y,z+.053),.043,.63,m["brass"],22)
    model.ring("Латунная подставка для ног",(x,y,z+.287),.178,.012,m["brass"],sides=26)
    cylinder(model,"Бордовая подушка барного стула",(x,y,z+.67),.197,.088,m["burgundy"],36)
    for dy in (-.11,.11):
        model.tube("Опора спинки стула",[(x-.13,y+dy,z+.70),(x-.187,y+dy,z+.96)],.012,m["black"],8)
    model.box("Бордовая спинка стула",(x-.185,y,z+.941),(.091,.362,.207),m["burgundy"],.039,(0,.10,0))


def bottle(model,m,x,y,z,body,width,height,rng,label=True):
    neck = width*rng.uniform(.36,.57)
    profile = [(0,width*.78),(.020,width),(.64*height,width),(.75*height,neck),
               (.93*height,neck),(height,neck*1.03),(height,.001)]
    model.lathe("Бутылка за баром",(x,y,z),profile,m[body],12)
    model.lathe("Колпачок бутылки",(x,y,z+height-.008),[(0,neck*1.13),(.029,neck*1.13),(.029,0)],m["brass"],10)
    if label:
        model.pane("Светлая этикетка бутылки",(x-width-.001,y,z+.39*height),(0,-width*1.30,0),
                   (0,0,height*.31),m["paper"])


def bar(model,m,rng):
    model.in_collection("06 · Барная стойка и бутылки")
    x,y,length=3.56,-.92,5.08
    model.box("Тёмный корпус барной стойки",(x,y,.50),(.62,length,1.0),m["wood"],.009)
    model.box("Мраморная облицовка бара",(x-.328,y,.54),(.061,length-.05,.81),m["stone"],.009)
    for j in range(10):
        model.box("Латунная полоска фасада",(x-.363,y+length*(j-4.5)/10,.51),(.012,.012,.72),m["brass"],.003)
    model.box("Широкая крышка барной стойки",(x-.018,y,1.071),(.78,length+.18,.092),m["stone"],.018)
    model.box("Красная лента под крышкой бара",(x-.375,y,1.011),(.020,length+.033,.032),m["red_led"],.003)
    model.box("Латунная окантовка барной крышки",(x-.409,y,1.052),(.017,length+.12,.021),m["brass"],.003)
    model.box("Латунное основание бара",(x-.327,y,.082),(.065,length,.103),m["brass"],.004)
    model.tube("Подножка для гостей бара",[(x-.44,y-length/2+.11,.20),(x-.44,y+length/2-.11,.20)],.025,m["brass"],12)
    for j in range(8):
        stool(model,m,2.833,-3.15+j*.64)
    for z in (1.20,1.61,2.02):
        model.box("Длинная полка под бутылки",(4.80,-.57,z),(.39,4.14,.056),m["wood"],.006)
        model.box("Красная подсветка полки",(4.602,-.57,z-.041),(.025,4.11,.018),m["red_led"],.003)
        for i in range(23):
            body = rng.choice(("bottle_green","bottle_clear","bottle_blue","bottle_wine","bottle_amber"))
            bottle(model,m,4.80+rng.uniform(-.035,.037),-2.52+i*.174,z+.029,body,
                   rng.uniform(.033,.050),rng.uniform(.158,.304),rng,i%6!=0)
    for i in range(3):
        yy = -.62+(i-1)*1.41
        model.box("Латунная рама зеркала у бара",(4.954,yy,2.671),(.083,1.34,.651),m["brass"],.012)
        model.pane("Верхнее зеркало за бутылками",(4.905,yy,2.671),(0,-1.27,0),(0,0,.58),m["mirror"])
    model.box("Узкий барный холодильник",(4.71,-3.29,.94),(.53,.71,1.88),m["black"],.025)
    model.box("Стеклянный фасад холодильника",(4.435,-3.29,.99),(.013,.59,1.54),m["bottle_clear"],.007)
    model.box("Холодная подсветка холодильника",(4.414,-3.29,1.79),(.021,.53,.071),m["cyan_led"],.006)
    for zz in (.46,.74,1.0,1.26):
        model.box("Линия полки под стеклом",(4.419,-3.29,zz),(.012,.56,.013),m["black"],.001)
    for j in range(6):
        cylinder(model,"Стакан на стойке",(3.69,-1.73+j*.113,1.121),.039,.089,m["bottle_clear"],18)
    cylinder(model,"Коктейльный шейкер",(3.7,-.90,1.121),.051,.212,m["chrome"],24)
    model.tube("Изогнутая стойка крана",[(3.63,.93,1.107),(3.63,.93,1.431),
               (3.57,.93,1.473),(3.52,.93,1.454)],.028,m["brass"],12)
    for yy in (-2.46,.32,1.30):
        light(model,"Красный отсвет под краем бара",(3.135,yy,.986),(3.30,yy,.30),29,(1,.095,.15),.62)
        light(model,"Янтарный свет на бутылки",(4.25,yy,2.58),(4.9,yy,1.66),27,(1,.44,.28),.75)


def text(model, name, body, at, size, material, font):
    curve = bpy.data.curves.new(name,"FONT")
    curve.body, curve.align_x, curve.align_y = body,"CENTER","CENTER"
    curve.font, curve.size = font,size
    curve.extrude = .0008
    curve.materials.append(material)
    obj = bpy.data.objects.new(name,curve)
    model.collection.objects.link(obj)
    obj.location = at
    obj.rotation_euler = (math.pi/2,0,math.pi/2)


def reel_photo(model, path, x, y, z):
    image = bpy.data.images.load(str(path),check_existing=True)
    material = model.material("Фото из казино · " + path.stem,(.40,.33,.33),.62,emit=.44)
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = nodes.get("Principled BSDF")
    photo = nodes.new("ShaderNodeTexImage")
    photo.image = image
    links.new(photo.outputs["Color"],shader.inputs["Base Color"])
    links.new(photo.outputs["Color"],shader.inputs["Emission Color"])
    w,h = .131,.175
    aspect = image.size[0]/image.size[1]
    u,v = min(1,w/h/aspect),min(1,aspect*h/w)
    uv = [(.5+u*.5*a,.5+v*.5*b) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]
    points = [(x,y+w*.5*a,z+h*.5*b) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]
    model.mesh("Оригинальный портрет на барабане",points,[(0,1,2,3)],material,uv)


def casino(model,m,font_path,reel_photos):
    model.in_collection("07 · Игровой автомат «Казино друзей»")
    font = bpy.data.fonts.load(str(font_path))
    x,y=-4.61,-2.97
    w=.68
    model.box("Корпус игрового автомата",(x,y,.906),(.55,w,1.79),m["black"],.034)
    model.box("Жетоноприёмник",(x+.288,y,.432),(.028,.401,.262),m["wood"],.013)
    model.box("Тёмная щель для жетона",(x+.304,y,.458),(.010,.146,.018),m["black"],.003)
    model.box("Латунная рама дисплея",(x+.281,y,1.326),(.057,.616,.450),m["brass"],.018)
    model.box("Цветной экран автомата",(x+.315,y,1.326),(.018,.561,.400),m["screen"],.014)
    model.box("Верхняя вывеска автомата",(x+.267,y,1.844),(.081,.661,.252),m["screen"],.039)
    for side in (-1,1):
        yy = y+side*.322
        model.tube("Лиловый контур автомата",[(x+.305,yy,.818),(x+.308,yy,1.572),(x+.309,yy,1.882)],
                   .012,m["pink_led"],10)
    text(model,"Вывеска «Казино друзей»","КАЗИНО\nДРУЗЕЙ",(x+.315,y,1.849),.071,m["cream_led"],font)
    for i,photo in enumerate(reel_photos):
        yy = y+(i-1)*.172
        model.box("Рамка барабана автомата",(x+.328,yy,1.347),(.014,.146,.192),m["bottle_blue"],.010)
        reel_photo(model,photo,x+.338,yy,1.347)
    text(model,"Подпись экрана","ДЖЕКПОТ",(x+.331,y,1.196),.047,m["cream_led"],font)
    model.box("Наклонная панель управления",(x+.341,y,.904),(.254,.675,.114),m["wood"],.022,(0,.16,0))
    for i,key in enumerate(("red_led","cream_led","cyan_led","pink_led")):
        cylinder(model,"Подсвеченная кнопка автомата",(x+.394,y+(i-1.5)*.122,.965),.035,.018,m[key],18)
    model.tube("Рычаг автомата",[(x+.177,y+.343,1.00),(x+.227,y+.438,1.119),(x+.23,y+.438,1.191)],
               .012,m["chrome"],10)
    model.egg("Шарик на рычаге",(x+.23,y+.438,1.197),(.064,.064,.064),m["burgundy"])
    stool(model,m,-3.98,-3.48)
