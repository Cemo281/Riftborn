"""Textures du centre d'entraînement : propres et entretenues, raccord parfait, gris clair teinté par la couleur de la pièce.

    python tools/textures_centre.py [Nom…]   (sans nom : toutes) écrit <Nom>_c / _n / _r (à publier) et _h (relief, aperçu Blender seulement)

Chaque texture sera une MaterialVariant « Centre_<Nom> » ; TEXTURES donne ses studs par carreau et sa matière de base.
"""
import os
import sys
import numpy as np
from PIL import Image

SORTIE = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\images\centre"
N = 1024
V, U = np.mgrid[0:N, 0:N] / N            # V vers le bas de l'image
RNG = np.random.default_rng(31)


def bruit(ku, kv, graine, pente=1.0):
    """Bruit qui boucle, moyenne 0, écart 1 ; ku, kv = nombre de taches en largeur et en hauteur."""
    f = np.fft.fft2(np.random.default_rng(graine).standard_normal((N, N)))
    fu, fv = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)
    b = np.fft.ifft2(f * np.exp(-((fu / ku) ** 2 + (fv / kv) ** 2) * pente)).real
    return (b - b.mean()) / b.std()


def lisse(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def joint(x, n, l): d = np.abs((x * n + .5) % 1 - .5) / n; return 1 - lisse(l * .4, l, d)     # 1 dans le joint


def ecrire(nom, c, h, r, force):
    """c = clarté, h = relief 0..1, r = rugosité 0..1."""
    if sys.argv[1:] and nom not in sys.argv[1:]: return
    c = np.clip(c, 0, 1); c = c if c.ndim == 3 else np.repeat(c[..., None], 3, 2)
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * force; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * force
    n = np.stack([-dx, dy, np.ones_like(h)], 2); n /= np.linalg.norm(n, axis=2, keepdims=True)
    for s, a in (("c", c), ("n", n * .5 + .5), ("r", np.clip(r, 0, 1)), ("h", np.clip(h, 0, 1))):
        Image.fromarray((a * 255 + .5).astype(np.uint8)).save(os.path.join(SORTIE, f"{nom}_{s}.png"))


def veines(graine, dec=0.0):
    """Fil du bois vertical, ondulé, qui boucle."""
    x = U + .012 * bruit(3, 2, graine) + dec
    return .5 * np.sin(2 * np.pi * (x * 26 + .8 * bruit(4, 1.5, graine + 1))) + .55 * bruit(170, 4, graine + 2) + .3 * bruit(420, 9, graine + 3)


def lames(n, graine, bouts):
    """Lames verticales : fil décalé et ton propre à chaque lame, joints fins, bouts en quinconce."""
    g = np.random.default_rng(graine); k = (U * n).astype(int) % n; coupe = g.random(n)
    f = veines(graine); f = np.stack([np.roll(f, int(s), 0) for s in g.integers(0, N, n)])[k, (V * N).astype(int), (U * N).astype(int)]
    y = (V + coupe[k]) % 1; bout = (y > .5).astype(int) if bouts else 0
    ton = g.uniform(-.075, .075, (n, 2))[k, bout]; j = joint(U, n, .0035)
    if bouts: j = np.maximum(j, joint(y, 2, .0022))
    return .84 + ton + .045 * f - .42 * j, .75 + .03 * f - .7 * j, .36 + .03 * f + .35 * j


def seigaiha(n):
    """Vagues japonaises : n écailles en largeur, trois arcs par écaille ; renvoie 1 sur les traits."""
    t = np.zeros((N, N)); fait = np.zeros((N, N), bool); R = 1 / n / 2
    for rang in range(4 * n + 4, -5, -1):                    # du bas vers le haut : l'écaille du bas passe devant
        cy = rang * R / 2; cx = (U - (rang % 2) * R) % (2 * R) - R
        d = np.hypot(cx, V - cy) / R; dedans = (d < 1) & (V <= cy) & ~fait
        for a in (.94, .64, .34): t[dedans] = np.maximum(t, 1 - lisse(.035, .07, np.abs(d - a)))[dedans]
        fait |= dedans
    return t


def asanoha(n):
    """Feuille de chanvre : étoiles sur trame triangulaire (n en largeur, 4 rangs pour 7 : raccord exact)."""
    t = np.zeros((N, N)); w, h = 1 / n, 1 / round(n / np.sqrt(3)); x, y = U / w, V / h
    P = [(0, 0), (1, 0), (.5, .5), (0, 1), (1, 1)]; S = [((0, 0), (1, 0)), ((0, 1), (1, 1)), ((0, 0), (.5, .5)), ((1, 0), (.5, .5)), ((0, 1), (.5, .5)), ((1, 1), (.5, .5)), ((0, 0), (0, 1)), ((1, 0), (1, 1))]
    for a, b, c in (((0, 0), (1, 0), (.5, .5)), ((0, 1), (1, 1), (.5, .5)), ((0, 0), (0, 1), (.5, .5)), ((1, 0), (1, 1), (.5, .5))):
        g = tuple(np.mean([a, b, c], 0)); S += [(a, g), (b, g), (c, g)]
    fx, fy = x % 1, y % 1
    for (ax, ay), (bx, by) in S:
        ax, bx, ay, by = ax * w, bx * w, ay * h, by * h; px, py = fx * w, fy * h; dx, dy = bx - ax, by - ay
        k = np.clip(((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy), 0, 1); d = np.hypot(px - ax - k * dx, py - ay - k * dy); t = np.maximum(t, 1 - lisse(.0011, .0026, d))
    return t


def hexa(nx, ny):
    """Distance au bord dans une trame d'hexagones, et numéro de cellule."""
    x, y = U * nx, V * ny * 2; best = np.full((N, N), 9.); sec = best.copy(); num = np.zeros((N, N), int); asp = (1 / ny / 2) / (1 / nx)
    for j in range(-1, 2 * ny + 2):
        for d in (-1, 0, 1):
            cx = np.floor(x) + d + (j % 2) * .5; e = np.hypot(x - cx, (y - j) * asp); pl = e < best
            sec = np.where(pl, best, np.minimum(sec, e)); num = np.where(pl, (cx.astype(int) % nx) * 97 + (j % (2 * ny)), num); best = np.where(pl, e, best)
    return sec - best, num


def main():
    os.makedirs(SORTIE, exist_ok=True); fin = bruit(300, 300, 1); nuage = bruit(5, 5, 2)
    ecrire("Lambris", *lames(8, 10, False), 5)
    c, h, r = lames(8, 20, True); ecrire("Parquet", np.rot90(c), np.rot90(h), np.rot90(r) - .1, 5)
    f = veines(30); ecrire("Poutre", .84 + .07 * f, .5 + .1 * f, .5 + .04 * f, 4); ecrire("PoutreH", np.rot90(.84 + .07 * f), np.rot90(.5 + .1 * f), np.rot90(.5 + .04 * f), 4)
    b = bruit(5, 420, 40) * .6 + bruit(16, 500, 41) * .4; ecrire("Acier", .86 + .035 * b + .012 * nuage, .5 + .05 * b, .3 + .05 * b, 2)
    d, num = hexa(7, 4); ton = np.random.default_rng(5).uniform(-.05, .05, 97 * 12)[num]; j = 1 - lisse(.03, .1, d); ins = lisse(.24, .28, d) * (1 - lisse(.31, .35, d))
    ecrire("Hexa", .85 + ton + .012 * b - .4 * j - .07 * ins, .8 - .7 * j - .12 * ins, .34 - ton + .3 * j, 7)
    # béton banché : panneaux nets, trous de banche, presque sans nuages
    j = np.maximum(joint(U, 1, .003), joint(V, 2, .003)); d = np.hypot(U % .5 - .25, V % .25 - .125)
    trou = 1 - lisse(.009, .012, d); bord = lisse(.012, .014, d) * (1 - lisse(.017, .02, d))
    ecrire("Banche", .86 + .018 * nuage + .012 * fin - .35 * j - .42 * trou - .06 * bord, .8 + .012 * fin - .6 * j - .7 * trou, .55 + .03 * nuage, 5)
    ecrire("Beton", .86 + .018 * nuage + .016 * fin, .5 + .05 * fin, .55 + .03 * nuage, 3)
    # sol de béton poli : granulats fins, dalles de 4 studs au joint discret
    g = bruit(110, 110, 50); grain = lisse(1.5, 2.1, g) * .09 - lisse(1.6, 2.2, -g) * .11; j = np.maximum(joint(U, 4, .0016), joint(V, 4, .0016))
    ecrire("SolPoli", .85 + .022 * nuage + grain - .28 * j, .8 - .6 * j, .24 + .035 * nuage + .3 * j, 4)
    # tatami neuf : brins horizontaux tressés sur des fils verticaux
    fil = np.abs(np.sin(np.pi * U * 32)); br = .5 + .5 * np.sin(2 * np.pi * V * 128 + np.pi * ((U * 32).astype(int) % 2)); n = bruit(30, 400, 60)
    ecrire("Tatami", .72 + .13 * br + .05 * n + .05 * fil + .02 * nuage, .3 + .4 * br + .25 * fil, .72 - .06 * br, 4)
    tr = .5 + .25 * (np.sin(2 * np.pi * U * 170) + np.sin(2 * np.pi * V * 170)); a = asanoha(7)
    ecrire("Tapis", .68 + .06 * tr + .27 * a, .35 + .2 * tr + .4 * a, .85 - .12 * a, 3)
    s = seigaiha(4); ecrire("Soie", .74 + .035 * tr + .21 * s, .4 + .1 * tr + .3 * s, .6 - .22 * s, 3)
    # panneaux de labo : plaques en quinconce, joint en creux, vis aux coins, trappe et fentes d'aération sur certaines
    lu, lv = U * 2, V * 3; rg = lv.astype(int) % 3; lu = (lu + .5 * (rg == 1)) % 2; cu = lu.astype(int); fu, fv = lu % 1, lv % 1
    du, dv = np.minimum(fu, 1 - fu) / 2, np.minimum(fv, 1 - fv) / 3; bd = np.minimum(du, dv); j = 1 - lisse(.002, .005, bd); ch = lisse(.005, .009, bd)
    vis = 1 - lisse(.0045, .006, np.hypot(du - .022, dv - .022)); num = rg * 2 + cu; tra = np.isin(num, (1, 4)); fen = num == 2
    e = np.maximum(np.abs(fu - .5) / 2 - .13, np.abs(fv - .5) / 3 - .085); tr_ = (1 - lisse(.0012, .003, np.abs(e))) * tra
    fe = (np.abs(fu - .5) < .3) * (np.abs(fv - .5) < .25) * lisse(.55, .8, np.abs(np.sin(np.pi * fv * 20))) * fen
    ton = np.array([0, .03, -.05, .02, -.03, .04])[num]
    ecrire("Panneau", .87 + ton + .01 * nuage - .5 * j - .3 * vis - .3 * tr_ - .42 * fe, .7 + .1 * ch - .6 * j - .2 * vis - .35 * tr_ - .45 * fe, .32 + .02 * nuage + .3 * j, 6)
    p = bruit(60, 60, 70) * .6 + bruit(25, 160, 71) * .4; ecrire("Enduit", .87 + .02 * p + .014 * nuage, .5 + .09 * p, .75 + .02 * p, 3)
    fb = np.maximum(lisse(1.7, 2.6, bruit(12, 150, 80)), lisse(1.7, 2.6, bruit(150, 12, 81))); ecrire("Washi", .87 + .015 * nuage + .012 * fin + .07 * fb, .5 + .3 * fb, .8 - .1 * fb, 2)
    g = bruit(90, 90, 90); ecrire("Granit", .8 + .04 * bruit(20, 20, 91) + .07 * np.clip(g, -2, 2), .5 + .08 * g, .6 + .03 * g, 4)
    d, num = hexa(40, 23); cv = lisse(0, .5, d + .1 * bruit(80, 80, 92)); ecrire("Gravier", .66 + np.random.default_rng(6).uniform(-.1, .1, 97 * 80)[num] + .24 * cv, cv, .8 - .1 * cv, 4)
    g = np.abs(bruit(60, 60, 95)); ecrire("Cuir", .8 + .08 * np.clip(g, 0, 1.5), np.clip(g, 0, 1), .5 - .08 * np.clip(g, 0, 1), 3)
    g = bruit(26, 26, 97); g2 = bruit(70, 70, 98); ecrire("Feuillage", .78 + .09 * np.clip(g2, -2, 2) + .05 * g, .5 + .2 * np.clip(g2, -2, 2), .75 + 0 * g, 4)
    noms = sorted(f[:-6] for f in os.listdir(SORTIE) if f.endswith("_c.png")); pl = Image.new("RGB", (5 * 410, -(-len(noms) // 5) * 410))
    for i, n in enumerate(noms): pl.paste(Image.open(os.path.join(SORTIE, n + "_c.png")).resize((400, 400), 1), (i % 5 * 410, i // 5 * 410))
    pl.save(os.path.join(SORTIE, "..", "centre_planche.png")); print(len(noms), noms)


if __name__ == "__main__": main()
