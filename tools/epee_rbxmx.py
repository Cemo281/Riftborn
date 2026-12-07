"""Construit swing1..3.rbxmx et stance.rbxmx (KeyframeSequence) à partir des poses de src/client/Controllers/SwordAnimations.luau,
pour les publier comme animations (Open Cloud). Reprend exactement les calculs du module (p/r, toTransform).
Usage : python tools/epee_rbxmx.py src/client/Controllers/SwordAnimations.luau ../Riftborn-uploads/animations"""
import math, re, sys, os
import numpy as np

src = open(sys.argv[1], encoding='utf-8').read()
out = sys.argv[2]

def Rx(a): c, s = math.cos(a), math.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def Ry(a): c, s = math.cos(a), math.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def Rz(a): c, s = math.cos(a), math.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]])

def pose(x, y, z, rx, ry, rz):
    R = Ry(math.radians(ry)) @ Rx(math.radians(rx)) @ Rz(math.radians(rz))
    return np.array([x, y, z], float), R

JR = {
    'Torso': np.array([[-1,0,0],[0,0,1],[0,1,0]], float),
    'Head': np.array([[-1,0,0],[0,0,1],[0,1,0]], float),
    'Right Arm': np.array([[0,0,1],[0,1,0],[-1,0,0]], float),
    'Right Leg': np.array([[0,0,1],[0,1,0],[-1,0,0]], float),
    'Left Arm': np.array([[0,0,-1],[0,1,0],[1,0,0]], float),
    'Left Leg': np.array([[0,0,-1],[0,1,0],[1,0,0]], float),
}
LIMBS = ['Head', 'Right Arm', 'Left Arm', 'Right Leg', 'Left Leg']
EASE = {'Linear': 0, 'Constant': 1, 'Elastic': 2, 'Cubic': 3, 'Bounce': 4, 'CubicV2': 5}

def transform(part, pos, R):
    J = JR[part]
    return J.T @ pos, J.T @ R @ J

swings_src = src[src.index('local CLIPS'):src.index('SwordAnimations.CLIPS = CLIPS')]
blocks = re.split(r'\n\t\{\n\t\tname = ', swings_src)[1:]
ref = [0]
def item(cls, name, props, children):
    ref[0] += 1
    s = f'<Item class="{cls}" referent="RBX{ref[0]}"><Properties><string name="Name">{name}</string>{props}</Properties>'
    return s + ''.join(children) + '</Item>'
def cf(pos, R):
    vals = list(pos) + list(R.flatten())
    names = ['X','Y','Z','R00','R01','R02','R10','R11','R12','R20','R21','R22']
    return '<CoordinateFrame name="CFrame">' + ''.join(f'<{k}>{v:.6f}</{k}>' for k, v in zip(names, vals)) + '</CoordinateFrame>'
def pose_item(name, pos, R, ease, children=()):
    props = cf(pos, R) + f'<token name="EasingStyle">{ease}</token><token name="EasingDirection">1</token><float name="Weight">1</float>'
    return item('Pose', name, props, children)

os.makedirs(out, exist_ok=True)
for b in blocks:
    name = re.match(r'"(\w+)"', b).group(1)
    keys = re.split(r'\{ time = ', b)[1:]
    kfs = []
    for k in keys:
        t = float(re.match(r'[\d.]+', k).group(0))
        em = re.search(r'ease = "(\w+)"', k)
        ease = EASE[em.group(1)] if em else 0
        poses = {}
        for m in re.finditer(r'(?:\["([\w ]+)"\]|(\w+)) = ([pr])\(([^)]*)\)', k):
            part = m.group(1) or m.group(2)
            nums = [float(v) for v in m.group(4).split(',')]
            if m.group(3) == 'r':
                nums = [0, 0, 0] + nums
            poses[part] = transform(part, *pose(*nums))
        assert set(poses) == set(JR), (name, t, poses.keys())
        if len(kfs) == 1:
            check = poses['Right Arm']
        limbs = [pose_item(l, *poses[l], ease) for l in LIMBS]
        torso = pose_item('Torso', *poses['Torso'], ease, limbs)
        root = pose_item('HumanoidRootPart', np.zeros(3), np.eye(3), ease, [torso])
        kfs.append(item('Keyframe', 'Keyframe', f'<float name="Time">{t}</float>', [root]))
    looped = 'true' if re.search(r'looped = true', b) else 'false'
    priority = 0 if re.search(r'priority = "Idle"', b) else 2  # Idle = 0, Action = 2
    seq = item('KeyframeSequence', name, f'<bool name="Loop">{looped}</bool><token name="Priority">{priority}</token>', kfs)
    xml = '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">' + seq + '</roblox>'
    open(os.path.join(out, name + '.rbxmx'), 'w', encoding='utf-8').write(xml)
    print(name, len(kfs), 'keyframes')
    pos, R = check
    print('  check', [round(v, 4) for v in list(pos) + list(R.flatten())])
