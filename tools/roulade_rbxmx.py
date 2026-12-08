"""Construit roll.rbxmx (KeyframeSequence de la roulade, T2b.12) pour la publier par Open Cloud.

Entrée : les poses en chiffres données par RollAnimation.export() dans Studio (JSON, une ligne par pose :
t, lean, bob, forward, head, armR, armL, armIn, legR, legL). Les formules ci-dessous sont celles de
jointsOf / limbCFrame dans src/client/Controllers/RollAnimation.luau : les garder identiques.
Après publication, comparer dans Studio l'animation publiée à RollAnimation.build().

Usage : python tools/roulade_rbxmx.py <poses.json> <dossier de sortie>
"""
import json, math, os, sys
import numpy as np

rows = json.load(open(sys.argv[1], encoding='utf-8'))
out = sys.argv[2]

def Rx(a): c, s = math.cos(a), math.sin(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def Ry(a): c, s = math.cos(a), math.sin(a); return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
def Rz(a): c, s = math.cos(a), math.sin(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
r = math.radians

def limb(swing, inward, right):
    side = 1 if right else -1
    # CFrame.Angles(0, side*in, 0) * CFrame.Angles(in, 0, side*swing) ; Angles(x, y, z) = Rx Ry Rz
    return np.zeros(3), Ry(r(side * inward)) @ Rx(r(inward)) @ Rz(r(side * swing))

def joints(t, lean, bob, forward, head, armR, armL, armIn, legR, legL):
    return {
        'Torso': (np.array([0, -forward, bob], float), Rx(r(lean))),
        'Head': (np.zeros(3), Rx(r(-head))),
        'Right Arm': limb(armR, armIn, True), 'Left Arm': limb(armL, armIn, False),
        'Right Leg': limb(legR, 0, True), 'Left Leg': limb(legL, 0, False),
    }

LIMBS = ['Head', 'Right Arm', 'Left Arm', 'Right Leg', 'Left Leg']
ref = [0]
def item(cls, name, props, children=()):
    ref[0] += 1
    s = f'<Item class="{cls}" referent="RBX{ref[0]}"><Properties><string name="Name">{name}</string>{props}</Properties>'
    return s + ''.join(children) + '</Item>'
def cf(pos, R):
    names = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
    vals = list(pos) + list(R.flatten())
    return '<CoordinateFrame name="CFrame">' + ''.join(f'<{k}>{v:.6f}</{k}>' for k, v in zip(names, vals)) + '</CoordinateFrame>'
def pose(name, pos, R, children=()):
    # EasingStyle 0 = Linear, EasingDirection 1 = Out (valeurs par défaut des poses du module)
    props = cf(pos, R) + '<token name="EasingStyle">0</token><token name="EasingDirection">1</token><float name="Weight">1</float>'
    return item('Pose', name, props, children)

kfs = []
for row in rows:
    j = joints(*row)
    torso = pose('Torso', *j['Torso'], [pose(l, *j[l]) for l in LIMBS])
    root = pose('HumanoidRootPart', np.zeros(3), np.eye(3), [torso])
    kfs.append(item('Keyframe', 'Keyframe', f'<float name="Time">{row[0]}</float>', [root]))
# Priority 5 = Action4
seq = item('KeyframeSequence', 'Riftborn_roll', '<bool name="Loop">false</bool><token name="Priority">5</token>', kfs)
os.makedirs(out, exist_ok=True)
path = os.path.join(out, 'roll.rbxmx')
open(path, 'w', encoding='utf-8').write('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">' + seq + '</roblox>')
print(path, len(kfs), 'keyframes')
