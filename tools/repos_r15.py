import bpy as b,os
d=b.data
from mathutils import Vector, Matrix, Euler
from math import *
import json
r=d.objects['__Rig']
parts={}
for p in r.data.bones:
 if p.name not in d.objects:continue
 o=d.objects[p.name]
 parts[p.name]=(p.parent.name,tuple(r.matrix_world@p.head_local),[tuple(o.matrix_basis@v.co) for v in o.data.vertices],[tuple(f.vertices) for f in o.data.polygons])
b.ops.wm.read_factory_settings(use_empty=True)
d=b.data
s=b.context.scene
s.render.fps=30
s.frame_start=1
s.frame_end=84
def add(k,m):
 o=d.objects.new(k,m);s.collection.objects.link(o);return o
a=d.armatures.new('R15')
r=add('R15',a)
b.context.view_layer.objects.active=r
r.select_set(True)
b.ops.object.mode_set(mode='EDIT')
for k,(parent,h,v,f) in parts.items():
 p=a.edit_bones.new(k);p.head=h;p.tail=Vector(h)+Vector((0,.24,0))
 if parent in parts:p.parent=a.edit_bones[parent]
b.ops.object.mode_set(mode='OBJECT')
for k,(parent,h,v,f) in parts.items():
 if k=='UpperTorso':
  bottom=min(z for x,y,z in v)
  v=[(x,y,z-.155*max(0,1-(z-bottom)/.55)) for x,y,z in v]
 m=d.meshes.new(k);m.from_pydata(v,[],f);m.update()
 o=add(k,m);o.parent=r;o.parent_type='BONE';o.parent_bone=k
 o.matrix_parent_inverse=Matrix.Translation(-a.bones[k].tail_local)
 mat=d.materials.new(k)
 mat.diffuse_color=(*( (.62,.72,.83) if k=='Head' or 'Hand' in k else (.045,.11,.21) if 'Leg' in k or 'Foot' in k else (.05,.38,.48)),1)
 m.materials.append(mat)
def pose(k,x=0,y=0,z=0,dz=0):
 p=r.pose.bones[k];p.rotation_mode='XYZ';p.rotation_euler=Euler(tuple(map(radians,(x,y,z))))
 p.location.z=dz
 for prop in ['location','rotation_euler']:p.keyframe_insert(prop,frame=i+1)
for i in range(0,85,3):
 t=tau*i/84
 u=(1-cos(t+.2*(1-cos(t))))/2
 w=sin(t)
 pose('LowerTorso',z=-3,dz=-.029)
 pose('UpperTorso',-3+2*u,0.65*w,4+.65*w,.118*u)
 pose('Head',-3-1.6*u,.4*w,-1-.65*w,-.016*u)
 for side,j in [('Left',-1),('Right',1)]:
  pose(side+'UpperLeg',-5+j*7,-j*4,3-j*6)
  pose(side+'LowerLeg',10)
  pose(side+'Foot',-5-j*7,j*4,0)
  pose(side+'UpperArm',9-2*u+j*2,-j*(4.4+1.6*u+.32*w),-j*3,.022*u)
  pose(side+'LowerArm',-8-u-.6*w,j*.8)
  pose(side+'Hand',1,j*1)
r.animation_data.action.name='Repos R15'
a.display_type='STICK'
for area in b.context.screen.areas:
 if area.type=='VIEW_3D':
  q=area.spaces.active;q.overlay.show_overlays=False;q.shading.color_type='MATERIAL'
  q.region_3d.view_location=(0,0,2.7);q.region_3d.view_distance=9
  q.region_3d.view_rotation=Euler((radians(85),0,radians(169))).to_quaternion()
  q.region_3d.view_perspective='ORTHO'
out=os.environ['TEMP']+'/'
frames=[]
for i in range(1,86):
 s.frame_set(i)
 frames.append({k:[tuple(d.objects[k].matrix_world@v.co) for v in d.objects[k].data.vertices] for k in parts})
for k in parts:
 assert frames[0][k]==frames[-1][k]
 if 'Foot' in k:assert all(f[k]==frames[0][k] for f in frames)
print('triangles',sum(len(f)-2 for p in parts.values() for f in p[3]))
json.dump(([frames[i] for i in [0,36]],{k:p[3] for k,p in parts.items()}),open(out+'poses15.json','w'))
s.frame_set(1)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=out+'Repos_R15.blend')
