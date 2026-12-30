"""Marche, garde à l'épée et marche à l'épée (R15), à lancer dans Blender sur une copie de
course-v5.blend (rig « __Rig », même rig et mêmes proportions que tools/sprint_r15_v5.py).

    exec(compile(open(chemin, encoding="utf-8").read(), chemin, "exec"), {"__file__": chemin, "__name__": "x"})

Crée les actions « Marche V3 », « Garde Epee V2 », « Marche Epee V1 » et écrit un .rbxmx par action
dans SORTIE. Unités : 1 = 1 stud, avant = +Y, 60 i/s, dernière image = première.
"""
import sys
from math import acos, cos, exp, pi, radians, sin, tau
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from r6_vers_r15 import pose_xml, ref

SORTIE = Path(r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\animations\marche-epee")
N = 36  # images par cycle de marche (deux pas, 0,6 s)
STANCE = 16  # images d'appui
CONTACT_Y, TOE_OFF_Y = 1.08, -1.3  # cheville au contact, puis au décollage
SPEED = 16 / 60  # recul du sol par image, à la vitesse de marche
HIP, THIGH, SHIN, ANKLE = 2.0, .822, .926, .252  # proportions du R15 en jeu

scene = bpy.context.scene
rig = bpy.data.objects["__Rig"]
bones = rig.pose.bones
parts = [p.name for p in bones if p.name in bpy.data.objects]
assert len(parts) == 15
axes = {n: bones[n].bone.matrix_local.to_3x3() for n in parts}
I3 = Matrix.Identity(3)


def spline(keys, period):
    """Courbe cubique fermée (C2) qui passe par toutes les clés {image: valeur}."""
    x = np.array(sorted(keys), float)
    y = np.array([keys[k] for k in sorted(keys)], float)
    n = len(x)
    h = np.append(x[1:], x[0] + period) - x
    d = (np.roll(y, -1) - y) / h
    a, r = np.zeros((n, n)), np.zeros(n)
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


stretches = []


def leg(side, root, pelvis, ankle, pitch, yaw=0):
    """IK à deux os : cheville en `ankle`, genou vers la pointe du pied (pitch > 0 = talon levé)."""
    rest = Vector((-.5 if side == "Left" else .5, 0, 0))
    hip = root + pelvis @ rest
    d = ankle - hip
    full = THIGH + SHIN
    soft = .08 * full  # le genou se tend en douceur : la hanche glisse un peu (style bloc)
    over = d.length - (full - soft)
    stretch = over - soft * (1 - exp(-over / soft)) if over > 0 else 0
    stretches.append(stretch)
    if stretch:
        hip = hip + d.normalized() * stretch
        d = ankle - hip
    up = -d.normalized()
    x = (rotation(z=yaw) @ Vector((0, 1, 0))).cross(up).normalized()
    fwd = up.cross(x)
    bend = acos(max(-1, min(1, (THIGH ** 2 + d.length ** 2 - SHIN ** 2) / (2 * THIGH * d.length))))
    up_t = up * cos(bend) - fwd * sin(bend)
    up_s = (hip - up_t * THIGH - ankle).normalized()
    thigh = Matrix((x, up_t.cross(x), up_t)).transposed()
    shin = Matrix((x, up_s.cross(x), up_s)).transposed()
    foot = rotation(z=yaw) @ rotation(-pitch)
    pose(side + "UpperLeg", pelvis.transposed() @ thigh, pelvis.transposed() @ (hip - root) - rest)
    pose(side + "LowerLeg", thigh.transposed() @ shin)
    pose(side + "Foot", shin.transposed() @ foot)


def arm(side, chest, world, out=.06):
    """Bras d'un seul bloc (style R6), un peu décollé du corps, tourné autour de l'épaule."""
    sign = -1 if side == "Left" else 1
    local = chest.transposed() @ world
    center = Vector((sign * .5, 0, -.39))
    pose(side + "UpperArm", local, center - local @ center + Vector((sign * out, 0, 0)))
    pose(side + "LowerArm", I3)
    pose(side + "Hand", I3)


def body(root, pelvis, chest, head):
    pose("LowerTorso", pelvis, root - Vector((0, 0, HIP)))
    pose("UpperTorso", pelvis.transposed() @ chest)
    pose("Head", chest.transposed() @ head)


# --- Marche : trajet du pied (u = 0 au contact du talon) ---------------------------------------
pitch_keys = {0: -17, 2: -3, 3.5: 0, 7: 2, 9: 6, 12: 21, 14: 36, 16: 50, 19: 58, 23: 41, 28: 8, 32: -14}
foot_pitch = spline(pitch_keys, N)
foot_bone = rig.matrix_world @ bones["LeftFoot"].matrix
sole = [axes["LeftFoot"] @ (foot_bone.inverted() @ (bpy.data.objects["LeftFoot"].matrix_world @ v.co))
        for v in bpy.data.objects["LeftFoot"].data.vertices]
sole = [Vector((v.x, v.y, v.z * ANKLE / -min(w.z for w in sole))) for v in sole]


def turned(v, deg):
    p = radians(deg)
    return Vector((0, v.y * cos(p) + v.z * sin(p), v.z * cos(p) - v.y * sin(p)))


SUB, roll_y, y = 20, [0.0], 0.0  # avance de la cheville due au déroulé du pied
for u in range(STANCE):
    for j in range(SUB):
        p0, p1 = foot_pitch(u + j / SUB), foot_pitch(u + (j + 1) / SUB)
        low = min(sole, key=lambda v: turned(v, (p0 + p1) / 2).z)
        y -= turned(low, p1).y - turned(low, p0).y
    roll_y.append(y)
PLANT = (CONTACT_Y + roll_y[-1] - TOE_OFF_Y) / STANCE  # recul régulier du pied posé
print(f"pied posé : {PLANT * 60:.1f} studs/s pour un sol à {SPEED * 60:.0f}")
ankle_y = {19: -1.3, 22: -.82, 26: .17, 30: .97, 33: 1.2}
ankle_z = {19: .8, 22: .78, 26: .57, 30: .45, 33: .4}
for u in range(STANCE + 1):
    ankle_y[u] = CONTACT_Y + roll_y[u] - PLANT * u
    ankle_z[u] = -min(turned(v, foot_pitch(u)).z for v in sole)
ankle_y, ankle_z = spline(ankle_y, N), spline(ankle_z, N)
hip_z = spline({0: 1.80, 3: 1.735, 6: 1.81, 10: 1.95, 14: 1.93}, N / 2)


def held(phase):
    """Balancier qui s'attarde aux extrêmes et passe vite au milieu."""
    c = cos(phase)
    return c * (1.25 - .25 * c * c)


def walk(f, sword):
    phase = tau * f / N  # 0 = contact du pied gauche, moitié = contact du pied droit
    swing = held(phase + tau * 1 / N)  # +1 : jambe gauche et bras droit devant
    drag = held(phase - tau * 1 / N)  # bras et épaules, un peu en retard
    late = held(phase - tau * 3 / N)
    step = 2 * phase
    lean = (10 if sword else 7) + 2.5 * cos(step - tau * 3 / 18)
    # jambe droite devant : buste penché à gauche (et inversement)
    tilt = rotation(-lean, (3 if sword else 4.5) * late)
    pelvis = rotation(-lean * .4, -2.5 * late) @ rotation(z=-10 * swing)
    chest = tilt @ rotation(z=(9 if sword else 15) * drag - (10 if sword else 0))
    head = rotation(-2 - 1.5 * cos(step - tau * 5 / 18), 1.5 * late, 2 * late)
    root = Vector((-.07 * cos(phase - tau * 6 / N), 0, hip_z(f % (N / 2)) - (.04 if sword else 0)))
    body(root, pelvis, chest, head)
    for side, sign, u in (("Left", -1, f), ("Right", 1, (f + N / 2) % N)):
        leg(side, root, pelvis, Vector((sign * .42, ankle_y(u), ankle_z(u))), foot_pitch(u), -sign * 4)
        fore = sign * drag  # +1 : bras devant
        if sword and side == "Right":
            # épée portée bas, pointe vers l'avant et le côté : le bras accompagne sans balancer
            arm(side, chest, rotation(z=-24 - 4 * late) @ rotation(-17 + 7 * drag + 2 * cos(step), -15), .1)
            continue
        ample = (30 if sword else 40) * fore + 4
        front = max(0, fore)
        arm(side, chest, rotation(z=sign * 20 * front) @ rotation(ample, -sign * (9 - 3 * front)))


# --- Garde à l'épée : appuis fixes, respiration, pointe qui flotte ----------------------------
GUARD = 150  # images (2,5 s)


def guard(f):
    t = tau * f / GUARD
    breath, lag, slow = cos(t), cos(t - .7), sin(t)
    lean = 11 - 1.6 * breath
    pelvis = rotation(-5, 0, -10 - 1 * slow)
    chest = rotation(-lean, 1.5 + .8 * slow, -24 - 1.8 * slow)
    head = rotation(-3 + 1.2 * lag, 0, -3 + 1.5 * sin(t - .5))
    root = Vector((.03 * slow, -.05 + .02 * slow, 1.70 + .032 * breath))
    body(root, pelvis, chest, head)
    leg("Right", root, pelvis, Vector((.56, .50, ANKLE)), 0, -8)
    leg("Left", root, pelvis, Vector((-.58, -.62, ANKLE)), 0, 30)
    # lame : pointe vers l'avant et la droite, un peu vers le sol
    arm("Right", chest, rotation(z=-34 - 2 * slow) @ rotation(-16 + 2.6 * lag, -17 - 1.2 * breath), .12)
    # main libre en avant, prête
    arm("Left", chest, rotation(z=-14) @ rotation(33 + 2.5 * lag, 17 + 1.5 * breath), .1)


# --- Écriture des actions et export ------------------------------------------------------------
basis = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))


def export_joint(name):
    p = bones[name]
    a = basis @ axes[name]
    children = "".join(export_joint(n) for n in parts if bones[n].parent == p)
    return pose_xml(name, list(a @ p.matrix_basis.translation),
                    a @ p.matrix_basis.to_3x3() @ a.transposed(), children)


def build(title, file, count, priority, step, fn):
    last.clear()
    stretches.clear()
    old = bpy.data.actions.get(title)
    if old:
        bpy.data.actions.remove(old)
    if not rig.animation_data:
        rig.animation_data_create()
    action = rig.animation_data.action = bpy.data.actions.new(title)
    action.use_fake_user = True
    for p in bones:
        for c in p.constraints:
            c.mute = True
        p.matrix_basis = Matrix.Identity(4)
    keyframes, centers, soles = [], [], []
    for i in range(0, count + 1, step):
        fn(i % count)
        for n in parts:
            bones[n].keyframe_insert("rotation_quaternion", frame=i + 1)
            bones[n].keyframe_insert("location", frame=i + 1)
        bpy.context.view_layer.update()
        centers.append({n: np.array(bones[n].matrix.translation) for n in parts})
        ref[0] += 1
        root = pose_xml("HumanoidRootPart", [0, 0, 0], I3, export_joint("LowerTorso"))
        assert root.count('class="Pose"') == 16
        keyframes.append(f'<Item class="Keyframe" referent="RBX{ref[0]}K"><Properties>'
                         f'<float name="Time">{i / 60:.8f}</float></Properties>{root}</Item>')
    SORTIE.mkdir(parents=True, exist_ok=True)
    (SORTIE / f"{file}.rbxmx").write_text(
        f'<roblox version="4"><Item class="KeyframeSequence" referent="RBX0"><Properties><string name="Name">{file}</string>'
        f'<bool name="Loop">true</bool><token name="Priority">{priority}</token></Properties>'
        + "".join(keyframes) + "</Item></roblox>", encoding="utf-8")
    c = {n: np.array([k[n] for k in centers[:-1]]) for n in parts}
    acc = {n: np.linalg.norm(np.roll(v, 1, 0) + np.roll(v, -1, 0) - 2 * v, axis=1).max() for n, v in c.items()}
    worst = max(acc, key=acc.get)
    print(f"{title} : {len(keyframes)} clés, raccord "
          f"{max(np.abs(centers[0][n] - centers[-1][n]).max() for n in parts):.4f}, "
          f"hanche étirée au plus de {max(stretches):.2f}, à-coup max {acc[worst]:.3f} ({worst})")
    if step == 1:  # semelle : ne doit ni passer sous le sol ni traîner en l'air pendant l'appui
        low = []
        for i in range(count):
            scene.frame_set(i + 1)
            o = bpy.data.objects["LeftFoot"]
            low.append(round(min((o.matrix_world @ v.co).z for v in o.data.vertices), 2))
        print("  semelle gauche", low)


build("Marche V3", "MarcheV3", N, 1, 1, lambda f: walk(f, False))
build("Marche Epee V1", "MarcheEpeeV1", N, 1, 1, lambda f: walk(f, True))
build("Garde Epee V2", "GardeEpeeV2", GUARD, 0, 5, guard)
scene.render.fps, scene.render.fps_base = 60, 1
