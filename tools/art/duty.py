"""Equipment for the surface post. Godot places the active lamps, labels and clock."""
import math


def build(box, tube, save):
    coal, teal, sea = "1b2425", "254740", "537a70"
    aged, brass, cream = "696e63", "bc8a45", "d9ca9e"
    red, green, black = "9c3426", "398061", "111817"
    timber, walnut, edge = "77432c", "4d2d24", "b67c44"

    # Route diagram in an enamel case. Cables and metal trim are part of the same mesh.
    box(0, 1.80, .107, 3.46, 1.59, .21, coal, .024)
    box(0, 1.606, .216, 3.34, 1.12, .028, "254044")
    box(0, 2.37, .231, 3.39, .393, .04, teal, .009)
    for y in [1.035, 2.175, 2.55]:
        box(0, y, .256, 3.39, .019, .025, brass)
    for x in [-1.689, 1.689]:
        box(x, 1.80, .259, .014, 1.50, .018, brass)
        for y in [1.09, 2.12, 2.5]:
            tube((x, y, .265), (x, y, .275), .013, cream, 6)
    box(-1.26, 2.36, .262, .013, .36, .015, brass)
    # Twin running tracks, turnout, sidings and end stops.
    for y in [1.51, 1.75]:
        box(0, y, .241, 2.98, .021, .016, cream)
        for x in [-1.485, 1.485]:
            box(x, y, .246, .016, .112, .02, cream)
    for x, slope in [(-.958, .6), (.855, -.6)]:
        box(x, 1.63, .244, .42, .022, .017, cream, tilt=slope)
    box(.317, 1.382, .248, .355, .023, .017, brass, tilt=-math.pi/4)
    box(.80, 1.26, .245, .721, .023, .018, brass)
    for x in [-1.29, -.62, 0, .62, 1.29]:
        for y in [1.51, 1.75]:
            tube((x, y, .246), (x, y, .261), .053, brass, 12)
            tube((x, y, .26), (x, y, .271), .041, black, 12)
    for s in [-1, 1]:
        for i in range(3):
            x = s*(1.448 + i*.074)
            tube((x, 0, .08), (x, 1.12, .08), .023, aged)
        for y in [.24, .71]:
            box(s*1.52, y, .117, .26, .043, .048, brass)
    save("route_panel")

    # Dispatcher's console, three banks of keys, black Bakelite knobs, two analogue meters.
    box(0, .434, .432, 3.20, .732, .65, teal, .022)
    box(0, .049, .415, 3.09, .098, .59, coal)
    for x in [-1.17, -.39, .39, 1.17]:
        box(x, .451, .765, .758, .626, .029, sea, .01)
        box(x+.233, .61, .795, .181, .032, .034, aged)
        for i in range(5):
            box(x, .26+i*.041, .782, .478, .016, .008, coal)
    box(0, .821, .482, 3.34, .095, .85, timber, .016)
    box(0, .817, .906, 3.29, .017, .011, edge)
    box(0, .945, .376, 3.12, .172, .202, sea, .016)
    for x in [-1.2, 1.2]:
        box(x, 1.007, .387, .462, .292, .227, teal, .018)
        for dx in [-.107, .107]:
            px = x+dx
            tube((px, 1.026, .501), (px, 1.026, .536), .091, black, 12)
            tube((px, 1.026, .535), (px, 1.026, .54), .075, cream, 12)
            box(px, 1.025, .544, .009, .099, .006, red, tilt=dx*3)
    for i, x in enumerate([-.67, 0, .67]):
        box(x, .879, .648, .612, .026, .254, coal, .007)
        for k in range(6):
            dx = x-.235+.094*k
            box(dx, .904, .696, .055, .024, .077, red if k == 0 else cream, .004)
            tube((dx, .887, .59), (dx, .93, .59), .028, black)
            box(dx, .936, .59, .012, .012, .035, cream, tilt=.12*i)
    for x in [-1.4, -1.19, 1.19, 1.4]:
        tube((x, .86, .685), (x, .899, .685), .066, aged)
        tube((x, .898, .685), (x, .946, .685), .043, red if x<0 else black)
    save("dispatch")

    # Oak desk. The work surface is exactly 805 mm high to match interactables.
    box(0, .765, 0, 1.55, .08, .74, timber, .015)
    box(0, .757, .371, 1.51, .01, .006, edge)
    box(0, .42, -.29, 1.39, .52, .06, walnut)
    for x in [-.674, .674]:
        for z in [-.288, .288]:
            box(x, .37, z, .077, .74, .077, walnut)
            box(x, .052, z, .083, .104, .083, aged)
    box(-.48, .417, .015, .42, .622, .62, walnut)
    for i in range(3):
        y = .225+.192*i
        box(-.48, y, .336, .385, .18, .044, timber, .008)
        box(-.48, y+.018, .366, .124, .026, .029, brass)
        box(-.48, y-.028, .36, .089, .037, .008, cream)
    # Ledger, cloth spine, paper block and ribbon. Keep the radio's end clear.
    box(.065, .832, .024, .352, .044, .274, cream)
    for y in [.809, .857]:
        box(.065, y, .024, .37, .008, .29, red)
    box(-.117, .831, .024, .021, .055, .29, walnut)
    box(.06, .863, -.018, .218, .004, .086, cream)
    box(.163, .832, .187, .019, .005, .044, red)
    # Articulated lamp with a green enamel shade.
    tube((.517, .806, -.183), (.517, .838, -.183), .12, coal, 12)
    tube((.517, .838, -.183), (.517, 1.206, -.183), .019, brass)
    tube((.517, 1.206, -.183), (.353, 1.345, -.087), .017, brass)
    for side in [-1, 1]:
        x = .353+side*.173
        tube((x, 1.245, -.084), (x, 1.357, -.084), .012, brass)
    tube((.18, 1.354, -.084), (.526, 1.354, -.084), .012, brass)
    box(.353, 1.266, -.084, .33, .115, .193, green, .034)
    box(.353, 1.213, -.084, .343, .021, .198, brass, .005)
    save("ledger_desk")

    # A bent-tube chair, local -Z is the backrest.
    for x in [-.195, .195]:
        for z in [-.18, .18]:
            tube((x, .015, z), (x*.9, .442, z*.88), .016, aged)
            tube((x, 0, z), (x, .042, z), .021, black)
        tube((x*.9, .414, -.162), (x*.9, .85, -.267), .016, aged)
        tube((x*.9, .407, -.165), (x*.9, .407, .158), .016, aged)
    box(0, .448, 0, .457, .062, .434, timber, .022)
    box(0, .803, -.236, .468, .169, .044, timber, .017)
    for x in [-.176, .176]:
        tube((x, .806, -.221), (x, .806, -.208), .014, brass, 6)
    save("operator_chair")

    # A shutter pulled half way down. Slats catch cold light from the street.
    for x in [-1.11, 0, 1.11]:
        box(x, 1.78, .09, .068, 1.63, .144, walnut)
        box(x, 1.78, .167, .019, 1.61, .011, edge)
    for y in [.99, 1.85, 2.57]:
        box(0, y, .086, 2.27, .066, .137, walnut)
    box(0, .944, .131, 2.425, .082, .297, timber, .012)
    steel_colour = "626d69"
    box(0, 2.617, .154, 2.418, .128, .123, steel_colour, .01)
    for i in range(8):
        box(0, 2.52-i*.08, .216, 2.319, .044, .081, steel_colour, tilt=.0018*i)
    for x in [-.902, .902]:
        tube((x, 1.931, .249), (x, 2.61, .249), .006, brass, 5)
    tube((1.06, 1.572, .28), (1.06, 2.62, .28), .005, cream, 5)
    tube((1.06, 1.522, .28), (1.06, 1.592, .28), .017, walnut, 6)
    save("shutters")

    # Paper orders and keys, pinned to a corkboard. The header is localised by Godot.
    box(0, 0, .028, 1.405, .842, .056, walnut, .01)
    box(0, 0, .059, 1.337, .784, .019, "865739")
    box(0, .30, .077, 1.315, .158, .032, teal)
    for i, x in enumerate([-.49, -.213, .047]):
        box(x, -.04, .074, .226, .406, .009, [cream, "acaf94", "d7c6a9"][i], tilt=.06*(i-1))
        for k in range(6):
            box(x, .045-.033*k, .081, .162 if k%3 else .103, .007, .004, aged, tilt=.06*(i-1))
        tube((x, .126, .079), (x, .126, .099), .016, red)
    for i in range(3):
        x = .29+.13*i
        tube((x, .085, .068), (x, .085, .148), .009, brass)
        if i != 1:
            box(x, .031, .123, .064, .092, .021, red if i==0 else sea, .006)
            tube((x, -.014, .12), (x, -.166, .12), .012, brass)
            box(x+.011, -.14, .12, .032, .043, .016, brass)
    save("orders")
