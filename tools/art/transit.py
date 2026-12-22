"""Station 08. Units are metres. Passenger floor is y=0, track runs towards +X."""
from math import cos, sin, tau


def build(box, tube, oval, save):
    ink, rubber, marine = '1c2a30', '22221e', '186076'
    cream, silver, brass = 'efe1b1', '9daaad', 'c89347'
    walnut, seat = '63392b', '9d4b32'
    # Two bays with a full-width gangway. The boarding side faces -Z.
    box(0,-.16,0,14.4,.32,2.77,ink,.04)
    box(0,-.017,0,14.22,.034,2.67,'746150')
    for x in [-5.0,5.0]:
        box(x,-.45,0,3.54,.48,1.96,ink,.04)
        for side in [-1,1]:
            for dx in [-.96,.96]:
                tube((x+dx,-.58,.65*side),(x+dx,-.58,1.08*side),.365,rubber,16)
    box(0,2.52,0,14.42,.37,2.9,'7d8277',.16)
    box(0,2.342,0,14.18,.043,2.55,cream)
    for x in [-5.4,-3.6,-1.8,0,1.8,3.6,5.4]:
        box(x,2.756,0,.81,.132,1.0,ink,.06)
        for dx in [-.24,0,.24]:
            box(x+dx,2.825,0,.142,.03,.87,silver)
    for side in [-1,1]:
        z=side*1.35
        box(0,2.229,z,14.34,.235,.124,marine,.025)
        box(0,2.312,side*1.424,14.3,.04,.034,silver)
        box(0,-.117,z,14.34,.182,.148,marine)
        for x,w in [(-5.78,2.88),(0,5.72),(5.78,2.88)]:
            box(x,.448,z,w,.896,.116,marine)
            box(x,.439,side*1.282,w,.88,.03,cream)
            box(x,.754,side*1.418,w,.139,.032,cream)
            for y in [.139,.252,.365,.478]:
                box(x,y,side*1.421,w,.037,.048,'397687')
            box(x,2.032,z,w,.164,.125,cream)
            count=3 if not x else 2
            span=w/count
            for j in range(count):
                cx=x-w/2+span*(j+.5)
                for f in [-1,1]:
                    box(cx+f*(span/2-.078),1.425,z,.156,1.069,.12,cream,.014)
                    box(cx+f*(span/2-.161),1.416,z,.046,1.034,.137,rubber,.009)
                for y in [.928,1.684,1.932]:
                    box(cx,y,z,span-.285,.046,.141,rubber,.009)
                box(cx,1.708,z,span-.35,.018,.142,silver)
            # Padded longitudinal benches and curved hand rails.
            box(x,.192,side*1.04,w-.19,.356,.475,walnut,.02)
            for j in range(count*3):
                cx=x-w/2+.1+(j+.5)*(w-.2)/(count*3)
                for y,d,h,dz in [(.402,.48,.12,1.025),(.66,.09,.495,1.198)]:
                    box(cx,y,side*dz,(w-.22)/(count*3),h,d,seat,.033)
            for f in [-1,1]:
                ox=x+f*(w/2-.065)
                tube((ox,.02,side*.73),(ox,2.31,side*.73),.023,silver)
                tube((ox,.743,side*.73),(ox,.743,side*1.266),.022,silver)
        tube((-7,2.016,side*.73),(7,2.016,side*.73),.025,silver)
        for k in range(-6,7,2):
            tube((k,2.016,side*.73),(k,2.338,side*.73),.015,silver)
        # Driver's end. Glazing appears black against the closed compartment.
        end=side*7.14
        box(end,1.16,0,.155,2.32,2.68,marine,.057)
        for dz in [-.796,0,.796]:
            box(end+side*.08,1.451,dz,.06,1.162,.795,cream,.024)
            box(end+side*.119,1.45,dz,.048,.963,.688,ink,.021)
        for z in [-.843,.843]:
            tube((end,.39,z),(end+side*.141,.39,z),.165,silver,12)
        box(end-side*.09,1.14,0,.09,2.28,.854,cream,.03)
        box(end-side*.16,1.48,0,.064,.84,.593,ink,.03)
    save('night_car')
    # One sliding leaf. Pairs slide in opposite directions, outside the body.
    box(0,.485,0,.73,.97,.075,marine,.015)
    box(0,.766,-.042,.73,.125,.02,cream)
    for f in [-1,1]:
        box(.306*f,1.52,0,.118,1.174,.079,marine,.014)
        box(.225*f,1.46,0,.044,.98,.081,rubber)
    box(0,1.997,0,.723,.224,.08,marine)
    box(0,1.44,0,.461,.951,.03,'274349')
    box(0,.059,-.046,.712,.06,.02,silver)
    save('night_leaf')
    # An old tripod turnstile, in the closed lane.
    box(0,.046,0,.463,.092,1.04,ink,.021)
    box(0,.502,0,.354,.935,.96,'457476',.041)
    for f in [-1,1]:
        box(0,.593,f*.475,.297,.536,.028,'295257',.011)
        box(0,.762,f*.497,.147,.079,.04,rubber)
    box(0,1,0,.386,.134,1.002,silver,.033)
    box(0,1.079,0,.23,.036,.461,ink,.011)
    box(0,1.104,.032,.123,.014,.024,brass)
    tube((.151,.716,0),(.27,.716,0),.09,brass)
    for f in range(3):
        a=tau*f/3
        tube((.249,.716,0),(.805,.716+.37*sin(a),.37*cos(a)),.024,silver)
    save('turnstile')
    # Folded metal tread with ribs and a yellow comb on the nosing.
    box(0,-.115,0,1.46,.232,.40,'464d50')
    for k in range(24):
        box((k-11.5)*.06,.005,0,.028,.011,.384,'959c96')
    box(0,.011,.18,1.453,.005,.033,'e6b23f')
    for f in [-1,1]:
        box(.703*f,.009,0,.024,.009,.38,'d19834')
    save('tread')
    # Passenger, long coat, hat, hands on knees. The model looks along +Z.
    for index,(coat,skin,hair) in enumerate([('272628','b5a485','28201a'),('624136','cba881','49332c'),('354851','c2a689','49301a')]):
        for s in [-1,1]:
            x=s*.112
            tube((x,.507,.035),(x,.505,.415),.097,coat)
            tube((x,.482,.398),(x,.084,.417),.074,ink)
            oval(x,.072,.497,.089,.073,.16,rubber)
            tube((s*.19,.949,.036),(s*.227,.658,.146),.068,coat)
            tube((s*.218,.666,.141),(s*.111,.609,.338),.055,coat)
            oval(s*.094,.606,.355,.054,.041,.086,skin)
        oval(0,.76,.045,.243,.352,.161,coat)
        oval(0,1.005,.074,.081,.096,.078,skin)
        oval(0,1.157,.112,.111,.151,.117,skin)
        oval(0,1.128,.221,.026,.041,.028,skin)
        for s in [-1,1]:
            oval(s*.045,1.167,.215,.019,.01,.009,rubber)
        oval(0,1.209,.09,.122,.127,.135,hair)
        if index!=1:
            oval(0,1.275,.12,.143,.08,.157,coat)
            oval(0,1.234,.216,.12,.016,.096,coat)
        if index==2:
            for y in [.764,.801]:
                box(0,y,.205,.28,.022,.008,'e5ac4e')
            box(0,1.264,.269,.038,.03,.008,brass)
        save(['passenger_hat','passenger_coat','night_operator'][index])
