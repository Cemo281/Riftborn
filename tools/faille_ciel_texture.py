"""Riftborn : texture de la faille du ciel (déchirure à peine ouverte, espace galactique dedans).

Usage : python tools/faille_ciel_texture.py <dossier de sortie>
Écrit faille_ciel.png (RGBA 1024 x 2048) : transparent autour, halo violet, bord brillant,
et dans la fente un fond d'espace (nébuleuse, étoiles). Graine fixe : même image à chaque fois.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

L, H = 1024, 2048
rng = np.random.default_rng(42)


def bruit(echelles, graine):
    """Bruit fractal lisse (somme d'octaves de bruit de valeur interpolé), entre 0 et 1."""
    g = np.random.default_rng(graine)
    total = np.zeros((H, L))
    poids = 0.0
    for i, n in enumerate(echelles):
        petit = g.random((n * 2 + 1, n + 1))
        img = Image.fromarray((petit * 255).astype(np.uint8)).resize((L, H), Image.BICUBIC)
        a = 0.55**i
        total += np.asarray(img, dtype=float) / 255 * a
        poids += a
    total /= poids
    return (total - total.min()) / (total.max() - total.min())


def courbe(n, graine, ampl):
    """Bruit 1D lisse de longueur n (pour les bords dentelés)."""
    g = np.random.default_rng(graine)
    out = np.zeros(n)
    for k, pas in enumerate([8, 24, 70, 200]):
        pts = g.uniform(-1, 1, pas + 1)
        out += np.interp(np.linspace(0, pas, n), np.arange(pas + 1), pts) * ampl * 0.5**k
    return out


def flou(masque, rayon):
    """Masque (booléen ou 0-1) flouté, entre 0 et 1."""
    im = Image.fromarray((np.asarray(masque, float) * 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(rayon)), float) / 255


y = np.arange(H)[:, None].astype(float)
x = np.arange(L)[None, :].astype(float)
t = np.clip((np.arange(H) - 90) / (H - 180), 0, 1)

# axe de la fente : légère courbe en S, un peu penché
axe = L / 2 + 60 * np.sin(t * np.pi * 1.6 - 0.6) + (t - 0.5) * 90 + courbe(H, 1, 18)
# demi-largeur : nulle aux pointes, ~95 px au plus large (« légèrement ouverte »)
profil = np.sin(np.pi * t) ** 1.25 * (1 + 0.25 * np.sin(t * 9.0))
demi_g = np.maximum(profil * 92 + courbe(H, 2, 16) * profil, 0)
demi_d = np.maximum(profil * 92 + courbe(H, 3, 16) * profil, 0)

dx = x - axe[:, None]
# distance signée au bord (négatif = dedans), en pixels horizontaux
bord = np.where(dx < 0, -dx - demi_g[:, None], dx - demi_d[:, None])
dedans = bord < 0

# --- intérieur : espace profond -------------------------------------------------------
n1 = bruit([3, 7, 15, 31, 63], 10)
n2 = bruit([4, 9, 19, 41], 11)
n3 = bruit([2, 5, 11], 12)
fond = np.array([6, 4, 22], float)
violet = np.array([120, 40, 200], float)
magenta = np.array([230, 70, 190], float)
bleu = np.array([40, 90, 230], float)
neb = (
    fond
    + violet * (n1[..., None] ** 2.2) * 0.9
    + magenta * (np.clip(n2 - 0.45, 0, 1)[..., None] ** 1.5) * 1.4
    + bleu * (np.clip(n3 - 0.5, 0, 1)[..., None]) * 0.9
)
# coeur plus lumineux au milieu de la fente (on « voit » loin dedans)
prof = flou(dedans, 28) * dedans
neb += np.array([70, 40, 150])[None, None, :] * (prof[..., None] ** 2) * 0.8

# étoiles
etoiles = np.zeros((H, L))
for _ in range(2600):
    sy, sx = rng.integers(0, H), rng.integers(0, L)
    etoiles[sy, sx] = rng.uniform(0.4, 1.0)
etoiles_img = Image.fromarray((etoiles * 255).astype(np.uint8))
lueur = np.asarray(etoiles_img.filter(ImageFilter.GaussianBlur(1.2)), float) / 255 * 3.0
etoiles = np.clip(etoiles + lueur, 0, 1)
for _ in range(40):  # quelques grosses étoiles
    sy, sx = rng.integers(0, H), rng.integers(0, L)
    r2 = (y - sy) ** 2 + (x - sx) ** 2
    etoiles += np.exp(-r2 / rng.uniform(4, 14))
neb += np.clip(etoiles, 0, 1.2)[..., None] * np.array([235, 225, 255])

# --- bord brillant et halo -------------------------------------------------------------
a_bord = np.exp(-(bord / 3.5) ** 2)  # liseré blanc-violet
dehors = ~dedans
b3 = flou(dedans, 2.5)
a_bord = np.clip(4 * b3 * (1 - b3), 0, 1) ** 1.5  # liseré blanc-violet sur le bord
a_bord2 = np.clip(flou(dedans, 12) * 1.8, 0, 1) * dehors  # lueur juste dehors
a_bord2 = a_bord2 + np.clip((1 - flou(dedans, 6)) * 1.6, 0, 1) * dedans * 0.5  # et contre le bord, dedans
a_halo = np.clip(flou(dedans, 70) * 1.6, 0, 1) * 0.6 * dehors  # grand halo
pointes = np.clip(np.sin(np.pi * t) * 2.5, 0, 1)[:, None]  # le halo s'éteint aux pointes

rgb = np.zeros((H, L, 3))
alpha = np.zeros((H, L))
rgb[dedans] = neb[dedans]
alpha[dedans] = 1.0
halo_c = np.array([150, 50, 240], float)
liser_c = np.array([250, 225, 255], float)
for a, c in [(a_halo * pointes, halo_c), (a_bord2 * 0.85, np.array([200, 110, 255.0])), (a_bord, liser_c)]:
    a = np.clip(a, 0, 1)
    # composition « par-dessus » sans assombrir le halo sur le fond transparent
    na = a + alpha * (1 - a)
    rgb = (c * a[..., None] + rgb * (alpha * (1 - a))[..., None]) / np.maximum(na, 1e-6)[..., None]
    alpha = na

# petites fissures qui partent du bord
for _ in range(14):
    ty = rng.uniform(0.12, 0.88)
    row = int(90 + ty * (H - 180))
    cote = rng.choice([-1, 1])
    px = axe[row] + cote * (demi_d[row] if cote > 0 else demi_g[row])
    py = float(row)
    ang = rng.uniform(-0.9, 0.9) + (0 if cote > 0 else np.pi)
    longueur = rng.uniform(60, 220)
    pas = 0
    while pas < longueur:
        ang += rng.uniform(-0.35, 0.35)
        px += np.cos(ang) * 2
        py += np.sin(ang) * 2
        pas += 2
        iy, ix = int(py), int(px)
        if 1 <= iy < H - 1 and 1 <= ix < L - 1:
            f = 1 - pas / longueur
            rgb[iy - 1 : iy + 2, ix - 1 : ix + 2] = rgb[iy - 1 : iy + 2, ix - 1 : ix + 2] * (1 - f) + liser_c * f
            alpha[iy - 1 : iy + 2, ix - 1 : ix + 2] = np.maximum(alpha[iy - 1 : iy + 2, ix - 1 : ix + 2], 0.9 * f)

img = np.dstack([np.clip(rgb, 0, 255), np.clip(alpha * 255, 0, 255)]).astype(np.uint8)
sortie = Path(sys.argv[1])
sortie.mkdir(parents=True, exist_ok=True)
Image.fromarray(img, "RGBA").save(sortie / "faille_ciel.png")
print("écrit", sortie / "faille_ciel.png")
