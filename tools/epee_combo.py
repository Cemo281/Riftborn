"""Combo d'épée à 5 coups, animé « à la main » : chaque coup = armer, frapper, accompagner, se reprendre.
Enchaînement et directions repris de la vidéo de référence (combat/epee.mp4).

Les poses sont décrites dans le repère du personnage (avant = -Z, droite = +X, haut = +Y) :
- torse : lacet (> 0 = tourné à gauche), penché (< 0 = vers l'avant), accroupi (studs) ;
- bras droit : direction épaule → main (az, el) ; bras gauche : (az, el) par rapport à l'avant du torse ; épée : direction de la lame (az, el), az 0 = devant, > 0 = à droite.
Les directions sont interpolées image par image le long d'un arc (vrai geste circulaire, pas un raccourci).
Les jambes sont placées ensuite pour que les deux pieds restent au sol.

Usage : python tools/epee_combo.py <sortie poses.json>  puis  python tools/epee_video_clips.py <poses.json> src/client/Controllers/SwordAnimations.luau
"""
import json, sys
import numpy as np
from scipy.spatial.transform import Rotation as Rot

FPS = 30

def eul(rx, ry, rz):  # fromEulerAnglesYXZ en degrés
    return Rot.from_euler('YXZ', [ry, rx, rz], degrees=True).as_matrix()

def to_eul(R):
    ry, rx, rz = Rot.from_matrix(R).as_euler('YXZ', degrees=True)
    return [float(rx), float(ry), float(rz)]

def vec(az, el):
    a, e = np.radians(az), np.radians(el)
    return np.array([np.sin(a) * np.cos(e), np.sin(e), -np.cos(a) * np.cos(e)])

def slerp_vec(u, v, t):
    u = u / np.linalg.norm(u); v = v / np.linalg.norm(v)
    w = np.arccos(np.clip(np.dot(u, v), -1, 1))
    if w < 1e-4: return u
    return (np.sin((1 - t) * w) * u + np.sin(t * w) * v) / np.sin(w)

EASE = {
    'lin': lambda t: t,
    'inout': lambda t: t * t * (3 - 2 * t),
    'in': lambda t: t ** 2.2,            # accélère (frappe)
    'out': lambda t: 1 - (1 - t) ** 2.2,  # freine (accompagnement)
}

# Une clé : image (dans le coup), torse (lacet, penché, côté, accroupi), bras droit (az, el), lame (az, el), bras gauche (az, el)
# 'ease' = courbe pour aller de la clé précédente à celle-ci.
GUARD = dict(torso=(10, -8, 0, -0.15), ra=(25, -65), blade=(-5, -35), la=(-10, -60))
END1 = dict(torso=(45, -22, -5, -0.55), ra=(-58, -40), blade=(-88, -55), la=(25, -40))
END2 = dict(torso=(-50, -10, 5, -0.4), ra=(105, -5), blade=(125, -10), la=(-55, -25))
END3 = dict(torso=(-35, -30, 5, -0.7), ra=(55, -50), blade=(75, -70), la=(35, -40))
END4 = dict(torso=(-5, -35, 0, -0.75), ra=(5, -45), blade=(5, -78), la=(-20, -40))

COUPS = [
    # 1 : taille en diagonale, du haut à droite vers le bas à gauche (images 4-22 de la vidéo)
    [dict(f=0, **GUARD),
     dict(f=7, ease='inout', torso=(-35, 8, 5, -0.1), ra=(70, 65), blade=(150, 35), la=(-40, 0)),
     dict(f=8, ease='lin', torso=(-35, 8, 5, -0.1), ra=(70, 70), blade=(155, 40), la=(-40, 0)),
     dict(f=10, ease='in', torso=(5, -10, 0, -0.3), ra=(15, 25), blade=(-10, 30), la=(-30, -20)),
     dict(f=12, ease='lin', torso=(35, -22, -5, -0.5), ra=(-35, -20), blade=(-55, -35), la=(-10, -35)),
     dict(f=15, ease='out', torso=(50, -25, -5, -0.6), ra=(-60, -40), blade=(-90, -55), la=(30, -40)),
     dict(f=18, ease='inout', **END1)],
    # 2 : revers horizontal, de gauche à droite, bras tendu à la fin (images 22-38)
    [dict(f=0, **END1),
     dict(f=6, ease='inout', torso=(60, -5, 0, -0.3), ra=(-55, 15), blade=(-150, 20), la=(40, -20)),
     dict(f=7, ease='lin', torso=(62, -5, 0, -0.3), ra=(-55, 15), blade=(-155, 20), la=(40, -20)),
     dict(f=9, ease='in', torso=(20, -10, 0, -0.35), ra=(5, 5), blade=(-20, 10), la=(0, -30)),
     dict(f=11, ease='lin', torso=(-30, -12, 0, -0.4), ra=(70, 0), blade=(75, 0), la=(-40, -30)),
     dict(f=14, ease='out', torso=(-55, -12, 5, -0.45), ra=(110, -5), blade=(130, -10), la=(-60, -20)),
     dict(f=16, ease='inout', **END2)],
    # 3 : épée armée derrière la tête puis taille plongeante vers la droite, accroupi (images 38-57)
    [dict(f=0, **END2),
     dict(f=8, ease='inout', torso=(30, 10, -5, -0.1), ra=(-25, 75), blade=(-165, 25), la=(-30, 30)),
     dict(f=9, ease='lin', torso=(32, 12, -5, -0.1), ra=(-25, 78), blade=(-170, 25), la=(-30, 30)),
     dict(f=11, ease='in', torso=(0, -10, 0, -0.35), ra=(10, 35), blade=(10, 45), la=(-10, 0)),
     dict(f=13, ease='lin', torso=(-30, -30, 5, -0.65), ra=(35, -25), blade=(45, -45), la=(20, -30)),
     dict(f=16, ease='out', torso=(-40, -33, 5, -0.75), ra=(60, -50), blade=(80, -70), la=(40, -40)),
     dict(f=19, ease='inout', **END3)],
    # 4 : coup vertical par-dessus la tête, avec un pas (images 57-74)
    [dict(f=0, **END3),
     dict(f=7, ease='inout', torso=(5, 15, 0, -0.05), ra=(5, 88), blade=(180, 35), la=(-10, 75)),
     dict(f=8, ease='lin', torso=(5, 16, 0, -0.05), ra=(5, 88), blade=(180, 40), la=(-10, 75)),
     dict(f=10, ease='in', torso=(0, -5, 0, -0.3), ra=(2, 45), blade=(0, 70), la=(-10, 30)),
     dict(f=12, ease='lin', torso=(0, -30, 0, -0.65), ra=(0, -15), blade=(0, -35), la=(-10, 0)),
     dict(f=15, ease='out', torso=(-5, -38, 0, -0.8), ra=(5, -45), blade=(5, -80), la=(-20, -40)),
     dict(f=17, ease='inout', **END4)],
    # 5 : coup final, grand revers montant de la droite basse vers le haut à gauche, puis retour en garde (images 74-88)
    [dict(f=0, **END4),
     dict(f=4, ease='inout', torso=(-65, -15, 5, -0.45), ra=(115, -25), blade=(160, -30), la=(-60, 0)),
     dict(f=5, ease='lin', torso=(-68, -15, 5, -0.45), ra=(118, -25), blade=(165, -30), la=(-60, 0)),
     dict(f=7, ease='in', torso=(-10, -5, 0, -0.3), ra=(40, 0), blade=(30, 10), la=(-10, -20)),
     dict(f=9, ease='lin', torso=(50, 5, -5, -0.2), ra=(-55, 35), blade=(-80, 45), la=(20, -30)),
     dict(f=11, ease='out', torso=(65, 8, -5, -0.15), ra=(-95, 50), blade=(-125, 55), la=(40, -30)),
     dict(f=14, ease='inout', **GUARD)],
]

# Jambes : pas avant/arrière (degrés) et écart (degrés) de chaque jambe, interpolés comme le reste.
# Pied gauche devant, droit derrière (garde de droitier) ; le pas s'allonge pendant les frappes.
LEGS = {'guard': {'Right Leg': (-12, 6), 'Left Leg': (14, 8)}, 'lunge': {'Right Leg': (-25, 8), 'Left Leg': (28, 10)}}

def lerp(a, b, t): return a + (b - a) * t

def frames_of(coup):
    """une pose par image : torse, bras (directions), lame"""
    out = []
    for k in range(1, len(coup)):
        A, B = coup[k - 1], coup[k]
        e = EASE[B.get('ease', 'lin')]
        n = B['f'] - A['f']
        for i in range(n if k < len(coup) - 1 else n + 1):
            t = e(i / n)
            out.append(dict(
                torso=tuple(lerp(np.array(A['torso']), np.array(B['torso']), t)),
                ra=slerp_vec(vec(*A['ra']), vec(*B['ra']), t),
                blade=slerp_vec(vec(*A['blade']), vec(*B['blade']), t),
                la=slerp_vec(vec(A['la'][0] - A['torso'][0], A['la'][1]), vec(B['la'][0] - B['torso'][0], B['la'][1]), t),
                crouch=lerp(A['torso'][3], B['torso'][3], t)))
    return out

def arm_R(a, b=None):
    """rotation (repère du personnage) d'un bras dirigé vers a, la lame (axe -Z du bras) vers b.
    Dans la main, la lame est perpendiculaire au bras : la lame est gardée telle quelle et c'est
    le bras qui est ramené au plus près de a, perpendiculaire à la lame."""
    a = a / np.linalg.norm(a)
    if b is None:
        b = np.array([0, 0, -1.0]); b = b - np.dot(b, a) * a
        if np.linalg.norm(b) < 1e-3: b = np.array([0, 1.0, 0]) - a[1] * a
    b = b / np.linalg.norm(b)
    a2 = a - np.dot(a, b) * b
    if np.linalg.norm(a2) < 1e-3: a2 = np.cross(b, [0, 1, 0])
    a2 /= np.linalg.norm(a2)
    y = -a2; z = -b; x = np.cross(y, z)
    return np.column_stack([x, y, z])

ARM = {'Right Arm': (np.array([1, .5, 0]), np.array([.5, -.5, 0])), 'Left Arm': (np.array([-1, .5, 0]), np.array([-.5, -.5, 0]))}
PTS = np.array([[a, b, e] for a in (-.4, 0, .4) for b in (-.9, -.45, 0, .45, .9) for e in (-.4, 0, .4)])

def inside(n, R, off=np.zeros(3)):
    """part du volume du bras (repère du torse, décalé de off) à l'intérieur du torse ou de la tête"""
    piv, o = ARM[n]; P = piv + off + R @ o + PTS @ R.T
    torso = (np.abs(P[:, 0]) < 1) & (np.abs(P[:, 1]) < 1) & (np.abs(P[:, 2]) < 0.5)
    head = (np.abs(P[:, 0]) < 0.6) & (P[:, 1] > 1) & (P[:, 1] < 2.2) & (np.abs(P[:, 2]) < 0.6)
    return (torso | head).mean()

def keep_out(n, R):
    """si le bras rentre dans le torse ou la tête, on le décolle vers l'extérieur (sans le tourner :
    la lame garde sa direction), du plus petit décalage qui suffit, 1,2 stud au plus"""
    side = 1 if n == 'Right Arm' else -1
    for d in np.arange(0, 1.21, 0.05):
        off = np.array([side * d, 0, 0])
        if inside(n, R, off) <= 0.2: return R, off
    return R, off

HIP = {'Right Leg': np.array([1, -1, 0.]), 'Left Leg': np.array([-1, -1, 0.])}
OFF = {'Right Leg': np.array([-0.5, -1, 0.]), 'Left Leg': np.array([0.5, -1, 0.])}
GROUND = -3.0

def solve_legs(tp, tR, yaw, legs):
    """pose des jambes (repère du torse) : pas et écart donnés, le torse descend ou la jambe s'écarte pour que les pieds touchent le sol"""
    def leg(n, p, s):
        side = 1 if n == 'Right Leg' else -1
        return tR.T @ eul(0, yaw, 0) @ eul(p, 0, side * s)
    def sole(tp, n, Rl):
        c = tp + tR @ (HIP[n] + Rl @ OFF[n]); return (c + tR @ Rl @ np.array([0, -1, 0.]))[1]
    ks = {n: 0.0 for n in legs}
    def place(n, k):
        p0, s0 = legs[n]; sg = 1 if p0 >= 0 else -1
        p, s = (p0 + sg * 25 * k, s0 + 20 * k) if k >= 0 else (p0 * (1 + k), s0 * (1 + k))
        return leg(n, float(np.clip(p, -45, 45)), float(np.clip(s, 0, 30)))
    tp = tp.copy()
    for _ in range(60):
        gaps = {}
        for n in legs:
            g = lambda k: sole(tp, n, place(n, k)) - GROUND
            if g(-1) > 0: ks[n] = -1; gaps[n] = g(-1); continue
            if g(1) < 0: ks[n] = 1; gaps[n] = g(1); continue
            lo, hi = -1.0, 1.0
            for _ in range(30):
                m = (lo + hi) / 2
                if g(m) < 0: lo = m
                else: hi = m
            ks[n] = hi; gaps[n] = 0.0
        if all(abs(v) < 0.02 for v in gaps.values()): break
        dn, up = max(gaps.values()), min(gaps.values())
        tp[1] -= dn if dn > 0.02 else up
    return tp, {n: place(n, ks[n]) for n in legs}

def build():
    frames = []
    for ci, coup in enumerate(COUPS):
        fs = frames_of(coup)
        if ci < len(COUPS) - 1: fs = fs[:-1]  # la dernière image d'un coup = la première du suivant
        frames += fs
    out = []
    n = len(frames)
    for i, F in enumerate(frames):
        yaw, pitch, roll, crouch = F['torso']
        tR = eul(0, yaw, 0) @ eul(pitch, 0, roll)
        tp = np.array([0, crouch, 0.0])
        # pas : plus long quand le torse est bas (frappe)
        w = float(np.clip(-crouch / 0.7, 0, 1))
        legs = {nm: tuple(lerp(np.array(LEGS['guard'][nm]), np.array(LEGS['lunge'][nm]), w)) for nm in LEGS['guard']}
        tp, L = solve_legs(tp, tR, yaw, legs)
        ra, ra_off = keep_out('Right Arm', tR.T @ arm_R(F['ra'], F['blade']))
        la, la_off = keep_out('Left Arm', tR.T @ arm_R(F['la'], vec(0, -30)))
        head = [0, 0, 0, float(-pitch * 0.5), float(-yaw * 0.75), 0]
        out.append({'Torso': [*map(float, tp), *to_eul(tR)], 'Head': head,
                    'Right Arm': [*map(float, ra_off), *to_eul(ra)], 'Left Arm': [*map(float, la_off), *to_eul(la)],
                    'Right Leg': [0, 0, 0, *to_eul(L['Right Leg'])], 'Left Leg': [0, 0, 0, *to_eul(L['Left Leg'])]})
    return out

if __name__ == '__main__':
    frames = build()
    # découpage : début de chaque coup dans la liste des images
    starts, s = [], 0
    for ci, coup in enumerate(COUPS):
        starts.append(s); s += coup[-1]['f']
    # traînée : de la fin de l'armé à la fin de l'accompagnement
    trail = []
    for st, coup in zip(starts, COUPS):
        hit = [k for k in coup if k.get('ease') == 'in'][0]['f']
        follow = [k for k in coup if k.get('ease') == 'out'][0]['f']
        trail.append([st + hit - 2, st + follow])
    json.dump({'frames': frames, 'trail': trail, 'swings': [[a, a + c[-1]['f']] for a, c in zip(starts, COUPS)]},
              open(sys.argv[1], 'w'), indent=0)
    print(len(frames), 'images ; coups :', [[a, a + c[-1]['f']] for a, c in zip(starts, COUPS)])
