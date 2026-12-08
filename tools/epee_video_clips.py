"""Écrit les CLIPS (une clé par image, 30 images par seconde) de src/client/Controllers/SwordAnimations.luau
à partir d'un fichier de poses (une pose par image), produit par tools/epee_coup.py.

Usage : python tools/epee_video_clips.py <poses.json> src/client/Controllers/SwordAnimations.luau

poses.json : {"frames": [ {"Torso": [x, y, z, rx, ry, rz], "Head": [...], ...}, ... ],
              "trail": [[début, fin], ...] (en images, une fenêtre par coup)}
Format des poses : celui de p() dans SwordAnimations (repère du parent, degrés, YXZ).
"""
import json, sys

FPS = 30
# Découpage de la boucle de la vidéo (88 images) : un coup par clic, chacun part de la fin du précédent.
SWINGS = [(4, 22), (22, 38), (38, 57), (57, 74), (74, 88)]
STANCE_FRAME = 0
PARTS = ['Torso', 'Head', 'Right Arm', 'Left Arm', 'Right Leg', 'Left Leg']

data = json.load(open(sys.argv[1], encoding='utf-8'))
frames = data['frames']
N = len(frames)
if 'swings' in data:  # découpage fourni avec les poses (tools/epee_combo.py)
    SWINGS = [tuple(x) for x in data['swings']]

def num(v):
    s = f'{v:.3f}'.rstrip('0').rstrip('.')
    return '0' if s in ('-0', '') else s

def pose_line(fr, indent):
    f = frames[fr % N]
    items = []
    for part in PARTS:
        key = part if ' ' not in part else f'["{part}"]'
        items.append(f'{key} = p({", ".join(num(v) for v in f[part])})')
    return (f'{indent}\t' + ',\n{0}\t'.format(indent).join(
        [', '.join(items[0:2]), ', '.join(items[2:4]), ', '.join(items[4:6])]) + ',')

def key(t, fr, indent='\t\t\t'):
    return f'{indent}{{ time = {num(t)}, poses = {{ -- image {fr}\n{pose_line(fr, indent)}\n{indent}}} }},'

out = ['local CLIPS: { Clip } = {']
for i, (a, b) in enumerate(SWINGS):
    t0, t1 = data['trail'][i]
    out.append(f'\t-- Coup {i + 1} : images {a} à {b} (30 par seconde).')
    out.append('\t{')
    out.append(f'\t\tname = "swing{i + 1}",')
    out.append(f'\t\tlength = {num((b - a) / FPS)},')
    out.append(f'\t\ttrail = {{ {num(max(t0 - a, 0) / FPS)}, {num((t1 - a) / FPS)} }},')
    if data.get('fx') and data['fx'][i]:
        out.append(f'\t\tfx = "{data["fx"][i]}",')
    out.append('\t\tkeys = {')
    for fr in range(a, b + 1):
        out.append(key((fr - a) / FPS, fr))
    out.append('\t\t},')
    out.append('\t},')
out.append('\t-- Garde : image 0, tenue.')
out.append('\t{')
out.append('\t\tname = "stance",')
out.append('\t\tlooped = true,')
out.append('\t\tpriority = "Idle",')
out.append('\t\tkeys = {')
out.append(key(0, STANCE_FRAME))
out.append(key(1, STANCE_FRAME))
out.append('\t\t},')
out.append('\t},')
out.append('}')

path = sys.argv[2]
src = open(path, encoding='utf-8', newline='').read()
i = src.index('local CLIPS: { Clip } = {')
j = src.index('SwordAnimations.CLIPS = CLIPS')
src = src[:i] + '\n'.join(out) + '\n' + src[j:]
open(path, 'w', encoding='utf-8', newline='').write(src)
print('écrit', sum(b - a + 1 for a, b in SWINGS) + 2, 'clés')
