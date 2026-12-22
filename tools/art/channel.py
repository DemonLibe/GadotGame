"""Small-scale props for apartment 48 and the civil defence shelters."""
from math import sin, cos, tau


def build(box, tube, oval, save):
    ink, steel, brass, olive = '202427', '748087', 'b5985d', '565b3b'
    cream, wood, rust, moss = 'dccba2', '81513a', '9c4630', '2b5549'
    # Children's bed seen from the corridor and on tape.
    for occupied in (True, False):
        for s in (-1, 1):
            for x in (-.473,.473):
                tube((x,0,s*.947),(x,.913,s*.947),.026,cream)
                oval(x,.923,s*.947,.04,.04,.04,brass)
            for h in (.28,.84):
                tube((-.47,h,s*.947),(.47,h,s*.947),.024,cream)
            for j in range(-3,4):
                tube((j*.111,.28,s*.947),(j*.111,.844,s*.947),.012,cream)
            tube((s*.473,.31,-.954),(s*.473,.31,.954),.032,steel)
        box(0,.381,0,.941,.167,1.825,'efe1ca',.05)
        box(0,.495,-.656,.668,.143,.402,'f6ecda',.059)
        if occupied:
            oval(0,.606,-.595,.151,.137,.14,'b77f63')
            oval(-.033,.642,-.647,.163,.134,.147,'633523')
        box(0,.5,.246,.96,.164,1.33,'365879',.061)
        if occupied:
            oval(-.034,.519,.1,.326,.219,.664,'446585')
        for s in [-1,1]:
            box(s*.473,.396,.251,.046,.342,1.36,'385778',.018)
            for k in range(7):
                box(s*.498,.388,k*.19-.324,.008,.319,.018,'789796')
        for k in range(-2,3):
            box(k*.166,.578,.766,.085,.016,.047,'ffdb8d')
        save('blue_bed' if occupied else 'empty_bed')
    # Luggage shelves, blankets and an archive of sealed envelopes.
    for s in [-1,1]:
        for z in [-.298,.298]:
            box(.934*s,.992,z,.041,1.985,.042,steel)
    for i in range(5):
        h=.102+i*.457
        box(0,h,0,1.887,.045,.63,olive)
        if i==4:
            break
        for k in range(3):
            x=-.602+.598*k
            if (i+k)%3==0:
                for y in [.08,.196,.306]:
                    box(x,h+y,0,.55,.105,.509,moss if i==1 else olive,.041)
            else:
                box(x,h+.195,0,.523,.336,.49,wood,.008)
                box(x,h+.342,0,.556,.056,.515,cream,.003)
                box(x,h+.221,.247,.251,.089,.009,cream)
                box(x,h+.227,.252,.166,.012,.003,ink)
    save('archive_shelf')
    # Respirator, two canisters with corrugated rims and eye ports.
    oval(0,.17,0,.17,.182,.137,olive)
    for s in [-1,1]:
        x=s*.077
        for z,r,c in [(.109,.071,ink),(.135,.064,steel),(.146,.056,'223338')]:
            tube((x,.231,z-.035),(x,.231,z),r,c,16)
        for j in range(6):
            tube((s*.123,.124-j*.012,.076),(s*.18,.124-j*.012,.11),.072 if j%2 else .068,olive if j%2 else ink)
    tube((0,.121,.121),(0,.121,.184),.059,steel,12)
    tube((0,.121,.182),(0,.121,.187),.043,ink,12)
    save('respirator')
    # Ventilation impeller, motor shaft along Z.
    tube((0,0,-.074),(0,0,.092),.142,brass,16)
    for i in range(8):
        a=i*tau/8
        box(.305*cos(a),.305*sin(a),0,.365,.129,.067,olive,.019,a+.36)
    save('impeller')
    # Coat stand and desk telephone.
    tube((0,.041,0),(0,1.78,0),.032,wood)
    for i in range(5):
        a=tau*i/5
        tube((0,.28,0),(.338*cos(a),.025,.338*sin(a)),.024,wood)
        tube((0,1.55,0),(.181*cos(a),1.74,.181*sin(a)),.018,brass)
    box(0,1.132,.085,.428,.939,.196,'52403c',.068)
    for s in [-1,1]:
        tube((s*.171,1.52,.109),(s*.276,.856,.109),.077,'52403c')
    save('coat_stand')
    # Stained work glove, wrist along +Z, fingers curled about a handle.
    oval(.033,-.006,.03,.046,.066,.059,'432f26')
    tube((.04,-.028,.051),(.059,-.069,.124),.047,'373938',12)
    tube((.061,-.065,.118),(.064,-.074,.133),.052,'d69434',12)
    for j in range(4):
        y=.024-j*.021
        z=-.012+j*.005
        tube((.052,y,.016),(.027,y,z-.018),.012,'77553a')
        tube((.027,y,z-.018),(-.013,y,z-.017),.012,'805b3c')
        oval(-.014,y,z-.008,.013,.012,.018,'764f37')
    tube((.024,.018,.062),(-.022,.025,.03),.016,'91653f')
    oval(-.023,.025,.018,.014,.017,.024,'7c5035')
    save('grip')
    # Twin bunks.
    for x in [-.39,.39]:
        for z in [-.98,.98]:
            tube((x,0,z),(x,1.85,z),.023,olive)
        for h in [.36,1.36]:
            tube((x,h,-.98),(x,h,.98),.035,olive)
    for y in [.398,1.398]:
        box(0,y,0,.761,.116,1.923,'938970',.042)
        box(0,y+.105,.23,.787,.085,1.422,olive,.034)
        box(0,y+.13,-.682,.6,.129,.391,cream,.052)
        tube((-.39,y+.221,-.977),(.39,y+.221,-.977),.031,steel)
    save('shelter_cot')
