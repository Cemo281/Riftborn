"""Sprint R15 V6, à lancer dans Blender sur une copie de Sprint_V4.blend (rig « __Rig »).

Différences avec la V4 :
- le pied posé recule exactement à la vitesse du jeu (24 studs/s), il ne patine plus ;
- le bassin est au plus bas à l'écrasement et au plus haut pendant l'envol ;
- la grande foulée est tenue pendant l'envol, la bascule des bras se fait pendant l'appui ;
- V6 : bassin et buste ont le même balancement, d'un seul bloc (choix du développeur, 2026-12-30).

Unités : 1 = 1 stud, avant du personnage = +Y, 40 images à 60 i/s, image 41 = image 1.
"""
from math import acos, atan2, cos, pi, radians, sin, tau

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

N = 40  # images par cycle (deux pas)
SPEED = 24 / 60  # recul du sol par image
STANCE = 7  # images d'appui
CONTACT_Y = 1.05  # cheville devant la hanche au contact
# Proportions du R15 en jeu (relevées sur l'avatar) : le mannequin Blender est plus haut
# (hanches à 2,19). Les poses sont calculées pour le jeu, l'aperçu Blender est un peu décalé.
HIP, THIGH, SHIN, ANKLE = 2.0, .822, .926, .252
K = HIP / 2.192

scene = bpy.context.scene
rig = bpy.data.objects["__Rig"]
bones = rig.pose.bones
parts = [p.name for p in bones if p.name in bpy.data.objects]
assert len(parts) == 15
meshes = [bpy.data.objects[n] for n in parts]
axes = {n: bones[n].bone.matrix_local.to_3x3() for n in parts}


def head(name):
    return rig.matrix_world @ bones[name].bone.head_local  # le rig est décalé en hauteur


def spline(keys, period):
    """Courbe cubique fermée (C2) qui passe par toutes les clés {image: valeur}."""
    x = np.array(sorted(keys), float)
    y = np.array([keys[k] for k in sorted(keys)], float)
    n = len(x)
    h = np.append(x[1:], x[0] + period) - x
    d = (np.roll(y, -1) - y) / h
    a = np.zeros((n, n))
    r = np.zeros(n)
    for i in range(n):
        a[i, i - 1] += h[i - 1]
        a[i, i] += 2 * (h[i - 1] + h[i])
        a[i, (i + 1) % n] += h[i]
        r[i] = 6 * (d[i] - d[i - 1])
    m = np.linalg.solve(a, r)

    def value(t):
        t = (t - x[0]) % period + x[0]
        i = int(np.searchsorted(x, t, side="right")) - 1
        j, u = (i + 1) % n, t - x[i]
        return float(y[i] + u * (d[i] - h[i] * (2 * m[i] + m[j]) / 6)
                     + u * u * m[i] / 2 + u ** 3 * (m[j] - m[i]) / (6 * h[i]))
    return value


def rotation(x=0, y=0, z=0):
    return Euler(tuple(map(radians, (x, y, z)))).to_matrix()


# Hauteur des hanches, sur un pas (0 = contact)
hip_z = spline({0: 1.84, 1.5: 1.735, 3: 1.70, 4.5: 1.77, 6: 1.90, 9: 2.09,
                13: 2.19, 16.5: 2.09, 18.5: 1.95}, N / 2)  # avant réduction par K

# Pied : tangage (talon levé > 0), puis trajet de la cheville (u = 0 au contact)
pitch_keys = {0: -4, 1: 0, 2: 3, 3: 8, 4: 16, 5: 27, 6: 41, 7: 56,
              11: 80, 17: 98, 22: 92, 27: 48, 32: 8, 36: -8}
ankle_y = {9: -1.57, 11: -1.71, 13.5: -1.81, 16: -1.74, 19: -1.34, 22: -.74, 26: .24, 30: 1.04,
           34: 1.36, 37: 1.31}
ankle_z = {9: .95, 11: 1.24, 13.5: 1.55, 16: 1.68, 19: 1.62, 22: 1.36, 26: 1.18, 30: 1.17,
           34: .86, 37: .52}
# Semelle réelle (bords arrondis) autour de la cheville, au repos : (avant, haut)
foot_bone = rig.matrix_world @ bones["LeftFoot"].matrix
sole = [axes["LeftFoot"] @ (foot_bone.inverted() @ (bpy.data.objects["LeftFoot"].matrix_world @ v.co))
        for v in bpy.data.objects["LeftFoot"].data.vertices]
sole = [Vector((v.x, v.y, v.z * ANKLE / -min(w.z for w in sole))) for v in sole]
ankle_y = {u: K * y for u, y in ankle_y.items()}
ankle_z = {u: K * z for u, z in ankle_z.items()}


def turned(v, deg):
    p = radians(deg)
    return Vector((0, v.y * cos(p) + v.z * sin(p), v.z * cos(p) - v.y * sin(p)))


SUB = 20  # roulement sans glisse, intégré finement entre deux images
stance_pitch = spline(pitch_keys, N)
y = CONTACT_Y
for u in range(STANCE + 1):
    ankle_y[u] = y
    ankle_z[u] = -min(turned(v, stance_pitch(u)).z for v in sole)
    for j in range(SUB):
        p0, p1 = stance_pitch(u + j / SUB), stance_pitch(u + (j + 1) / SUB)
        low = min(sole, key=lambda v: turned(v, (p0 + p1) / 2).z)
        y -= SPEED / SUB + turned(low, p1).y - turned(low, p0).y
print("appui y", [round(ankle_y[u], 2) for u in range(7)], "z", [round(ankle_z[u], 2) for u in range(STANCE + 1)])
ankle_y, ankle_z = spline(ankle_y, N), spline(ankle_z, N)
foot_pitch = spline(pitch_keys, N)


def held(phase):
    """Balancier qui s'attarde aux extrêmes (pose tenue) et bascule vite entre les deux."""
    c = cos(phase)
    return c * (1.42 - .42 * c * c)


last = {}


def pose(name, matrix, offset=(0, 0, 0)):
    p = bones[name]
    p.rotation_mode = "QUATERNION"
    q = (axes[name].transposed() @ matrix @ axes[name]).to_quaternion()
    if name in last:
        q.make_compatible(last[name])
    last[name] = q
    p.rotation_quaternion = q
    p.location = axes[name].transposed() @ Vector(offset)


def leg(side, u, hip, pelvis):
    """IK à deux os dans le plan de la course, genou vers l'avant."""
    l1, l2 = THIGH, SHIN
    dy, dz = ankle_y(u) - hip.y, ankle_z(u) - hip.z
    dist = (dy * dy + dz * dz) ** .5
    stretch = max(0, dist - (l1 + l2) * .998)
    reach.append((stretch, side, u))
    if stretch:  # style bloc : la hanche glisse un peu au lieu de casser le genou
        hip = hip + Vector((0, dy, dz)) * (stretch / dist)
        dy, dz = ankle_y(u) - hip.y, ankle_z(u) - hip.z
        dist = (dy * dy + dz * dz) ** .5
    aim = atan2(dy, -dz)  # > 0 vers l'avant
    bend = acos(max(-1, min(1, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist))))
    thigh = aim + bend
    ky, kz = hip.y + l1 * sin(thigh), hip.z - l1 * cos(thigh)
    shin = atan2(ankle_y(u) - ky, kz - ankle_z(u))
    thigh, shin = thigh * 180 / pi, shin * 180 / pi
    rest = Vector((-.5 if side == "Left" else .5, 0, 0))
    root = root_pos
    pose(side + "UpperLeg", pelvis.transposed() @ rotation(thigh),
         pelvis.transposed() @ (hip - root) - rest)
    pose(side + "LowerLeg", rotation(shin - thigh))
    pose(side + "Foot", rotation(-foot_pitch(u) - shin))


# Repartir d'une action neuve ; celle de la V4 reste dans le fichier.
bpy.data.actions["Sprint R15 V4"].use_fake_user = True
old = bpy.data.actions.get("Sprint R15 V6")
if old:
    bpy.data.actions.remove(old)
if not rig.animation_data:
    rig.animation_data_create()
rig.animation_data.action = bpy.data.actions.new("Sprint R15 V6")
for p in bones:
    for c in p.constraints:
        c.mute = True
    p.matrix_basis = Matrix.Identity(4)

reach = []
for i in range(N + 1):
    f = i % N  # 0 = contact du pied gauche, 20 = contact du pied droit
    phase = tau * f / N
    drag = held(phase + tau * 3.6 / N)  # +1 : bras droit devant (jambe gauche devant), un peu en retard
    late = held(phase + tau * 2.4 / N)  # tête
    step = 2 * phase

    lean = 42 + 5 * cos(step - tau * 3 / 20)  # plonge à l'écrasement
    roll = 4 * cos(phase - tau * 3 / N)  # épaule qui tombe côté appui
    tilt = rotation(-lean, -roll)
    turn = 16 * drag  # bassin et buste ensemble
    pelvis = chest = tilt @ rotation(z=turn)

    side_shift = -.08 * cos(phase - tau * 3 / N)
    root_pos = Vector((side_shift, 0, K * hip_z(f % 20)))
    pose("LowerTorso", pelvis, root_pos - Vector((0, 0, HIP)))
    pose("UpperTorso", pelvis.transposed() @ chest)
    pose("Head", chest.transposed() @ rotation(-17 - 3 * cos(step - tau * 5 / 20), 0, 3 * late))

    for side, sign, u in (("Left", -1, f), ("Right", 1, (f + 20) % N)):
        yaw = rotation(z=turn) @ Vector((sign * .5, 0, 0))
        leg(side, u, root_pos + Vector((sign * .5, yaw.y, 0)), pelvis)

        back = -sign * drag  # +1 : bras derrière
        arm = 86 * back - 4
        front = max(0, -back)
        world = rotation(-arm, -sign * (8 + 18 * front ** 2), sign * (42 * front ** 2 - 4))
        local = chest.transposed() @ world
        center = Vector((sign * .5, 0, -.39))
        pose(side + "UpperArm", local, center - local @ center)
        # Traînée du coude et du poignet : 0, le bras reste d'un seul bloc
        pose(side + "LowerArm", Matrix.Identity(3))
        pose(side + "Hand", Matrix.Identity(3))
    for n in parts:
        bones[n].keyframe_insert("rotation_quaternion", frame=i + 1)
        bones[n].keyframe_insert("location", frame=i + 1)

action = rig.animation_data.action
action.use_fake_user = True
for layer in action.layers:
    for strip in layer.strips:
        for bag in strip.channelbags:
            for curve in bag.fcurves:
                for key in curve.keyframe_points:
                    key.interpolation = "BEZIER"
                    key.handle_left_type = key.handle_right_type = "AUTO_CLAMPED"
                if not any(m.type == "CYCLES" for m in curve.modifiers):
                    curve.modifiers.new("CYCLES")
                curve.update()
scene.render.fps, scene.render.fps_base = 60, 1
scene.frame_start, scene.frame_end = 1, N

# --- Contrôles ---
frames = []
for i in range(1, N + 2):
    scene.frame_set(i)
    bpy.context.view_layer.update()
    frames.append({o.name: np.array([tuple(o.matrix_world @ v.co) for v in o.data.vertices]) for o in meshes})
print("raccord", max(np.abs(frames[0][k] - frames[-1][k]).max() for k in frames[0]))
print("etirement hanche", [(round(x, 2), u) for x, s_, u in reach if s_ == "Left" and x > 0])
low = {}
for side in ("Left", "Right"):
    foot = np.array([f[side + "Foot"] for f in frames[:N]])
    low[side] = foot[..., 2].min(1)
    print(side, "semelle", np.round(low[side], 2))
    start = 0 if side == "Left" else 20
    slip = []
    for u in range(STANCE):
        a, b = foot[(start + u) % N], foot[(start + u + 1) % N]
        k = (a[:, 2] + b[:, 2]).argmin()
        # le point le plus bas doit reculer de SPEED
        slip.append(round(float(b[k, 1] - a[k, 1] + SPEED), 3))
    print(side, "glisse par image d'appui", slip)
print("images en l'air", int(((low["Left"] > .05) & (low["Right"] > .05)).sum()), "/", N)
hips = [round(hip_z(i), 2) for i in range(20)]
print("hanches", hips)
jump = {}
for n in parts:
    c = np.array([f[n].mean(0) for f in frames[:N]])
    acc = np.roll(c, 1, 0) + np.roll(c, -1, 0) - 2 * c
    jump[n] = (round(float(np.linalg.norm(acc, axis=1).max()), 3), int(np.linalg.norm(acc, axis=1).argmax()))
print("acceleration max", jump)
scene.frame_set(1)
