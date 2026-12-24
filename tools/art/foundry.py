"""Equipment built in metres around joint15 and joint3 in the rest pose."""
import math


def build(box, tube, oval, save):
    rust, iron, edge, paint = '84412c', '2b2924', 'b99b63', 'af691c'
    # Collapsed helmet, offset inspection lamp, snapped face guard.
    oval(0,.115,.035,.157,.096,.183,paint)
    oval(0,.091,.058,.176,.019,.214,iron)
    for i in range(23):
        angle=i*math.pi/12
        def rim(t):
            return (.15*math.sin(t),.11+.018*math.sin(t),.047+.175*math.cos(t))
        tube(rim(angle),rim(angle+math.pi/12),.016,iron)
        if i%4 == 1:
            oval(*rim(angle),.019,.022,.019,edge)
    for side in [-1,1]:
        tube((side*.147,.115,.06),(side*.139,-.086,.145),.015,rust)
        tube((side*.139,-.086,.145),(side*.094,-.111,.234),.011,iron)
        for k in range(3):
            x=side*(.041+.042*k)
            tube((x,.093,.239-.006*k),(x+.007,-.021-.028*k,.249),.007,edge)
            tube((x+.007,-.021-.028*k,.249),(x-side*.016,-.046-.027*k,.26),.005,rust)
    tube((-.05,.129,.153),(-.06,.124,.258),.06,iron,14)
    tube((-.06,.124,.249),(-.062,.121,.27),.052,edge,14)
    tube((-.062,.121,.27),(-.063,.12,.276),.043,'d68838',14)
    box(.083,.138,.194,.056,.043,.017,iron,.004,-.22)
    for y in [.129,.146]:
        oval(.083,y,.204,.01,.011,.003,'e9d8a1')
    save('broken_lamp')
    # Two webbing loops, belt and fuse box.
    for s in [-1,1]:
        for z in [-.086,.19]:
            tube((s*.188,.074,.055),(s*.145,-.046,z),.036,iron)
            tube((s*.145,-.046,z),(s*.083,-.307,z*.71),.029,rust)
            tube((s*.147,-.053,z),(s*.139,-.089,z),.037,edge)
        box(s*.163,.033,.063,.151,.067,.256,iron,.032,s*.22)
        box(s*.175,.062,.059,.092,.032,.192,paint,.011,s*.22)
    oval(0,-.254,.014,.192,.053,.175,iron)
    box(-.074,-.197,.185,.156,.185,.069,'314241',.013,.16)
    for i in range(5):
        box(-.079+i*.003,-.226+i*.018,.22,.104,.01,.008,edge,0,.16)
    # Crushed rebreather and split copper return pipe. Offset to the heavier shoulder.
    teal = '23413e'
    tube((-.146,-.28,-.183),(-.20,.188,-.161),.093,teal,14)
    oval(-.201,.18,-.16,.094,.084,.093,teal)
    for y in [-.25,-.16,.041,.105]:
        tube((-.18-y*.1,y,-.177),(-.18-y*.1,y+.023,-.177),.102,iron,14)
    tube((-.202,.237,-.16),(-.202,.294,-.16),.042,edge)
    points=[(-.202,.28,-.16),(-.287,.278,-.126),(-.34,.194,.035),(-.267,.141,.174),(-.173,.10,.197),(-.139,-.143,.217)]
    for a,b in zip(points,points[1:]):
        tube(a,b,.026,iron,10)
        oval(*a,.032,.032,.032,rust)
    for j in range(5):
        h=.084-.048*j
        tube((.04,h-.082,.241),(.201,h,.148),.013,edge if j==0 else iron)
        tube((.201,h,.148),(.205,h+.025,.018),.013,iron)
    save('harness_08')
    # The boot appears on both sides of the apartment door. The free ends are animated in Godot.
    leather='492d20'
    sole='181412'
    oval(0,.046,.023,.084,.031,.173,sole)
    oval(0,.076,.031,.081,.063,.159,leather)
    oval(0,.109,-.031,.076,.098,.091,leather)
    for y in [.152,.202,.221]:
        tube((0,y-.02,-.058),(0,y+.016,-.058),.079,leather if y<.21 else sole,14)
    oval(0,.095,.123,.07,.036,.064,'37271f')
    for i in range(9):
        box(0,.021,-.11+.035*i,.133,.029,.023,sole,.004)
    for i in range(5):
        y=.135+i*.014
        z=.097-i*.016
        for sign in (-1,1):
            oval(sign*.034,y,z,.007,.006,.007,edge)
            if i<4:
                tube((sign*.034,y,z),(-sign*.034,y+.014,z-.016),.0036,'d0b989',6)
    save('work_boot')
