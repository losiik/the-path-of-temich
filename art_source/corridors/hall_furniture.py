"""Cabinetry, clothes and entryway details from the hallway references."""

import math

from modeling import TAU
from dog_key_holder import dog_key_holder


def closet(model,m,wall):
    model.in_collection("05 · Шкаф-купе вдоль кухни")
    front,back=wall-.371,wall+.017
    low,high=-.414,1.971
    center=(low+high)/2
    model.box("Тёмная глубина встроенного шкафа",((front+back)/2,center,1.318),
              (back-front,high-low,2.553),m["closet"],.007)
    for y in (low,high):
        model.box("Торец шкафа из тёплого ореха",((front+back)/2-.006,y,1.311),
                  (back-front+.031,.062,2.596),m["vertical_wood"],.006)
    for z in (.087,2.530):
        model.box("Ореховая обвязка шкафа",((front+back)/2-.020,center,z),
                  (back-front+.062,high-low+.087,.128),m["vertical_wood"],.006)
        for i in (-1,0,1):
            model.box("Стальная направляющая раздвижного шкафа",(front-.018+i*.011,center,z),
                      (.007,high-low-.061,.028),m["aluminum"],.002)
    width=(high-low-.068)/4
    for i in range(4):
        yc=low+.034+(i+.5)*width
        x=front+(.023 if i%2 else -.009)
        model.box("Ореховое полотно двери шкафа",(x,yc,1.310),(.042,width-.012,2.354),m["closet"],.004)
        for direction in (-1,1):
            edge=yc+direction*(width/2-.012)
            model.box("Серебристый вертикальный профиль шкафа",(x-.026,edge,1.310),
                      (.028,.021,2.37),m["aluminum"],.003)
            model.box("Матовая вставка в алюминиевом профиле",(x-.040,edge,1.310),
                      (.002,.006,2.342),m["black"],.0004)
        for z in (.139,2.485):
            model.box("Тонкий горизонтальный профиль шкафа",(x-.024,yc,z),
                      (.018,width-.011,.016),m["aluminum"],.002)


def commode(model,m):
    model.in_collection("06 · Комод, телефон, ключи и зеркало")
    x,y=-1.676,-.757
    width,depth=.436,.329
    model.box("Светлый дубовый верх комода",(x,y,.795),(width+.037,depth+.029,.041),m["wood"],.004)
    model.box("Деревянная задняя стенка комода",(x,y+.151,.404),(width,.028,.75),m["vertical_wood"],.003)
    for side in (-1,1):
        model.box("Деревянная боковина комода",(x+side*(width/2-.012),y,.404),
                  (.028,depth,.755),m["vertical_wood"],.004)
    for i,key in enumerate(("red","yellow","bin_white","green")):
        z=.075+i*.176
        model.box("Открытая полка для цветного ящика",(x,y,z),(width-.045,depth-.022,.022),m["wood"],.003)
        bin_y=y-.059
        model.box("Округлый цветной выдвижной лоток",(x,bin_y,z+.079),
                  (width-.078,.247,.121),m[key],.017)
        model.box("Широкая кромка цветного лотка",(x,bin_y,z+.144),
                  (width-.064,.263,.021),m[key],.006)
    telephone(model,m,x-.104,y-.002,.825)
    set_of_keys(model,m,x+.076,y-.098,.817)
    tin(model,m,x+.143,y+.102,.815)

    mirror_y=-.477
    model.box("Дубовая панель за вертикальным зеркалом",(-1.674,mirror_y+.022,1.443),
              (.447,.069,2.210),m["vertical_wood"],.006)
    mirror=model.box("Высокое зеркало над комодом",(-1.674,mirror_y-.025,1.473),
                     (.388,.006,1.072),m["mirror"],.0024)
    mirror.hide_probe_plane=True
    for dx in (-.166,.166):
        for z in (.975,1.971):
            at=(-1.674+dx,mirror_y-.031,z)
            model.tube("Металлическая заглушка зеркала",[at,(at[0],at[1]-.004,at[2])],
                       .008,m["aluminum"],26)

    # The key holder sits on the exposed wardrobe gable, beside the mirror.
    ky=-.467
    model.box("Ореховая торцевая панель под ключницей",(-1.914,ky+.025,1.313),
              (.348,.052,2.598),m["vertical_wood"],.004)
    dog_key_holder(model,m)
    return mirror


def tin(model,m,x,y,z):
    model.box("Голубая жестяная коробочка",(x,y,z+.055),(.073,.073,.11),m["tin"],.004)
    model.box("Крышка жестяной коробочки",(x,y,z+.112),(.079,.079,.014),m["tin"],.003)
    # Faded little dots on the printed tin imitate the mottled label in the photo.
    for i in range(11):
        t=i*2.399963
        radius=.026*math.sqrt((i+1)/11)
        xx=x+radius*math.cos(t)
        zz=z+.056+radius*math.sin(t)
        model.egg("Элемент рисунка жестяной коробочки",(xx,y-.0374,zz),
                  (.013,.0016,.009),m["ivory"] if i%3 else m["brass"])


def set_of_keys(model,m,x,y,z):
    model.ring("Кольцо ключей на комоде",(x,y,z+.0028),.022,.0025,m["aluminum"],None,30)
    for i in range(3):
        angle=(i-1)*.49
        xx=x+.038*math.cos(angle)
        yy=y+.036*math.sin(angle)
        model.box("Ключ на комоде",(xx,yy,z+.006),(.056,.010,.004),
                  m["aluminum"] if i%2 else m["brass"],.001,(0,0,angle))
        model.box("Зубцы ключа на комоде",(xx+.018*math.cos(angle),yy+.018*math.sin(angle),z+.006),
                  (.019,.016,.004),m["aluminum"],.001,(0,0,angle))


def telephone(model,m,x,y,z):
    model.box("Клин корпуса стационарного телефона",(x,y,z+.026),(.167,.178,.050),m["phone"],.013)
    model.box("Наклонная панель клавиатуры телефона",(x+.026,y+.014,z+.056),
              (.095,.128,.021),m["phone"],.005,(-.13,0,0))
    for row in range(4):
        for col in range(3):
            model.box("Кнопка телефонной клавиатуры",(x+col*.020,y-.020+row*.019,z+.065+row*.002),
                      (.014,.014,.006),m["ivory"] if row==0 else m["aluminum"],.002)
    model.box("Экран стационарного телефона",(x+.022,y+.059,z+.075),(.065,.017,.007),m["rubber"],.003)
    side=x-.053
    model.curve("Телефонная трубка",[(side,y-.074,z+.067),(side,y-.033,z+.104),
                (side,y+.044,z+.101),(side,y+.078,z+.076)],.017,m["phone"])
    for sign in (-1,1):
        model.egg("Капсюль телефонной трубки",(side,y+sign*.076,z+.072),(.043,.043,.041),m["phone"])
    points=[]
    for i in range(95):
        t=i/94
        points.append((x-.075+.129*t,y-.092-.032*math.sin(math.pi*t)+.004*math.cos(t*TAU*15),
                       z+.009+.004*math.sin(t*TAU*15)))
    model.tube("Витой провод телефона",points,.0015,m["rubber"],7)


def draped_coat(model,m,x,y,top,length,width,color,puffy):
    rings,around=39,48
    points,faces=[],[]
    for row in range(rings+1):
        t=row/rings
        width_at=width*(.63+.39*math.sin(math.pi*min(t*1.52,1))+.15*t)
        for i in range(around):
            a=i*TAU/around
            ripple=.014*math.sin(5*a+t*7)+.008*math.sin(9*a-t*10)
            quilting=(.006*math.cos(t*TAU*6) if puffy else .003*math.sin(t*6+a))
            xx=x+(width_at/2+ripple+quilting)*math.cos(a)+.045*t
            yy=y+(.073+.025*t+ripple+quilting)*math.sin(a)+.025*math.sin(t*3)
            zz=top-t*length+.024*t*t*math.sin(a*3+1)
            points.append((xx,yy,zz))
    for row in range(rings):
        for i in range(around):
            j=(i+1)%around
            faces.append((row*around+i,row*around+j,(row+1)*around+j,(row+1)*around+i))
    coat=model.mesh("Стёганая бордовая куртка" if puffy else "Длинное тёмное пальто",
                   points,faces,m[color],smooth=True)
    coat.modifiers.new("Толщина подкладки","SOLIDIFY").thickness=.009
    hinge=y+.008
    model.egg("Собранный капюшон на вешалке",(x,hinge,top-.026),
              (width*.72,.183,.209),m[color])
    model.egg("Тёмная складка внутри капюшона",(x,hinge+.076,top-.011),
              (width*.45,.036,.115),m["black"])
    for sign in (-1,1):
        model.curve("Свисающий рукав",[(x+sign*width*.34,y+.031,top-.11),
                    (x+sign*width*.55,y+.029,top-.265),
                    (x+sign*width*.47,y+.096,top-.49),
                    (x+sign*width*.42+.041,y+.083,top-length*.82)],
                    .055 if puffy else .048,m[color])
    model.curve("Скрытая вертикальная застёжка",[(x,y+.091,top-.11),(x+.018,y+.099,top-.36),
                (x+.025,y+.107,top-length*.73),(x+.042,y+.099,top-length+.048)],.0026,m["black"])
    for side in (-1,1):
        model.tube("Узкая окантовка кармана",[(x+side*.107,y+.084,top-length*.51),
                   (x+side*.065,y+.100,top-length*.61)],.0033,m[color],10)


def sneaker(model,m,x,y,z,color,sole):
    model.egg("Резиновая подошва кроссовка",(x,y,z+.016),(.105,.243,.033),m[sole])
    model.egg("Тканевый верх кроссовка",(x,y-.006,z+.050),(.093,.235,.073),m[color])
    model.egg("Мягкий задник кроссовка",(x,y-.055,z+.068),(.083,.108,.085),m[color])
    model.egg("Тёмный вход в кроссовок",(x,y-.061,z+.098),(.050,.069,.021),m["black"])
    for row in range(4):
        yy=y-.025+row*.018
        height=z+.078+(.005 if row<2 else 0)
        model.tube("Перехлёст шнурков",[(x-.029,yy-.007,height),(x+.028,yy+.005,height+.006)],
                   .0024,m[sole],8)
        model.tube("Перехлёст шнурков",[(x+.029,yy-.007,height),(x-.028,yy+.005,height+.006)],
                   .0022,m[sole],8)


def coat_station(model,m,wall_y):
    model.in_collection("07 · Скамья, вешалка и обувь")
    x,y=-2.270,wall_y+.169
    model.box("Дубовая скамья в прихожей",(x,y,.466),(1.428,.353,.054),m["wood"],.007)
    model.box("Нижняя полка скамьи под обувь",(x,y,.172),(1.371,.309,.037),m["wood"],.005)
    for side in (-1,1):
        model.box("Дубовая боковина скамьи",(x+side*.679,y,.248),(.065,.324,.441),m["vertical_wood"],.006)
    model.box("Задняя царга скамьи",(x,y-.151,.388),(1.34,.039,.096),m["vertical_wood"],.004)
    for shoe_x,color,sole in ((-1.976,"shoe_light","ivory"),(-2.626,"shoe_dark","aluminum")):
        for dx in (-.057,.057):
            sneaker(model,m,shoe_x+dx,y+.010,.191,color,sole)

    rail_y=wall_y+.027
    model.box("Дубовая планка настенной вешалки",(x,rail_y,1.831),(1.423,.050,.137),m["wood"],.006)
    for i in range(6):
        xx=x-.570+i*.227
        hook_y=rail_y+.030
        model.curve("Двойной металлический крючок вешалки",
                    [(xx,hook_y,1.817),(xx,hook_y+.062,1.756),(xx,hook_y+.108,1.834),(xx,hook_y+.087,1.922)],
                    .0085,m["aluminum"])
        model.curve("Малый металлический крючок",
                    [(xx,hook_y,1.798),(xx,hook_y+.034,1.759),(xx,hook_y+.066,1.775),(xx,hook_y+.067,1.823)],
                    .006,m["aluminum"])
        model.egg("Круглый наконечник крючка",(xx,hook_y+.086,1.921),(.026,.028,.025),m["aluminum"])
    draped_coat(model,m,-1.994,wall_y+.116,1.79,.786,.300,"red_coat",True)
    draped_coat(model,m,-2.514,wall_y+.119,1.79,.995,.333,"black_coat",False)


def front_door(model,m,wall_x):
    model.in_collection("08 · Входная дверь и домофон")
    x,y=wall_x+.007,-1.6926
    model.box("Деревянная входная дверь",(x,y,1.042),(.050,.951,2.019),m["wood"],.008)
    model.box("Светлая внутренняя панель двери",(x+.029,y,1.042),(.016,.899,1.961),
              m["entrance_oak"],.006)
    for side in (-1,1):
        model.box("Чёрный дверной уплотнитель",(x+.023,y+side*.482,1.05),(.022,.016,2.03),m["rubber"],.002)
    for z in (.037,2.074):
        model.box("Горизонтальный уплотнитель входной двери",(x+.024,y,z),
                  (.021,.976,.017),m["rubber"],.002)
    model.tube("Никелевое кольцо глазка",[(x+.034,y,1.537),(x+.046,y,1.537)],.014,m["aluminum"],24)
    model.tube("Тёмное стекло глазка",[(x+.046,y,1.537),(x+.047,y,1.537)],.006,m["black"],24)
    hand_y=y+.355
    for z,radius in ((.845,.025),(1.023,.022),(1.200,.020)):
        model.tube("Круглая накладка замка или ручки",[(x+.033,hand_y,z),(x+.059,hand_y,z)],
                   radius,m["aluminum"],32)
        model.tube("Тёмная вставка личинки",[(x+.058,hand_y,z),(x+.061,hand_y,z)],
                   radius*.49,m["black"],20)
    model.curve("Металлическая ручка входной двери",[(x+.058,hand_y,1.024),
                (x+.098,hand_y-.011,1.024),(x+.094,hand_y-.076,1.024),
                (x+.077,hand_y-.112,1.024)],.010,m["aluminum"])
    model.box("Стальная планка порога входной двери",(x+.035,y,.036),(.072,.985,.023),m["aluminum"],.003)


def entry_hardware(model,m,wall_x):
    x=wall_x+.023
    y=-2.383
    model.box("Светлая рамка электрощитка",(x+.012,y,2.003),(.079,.330,.463),m["ivory"],.006)
    model.box("Тёмная дверца электрощитка",(x+.057,y,2.005),(.020,.266,.380),m["black"],.003)
    for i in range(6):
        model.box("Маленькое углубление электрощитка",(x+.070,y,1.877+i*.038),
                  (.002,.226,.003),m["rubber"],.0005)
    model.box("Узкая настенная панель домофона",(x+.014,y,1.385),(.044,.094,.231),m["ivory"],.006)
    model.curve("Белая трубка домофона",[(x+.026,y,1.477),(x+.060,y,1.448),
                 (x+.059,y,1.341),(x+.043,y,1.292)],.019,m["ivory"])
    model.curve("Петля провода от домофона",[(x+.052,y,1.290),(x+.038,y-.041,1.215),
                 (x+.027,y+.050,1.187),(x+.020,y+.022,1.334)],.0029,m["ivory"])
    for z in (.25,1.12):
        model.box("Светлая рамка розетки или выключателя",(x,-1.042,z),(.031,.078,.073),m["ivory"],.004)
        model.box("Светлая вставка настенной рамки",(x+.016,-1.042,z),(.007,.048,.048),m["aluminum"],.003)
