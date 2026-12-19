import bpy as b, os
d=b.data
from math import radians, sin, cos, tau
from mathutils import Euler, Vector, Matrix
import json

scene = b.context.scene
rig = d.objects['Hybride R6 R15']
rig.animation_data.action.use_fake_user = True
rig.animation_data_clear()
scene.render.fps = 60
scene.frame_end = 40
meshes = [o for o in scene.objects if o.type == 'MESH']
root = rig.pose.bones['Pelvis']

# Relevé à 30 i/s. Angles absolus de cuisse, tibia, pied et bras du même côté.
# Le bras avant revient vers le sternum. Le bras arrière longe le dos.
poses = [
    (-59,-30,-24, 80), (-57,-27,-20, 82), (-48,-12,-11, 80),
    (-34,  7,  0, 73), (-11, 18, 11, 52), ( 19, 30, 26, 18),
    ( 38, 45, 37,-17), ( 55, 62, 56,-46), ( 69, 76, 72,-69),
    ( 80, 90, 86,-85), ( 85, 99, 95,-91), ( 84,103,101,-92),
    ( 74,110,104,-89), ( 55,107, 96,-79), ( 28, 93, 79,-54),
    ( -8, 71, 54,-23), (-40, 43, 25,  6), (-62, 13,  2, 33),
    (-68,-12, -9, 56), (-64,-26,-20, 72)
]

def sample(t):
    i = int(t)
    a, b0, c, e = (poses[j%20] for j in range(i-1,i+3))
    u = t-i
    return [y+.5*u*(z-x+u*(2*x-5*y+4*z-w+u*(3*(y-z)+w-x)))
            for x,y,z,w in zip(a,b0,c,e)]

def rotation(x=0,y=0,z=0):
    return Euler(tuple(map(radians,(x,y,z)))).to_matrix()

def pose(name, matrix, offset=(0,0,0)):
    p = rig.pose.bones[name]
    p.rotation_mode = 'QUATERNION'
    q = matrix.to_quaternion()
    if name in last:
        q.make_compatible(last[name])
    last[name] = q
    p.rotation_quaternion = q
    p.location = offset

def floor():
    b.context.view_layer.update()
    return min((o.matrix_world @ v.co).z for o in meshes if 'Foot' in o.name for v in o.data.vertices)

last = {}
heights = []
for i in range(41):
    t = i%40/2
    phase = tau*t/20
    swing = cos(phase-.20)
    lean = 43+8*cos(2*phase-.35)
    chest = rotation(-lean,3*sin(phase)) @ rotation(z=24*swing)
    pose('Pelvis',Matrix.Identity(3))
    # Incliner le torse autour des hanches, sans écarter la taille.
    pivot = Vector((0,0,.4))
    pose('Torso',chest,chest@pivot-pivot+Vector((0,0,-.055)))
    pose('Head',chest.transposed()@rotation(-20-4*cos(2*phase),0,3*swing))
    for side, sign in [('Left',-1),('Right',1)]:
        thigh, shin, foot, arm = sample((t+(10 if sign==1 else 0))%20)
        pose(side+'UpperLeg',rotation(-thigh,-sign*1.5))
        pose(side+'LowerLeg',rotation(thigh-shin))
        pose(side+'Foot',rotation(shin-foot))
        reach = max(0,-arm/92)
        arm_world = rotation(-arm,-sign*(6+22*reach**2),sign*(46*reach**2-4))
        local = chest.transposed()@arm_world
        center = Vector((sign*.50,0,-.39))
        pose(side+'Arm',local,center-local@center)
    root.location.x = -.045*sin(phase)
    ground = floor()
    root.location.z = max(-ground,-.25+.13*cos(phase*2))
    heights.append(round(floor(),3))
    for p in rig.pose.bones:
        p.keyframe_insert('rotation_quaternion',frame=i+1)
        p.keyframe_insert('location',frame=i+1)

rig.animation_data.action.name = 'Sprint hybride V2'
for area in b.context.screen.areas:
    if area.type == 'VIEW_3D':
        view = area.spaces.active.region_3d
        view.view_rotation = Euler((radians(84),0,radians(98))).to_quaternion()
        view.view_distance = 10
frames = []
for i in range(1,42):
    scene.frame_set(i)
    frames.append({o.name:[tuple(o.matrix_world @ v.co) for v in o.data.vertices] for o in meshes})
gap = max((Vector(a)-Vector(z)).length for k in frames[0] for a,z in zip(frames[0][k],frames[-1][k]))
print('Raccord',gap)
assert gap < .0001
assert min(heights)>=0
print('Sol',heights)
faces = {o.name:[list(p.vertices) for p in o.data.polygons] for o in meshes}
print('Triangles',sum(len(p)-2 for polys in faces.values() for p in polys))
out = os.environ['TEMP']+'/'
with open(out+'sprint2.json','w') as stream:
    json.dump((frames,faces),stream)
scene.frame_set(2)
b.context.preferences.filepaths.save_version = 0
b.ops.wm.save_as_mainfile(filepath=out+'Sprint_V2.blend')
