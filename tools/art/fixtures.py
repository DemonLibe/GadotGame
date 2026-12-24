"""Hope Light. Build modular set dressing in Blender, one draw surface per kit."""
import math
from pathlib import Path
import random
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

dest,library = [Path(p).resolve() for p in sys.argv[sys.argv.index('--')+1:]]
dest.mkdir(parents=True,exist_ok=True)
library.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(48)
# The builders use Godot metres, +Y up, +Z towards the player.
def pt(x,y,z):
    return Vector((x,-z,y))

steel='424947'
rim='777868'
dark='202323'
jade='335452'
paint='426461'
green='223c39'
amber='d8a237'
brass='a07840'
bone='d6ccac'
oxide='78422c'
brick='7c483a'
red='a33923'
grey='756c5b'
components=[]


def element(col, bevel, transform):
    b=components[-1]
    if bevel:
        bmesh.ops.bevel(b,geom=list(b.edges),offset=bevel,segments=1,affect='EDGES',clamp_overlap=True)
    b.transform(transform)
    layer=b.faces.layers.int.new('enamel')
    for f in b.faces:
        f[layer]=int(col,16)


def box(x,y,z,w,h,d,c,bevel=0,tilt=0):
    b=bmesh.new()
    components.append(b)
    bmesh.ops.create_cube(b,size=1,matrix=Matrix.Diagonal((w,d,h,1)))
    element(c,bevel,Matrix.Translation(pt(x,y,z)) @ Matrix.Rotation(tilt,4,pt(0,0,1)))


def tube(a,b,r,c,segments=8):
    a=pt(*a)
    b=pt(*b)
    delta=b-a
    mesh=bmesh.new()
    components.append(mesh)
    bmesh.ops.create_cone(mesh,cap_ends=True,cap_tris=False,segments=segments,
        radius1=r,radius2=r,depth=delta.length)
    element(c,0,Matrix.Translation((a+b)/2) @ delta.to_track_quat('Z','Y').to_matrix().to_4x4())


def save(name):
    vertices,faces,pigments=[],[],[]
    for b in components:
        idx=len(vertices)
        b.verts.index_update()
        vertices.extend(v.co.copy() for v in b.verts)
        for f in b.faces:
            faces.append([idx+v.index for v in f.verts])
            pigments.append(f[b.faces.layers.int['enamel']])
        b.free()
    components.clear()
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    color=mesh.color_attributes.new(name='Enamel',type='BYTE_COLOR',domain='CORNER')
    mesh.color_attributes.active_color=color
    for f,rgb in zip(mesh.polygons,pigments):
        k=rng.uniform(.91,1.03)*(.74+.22*max(0,f.normal.z)+.05*abs(f.normal.x))
        if min(abs(t) for t in f.normal)<.05 and max(abs(t) for t in f.normal)<.86:
            k*=1.33
        for loop in f.loop_indices:
            shade=k*rng.uniform(.94,1.03)
            color.data[loop].color_srgb=tuple(min(1.,((rgb>>s)&255)/255*shade) for s in (16,8,0))+(1.,)
    mat=bpy.data.materials.new(name+'_paint')
    mat.use_nodes=True
    bs=mat.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Metallic'].default_value=.18
    bs.inputs['Roughness'].default_value=.68
    attr=mat.node_tree.nodes.new('ShaderNodeVertexColor')
    attr.layer_name=color.name
    mat.node_tree.links.new(attr.outputs['Color'],bs.inputs['Base Color'])
    mesh.materials.append(mat)
    mesh.calc_loop_triangles()
    print("KIT",name,len(mesh.loop_triangles))
    bpy.ops.export_scene.gltf(filepath=str(dest/(name+'.glb')),export_vertex_color='ACTIVE',
        export_animations=False,use_selection=True)
    obj.select_set(False)


# A riveted truss below the tiled barrel, with triangular haunches.
for y,w,h,c in [(3.94,5.98,.065,rim),(3.798,5.96,.237,green),(3.65,5.98,.065,steel)]:
    box(0,y,0,w,h,.25 if c!=green else .11,c)
for side in [-1,1]:
    box(side*2.88,3.21,0,.18,.88,.22,green,.012)
    box(side*2.84,2.77,0,.31,.095,.35,rim,.012)
    box(side*2.43,3.3,0,1.04,.135,.17,steel,.01,side*-.73)
    for x,y in [(2.86,3.02),(2.86,3.43),(2.65,3.79),(2.19,3.79),(1.72,3.79)]:
        tube((side*x,y,-.132),(side*x,y,.132),.034,brass,6)
save("truss")

# Station clock end of the platform, hanging enamel name board, double sided.
for s in [-1,1]:
    tube((s*.88,3.15,0),(s*.88,3.96,0),.021,dark)
    box(s*.88,3.954,0,.18,.07,.17,steel)
    box(s*1.21,2.919,0,.095,.46,.13,brass,.012)
box(0,2.92,0,2.44,.52,.11,dark,.018)
for s in [-1,1]:
    box(0,2.92,s*.06,2.34,.436,.02,green)
    for y in [2.717,3.123]:
        box(0,y,s*.075,2.316,.012,.008,bone)
    box(-.764,2.92,s*.075,.012,.39,.01,bone)
    for x in [-1.125,1.125]:
        tube((x,2.92,.07*s),(x,2.92,.08*s),.016,amber,6)
save("station_board")

# Ceiling cable tray, hand laid trunking, brackets and chipped platform edge.
for side in [-1,1]:
    for y,h,c in [(.09,.18,green),(2.475,.1,jade),(2.545,.025,amber),(2.604,.065,green)]:
        box(2.982*side,y,0,.028,h,19.96,c)
    for j in range(3):
        y=3.03+.132*j
        x=2.736*side
        tube((x,y,-9.98),(x,y,9.98),.04 if j==1 else .053,[oxide,dark,steel][j])
        for z in range(-9,10,3):
            tube((x,y,z-.045),(x,y,z+.045),.069,rim)
    for z in range(-9,10,3):
        box(2.79*side,2.95,z,.4,.06,.085,steel)
        box(2.93*side,3.12,z,.06,.43,.09,steel)
for i in range(20):
    z=i-9.5
    box(.153,.012,z,.16,.022,.988,amber if i%4 else brass)
    box(.006,.009,z,.036,.014,.96,bone)
    for j in [-.32,-.1,.12,.34]:
        box(.153,.027,z+j,.11,.008,.024,brass)
    for j in range(2):
        box(.15+rng.uniform(-.041,.041),.026,z+rng.uniform(-.45,.45),.049,.005,rng.uniform(.028,.12),grey)
save("platform_trim")

# Three seat slatted bench. The model's back is against the local -Z wall.
for x in [-.65,.65]:
    for z in [-.17,.17]:
        box(x,.215,z,.052,.43,.053,steel)
        box(x,.029,z,.11,.05,.106,dark)
    box(x,.397,0,.068,.064,.47,steel)
    box(x,.64,-.216,.056,.53,.04,steel)
for i in range(4):
    box(0,.448,-.16+i*.106,1.7,.048,.095,["754b2f","945d38","976840","74452d"][i],.006)
for i in range(3):
    y=.585+.133*i
    box(0,y,-.172,1.7,.11,.042,["945d38","784227","865838"][i],.007)
    for x in [-.65,.65]:
        tube((x,y,-.155),(x,y,-.143),.014,rim,6)
save("bench")

# A dented metal locker with a pressed vent, escutcheon and tag holder.
box(0,.965,0,.495,1.87,.49,green,.014)
box(0,.075,0,.466,.15,.46,dark)
box(0,1.,.248,.445,1.735,.025,paint,.006)
for y in [.24,1.64]:
    for i in range(4):
        box(0,y+i*.042,.264,.25,.016,.009,dark)
        box(0,y+i*.042+.01,.268,.268,.01,.015,rim)
box(.14,.985,.268,.067,.21,.023,steel)
box(.143,.992,.298,.028,.147,.05,brass,.004)
box(0,1.475,.266,.206,.086,.016,brass)
box(0,1.475,.275,.185,.066,.005,bone)
save("locker")

# Auxiliary generator. Leave the live dial, indicator and starter to the game.
box(0,.42,.05,.8,.66,.9,amber,.028)
box(0,.805,-.15,.62,.129,.45,brass,.018)
box(0,.84,.407,.54,.142,.085,steel,.009)
for side in [-1,1]:
    x=.406*side
    box(x,.43,.074,.013,.49,.665,brass)
    box(x*1.02,.43,.074,.01,.448,.631,dark)
    for j in range(9):
        box(x*1.035,.243+.048*j,.074,.019,.016,.573,rim)
    for z in [-.324,.424]:
        tube((x,.123,z),(x,.806,z),.023,steel)
        tube((x,.806,z),(side*.32,.806,z),.023,steel)
    box(side*.32,.279,.505,.06,.216,.031,red,.006)
    for y in [.16,.692]:
        tube((side*.344,y,.49),(side*.344,y,.51),.019,dark,6)
    box(0,.445+side*.30,.502,.59,.021,.022,brass)
for j in range(10):
    box(0,.195+j*.018,.51,.446,.01,.022,dark)
for j in range(3):
    tube((-.3,.95+j*.09,-.35),(-.3,.99+j*.09,-.35),.062,oxide)
save("diesel")

# Vent front, hinged filter grid and a riveted plate with room for its ID.
box(0,0,.12,.9,.9,.24,green,.014)
box(0,.554,.207,.445,.164,.055,dark,.01)
for s in [-1,1]:
    box(s*.406,0,.25,.066,.8,.03,rim)
    box(0,s*.407,.25,.864,.064,.03,paint)
    for y in [-.407,.407]:
        tube((s*.402,y,.266),(s*.402,y,.282),.014,brass,6)
for i in range(8):
    box(0,-.331+i*.093,.269,.77,.033,.039,steel)
    box(0,-.321+i*.093,.29,.772,.009,.006,rim)
save("vent")

# Tunnel frames, below the arch but outside the walking envelope.
for s in [-1,1]:
    for j in range(2):
        x=s*(1.79+.085*j)
        tube((x,1.86,-1.98),(x,1.86,1.98),.035,steel if j else oxide)
        box(x,1.813,0,.095,.035,.135,brass)
    box(1.86*s,1.81,0,.25,.055,.075,dark)
for i in range(16):
    a=math.pi*(i+.5)/16
    box(2.026*math.cos(a),1.2+2.026*math.sin(a),0,.087,.408,.097,steel,0,a)
save("hoop")

# Conduits and clamp plates inside the ladder shaft.
for s in [-1,1]:
    for z,r,c in [(-.56,.043,oxide),(-.42,.062,steel),(-.299,.022,dark)]:
        x=.812*s
        tube((x,0,z),(x,4,z),r,c)
        tube((x,2.02,z),(x,2.09,z),r+.014,brass)
    box(.848*s,2.05,-.431,.09,.121,.515,dark)
    box(.79*s,2.05,.44,.194,.091,.45,brass)
    box(.79*s,2.05,.44,.195,.093,.094,dark)
save("shaft_clamps")

# Hearth-coloured brick arch, with a keystone and bonded courses supporting the vault.
for s in [-1,1]:
    box(s*1.147,1.02,0,.23,2.04,.26,brick,.013)
    box(s*1.147,.14,0,.342,.28,.385,grey,.015)
    box(s*1.147,1.96,0,.341,.14,.368,grey,.01)
    for j in range(7):
        box(s*1.147,.4+.226*j,0,.244,.025,.278,grey)
for j in range(13):
    a=math.pi*(j+.5)/13
    box(1.147*math.cos(a),2.02+1.147*math.sin(a),0,.24 if j!=6 else .354,.269,
        .31 if j!=6 else .408,[brick,oxide,"904e37",grey][j%4] if j!=6 else bone,.009,a)
save("old_arch")

# Cable run, valves and a dark radiator under the duty room window.
box(0,.45,0,1.18,.59,.16,green,.018)
for i in range(14):
    box(-.58+i*.089,.455,.088,.071,.638,.126,paint,.012)
for y in [.181,.707]:
    tube((-.76,y,.043),(.76,y,.043),.047,rim)
tube((.71,.04,.043),(.71,1,.043),.029,oxide)
tube((.71,.775,.043),(.71,.775,.167),.018,brass)
tube((.71,.775,.16),(.71,.775,.196),.068,red)
save("radiator")

# Hand lantern. Godot places the glowing glass inside this guard.
for y,h,r,c in [(0,.048,.118,dark),(.048,.046,.104,brass),(.092,.014,.1,rim),
                (.29,.014,.1,rim),(.304,.03,.106,green),(.334,.036,.068,steel)]:
    tube((0,y,0),(0,y+h,0),r,c,12)
for i in range(6):
    a=math.tau*i/6
    x,z=.089*math.cos(a),.089*math.sin(a)
    tube((x,.104,z),(x,.294,z),.005,steel,5)
for s in [-1,1]:
    tube((s*.106,.32,0),(s*.072,.452,0),.009,rim)
tube((-.074,.452,0),(.074,.452,0),.015,oxide)
save("lantern")

# Porcelain switch panel, with individual fuses, meters and conduit.
box(0,1.34,.082,1.36,1.48,.152,green,.021)
box(0,1.36,.166,1.27,1.34,.056,paint,.011)
for s in [-1,1]:
    x=.303*s
    tube((x,.01,.093),(x,.66,.093),.043,rim)
    box(x,.34,.074,.133,.044,.157,steel)
    box(x,1.72,.224,.414,.36,.076,dark,.015)
    tube((x,1.72,.23),(x,1.72,.268),.146,rim,16)
    tube((x,1.72,.265),(x,1.72,.276),.122,bone,16)
    box(x,1.715,.281,.011,.158,.008,red,0,s*.38)
    box(x,1.06,.21,.53,.544,.05,steel,.016)
    for i in [-1,0,1]:
        k=x+i*.15
        tube((k,1.138,.231),(k,1.138,.302),.061,bone,10)
        tube((k,1.138,.302),(k,1.138,.312),.036,brass)
        box(k,.935,.246,.086,.102,.056,dark)
        box(k,.934,.286,.056,.031,.053,red if i==0 else rim)
save("switchboard")

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import duty
import transit
duty.build(box, tube, save)


def oval(x,y,z,rx,ry,rz,c):
    b=bmesh.new()
    components.append(b)
    bmesh.ops.create_uvsphere(b,u_segments=10,v_segments=6,radius=1)
    element(c,0,Matrix.Translation(pt(x,y,z)) @ Matrix.Diagonal((rx,rz,ry,1)))


transit.build(box, tube, oval, save)
import channel
channel.build(box, tube, oval, save)
import railway
railway.build(box, tube, save)
import evacuation
evacuation.build(box, tube, oval, save)
import foundry
foundry.build(box, tube, oval, save)

# Each mesh has its own origin. Lay the reusable modules out only in the working file.
for i,o in enumerate(bpy.context.scene.objects):
    o.location=((i%4)*17,(i//4)*23,0)
bpy.ops.wm.save_as_mainfile(filepath=str(library/'Proletarskaya.blend'),compress=True)
