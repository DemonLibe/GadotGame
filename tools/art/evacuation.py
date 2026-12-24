"""Equipment and seated commuters. Local origin at the shaft, hinge or neck joint."""
from math import sin, cos, tau


def build(box, tube, oval, save):
    rust, enamel, black, steel = '8c4532', '45615e', '161918', '757a72'
    gold, ivory, red = 'c49249', 'e7dcbe', 'c52d1f'
    # Six separate blade profiles on a common hub. Face towards +Z.
    for i in range(6):
        a = i*tau/6
        box(.064*cos(a), .064*sin(a), 0, .079, .032, .009, gold, .003, a+.18)
        tube((0,0,-.004), (.052*cos(a), .052*sin(a),-.004), .007, rust)
    tube((0,0,-.02),(0,0,.013),.031,steel,18)
    tube((0,0,.012),(0,0,.021),.015,red,6)
    save('engine_fan')
    tube((0,0,-.03),(0,0,-.016),.126,black,32)
    for i in range(24):
        a,b = i*tau/24, (i+1)*tau/24
        for r,z in [(.114,.023),(.083,.029),(.043,.029)]:
            tube((cos(a)*r,sin(a)*r,z),(cos(b)*r,sin(b)*r,z),.003,steel,5)
        if i%3==0:
            tube((0,0,.031),(.119*cos(a),.119*sin(a),.027),.003,enamel,6)
    save('fan_guard')
    # Ribbed service door panel and a separate latch.
    box(.62,1.066,0,1.218,2.116,.057,enamel,.011)
    for s in [-1,1]:
        z=.033*s
        for x in [.052,1.182]:
            box(x,1.08,z,.052,2.065,.024,steel,.003)
            for i in range(7):
                tube((x,.126+i*.308,z),(x,.126+i*.308,z*1.52),.012,black,6)
        for y in [.082,.758,1.39,2.056]:
            box(.615,y,z,1.1,.035,.02,steel,.004)
        box(.618,.419,z,.76,.411,.026,black)
        for y in range(8):
            box(.618,.263+y*.046,z*1.52,.724,.022,.021,rust,.002)
        box(.622,1.701,z,.857,.32,.022,'223031',.007)
        box(1.103,1.043,z,.099,.251,.032,black,.012)
    for y in [.24,1.77]:
        tube((0,y,0),(0,y+.153,0),.044,gold)
    save('maintenance_leaf')
    tube((0,0,-.086),(0,0,.086),.023,gold)
    for s in [-1,1]:
        tube((0,0,.08*s),(-.143,0,.08*s),.022,gold,12)
        tube((-.035,0,.08*s),(-.153,0,.08*s),.025,black,12)
    save('latch')
    for suffix, coat, hair in [('cap','37464b','181819'), ('scarf','773927','392325'),
                                 ('clerk','45422f','b8a689'), ('nurse','466361','271a16')]:
        hat = suffix == 'cap'
        skin='b1987a'
        for s in [-1,1]:
            x=s*.112
            tube((x,.506,.006),(x,.49,.42),.096,coat)
            tube((x,.49,.41),(x,.098,.442),.072,black)
            oval(x,.067,.494,.085,.078,.164,black)
            tube((s*.19,.943,.045),(s*.232,.636,.177),.074,coat)
            box(s*.071,.922,.187,.055,.227,.036,'262120',.005,-s*.44)
            if s < 0:
                tube((s*.23,.66,.17),(s*.113,.593,.351),.062,coat)
                oval(s*.094,.59,.365,.058,.041,.087,skin)
                for i in range(4):
                    oval((.063+i*.019)*s,.588,.42,.009,.023,.039,skin)
        oval(0,.761,.043,.245,.35,.163,coat)
        for y in [.724,.79,.856]:
            oval(0,y,.207,.016,.016,.012,gold)
        tube((0,.975,.078),(0,1.084,.078),.08,skin)
        tube((0,.975,.078),(0,1.034,.078),.128,'5d2e25',16)
        for s in [-1,1]:
            tube((s*.19,.943,.045),(s*.232,.636,.177),.083,coat,12)
            if s < 0:
                tube((s*.157,.605,.298),(s*.13,.588,.33),.069,'302627',12)
                oval(s*.105,.575,.343,.066,.029,.052,skin)
            tube((s*.09,.095,.493),(s*.137,.095,.515),.008,'958468')
            oval(s*.113,.039,.505,.088,.027,.161,'221b19')
            if hat:
                box(s*.174,1.005,.074,.115,.032,.126,'171d1d',.01)
                for j in range(2):
                    box(s*(.154+j*.022),1.024,.074,.01,.004,.097,gold)
                box(s*.121,.82,.194,.09,.071,.036,coat,.006)
                box(s*.121,.852,.215,.091,.012,.008,'68817c')
        if suffix == 'clerk':
            box(.004,.529,.399,.393,.049,.245,'582b1d',.015)
            box(.004,.544,.397,.38,.023,.24,ivory,.004)
            for x in [-.136,.136]:
                box(x,.545,.399,.034,.04,.252,'422215',.003)
                box(x,.55,.528,.027,.026,.008,gold)
        if suffix == 'scarf':
            for j in range(5):
                box(-.052,.953-j*.066,.211,.116,.08,.063,('99432d','d58048')[j%2],.013,-.13)
            for j in range(6):
                tube((-.1+j*.018,.66,.212),(-.116+j*.018,.59,.22),.005,'d5b078')
        if suffix == 'nurse':
            box(-.114,.831,.195,.09,.064,.03,ivory,.004)
            box(-.114,.831,.215,.017,.05,.009,'a33325')
            box(-.114,.831,.215,.054,.016,.009,'a33325')
            box(.007,.534,.43,.208,.028,.137,'c39960',.002)
        save('rider_'+suffix)
        # Right elbow is the pivot. Each rider raises a hand as the lights pass.
        oval(.0,-.013,.003,.069,.069,.069,coat)
        tube((0,0,0),(-.117,-.067,.181),.062,coat,12)
        tube((-.073,-.055,.128),(-.1,-.072,.16),.069,'302627',12)
        oval(-.136,-.07,.195,.058,.041,.087,skin)
        for i in range(4):
            oval(-.167+i*.019,-.072,.242-i*.004,.009,.023,.04,skin)
        oval(-.19,-.061,.188,.014,.017,.041,skin)
        save('sleeve_'+suffix)
        oval(0,.103,.025,.113,.146,.114,skin)
        oval(0,.08,.134,.021,.036,.023,skin)
        for s in [-1,1]:
            oval(s*.043,.115,.129,.024,.012,.008,black)
            oval(s*.109,.099,.008,.013,.028,.022,skin)
            box(s*.046,.139,.129,.054,.009,.011,hair,.002,.2*s)
        oval(0,.168,-.006,.121,.113,.132,hair)
        if hat:
            oval(0,.225,.025,.149,.081,.151,coat)
            oval(0,.194,.136,.125,.014,.1,black)
            box(0,.214,.181,.031,.024,.008,gold)
        elif suffix == 'clerk':
            oval(0,.176,.059,.095,.057,.086,skin)
            for s in [-1,1]:
                tube((s*.081,.121,.137),(s*.108,.118,.008),.004,gold)
                for i in range(12):
                    import math
                    def frame(j):
                        t=j*math.pi/6
                        return (s*.045+math.cos(t)*.036,.110+math.sin(t)*.027,.149)
                    tube(frame(i),frame(i+1),.0035,gold)
                box(s*.018,.058,.146,.039,.012,.017,hair,.003,-s*.2)
            tube((-.012,.119,.149),(.012,.119,.149),.004,gold)
        elif suffix == 'nurse':
            oval(0,.172,-.116,.068,.071,.049,hair)
            box(0,.212,.077,.226,.103,.119,ivory,.022)
            box(0,.218,.14,.064,.014,.007,'a33325')
            box(0,.218,.14,.014,.059,.007,'a33325')
        else:
            oval(0,.045,-.06,.124,.169,.108,hair)
            for s in [-1,1]:
                oval(s*.107,.119,.058,.032,.107,.041,'602820')
                tube((s*.109,.099,.071),(s*.065,-.014,.133),.026,'892f20')
        for s in [-1,1]:
            oval(s*.046,.094,.127,.03,.008,.007,'795446')
            oval(s*.051,.076,.114,.032,.02,.012,'986958')
        save('face_'+suffix)
    # Electromechanical exit counter. Rollers sit behind the front bezel.
    box(0,0,0,.706,.478,.203,enamel,.024)
    box(0,0,.107,.678,.442,.016,steel,.007)
    box(0,0,.122,.638,.394,.021,black,.004)
    for x in [-.19,0,.19]:
        box(x,0,.136,.161,.262,.015,'262221',.004)
        for s in [-1,1]:
            box(x,s*.121,.145,.151,.012,.009,gold)
    for s in [-1,1]:
        for t in [-1,1]:
            tube((s*.314,t*.197,.113),(s*.314,t*.197,.125),.012,ivory,6)
    save('exit_counter')
    for s in [-1,1]:
        box(.766*s,1.115,0,.052,2.23,.56,steel,.003)
    for i in range(6):
        y=.062+.418*i
        box(0,y,0,1.54,.034,.564,enamel,.003)
        if i==5: break
        for j in range(9):
            x=-.635+j*.158
            box(x,y+.175,.01,.139,.315,.423,['8c653c','7a754f','6c4634'][(j+i)%3],.005)
            box(x,y+.23,.223,.097,.073,.004,ivory)
            box(x,y+.237,.226,.069,.009,.003,black)
            tube((x,y+.089,.22),(x,y+.089,.225),.019,black,10)
    save('records_rack')
