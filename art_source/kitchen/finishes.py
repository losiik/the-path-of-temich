"""Finishes and window treatment drawn from the three kitchen views."""

import math
import random

import numpy as np

from modeling import patch


def materials(k):
    solids = {
        "plaster": ((.49,.353,.190),.92,0),
        "ceiling": ((.72,.69,.62),.91,0),
        "ivory": ((.77,.73,.63),.56,0),
        "worktop": ((.79,.79,.74),.35,0),
        "cherry": ((.125,.047,.026),.54,0),
        "cherry_edge": ((.087,.034,.022),.56,0),
        "dark_wood": ((.039,.024,.016),.63,0),
        "steel": ((.47,.47,.44),.31,.81),
        "bright_steel": ((.70,.69,.66),.21,.86),
        "black": ((.022,.023,.024),.45,0),
        "glazed": ((.072,.081,.071),.25,.25),
        "hob": ((.019,.021,.022),.19,.43),
        "hood": ((.064,.061,.057),.48,.61),
        "oven_glass": ((.033,.035,.038),.22,.39),
        "tile": ((.72,.69,.61),.38,0),
        "grout": ((.42,.385,.31),.82,0),
        "pink_sink": ((.49,.18,.21),.34,0),
        "brass": ((.46,.28,.107),.32,.68),
        "shade": ((.81,.68,.43),.40,0),
        "burgundy": ((.195,.044,.055),.73,0),
        "bench": ((.057,.029,.022),.74,0),
        "green": ((.075,.23,.124),.52,0),
        "dark_green": ((.028,.105,.041),.29,0),
        "red": ((.48,.055,.049),.40,0),
        "blue": ((.079,.243,.39),.44,0),
        "purple": ((.21,.095,.25),.80,0),
        "paper": ((.73,.69,.56),.81,0),
        "liquid": ((.102,.044,.012),.29,0),
        "foam": ((.68,.53,.30),.81,0),
        "night": ((.011,.020,.034),.38,.05),
        "glass_prop": ((.24,.31,.32),.15,.18),
    }
    m = {name:k.material(name,color,rough,metal,bump=.0007 if name in {"plaster","bench","paper"} else 0)
         for name,(color,rough,metal) in solids.items()}
    m["bulb"] = k.material("Warm bulb",(.95,.68,.35),.42,emit=2.1)
    m["led"] = k.material("Cool LED strips",(.71,.86,1),.36,emit=2.8)
    m["city"] = k.material("Distant lit windows",(.75,.49,.20),.65,emit=.8)
    m["display"] = k.material("Oven display",(.44,.67,.26),.65,emit=.65)
    wood = patch(k,"Cherry veneer swatch","left",(763,300,837,552),(192,512))
    m["veneer"] = k.material("Cherry veneer on kitchen doors",(.125,.047,.026),.58,texture=wood)
    m["plaid"] = k.material("Woven ochre and burgundy plaid",(.45,.28,.14),.88,texture=plaid(k))
    m["tablecloth"] = k.material("Patterned kitchen oilcloth",(.54,.30,.13),.46,texture=oilcloth(k))
    return m


def plaid(k):
    n=768
    y,x=np.indices((n,n),dtype=np.float32)
    x /= n
    y /= n
    v=(np.mod(x*4+.09,1)<.38)
    h=(np.mod(y*8+.12,1)<.40)
    thin=(np.mod(x*4+.09,1)<.052)|(np.mod(y*8+.12,1)<.062)
    color=np.empty((n,n,3),np.float32)
    color[:]=[.708,.547,.320]
    color[v]=[.595,.456,.262]
    color[h]=[.497,.193,.225]
    color[v&h]=[.361,.115,.163]
    color*= (1-.13*thin)[...,None]
    warp=.010*np.cos(x*TAU*257)+.008*np.sin(y*TAU*283)+.008*np.sin((x+y)*TAU*61)
    colors=np.concatenate((np.clip(color+warp[...,None],0,1),np.ones((n,n,1))),axis=-1)
    return k.image("Curtain checked fabric",colors)


TAU=math.tau


def oilcloth(k):
    n=768
    y,x=np.indices((n,n),dtype=np.float32)
    x/=n
    y/=n
    paint=np.empty((n,n,3),np.float32)
    a=np.abs(x-.5)
    paint[:]=[.66,.374,.16]
    paint[(a>.263)&(a<.286)]=[.59,.204,.242]
    paint[(a>.286)&(a<.317)]=[.63,.402,.14]
    paint[(a>.317)&(a<.339)]=[.36,.423,.157]
    paint[(a>.187)&(a<.263)]=[.368,.253,.205]
    paint[a<.181]=[.64,.52,.33]
    vertical=np.mod(x*36,1)
    horizontal=np.mod(y*35,1)
    paint[(a<.181)&((vertical<.24)|(horizontal<.26))]=[.58,.22,.28]
    paint[(a<.181)&((vertical>.64)|(horizontal>.66))]=[.25,.48,.51]
    for cy,cx in [(cy,cx) for cy in np.arange(-.04,1.18,.18) for cx in (.08,.92)]:
        px,py=x-cx,(y-cy)*1.6
        r=np.sqrt(px*px+py*py)
        ring=(r>.050)&(r<.063)
        paint[r<.061]=[.70,.63,.40]
        paint[ring]=[.31,.45,.39]
        for i in range(10):
            angle=TAU*i/10
            dot=(px-.037*math.cos(angle))**2+(py-.037*math.sin(angle))**2 < .000065
            paint[dot]=[.43,.25,.29] if i%2 else [.25,.37,.31]
        paint[r<.018]=[.354,.22,.337]
    for cx in (.272,.728):
        dots=((x-cx)/.008)**2+((np.mod(y+.018,.035)-.0175)/.009)**2<1
        paint[dots]=[.49,.332,.43]
    paint*=.86
    paint+=.015*np.sin((x+y)*TAU*130)[...,None]
    return k.image("Ochre printed oilcloth",np.concatenate((paint,np.ones((n,n,1))),axis=-1))


def entrance(k,m):
    k.in_collection("01 · Kitchen surfaces")
    west,east,y=-4.85,-1.4226,2.085
    left,right=-2.967,-2.083
    head=2.096
    for x0,x1,z0,z1 in [(west,left,0,2.68),(right,east,0,2.68),(left,right,head,2.68)]:
        k.box("Ochre plaster around the hall opening",((x0+x1)/2,y,(z0+z1)/2),
              (x1-x0,.024,z1-z0),m["plaster"],.001)
    middle=(left+right)/2
    for x in (left,right):
        k.box("Wooden doorway casing upright",(x,y,head/2),(.061,.086,head),m["dark_wood"],.006)
        k.box("Thin cherry inner jamb",(x+(.013 if x==left else -.013),y-.037,head/2),
              (.022,.106,head),m["cherry"],.004)
    k.box("Wooden doorway casing head",(middle,y,head),(right-left+.062,.088,.059),m["dark_wood"],.006)
    k.box("Low doorway threshold",(middle,y-.006,.015),(right-left,.098,.021),m["cherry_edge"],.004)
    k.box("South wall cornice",((west+east)/2,y+.029,2.653),(east-west,.047,.043),m["ivory"],.004)
    k.box("Entrance pillar skirting",(-3.543,y+.033,.055),(1.087,.039,.096),m["cherry"],.004)

    x,z=-3.580,1.647
    w,h=.414,.362
    image=k.sample("Still life with a green kettle","corner",
                   [(289,180),(442,201),(285,318),(443,324)],(480,410))
    art=k.material("Still life with a green kettle",(.45,.34,.23),.83,texture=image)
    k.box("Dark wooden frame on the entrance pier",(x,y+.025,z),(w,.026,h),m["dark_wood"],.008)
    k.box("Inset bevel of the painting",(x,y+.039,z),(w-.035,.008,h-.035),m["cherry"],.003)
    k.pane("Still life on the entrance pier",(x,y+.045,z),(-w+.058,0,0),(0,0,h-.061),art)

    x,z=-3.596,2.199
    radius=.108
    k.lathe("Round wooden clock frame",(x,y+.014,z),
            [(0,0),(0,.100),(.014,.108),(.034,.105),(.041,.094),(.040,0)],
            m["cherry_edge"],48,(-math.pi/2,0,0))
    k.lathe("Ivory clock dial",(x,y+.055,z),[(0,0),(0,.092),(.002,.092),(.002,0)],
            m["ivory"],48,(-math.pi/2,0,0))
    for tick in range(60):
        angle=math.tau*tick/60
        dx,dz=math.sin(angle),math.cos(angle)
        inner=radius*(.691 if tick%5==0 else .771)
        k.tube("Clock minute mark",[(x+dx*inner,y+.063,z+dz*inner),
               (x+dx*radius*.813,y+.063,z+dz*radius*.813)],
               .0019 if tick%5==0 else .0012,m["black"],5)
    for angle,length,thickness in [(math.pi*.16,.046,.0036),(math.pi*1.14,.074,.0025)]:
        k.tube("Dark hand on the wall clock",[(x,y+.066,z),
               (x+math.sin(angle)*length,y+.066,z+math.cos(angle)*length)],thickness,m["black"],8)
    k.egg("Clock hand hub",(x,y+.070,z),(.011,.005,.011),m["dark_wood"])

    x,z=-3.854,2.311
    k.box("White rectangular wall vent",(x,y+.024,z),(.225,.031,.176),m["ivory"],.004)
    k.box("Shadow inside grille",(x,y+.041,z),(.190,.008,.142),m["steel"],.002)
    for i in range(14):
        k.box("Horizontal vent louvre",(x,y+.046,z-.061+i*.0094),(.192,.010,.0045),m["ivory"],.001)
    k.box("Light switch beside the door",(-3.068,y+.026,1.013),(.055,.014,.080),m["ivory"],.004)


def room_surfaces(k,m):
    k.in_collection("01 · Kitchen surfaces")
    west,east,south,north=-4.85,-1.4226,2.046,5.0592
    k.box("Kitchen ceiling",((west+east)/2,(south+north)/2,2.69),(east-west,north-south,.033),m["ceiling"],0)
    k.box("West wall plaster",(west+.006,(south+north)/2,1.34),(.010,north-south,2.68),m["plaster"],0)
    k.box("East wall plaster",(east-.006,(south+north)/2,1.34),(.010,north-south,2.68),m["plaster"],0)
    k.box("Ochre plaster at kitchen entrance",(-2.968,1.941,1.337),(.012,.198,2.674),m["plaster"],0)
    for name,x0,x1,z0,z1 in [
        ("Left window pier",west,-3.69,0,2.68),("Right window pier",-2.02,east,0,2.68),
        ("Below window",-3.69,-2.02,0,.865),("Above window",-3.69,-2.02,2.237,2.68),
    ]:
        k.box(name,((x0+x1)/2,north-.008,(z0+z1)/2),(x1-x0,.015,z1-z0),m["plaster"],0)
    for name,at,dims in [
        ("West cornice",(west+.022,3.55,2.651),(.039,3.01,.042)),
        ("East cornice",(east-.022,3.55,2.651),(.039,3.01,.042)),
        ("Window cornice",(-3.137,north-.027,2.651),(3.43,.043,.042)),
        ("East skirting",(east-.018,3.55,.058),(.028,3.0,.102)),
        ("Window skirting",(-3.137,north-.018,.056),(3.42,.027,.10)),
    ]:
        k.box(name,at,dims,m["ivory"],.004)
    k.box("Tile joints",(-3.137,3.55,.009),(3.417,3.005,.014),m["grout"],0)
    rng=random.Random(18)
    tones=[(.33,.305,.259),(.376,.346,.292),(.401,.371,.313),(.31,.290,.251),(.355,.324,.269)]
    tiles=[k.material(f"Mottled floor tile {i}",c,.75,bump=.0014) for i,c in enumerate(tones)]
    for u in range(8):
        x0=west+u*(east-west)/8
        x1=west+(u+1)*(east-west)/8
        for v in range(7):
            y0=south+v*(north-south)/7
            y1=south+(v+1)*(north-south)/7
            k.box("Porcelain floor tile",((x0+x1)/2,(y0+y1)/2,.020),(x1-x0-.006,y1-y0-.006,.011),
                  tiles[rng.randrange(len(tiles))],.002)


def window(k,m):
    k.in_collection("03 · Window and curtains")
    x=-2.86
    y=5.085
    for z in (.875,2.224):
        k.box("White window rail",(x,y,z),(1.72,.080,.069),m["ivory"],.008)
    for xp in (x-.818,x,x+.818):
        k.box("White window stile",(xp,y,1.55),(.072,.083,1.38),m["ivory"],.006)
    glass=k.sample("Nighttime view through glass","left",
        [(2362,302),(2478,282),(2269,867),(2383,912)],(384,576))
    reflective=k.material("Dark window with photographs of atmospheric reflections",
        (.012,.020,.025),.32,texture=glass,emit=.045)
    nodes=reflective.node_tree.nodes
    tex=next(node for node in nodes if node.type=="TEX_IMAGE")
    principled=next(node for node in nodes if node.type=="BSDF_PRINCIPLED")
    tint=nodes.new("ShaderNodeMixRGB")
    tint.blend_type="MULTIPLY"
    tint.inputs[0].default_value=1
    tint.inputs[2].default_value=(.24,.31,.40,1)
    reflective.node_tree.links.new(tex.outputs["Color"],tint.inputs[1])
    for channel in ("Base Color","Emission Color"):
        reflective.node_tree.links.new(tint.outputs[0],principled.inputs[channel])
    for xp in (x-.40,x+.40):
        k.box("Dark night glazing",(xp,y+.037,1.55),(.729,.015,1.27),m["night"],.001)
        k.pane("Reflected night window",(xp,y+.024,1.55),(.728,0,0),(0,0,1.27),reflective)
        k.box("Inner sash",(xp,y-.047,.918),(.74,.033,.026),m["ivory"],.003)
    k.box("Window sill",(x,4.981,.866),(1.84,.278,.043),m["worktop"],.010)
    k.box("Left window latch",(x-.063,y-.054,1.432),(.021,.049,.097),m["ivory"],.007)
    k.box("Right window latch",(x+.068,y-.055,1.432),(.021,.049,.097),m["ivory"],.007)
    k.tube("Brushed curtain rod",[(-4.206,4.866,2.474),(-1.655,4.866,2.474)],.015,m["steel"])
    for xp in (-4.17,-1.68):
        k.egg("Curtain rod finial",(xp,4.865,2.474),(.079,.045,.047),m["steel"])
        k.tube("Wall rod bracket",[(xp,5.045,2.459),(xp,4.880,2.452),(xp,4.861,2.474)],.009,m["steel"])
    for side,center,span in ((-1,-3.79,.61),(1,-1.99,.63)):
        drape(k,m,center,span,side)
    for i,xp in enumerate((x-.59,x-.33,x+.40,x+.63)):
        k.tube("Fine vertical fairy light wire",[(xp,5.016,2.109),(xp+.018,5.011,1.50),(xp-.013,5.007,1.02)],
               .0011,m["steel"],5)
        for n in range(8):
            if (n+i)%3:
                k.egg("Tiny fairy light",(xp+.009,5.004,2.07-.131*n),(.006,.006,.007),m["city"])
    for n in range(3):
        xp=-3.43+n*.082
        k.lathe("Small sill container",(xp,4.93,.89),[(0,.025),(.008,.025),(.098,.023),(.111,.019),(.111,0)],
                [m["ivory"],m["dark_wood"],m["green"]][n],16)
    k.box("Radiator base",(-2.87,4.995,.27),(1.35,.105,.31),m["steel"],.016)
    for i in range(24):
        k.box("Radiator fin",(-3.51+i*.055,4.928,.268),(.027,.053,.29),m["steel"],.007)
    owl(k,m)


def drape(k,m,center,span,side):
    n,h=68,44
    pts,uv,faces=[],[],[]
    for row in range(h+1):
        t=row/h
        gather=math.exp(-((t-.771)/.131)**2)
        for col in range(n+1):
            u=col/n
            width=span*(1-.35*gather+.06*t)
            x=center + (u-.5)*width + side*.090*gather
            z=2.455-1.574*t+.012*math.cos(TAU*u*6)*t**5
            ripple=(.035-.016*gather)*math.sin(TAU*(u*6.2+t*.20))+.010*math.sin(TAU*u*11.7)
            y=4.867+ripple+.016*t
            pts.append((x,y,z))
            uv.append((u,1-t))
    for row in range(h):
        for col in range(n):
            a=row*(n+1)+col
            faces.append((a,a+1,a+n+2,a+n+1))
    cloth=k.mesh("Left plaid curtain" if side<0 else "Right plaid curtain",pts,faces,m["plaid"],uv,smooth=True)
    cloth.data.materials[0].use_backface_culling=False
    for j in range(7):
        x=center+span*(j/7-.43)
        k.ring("Curtain suspension ring",(x,4.87,2.463),.019,.0029,m["steel"],(0,math.pi/2,0),12)
        k.box("Curtain tab",(x,4.866,2.443),(.029,.012,.046),m["ivory"],.002)
    x=center+side*.10
    k.tube("Curtain tieback",[(x-.147,4.845,1.24),(x-.092,4.800,1.226),
             (x+.064,4.799,1.218),(x+.142,4.856,1.205)],.014,m["brass"])
    k.egg("Tieback knot",(x,4.784,1.221),(.062,.047,.067),m["shade"])


def owl(k,m):
    x,y,z=-3.76,4.778,1.913
    k.egg("Hanging owl body",(x,y,z),(.136,.071,.165),m["shade"])
    k.egg("Owl white belly",(x,y-.025,z-.024),(.084,.036,.096),m["ivory"])
    for s in (-1,1):
        k.egg("Owl ear",(x+s*.047,y,z+.064),(.038,.037,.058),m["shade"])
        k.egg("Owl green eye patch",(x+s*.030,y-.035,z+.035),(.064,.025,.060),m["green"])
        k.egg("Owl white eye",(x+s*.027,y-.048,z+.039),(.047,.021,.047),m["ivory"])
        k.egg("Owl dark pupil",(x+s*.024,y-.059,z+.039),(.022,.010,.025),m["black"])
        k.egg("Owl tiny foot",(x+s*.037,y-.010,z-.079),(.032,.042,.034),m["shade"])
    k.egg("Owl beak",(x,y-.062,z+.012),(.021,.022,.028),m["brass"])
