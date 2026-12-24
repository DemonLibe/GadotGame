"""Reshape the 5.0 skinned model in Blender while retaining Godot's named animation tracks.
blender -b --python tools/art/sculpt.py -- base.glb other.glb other.blend
"""
import bpy
from mathutils import Vector
import json
import numpy as np
from pathlib import Path
import struct
import sys

source, output, studio = map(Path, sys.argv[sys.argv.index('--')+1:])
raw = source.read_bytes()
n = struct.unpack_from('<I', raw, 12)[0]
doc = json.loads(raw[20:20+n])
data = bytearray(raw[28+n:])
part = doc['meshes'][0]['primitives'][0]
attrs = part['attributes']
assert 'Hope Light 08' not in doc['asset'].get('generator',''), 'Use the unmodified 5.0 model'


def array(index, size, dtype='<f4'):
    a = doc['accessors'][index]
    view = doc['bufferViews'][a['bufferView']]
    assert 'byteStride' not in view
    return np.frombuffer(data, dtype, size*a['count'],
                         view.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,size)


def bell(v, c, r):
    return np.exp(-((v-c)/r)**2)


def ramp(v, low, high):
    t = np.clip((v-low)/(high-low),0,1)
    return t*t*(3-2*t)


bpy.ops.wm.read_factory_settings(use_empty=True)
points = array(attrs['POSITION'],3)
normals = array(attrs['NORMAL'],3)
color = array(attrs['COLOR_0'],4,'u1')
ids = array(part['indices'],1,'<u2').reshape(-1,3)
x,y,z = points.copy().T
a = abs(x)
# A squeezed waist, ribbed chest and a much heavier left shoulder.
ribs = bell(y,1.34,.145)*bell(x,0,.24)
hollow = bell(y,1.15,.095)
scapula = bell(x,-.217,.108)*bell(y,1.527,.112)
arm = ramp(a,.21,.33)*bell(y,1.505,.24)
palm = ramp(a,.69,.79)*arm
wrist = bell(a,.598,.103)*arm
knuckles = ramp(a,.79,.934)*arm
knees = bell(y,.53,.071)
straps = bell(y,.193,.055)+bell(y,.265,.022)
ridge = (.12+.072*np.cos(y*119 + x*9))*ribs
points[:,0] += x*(ridge - hollow*.21 + .067*knees + .056*straps)
points[:,0] += np.sign(x)*(.082*palm+.084*knuckles+.038*scapula)
points[:,1] += .102*scapula + (y-1.49)*(.42*wrist+.34*palm)
points[:,2] += z*(ridge+.67*scapula-.26*hollow+.38*wrist+.24*knees+.21*straps)
points[:,2] -= .092*scapula + .033*bell(y,1.4,.15)*bell(x,0,.18)
points[:,2] += .049*knuckles*np.sin(z*45+1.)
# Use Blender's area-weighted normals to transport the original split normals.
mesh = bpy.data.meshes.new("Anatomy")
mesh.from_pydata(np.stack((x,y,z),axis=-1).tolist(),[],ids.tolist())
mesh.update()
base = [v.normal.copy() for v in mesh.vertices]
mesh.vertices.foreach_set('co',points.ravel())
mesh.update()
for i,v in enumerate(mesh.vertices):
    if base[i].length > .1 and v.normal.length > .1:
        normals[i] = base[i].rotation_difference(v.normal) @ Vector(normals[i])
# Pale mineral deposits and two narrow ink-coloured cuffs.
coal = np.maximum(1-ramp(y,.27,.39),np.maximum(arm*ramp(a,.49,.56),scapula))
ink = np.stack((1-.68*coal,1-.42*coal,1-.25*coal),axis=-1)
bands = arm*(bell(a,.561,.012)+bell(a,.62,.007)) + bell(y,.263,.012)
color[:,:3] = np.clip(color[:,:3]*ink+[28,61,65]*bands[:,None],0,255)
access = doc['accessors'][attrs['POSITION']]
access.update(min=points.min(axis=0).tolist(),max=points.max(axis=0).tolist())
doc['asset']['generator']='Hope Light 08 / Blender'
out = json.dumps(doc,separators=(',',':')).encode()
out += b' '*(-len(out)%4)
output.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(out)+len(data),len(out),b'JSON')+
                   out+struct.pack('<I4s',len(data),b'BIN\x00')+data)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(output.resolve()))
assert len(bpy.data.actions)>=4
bpy.ops.wm.save_as_mainfile(filepath=str(studio.resolve()),compress=True)
