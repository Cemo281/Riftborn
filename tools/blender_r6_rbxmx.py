"""Convertit une animation R6 faite dans Blender en KeyframeSequence (.rbxmx) à publier par Open Cloud.

Entrée : un JSON exporté de Blender (une matrice monde par pièce R6 et par image, plus la pose de repos) :
  {"fps": 60, "rest": {pièce: 4x4}, "frames": {"0": {pièce: 4x4}, ...}}
  pièces : HumanoidRootPart, Torso, Head, Left Arm, Right Arm, Left Leg, Right Leg
  (les os de InternalArmature du rig du projet, blender/rig_r6.blend, matrice = armature.matrix_world @ pose_bone.matrix).
Ce JSON s'écrit dans Blender avec exporter_poses() de tools/blender_r6.py. Toute animation part d'une copie
de ce rig (tools/nouveau_blend.ps1) : échelle R6 (1 unité = 1 stud), personnage tourné vers +Y.

Pour chaque image : mouvement de chaque pièce depuis le repos (Blender), converti en axes Roblox
(Blender X, Y, Z -> Roblox X, -Z, Y), appliqué à la pièce R6 standard, puis Transform du Motor6D :
  T = C0^-1 * Part0^-1 * Part1 * C1.
Contrôle : au repos, chaque Transform doit valoir l'identité.

Usage : python tools/blender_r6_rbxmx.py <poses.json> <dossier de sortie> <nom> [--loop] [--priority N]
  priority : 0 Idle, 1 Movement, 2 Action, 3 Action2, 4 Action3, 5 Action4 (défaut 1).
"""
import json, os, sys
import numpy as np

src, out, name = sys.argv[1], sys.argv[2], sys.argv[3]
loop = '--loop' in sys.argv
priority = int(sys.argv[sys.argv.index('--priority') + 1]) if '--priority' in sys.argv else 1
data = json.load(open(src, encoding='utf-8'))
fps = data['fps']

def cfr(x, y, z, *r):  # CFrame.new(x, y, z, R00..R22)
    m = np.eye(4); m[:3, 3] = (x, y, z); m[:3, :3] = np.array(r, float).reshape(3, 3); return m
def tr(x, y, z):
    m = np.eye(4); m[:3, 3] = (x, y, z); return m

# Pièces R6 au repos et joints (C0, C1) du R6 standard de Roblox.
REST = {'HumanoidRootPart': tr(0, 3, 0), 'Torso': tr(0, 3, 0), 'Head': tr(0, 4.5, 0),
        'Right Arm': tr(1.5, 3, 0), 'Left Arm': tr(-1.5, 3, 0), 'Right Leg': tr(0.5, 1, 0), 'Left Leg': tr(-0.5, 1, 0)}
RT = (-1, 0, 0, 0, 0, 1, 0, 1, 0)
RS = (0, 0, 1, 0, 1, 0, -1, 0, 0)
LS = (0, 0, -1, 0, 1, 0, 1, 0, 0)
JOINTS = {  # pièce : (parent, C0, C1)
    'Torso': ('HumanoidRootPart', cfr(0, 0, 0, *RT), cfr(0, 0, 0, *RT)),
    'Head': ('Torso', cfr(0, 1, 0, *RT), cfr(0, -0.5, 0, *RT)),
    'Right Arm': ('Torso', cfr(1, 0.5, 0, *RS), cfr(-0.5, 0.5, 0, *RS)),
    'Left Arm': ('Torso', cfr(-1, 0.5, 0, *LS), cfr(0.5, 0.5, 0, *LS)),
    'Right Leg': ('Torso', cfr(1, -1, 0, *RS), cfr(0.5, 1, 0, *RS)),
    'Left Leg': ('Torso', cfr(-1, -1, 0, *LS), cfr(-0.5, 1, 0, *LS)),
}
A = np.eye(4); A[:3, :3] = [[1, 0, 0], [0, 0, 1], [0, -1, 0]]  # Blender -> Roblox
Ai = np.linalg.inv(A)
inv = np.linalg.inv

def parts_rbx(frame):
    res = {}
    for p, rest in REST.items():
        D = np.array(frame[p]) @ inv(np.array(data['rest'][p]))  # mouvement depuis le repos (Blender)
        res[p] = (A @ D @ Ai) @ rest
    return res

def transforms(frame):
    P = parts_rbx(frame)
    return {p: inv(c0) @ inv(P[par]) @ P[p] @ c1 for p, (par, c0, c1) in JOINTS.items()}

# Contrôle : la pose de repos donne l'identité partout.
err = max(np.abs(T - np.eye(4)).max() for T in transforms(data['rest']).values())
assert err < 1e-4, f'repos != identité ({err})'

ref = [0]
def item(cls, nm, props, children=()):
    ref[0] += 1
    s = f'<Item class="{cls}" referent="RBX{ref[0]}"><Properties><string name="Name">{nm}</string>{props}</Properties>'
    return s + ''.join(children) + '</Item>'
def cf(m):
    keys = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']
    vals = list(m[:3, 3]) + list(m[:3, :3].flatten())
    return '<CoordinateFrame name="CFrame">' + ''.join(f'<{k}>{v:.6f}</{k}>' for k, v in zip(keys, vals)) + '</CoordinateFrame>'
def pose(nm, m, children=()):
    props = cf(m) + '<token name="EasingStyle">0</token><token name="EasingDirection">1</token><float name="Weight">1</float>'
    return item('Pose', nm, props, children)

kfs = []
frames = sorted(data['frames'], key=int)
f0 = int(frames[0])
for f in frames:
    T = transforms(data['frames'][f])
    limbs = [pose(p, T[p]) for p in ('Head', 'Right Arm', 'Left Arm', 'Right Leg', 'Left Leg')]
    root = pose('HumanoidRootPart', np.eye(4), [pose('Torso', T['Torso'], limbs)])
    kfs.append(item('Keyframe', 'Keyframe', f'<float name="Time">{(int(f) - f0) / fps:.6f}</float>', [root]))
seq = item('KeyframeSequence', name,
           f'<bool name="Loop">{"true" if loop else "false"}</bool><token name="Priority">{priority}</token>', kfs)
os.makedirs(out, exist_ok=True)
path = os.path.join(out, name + '.rbxmx')
open(path, 'w', encoding='utf-8').write('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">' + seq + '</roblox>')
print(path, len(kfs), 'keyframes,', f'{(int(frames[-1]) - f0) / fps:.3f} s, repos ok (écart {err:.1e})')
