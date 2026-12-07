"""Dessine les textures des effets d'épée (PNG blancs, la forme est dans la transparence) :
la couleur est donnée ensuite par le jeu (Color des traînées et particules).

Usage : python tools/vfx_textures.py <dossier de sortie>
Puis publier les PNG (Open Cloud, type Decal) et reporter les IDs dans src/shared/Data/Vfx.luau.
"""
import os, sys
import numpy as np
from PIL import Image

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(7)


def save(name, alpha):
    a = np.clip(alpha, 0, 1)
    img = np.zeros(a.shape + (4,), np.uint8)
    img[..., :3] = 255
    img[..., 3] = (a * 255).round().astype(np.uint8)
    Image.fromarray(img, 'RGBA').save(os.path.join(out, 'epee_' + name + '.png'))
    print(name, a.shape)


def smooth_noise(n, scale, seed):
    """bruit 1D lisse (somme de sinus) entre 0 et 1"""
    r = np.random.default_rng(seed)
    x = np.linspace(0, 1, n)
    v = np.zeros(n)
    for k in range(1, 6):
        v += r.uniform(0.3, 1) / k * np.sin(2 * np.pi * (k * scale * x + r.uniform()))
    v = (v - v.min()) / (v.max() - v.min())
    return v


# --- Traînée du croissant -------------------------------------------------------------------
# x = le long de la traînée (0 = au niveau de la lame, 1 = la queue), y = en travers (0 = bord intérieur, 1 = bord extérieur).
W, H = 512, 128
x = np.linspace(0, 1, W)[None, :]
y = np.linspace(0, 1, H)[:, None]
# fil brillant collé au bord extérieur, puis un voile qui s'efface vers l'intérieur
edge = np.exp(-((1 - y) / 0.035) ** 2) + 0.5 * np.exp(-((1 - y) / 0.12) ** 2)
veil = np.clip(y, 0, 1) ** 3.5 * 0.4
# filets de vitesse : lignes fines le long de la traînée, plus ou moins longues
lines = np.zeros((H, W))
for _ in range(26):
    yc = rng.uniform(0.15, 0.97)
    width = rng.uniform(0.004, 0.015)
    length = rng.uniform(0.35, 1.0)
    start = rng.uniform(0, 0.2)
    strength = rng.uniform(0.25, 0.7)
    prof = np.exp(-((y - yc) / width) ** 2)
    along = np.clip((x - start) / 0.05, 0, 1) * np.clip((start + length - x) / 0.25, 0, 1)
    lines = np.maximum(lines, prof * along * strength)
body = np.maximum(edge, veil) + lines * 0.6
# la queue s'efface ; la tête (contre la lame) apparaît en douceur
fade = np.clip(x / 0.04, 0, 1) * (1 - x) ** 1.3
save('slash_trail', body * fade)

# --- Lueur du croissant (couche large, douce) -----------------------------------------------
glow = np.exp(-((1 - y) / 0.35) ** 2) * 0.8 + 0.15 * y
save('slash_glow', glow * np.clip(x / 0.05, 0, 1) * (1 - x) ** 1.8)

# --- Filets de vent (anneaux fins au-delà du croissant) -------------------------------------
wind = np.zeros((H, W))
for _ in range(7):
    yc = rng.uniform(0.1, 0.9)
    width = rng.uniform(0.01, 0.025)
    length = rng.uniform(0.5, 0.95)
    start = rng.uniform(0, 0.15)
    prof = np.exp(-((y - yc) / width) ** 2)
    along = np.clip((x - start) / 0.08, 0, 1) * np.clip((start + length - x) / 0.35, 0, 1)
    wind = np.maximum(wind, prof * along * rng.uniform(0.5, 1))
save('wind_lines', wind)

# --- Particules -------------------------------------------------------------------------------
S = 256
u = np.linspace(-1, 1, S)
X, Y = np.meshgrid(u, u)
R = np.sqrt(X ** 2 + Y ** 2)
A = np.arctan2(Y, X)

# lueur ronde douce
save('glow', np.exp(-(R / 0.45) ** 2))

# éclat d'impact : rayons fins de longueurs variées + cœur brillant
n = 22
star = np.zeros_like(R)
for i in range(n):
    ang = 2 * np.pi * i / n + rng.uniform(-0.08, 0.08)
    length = rng.uniform(0.55, 1.0)
    width = rng.uniform(0.012, 0.03)
    d = np.abs(np.sin(A - ang)) * R          # distance au rayon
    ahead = np.cos(A - ang) > 0
    ray = np.exp(-(d / (width * (1 - np.clip(R / length, 0, 1)) + 1e-4)) ** 2) * ahead * (R < length)
    star = np.maximum(star, ray * rng.uniform(0.6, 1))
star = np.maximum(star, np.exp(-(R / 0.12) ** 2))
save('impact_star', star)

# anneau d'onde : fin, bord intérieur net, extérieur doux
ring = np.where(R < 0.82, np.exp(-((R - 0.82) / 0.025) ** 2), np.exp(-((R - 0.82) / 0.08) ** 2))
save('ring', ring * (R < 1))

# étincelle étirée (à orienter dans le sens de la vitesse) : fine et longue
sx = np.linspace(-1, 1, 64)[None, :]
sy = np.linspace(-1, 1, 256)[:, None]
save('spark', np.exp(-(sx / 0.18) ** 2) * np.clip(1 - np.abs(sy), 0, 1) ** 1.5)

# entaille en croissant (à l'impact) : arc fin, épais au milieu, pointu aux bouts
cx, cy, rad = 0.0, 0.9, 1.45
d = np.sqrt((X - cx) ** 2 + (Y - cy) ** 2)
t = np.clip((X + 0.95) / 1.9, 0, 1)                 # position le long de l'arc
thick = 0.07 * np.sin(np.pi * t) ** 0.8 + 1e-3
arc = np.exp(-((d - rad) / thick) ** 2) * (np.abs(X) < 0.95)
arc_glow = np.exp(-((d - rad) / (thick * 4)) ** 2) * 0.35 * np.sin(np.pi * t)
save('slash_arc', np.maximum(arc, arc_glow))
