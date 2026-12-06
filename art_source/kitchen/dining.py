"""Furniture and objects on the right-hand side of the kitchen."""

import math
import random

from modeling import patch


def build(k,m):
    wall(k,m)
    refrigerator(k,m)
    dining_table(k,m)
    chandelier(k,m)


def wall(k,m):
    k.in_collection("04 · Dining wall")
    # The long padded bench is under the two rows of pictures.
    k.box("Dining bench dark base",(-1.681,4.118,.245),(.45,1.58,.44),m["dark_wood"],.020)
    k.box("Dining bench upholstered seat",(-1.700,4.116,.467),(.491,1.60,.108),m["bench"],.031)
    k.box("Dining bench tall padded back",(-1.479,4.126,.683),(.115,1.61,.620),m["bench"],.029)
    k.box("Golden timber top rail",(-1.535,4.123,1.009),(.112,1.67,.031),m["cherry"],.006)
    for y in (3.505,3.911,4.317,4.722):
        k.tube("Subtle bench stitching",[(-1.540,y,.480),(-1.544,y,.667),(-1.537,y,.915)],.0018,m["dark_wood"],6)
    for y in (3.340,4.899):
        k.box("Bench end support",(-1.702,y,.273),(.474,.050,.517),m["dark_wood"],.009)

    frames=[
        ("Small upper picture",4.694,1.955,.218,.314,
         [(660,205),(757,195),(681,340),(771,335)],m["steel"]),
        ("Painting with red car",4.157,2.025,.348,.328,
         [(920,125),(1091,111),(938,289),(1105,276)],m["dark_wood"]),
        ("Yellow boat painting",3.620,2.010,.267,.335,
         [(1271,130),(1418,122),(1274,327),(1419,320)],m["steel"]),
        ("Small landscape with trees",4.693,1.521,.300,.258,
         [(650,440),(808,431),(667,558),(827,551)],m["cherry_edge"]),
        ("Central landscape",4.163,1.507,.359,.315,
         [(948,448),(1117,446),(958,575),(1125,567)],m["ivory"]),
        ("Landscape with sunrise",3.616,1.531,.329,.244,
         [(1266,408),(1442,401),(1267,541),(1442,541)],m["steel"]),
        ("Small blue floral painting",4.773,1.098,.131,.122,
         [(639,734),(723,733),(641,800),(724,792)],m["cherry_edge"]),
    ]
    for name,y,z,w,h,quad,trim in frames:
        image=k.sample(name,"right",quad,(312,312))
        picture(k,name,(-1.447,y,z),w,h,trim,image)


def picture(k,name,at,w,h,trim,image):
    x,y,z=at
    k.box(name+" frame lower moulding",(x,y,z-h/2),(.031,w,.018),trim,.004)
    k.box(name+" frame upper moulding",(x,y,z+h/2),(.031,w,.018),trim,.004)
    for s in (-1,1):
        k.box(name+" frame side moulding",(x,y+s*w/2,z),(.031,.018,h+.009),trim,.004)
    mat=k.material(name+" print",(.30,.27,.20),.84,texture=image)
    k.pane(name+" canvas",(x-.015,y,z),(0,-w+.025,0),(0,0,h-.024),mat)


def refrigerator(k,m):
    k.in_collection("06 · Refrigerator and shelving")
    x,y=-1.783,2.830
    white=m["ivory"]
    k.box("Tall white fridge body",(x,y,.982),(.649,.648,1.910),white,.026)
    k.box("Full-height fridge upper door",(-2.112,y,1.195),(.075,.648,1.432),white,.018)
    k.box("Separate freezer door",(-2.113,y,.251),(.077,.649,.433),white,.015)
    k.box("Fridge door horizontal seam",(-2.149,y,.468),(.009,.599,.011),m["steel"],.004)
    k.box("Freezer handle recess",(-2.149,y,.424),(.014,.205,.026),m["steel"],.005)
    k.box("Refrigerator dark touchscreen",(-2.153,y+.025,1.538),(.014,.080,.361),m["hob"],.009)
    for z in (1.630,1.580,1.537,1.488):
        k.ring("Fridge display controls",(-2.163,y+.025,z),.012,.0015,m["steel"],(0,math.pi/2,0),12)
    trim=patch(k,"Haier label from the appliance","right",(1974,305,2031,329),(220,82))
    label=k.material("Haier lettering",(.55,.54,.49),.59,texture=trim)
    k.pane("Haier mark",(-2.157,y+.020,1.782),(0,-.093,0),(0,0,.034),label)
    decal=[
        ("Fridge upper illustration",(1784,326,1890,452),.209,1.716,.125,.195),
        ("Fridge red magnet",(1827,284,1880,325),.220,1.853,.060,.054),
        ("Fridge travel magnet",(1897,321,1959,379),.105,1.765,.057,.062),
        ("Fridge pinned paper",(2050,322,2231,480),-.147,1.798,.178,.204),
        ("Fridge souvenir photo",(1792,449,1844,520),.206,1.492,.064,.082),
        ("Round fridge magnet",(1857,501,1912,544),.115,1.462,.063,.050),
        ("Fridge memo card",(1792,550,1900,612),.182,1.359,.123,.078),
        ("Fridge side note",(1978,489,2043,540),-.024,1.392,.069,.061),
    ]
    for name,box,dy,z,w,h in decal:
        asset=patch(k,name,"right",box,(146,166))
        material=k.material(name,(.7,.67,.61),.65,texture=asset)
        k.pane(name,(-2.159,y+dy,z),(0,-w,0),(0,0,h),material)
    image=k.sample("Child drawing of the sun and bridge","reverse",
                   [(350,345),(513,321),(354,481),(529,480)],(503,444))
    child_art=k.material("Coloured pencil drawing of the bridge",(.75,.72,.60),.87,texture=image)
    k.pane("Paper with the child's drawing on the fridge side",(-1.819,y+.326,1.558),
           (-.487,0,0),(0,0,.401),child_art)
    for dx,z,key in [(.211,1.738,"shade"),(-.206,1.747,"blue"),(.198,1.370,"steel")]:
        k.box("Magnet holding the child's drawing",(-1.819+dx,y+.331,z),
              (.023,.010,.022),m[key],.003,(0,.15,0))
    for i,(rect,at,w,h) in enumerate([
        ((448,488,467,501),(-1.829,y+.326,1.335),.037,.044),
        ((473,626,496,638),(-1.879,y+.326,.989),.071,.029),
        ((518,746,534,754),(-2.014,y+.326,.706),.059,.024),
    ]):
        image=patch(k,f"Small fridge side magnet {i+1}","reverse",rect,(120,72))
        mat=k.material(f"Fridge side magnet print {i+1}",(.55,.53,.45),.60,texture=image)
        k.pane("Small souvenir on the fridge side",at,(-w,0,0),(0,0,h),mat)
    k.lathe("Large clear pantry jar on top of the fridge",(-1.715,y+.236,1.945),
            [(0,.058),(.017,.065),(.131,.065),(.159,.033),(.189,.033),(.189,0)],m["glass_prop"],32)
    k.lathe("Jar screw cap",(-1.715,y+.236,2.128),
            [(0,.036),(.015,.036),(.018,.031),(.018,0)],m["brass"],24)
    k.lathe("Translucent bucket on the fridge",(-1.790,y+.12,1.945),
            [(0,.087),(.023,.090),(.183,.114),(.190,.118),(.193,.111),(.174,.104),(.017,.080),(.016,0)],
            m["glass_prop"],32)
    k.curve("Bucket carry handle",[(-1.892,y+.12,2.117),(-1.907,y+.119,2.250),
             (-1.677,y+.119,2.250),(-1.687,y+.12,2.119)],.006,m["ivory"])
    k.box("Black bag on the fridge",(-1.809,y-.159,2.040),(.172,.168,.200),m["black"],.029,(.10,-.13,.14))
    k.lathe("Small container above fridge",(-1.840,y-.021,1.950),
            [(0,.041),(.014,.039),(.134,.036),(.137,.043),(.149,.042),(.149,0)],m["dark_wood"])

    # Narrow open shelving beside the cold cabinet, on the entrance side.
    sy=2.315
    for yp in (2.116,2.491):
        k.box("Open shelf full-height side",(-1.679,yp,1.099),(.486,.035,2.166),m["cherry"],.008)
    for z in (.17,.51,.86,1.22,1.57,1.90,2.174):
        k.box("Open shelf board",(-1.687,sy,z),(.487,.371,.038),m["cherry"],.006)
    for z,colors in [(.546,["ivory","red","paper"]),(.897,["dark_wood","paper","red"]),
                     (1.94,["ivory","paper","shade"])]:
        for i,key in enumerate(colors):
            yy=sy+(i-1)*.111
            k.lathe("Hooded bottle or cup on shelves",(-1.775,yy,z),
                    [(0,.033),(.012,.036),(.098,.033),(.119,.017),(.142,.017),(.142,0)],m[key],18)
    for z in (1.262,1.615):
        for i in range(3):
            k.box("Folded cloth and shopping bags",(-1.760+(.015 if i%2 else 0),sy,z+i*.034),
                  (.238,.271-.019*i,.043),[m["paper"],m["dark_wood"],m["ivory"]][i],.015,(0,0,i*.058))


def chair(k,m,name,center,heading,padded=False):
    x,y=center
    ch,sh=math.cos(heading),math.sin(heading)
    def pt(dx,dy,z): return x+dx*ch-dy*sh,y+dx*sh+dy*ch,z
    k.box(name+" seat",pt(0,0,.452),(.405,.394,.033),m["dark_wood"],.015,(0,0,heading))
    if padded:
        k.box(name+" cushion",pt(0,-.012,.489),(.375,.353,.054),m["paper"],.026,(0,0,heading))
    for sx in (-1,1):
        for sy in (-1,1):
            k.tube(name+" tapered wooden leg",[pt(sx*.175,sy*.179,.022),pt(sx*.155,sy*.154,.460)],.017,m["dark_wood"],8)
        k.tube(name+" back upright",[pt(sx*.174,.173,.455),pt(sx*.182,.204,.877)],.019,m["dark_wood"],8)
    k.tube(name+" bowed back rail",[pt(-.190,.211,.877),pt(-.085,.211,.894),
                pt(.087,.211,.894),pt(.192,.211,.877)],.024,m["dark_wood"],10)
    for i in range(5):
        off=-.115+i*.058
        k.tube(name+" thin back splat",[pt(off,.173,.476),pt(off,.205,.859)],.009,m["dark_wood"],6)


def dining_table(k,m):
    k.in_collection("07 · Dining furniture")
    x,y,z=-2.597,4.048,.765
    radius=.515
    divisions=100
    outline=[(math.cos(math.tau*i/divisions),math.sin(math.tau*i/divisions))
             for i in range(divisions)]
    top=[(x+u*radius,y+v*radius,z+.032) for u,v in outline]
    bottom=[(x+u*(radius-.008),y+v*(radius-.008),z-.030) for u,v in outline]
    edges=[(i,i+divisions,(i+1)%divisions+divisions,(i+1)%divisions) for i in range(divisions)]
    underside=tuple(reversed(range(divisions,2*divisions)))
    surface=k.mesh("Round wooden tabletop",top+bottom,[tuple(range(divisions)),underside,*edges],m["dark_wood"])
    bevel=surface.modifiers.new("Rounded wooden tabletop edge","BEVEL")
    bevel.width=.013
    bevel.segments=3
    for sx in (-1,1):
        for sy in (-1,1):
            k.box("Dining table square leg",(x+sx*.258,y+sy*.316,.366),(.053,.056,.710),m["dark_wood"],.009)
    points,uv,faces=[],[],[tuple(range(divisions))]
    for row in range(11):
        t=row/10
        for i,(u,v) in enumerate(outline):
            wave=math.sin(math.tau*i*11/divisions)+.32*math.cos(math.tau*i*19/divisions)
            factor=.007+t*(.030+.018*wave)
            points.append((x+u*(radius+factor),y+v*(radius+factor),
                           z+.039-t*(.192+.026*wave)))
            uv.append((.5+u*.48*(.88+.12*t),.5+v*.49*(.88+.12*t)))
    for row in range(10):
        for i in range(divisions):
            start=row*divisions
            j=(i+1)%divisions
            faces.append((start+j,start+i,start+i+divisions,start+j+divisions))
    cloth=k.mesh("Round checked and printed kitchen oilcloth",points,faces,m["tablecloth"],uv,smooth=True)
    cloth.data.polygons[0].use_smooth=False
    chair(k,m,"West chair",(-3.175,3.67),math.pi/2)
    chair(k,m,"Window chair",(-2.700,4.812),0)
    chair(k,m,"Entrance chair",(-2.659,3.273),math.pi)
    window_chair_bag(k,m)
    table_items(k,m,x,y,z+.038)


def window_chair_bag(k,m):
    x,y=-2.701,4.835
    k.egg("Backpack on window chair",(x,y,.682),(.319,.228,.443),m["black"])
    k.egg("Backpack silver fabric panel",(x-.092,y-.075,.680),(.132,.126,.356),m["ivory"])
    k.egg("Backpack side pocket",(x+.103,y-.065,.602),(.122,.099,.156),m["black"])
    k.curve("Backpack top handle",[(x-.065,y,.861),(x-.048,y,.928),
             (x+.049,y,.929),(x+.063,y,.862)],.009,m["black"])
    for sign in (-1,1):
        k.curve("Backpack dropped shoulder strap",[(x+sign*.085,y-.090,.826),
            (x+sign*.173,y-.195,.696),(x+sign*.139,y-.111,.469),
            (x+sign*.075,y-.013,.493)],.012,m["black"])
    k.curve("Silver seam on the backpack",[(x-.022,y-.109,.837),(x+.118,y-.101,.822),
            (x+.111,y-.116,.644),(x+.069,y-.120,.549)],.0035,m["steel"])


def table_items(k,m,x,y,z):
    k.in_collection("08 · Tabletop objects")
    laptop(k,m,(x-.040,y-.220,z))
    board=k.material("Pale worn chopping board",(.48,.314,.159),.81,bump=.0007)
    k.box("Loose rectangular wooden cutting board",(x-.018,y+.057,z+.009),
          (.183,.130,.014),board,.012,(0,0,.21))
    holder=(x+.12,y+.23,z)
    k.lathe("Open perforated metal kitchen caddy",holder,
            [(0,.040),(.013,.042),(.102,.045),(.108,.047),(.108,.043),(.016,.039),(.015,0)],
            m["steel"],40)
    for row in range(6):
        for i in range(22):
            angle=math.tau*(i+(row%2)*.5)/22
            radius=.0424+row*.00049
            k.egg("Dark perforation in the metal caddy",
                  (holder[0]+radius*math.cos(angle),holder[1]+radius*math.sin(angle),z+.025+.012*row),
                  (.004,.004,.004),m["black"])
    for i,(dx,dy,color) in enumerate([(-.236,.13,"ivory"),(.10,.345,"ivory"),(.201,.134,"steel")]):
        mat=m[color]
        at=(x+dx,y+dy,z)
        k.lathe("Porcelain mug" if color=="ivory" else "Metal cup",at,
                [(0,.036),(.012,.039),(.077,.042),(.085,.041),(.084,.036),(.075,.037),(.012,.031),(.011,0)],mat,24)
        if color=="ivory":
            k.curve("Mug carry handle",[(at[0]+.038,at[1],z+.066),(at[0]+.095,at[1],z+.081),
                     (at[0]+.088,at[1],z+.013),(at[0]+.037,at[1],z+.023)],.006,mat)
            for j in range(4):
                k.box("Small print on the mug",(at[0]-.018+j*.011,at[1]-.039,z+.054),
                      (.007,.003,.016),m["blue"] if j%2 else m["cherry"],.001)
    for dx,dy in ((-.202,-.070),(.210,-.012),(.021,.196)):
        at=(x+dx,y+dy,z)
        k.lathe("Faceted tumbler",at,[(0,.025),(.010,.028),(.095,.035),(.098,.033),(.013,.025),(.010,0)],m["glass_prop"],18)
    for i,(dx,dy) in enumerate([(-.265,.300),(.212,.379),(-.157,.405)]):
        at=(x+dx,y+dy,z)
        mat=m["dark_green"] if i<2 else m["glass_prop"]
        k.lathe("Bottle on the table",at,[(0,.029),(.010,.034),(.126,.034),(.156,.021),
                 (.207,.015),(.236,.013),(.237,.010),(.229,0)],mat,25)
        k.lathe("Paper bottle label",(at[0],at[1],z+.036),[(0,.0348),(.069,.0348)],
                 m["paper"] if i<2 else m["blue"],25)
        k.lathe("Bottle neck foil",(at[0],at[1],z+.202),[(0,.014),(.031,.014),(.033,.011)],m["brass"],18)
    for i,(dx,dy) in enumerate([(.195,-.323),(-.265,.016)]):
        at=(x+dx,y+dy,z)
        k.lathe("Stemmed glass",at,[(0,.028),(.007,.028),(.010,.007),(.072,.0045),(.081,.014),
                 (.101,.036),(.123,.041),(.157,.037),(.157,.035),(.127,.038),(.105,.034),(.082,.010)],
                m["glass_prop"],26)
        k.lathe("Dark drink in the stemmed glass",at,[(.085,.012),(.101,.032),(.111,.036),(.111,0)],m["liquid"],24)
    at=(x+.188,y-.183,z)
    k.lathe("Dark beer in a pint glass",at,[(0,.028),(.015,.028),(.140,.036),(.145,.033),(.145,0)],m["liquid"],24)
    k.lathe("Foam ring",(at[0],at[1],z+.137),[(0,.034),(.012,.035),(.015,.033),(.015,0)],m["foam"],24)
    for dx,dy,angle in [(-.242,-.327,.17),(.254,.231,-.15)]:
        k.box("Black phone on table",(x+dx,y+dy,z+.008),(.066,.138,.011),m["black"],.007,(0,0,angle))
        k.box("Dark phone screen",(x+dx,y+dy,z+.014),(.058,.125,.003),m["hob"],.006,(0,0,angle))
    for i in range(3):
        k.box("Folded napkin and paper packet",(x+.15+i*.023,y+.26-i*.007,z+.008+i*.003),
              (.116,.073,.009),m["paper"],.004,(0,0,.22+i*.30))
    for i in range(2):
        k.box("Drinks packaging",(x-.25+i*.021,y+.13+i*.027,z+.026),(.084,.060,.037),m["blue"],.006,(0,0,i*.24-.19))
    k.box("Green snack bag",(x+.238,y+.092,z+.026),(.122,.141,.032),m["green"],.012,(.08,0,-.22))
    k.pane("Fold on the snack packet",(x+.238,y+.068,z+.042),(.111,0,0),(0,.021,0),m["paper"])
    for i in range(4):
        k.box("Card and packet beside the laptop",(x-.211+i*.017,y-.218+i*.014,z+.010+i*.004),
              (.073,.052,.006),m["paper"] if i%2 else m["black"],.002,(0,0,.2+i*.08))


def laptop(k,m,at):
    x,y,z=at
    k.box("Open laptop keyboard deck",(x,y,z+.010),(.304,.215,.018),m["black"],.006)
    k.box("Laptop touchpad",(x,y-.061,z+.021),(.103,.057,.002),m["oven_glass"],.003)
    for row in range(5):
        for col in range(13):
            k.box("Laptop key",(x-.121+col*.020,y-.008+row*.019,z+.022),
                  (.015,.013,.003),m["black"],.001)
    angle=math.radians(108)
    center=(x,y+.104-.091*math.cos(angle),z+.025+.091*math.sin(angle))
    k.box("Black laptop lid",center,(.304,.017,.185),m["black"],.006,(math.radians(-18),0,0))
    image=k.sample("Laptop display from the kitchen photo","front",
                   [(1275,794),(1421,788),(1284,896),(1459,892)],(444,274))
    screen=k.material("Blue laptop display",(.05,.18,.50),.45,texture=image,emit=.5)
    k.pane("Laptop luminous display",(center[0],center[1]-.011,center[2]),(.279,0,0),
           (0,-.164*math.cos(angle),.164*math.sin(angle)),screen)


def chandelier(k,m):
    k.in_collection("09 · Brass chandelier")
    x,y,z=-2.766,3.934,2.359
    k.lathe("Ceiling brass cup",(x,y,2.666),[(0,.031),(.019,.052),(.026,.061),(.030,.061)],m["brass"])
    k.tube("Chandelier ceiling stem",[(x,y,2.675),(x,y,z+.02)],.012,m["brass"],12)
    k.lathe("Central chandelier housing",(x,y,z),
            [(-.058,.026),(-.037,.041),(-.004,.047),(.017,.035),(.041,.019)],m["brass"])
    for i in range(5):
        theta=math.tau*i/5+.28
        vx,vy=math.cos(theta),math.sin(theta)
        at=(x+.264*vx,y+.264*vy,z-.119)
        k.curve("Curved chandelier arm",[(x+.024*vx,y+.024*vy,z-.038),
                 (x+.118*vx,y+.118*vy,z+.135),(x+.239*vx,y+.239*vy,z+.046),
                 (at[0],at[1],at[2]+.051)],.009,m["brass"])
        spiral=[(x+(.132+.032*math.cos(a))*vx+.025*math.sin(a)*(-vy),
                 y+(.132+.032*math.cos(a))*vy+.025*math.sin(a)*vx,z-.044+.042*math.sin(a))
                for a in [j*math.tau/21 for j in range(21)]]
        k.tube("Scroll below lamp arm",spiral,.0045,m["brass"],6)
        rot=(-.40*vy,.40*vx,theta)
        k.lathe("Frosted cream bell shade",at,[(0,.031),(-.024,.043),(-.069,.058),(-.109,.071),
                 (-.114,.068),(-.102,.062),(-.062,.051),(-.022,.038),(.001,.027)],m["shade"],30,rot)
        k.egg("Warm lamp bulb",(at[0],at[1],at[2]-.064),(.038,.038,.057),m["bulb"])
    k.ring("Gold decorative hanger",(x,y,z-.132),.023,.004,m["brass"],(math.pi/2,0,0),16)
    rng=random.Random(18)
    for i in range(11):
        theta=i*math.tau/11
        part=[(x+math.cos(theta+t*3.0)*(.018+.019*t),y+math.sin(theta+t*3.0)*(.019+.017*t),
               z-.160-t*rng.uniform(.077,.094)) for t in (0,.25,.5,.75,1)]
        k.tube("Curl of gold foil garland",part,.0042,m["brass"],5)
