"""Textures hachurées du test de DA « Réaliste + encre » (béton, métal, sol mouillé, reflet de néon).

    python tools/textures_da.py <dossier de sortie>

Toutes les matières sont répétables sans couture : bruit périodique (filtre FFT) et traits d'encre
redessinés de l'autre côté du bord. Le script mesure la couture et s'arrête si elle se voit.
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter

N = 1024
SUR = 2  # les traits sont dessinés en double taille puis réduits


def bruit(rng, pente, bas=1, haut=N, etire=(1.0, 1.0)):
    """Bruit périodique entre 0 et 1 ; pente forte = grandes taches."""
    f = np.fft.fftfreq(N) * N
    fy, fx = np.meshgrid(f * etire[1], f * etire[0], indexing="ij")
    r = np.hypot(fx, fy)
    r[0, 0] = 1
    amp = np.where((r >= bas) & (r <= haut), r ** -pente, 0)
    img = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * amp))
    lo, hi = np.percentile(img, (0.5, 99.5))
    return np.clip((img - lo) / (hi - lo), 0, 1)


def trait(d, x, y, angle, longueur, largeur, courbe, force):
    """Trait de plume : fin aux deux bouts, redessiné sur les 9 tuiles voisines."""
    pas = 9
    pts = []
    for i in range(pas):
        t = i / (pas - 1)
        a = angle + courbe * (t - 0.5)
        pts.append((x + math.cos(a) * longueur * (t - 0.5), y + math.sin(a) * longueur * (t - 0.5),
                    largeur * math.sin(math.pi * min(1, 0.12 + t * 0.95)) ** 0.7))
    nx, ny = -math.sin(angle), math.cos(angle)
    poly = [(px + nx * w, py + ny * w) for px, py, w in pts] + [(px - nx * w, py - ny * w) for px, py, w in reversed(pts)]
    taille = N * SUR
    for ox in (-taille, 0, taille):
        for oy in (-taille, 0, taille):
            d.polygon([(px + ox, py + oy) for px, py in poly], fill=int(255 * force))


def hachures(rng, sombre, paquets, angle, croise=0.25, long=(50, 120), epais=(1.2, 2.6), ecart=(9, 14)):
    """Paquets de traits parallèles, surtout dans les zones sombres de la matière."""
    im = Image.new("L", (N * SUR, N * SUR), 0)
    d = ImageDraw.Draw(im)
    poids = np.clip(1 - sombre, 0, 1) ** 6
    idx = rng.choice(N * N, size=paquets, p=(poids / poids.sum()).ravel())
    for k in idx:
        cy, cx = divmod(int(k), N)
        cx, cy = cx * SUR, cy * SUR
        a = angle + rng.normal(0, 0.12)
        for da in ([0, 1.25] if rng.random() < croise else [0]):
            n = int(rng.integers(6, 20))
            e = rng.uniform(*ecart) * SUR / 2
            for i in range(n):
                o = (i - n / 2) * e + rng.normal(0, 1.2)
                b = a + da + rng.normal(0, 0.03)
                trait(d, cx - math.sin(a + da) * o + rng.normal(0, 5), cy + math.cos(a + da) * o + rng.normal(0, 5), b,
                      rng.uniform(*long) * SUR * (1 - 0.5 * abs(i / n - 0.5)), rng.uniform(*epais) * SUR / 2,
                      rng.normal(0, 0.12), rng.uniform(0.55, 1))
    return np.asarray(im.resize((N, N), Image.LANCZOS), dtype=float) / 255


def fissures(rng, n, pas=70, largeur=2.2):
    im = Image.new("L", (N * SUR, N * SUR), 0)
    d = ImageDraw.Draw(im)
    for _ in range(n):
        x, y = rng.uniform(0, N * SUR, 2)
        a = rng.uniform(0, 2 * math.pi)
        for i in range(pas):
            a += rng.normal(0, 0.42)
            l = rng.uniform(10, 24)
            w = largeur * (1 - i / pas) + 0.5
            trait(d, x, y, a, l * 1.7, w, 0, 1)
            x, y = (x + math.cos(a) * l) % (N * SUR), (y + math.sin(a) * l) % (N * SUR)
    return np.asarray(im.resize((N, N), Image.LANCZOS), dtype=float) / 255


def normale(h, force):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * force
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * force
    v = np.dstack([-dx, dy, np.ones_like(h)])
    v /= np.linalg.norm(v, axis=2, keepdims=True)
    return v * 0.5 + 0.5


def teinte(v, sombre, clair):
    a, b = np.array(sombre) / 255, np.array(clair) / 255
    return a + (b - a) * v[..., None]


def encrer(c, masque, force):
    encre = np.array([9, 10, 13]) / 255
    m = (np.clip(masque, 0, 1) * force)[..., None]
    return c * (1 - m) + encre * m


def sauver(dossier, nom, a):
    a = np.clip(a, 0, 1)
    # couture : l'écart entre les deux bords opposés doit ressembler à celui de deux lignes voisines
    for axe in (0, 1):
        b = np.moveaxis(a, axe, 0)
        voisins = np.abs(np.diff(b, axis=0)).reshape(N - 1, -1).mean(1)
        bord = np.abs(b[0] - b[-1]).mean()
        assert bord <= np.percentile(voisins, 99.9) * 1.25 + 0.004, f"{nom} : couture visible ({bord:.4f})"
    Image.fromarray((a * 255 + 0.5).astype("uint8")).save(dossier / f"{nom}.png", optimize=True)


def beton(rng):
    grand, moyen, grain = bruit(rng, 1.7), bruit(rng, 1.1, 6), bruit(rng, 0.2, 90)
    coul = bruit(rng, 1.3, 2, 200, (0.12, 1.0))  # coulures verticales
    v = 0.2 * grand + 0.3 * moyen + 0.35 * coul + 0.15 * grain
    v = (v - v.min()) / (v.max() - v.min())
    h = hachures(rng, 0.35 * grand + 0.65 * coul, 80, math.radians(58), 0.12, (70, 190), (1.0, 2.2), (12, 19))
    f = fissures(rng, 5)
    c = encrer(encrer(teinte(v, (92, 96, 102), (156, 160, 165)), h, 0.6), f, 0.9)
    relief = gaussian_filter(0.6 * moyen + 0.4 * grain, 1, mode="wrap") - 0.8 * gaussian_filter(f, 1.2, mode="wrap")
    return c, normale(relief, 2.2), 0.95 - 0.2 * coul


def metal(rng):
    brosse, grand = bruit(rng, 0.5, 8, N, (0.06, 1.0)), bruit(rng, 1.8)
    rouille = np.clip((bruit(rng, 1.5, 2) - 0.6) * 4, 0, 1)
    yy, xx = np.mgrid[0:N, 0:N]
    demi = N // 2
    joint = np.minimum(np.minimum(xx % demi, demi - xx % demi), np.minimum(yy % demi, demi - yy % demi)).astype(float)
    creux = np.clip(1 - joint / 3.5, 0, 1)
    px, py = (xx % demi) - 26, (yy % demi) - 26
    qx, qy = (xx % demi) - (demi - 26), (yy % demi) - (demi - 26)
    rivet = np.zeros((N, N))
    for a, b in ((px, py), (px, qy), (qx, py), (qx, qy)):
        rivet = np.maximum(rivet, np.clip(1 - np.hypot(a, b) / 9, 0, 1))
    v = 0.5 * grand + 0.35 * brosse + 0.15 * np.clip(joint / 120, 0, 1)
    c = teinte(v, (50, 56, 64), (128, 136, 146))
    c = c * (1 - 0.6 * rouille[..., None]) + np.array([66, 52, 47]) / 255 * 0.6 * rouille[..., None]
    h = hachures(rng, 0.5 * grand + 0.5 * np.clip(joint / 110, 0, 1), 85, math.radians(-52), 0.15, (40, 95))
    c = encrer(encrer(c, h, 0.75), creux, 0.9)
    c = encrer(c, np.clip(rivet * 6, 0, 1) * (rivet < 0.3), 0.8)
    relief = gaussian_filter(0.12 * brosse - creux + 1.2 * np.sqrt(rivet), 1, mode="wrap")
    return c, normale(relief, 2.5), np.clip(0.38 + 0.25 * brosse + 0.4 * rouille, 0, 1)


def sol(rng):
    grand, grain, moyen = bruit(rng, 1.9), bruit(rng, 0.15, 70), bruit(rng, 1.0, 8)
    flaque = np.clip((bruit(rng, 2.0, 3, 60) - 0.6) * 7, 0, 1)
    v = 0.3 * grand + 0.3 * moyen + 0.4 * grain
    c = teinte(v, (62, 66, 72), (112, 117, 123))
    f = fissures(rng, 6)
    h = hachures(rng, 0.5 + 0.5 * flaque - 0.4 * (1 - grand), 60, math.radians(24), 0.05, (55, 130), (1.0, 2.2), (12, 18))
    c = encrer(encrer(c, h, 0.6), f, 0.85)
    c = c * (1 - 0.3 * flaque[..., None])
    bord = np.clip(1 - np.abs(flaque - 0.5) * 2.4, 0, 1)
    c = encrer(c, bord, 0.35)
    relief = gaussian_filter((0.7 * grain + 0.3 * moyen) * (1 - flaque) - 0.7 * f * (1 - flaque), 0.9, mode="wrap")
    return c, normale(relief, 2.6), 0.55 - 0.5 * flaque + 0.1 * grain * (1 - flaque)


def reflet(rng):
    """Reflet étiré d'un néon : blanc, teinté dans le jeu ; le halo est dans l'alpha."""
    yy, xx = np.mgrid[0:512, 0:256]
    x, y = (xx - 127.5) / 128, yy / 511
    casse = gaussian_filter(rng.standard_normal((512, 256)), (2.5, 26))
    casse = np.clip(0.62 + casse / casse.std() * 0.3, 0, 1)
    a = np.exp(-(x / (0.26 + 0.18 * y)) ** 2) * np.clip(y / 0.06, 0, 1) * (1 - y) ** 1.4 * casse
    a *= np.clip((1 - np.abs(x)) * 5, 0, 1)
    return np.dstack([np.ones((512, 256, 3)), np.clip(a * 1.15, 0, 1)])


def profil(rng, pente=1.1, bas=2, haut=60):
    """Courbe périodique entre 0 et 1 : où la saleté s'accumule le long du mur."""
    f = np.fft.fftfreq(N) * N
    amp = np.where((np.abs(f) >= bas) & (np.abs(f) <= haut), np.maximum(np.abs(f), 1) ** -pente, 0)
    p = np.real(np.fft.ifft(np.fft.fft(rng.standard_normal(N)) * amp))
    return np.clip((p - p.min()) / (p.max() - p.min()), 0, 1)


def salete(rng, coulures):
    """Bande de saleté (répétable en largeur seulement), encre noire, le dessin est dans l'alpha.

    coulures=False : crasse qui remonte du sol ; True : coulures qui descendent d'un rebord.
    """
    h = N // 2
    p = profil(rng, 1.0 if coulures else 1.3, 3 if coulures else 2)
    t = np.linspace(0, 1, h)[:, None]  # 0 = côté sale
    flou = bruit(rng, 1.2, 3, 200, (1.0, 0.25) if coulures else (1.0, 1.0))[:h]
    portee = (0.12 + 0.5 * p ** 2) if coulures else (0.25 + 0.6 * p)
    voile = np.clip(1 - t / portee[None, :], 0, 1) ** 1.3 * (0.35 + 0.65 * flou)
    if not coulures:  # tache au contour irrégulier, mangée par le bruit
        voile = np.clip((1 - t / (portee[None, :] * (0.45 + 0.9 * flou))) * 1.5, 0, 1) * (0.45 + 0.55 * flou)
    im = Image.new("L", (N * SUR, h * SUR), 0)
    d = ImageDraw.Draw(im)
    poids = p ** 3 + 0.02
    for x in rng.choice(N, size=150 if coulures else 34, p=poids / poids.sum()):
        long = h * portee[x] * rng.uniform(0.35, 1.25 if coulures else 0.8) * SUR
        larg = rng.uniform(1.0, 3.4 if coulures else 2.6) * SUR / 2
        cx, depart = x * SUR + rng.normal(0, 6), -rng.uniform(0, 0.03) * h * SUR
        derive = rng.normal(0, 0.012 if coulures else 0.05) * long
        for ox in (-N * SUR, 0, N * SUR):
            d.polygon([(cx + ox - larg, depart), (cx + ox + larg, depart), (cx + ox + derive + larg * 0.5, depart + long * 0.6),
                       (cx + ox + derive, depart + long), (cx + ox + derive - larg * 0.5, depart + long * 0.6)],
                      fill=int(255 * rng.uniform(0.35, 0.85) * (1 if coulures else 0.6)))
    traits = np.asarray(im.resize((N, h), Image.LANCZOS), dtype=float) / 255
    a = np.clip(1 - (1 - 0.72 * voile) * (1 - 0.7 * traits), 0, 1) * np.clip((1 - t) * 6, 0, 1)
    if not coulures:
        a = a[::-1]
    return np.dstack([np.full((h, N, 3), 0.035), a])


def ciel(rng):
    """Côtés du ciel (les 4 identiques) : nuages gris, unis en haut et en bas pour se raccorder au dessus et au dessous."""
    yy = np.linspace(0, 1, N)[:, None]
    haut, horizon = np.array([92, 99, 108]) / 255, np.array([158, 166, 175]) / 255
    base = haut + (horizon - haut) * (np.clip(yy / 0.5, 0, 1) ** 1.3)[..., None]
    nuages = (bruit(rng, 1.6, 2, 200, (1.0, 2.6)) - 0.5) * np.sin(math.pi * np.clip(yy / 0.52, 0, 1)) ** 0.8
    return np.broadcast_to(base, (N, N, 3)) + 0.26 * nuages[..., None], haut, horizon


def main():
    dossier = Path(sys.argv[1])
    dossier.mkdir(parents=True, exist_ok=True)
    apercu = []
    for graine, (nom, fab) in enumerate((("beton", beton), ("metal", metal), ("sol", sol)), 11):
        couleur, nor, rug = fab(np.random.default_rng(graine))
        sauver(dossier, f"da_{nom}_couleur", couleur)
        sauver(dossier, f"da_{nom}_normale", nor)
        sauver(dossier, f"da_{nom}_rugosite", rug)
        t = Image.open(dossier / f"da_{nom}_couleur.png").resize((400, 400), Image.LANCZOS)
        p = Image.new("RGB", (800, 800))
        for i in range(4):
            p.paste(t, (i % 2 * 400, i // 2 * 400))
        apercu.append(p)
    r = Image.fromarray((reflet(np.random.default_rng(5)) * 255).astype("uint8"), "RGBA")
    r.save(dossier / "da_reflet.png")
    for nom, graine, coul in (("bas", 21, False), ("coulures", 22, True)):
        Image.fromarray((salete(np.random.default_rng(graine), coul) * 255).astype("uint8"), "RGBA").save(dossier / f"da_salete_{nom}.png")
    cote, haut, bas = ciel(np.random.default_rng(3))
    grain = np.random.default_rng(4).normal(0, 0.004, (256, 256, 1))
    for nom, a in (("cote", cote), ("haut", haut + grain), ("bas", bas + grain)):
        Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")).save(dossier / f"da_ciel_{nom}.png")
    planche = Image.new("RGB", (2400, 800))
    for i, p in enumerate(apercu):
        planche.paste(p, (i * 800, 0))
    planche.save(dossier / "apercu_2x2.jpg", quality=90)
    print("textures écrites, aucune couture visible :", dossier)


if __name__ == "__main__":
    main()
