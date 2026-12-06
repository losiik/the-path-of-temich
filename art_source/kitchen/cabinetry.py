"""The cabinetry, appliances, and worktop from the left-hand photo."""

import math

from modeling import patch


def handle(k,m,x,y,z,width=.127):
    pts=[(x,y-width/2,z),(x+.013,y-width/2+.009,z),
         (x+.023,y-width/2+.029,z),(x+.023,y+width/2-.029,z),
         (x+.013,y+width/2-.009,z),(x,y+width/2,z)]
    k.tube("Curved nickel handle",pts,.0068,m["bright_steel"])


def door(k,m,x,y,z,width,height,glass=False):
    k.box("Cherry cabinet front",(x,y,z),(.032,width,height),m["cherry"],.005)
    if glass:
        # A separate inset gives the wood a visible lip around the glass.
        k.box("Outer glass bevel",(x+.018,y,z+.055),(.010,width*.58,height*.744),m["cherry_edge"],.006)
        glassmat=m["glass_panel_1"] if y<3.17 else m["glass_panel_2"]
        k.pane("Smoked upper cabinet glass",(x+.024,y,z+.055),(0,width*.515,0),(0,0,height*.706),glassmat)
    else:
        k.box("Recessed raised-panel surround",(x+.016,y,z+.015),(.012,width-.053,height-.079),m["cherry_edge"],.005)
        k.pane("Cherry veneer inset",(x+.023,y,z+.015),(0,width-.073,0),(0,0,height-.101),m["veneer"])
    handle(k,m,x+.024,y,z-height/2+.048,min(.148,width*.71))


def build(k,m):
    k.in_collection("02 · Cherry cabinetry and appliances")
    for i,crop in enumerate([(899,180,946,563),(1052,222,1102,582)],1):
        image=patch(k,f"Smoked glass cabinet {i}","left",crop,(128,384))
        m[f"glass_panel_{i}"]=k.material(f"Smoked cabinet glass {i}",(.09,.10,.08),.42,texture=image)
    # Height and oven alignment follow the measured room shell.
    segments=[(2.24,2.88),(2.88,3.44),(3.44,4.07),(4.07,4.463)]
    k.box("Continuous cherry kickboard",(-4.555,3.35,.067),(.548,2.22,.108),m["cherry_edge"],.007)
    for index,(start,end) in enumerate(segments):
        height=.52 if index==0 else .703
        k.box("Base cabinet body",(-4.549,(start+end)/2,.114+height/2),(.566,end-start-.006,height),m["cherry"],.010)
    door(k,m,-4.256,2.56,.464,.606,.684)
    k.box("Integrated dishwasher recess",(-4.235,3.16,.452),(.041,.546,.718),m["black"],.006)
    # The upper edge is visibly ajar in the reference.
    front=(-4.219,3.161,.424)
    k.box("Slightly open dishwasher front",front,(.039,.533,.616),m["cherry"],.006,(0,.075,0))
    k.box("Dishwasher inner top strip",(-4.204,3.160,.746),(.056,.496,.051),m["oven_glass"],.005)
    handle(k,m,-4.185,3.16,.675,.167)
    for z in (.238,.454,.671):
        k.box("Cherry drawer front",(-4.246,3.753,z),(.036,.612,.202),m["cherry"],.005)
        k.pane("Drawer veneer",(-4.225,3.753,z),(0,.579,0),(0,0,.174),m["veneer"])
        handle(k,m,-4.220,3.755,z+.023,.151)
    door(k,m,-4.252,4.258,.463,.369,.676)

    sink=(-4.5175,2.590,.907)
    worktop(k,m,sink)
    cabinet_return(k,m)
    bowl(k,m,sink,(.463,.477))
    for y,small in [(2.642,False),(2.77,True)]:
        x=-4.771 if not small else -4.751
        h=.270 if not small else .181
        k.lathe("Sink tap base",(x,y,.905),[(0,.025),(.032,.025),(.035,.013)],m["bright_steel"],24)
        k.curve("Gooseneck tap",[(x,y,.934),(x,y,1.04+h*.82),(x+.135,y,1.03+h*.80),(x+.136,y,1.02+h*.33)],
                .011 if not small else .0075,m["bright_steel"])
    k.box("Purple sponge",(-4.624,2.805,.918),(.066,.082,.026),m["purple"],.007)
    k.box("Red sink strainer",(-4.610,2.522,.916),(.068,.050,.020),m["red"],.005)
    for j in range(10):
        for i in range(20):
            y=2.295+i*.107
            z=.934+j*.073
            if y<4.452 and z<1.53:
                k.box("Ivory backsplash tile",(-4.829,y,z),(.015,.104,.070),m["tile"],.002)

    # Upper units stop at the stove hood. The oven is on the outside of that run.
    k.box("Upper cabinet main carcass",(-4.654,3.075,1.985),(.379,1.668,.813),m["cherry_edge"],.006)
    cuts=[(2.250,2.575),(2.575,2.966),(2.966,3.337),(3.337,3.904)]
    for i,(start,end) in enumerate(cuts):
        door(k,m,-4.454,(start+end)/2,1.979,end-start-.008,.762,glass=i>0)
    k.box("Upper cherry canopy",(-4.64,3.337,2.443),(.432,2.205,.080),m["cherry"],.012)
    k.box("Upper narrow glass cabinet",(-4.652,4.384,2.00),(.392,.268,.781),m["cherry_edge"],.006)
    door(k,m,-4.443,4.383,1.981,.262,.752,True)
    k.box("Oven tower",(-4.554,4.712,1.220),(.565,.495,2.309),m["cherry_edge"],.012)
    for center in (4.592,4.835):
        door(k,m,-4.247,center,1.986,.233,.727,True)
    for z in (.255,.611):
        door(k,m,-4.247,4.716,z,.476,.316)
    k.box("Built-in brushed oven",(-4.237,4.715,1.266),(.065,.467,.538),m["steel"],.008)
    k.box("Dark oven control panel",(-4.202,4.715,1.478),(.015,.432,.096),m["black"],.006)
    k.box("Pale green oven clock",(-4.192,4.715,1.485),(.006,.102,.030),m["display"],.003)
    k.box("Oven window surround",(-4.194,4.715,1.227),(.017,.432,.355),m["black"],.010)
    k.box("Dark reflective oven glass",(-4.185,4.715,1.225),(.006,.358,.278),m["oven_glass"],.007)
    k.box("Oven door horizontal grip",(-4.154,4.716,1.414),(.041,.363,.022),m["steel"],.007)
    k.box("Brushed chimney",(-4.665,4.073,2.230),(.263,.228,.480),m["steel"],.006)
    chimney(k,m)
    k.box("Glass ceramic cooktop",(-4.515,4.018,.915),(.508,.503,.023),m["hob"],.009)
    for x in (-4.642,-4.392):
        for y in (3.898,4.143):
            k.ring("Ceramic ring mark",(x,y,.927),.085,.0023,m["steel"])
    for y in (2.43,3.00,3.60,4.38):
        k.box("Under-cabinet LED strip",(-4.521,y,1.582),(.021,.270,.010),m["led"],.002)
    for y in (3.368,4.302):
        k.box("Double outlet faceplate",(-4.808,y,1.184),(.017,.144,.069),m["ivory"],.006)
        for v in (-.032,.032):
            k.ring("Outlet socket",(-4.796,y+v,1.184),.020,.003,m["steel"],(0,math.pi/2,0),12)
            for h in (-.007,.007):
                k.egg("Socket pin slot",(-4.791,y+v+h,1.184),(.006,.006,.008),m["black"])
    clutter(k,m)


def cabinet_return(k,m):
    part=(-4.334,2.190,.874)
    k.box("Short return of the white countertop",part,(1.029,.284,.059),m["worktop"],.004)
    k.box("Return cabinet base",(-4.490,2.184,.433),(.694,.266,.748),m["cherry"],.007)
    k.box("Return cabinet raised front",(-4.485,2.329,.444),(.398,.027,.668),m["cherry"],.005)
    k.pane("Return cabinet cherry veneer",(-4.485,2.345,.446),(-.346,0,0),(0,0,.599),m["veneer"])
    k.tube("Return cabinet nickel handle", [(-4.538,2.345,.735),(-4.520,2.363,.735),
           (-4.431,2.363,.735),(-4.418,2.345,.735)],.006,m["bright_steel"])
    for x in (-4.230,-3.835):
        k.box("Snack cubby side panel",(x,2.226,.459),(.025,.333,.782),m["cherry"],.005)
    for z in (.113,.254,.397,.539,.680,.818):
        k.box("Snack cubby shelf",(-4.032,2.225,z),(.390,.329,.024),m["cherry"],.003)
    for i,z in enumerate((.145,.283,.423,.563,.708)):
        for j in range(3):
            k.box("Grocery packet in the open cubbies",(-4.159+.109*j,2.289-.018*(i%2),z+.009*j),
                  (.090,.148,.054),[m["paper"],m["purple"],m["ivory"],m["blue"],m["green"]][(i+j)%5],
                  .014,(.13,-.09,.20*(-1)**j))
    for i in range(8):
        for j in range(6):
            k.box("Tiled return backsplash",(-4.784+i*.109,2.069,.943+j*.073),
                  (.106,.018,.070),m["tile"],.002)
    k.box("Short upper cabinet along the return",(-4.565,2.232,1.995),(.570,.343,.797),m["cherry"],.008)
    for x in (-4.693,-4.424):
        k.box("Cherry return upper door",(x,2.409,1.992),(.254,.026,.754),m["cherry_edge"],.006)
        k.pane("Cherry return upper door inset",(x,2.423,2.000),(-.218,0,0),(0,0,.672),m["veneer"])
        k.tube("Short upper cabinet nickel handle",[(x-.065,2.421,1.665),(x-.048,2.440,1.665),
               (x+.050,2.440,1.665),(x+.065,2.421,1.665)],.0057,m["bright_steel"])
    k.box("Cherry canopy on the return",(-4.568,2.229,2.440),(.597,.380,.081),m["cherry"],.013)
    k.lathe("Pale blue rice cooker on the return",(-4.012,2.219,.906),
            [(0,.106),(.011,.118),(.140,.124),(.166,.111),(.174,.100),(.174,0)],m["steel"],32)
    k.lathe("Rice cooker cream lid",(-4.012,2.219,1.073),
            [(0,.112),(.010,.117),(.033,.098),(.051,.065),(.051,0)],m["ivory"],32)
    k.box("Rice cooker dark control",(-4.012,2.335,.971),(.067,.017,.041),m["black"],.006)
    k.box("Rice cooker control switch",(-4.011,2.345,.966),(.016,.006,.010),m["red"],.003)
    for name,x,mat,width,tilt in [("Upright pink cutting board",-4.267,m["pink_sink"],.131,.109),
                                  ("Upright end-grain cutting board",-4.452,m["cherry"],.159,.078)]:
        k.box(name,(x,2.116,1.034),(width,.018,.262),mat,.012,(tilt,0,.08))


def worktop(k,m,sink):
    cx,cy,z=sink
    boundary=(-4.849,-4.216,2.24,4.469)
    corners=[(boundary[x],boundary[y]) for x,y in [(0,2),(1,2),(1,3),(0,3)]]
    angles=sorted({math.tau*i/64 for i in range(64)} |
                  {math.atan2(y-cy,x-cx)%math.tau for x,y in corners})
    outer,inner=[],[]
    for angle in angles:
        a,b=math.cos(angle),math.sin(angle)
        vx=(boundary[1 if a>0 else 0]-cx)/a if abs(a)>1e-8 else 1e6
        vy=(boundary[3 if b>0 else 2]-cy)/b if abs(b)>1e-8 else 1e6
        outer.append((cx+min(vx,vy)*a,cy+min(vx,vy)*b,z-.003))
        inner.append((cx+.227*math.copysign(abs(a)**.46,a),cy+.232*math.copysign(abs(b)**.46,b),z-.003))
    n=len(outer)
    under=[(x,y,pz-.054) for x,y,pz in outer]
    faces=[]
    for i in range(n):
        j=(i+1)%n
        faces.extend([(i,j,j+n,i+n),(j,i,i+2*n,j+2*n)])
    top=k.mesh("Continuous pale worktop with sink cutout",outer+inner+under,faces,m["worktop"])
    bevel=top.modifiers.new("Soft worktop edge","BEVEL")
    bevel.width=.004
    bevel.segments=2


def bowl(k,m,at,size):
    x,y,z=at
    from math import tau, cos, sin
    points=[]
    n=48
    for h,ratio in [(z+.011,1.0),(z+.011,.91),(z-.020,.875),(z-.141,.743),(z-.159,.685)]:
        for i in range(n):
            angle=tau*i/n
            a,b=cos(angle),sin(angle)
            points.append((x+size[0]/2*ratio*math.copysign(abs(a)**.46,a),
                           y+size[1]/2*ratio*math.copysign(abs(b)**.46,b),h))
    faces=[]
    for row in range(4):
        base=row*n
        faces.extend((base+i,base+(i+1)%n,base+(i+1)%n+n,base+i+n) for i in range(n))
    faces.append(tuple(range(len(points)-n,len(points))))
    k.mesh("Rose pink recessed sink",points,faces,m["pink_sink"],smooth=True)
    k.lathe("Sink drain",(x,y,z-.155),[(0,.016),(.001,.027),(.003,.027),(.004,.012),(.004,0)],m["bright_steel"],20)
    for offset in (-.067,.044):
        k.lathe("Drinking glass left inside the sink",(x+.062,y+offset,z-.153),
                [(0,.026),(.008,.028),(.094,.042),(.095,.039),(.009,.024),(.009,0)],
                m["glass_prop"],24)


def chimney(k,m):
    sections=[(-4.825,-4.305,3.798,4.350,1.640),(-4.795,-4.540,3.965,4.188,2.016)]
    verts=[(x,y,z) for x0,x1,y0,y1,z in sections for x,y in [(x0,y0),(x1,y0),(x1,y1),(x0,y1)]]
    k.mesh("Tapered graphite cooker hood",verts,[(3,2,1,0),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)],m["hood"])
    k.box("Hood brushed bottom lip",(-4.565,4.074,1.633),(.521,.552,.046),m["steel"],.006)
    k.box("Hood cooktop lamp",(-4.441,4.066,1.607),(.025,.305,.012),m["led"],.004)


def clutter(k,m):
    k.in_collection("05 · Worktop objects")
    k.lathe("Dishwashing liquid",(-4.722,2.906,.906),[(0,.038),(.018,.040),(.113,.041),(.137,.025),
             (.175,.013),(.188,.013),(.188,0)],m["green"],20)
    k.box("Dish soap pale label",(-4.678,2.906,.990),(.006,.046,.069),m["paper"],.005)
    k.lathe("Clear pump bottle",(-4.716,2.834,.905),[(0,.028),(.014,.028),(.111,.029),(.133,.016),(.146,.016)],m["glass_prop"],20)
    k.tube("Red pump cap",[(-4.718,2.837,1.051),(-4.718,2.837,1.069),(-4.681,2.836,1.069)],.006,m["red"])
    k.lathe("Steel mixing bowl",(-4.476,3.000,.906),[(0,.056),(.018,.063),(.077,.082),
             (.080,.082),(.084,.076),(.065,.071),(.020,.045),(.020,0)],m["steel"],26)
    k.lathe("Clear drinking glass",(-4.345,3.074,.909),[(0,.027),(.012,.026),(.086,.033),
             (.087,.031),(.013,.023),(.012,0)],m["glass_prop"],22)
    k.lathe("Dark drinks can",(-4.367,3.178,.906),[(0,.029),(.010,.033),(.107,.033),(.122,.030),
             (.123,.018),(.123,0)],m["black"],24)
    k.ring("Can rim",(-4.367,3.178,1.030),.027,.0026,m["steel"])
    k.box("Counter blue chopping board",(-4.384,3.436,.915),(.235,.285,.010),m["blue"],.007,(0,0,-.13))
    k.box("Utensil on chopping board",(-4.361,3.413,.928),(.112,.016,.009),m["steel"],.004,(0,0,.24))
    k.box("Utensil dark grip",(-4.301,3.432,.929),(.059,.020,.013),m["black"],.005,(0,0,.24))
    at=(-4.704,3.558,.907)
    k.lathe("Glass kettle electric base",at,[(0,.085),(.008,.088),(.032,.087),(.034,.079),(.034,0)],m["steel"],32)
    k.lathe("Glass kettle jug",(at[0],at[1],at[2]+.031),[(0,.072),(.018,.076),(.100,.078),
            (.165,.076),(.177,.065),(.177,.061),(.156,.068),(.016,.067),(.014,0)],m["glass_prop"],32)
    k.lathe("Kettle silver lid",(at[0],at[1],at[2]+.202),[(0,.063),(.014,.067),(.019,.063),(.019,0)],m["steel"],26)
    k.curve("Kettle black loop",[(at[0],at[1]+.067,1.103),(at[0],at[1]+.169,1.100),
             (at[0],at[1]+.159,.963),(at[0],at[1]+.061,.958)],.010,m["black"])
    k.curve("Kettle power cord",[(-4.710,3.503,.921),(-4.821,3.426,.932),(-4.799,3.383,1.048),
             (-4.801,3.402,1.176)],.0030,m["black"])
    k.lathe("Small chrome tea pot",(-4.650,3.330,.906),[(0,.043),(.022,.049),(.057,.053),(.086,.037),
            (.096,.015),(.101,.015),(.101,0)],m["bright_steel"],24)
    k.curve("Tea pot short curved spout",[(-4.646,3.293,.948),(-4.644,3.260,.950),(-4.646,3.247,.975),
             (-4.646,3.249,.986)],.0078,m["steel"])
    k.lathe("Brushed pot on cooktop",(-4.563,4.066,.928),[(0,.070),(.015,.072),(.091,.077),
            (.095,.076),(.095,.071),(.023,.064),(.023,0)],m["bright_steel"],32)
    k.lathe("Red interior in the pot",(-4.563,4.066,1.010),[(0,.064),(.003,.064),(.003,0)],m["red"],28)
    for s in (-1,1):
        k.tube("Pot handle",[( -4.563+s*.066,4.066,1.002),(-4.563+s*.091,4.061,1.008),
                 (-4.563+s*.099,4.080,1.008),(-4.563+s*.074,4.085,1.001)],.005,m["steel"])
    board=k.sample("Venetian canal print","left",[(1349,759),(1471,754),(1351,852),(1470,847)],(240,192))
    art=k.material("Printed worktop splash board",(.43,.34,.25),.68,texture=board)
    k.box("Standing canal board backing",(-4.799,3.850,1.021),(.013,.222,.237),m["dark_wood"],.004)
    k.pane("Venetian canal on worktop",(-4.791,3.850,1.021),(0,.215,0),(0,0,.230),art)
    for i,(mat,dy) in enumerate([(m["red"],0),(m["blue"],.028),(m["green"],.057)]):
        k.box("Upright chopping board",(-4.699,4.255+dy,1.002+i*.017),(.182,.011,.158),mat,.008,(.08,0,0))
    for i in range(3):
        k.lathe("Counter tall drink can",(-4.332-i*.062,4.409,.906),[(0,.026),(.014,.028),(.104,.028),
                (.117,.024),(.118,0)],m["blue"] if i<2 else m["dark_green"],20)
