import bpy as b, os
d=b.data
from math import acos, atan2, hypot, degrees, cos, sin, tau, radians
from mathutils import Euler
import json

scene = b.context.scene
rig = d.objects['Hybride R6 R15']
rig.animation_data.action.use_fake_user = True
rig.animation_data_clear()
scene.render.fps = 60
scene.frame_end = 34
meshes = [o for o in scene.objects if o.type == 'MESH']
root = rig.pose.bones['Pelvis']

# Image, flexion de hanche, genou, inclinaison absolue du pied.
keys = [
    (0,-47,20,0), (1,-40,32,0), (2,-30,39,0), (3,-16,36,0),
    (4,1,29,9), (5,20,16,27), (6,16,49,42), (7,30,35,54), (10,48,46,74),
    (13,38,77,88), (17,15,105,92), (20,-17,116,76),
    (24,-62,104,39), (27,-79,74,13), (30,-73,34,-8),
    (32,-61,26,-7), (34,-47,20,0), (35,-40,32,0)
]

def stride(t):
    for i, a in enumerate(keys):
        if a[0] <= t < keys[i+1][0]:
            prev = keys[i-1] if i else (-2,*keys[-3][1:])
            end, after = keys[i+1:i+3]
            span = end[0]-a[0]
            u = (t-a[0])/span
            def channel(j):
                m = span*(end[j]-prev[j])/(end[0]-prev[0])
                n = span*(after[j]-a[j])/(after[0]-a[0])
                return a[j]+(end[j]-a[j])*u*u*(3-2*u)+u*(1-u)*(m*(1-u)-n*u)
            return [channel(j) for j in (1,2,3)]

def rotate(name, x, y=0, z=0):
    p = rig.pose.bones[name]
    p.location = (0,0,0)
    p.rotation_euler = tuple(map(radians,(x,y,z)))

def floor():
    b.context.view_layer.update()
    return min((o.matrix_world @ v.co).z for o in meshes if 'Foot' in o.name for v in o.data.vertices)

heights = []
for i in range(35):
    phase = tau*((i+4)%34)/34
    step = i%17
    swing = cos(phase)
    rotate('Pelvis',0,0,4*swing)
    rotate('Torso',-16-2*sin(2*phase),2*sin(phase),-19*swing)
    rig.pose.bones['Torso'].location.z = -.07
    rotate('Head',13+sin(2*phase),-2*sin(phase),13*swing)
    for side, sign in [('Left',-1),('Right',1)]:
        thigh, knee, foot = stride((i+(17 if sign==1 else 0))%34)
        if (i+(17 if sign==1 else 0))%34 <= 5:
            # Trajectoire de la cheville en appui à 24 studs/s.
            angle = radians(foot)
            y = 1.04-.4*step+.5*(1-cos(angle))+.262*sin(angle)
            z = 2.192-.27-.135*cos(tau*(step-2)/17)-.262*cos(angle)-.50*sin(angle)
            length = hypot(y,z)
            thigh = -degrees(atan2(y,z)+acos(min(1,(length**2+.921**2-1.01**2)/(2*.921*length))))
            knee = degrees(acos(min(1,(length**2-.921**2-1.01**2)/(2*.921*1.01))))
        rotate(side+'UpperLeg',thigh,-sign*2)
        rotate(side+'LowerLeg',knee)
        rotate(side+'Foot',foot-thigh-knee,sign*2,-4*swing)
        drive = sign*cos(phase-.22)
        rotate(side+'Arm',-8-65*drive,-sign*(6+5*drive**2),sign*12*drive)
    root.location.x = -.045*sin(phase)
    ground = floor()
    dz = -.27+.135*cos(tau*(step-11)/17)
    root.location.z = -ground if step<=5 else max(-ground,dz)
    heights.append(round(floor(),3))
    for p in rig.pose.bones:
        p.keyframe_insert('rotation_euler',frame=i+1)
        p.keyframe_insert('location',frame=i+1)

rig.animation_data.action.name = 'Course hybride'
for area in b.context.screen.areas:
    if area.type == 'VIEW_3D':
        view = area.spaces.active.region_3d
        view.view_rotation = Euler((radians(84),0,radians(116))).to_quaternion()
        view.view_distance = 10
frames = []
for i in range(1,36):
    scene.frame_set(i)
    frames.append({o.name:[tuple(o.matrix_world @ v.co) for v in o.data.vertices] for o in meshes})
assert frames[0] == frames[-1]
assert min(heights)>=0
print('Sol',heights)
faces = {o.name:[list(p.vertices) for p in o.data.polygons] for o in meshes}
print('Triangles',sum(len(p)-2 for polys in faces.values() for p in polys))
out = os.environ['TEMP']+'/'
with open(out+'course15.json','w') as stream:
    json.dump((frames,faces),stream)
scene.frame_set(12)
b.context.preferences.filepaths.save_version = 0
b.ops.wm.save_as_mainfile(filepath=out+'Course_Hybride.blend')
