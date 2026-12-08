"""Combo d'épée (4 coups) : 1 diagonale descendante, 2 arc horizontal, 3 tranche montante,
4 coup final vertical abattu vers le sol.
Coup 1 : tranche en diagonale du bras droit.
Garde de 3/4 → le bras se lève, l'épée verticale (manche vers le sol) → tranche en diagonale du haut à droite
vers le bas à gauche ; le torse tourne avec le coup, la tête suit le torse, le bras gauche part derrière le dos.
Les bras peuvent se décoller un peu du torse (décalage de l'épaule) pour donner du mouvement.

La lame d'une épée R6 est perpendiculaire au bras : on décrit la direction de la LAME (az, el) et la direction
souhaitée du bras ; le bras est ramené perpendiculaire à la lame (tools/epee_combo.py:arm_R).
az 0 = devant, > 0 = à droite ; el > 0 = vers le haut. Torse : lacet > 0 = tourné vers la gauche.
Courbes continues (PCHIP) : la vitesse vient seulement de l'écart entre les clés.

Usage : python tools/epee_coup.py <poses.json>  puis  python tools/epee_video_clips.py <poses.json> src/client/Controllers/SwordAnimations.luau
"""
import json, sys
import numpy as np
from scipy.interpolate import PchipInterpolator
from epee_combo import eul, to_eul, vec, arm_R

# image, torse (lacet, penché, hauteur), bras droit (az, el), lame (az, el), décalage épaule droite (x, y, z),
# bras gauche (az, el, repère du torse), décalage épaule gauche
KEYS = [
    # garde (img_0001) : torse droit de 3/4, bras gauche pendant, épée basse lame vers l'avant et le sol, jambe gauche en arrière
    (0, (-20, 0, 0.0), (35, -45), (25, 50), (0, 0, 0), (-15, -82), (-0.05, 0, 0)),
    # le bras se lève sur le côté droit, l'épée se redresse, manche vers le sol
    (5, (-40, 2, 0.0), (70, 35), (120, 65), (0.1, 0.1, 0.05), (-30, -25), (0, 0, 0)),
    # armé : main au-dessus de l'épaule, épée haute penchée en arrière ; bras gauche devant pour l'équilibre
    (8, (-45, 5, 0.0), (70, 55), (160, 55), (0.15, 0.2, 0.1), (-35, -5),  (-0.1, 0, -0.1)),
    (10, (-46, 5, 0.0), (70, 57), (165, 55), (0.15, 0.2, 0.1), (-35, -3),  (-0.1, 0, -0.1)),
    # la frappe part : l'épée passe par-dessus, vers l'avant
    (12, (-15, -2, -0.03), (35, 40), (25, 60), (0.15, 0.15, -0.15), (-45, -35), (-0.1, 0, 0)),
    # la lame tranche devant, en diagonale vers le bas à gauche ; le bras se décolle vers l'avant
    (14, (20, -8, -0.08), (5, -5), (-35, -30), (0.05, 0, -0.3), (-90, -70), (-0.12, 0, 0)),
    # fin de la tranche : en bas à gauche ; le bras gauche, resté le long du corps, passe derrière le dos par l'extérieur
    (16, (40, -12, -0.12), (-45, -35), (-90, -45), (-0.1, -0.05, -0.25), (-150, -55), (-0.15, 0, 0.1)),
    # accompagnement : la lame continue et ralentit
    (19, (47, -13, -0.13), (-58, -42), (-112, -50), (-0.15, -0.05, -0.2), (-160, -50), (-0.15, 0, 0.15)),
    (21, (46, -12, -0.12), (-56, -43), (-110, -50), (-0.12, -0.05, -0.18), (-158, -50), (-0.15, 0, 0.15)),
    # retour : la lame se redresse d'abord (pointe vers le haut), puis l'épée revient devant
    (24, (25, -9, -0.07), (-30, -35), (-60, 35), (0, 0, -0.15), (-120, -62), (-0.12, 0, 0.1)),
    (26, (-5, -6, -0.03), (10, -40), (0, 55), (0, 0, -0.1), (-50, -62), (-0.05, 0, 0)),
    (29, (-20, 0, 0.0), (35, -45), (25, 50), (0, 0, 0), (-15, -82), (-0.05, 0, 0)),
]
N = KEYS[-1][0]

# --- Bras droit : un vrai balayage ---------------------------------------------------------------------
# Le bras tourne autour d'un seul axe fixe (repère du torse) : il passe du haut à droite au bas à gauche
# sans se tordre sur lui-même, et la lame reste dans l'axe du balayage (elle tranche sur toute sa longueur,
# elle ne pique pas). A0 = bras armé, A1 = bras en fin de tranche (repère du torse, az, el).
from scipy.spatial.transform import Rotation as Rot, RotationSpline
A0, A1, FOLLOW = vec(65, 55), vec(-25, -25), 1.12
AXIS = np.cross(A0, A1); AXIS /= np.linalg.norm(AXIS)
THETA = np.arccos(np.clip(np.dot(A0, A1), -1, 1))
R_UP0 = arm_R(A0, AXIS if AXIS[1] > 0 else -AXIS)          # lame dans l'axe du balayage, vers le haut
# en armant, le bras tourne sur lui-même vers l'extérieur : la lame pointe vers l'extérieur (à droite, vers le haut).
# Pendant le balayage elle n'est plus dans l'axe : sa pointe décrit un arc de cercle.
def roll(R, a): return Rot.from_rotvec(A0 * np.radians(a)).as_matrix() @ R
ROLL = 120  # légèrement vers l'extérieur (degrés)
R_UP = roll(R_UP0, ROLL)
def swing(k): return Rot.from_rotvec(AXIS * THETA * k).as_matrix() @ R_UP
R_GUARD = arm_R(vec(165, -65), vec(0, -25))  # garde basse (img_0001) : bras le long du corps, lame devant vers le sol
ARM_KEYS = [(0, R_GUARD), (5, Rot.from_matrix(R_GUARD).inv().__mul__(Rot.from_matrix(R_UP)).__pow__(0.6).as_matrix()),
            (8, R_UP), (10, swing(0.02)), (12, swing(0.3)), (14, swing(0.75)), (16, swing(1.0)),
            (19, swing(FOLLOW)), (21, swing(FOLLOW + 0.01)), (29, R_GUARD)]
ARM_KEYS[1] = (5, roll(R_UP0, ROLL * 0.3))
ARM_SPLINE = RotationSpline([k for k, _ in ARM_KEYS], Rot.from_matrix(np.array([m for _, m in ARM_KEYS])))

# --- Énergie du combo (version « plus énervée ») -------------------------------------------------------
# Les arcs ne changent pas ; on change le rythme et le corps :
# - RETIME : chaque coup est re-découpé (image d'origine -> nouvelle image). Armé tenu plus longtemps,
#   tranche plus sèche (4 images au lieu de 6), pose d'impact tenue.
# - CROUCH / LEAN : le corps descend et se penche plus.
# - Jambes en fente : écartées juste assez pour que les pieds restent au sol quand le corps descend.
CROUCH = 1.6
LEAN = 1.25
HEAD_FOLLOW, HEAD_DOWN = 0.6, 6   # la tête compense le buste penché (regard vers l'adversaire), menton un peu baissé

def remap(x, table):
    """image d'origine -> nouvelle image (linéaire par morceaux entre les points de table)."""
    if table is None: return x
    a, b = zip(*sorted(table.items()))
    return float(np.interp(x, a, b))

def make(keys, arm_keys, n, tilt=None, retime=None):
    """une pose par image, de 0 à n : torse, bras gauche et décalages interpolés depuis keys (PCHIP),
    bras droit depuis arm_keys (rotations, RotationSpline). tilt = image où le bras penche de 5° vers la tête.
    retime = {image d'origine: nouvelle image} ; les images clés sont déplacées, n aussi."""
    keys = [(remap(k[0], retime),) + tuple(k[1:]) for k in keys]
    arm_keys = [(remap(k, retime), m) for k, m in arm_keys]
    n = int(round(remap(n, retime)))
    if tilt is not None: tilt = remap(tilt, retime)
    T = [k[0] for k in keys]
    def curve(vals): return PchipInterpolator(T, np.array(vals, float), axis=0)(np.arange(n + 1))
    torso = curve([(k[1][0], k[1][1] * LEAN, k[1][2] * CROUCH) for k in keys]); roff = curve([k[4] for k in keys])
    la = curve([vec(*k[5]) for k in keys]); loff = curve([k[6] for k in keys])
    spline = RotationSpline([k for k, _ in arm_keys], Rot.from_matrix(np.array([m for _, m in arm_keys])))
    out = []
    for i in range(n + 1):
        yaw, pitch, dy = torso[i]
        tR = eul(0, yaw, 0) @ eul(pitch, 0, 0)
        R = spline([min(i, arm_keys[-1][0])]).as_matrix()[0]  # repère du torse
        w = float(np.clip(1 - abs(i - tilt) / 4, 0, 1)) if tilt is not None else 0.0
        if w > 0:  # pendant la frappe, le bras qui tient l'épée penche de 5° vers la tête
            a = -R[:, 1]; h = np.array([-1.0, 1.0, 0]) / np.sqrt(2)
            ax = np.cross(a, h); ax /= np.linalg.norm(ax)
            R = Rot.from_rotvec(ax * np.radians(5 * w)).as_matrix() @ R
        lv = la[i] / np.linalg.norm(la[i])
        Lr = arm_R(lv, np.cross(lv, [0, 1, 0]) if abs(lv[1]) < 0.95 else np.array([0, 0, -1.0]))
        # jambes (à reprendre plus tard) : appui fixe, elles suivent un peu la rotation du torse
        # fente : jambes écartées de ±a pour que les pieds restent au sol quand le corps descend de dy
        a = float(np.degrees(np.arccos(np.clip(1 + min(dy, 0) / 2, -1, 1))))
        stance = (('Right Leg', max(6, a), 3), ('Left Leg', -max(16, a), -7))
        legs = {nm: tR.T @ eul(0, -20 + (yaw + 20) * 0.3, 0) @ eul(pp, 0, r) for nm, pp, r in stance}
        out.append({'Torso': [0.0, float(dy), 0.0, *to_eul(tR)],
                    'Head': [0, 0, 0, float(-pitch * HEAD_FOLLOW - HEAD_DOWN * min(1, abs(pitch) / 10)), 0.0, 0],
                    'Right Arm': [*map(float, roff[i]), *to_eul(R)], 'Left Arm': [*map(float, loff[i]), *to_eul(Lr)],
                    'Right Leg': [0, 0, 0, *to_eul(legs['Right Leg'])], 'Left Leg': [0, 0, 0, *to_eul(legs['Left Leg'])]})
    return out

HOLD = 6  # images tenues sur la pose finale de chaque coup (le coup suivant part de là)

# Coup 1 : on s'arrête sur la pose finale (sabre en bas à gauche) ; le retour en garde se fait en fondu
# quand le joueur n'enchaîne pas.
END1 = 21
K1 = [k for k in KEYS if k[0] <= END1]
A1K = [k for k in ARM_KEYS if k[0] <= END1]
R1 = {0: 0, 5: 4, 8: 7, 10: 11, 12: 12.3, 14: 13.6, 16: 15, 19: 19, 21: 22}
coup1 = make(K1, A1K, END1, tilt=14, retime=R1)
coup1 += [coup1[-1]] * HOLD

# Coup 2 : depuis la pose finale du coup 1, le sabre remonte en se mettant à plat (parallèle au sol),
# puis arc horizontal de gauche à droite ; le torse tourne de la gauche vers la droite.
# Le bras balaie autour de l'axe vertical du torse, sans se tordre : la lame reste à plat tout le long.
R_END1 = A1K[-1][1]
R_FLAT = arm_R(vec(-30, 10), vec(-120, 0))  # armé devant l'épaule gauche, épée à hauteur d'épaule, à plat, pointe vers l'arrière
SWEEP2 = np.radians(110)                    # bras de -30° à +85° (repère du torse) ; la lame reste à plat
def flat(k): return Rot.from_rotvec(np.array([0, -1.0, 0]) * SWEEP2 * k).as_matrix() @ R_FLAT
L1 = K1[-1]
# grands mouvements : le torse s'enroule loin à gauche en se redressant, puis se déroule loin à droite
# en plongeant vers l'avant ; le bras gauche part en contrepoids, toujours par l'extérieur
K2 = [
    # image, torse (lacet, penché, hauteur), (inutilisé), (inutilisé), décalage épaule droite, bras gauche, décalage épaule gauche
    (0,  L1[1],              (0, 0), (0, 0), L1[4],              L1[5],       L1[6]),
    (6,  (85, 6, -0.02),     (0, 0), (0, 0), (0, 0.15, -0.35),   (-75, -20),  (-0.15, 0, -0.05)),
    (8,  (88, 7, -0.02),     (0, 0), (0, 0), (0, 0.15, -0.35),   (-72, -18),  (-0.15, 0, -0.05)),
    (10, (50, -4, -0.1),     (0, 0), (0, 0), (0.05, 0.1, -0.3),  (-95, -40),  (-0.15, 0, 0)),
    (12, (0, -14, -0.2),     (0, 0), (0, 0), (0.1, 0.05, -0.3),  (-125, -45), (-0.18, 0, 0.05)),
    (14, (-40, -18, -0.25),  (0, 0), (0, 0), (0.2, 0, -0.2),     (-150, -40), (-0.2, 0, 0.12)),
    (18, (-55, -20, -0.27),  (0, 0), (0, 0), (0.22, 0, -0.12),   (-160, -38), (-0.2, 0, 0.15)),
    (20, (-54, -19, -0.26),  (0, 0), (0, 0), (0.2, 0, -0.12),    (-158, -38), (-0.2, 0, 0.15)),
]
# remontée : la lame se met à plat en passant par devant, puis par la gauche
A2K = [(0, R_END1), (2, arm_R(vec(-35, -35), vec(-20, -5))), (4, arm_R(vec(-40, -5), vec(-80, 0))),
       (6, flat(-0.02)), (8, flat(0)), (10, flat(0.25)), (12, flat(0.6)), (14, flat(0.9)),
       (18, flat(1.05)), (20, flat(1.06))]
R2 = {0: 0, 6: 6, 8: 9, 10: 10.3, 12: 11.6, 14: 13, 18: 17, 20: 21}
coup2 = make(K2, A2K, 20, retime=R2)
coup2 += [coup2[-1]] * HOLD

# --- Coups 3 et 4 : même méthode, balayage autour d'un seul axe fixe -------------------------------------
# La lame reste dans le plan du balayage et traîne derrière la main (comme au coup 2) : sa pointe décrit
# un grand arc. A0 = bras armé, A1 = bras en fin de tranche (repère du torse, az, el).
def plane(a0, a1, roll=0):
    A0, A1 = vec(*a0), vec(*a1)
    ax = np.cross(A0, A1); ax /= np.linalg.norm(ax)
    th = np.arccos(np.clip(np.dot(A0, A1), -1, 1))
    R0 = arm_R(A0, -np.cross(ax, A0))  # lame à l'opposé du mouvement : elle traîne
    # roll : la lame tourne autour du bras (degrés), fixe pendant tout le coup ; la pointe dessine un arc plus grand
    R0 = Rot.from_rotvec(A0 * np.radians(roll)).as_matrix() @ R0
    return lambda k: Rot.from_rotvec(ax * th * k).as_matrix() @ R0

def between(Ra, Rb, t):
    r = Rot.from_matrix(np.array([Ra, Rb]))
    return (r[0] * (r[0].inv() * r[1]) ** t).as_matrix()

# Coup 3 : tranche montante, du bas à droite (derrière) vers le haut à gauche ; le torse se déroule
# de la droite vers la gauche en se redressant, le bras gauche part en arrière.
L2, R_END2 = K2[-1], A2K[-1][1]
up3 = plane((40, -50), (-50, 45), roll=-45)  # pointe : de la taille (devant à droite) jusqu'au-dessus de la tête ; passe devant le corps (bras à l'horizontale devant à mi-course)
K3 = [
    (0,  L2[1],             (0, 0), (0, 0), L2[4],               L2[5],       L2[6]),
    (5,  (-70, -12, -0.22), (0, 0), (0, 0), (0.15, -0.05, 0.1),  (-35, -25),  (-0.1, 0, -0.1)),
    (7,  (-72, -12, -0.22), (0, 0), (0, 0), (0.15, -0.05, 0.1),  (-33, -24),  (-0.1, 0, -0.1)),
    (9,  (-30, -4, -0.12),  (0, 0), (0, 0), (0.1, 0.05, -0.1),   (-70, -40),  (-0.12, 0, 0)),
    (11, (15, 4, -0.03),    (0, 0), (0, 0), (0, 0.15, -0.25),   (-130, -50), (-0.15, 0, 0.1)),
    (13, (35, 8, 0.0),      (0, 0), (0, 0), (-0.05, 0.2, -0.2),  (-155, -45), (-0.15, 0, 0.15)),
    (16, (40, 9, 0.0),      (0, 0), (0, 0), (-0.05, 0.2, -0.15), (-160, -42), (-0.15, 0, 0.15)),
    (18, (39, 9, 0.0),      (0, 0), (0, 0), (-0.05, 0.2, -0.15), (-158, -42), (-0.15, 0, 0.15)),
]
A3K = [(0, R_END2), (3, between(R_END2, up3(-0.05), 0.6)), (5, up3(-0.05)), (7, up3(-0.03)),
       (9, up3(0.3)), (11, up3(0.78)), (13, up3(1.0)), (16, up3(1.07)), (18, up3(1.08))]
R3 = {0: 0, 5: 5, 7: 8, 9: 9.3, 11: 10.6, 13: 12, 16: 16, 18: 20}
coup3 = make(K3, A3K, 18, retime=R3)
coup3 += [coup3[-1]] * HOLD

# Coup 4 (final) : l'épée passe au-dessus de la tête, lame derrière le dos, puis s'abat à la verticale
# devant ; le torse se cambre puis plonge vers l'avant en s'accroupissant. Pose finale tenue plus longtemps.
L3, R_END3 = K3[-1], A3K[-1][1]  # le coup final part de la fin du coup 3
slam4 = plane((5, 88), (5, -75))  # fin : bras vers le sol, lame (perpendiculaire) vers le sol devant
K4 = [
    (0,  L3[1],            (0, 0), (0, 0), L3[4],              L3[5],      L3[6]),
    (6,  (-10, 12, 0.05),   (0, 0), (0, 0), (0, 0.3, 0.1),       (-60, 35),   (-0.1, 0.1, 0)),
    (9,  (-12, 14, 0.06),   (0, 0), (0, 0), (0, 0.32, 0.12),     (-58, 38),   (-0.1, 0.1, 0)),
    (11, (-8, -5, -0.1),    (0, 0), (0, 0), (0, 0.15, -0.2),     (-80, -10),  (-0.12, 0, 0)),
    (13, (-5, -28, -0.38),  (0, 0), (0, 0), (0, -0.05, -0.35),   (-130, -55), (-0.15, 0, 0.1)),
    (16, (-5, -30, -0.4),   (0, 0), (0, 0), (0, -0.05, -0.3),    (-140, -55), (-0.15, 0, 0.12)),
    (19, (-5, -29, -0.39),  (0, 0), (0, 0), (0, -0.05, -0.3),    (-138, -55), (-0.15, 0, 0.12)),
]
A4K = [(0, R_END3), (3, between(R_END3, slam4(-0.08), 0.5)), (6, slam4(-0.08)), (9, slam4(-0.1)),
       (11, slam4(0.35)), (13, slam4(1.0)), (16, slam4(1.04)), (19, slam4(1.04))]
R4 = {0: 0, 6: 6, 9: 10, 11: 11, 13: 12.5, 16: 16, 19: 21}
coup4 = make(K4, A4K, 19, retime=R4)
coup4 += [coup4[-1]] * (HOLD + 4)

# garde (image 0) puis les 4 coups à la suite
coups = [coup1, coup2, coup3, coup4]
# fenêtre de la traînée de chaque coup (images, depuis le début du coup)
windows = [(int(round(remap(a, r))), int(round(remap(b, r)))) for (a, b), r in
           zip([(11, 18), (9, 16), (8, 15), (10, 15)], [R1, R2, R3, R4])]
# effet du pack en plus de chaque coup (PackEffects) : tranche montante, choc au sol
fx = ['', '', 'rise', 'slam']
frames, swings, trail = [], [], []
for c, (w0, w1) in zip(coups, windows):
    a = len(frames); frames += c
    swings.append([a, len(frames) - 1]); trail.append([a + w0, a + w1])
json.dump({'frames': frames, 'swings': swings, 'trail': trail, 'fx': fx}, open(sys.argv[1], 'w'))
print(len(frames), 'images ; coups :', swings)
