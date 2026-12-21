"""Rebuild the v3.0.0 library in Blender 4.3. See tools/art/README.md."""
from pathlib import Path
import json
import math
import struct
import sys
import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

BASE, OUT, BLEND = [Path(s).resolve() for s in sys.argv[sys.argv.index('--')+1:]]
assert BASE != OUT
DECIMATE = {"listener": .56, "spine_2_001": .54, "bone_pile_2_001": .72,
            "leg_2_001": .78, "arm_2_001": .78, "pelvis_2_001": .76,
            "ribcage_2_001": .82, "skull_1_001": .92, "pill": .27, "propane": .68}
# Explicitly preserve all the moving parts and collision proxies, even on tiny props.
CHAMFER = {"shelf_rack", "field_telephone", "first_aid_box", "fuel_canister",
           "wooden_pallet", "stool", "small_table", "tool_board", "service_door_metal",
           "iron_bed", "wall_shelf", "cot", "handcar_wreck", "platform_barrier",
           "jerrycan", "battery", "radio", "CartFrame"}
RAYS = [Vector(v).normalized() for v in [(x,y,z) for x in (-1,0,1)
        for y in (-1,0,1) for z in (-1,0,1) if x or y or z]]


def colors(verts, normals, faces, strength):
    """Short range hemispherical visibility at each vertex. Linear light, neutral highlights."""
    tree = BVHTree.FromPolygons(verts, faces, all_triangles=True)
    lo = min(v.z for v in verts)
    span = max(max(v[i] for v in verts)-min(v[i] for v in verts) for i in range(3))
    radius = max(0.0001, .23 * span)
    scale = max(.0001, max(v.z for v in verts)-lo)
    for p,n in zip(verts,normals):
        origin = p + n*(span*.0003)
        blocked = 0.
        for r in RAYS:
            weight = r.dot(n)
            if weight <= .05:
                continue
            distance = tree.ray_cast(origin, r, radius)[3]
            if distance is not None:
                blocked += weight*(1.-distance/radius)
        base = (1.-(p.z-lo)/scale)**3
        k = max(.45, 1.-strength*(.082*blocked+.125*base+.055*max(0.,-n.z)))
        yield (k, k*(1.-.023*base), k*(1.-.05*base), 1.)


def bake(obj, strength):
    mesh = obj.data
    mesh.calc_loop_triangles()
    faces = [tuple(f.vertices) for f in mesh.loop_triangles]
    coords = [obj.matrix_world @ v.co for v in mesh.vertices]
    rotation = obj.matrix_world.to_3x3().inverted_safe().transposed()
    normals = [(rotation @ v.normal).normalized() for v in mesh.vertices]
    values = list(colors(coords, normals, faces, strength))
    attr = mesh.color_attributes.new(name="Contact", type="BYTE_COLOR", domain="POINT")
    mesh.color_attributes.active_color = attr
    attr.data.foreach_set("color", np.asarray(values, dtype=np.float32).ravel())


def unwrap(mesh):
    # Some metal parts use TEXCOORD_-1. Supply planar coordinates per face.
    uv = mesh.uv_layers.new(name="UVMap")
    for p in mesh.polygons:
        axis = max(range(3), key=lambda i: abs(p.normal[i]))
        a,b = [(1,2),(0,2),(0,1)][axis]
        for j in p.loop_indices:
            v = mesh.vertices[mesh.loops[j].vertex_index].co
            uv.data[j].uv = (v[a]*1.8, v[b]*1.8)


def prepare(obj, key, kit):
    if obj.name.endswith(("-convcolonly","-colonly")):
        return
    mesh = obj.data
    bpy.context.view_layer.objects.active = obj
    if key == "subway_head":
        # The cab window rims contain collinear triangles. Leave panel seams and UVs intact.
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        flat = [face for face in bm.faces if face.calc_area() < 1.e-7]
        if flat:
            bmesh.ops.delete(bm, geom=flat, context="FACES")
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
    if not mesh.uv_layers and kit:
        unwrap(mesh)
    if key in DECIMATE or key in CHAMFER or key == "huntsman":
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1.e-6)
        bmesh.ops.dissolve_degenerate(bm, edges=list(bm.edges), dist=1.e-7)
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
    if key in DECIMATE:
        mod = obj.modifiers.new("Silhouette", 'DECIMATE')
        mod.ratio = DECIMATE[key]
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    elif key in CHAMFER and 6 <= len(mesh.polygons) <= 52 and min(obj.dimensions) > .015:
        mod = obj.modifiers.new("Worn edges", 'BEVEL')
        mod.width = min(.005, min(obj.dimensions)*.05)
        mod.segments = 1
        mod.angle_limit = math.radians(53)
        mod.harden_normals = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if key == "trash":
        # A dropped paper corner catches light. Keep the centre of each sheet on the ground.
        if obj.name.startswith(("Paper_", "News_")) and obj.name != "News_Stack":
            mesh = obj.data
            inv = obj.matrix_world.inverted_safe()
            up = inv.to_3x3() @ Vector((0,0,1))
            corner = max(mesh.vertices, key=lambda v: sum((obj.matrix_world@v.co)[:2]))
            corner.co += up*.046
            mesh.update()
    if obj.data.polygons:
        bake(obj, 1.0 if kit or key == 'trash' else .68)


def gltf(path):
    if path.suffix=='.gltf':
        doc = json.loads(path.read_text())
        return doc,bytearray((path.parent/doc['buffers'][0]['uri']).read_bytes())
    raw=path.read_bytes()
    size=struct.unpack_from('<I',raw,12)[0]
    return json.loads(raw[20:20+size]), bytearray(raw[28+size:])


def process_rig(src, target):
    """Use Blender's mesh and BVH, retain the original bind matrices and animation streams.
    Export only the baked colours and reordered indices so even split skin weights stay intact."""
    doc,data = gltf(src)
    def array(i,cols):
        a=doc['accessors'][i]
        buf=doc['bufferViews'][a['bufferView']]
        assert 'byteStride' not in buf
        typ={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        return np.frombuffer(data,dtype=typ,count=a['count']*cols,
            offset=buf.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,cols)
    for m in doc['meshes']:
        for prim in m['primitives']:
            a=prim['attributes']
            x=array(a['POSITION'],3).copy()
            n=array(a['NORMAL'],3).copy()
            ids=array(prim['indices'],1).reshape(-1,3)
            mesh=bpy.data.meshes.new("Bake")
            mesh.from_pydata([(i,-k,j) for i,j,k in x],[],ids.tolist())
            mesh.update()
            xyz=[v.co.copy() for v in mesh.vertices]
            # Spatial ordering groups neighbouring triangles in the index stream.
            tri=sorted(mesh.polygons, key=lambda f:tuple(round(t*24) for t in f.center))
            faces=[tuple(f.vertices) for f in tri]
            ids[:]=faces
            del ids
            rgba=list(colors(xyz, [Vector((i,-k,j)) for i,j,k in n],faces,.6))
            bpy.data.meshes.remove(mesh)
            packed=np.rint(np.array(rgba)*255).astype('u1').tobytes()
            data.extend(bytes(-len(data)%4))
            a["COLOR_0"]=len(doc["accessors"])
            doc["accessors"].append(dict(bufferView=len(doc["bufferViews"]),count=len(x),
                componentType=5121,normalized=True,type="VEC4"))
            doc["bufferViews"].append(dict(buffer=0,byteOffset=len(data),byteLength=len(packed),target=34962))
            data.extend(packed)
    doc['asset']['generator']='Blender '+bpy.app.version_string+' / Hope Light'
    doc['buffers'][0]['byteLength']=len(data)
    if src.suffix==".gltf":
        target.write_text(json.dumps(doc,indent=2)+'\n')
        (target.parent/doc['buffers'][0]['uri']).write_bytes(data)
    else:
        chunk=json.dumps(doc,separators=(',',':')).encode()
        chunk+=b' '*(-len(chunk)%4)
        target.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(chunk)+len(data),len(chunk),b'JSON')
            +chunk+struct.pack('<I4s',len(data),b'BIN\0')+data)


def convert(src):
    rel=src.relative_to(BASE)
    target=OUT/rel
    target.parent.mkdir(parents=True,exist_ok=True)
    print("BUILD",rel,flush=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    save=BLEND/rel.with_suffix('.blend')
    save.parent.mkdir(parents=True,exist_ok=True)
    animated=False
    if src.suffix=='.obj':
        bpy.ops.wm.obj_import(filepath=str(src))
    elif src.suffix=='.fbx':
        bpy.ops.import_scene.fbx(filepath=str(src), use_image_search=False)
    else:
        animated=bool(gltf(src)[0].get('skins'))
        if animated:
            process_rig(src, target)
        bpy.ops.import_scene.gltf(filepath=str(target if animated else src),
             disable_bone_shape=True,merge_vertices=not animated,import_pack_images=True)
    if src.stem == "line_scheme_board":
        # The previous glTF contains the old station name baked into its atlas.
        board = next(img for img in bpy.data.images if img.name.startswith("line_scheme"))
        path = Path(__file__).resolve().parents[2] / "assets/hope_light_assets_extra/textures/line_scheme.png"
        replacement = bpy.data.images.load(str(path))
        board.user_remap(replacement)
        bpy.data.images.remove(board)
        replacement.name = "line_scheme"
        replacement.pack()
    if not animated:
        done=set()
        for obj in bpy.context.scene.objects:
            if obj.type=='MESH' and obj.data not in done:
                prepare(obj,src.stem,rel.parts[0]=='assets')
                done.add(obj.data)
        if src.suffix=='.obj':
            bpy.ops.wm.obj_export(filepath=str(target),export_materials=False,
                export_triangulated_mesh=True,export_colors=False)
        elif src.suffix=='.fbx':
            bpy.ops.export_scene.fbx(filepath=str(target),bake_anim=False,apply_scale_options='FBX_SCALE_ALL',
                                     path_mode='STRIP',colors_type='LINEAR')
        else:
            bpy.ops.export_scene.gltf(filepath=str(target),export_vertex_color='ACTIVE',
                export_active_vertex_color_when_no_material=True,export_animations=False,
                # Godot assigns the same external colormap to both subway cars.
                export_image_format='NONE' if src.parent.name=='subway' else 'AUTO',
                export_skins=False,export_cameras=False,export_lights=False)
    bpy.ops.wm.save_as_mainfile(filepath=str(save),compress=True)


for src in sorted(BASE.rglob('*')):
    if src.suffix in ('.glb','.obj','.gltf','.fbx'):
        convert(src)
