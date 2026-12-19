import bpy as b,os
d=b.data
from mathutils import Matrix, Vector, Euler
from math import radians, sin, cos, tau
import numpy as np
import json
from pathlib import Path

scene = b.context.scene
rig = d.objects["__Rig"]
bones = rig.pose.bones
parts = [p.name for p in bones if p.name in d.objects]
assert len(parts) == 15
rig.animation_data_clear()
for p in bones:
    for c in p.constraints:
        if c.type == "IK" or c.type == "COPY_ROTATION":
            c.mute = True
            if p.name.endswith("-IKTarget") and c.type == "COPY_ROTATION":
                c.target = None  # Couper le retour cyclique dans la copie animée.
    p.matrix_basis = Matrix.Identity(4)
b.context.view_layer.update()
scene.render.fps = 60
scene.render.fps_base = 1
scene.frame_start, scene.frame_end = 1, 40
scene.use_preview_range = False
meshes = [d.objects[name] for name in parts]
root = bones['LowerTorso']
axes = {name:bones[name].bone.matrix_local.to_3x3() for name in parts}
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

def smooth(t, width):
    # Filtre circulaire : le raccord reçoit le même traitement que les autres poses.
    return np.average([sample((t+j*width)%20) for j in range(-3,4)],
                      axis=0, weights=[1,6,15,20,15,6,1])

def rotation(x=0,y=0,z=0):
    return Euler(tuple(map(radians,(x,y,z)))).to_matrix()

def pose(name, matrix, offset=(0,0,0)):
    p = rig.pose.bones[name]
    p.rotation_mode = 'QUATERNION'
    axis = axes[name]
    q = (axis.transposed() @ matrix @ axis).to_quaternion()
    if name in last:
        q.make_compatible(last[name])
    last[name] = q
    p.rotation_quaternion = q
    p.location = axis.transposed() @ Vector(offset)

def floor():
    b.context.view_layer.update()
    return min((o.matrix_world @ v.co).z for o in meshes if 'Foot' in o.name for v in o.data.vertices)

last = {}
heights = []
for i in range(41):
    t = i%40/2
    phase = tau*t/20
    swing = cos(phase+.09)
    lean = 43+4.5*cos(2*phase-.54)
    chest = rotation(-lean,4*sin(phase-.3)) @ rotation(z=24*swing)
    pose('LowerTorso',chest,(-.077*sin(phase-.34),0,0))
    pose('UpperTorso',Matrix.Identity(3))
    pose('Head',chest.transposed()@rotation(-19-2.5*cos(2*phase-.97),1.6*sin(phase-.55),3*cos(phase-.35)))
    for side, sign in [('Left',-1),('Right',1)]:
        u = t+(10 if sign==1 else 0)
        thigh = smooth(u,.65)[0]
        shin = smooth(u-.12,.62)[1]
        foot = smooth(u-.26,.70)[2]
        arm = smooth(u-.36,.82)[3]
        sweep = sin(tau*(u-.5)/20)
        hip = bones[side+'UpperLeg'].bone.head_local-root.bone.head_local
        pose(side+'UpperLeg',chest.transposed()@rotation(-thigh,-sign*(2+1.6*sweep)),
             chest.transposed()@hip-hip)
        pose(side+'LowerLeg',rotation(thigh-shin))
        pose(side+'Foot',rotation(shin-foot))
        reach = max(0,-smooth(u-.72,.84)[3]/90)
        arm_world = rotation(-arm,-sign*(7+20*reach**2+4*sweep),sign*(46*reach**2-4))
        local = chest.transposed()@arm_world
        center = Vector((sign*.50,0,-.39))
        pose(side+'UpperArm',local,center-local@center+Vector((0,.055*sweep,.057*cos(tau*u/20))))
        pose(side+'LowerArm',Matrix.Identity(3))
        pose(side+'Hand',Matrix.Identity(3))
    ground = floor()
    heights.append(-ground)
    for p in (bones[k] for k in parts):
        p.keyframe_insert('rotation_quaternion',frame=i+1)
        p.keyframe_insert('location',frame=i+1)

# Minimiser les variations d'accélération du bassin avec les semelles comme limite.
limit = np.array(heights[:-1])
target = np.maximum(limit, -.245+.072*np.cos(tau*np.arange(40)/20))
curve = target.copy()
for _ in range(500):
    accel = np.roll(curve,1)+np.roll(curve,-1)-2*curve
    grad = np.roll(accel,1)+np.roll(accel,-1)-2*accel
    curve = np.maximum(limit,curve-.055*(grad+.04*(curve-target)))
for i in range(41):
    scene.frame_set(i+1)
    root.location += axes[root.name].transposed() @ Vector((0,0,float(curve[i%40])))
    root.keyframe_insert('location', frame=i+1)
    # Poser le pied progressivement sans reporter le choc sur les épaules.
    for side, shift in [('Left',0),('Right',20)]:
        u = (i+shift)%40
        weight = {3:.12,4:.48,5:.86,6:1,7:1,8:1,9:1,10:1,11:.8,12:.34,13:.06}.get(u,0)
        hip = rig.pose.bones[side+'UpperLeg']
        dz = -float(curve[i%40]-limit[i%40])*weight
        hip.location += axes[hip.name].transposed() @ ((root.matrix.to_3x3() @ axes[root.name].transposed()).transposed() @ Vector((0,0,dz)))
        hip.keyframe_insert('location', frame=i+1)
heights = list(curve-limit)
assert sum(h < .002 for h in heights) >= 2
rig.animation_data.action.name = 'Sprint R15 V4'
for area in b.context.screen.areas:
    if area.type == 'VIEW_3D':
        view = area.spaces.active.region_3d
        view.view_rotation = Euler((radians(84),0,radians(98))).to_quaternion()
        view.view_distance = 10
        view.view_location = (0,.25,2.4)
        view.view_perspective = 'ORTHO'
        area.spaces.active.overlay.show_overlays = False
        area.spaces.active.shading.type = 'SOLID'
frames = []
for i in range(1,42):
    scene.frame_set(i)
    frames.append({o.name:[tuple(o.matrix_world @ v.co) for v in o.data.vertices] for o in meshes})
gap = max((Vector(a)-Vector(z)).length for k in frames[0] for a,z in zip(frames[0][k],frames[-1][k]))
print('Raccord',gap)
assert gap < .0001
for side in ('Left','Right'):
    soles = [min(v[2] for v in f[side+'Foot']) for f in frames[:-1]]
    print(np.round(soles,3))
    assert min(soles)>-.0001 and sum(h<.001 for h in soles)>=5
    print(side, sum(h<.001 for h in soles))
print('Sol',np.round(heights[:20],3))
faces = {o.name:[list(p.vertices) for p in o.data.polygons] for o in meshes}
print('Triangles',sum(len(p)-2 for polys in faces.values() for p in polys))
out = os.environ['TEMP']+'/'
with open(out+'sprint4.json','w') as stream:
    json.dump((frames,faces),stream)
scene.frame_set(2)
b.context.preferences.filepaths.save_version = 0
b.ops.wm.save_as_mainfile(filepath=out+'Sprint_V4.blend')
