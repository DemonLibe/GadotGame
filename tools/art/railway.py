"""Portable direction finder and the DR-2 inspection trolley. All pivots in metres."""
from math import cos, sin, tau


def build(box, tube, save):
    jade, deep, black = '366158', '153d39', '171f21'
    ivory, brass, zinc, red = 'f7eabd', 'c28946', '9caba4', 'bc3724'
    steel, rubber, rust, amber = '536364', '292327', '864527', 'f2ab36'

    # Enamel radio case. All face details are physical so the dial works in grazing light.
    box(0,0,0,.196,.246,.076,black,.017)
    box(0,.001,.006,.192,.242,.077,jade,.014)
    box(0,0,.044,.18,.228,.003,deep,.008)
    for s in [-1,1]:
        box(.096*s,0,-.004,.012,.204,.062,rubber,.005)
        for j in range(13):
            box(.099*s,-.093+j*.015,-.005,.009,.006,.057,black,.002)
        for sy in [-1,1]:
            x,y=s*.077,sy*.102
            tube((x,y,.045),(x,y,.051),.005,zinc,12)
            box(x,y,.051,.007,.001,.0008,steel,0,.61*s*sy)
        tube((.059*s,.119,0),(.059*s,.14,0),.014,black,16)
        tube((.059*s,.127,0),(.059*s,.131,0),.0145,brass,16)
    tube((-.059,.136,0),(-.059,.208,0),.004,steel)
    tube((-.059,.201,0),(-.059,.215,0),.006,black)
    tube((.059,.135,0),(.059,.154,0),.018,steel,16)
    for j in range(14):
        a=j*tau/14
        tube((.059+.017*cos(a),.138,.017*sin(a)),(.059+.017*cos(a),.152,.017*sin(a)),.002,black,5)
    y=.022
    for z,r,c in [(.048,.086,black),(.051,.082,brass),(.054,.079,steel),(.056,.076,black),(.057,.071,ivory),(.058,.067,'ddcfa6')]:
        tube((0,y,z-.004),(0,y,z),r,c,48)
    for j in range(60):
        a=j*tau/60
        h=.013 if j%5==0 else .006
        radius=.068-h*.5
        box(sin(a)*radius,y+cos(a)*radius,.0586,.0023 if j%5==0 else .0012,h,.0008,
            red if j in [0,1,59] else black,0,-a)
    for j in range(4):
        a=j*tau/4
        box(sin(a)*.045,y+cos(a)*.045,.059,.006,.006,.0006,red if j==0 else steel,0,.785)
    box(0,-.086,.047,.107,.041,.009,black,.003)
    for s in [-1,1]:
        tube((.068*s,-.083,.044),(.068*s,-.083,.051),.011,brass,16)
        tube((.068*s,-.083,.05),(.068*s,-.083,.054),.009,black,16)
    for k in range(4):
        box(0,-.066-.003*k,.052,.09,.0014,.002,steel)
    save('bearing_case')
    # Pointer +Y is the player's heading.
    box(0,.024,0,.008,.057,.003,red,.001)
    box(0,-.018,0,.007,.032,.003,black,.001)
    for s in [-1,1]:
        tube((s*.005,.038,.001),(0,.061,.001),.0025,red)
    tube((0,0,0),(0,0,.006),.012,black,20)
    tube((0,0,.006),(0,0,.008),.007,brass,16)
    save('bearing_needle')

    # Narrow-gauge trolley with a timber deck, recessed axle boxes and raised guards.
    for i in range(9):
        x=(i-4)*.143
        box(x,.445,0,.14,.064,1.98,['885334','ad7948','966138'][i%3],.005)
        for z in [-.84,.84]:
            tube((x,.477,z),(x,.484,z),.012,steel)
    for s in [-1,1]:
        box(s*.526,.337,0,.104,.166,2.1,deep,.015)
        box(s*.664,.427,0,.045,.112,2.16,jade,.008)
        box(0,.346,s*1.028,1.38,.184,.128,jade,.01)
        box(0,.348,s*1.095,1.325,.103,.015,black)
        for j in range(-4,5):
            box(j*.145,.348,1.107*s,.075,.097,.012,amber,.003,-.42)
        for side in [-1,1]:
            tube((s*.683,.423,side*.903),(s*.697,.423,side*.903),.025,brass)
            box(s*.516,.264,side*.684,.146,.114,.22,steel,.016)
            tube((s*.505,.489,side*.955),(s*.505,.647,side*.955),.021,steel)
        tube((-.517,.647,s*.955),(.517,.647,s*.955),.022,steel)
        tube((-.605,.218,s*.684),(.605,.218,s*.684),.049,steel)
        tube((s*.18,.48,.0),(s*.042,1.27,0),.037,jade)
        for side in [-1,1]:
            tube((s*.142,.492,side*.47),(s*.064,1.15,0),.025,rust)
        box(s*.23,.49,0,.125,.043,1.09,steel,.007)
        for j in range(-6,7):
            box(s*.23,.514,j*.078,.123,.008,.027,black)
    box(0,.548,0,.425,.115,.34,deep,.015)
    tube((-.152,1.275,0),(.152,1.275,0),.078,steel,16)
    for s in [-1,1]:
        tube((s*.151,1.275,0),(s*.174,1.275,0),.047,brass)
    box(.475,.583,.11,.21,.19,.54,jade,.018)
    box(.475,.683,.11,.218,.019,.557,deep,.004)
    box(.475,.694,.11,.089,.009,.516,red)
    box(.475,.701,.11,.027,.009,.138,ivory)
    box(.475,.701,.11,.125,.009,.027,ivory)
    save('draisine')
    # Each wheel rotates around local X. The inner flange is on the -X side.
    tube((-.048,0,0),(-.032,0,0),.219,steel,32)
    tube((-.032,0,0),(.032,0,0),.196,zinc,32)
    tube((.032,0,0),(.036,0,0),.167,black,32)
    for n in range(8):
        a=tau*n/8
        tube((.04,0,0),(.04,.163*cos(a),.163*sin(a)),.016,rust,6)
        tube((.04,.138*cos(a),.138*sin(a)),(.057,.138*cos(a),.138*sin(a)),.009,brass,6)
    tube((.036,0,0),(.069,0,0),.066,deep,16)
    tube((.069,0,0),(.084,0,0),.037,brass,8)
    save('draisine_rotor')
    box(0,0,0,.098,.089,1.48,jade,.009)
    for s in [-1,1]:
        tube((-.38,0,s*.723),(.38,0,s*.723),.028,brass,12)
        for x in [-1,1]:
            tube((x*.138,0,s*.723),(x*.364,0,s*.723),.041,rubber,12)
            for k in range(7):
                a=x*(.158+k*.031)
                tube((a,0,s*.723),(a+x*.008,0,s*.723),.043,steel,12)
            tube((x*.27,0,s*.723),(0,0,s*.415),.015,steel)
        for k in range(4):
            box(0,.045,s*(.441+.046*k),.099,.003,.022,amber)
    save('draisine_beam')
    tube((0,0,0),(0,.51,0),.022,steel)
    tube((0,.41,0),(0,.558,0),.037,red)
    tube((-.045,0,0),(.045,0,0),.058,brass,12)
    save('draisine_brake')
