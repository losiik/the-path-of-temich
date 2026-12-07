"""Furniture and small room props modeled in metres."""

import math

from modeling import TAU


def handle(model, name, x, y, z, width, material, axis="x"):
    def at(across, depth):
        return (x+across,y-depth,z) if axis == "x" else (x+depth,y+across,z)
    span = width/2
    points = [at(-span,0),at(-span,.021),at(-span+.009,.028),
              at(span-.009,.028),at(span,.021),at(span,0)]
    model.tube(name, points, .006, material, 10)


def dresser(model, m):
    x, y = -1.285, 2.19
    model.box("Светлый комод · корпус", (x,y,.427), (.428,1.58,.806), m["ash"], .009)
    model.box("Светлый комод · столешница", (x+.006,y,.854), (.475,1.618,.043), m["ash"], .006)
    model.box("Теневой зазор комода", (x,y,.031), (.39,1.49,.045), m["dark_wood"], .004)
    for z in (.183,.442,.701):
        model.box("Фасад выдвижного ящика комода", (x+.227,y,z), (.042,1.544,.249), m["ash"], .005)
        for recessed in (y-.39,y+.39):
            model.tube("Небольшой утопленный захват комода",
                       [(x+.248,recessed-.033,z-.069),(x+.248,recessed+.033,z-.069)],
                       .0024,m["dark_wood"],8)
    for cy, size in ((2.55,(.237,.446,.223)),(2.145,(.215,.218,.153))):
        sx,sy,sz=size
        at=(x+.029,cy,.875+sz/2)
        model.box("Коробка от компьютерных комплектующих", at, size, m["graphite"], .004)
        front = at[0]+sx/2+.001
        model.box("Матовая этикетка коробки",(front,cy,at[2]),(.002,sy*.85,sz*.80),m["black"],.001)
        if sy>.3:
            for offset in (-.11,0,.11):
                ctr=(front+.002,cy+offset,at[2]+.003)
                model.ring("Тиснёный контур вентилятора на коробке",ctr,.040,.0011,m["letter"],(0,math.pi/2,0),22)
                model.ring("Ступица на рисунке вентилятора",ctr,.010,.001,m["letter"],(0,math.pi/2,0),16)
        else:
            for i in range(-3,4):
                model.box("Контакт в логотипе микросхемы",(front+.003,cy+i*.008,at[2]),(.002,.003,.065),
                          m["letter"],.0003)
            model.box("Центр логотипа микросхемы",(front+.005,cy,at[2]),(.002,.052,.045),m["black"],.0006)
        model.box("Короткая золотистая маркировка",(front+.002,cy-sy*.34,at[2]-sz*.29),
                  (.002,sy*.13,.012),m["bronze"],.0006)


def desk(model,m):
    model.in_collection("06 · Компьютерный стол и кресло")
    y = 4.231
    model.box("Длинная дубовая столешница", (0,y,.775), (2.910,.745,.061), m["oak"], .012)
    model.box("Деревянная царга стола", (0,4.489,.687), (2.76,.033,.124), m["oak"], .004)
    model.box("Левая опора стола", (-1.393,4.216,.38), (.055,.631,.748), m["oak"], .004)
    model.box("Светлая тумба под столом", (1.021,y,.379), (.468,.626,.735), m["ash"], .007)
    for z in (.168,.379,.598):
        model.box("Фасад ящика тумбы", (1.021,y-.318,z), (.442,.039,.198), m["ash"], .004)
        handle(model,"Чёрная ручка тумбы",1.021,y-.341,z+.022,.137,m["black"])
    model.box("Опора монитора", (-.046,4.284,.821), (.278,.188,.024), m["black"], .007)
    model.box("Стойка монитора", (-.046,4.336,.933), (.069,.055,.218), m["graphite"], .008)
    model.box("Корпус монитора", (-.046,4.317,1.130), (.633,.056,.373), m["black"], .010)
    model.box("Матовая панель монитора", (-.046,4.286,1.134), (.610,.006,.343), m["screen"], .004)
    model.box("Индикатор питания монитора", (.225,4.283,.958), (.008,.003,.0022), m["lcd"], .0004)
    model.box("Тонкий коврик для клавиатуры и мыши", (.020,4.047,.807), (.712,.266,.004), m["seat"], .002)
    model.box("Чёрная клавиатура", (-.094,4.047,.818), (.449,.151,.023), m["graphite"], .004)
    for row in range(5):
        for col in range(20):
            if row == 0 and 5 <= col <= 10:
                continue
            x = -.305 + col*.0221
            ky = 3.989 + row*.025
            model.box("Клавиша клавиатуры",(x,ky,.834),(.0188,.0200,.010),m["black"],.0014)
            if (row+col)%3 != 0:
                model.box("Небольшая маркировка клавиши", (x-.002,ky+.002,.8393),
                          (.003,.0056,.0006), m["letter"], .0001)
    model.box("Пробел", (-.139,3.988,.834), (.129,.019,.010), m["black"], .0015)
    model.egg("Чёрная компьютерная мышь", (.240,4.053,.830), (.073,.112,.049), m["black"])
    model.box("Шов кнопок мыши", (.240,4.027,.849), (.0015,.047,.001), m["rubber"], .0004)
    model.box("Колесо прокрутки", (.240,4.032,.854), (.011,.017,.007), m["graphite"], .002)
    model.curve("Кабель от монитора",[(0,4.344,.997),(.062,4.574,.897),(-.035,4.559,.67),(.016,4.55,.44)],
                .0039,m["rubber"])

    x,cy = .673,4.281
    model.box("Белый корпус компьютера", (x,cy,1.038), (.205,.347,.453), m["white"], .009)
    model.box("Окрашенная передняя панель", (x,cy-.174,1.043), (.196,.017,.435), m["white"], .004)
    model.box("Выделенная зона решётки системника", (x,cy+.013,1.266), (.162,.224,.003), m["graphite"], .004)
    for i in range(18):
        model.box("Строчка вентиляционной сетки", (x,cy-.090+i*.012,1.268), (.158,.007,.002), m["ash"], .0008)
    for dx in (-.062,-.026,.018,.062):
        model.box("Порт или кнопка компьютера", (x+dx,cy-.184,1.192),(.013,.002,.006),m["graphite"],.0008)
    model.egg("Светодиод компьютера",(x+.062,cy-.186,1.204),(.004,.002,.004),m["lcd"])
    for dx in (-.074,.074):
        for dy in (-.131,.131):
            model.box("Прорезиненная ножка корпуса",(x+dx,cy+dy,.813),(.034,.033,.014),m["rubber"],.003)
    chair(model,m,3.42)


def chair(model,m,y):
    model.tube("Газлифт кресла",[(0,y,.128),(0,y,.468)],.041,m["graphite"],26)
    model.tube("Внешняя часть газлифта",[(0,y,.137),(0,y,.322)],.055,m["black"],24)
    for i in range(5):
        a = i*TAU/5+.28
        x,dy = math.cos(a),math.sin(a)
        model.curve("Луч пятилучья кресла",[(0,y,.160),(.102*x,y+.102*dy,.17),
                    (.225*x,y+.225*dy,.144),(.314*x,y+.314*dy,.087)],.028,m["black"])
        z=.046
        model.egg("Парный ролик кресла",(.314*x,y+.314*dy,z),(.076,.056,.077),m["rubber"])
    model.box("Мягкое сиденье кресла",(0,y+.016,.479),(.474,.464,.105),m["seat"],.041)
    for side in (-1,1):
        model.egg("Боковая поддержка сиденья",(side*.204,y+.013,.516),(.095,.445,.087),m["seat"])
        model.curve("Светлый кант сиденья",[(side*.231,y-.136,.517),(side*.249,y-.067,.538),
                    (side*.229,y+.139,.527),(side*.177,y+.220,.518)],.005,m["welt"])
        model.box("Кронштейн подлокотника",(side*.279,y-.017,.599),(.035,.045,.214),m["graphite"],.009)
        model.box("Прорезиненный подлокотник",(side*.283,y+.018,.710),(.068,.237,.036),m["black"],.012)
    bands=[(.513,.146,-.194),(.591,.191,-.208),(.778,.182,-.225),(.958,.225,-.248),
           (1.092,.236,-.255),(1.159,.199,-.258),(1.233,.143,-.262),(1.263,.084,-.266)]
    pts,faces=[],[]
    for z,width,dy in bands:
        for i in range(32):
            a=i*TAU/32
            pts.append((width*math.cos(a),y+dy+.047*math.sin(a),z))
    for r in range(len(bands)-1):
        for i in range(32):
            j=(i+1)%32
            faces.append((r*32+i,r*32+j,(r+1)*32+j,(r+1)*32+i))
    faces.extend((tuple(reversed(range(32))),tuple(range((len(bands)-1)*32,len(bands)*32))))
    model.mesh("Контурная спинка игрового кресла",pts,faces,m["seat"],smooth=True)
    for side in (-1,1):
        border=[(side*width*.97,y+dy-.012,z+.0015) for z,width,dy in bands]
        model.tube("Светлый боковой кант спинки",border,.014,m["welt"],12)
        px=side*.073
        model.box("Декоративная вставка ременного проёма",(px,y-.306,1.112),(.078,.013,.043),m["graphite"],.008)
        model.box("Тёмное углубление ременного проёма",(px,y-.315,1.112),(.059,.005,.025),m["rubber"],.004)


def books(model,m,rng,start,end,z):
    x=start
    while x+.028<end:
        thickness=min(end-x,rng.uniform(.028,.052))
        height=rng.uniform(.139,.225)
        depth=rng.uniform(.119,.177)
        cover = rng.choice(m["book"])
        bx=x+thickness/2
        y=4.515-depth/2+rng.uniform(-.012,.013)
        model.box("Блок страниц книги",(bx,y,z+height/2),(thickness-.006,depth-.008,height-.009),m["paper"],.0009)
        for dx in (-thickness/2+.0017,thickness/2-.0017):
            model.box("Тканевая крышка переплёта",(bx+dx,y,z+height/2),(.0035,depth,height),cover,.0008)
        front=y-depth/2
        model.box("Закруглённый корешок книги",(bx,front,z+height/2),(thickness,.012,height),cover,.0030)
        for h in (.18,.49,.58,.80):
            if rng.random()>.19:
                model.box("Тиснение на корешке",(bx,front-.0066,z+h*height),
                          (thickness*.63,.0015,.0029),m["letter"],.0004)
        x+=thickness+rng.uniform(.003,.008)


def display_box(model,m,x,y,z):
    model.box("Донышко упаковки коллекционной фигурки",(x,y,z+.016),(.111,.11,.029),m["paper"],.002)
    model.box("Задник коллекционной упаковки",(x,y+.048,z+.092),(.111,.011,.158),m["paper"],.002)
    model.box("Крышка коллекционной упаковки",(x,y,z+.162),(.111,.11,.022),m["paper"],.002)
    for dx in (-.049,.049):
        model.box("Узкая боковина коллекционной коробки",(x+dx,y,z+.091),(.012,.111,.145),m["paper"],.002)
    model.egg("Голова коллекционной фигурки",(x,y-.012,z+.111),(.062,.054,.056),m["cream"])
    model.egg("Худи коллекционной фигурки",(x,y-.009,z+.061),(.035,.027,.050),m["graphite"])
    for dx in (-.015,.015):
        model.egg("Глаз коллекционной фигурки",(x+dx,y-.038,z+.112),(.009,.005,.010),m["black"])
    model.box("Плашка упаковки фигурки",(x,y-.056,z+.162),(.061,.002,.008),m["graphite"],.001)


def airplane(model,m,x,y,z):
    model.box("Подставка макета самолёта",(x,y,z+.006),(.123,.100,.012),m["graphite"],.004)
    model.tube("Стойка макета самолёта",[(x,y,z+.010),(x,y,z+.070)],.006,m["steel"])
    model.egg("Фюзеляж макета самолёта",(x,y,z+.073),(.345,.035,.038),m["airframe"])
    for side in (-1,1):
        points=[(x-.03,y,z+.071),(x+.076,y,z+.071),(x-.046,y+side*.153,z+.080),
                (x-.102,y+side*.151,z+.080)]
        panel=model.mesh("Крыло макета самолёта",points,[(0,1,2,3)],m["airframe"])
        panel.modifiers.new("Толщина крыла","SOLIDIFY").thickness=.004
        model.egg("Гондола макета самолёта",(x+.011,y+side*.053,z+.066),(.077,.024,.021),m["airframe"])
    model.mesh("Киль макета самолёта",[(x-.15,y,z+.080),(x-.085,y,z+.083),(x-.12,y,z+.132)],
               [(0,1,2)],m["airframe"])


def model_tank(model,m,x,y,z):
    model.box("Подставка коллекционной модели",(x,y,z+.006),(.201,.121,.012),m["graphite"],.004)
    for side in (-1,1):
        model.box("Гусеничная лента миниатюры",(x,y+side*.042,z+.029),(.169,.022,.035),m["rubber"],.006)
        for i in range(6):
            wx=x-.063+i*.024
            yy=y+side*.052
            model.tube("Каток миниатюры",[(wx,yy,z+.029),(wx,yy+side*.005,z+.029)],.011,m["army"],14)
    model.box("Корпус коллекционной миниатюры",(x,y,z+.050),(.153,.084,.025),m["army"],.007)
    model.egg("Башенка коллекционной миниатюры",(x-.021,y,z+.071),(.066,.065,.039),m["army"])
    model.tube("Тонкая деталь коллекционной миниатюры",[(x-.018,y,z+.073),(x+.097,y,z+.083)],.003,m["army"])


def shelves(model,m,rng):
    model.in_collection("07 · Полки, книги и коллекция")
    levels=(.973,1.262,1.550,1.839,2.127)
    for side in (-1,1):
        x=side*1.142
        for dx in (-.230,.230):
            model.box("Чёрная стойка стеллажа",(x+dx,4.574,1.562),(.021,.028,1.267),m["black"],.002)
        for i,z in enumerate(levels):
            model.box("Дубовая полка",(x,4.495,z),(.637,.286,.031),m["oak"],.005)
            for dx in (-.23,.23):
                model.mesh("Треугольный кронштейн",[(x+dx,4.591,z-.094),(x+dx,4.591,z-.014),
                           (x+dx,4.384,z-.014)],[(0,1,2)],m["black"])
            top=z+.016
            if i==3:
                if side<0:
                    airplane(model,m,x,4.487,top)
                else:
                    model_tank(model,m,x,4.465,top)
            elif i in (0,4):
                prop_x=x-.213 if side<0 else x+.207
                display_box(model,m,prop_x,4.472,top)
                books(model,m,rng,x-.126 if side<0 else x-.276,
                      x+.281 if side<0 else x+.099,top)
            else:
                books(model,m,rng,x-.278,x+.273,top)


def seam_surface(model, name, at, size, m, pillow=False):
    x,y,z=at
    sx,sy,sz=size
    nx,ny=58,36
    points,faces,uvs=[],[],[]
    for side in (1,-1):
        for row in range(ny+1):
            v=2*row/ny-1
            for col in range(nx+1):
                u=2*col/nx-1
                rounding=1-(.11 if pillow else .031)*max(abs(u*v)-.58,0)/.42
                edge=min(1-u*u,1-v*v)
                swell=edge**.37 if pillow else .28+.72*min(1,edge*7)**.55
                ripple=math.sin(v*34+u*7)*math.sin(u*11+v*5)
                wrinkle=(.004 if pillow else .0055)*ripple*(.25+.75*(1-edge))
                zz=z+side*(.004+sz/2*swell)+wrinkle
                points.append((x+u*sx/2*rounding,y+v*sy/2*rounding,zz))
                uvs.append(((u+1)/2,(v+1)/2))
    row_size=nx+1
    count=row_size*(ny+1)
    for base in (0,count):
        for row in range(ny):
            for col in range(nx):
                i=base+row*row_size+col
                face=(i,i+1,i+row_size+1,i+row_size)
                faces.append(face if base==0 else face[::-1])
    perimeter=list(range(nx+1))+[r*row_size+nx for r in range(1,ny+1)]
    perimeter+=list(range(ny*row_size+nx-1,ny*row_size-1,-1))
    perimeter+=[r*row_size for r in range(ny-1,0,-1)]
    for i,j in zip(perimeter,perimeter[1:]+perimeter[:1]):
        faces.append((j,i,i+count,j+count))
    obj=model.mesh(name,points,faces,m,uvs,smooth=True)
    return obj


def bed(model,m):
    model.in_collection("08 · Кровать, текстиль и 3D-принтер")
    x,y = .430,.492
    for side in (-1,1):
        yy=y+side*.430
        model.box("Длинная царга деревянной кровати",(x,yy,.304),(1.962,.038,.153),m["honey"],.007)
    for side in (-1,1):
        xx=x+side*.997
        height=.853 if side<0 else .704
        for yy in (y-.440,y+.440):
            model.box("Ножка и стойка деревянной кровати",(xx,yy,height/2),(.071,.067,height),m["honey"],.006)
        model.box("Верхняя перекладина спинки кровати",(xx,y,height-.047),(.065,.856,.074),m["honey"],.006)
        model.box("Нижняя перекладина спинки кровати",(xx,y,.333),(.050,.840,.082),m["honey"],.004)
        for slat in range(8):
            yy=y-.347+slat*.099
            bar=height-.416
            model.box("Вертикальная рейка спинки кровати",(xx,yy,.376+bar/2),
                      (.027,.034,bar),m["honey"],.003)
    model.box("Матрас под покрывалом",(x,y,.435),(1.897,.834,.203),m["navy"],.039)
    seam_surface(model,"Синее покрывало со складками",(x,y,.506),(1.932,.868,.097),m["navy"])
    for yy in (y-.430,y+.43):
        model.tube("Тонкий кант покрывала",[(x-.935,yy,.484),(x,yy,.475),(x+.925,yy,.484)],
                   .0026,m["navy"],10)
    seam_surface(model,"Бежевая подушка с прошитым краем",(-.316,.482,.599),
                 (.402,.595,.151),m["cream"],pillow=True)


def printer(model,m):
    x,y = 1.238,1.745
    model.box("Столик принтера · тёмная столешница",(x,y,.764),(.502,.590,.048),m["dark_wood"],.006)
    model.box("Нижняя полка столика принтера",(x,y,.235),(.459,.543,.039),m["dark_wood"],.004)
    for dx in (-.216,.216):
        for dy in (-.251,.251):
            model.box("Квадратная ножка столика",(x+dx,y+dy,.382),(.051,.051,.747),m["dark_wood"],.004)
    model.box("Картонная коробка на нижней полке",(x+.016,y+.035,.328),(.373,.347,.149),m["paper"],.005)
    model.box("Крышка картонной коробки",(x+.016,y+.035,.414),(.391,.367,.040),m["ash"],.005)
    model.box("Тонкая этикетка картонной коробки",(x-.178,y+.035,.326),(.002,.096,.039),m["white"],.001)

    # Printer orientation is toward the aisle, with its spool above the gantry.
    x-=.006
    for dy in (-.193,.193):
        model.box("Алюминиевый профиль основания принтера",(x,y+dy,.826),(.409,.040,.046),m["black"],.004)
        for dx in (-.172,.172):
            model.egg("Винт крепления принтера",(x+dx,y+dy,.852),(.012,.012,.007),m["steel"])
        yy=y+dy
        model.box("Вертикальная стойка рамы принтера",(x+.125,yy,1.107),(.035,.037,.571),m["black"],.003)
        model.box("Узкая канавка алюминиевого профиля",(x+.105,yy,1.105),(.003,.010,.523),m["graphite"],.001)
        model.tube("Ходовой винт оси Z",[(x+.101,yy-.028,.889),(x+.101,yy-.028,1.38)],.0045,m["steel"],14)
    for z in (1.391,1.129):
        model.box("Поперечина рамы принтера",(x+.124,y,z),(.037,.418,.030),m["black"],.004)
        model.box("Паз поперечины рамы принтера",(x+.104,y,z+.002),(.003,.386,.007),m["graphite"],.001)
    model.box("Подвижное основание печатного стола",(x-.043,y,.861),(.305,.362,.025),m["graphite"],.004)
    model.box("Матовая платформа для печати",(x-.043,y,.889),(.309,.357,.014),m["black"],.004)
    model.box("Поверхность печатной платформы",(x-.043,y,.897),(.291,.339,.003),m["graphite"],.001)
    model.box("Каретка печатающей головки",(x+.089,y-.063,1.119),(.076,.077,.068),m["graphite"],.005)
    model.tube("Маленькое сопло печатающей головки",[(x+.070,y-.058,1.052),(x+.070,y-.058,1.085)],
               .0055,m["bronze"],14)
    model.ring("Вентилятор каретки",(x+.049,y-.063,1.120),.025,.004,m["black"],(0,math.pi/2,0),27)
    for i in range(5):
        a=i*TAU/5
        model.tube("Лопасть вентилятора",[(x+.045,y-.063,1.120),
                   (x+.045,y-.063+math.cos(a)*.021,1.120+math.sin(a)*.021)],.0024,m["black"],7)
    model.box("Наклонный пульт 3D-принтера",(x-.166,y-.166,.861),(.108,.113,.046),m["black"],.005,(0,.27,0))
    model.box("Синий дисплей пульта",(x-.174,y-.176,.885),(.054,.061,.003),m["lcd"],.001,(0,.27,0))
    for i in range(3):
        model.box("Светлая строка на дисплее",(x-.178+i*.014,y-.179,.887+i*-.0039),
                  (.002,.039,.001),m["white"],.0003,(0,.27,0))

    reel=(x+.124,y+.047,1.515)
    model.tube("Держатель катушки",[(x+.124,y+.047,1.399),(x+.124,y+.047,1.515)],.014,m["black"],16)
    for dx in (-.055,.055):
        model.tube("Борт катушки для филамента",[(reel[0]+dx-.005,reel[1],reel[2]),
                   (reel[0]+dx+.005,reel[1],reel[2])],.093,m["graphite"],48)
    for i in range(22):
        dx=-.046+i*.00435
        model.ring("Виток синей нити",(reel[0]+dx,reel[1],reel[2]),.081,.0027,m["blue_spool"],
                   (0,math.pi/2,0),50)
    model.tube("Ось катушки для филамента",[(x+.031,y+.047,1.515),(x+.199,y+.047,1.515)],.016,m["steel"],18)
    model.curve("Нить подачи принтера",[(x+.118,y-.032,1.528),(x+.074,y-.135,1.486),
                 (x+.029,y-.096,1.318),(x+.087,y-.063,1.149)],.00175,m["white"])
    model.curve("Провод печатающей головы",[(x+.089,y-.048,1.156),(x+.260,y+.155,1.372),
                (x+.252,y+.202,.996),(x+.166,y+.185,.848)],.0051,m["rubber"])


def chandelier(model,m):
    model.in_collection("09 · Люстра с деревянными рамками")
    y=2.458
    model.tube("Чёрная потолочная чаша",[ (0,y,2.655),(0,y,2.698) ],.087,m["black"],36)
    model.tube("Чёрная подвесная ножка",[(0,y,2.435),(0,y,2.671)],.014,m["black"],22)
    model.tube("Центральный узел люстры",[(0,y,2.398),(0,y,2.444)],.082,m["black"],35)
    for i in range(6):
        a=i*TAU/6+.18
        def place(radial,across,z):
            return (radial*math.cos(a)-across*math.sin(a),y+radial*math.sin(a)+across*math.cos(a),z)
        model.tube("Металлический луч люстры",[place(.045,0,2.420),place(.285,0,2.427)],.016,m["black"],16)
        # Rectangular wood frame with a shorter inner edge and a tapered pitch.
        points=[place(.177,-.070,2.432),place(.399,-.112,2.495),place(.425,.109,2.477),
                place(.177,.071,2.420)]
        for p,q in zip(points,points[1:]+points[:1]):
            px,py,pz=p
            qx,qy,qz=q
            length=math.dist(p,q)
            angle=math.atan2(qy-py,qx-px)
            pitch=math.atan2(pz-qz,math.hypot(qx-px,qy-py))
            model.box("Деревянная планка открытого плафона",((px+qx)/2,(py+qy)/2,(pz+qz)/2),
                      (length+.011,.024,.058),m["oak"],.0035,(0,pitch,angle))
        model.tube("Тёмный патрон лампы",[place(.163,0,2.417),place(.239,0,2.437)],.029,m["black"],22)
        model.egg("Тёплая лампа в открытой рамке",place(.283,0,2.435),(.089,.082,.080),m["bulb"])
