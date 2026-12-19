"""Convertit une animation R6 (.rbxmx, KeyframeSequence) en animation R15 « style R6 ».

- Bras d'un seul bloc (coudes et poignets droits), comme en R6.
- Torse : la rotation du Torso R6 passe sur LowerTorso (Root) ; Waist reste droit. Le R6 tourne
  le torse autour du centre de la HumanoidRootPart, le R15 autour des hanches (1 stud plus bas) :
  le décalage est corrigé pour garder le même point fixe (indispensable pour la roulade).
- Jambes : rotation de la hanche R6, plus une flexion du genou quand la jambe revient vers
  l'avant (phase de balancier), et la cheville qui compense à moitié.
- Toutes les articulations R15 ont une pose (même droite) : l'animation de base de Roblox
  ne vient pas plier un coude en dessous.

Articulations R15 de Roblox : pièces sans rotation propre (attachments en identité), donc
la pose R15 d'un membre = sa rotation dans le repère de la pièce parente.

Usage : python tools/r6_vers_r15.py <entree.rbxmx> <sortie.rbxmx> [--genou 20] [--base 4] [--monter 0]
Réglages utilisés (2026-12-19) : marche --genou 15 ; course --genou 25 ; coups d'épée et garde
--genou 0 --base 4 ; roulade --genou 0 --base 0 --monter 0.5.
"""
import argparse
import math
import xml.etree.ElementTree as ET

KEYS = ['X', 'Y', 'Z', 'R00', 'R01', 'R02', 'R10', 'R11', 'R12', 'R20', 'R21', 'R22']

# Rotation des C0 des joints R6 de Roblox (C1 a la même rotation).
R_ROOT = [[-1, 0, 0], [0, 0, 1], [0, 1, 0]]  # RootJoint et Neck
R_RIGHT = [[0, 0, 1], [0, 1, 0], [-1, 0, 0]]  # Right Shoulder, Right Hip
R_LEFT = [[0, 0, -1], [0, 1, 0], [1, 0, 0]]  # Left Shoulder, Left Hip
R6_JOINT = {'Torso': R_ROOT, 'Head': R_ROOT, 'Right Arm': R_RIGHT, 'Right Leg': R_RIGHT,
            'Left Arm': R_LEFT, 'Left Leg': R_LEFT}


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def tr(a):
    return [[a[j][i] for j in range(3)] for i in range(3)]


def apply(a, v):
    return [sum(a[i][k] * v[k] for k in range(3)) for i in range(3)]


def rot_x(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[1, 0, 0], [0, c, -s], [0, s, c]]


IDENT = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


def read_cf(pose):
    cf = pose.find("Properties/CoordinateFrame[@name='CFrame']")
    v = {k: float(cf.find(k).text) for k in KEYS}
    return [v['X'], v['Y'], v['Z']], [[v['R00'], v['R01'], v['R02']], [v['R10'], v['R11'], v['R12']], [v['R20'], v['R21'], v['R22']]]


def name_of(item):
    return item.find("Properties/string[@name='Name']").text


def read_r6(path):
    root = ET.parse(path).getroot()
    seq = root.find("Item[@class='KeyframeSequence']")
    loop = seq.find("Properties/bool[@name='Loop']").text == 'true'
    prio = seq.find("Properties/token[@name='Priority']")
    frames = []
    for kf in seq.findall("Item[@class='Keyframe']"):
        t = float(kf.find("Properties/float[@name='Time']").text)
        poses = {}
        for p in kf.iter('Item'):
            if p.get('class') == 'Pose':
                poses[name_of(p)] = read_cf(p)
        frames.append((t, poses))
    frames.sort(key=lambda f: f[0])
    return name_of(seq), loop, (prio.text if prio is not None else '1'), frames


def delta(name, poses):
    """Rotation et décalage du membre dans le repère de sa pièce parente (sans rotation propre)."""
    if name not in poses:
        return [0, 0, 0], IDENT
    pos, rot = poses[name]
    c = R6_JOINT[name]
    return apply(c, pos), mul(mul(c, rot), tr(c))


def pitch(rot):
    """Angle de la jambe vers l'avant (degrés) : où pointe le bas de la jambe."""
    d = apply(rot, [0, -1, 0])
    return math.degrees(math.atan2(-d[2], -d[1]))


def knee_curve(frames, leg, amount, base):
    n = len(frames)
    cyc = n - 1 if n > 2 and abs(frames[-1][0] - frames[0][0]) > 0 else n  # dernière image = première
    angles = [pitch(delta(leg, f[1])[1]) for f in frames]
    times = [f[0] for f in frames]
    vel = []
    for i in range(n):
        a, b = (i - 1) % cyc, (i + 1) % cyc
        dt = (times[b] - times[a]) % (times[-1] or 1) or 1e-3
        vel.append((angles[b] - angles[a]) / dt)
    vmax = max(max(vel), 1e-3)
    raw = [base + amount * max(0.0, v / vmax) ** 0.8 for v in vel]
    # lissage léger (moyenne sur 3 images, en boucle)
    return [(raw[(i - 1) % cyc] + 2 * raw[i % cyc] + raw[(i + 1) % cyc]) / 4 for i in range(n)]


ref = [0]


def pose_xml(name, pos, rot, children=''):
    ref[0] += 1
    cf = ''.join(f'<{k}>{v:.6f}</{k}>' for k, v in zip(KEYS, pos + [x for row in rot for x in row]))
    return (f'<Item class="Pose" referent="RBX{ref[0]}"><Properties><string name="Name">{name}</string>'
            f'<CoordinateFrame name="CFrame">{cf}</CoordinateFrame><token name="EasingStyle">0</token>'
            f'<token name="EasingDirection">0</token><float name="Weight">1</float></Properties>{children}</Item>')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('entree')
    ap.add_argument('sortie')
    ap.add_argument('--genou', type=float, default=20, help='flexion max du genou en balancier (degrés)')
    ap.add_argument('--base', type=float, default=4, help='flexion permanente du genou (degrés)')
    ap.add_argument('--nom', default=None)
    ap.add_argument('--monter', type=float, default=0, help='monte tout le corps de N studs (membres R15 plus longs : roulade)')
    a = ap.parse_args()

    name, loop, prio, frames = read_r6(a.entree)
    knees = {leg: knee_curve(frames, leg, a.genou, a.base) for leg in ('Right Leg', 'Left Leg')}
    zero = [0, 0, 0]
    kfs = ''
    for i, (t, poses) in enumerate(frames):
        tp, trot = delta('Torso', poses)
        # Point fixe : centre de la racine (0,0,0), soit 1 stud au-dessus du pivot Root du R15.
        up = apply(trot, [0, 1, 0])
        tp = [tp[0] - up[0], tp[1] + 1 - up[1] + a.monter, tp[2] - up[2]]
        hp, hrot = delta('Head', poses)
        arms = ''
        for side, r6 in (('Right', 'Right Arm'), ('Left', 'Left Arm')):
            p, r = delta(r6, poses)
            arms += pose_xml(f'{side}UpperArm', p, r, pose_xml(f'{side}LowerArm', zero, IDENT, pose_xml(f'{side}Hand', zero, IDENT)))
        legs = ''
        for side, r6 in (('Right', 'Right Leg'), ('Left', 'Left Leg')):
            p, r = delta(r6, poses)
            k = knees[r6][i]
            legs += pose_xml(f'{side}UpperLeg', p, r,
                             pose_xml(f'{side}LowerLeg', zero, rot_x(-k), pose_xml(f'{side}Foot', zero, rot_x(k * 0.5))))
        upper = pose_xml('UpperTorso', zero, IDENT, pose_xml('Head', hp, hrot) + arms)
        lower = pose_xml('LowerTorso', tp, trot, upper + legs)
        ref[0] += 1
        kfs += (f'<Item class="Keyframe" referent="RBX{ref[0]}"><Properties><string name="Name">Keyframe</string>'
                f'<float name="Time">{t:.6f}</float></Properties>{pose_xml("HumanoidRootPart", zero, IDENT, lower)}</Item>')
    out = (f'<roblox version="4"><Item class="KeyframeSequence" referent="RBX0"><Properties>'
           f'<string name="Name">{a.nom or name + "_R15"}</string><bool name="Loop">{"true" if loop else "false"}</bool>'
           f'<token name="Priority">{prio}</token></Properties>{kfs}</Item></roblox>')
    with open(a.sortie, 'w', encoding='utf-8') as f:
        f.write(out)
    print(f'{a.sortie} : {len(frames)} images, genou max {max(max(v) for v in knees.values()):.1f}°')


if __name__ == '__main__':
    main()
