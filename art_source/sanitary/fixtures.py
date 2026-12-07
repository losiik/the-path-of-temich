"""Editable plumbing, joinery and small props for the two reference rooms."""

import math
import random

import numpy as np


TAU = math.tau
SIDEWAYS = (math.pi / 2, 0, 0)
TOWARDS_DOOR = (0, math.pi / 2, 0)


def vessel(model, name, profiles, material, *, exponent=.53, sides=72, cap=True):
    """Make the glazed shell, rim and recessed bowl as one continuous surface."""
    points, faces = [], []
    for x, y, z, width, depth in profiles:
        for i in range(sides):
            angle = TAU * i / sides
            u, v = math.cos(angle), math.sin(angle)
            points.append((x + width * math.copysign(abs(u)**exponent, u),
                           y + depth * math.copysign(abs(v)**exponent, v), z))
    for row in range(len(profiles) - 1):
        start = row * sides
        faces.extend((start+i, start+(i+1) % sides, start+(i+1) % sides+sides, start+i+sides)
                     for i in range(sides))
    if cap:
        faces.append(tuple(range(len(points) - sides, len(points))))
    part = model.mesh(name, points, faces, material, smooth=True)
    if cap:
        part.data.polygons[-1].use_smooth = False
    return part


def drain(model, m, x, y, z, radius):
    model.lathe("Brushed drain flange", (x, y, z),
                [(0, radius*.77), (.002, radius), (.004, radius*.94), (.004, 0)], m["chrome"], 42)
    model.lathe("Drain grate shadow", (x, y, z+.0042),
                [(0, radius*.57), (.0008, radius*.57), (.0008, 0)], m["recess"], 28)
    for i in range(7):
        angle = TAU * i / 7
        model.egg("Dark drain aperture", (x+.014*math.cos(angle), y+.014*math.sin(angle), z+.005),
                  (.005, .005, .0015), m["recess"])
    model.egg("Grate center screw", (x, y, z+.006), (.010, .010, .002), m["steel"])


def bath_tub(model, m):
    cx, cy = -4.453, .165
    model.box("Off-white bath front apron", (-4.105, cy, .272),
              (.036, 1.615, .438), m["apron"], .007)
    model.box("Bath apron shadow under the lip", (-4.081, cy, .502),
              (.027, 1.618, .018), m["recess"], .0015)
    model.box("Recessed bath toe space", (-4.116, cy, .050),
              (.022, 1.613, .048), m["recess"], .004)
    model.box("Worn inset service cover on the apron", (-4.083, .548, .261),
              (.007, .224, .335), m["apron"], .013)
    for y in (.469, .632):
        model.tube("Subtle apron panel edge", [(-4.077, y, .115), (-4.076, y-.014, .294),
                   (-4.076, y, .413)], .0013, m["louver"], 5)
    model.curve("Small worn service panel handle", [(-4.075,.628,.319),(-4.046,.637,.330),
                (-4.047,.635,.252),(-4.075,.620,.252)], .0048, m["door_end"])

    vessel(model, "Enamel bathtub with rounded rim and recessed interior", [
        (cx,cy,.498,.370,.816),(cx,cy,.540,.373,.818),(cx,cy,.554,.368,.814),
        (cx,cy,.556,.321,.772),(cx,cy,.537,.312,.753),(cx,cy,.497,.301,.740),
        (cx-.022,cy,.361,.271,.705),(cx-.037,cy-.025,.225,.213,.598),
        (cx-.043,cy-.054,.173,.181,.519),(cx-.043,cy-.054,.163,.154,.486),
    ], m["porcelain"], exponent=.35)
    drain(model, m, cx-.04, cy+.374, .164, .030)
    model.ring("Bath overflow chrome bezel", (cx+.261, cy+.476, .426),
               .019, .003, m["steel"], TOWARDS_DOOR, 30)

    y = .981
    model.tube("Bath mixer rail", [(-4.67, y-.077, .652), (-4.44, y-.077, .652)], .025, m["chrome"], 24)
    for x in (-4.65, -4.46):
        model.tube("Bath mixer wall escutcheon", [(x, y+.014,.652),(x,y-.068,.652)], .015, m["chrome"], 18)
    model.curve("Bath spout", [(-4.545,y-.079,.649),(-4.547,y-.134,.665),
                (-4.546,y-.220,.655),(-4.546,y-.230,.621)], .014, m["chrome"])
    hose = [(-4.48,y-.078,.620),(-4.42,y-.073,.282),(-4.21,y-.077,.270),
            (-4.11,y-.080,.721),(-4.11,y-.087,1.235),(-4.09,y-.090,1.622)]
    piece1 = [hose[0], hose[1], hose[2], hose[3]]
    piece2 = [hose[3], (-4.05,y-.072,1.018), hose[4], hose[5]]
    model.curve("Shower hose low loop", piece1, .0076, m["steel"])
    model.curve("Shower hose up to the bracket", piece2, .0076, m["steel"])
    model.curve("Shower handpiece handle", [(-4.09,y-.09,1.618),(-4.08,y-.11,1.735),
                (-4.13,y-.19,1.802),(-4.17,y-.245,1.827)], .014, m["chrome"])
    head = (-4.171, y-.248, 1.835)
    model.egg("Oval chrome shower head", head, (.070,.116,.039), m["chrome"])
    model.egg("Dark shower spray face", (head[0],head[1],head[2]-.019), (.052,.080,.012), m["rubber"])
    for i in range(12):
        angle = i * TAU / 12
        model.egg("Small shower nozzle", (head[0]+math.cos(angle)*.018, head[1]+math.sin(angle)*.030, head[2]-.023),
                  (.004,.004,.004),m["steel"])


def hanging_cloth(model, name, at, width, length, material, *, folds=5, slant=.0, weight=.0):
    x, y, z = at
    points, uv, faces = [], [], []
    across, down = 54, 34
    for row in range(down + 1):
        v = row / down
        for column in range(across + 1):
            u = column / across
            wave = math.sin(TAU*(u*folds + .13*v))
            fine = math.sin(TAU*(u*(folds+2.6) - .16*v))
            points.append((x + (.010+weight*.024)*wave + .006*fine - .026*v**2,
                           y + width*(u-.5)*(1+.08*v) + slant*v,
                           z - length*v + v**4*(.013*wave + .022*(u-.5))))
            uv.append((u, 1-v))
    for row in range(down):
        for column in range(across):
            i = row*(across+1)+column
            faces.append((i, i+across+1, i+across+2, i+1))
    cloth = model.mesh(name, points, faces, material, uv, smooth=True)
    modifier = cloth.modifiers.new("Fabric thickness", "SOLIDIFY")
    modifier.thickness = .0023 if weight else .0033
    return points[-across-1:]


def bath_textiles(model, m):
    x, z = -4.088, 1.963
    model.tube("White shower rail across the room", [(x,-.655,z),(x,.986,z)], .012, m["porcelain"], 30)
    for y in (-.657, .987):
        model.tube("Round shower rail wall flange", [(x,y-.009,z),(x,y+.009,z)], .023, m["steel"], 24)
    for i in range(11):
        y = -.61 + i*.041
        model.ring("Hook on the gathered shower curtain", (x,y,z-.012), .019, .0028, m["steel"], SIDEWAYS, 16)
    hanging_cloth(model, "Gathered printed shower curtain on the left", (x+.009,-.401,z-.033),
                  .455, 1.423, m["curtain"], folds=6.9, slant=.028, weight=.8)
    hanging_cloth(model, "Back fold of the blue bath towel", (x-.028,.268,z+.010),
                  .530, .865, m["towel"], folds=2.7, slant=-.051)
    seam = hanging_cloth(model, "Blue leaf-pattern bath towel folded over the rail", (x+.034,.230,z+.013),
                         .655, .806, m["towel"], folds=3.1, slant=.023)
    rng = random.Random(12)
    for i, point in enumerate(seam):
        px, py, pz = point
        length = rng.uniform(.007, .021)
        model.tube("Pale threads along the towel fringe",
                   [point,(px+.004,py+.0014*(i%3-1),pz-length)], .0015, m["paper"], 4)


def vanity(model, m):
    x, y = -3.641, .775
    model.box("Vanity white body", (x,y,.376), (.792,.430,.682), m["porcelain"], .009)
    for sign in (-1, 1):
        model.box("Vanity outer basin support", (x+sign*.381,y,.751),
                  (.039,.426,.074),m["porcelain"],.005)
        model.box("Basin support below the ceramic rim", (x,y+sign*.213,.750),
                  (.750,.039,.078),m["porcelain"],.005)
    model.box("Recess in the vanity kickboard", (x,y-.050,.077),
              (.762,.321,.116), m["recess"], .004)
    for z, height in ((.268,.252),(.540,.271),(.744,.103)):
        model.box("Glossy greige vanity drawer", (x,y-.228,z), (.777,.037,height),
                  m["drawer"], .007)
    for z in (.337, .631):
        model.tube("Long chromed vanity handle", [(x-.283,y-.269,z),(x+.297,y-.269,z)],
                   .0069, m["chrome"], 16)
        for dx in (-.254,.260):
            model.tube("Vanity handle mount", [(x+dx,y-.248,z),(x+dx,y-.269,z)],
                       .0057,m["chrome"],12)
    vessel(model, "White vanity countertop and oval basin", [
        (x,y,.780,.416,.235),(x,y,.875,.421,.238),(x,y,.888,.418,.235),
        (x,y,.888,.355,.175),(x,y,.877,.349,.170),(x,y,.855,.331,.158),
        (x,y-.014,.784,.295,.131),(x+.009,y-.028,.736,.231,.093),
        (x+.025,y-.034,.727,.186,.079),
    ], m["porcelain"], exponent=.39)
    drain(model,m,x+.04,y-.038,.728,.024)
    tap = (-3.937,.944,.883)
    model.lathe("Vanity faucet chrome base", tap,
                [(0,.029),(.009,.030),(.055,.024),(.106,.022),(.110,.010)],m["chrome"],32)
    model.curve("Short vanity spout", [(tap[0],tap[1],.982),(tap[0],tap[1]-.035,.994),
                (tap[0]+.021,tap[1]-.143,.988),(tap[0]+.023,tap[1]-.147,.961)], .010,m["chrome"])
    model.curve("Slender faucet handle",[(tap[0],tap[1],.986),(tap[0]-.009,tap[1],1.008),
                (tap[0]-.051,tap[1]+.018,1.005),(tap[0]-.073,tap[1]+.022,1.001)], .0055,m["chrome"])
    bag_points=[(-3.42,.823,.029),(-3.14,.818,.029),(-3.12,.989,.031),(-3.39,1.005,.028),
                (-3.36,.852,.185),(-3.20,.885,.107),(-3.17,.992,.193),(-3.42,.979,.132)]
    model.mesh("Teal plastic bag at the front of the vanity",bag_points,
               [(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7)],m["teal"],smooth=True)


def washer(model, m):
    x, y = -3.571, -.412
    model.box("Graphite washing machine body", (x,y,.429), (.600,.495,.822),m["washer"],.017)
    model.box("Washing machine slate top", (x,y,.849), (.600,.502,.029),m["steel"],.007)
    front = y+.248
    model.box("Graphite control fascia", (x,front+.004,.761), (.577,.019,.143),m["washer"],.009)
    model.box("Long black washer display", (x-.064,front+.016,.780), (.310,.010,.044),m["recess"],.005)
    model.box("Detergent drawer seam", (x+.189,front+.016,.790), (.126,.008,.051),m["washer"],.004)
    at = (x+.207,front+.022,.731)
    model.ring("Metal selector dial trim",at,.029,.0042,m["chrome"],SIDEWAYS,32)
    model.tube("Washer selector", [at,(at[0],at[1]+.015,at[2])],.021,m["steel"],40)
    for i in range(9):
        model.box("Tiny program markings", (x-.181+i*.030,front+.023,.745),
                  (.011,.001,.003),m["paper"],.0005)
    center=(x+.009,front+.018,.390)
    for radius, wire, key in [(.219,.018,"washer"),(.192,.010,"steel"),(.177,.010,"rubber"),
                              (.151,.003,"chrome")]:
        model.ring("Front-loader porthole rim",center,radius,wire,m[key],SIDEWAYS,64)
    model.lathe("Washer drum interior", (center[0],front-.003,center[2]),
                [(0,.177),(.016,.175),(.096,.169),(.112,.147),(.112,0)],m["steel"],56,SIDEWAYS)
    for ring_z in (.035, .066):
        for i in range(44):
            angle=TAU*(i+.33)/44
            model.egg("Perforation in the washer drum", (center[0]+.164*math.cos(angle),front-ring_z,
                      center[2]+.164*math.sin(angle)),(.006,.005,.006),m["recess"])
    model.lathe("Convex translucent washing machine porthole",(center[0],front+.041,center[2]),
                [(0,.167),(-.012,.154),(-.029,.120),(-.048,.060),(-.052,0)],m["glass"],64,SIDEWAYS)
    model.box("Washer filter access near the floor", (x-.224,front+.005,.095),
              (.090,.009,.087),m["washer"],.010)


def mirrored_cabinet(model, m):
    x, bottom, top = -3.641, 1.171, 1.937
    width, height = .780, top - bottom
    z = (bottom + top) / 2
    model.box("White wall-mounted vanity cabinet", (x,.937,z), (width,.123,height),
              m["porcelain"],.005)
    leaf = (width - .012) / 2
    for side, label in ((-1, "Left"), (1, "Right")):
        center = x + side*(leaf / 2 + .003)
        model.box(f"{label} cabinet door backing", (center,.867,z),
                  (leaf,.017,height-.005),m["porcelain"],.002)
        model.box(f"{label} full-height mirror", (center,.856,z),
                  (leaf-.002,.004,height-.010),m["mirror"],.00065)
        model.box(f"{label} cabinet door pull under the glass", (center-side*.110,.858,bottom+.010),
                  (.028,.013,.010),m["chrome"],.0018)


def bath_clutter(model, m):
    x,y = -3.975,-.202
    model.lathe("Translucent bucket beside the washer",(x,y,.028),
                [(0,.112),(.012,.119),(.147,.152),(.155,.157),(.158,.154),
                 (.146,.143),(.014,.108),(.014,0)], m["clear_plastic"],44,scale=(.58,.82))
    model.curve("Pale bucket handle",[(x-.080,y,.160),(x-.065,y+.045,.338),
                (x+.064,y+.050,.337),(x+.081,y,.160)], .005,m["paper"])
    model.box("Yellow sponge inside the bucket",(x+.010,y-.019,.065),
              (.082,.070,.062),m["sponge"],.014,(0,.14,.31))
    model.box("Pale rectangular detergent jug",(-4.003,-.459,.137),
              (.166,.126,.217),m["clear_plastic"],.015)
    model.box("Detergent label",(-3.915,-.459,.117),(.005,.086,.074),m["paper"],.003)
    model.box("Green band on the detergent label",(-3.911,-.459,.134),(.004,.072,.020),m["teal"],.002)
    model.curve("Raised detergent jug handle",[(-4.070,-.480,.244),(-4.081,-.479,.299),
                (-3.978,-.479,.284),(-3.979,-.479,.240)], .011,m["clear_plastic"])
    model.lathe("Small jug screw cap",(-3.950,-.440,.242),[(0,.021),(.023,.021),(.026,.017),(.026,0)],
                m["paper"],20)
    for offset in (-.06,.08):
        pts=[(-4.1,.017+offset,.028),(-4.01,.060+offset,.041),(-3.95,.133+offset,.028),
             (-4.06,.230+offset,.036),(-4.07,.320+offset,.028)]
        model.tube("Pale fabric strip on the mosaic floor",pts,.0075,m["paper"],6)


def bathroom(model, m):
    bath_tub(model, m)
    bath_textiles(model, m)
    washer(model, m)
    vanity(model, m)
    mirrored_cabinet(model, m)
    bath_clutter(model, m)
    model.lathe("Frosted bathroom ceiling fixture",(-4.155,.204,2.620),
                [(0,.138),(-.014,.156),(-.038,.144),(-.087,.102),(-.103,.036),(-.106,0)],
                m["porcelain"],48)


def wc_cabinet(model, m):
    x, y, z = -4.688, 1.442, 1.453
    model.box("Tiled plumbing chase", (x-.080,y,.402), (.180,.662,.749), m["wall_wc"],.004)
    for line in (.263,.516):
        model.box("Horizontal grout on the chase", (x+.013,y,line), (.002,.660,.0025),m["grout"],.0002)
    model.box("Dark cabinet recess behind the louvres", (x-.017,y,z),(.041,.655,1.292),m["recess"],.004)
    for side in (-1,1):
        center = y + side*.161
        model.box("White louvred door backing", (x+.010,center,z),(.015,.312,1.281),m["louver"],.003)
        for part in (-1,1):
            yy = center + part*.143
            model.box("Vertical white cabinet stile", (x+.025, yy,z),(.037,.038,1.28),m["louver"],.003)
            model.box("Horizontal white cabinet rail", (x+.026,center,z+part*.608),
                      (.034,.318,.074),m["louver"],.003)
        for i in range(32):
            zz = z-.546+i*.0349
            model.box("Angled painted louvre slat", (x+.022,center,zz),(.029,.247,.0172),
                      m["louver"],.002,(0,-.38,0))
    model.box("Narrow cabinet finger pull", (x+.050,y-.301,1.430),(.012,.013,.081),m["steel"],.004)
    vent=(-4.808,1.226,2.337)
    model.box("Square plaster exhaust plate", (vent[0]-.012,vent[1],vent[2]),(.018,.186,.176),m["apron"],.006)
    model.tube("Dark round WC exhaust recess",[vent,(vent[0]+.019,vent[1],vent[2])],.069,m["recess"],48)
    for i in range(5):
        model.ring("Concentric WC exhaust grille", (vent[0]+.020,vent[1],vent[2]),
                   .014+i*.012,.0038,m["steel"],TOWARDS_DOOR,36)
    for angle in (0, TAU/3, 2*TAU/3):
        model.tube("Vent grille spoke",[(vent[0]+.021,vent[1],vent[2]),
                   (vent[0]+.021,vent[1]+.061*math.cos(angle),vent[2]+.061*math.sin(angle))],.0023,m["steel"],7)


def wc_toilet(model, m):
    y = 1.451
    tank_x = -4.547
    model.box("Rounded white toilet cistern", (tank_x,y,.512),(.177,.354,.360),m["porcelain"],.032)
    model.box("White cistern lid seam", (tank_x,y,.693),(.182,.364,.028),m["porcelain"],.013)
    model.lathe("Chrome dual-flush button",(tank_x,y,.708),
                [(0,.024),(.003,.026),(.008,.025),(.009,0)],m["chrome"],30)
    model.tube("Flush button split",[(tank_x-.015,y,.719),(tank_x+.015,y,.719)],.0011,m["steel"],6)
    vessel(model, "Porcelain toilet base and recessed bowl", [
        (-4.257,y,.024,.195,.112),(-4.246,y,.032,.205,.117),(-4.233,y,.061,.185,.107),
        (-4.257,y,.128,.145,.086),(-4.232,y,.200,.181,.111),(-4.180,y,.253,.227,.157),
        (-4.158,y,.326,.248,.172),(-4.158,y,.385,.250,.177),(-4.158,y,.408,.241,.177),
        (-4.154,y,.410,.195,.135),(-4.153,y,.391,.189,.128),(-4.160,y,.347,.167,.112),
        (-4.176,y,.302,.147,.093),(-4.212,y,.224,.100,.071),(-4.228,y,.211,.075,.061),
    ], m["porcelain"], exponent=.82)
    vessel(model,"White toilet seat with open oval center",[
        (-4.161,y,.410,.241,.176),(-4.161,y,.441,.241,.178),(-4.161,y,.449,.231,.177),
        (-4.139,y,.449,.169,.124),(-4.139,y,.434,.166,.122),(-4.139,y,.412,.169,.123)
    ],m["porcelain"],exponent=.84,cap=False)
    vessel(model,"Small pool of water inside the toilet",[
        (-4.189,y,.252,.132,.087),(-4.193,y,.256,.129,.085)
    ],m["water"],exponent=.93)
    lid = model.lathe("Raised toilet seat cover", (0,0,0),
                      [(0,0),(0,.91),(.007,1),(.020,.986),(.029,.928),(.029,0)],
                      m["porcelain"],72,scale=(.197,.157))
    lid.rotation_euler.y = -1.73
    lid.location = (-4.371,y,.631)
    for offset in (-.113,.113):
        model.egg("Small rubber pads under the open cover",(-4.339,y+offset,.681),(.007,.018,.019),m["louver"])
        model.box("Toilet seat hinge",(-4.354,y+offset,.444),(.028,.028,.027),m["porcelain"],.005)
    model.lathe("Orange toilet cleaner bottle",(-4.43,1.191,.028),
                [(0,.042),(.019,.044),(.130,.046),(.191,.034),(.217,.020),(.258,.015),(.260,0)],
                m["orange"],26,scale=(1,.76))
    model.lathe("Red angled cleaner cap",(-4.435,1.193,.285),
                [(0,.016),(.025,.013),(.027,0)],m["red"],20,(0,.18,0))
    model.box("Pale label on the orange bottle",(-4.385,1.191,.137),
              (.003,.048,.070),m["paper"],.008)
    model.lathe("Dark toilet brush holder",(-4.530,1.169,.020),
                [(0,.049),(.014,.049),(.108,.058),(.115,.058),(.115,.050),(.018,.041),(.018,0)],
                m["rubber"],30)
    model.tube("Slender handle of the toilet brush",[(-4.525,1.170,.113),(-4.558,1.147,.408)],.008,m["rubber"],14)


def wc_paper_and_decals(model,m):
    x,y,z = -3.48,1.743,.762
    model.box("WC paper holder wall plate",(x,1.773,z+.028),(.140,.025,.084),m["steel"],.009)
    for dx in (-.078,.078):
        model.tube("Small holder spindle brace",[(x+dx,1.770,z+.027),(x+dx,y-.054,z)],.007,m["chrome"],14)
    model.lathe("Toilet paper roll",(x-.063,y-.054,z),
                [(0,.019),(0,.055),(.009,.056),(.119,.056),(.125,.054),(.125,.019),(0,.019)],
                m["paper"],48,TOWARDS_DOOR)
    model.tube("Cardboard toilet roll core",[(x-.068,y-.054,z),(x+.064,y-.054,z)],.015,m["door_end"],22)
    points, faces = [], []
    for step in range(19):
        theta=-.4 + (step/18)*1.78
        yy = y-.058-.067*math.sin(theta)
        zz = z+.066*math.cos(theta)
        points.extend([(x-.075,yy,zz),(x+.075,yy,zz)])
    for step in range(18):
        i=2*step
        faces.append((i,i+1,i+3,i+2))
    lid=model.mesh("Curved nickel lid of the paper holder",points,faces,m["steel"],smooth=True)
    lid.modifiers.new("Stamped metal thickness","SOLIDIFY").thickness=.0022
    model.mesh("Loose end of the toilet paper",[(x-.06,y-.107,z+.014),(x+.061,y-.105,z+.016),
               (x+.058,y-.126,z-.093),(x-.056,y-.116,z-.077)],[(0,1,2,3)],m["paper"])
    stickers = [
        ("Black tower sticker",(1102,837,1143,976),(-3.693,1.78,1.465),.047,.131),
        ("Small figures decorative sticker",(959,876,1001,956),(-4.098,1.78,1.393),.062,.083),
        ("Wall sticker with a narrow building",(947,1269,978,1367),(-4.019,1.78,.945),.037,.091),
        ("Red vehicle sticker",(1050,1397,1109,1511),(-3.535,1.78,.930),.097,.099),
    ]
    for name,box,position,width,height in stickers:
        x0,y0,x1,y1=box
        picture=model.sample(name,"wc",[(x0,y0),(x1,y0),(x0,y1),(x1,y1)],(108,150))
        pixels=np.empty(len(picture.pixels),dtype=np.float32)
        picture.pixels.foreach_get(pixels)
        pixels=pixels.reshape(150,108,4)
        rgb=pixels[:,:,:3]
        surrounding=np.median(np.concatenate([rgb[:5].reshape(-1,3),rgb[:,:5].reshape(-1,3),
                                               rgb[:,-5:].reshape(-1,3)]),axis=0)
        distance=np.sqrt(np.sum((rgb-surrounding)**2,axis=2))
        pixels[:,:,3]=np.clip((distance-.092)*7.0,0,1)
        picture.pixels.foreach_set(pixels.reshape(-1))
        picture.update()
        picture.pack()
        material=model.material(name,(.35,.27,.15),.88,texture=picture)
        nodes=material.node_tree.nodes
        tex=next(node for node in nodes if node.type=="TEX_IMAGE")
        surface=next(node for node in nodes if node.type=="BSDF_PRINCIPLED")
        material.node_tree.links.new(tex.outputs["Alpha"],surface.inputs["Alpha"])
        model.pane(name,position,(width,0,0),(0,0,height),material)


def toilet(model, m):
    models_before = len(model.meshes)
    wc_cabinet(model,m)
    wc_toilet(model,m)
    for part in model.meshes[models_before:]:
        part.location.x += .204
    for row in range(8):
        for side in (-1, 1):
            model.box("Tiled wall above and beside the WC chase",
                      (-4.636,1.451+side*.173,.184+row*.328),
                      (.034,.343,.325),m["wall_wc"],.001)
    wc_paper_and_decals(model,m)
