"""Furniture, fabric and fixtures for the reference bedroom."""

import math

from mathutils import Vector
from modeling import TAU
from furnishings import seam_surface


def shade(model, name, start, axis, depth, small, large, material):
    base=Vector(start)
    aim=Vector(axis).normalized()
    u=aim.cross(Vector((0,1,0))).normalized()
    v=aim.cross(u)
    points,faces=[],[]
    profile=((0,small),(.15,small*1.14),(.62,large*.84),(.97,large),(1,large*.995))
    for level,radius in profile:
        for i in range(44):
            angle=i*TAU/44
            points.append(base+aim*depth*level+(u*math.cos(angle)+v*math.sin(angle))*radius)
    for row in range(len(profile)-1):
        for i in range(44):
            j=(i+1)%44
            faces.append((44*row+i,44*row+j,44*(row+1)+j,44*(row+1)+i))
    fixture=model.mesh(name,points,faces,material,smooth=True)
    fixture.modifiers.new("Толщина матового стекла","SOLIDIFY").thickness=.0022
    return fixture


def quilt_surface(model,m,y):
    nx,ny=110,95
    coords,faces,uvs=[],[],[]
    for row in range(ny+1):
        v=2*row/ny-1
        edge=max(0,(abs(v)-.946)/.054)
        for col in range(nx+1):
            u=col/nx
            fall=max(0,(u-.955)/.045)
            fade=math.sin(math.pi*u)**.38
            wrinkle=(
                .013*math.sin(5.1*math.pi*u+3.9*v+.4*math.sin(9*v))
                + .0071*math.sin(21*u-19*v+1.15*math.sin(u*19))
                + .0034*math.cos(u*57+v*21)
            ) * (.57+.43*fade)
            x=-.814+1.564*u-.045*edge**2*math.cos(3.0*math.pi*u)+.007*fall*math.sin(v*18)
            yy=y+v*(.882+.066*fall)+.008*edge*math.sin(u*30+v*4)
            under_fold=.029*math.exp(-((u/.135)**2))
            z=.595-under_fold-.22*min(1.0,edge**1.45+.90*fall**1.48)+wrinkle
            coords.append((x,yy,z))
            uvs.append((u*1.92,(v+1)*1.12))
    for row in range(ny):
        for col in range(nx):
            i=row*(nx+1)+col
            faces.append((i,i+1,i+nx+2,i+nx+1))
    fabric=model.mesh("Цветочное покрывало со свободно свисающими краями",coords,faces,m["quilt"],uvs,smooth=True)
    fabric.modifiers.new("Толщина стёганого покрывала","SOLIDIFY").thickness=.0055
    edge=[coords[r*(nx+1)+nx] for r in range(ny+1)]
    model.tube("Прошитый торец покрывала",edge,.0029,m["quilt"],8)


def bedside(model,m,x,y):
    model.box("Тумба из светлого дуба",(x,y,.354),(.405,.395,.427),m["headboard"],.006)
    model.box("Крышка прикроватной тумбы",(x+.007,y,.581),(.439,.427,.036),m["headboard"],.006)
    for z in (.283,.469):
        model.box("Фасад выдвижного ящика у кровати",(x+.211,y,z),(.028,.382,.171),m["headboard"],.004)
        model.box("Узкая тень под фасадом",(x+.226,y,z-.076),(.002,.34,.005),m["groove"],.0004)
    for dy in (-.166,.166):
        model.box("Ножка прикроватной тумбы",(x+.156,y+dy,.077),(.056,.052,.132),m["headboard"],.003)


def bed(model,m,half_width):
    model.in_collection("08 · Кровать, тумбы и бра")
    y=2.58
    model.box("Большая спинка из светлого дуба",(-half_width+.058,y,.519),
              (.082,1.899,.867),m["headboard"],.005)
    model.box("Верхняя кромка широкого изголовья",(-half_width+.059,y,.948),
              (.086,1.908,.013),m["headboard"],.003)
    model.box("Дубовая рама двуспальной кровати",(-.372,y,.245),(2.21,1.760,.259),m["headboard"],.013)
    model.box("Теневой зазор у пола",(-.372,y,.100),(2.059,1.612,.162),m["groove"],.007)
    for dx in (-.941,.968):
        for dy in (-.780,.780):
            model.box("Деревянная опора кровати",(-.372+dx,y+dy,.096),(.095,.110,.170),m["headboard"],.005)
    model.box("Матрас и натяжная простыня",(-.379,y,.437),(2.129,1.682,.231),m["linen"],.048)
    for sy in (-1,1):
        py=y+sy*.414
        seam_surface(model,"Светлая подушка с простроченным краем",(-1.138,py,.606),
                    (.518,.730,.168),m["linen"],pillow=True)
    quilt_surface(model,m,y)
    # Folded back linen crosses the bed between the pillows and patterned fabric.
    points,faces,uvs=[],[],[]
    nx,ny=35,76
    for row in range(ny+1):
        v=2*row/ny-1
        roll=max(0,(abs(v)-.947)/.053)
        for col in range(nx+1):
            u=col/nx
            x=-.958+.364*u+.014*v*v+.011*math.cos(v*8+u*5)
            yy=y+v*.897
            z=.623-.19*roll**1.5+.009*math.sin(v*11+u*2)+.012*math.cos((u-.39)*4)**4
            points.append((x,yy,z))
            uvs.append((u, (v+1)/2))
    for row in range(ny):
        for col in range(nx):
            i=row*(nx+1)+col
            faces.append((i,i+1,i+nx+2,i+nx+1))
    fold=model.mesh("Светлая отвороченная простыня",points,faces,m["linen"],uvs,smooth=True)
    fold.modifiers.new("Толщина простыни","SOLIDIFY").thickness=.004
    for side in (-1,1):
        bedside(model,m,-1.280,y+side*1.101)
        yy=y+side*.579
        left=-half_width
        model.tube("Круглое крепление бра",[(left+.003,yy,1.405),(left+.029,yy,1.405)],
                   .070,m["silk_metal"],40)
        model.curve("Короткий металлический рожок бра",[(left+.027,yy,1.405),(left+.09,yy,1.405),
                    (left+.111,yy,1.425),(left+.111,yy,1.496)],.014,m["silk_metal"])
        shade(model,"Верхний конус настенного бра",(left+.112,yy,1.487),(.066,0,1),.213,.037,.083,m["sconce"])
        model.tube("Тонкий шнур от бра",[(left+.008,yy,1.35),(left+.008,yy,.944)],.0026,m["linen"])
    for i in range(2):
        model.box("Светлая розетка у прикроватной тумбы",(-half_width+.013,y-1.10+i*.103,.699),
                  (.025,.068,.071),m["white"],.004)


def wardrobe(model,m):
    model.in_collection("09 · Шкаф-купе с зеркалом")
    x=-.374
    full=2.231
    left=x-full/2
    height=2.497
    model.box("Бок и верх большого шкафа-купе",(x,.297,height/2),(full,.58,height),m["rosewood"],.009)
    model.box("Верхний деревянный козырёк шкафа",(x,.600,2.489),(full+.062,.110,.093),m["rosewood"],.007)
    model.box("Нижняя обвязка шкафа",(x,.604,.097),(full,.103,.108),m["rosewood"],.005)
    for z in (.169,2.409):
        model.box("Алюминиевая направляющая раздвижных дверей",(x,.623,z),(full-.05,.035,.015),m["silk_metal"],.002)
    centers=[left+.025+(i+.5)*(full-.05)/3 for i in range(3)]
    width=(full-.059)/3
    for i, center in enumerate(centers):
        y=.617 if i==1 else .641
        model.box("Полотно раздвижной двери шкафа",(center,y,1.286),(width,.044,2.207),m["rosewood"],.005)
        for side in (-1,1):
            model.box("Узкий вертикальный профиль дверцы шкафа",(center+side*(width/2-.012),y+.025,1.286),
                      (.014,.019,2.213),m["silk_metal"],.003)
        if i!=1:
            dx=-.279 if i==0 else .279
            model.tube("Длинная ручка шкафа-купе",[(center+dx,y+.035,1.075),(center+dx,y+.035,1.348)],
                       .0057,m["steel"],18)
    mirror=model.box("Центральное зеркало во всю дверцу",(centers[1],.643,1.286),
                     (width-.033,.006,2.20),m["mirror"],.001)
    mirror.hide_probe_plane=True
    return (centers[1],.649,1.286),width-.033,2.20


def bookshelf(model,m,glass,rng,half):
    model.in_collection("11 · Два светлых шкафа с остеклением")
    for at,w,leaves in ((1.674,.76,2),(4.13,.575,1)):
        x=half-.168
        depth=.286
        height=2.281
        front=x-depth/2
        model.box("Светлая задняя стенка книжного шкафа",(x+.126,at,height/2),(.030,w,height),m["cream"],.003)
        for side in (-1,1):
            model.box("Кремовая боковина книжного шкафа",(x,at+side*(w/2-.013),height/2),
                      (depth,.024,height),m["cream"],.003)
        model.box("Кремовая крышка книжного шкафа",(x,at,height),(depth+.026,w+.02,.045),m["cream"],.005)
        model.box("Кремовый цоколь книжного шкафа",(x,at,.060),(depth+.021,w+.015,.087),m["cream"],.003)
        levels=(.133,.492,.851,1.215,1.578,1.935)
        for level,z in enumerate(levels):
            model.box("Полка за стеклом",(x,at,z),(depth-.019,w-.045,.027),m["cream"],.002)
            if level in (1,5):
                for offset,style in ((-.18,.85),(.085,1.13)):
                    if level==5 and offset>0:
                        continue
                    model.lathe("Небольшой керамический сосуд на полке",(x-.025,at+offset,z+.012),
                               [(0,.039*style),(.024,.068*style),(.10,.059*style),(.142,.036*style),
                                (.154,.041*style),(.154,.031*style),(.138,.030*style)],
                               m["white"] if offset>0 else m["linen"],34)
                continue
            edge=at-w*.43+rng.uniform(.012,.053)
            stop=at+w*.42-rng.uniform(.02,.11)
            while edge+.023<stop:
                bw=rng.uniform(.022,.048)
                bh=rng.uniform(.156,.266)
                bx=x-.037+rng.uniform(-.015,.026)
                yy=edge+bw/2
                material=rng.choice(m["books"])
                model.box("Книги за стеклом шкафа",(bx,yy,z+.013+bh/2),
                          (.173,bw,bh),material,.002)
                model.box("Тонкое тиснение корешка",(bx-.087,yy,z+.024+bh*.66),
                          (.0017,bw*.70,.006),m["silk_metal"],.0004)
                edge+=bw+rng.uniform(.002,.006)
        for leaf in range(leaves):
            spacing=w/leaves
            yc=at+(leaf-(leaves-1)/2)*spacing
            for side in (-1,1):
                model.box("Наличник застеклённой дверцы",(front-.014,yc+side*(spacing/2-.022),1.182),
                          (.028,.033,2.157),m["cream"],.003)
            for z in (.118,2.255):
                model.box("Горизонтальная часть стеклянной дверцы",(front-.014,yc,z),
                          (.028,spacing-.018,.039),m["cream"],.003)
            pane=model.pane("Дымчатое стекло дверцы",(front-.018,yc,1.186),
                            (0,spacing-.063,0),(0,0,2.108),glass)
            pane.visible_shadow=False
            yy=yc+(1 if leaf==0 else -1)*(spacing/2-.044)
            model.curve("Изогнутая стальная ручка книжного шкафа",[(front-.032,yy,1.044),
                        (front-.071,yy,1.077),(front-.071,yy,1.168),(front-.032,yy,1.201)],
                        .0065,m["steel"])


def chandelier(model,m):
    model.in_collection("12 · Включённая трёхрожковая люстра")
    y=2.592
    model.tube("Круглая хромированная чашка люстры",[(0,y,2.645),(0,y,2.697)],
               .098,m["steel"],48)
    model.tube("Центральная ножка люстры",[(0,y,2.563),(0,y,2.650)],.028,m["steel"],30)
    model.egg("Нижний металлический колпачок люстры",(0,y,2.552),(.108,.105,.065),m["silk_metal"])
    luminous=model.material("Мягко светящийся опаловый плафон",(.89,.80,.63),.36,emit=.82)
    bulb=model.material("Включённая лампа внутри плафона",(1,.87,.64),.33,emit=3.0)
    sources=[]
    for i in range(3):
        a=i*TAU/3+.27
        u,v=math.cos(a),math.sin(a)
        def place(radial,z):
            return (radial*u,y+radial*v,z)
        model.curve("Плавно загнутый рожок люстры",[place(.045,2.566),place(.105,2.610),
                    place(.221,2.583),place(.259,2.525)],.014,m["steel"])
        start=place(.26,2.523)
        axis=Vector((.51*u,.51*v,-.86)).normalized()
        model.tube("Никелированный патрон плафона",[place(.237,2.553),start],.029,m["silk_metal"],24)
        obj=shade(model,"Расширяющийся матовый плафон",start,axis,.163,.038,.071,luminous)
        obj.visible_shadow=False
        inside=Vector(start)+axis*.094
        glow=model.egg("Лампа за матовым плафоном",inside,(.070,.070,.078),bulb)
        glow.visible_shadow=False
        sources.append(Vector(start)+axis*.138)
    return sources
