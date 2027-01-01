# Logo du centre d'entraînement (T2c.31) : un poing fermé devant un hexagone fendu par la faille.
# LOGO : polygones convexes (rôle, points, étage 0 à 4), du fond vers l'avant, dans un carré de -100 à 100.
#   python tools/logo_centre.py      -> Riftborn-uploads\images\centre\Logo.png (fond transparent)
import math, os

DOSSIER = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\images\centre"
COULEURS = {"Blanc": "#EAF0FF", "Violet": "#8F63FF", "Fond": "#0A0D20"}


def _hexa(r): return [(r * math.cos(math.radians(90 + 60 * i)), r * math.sin(math.radians(90 + 60 * i))) for i in range(6)]
def _bloc(x0, y0, x1, y1, c): return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def _eclair(P, l):
    G, D = [], []
    for i, (x, y) in enumerate(P):
        a, b = P[max(0, i - 1)], P[min(len(P) - 1, i + 1)]; dx, dy = b[0] - a[0], b[1] - a[1]; n = math.hypot(dx, dy)
        G.append((x - dy / n * l[i], y + dx / n * l[i])); D.append((x + dy / n * l[i], y - dx / n * l[i]))
    return [[G[i], G[i + 1], D[i + 1], D[i]] for i in range(len(P) - 1)]


def _gonfle(p, e):                                          # contour élargi de e, pour détacher le poing du fond
    cx, cy = (sum(q[i] for q in p) / len(p) for i in (0, 1)); return [(x + e * (1 if x > cx else -1), y + e * (1 if y > cy else -1)) for x, y in p]


def _logo():
    a, b = _hexa(81), _hexa(93)
    L = [("Blanc", [a[i], a[(i + 1) % 6], b[(i + 1) % 6], b[i]], 0) for i in range(6)]
    haut, bas = [(62, 98), (36, 66), (50, 56), (22, 22)], [(-62, -98), (-36, -66), (-50, -56), (-22, -22)]
    for P in (haut, bas): L += [("Fond", q, 1) for q in _eclair([(.93 * P[0][0], .93 * P[0][1]), P[-1]], [19, 19])] + [("Violet", q, 2) for q in _eclair(P, [1.5, 6.5, 7.5, 7])]
    poing = [("Blanc", _bloc(-54 + 27.5 * i, -6, -29.5 + 27.5 * i, h, 7)) for i, h in enumerate((42, 51, 48, 37))]
    poing += [("Blanc", [(-54, -10.5), (6, -10.5), (21, -19), (21, -28), (14, -34), (-42, -34), (-54, -24)]), ("Blanc", [(26, -10.5), (53, -10.5), (53, -24), (43, -34), (20, -34), (26, -27)])]
    poing += [("Blanc", [(-40, -38.5), (40, -38.5), (35, -50), (-35, -50)]), ("Violet", [(-35, -54), (35, -54), (32, -61), (-32, -61)])]
    poing = [(m, [(.96 * x, .96 * y + 6) for x, y in q]) for m, q in poing]
    return L + [("Fond", _gonfle(q, 4.5), 3) for _, q in poing] + [(m, q, 4) for m, q in poing]


LOGO = _logo()


def dessiner(taille=512, S=4):
    from PIL import Image, ImageDraw
    n = taille * S; im = Image.new("RGBA", (n, n), (234, 240, 255, 0)); d = ImageDraw.Draw(im)
    for r, p, _ in LOGO: d.polygon([((x + 100) * n / 200, (100 - y) * n / 200) for x, y in p], fill=COULEURS[r] if r != "Fond" else (10, 13, 32, 0))
    return im.resize((taille, taille), Image.LANCZOS)


if __name__ == "__main__":
    dessiner().save(os.path.join(DOSSIER, "Logo.png")); print(os.path.join(DOSSIER, "Logo.png"))
