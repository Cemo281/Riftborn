import bpy as b, os
d=b.data
import json
from pathlib import Path
folder=Path(d.filepath).parent
upper={}
for k,name in [('Torso','Torso'),('Head','Head'),('LeftArm','Left Arm'),('RightArm','Right Arm')]:
 m=d.objects[name+'_MBlocky'].data
 upper[k]=([(v.co.x,-v.co.z,v.co.y+.105) for v in m.vertices],[tuple(p.vertices) for p in m.polygons])
b.ops.wm.open_mainfile(filepath=str(folder/'Repos_R15.blend'),use_scripts=False)
d=b.data
s=b.context.scene
r=d.objects['R15']
r.name=r.data.name='Hybride R6 R15'
b.context.view_layer.objects.active=r
r.select_set(True)
rename={'UpperTorso':'Torso','LeftUpperArm':'LeftArm','RightUpperArm':'RightArm'}
for old,new in rename.items():
 r.data.bones[old].name=new
 d.objects[old].name=new
b.ops.object.mode_set(mode='EDIT')
bones=r.data.edit_bones
for k in ['LeftLowerArm','LeftHand','RightLowerArm','RightHand']:
 bones.remove(bones[k])
 d.objects.remove(d.objects[k],do_unlink=True)
b.ops.object.mode_set(mode='OBJECT')
d.objects.remove(d.objects['LowerTorso'],do_unlink=True)
r.data.bones['LowerTorso'].name='Pelvis'
r.animation_data_clear()
for k,(verts,faces) in upper.items():
 o=d.objects[k]
 mat=o.data.materials[0]
 m=d.meshes.new(k+' R6')
 m.from_pydata(verts,[],faces)
 m.update()
 o.data=m
 m.materials.append(mat)
 o.parent_bone=k
 from mathutils import Matrix
 o.matrix_basis=Matrix.Identity(4)
 o.matrix_parent_inverse=Matrix.Translation(-r.data.bones[k].tail_local)
for i in range(0,85,3):
 from math import tau,cos,sin,radians
 t=tau*i/84
 u=(1-cos(t+.2*(1-cos(t))))/2
 w=sin(t)
 def pose(k,x=0,y=0,z=0,dz=0):
  p=r.pose.bones[k]
  p.rotation_euler=tuple(map(radians,(x,y,z)))
  p.location.z=dz
  for prop in ['location','rotation_euler']:p.keyframe_insert(prop,frame=i+1)
 pose('Pelvis',z=-3,dz=-.029)
 pose('Torso',-2+1.4*u,.38*w,4+.45*w,.105*u)
 pose('Head',-3-1.6*u,.4*w,-1-.45*w,-.016*u)
 for side,j in [('Left',-1),('Right',1)]:
  # Flexion R15 négative. Répartir la compensation entre hanche et cheville.
  pose(side+'UpperLeg',5.47+j*7,-j*4,3-j*6)
  pose(side+'LowerLeg',-10)
  pose(side+'Foot',4.53-j*7,j*4,0)
  pose(side+'Arm',3-1.2*u+j*2,-j*(4+1.25*u+.25*w),-j*2,.018*u)
r.animation_data.action.name='Repos hybride'
d.orphans_purge(do_recursive=True)
parts={o.name:[list(p.vertices) for p in o.data.polygons] for o in s.objects if o.type=='MESH'}
frames=[]
for i in range(1,86):
 s.frame_set(i)
 for side in ('Left','Right'):
  hip,knee,ankle=[r.pose.bones[side+k].head for k in ('UpperLeg','LowerLeg','Foot')]
  axis=ankle-hip
  assert (knee-hip-(knee-hip).project(axis)).y > .05, side
 frames.append({k:[tuple(d.objects[k].matrix_world@v.co) for v in d.objects[k].data.vertices] for k in parts})
assert frames[0]==frames[-1]
for k in ['LeftFoot','RightFoot']:assert all(f[k]==frames[0][k] for f in frames)
print('triangles',sum(len(f)-2 for faces in parts.values() for f in faces))
out=Path(os.environ['TEMP'])
json.dump(([frames[0],frames[36]],parts),open(out/'poses15.json','w'))
s.frame_set(1)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(out/'Repos_Hybride.blend'))
