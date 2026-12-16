"""
Police d'enseigne « NÉON » de Riftborn : lettres en double trait de tube, pour les enseignes du décor.

    python tools/police_neon.py <dossier_sortie>

Sorties :
  - <dossier_sortie>/neon_planche.png : planche de validation (24/7 RIFT-MART, alphabet, chiffres,
    katakana en ligne et empilés), tubes allumés sur le fond de nuit du Nexus
  - <dossier_sortie>/neon_glyphes.json : tracé des tubes de chaque caractère, lu par
    tools/blender_enseignes.py pour faire les tubes 3D

Principe : chaque lettre est dessinée sur une grille par ses lignes médianes (comme FAILLE) :
capitale de 10 unités de haut, trait de 2 (lignes médianes à 1 du bord), y vers le haut. Le
script épaissit ces lignes, arrondit les coins, puis prend le CONTOUR de la lettre épaisse : le
tube suit ce contour (d'où le double trait, épaisseur égale partout). Chaque boucle est coupée
une fois, en bas, là où le tube passe derrière par ses électrodes. L'inclinaison (italique
légère) est appliquée par celui qui pose le texte (champ SHEAR du JSON).

Dépendances : Pillow, numpy, shapely (pip install --user shapely).
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont
from shapely.geometry import LineString, LinearRing, box, Polygon, MultiPolygon
from shapely.ops import unary_union

# ---------- Grille ----------
L, R, B, T, M = 1, 6, 1, 9, 5
W = 7               # largeur d'une capitale (un peu étroite : 7 sur 10)
STROKE = 2.0        # épaisseur de la lettre pleine (le tube en suit le contour)
TUBE = 0.46         # diamètre du tube
R_CONVEXE = 0.55    # arrondi des coins extérieurs
COUPURE = 0.7       # longueur de la coupure aux électrodes
SHEAR = 0.14        # inclinaison conseillée pour le texte en ligne
GAP = 1.4           # espace entre deux lettres
QS = 1              # segments par quart d'arrondi (1 = pan coupé : léger en triangles)


def boucle(l, b, r, t):
    return [(l, b), (l, t), (r, t), (r, b), (l, b)]


# (largeur, traits) ; un trait fermé (premier point = dernier) fait une boucle.
# Option : 3e élément = boîte de découpe (x0, y0, x1, y1) si la lettre déborde.
G = {
    'A': (W, [[(L, B), (L + 1, T), (R - 1, T), (R, B)], [(1.3, 4.2), (5.7, 4.2)]]),
    'B': (W, [[(L, M), (R - 0.7, M), (R - 0.7, T), (L, T), (L, B), (R, B), (R, M), (R - 0.7, M)]]),
    'C': (W, [[(R, T), (L, T), (L, B), (R, B)]]),
    'D': (W, [[(L, B), (L, T), (R - 1.2, T), (R, T - 1.2), (R, B + 1.2), (R - 1.2, B), (L, B)]]),
    'E': (W, [[(R, T), (L, T), (L, B), (R, B)], [(L, M), (R - 0.5, M)]]),
    'F': (W, [[(R, T), (L, T), (L, B)], [(L, M), (R - 0.5, M)]]),
    'G': (W, [[(R, T), (L, T), (L, B), (R, B), (R, M), (3.8, M)]]),
    'H': (W, [[(L, B), (L, T)], [(R, B), (R, T)], [(L, M), (R, M)]]),
    'I': (2, [[(1, B), (1, T)]]),
    'J': (W, [[(R, T), (R, B), (L, B), (L, B + 2.6)]]),
    'K': (W, [[(L, B), (L, T)], [(L, M), (2.6, M), (R, T)], [(2.6, M), (R, B)]]),
    'L': (6, [[(L, T), (L, B), (5, B)]]),
    'M': (9, [[(L, B), (L, T), (4.5, M), (8, T), (8, B)]]),
    'N': (W, [[(L, B), (L, T), (R, B), (R, T)]]),
    'O': (W, [boucle(L, B, R, T)]),
    'P': (W, [[(L, B), (L, T), (R, T), (R, M), (L, M)]]),
    'Q': (W, [boucle(L, B, R, T), [(4, 2.6), (7.2, -0.8)]], (0, -1.2, 7.8, 10)),
    'R': (W, [[(L, B), (L, T), (R, T), (R, M), (L, M)], [(3.2, M), (R, B)]]),
    'S': (W, [[(R, T), (L + 1.2, T), (L, T - 1.2), (L, M + 1.2), (L + 1.2, M), (R - 1.2, M), (R, M - 1.2), (R, B + 1.2), (R - 1.2, B), (L, B)]]),
    'T': (W, [[(-1, T), (8, T)], [(3.5, T), (3.5, B)]]),
    'U': (W, [[(L, T), (L, B), (R, B), (R, T)]]),
    'V': (W, [[(L, T), (L, 4.4), (3.5, B), (R, 4.4), (R, T)]]),
    'W': (9, [[(L, T), (L, B), (4.5, M), (8, B), (8, T)]]),
    'X': (W, [[(L, T), (L, T - 1), (R, B + 1), (R, B)], [(R, T), (R, T - 1), (L, B + 1), (L, B)]]),
    'Y': (W, [[(L, T), (L, M + 1), (3.5, M - 0.4), (R, M + 1), (R, T)], [(3.5, M - 0.4), (3.5, B)]]),
    'Z': (W, [[(L, T), (R, T), (R, T - 1), (L, B + 1), (L, B), (R, B)]]),
    '0': (W, [[(L, B), (L, T - 1.8), (L + 1.8, T), (R, T), (R, B + 1.8), (R - 1.8, B), (L, B)]]),
    '1': (W, [[(1.2, T - 2), (3.5, T), (3.5, B)], [(1.2, B), (5.8, B)]]),
    '2': (W, [[(L, T), (R, T), (R, M), (L, M), (L, B), (R, B)]]),
    '3': (W, [[(L, T), (R, T), (R, B), (L, B)], [(L + 1.6, M), (R, M)]]),
    '4': (W, [[(L, T), (L, M), (R, M)], [(R, T), (R, B)]]),
    '5': (W, [[(R, T), (L, T), (L, M), (R, M), (R, B), (L, B)]]),
    '6': (W, [[(R, T), (L, T), (L, B), (R, B), (R, M), (L, M)]]),
    '7': (W, [[(L, T), (R, T), (R, M + 1), (3, B - 1)]]),
    '8': (W, [boucle(L, B, R, T), [(L, M), (R, M)]]),
    '9': (W, [[(R, M), (L, M), (L, T), (R, T), (R, B), (L, B)]]),
    '-': (5, [[(1, M), (4, M)]]),
    '/': (5, [[(0.6, B - 1), (4.4, T + 1)]]),
    '+': (6, [[(1, M), (5, M)], [(3, M - 2), (3, M + 2)]]),
    '·': (3, [[(1.5, M - 0.01), (1.5, M + 0.01)]]),
    '.': (3, [[(1.5, B - 0.01), (1.5, B + 0.01)]]),
    # katakana (case carrée de 9 de large)
    'リ': (9, [[(2.2, 8.6), (2.2, 4)], [(6.8, T + 1), (6.8, 3.6), (4.2, B - 1)]]),
    'フ': (9, [[(1, T), (8, T), (8, 7), (4.4, B - 1)]]),
    'ト': (9, [[(3, T + 1), (3, B - 1)], [(3, 6.2), (7.6, 4)]]),
    'マ': (9, [[(1, T), (8, T), (8, 8), (4.6, 4.4)], [(2.8, 5.4), (6.6, B - 1)]]),
    'ー': (9, [[(0.8, M), (8.2, M)]]),
    # フォージ (forge, TETSU FORGE) ; ォ = petit オ, placé en haut à droite de sa case (texte vertical)
    'オ': (9, [[(0.8, 7.0), (8.2, 7.0)], [(5.6, T + 1), (5.6, 1.0)], [(4.8, 6.0), (1.0, 1.0)]]),
    'ォ': (9, [[(2.0, 7.4), (8.6, 7.4)], [(6.4, T + 1), (6.4, 1.4)], [(5.4, 6.0), (2.0, 1.4)]], (0, 0, 9.6, 10)),
    'ジ': (9, [[(1.2, 8.8), (3.2, 7.6)], [(0.9, 5.2), (2.9, 4.0)], [(1.4, 0.4), (4.8, 2.2), (7.4, 5.8)],
                [(5.6, T + 0.6), (6.0, 8.4)], [(8.4, T + 0.6), (8.8, 8.4)]], (0, -0.5, 9.9, 10.6)),
    'ー|': (9, [[(4.5, B - 0.2), (4.5, T + 0.2)]]),  # trait d'allongement en texte vertical
    # ジャンク (casse, déchetterie KUZU YARD) ; ャ = petit ヤ, en haut à droite de sa case (texte vertical)
    'ャ': (9, [[(2.6, 5.8), (8.4, 6.8), (7.9, 5.0)], [(4.6, 8.2), (5.7, 2.2)]]),
    'ン': (9, [[(1.0, 8.6), (3.6, 7.0)], [(1.2, 1.0), (4.6, 2.4), (8.0, 7.8)]]),
    'ク': (9, [[(4.0, T + 0.4), (1.0, 5.4)], [(2.8, 7.8), (8.0, 7.8), (8.0, 6.0), (4.2, B - 0.4)]], (0, -0.2, 9.4, 10.6)),
}


# ---------- Géométrie ----------
def forme(ch):
    """Lettre pleine (Polygon/MultiPolygon), coins arrondis."""
    e = G[ch]
    w, traits = e[0], e[1]
    clip = e[2] if len(e) > 2 else (0, 0, w, 10)
    morceaux = []
    for t in traits:
        if len(t) > 2 and t[0] == t[-1]:
            g = LinearRing(t[:-1])
        else:
            g = LineString(t)
        morceaux.append(g.buffer(STROKE / 2, cap_style='square', join_style='mitre', mitre_limit=3))
    s = unary_union(morceaux).intersection(box(*clip))
    s = s.buffer(-R_CONVEXE, quad_segs=QS, join_style='round').buffer(R_CONVEXE, quad_segs=QS, join_style='round')
    return s


def anneaux(geom):
    polys = list(geom.geoms) if isinstance(geom, MultiPolygon) else [geom]
    for p in polys:
        if p.is_empty:
            continue
        yield list(p.exterior.coords)[:-1]
        for h in p.interiors:
            yield list(h.coords)[:-1]


def couper(pts):
    """Boucle fermée -> tracé ouvert, coupé une fois en bas (électrodes)."""
    n = len(pts)
    best, best_k = None, 0
    for k in range(n):
        (x1, y1), (x2, y2) = pts[k], pts[(k + 1) % n]
        lon = math.hypot(x2 - x1, y2 - y1)
        if lon < COUPURE + 0.3:
            continue
        horizontal = abs(y2 - y1) < 0.05 * lon
        score = (0 if horizontal else 100) + (y1 + y2) / 2
        if best is None or score < best:
            best, best_k = score, k
    k = best_k
    (x1, y1), (x2, y2) = pts[k], pts[(k + 1) % n]
    lon = math.hypot(x2 - x1, y2 - y1)
    a = (0.5 - COUPURE / 2 / lon)
    b = (0.5 + COUPURE / 2 / lon)
    pa = (x1 + (x2 - x1) * a, y1 + (y2 - y1) * a)
    pb = (x1 + (x2 - x1) * b, y1 + (y2 - y1) * b)
    chemin = [pb] + [pts[(k + 1 + i) % n] for i in range(n)] + [pa]
    return chemin


def tubes(ch):
    """Tracés des tubes d'un caractère (liste de polylignes ouvertes, en unités)."""
    s = forme(ch).buffer(-TUBE / 2, join_style='mitre').simplify(0.03)
    return [[(round(x, 3), round(y, 3)) for x, y in couper(a)] for a in anneaux(s)]


# ---------- Planche ----------
FOND = (11, 6, 24)
ROSE = (255, 79, 216)
CYAN = (92, 225, 255)


def poser_ligne(texte, x0, y0, S, shear):
    """Tracés en pixels d'un texte en ligne (y0 = ligne de base)."""
    out = []
    x = x0
    for ch in texte:
        if ch == ' ':
            x += 4 * S
            continue
        for t in TUBES[ch]:
            out.append([(x + (px + shear * (py - 5)) * S, y0 - py * S) for px, py in t])
        x += (G[ch][0] + GAP) * S
    return out


def largeur_ligne(texte):
    return sum(4 if c == ' ' else G[c][0] + GAP for c in texte) - GAP


def poser_colonne(texte, cx, y_haut, S, pas=11.6):
    out = []
    for i, ch in enumerate(texte):
        c = 'ー|' if ch == 'ー' else ch
        w = G[c][0]
        base = y_haut + (i * pas + 10) * S
        for t in TUBES[c]:
            out.append([(cx + (px - w / 2) * S, base - py * S) for px, py in t])
    return out


def allumer(img, traces, couleur, S):
    """Tube allumé : halo large flou, tube coloré, cœur presque blanc."""
    w_tube = max(2, int(TUBE * S))
    halo = Image.new('RGB', img.size, (0, 0, 0))
    d = ImageDraw.Draw(halo)
    for t in traces:
        d.line(t, fill=couleur, width=w_tube * 4, joint='curve')
    halo = halo.filter(ImageFilter.GaussianBlur(w_tube * 3))
    nette = Image.new('RGB', img.size, (0, 0, 0))
    d = ImageDraw.Draw(nette)
    coeur = tuple(int(c + (255 - c) * 0.65) for c in couleur)
    for t in traces:
        d.line(t, fill=couleur, width=w_tube, joint='curve')
    for t in traces:
        d.line(t, fill=coeur, width=max(1, w_tube // 3), joint='curve')
        # électrodes : petits bouts sombres aux coupures
        for (ex, ey) in (t[0], t[-1]):
            r = w_tube * 0.35
            d.ellipse([ex - r, ey - r, ex + r, ey + r], fill=(40, 40, 52))
    from PIL import ImageChops
    out = ImageChops.add(img, halo.point(lambda v: int(v * 0.4)))
    out = ImageChops.add(out, nette)
    return out


TUBES = {}


def main():
    out_dir = sys.argv[1]
    os.makedirs(out_dir, exist_ok=True)
    for ch in G:
        TUBES[ch] = tubes(ch)

    data = {
        'CAP': 10, 'TUBE': TUBE, 'GAP': GAP, 'SHEAR': SHEAR, 'ESPACE': 4,
        'glyphes': {ch: {'adv': G[ch][0], 'tubes': TUBES[ch]} for ch in G},
    }
    with open(os.path.join(out_dir, 'neon_glyphes.json'), 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False)

    Wp, Hp = 2000, 1400
    img = Image.new('RGB', (Wp, Hp), FOND)
    marge = 70
    S1 = 15
    titre = '24/7 RIFT-MART'
    img = allumer(img, poser_ligne(titre, marge, 60 + 10 * S1, S1, SHEAR), ROSE, S1)
    S2 = 7.5
    y = 60 + 10 * S1 + 60
    for ligne in ['ABCDEFGHIJKLM', 'NOPQRSTUVWXYZ', '0123456789 -/+·.']:
        y += 10 * S2 + 45
        img = allumer(img, poser_ligne(ligne, marge, y, S2, SHEAR), ROSE, S2)
    y += 10 * S2 + 60
    img = allumer(img, poser_ligne('リフトマート', marge, y, S2 * 1.2, 0), CYAN, S2 * 1.2)
    y += 50
    img = allumer(img, poser_ligne('RAMEN 24H', marge, y + 10 * S2, S2, SHEAR), (232, 160, 90), S2)
    # colonne verticale façon motel, à droite
    S3 = 7.5
    img = allumer(img, poser_colonne('リフトマート', Wp - 170, 260, S3), CYAN, S3)
    # forge : TETSU FORGE (orange) et フォージ empilé (cyan)
    img = allumer(img, poser_ligne('TETSU FORGE', marge, 1000 + 10 * S1, S1 * 0.7, SHEAR), (255, 122, 47), S1 * 0.7)
    img = allumer(img, poser_colonne('フォージ', Wp - 420, 260, S3 * 2), CYAN, S3 * 2)
    # déchetterie : KUZU YARD (vert acide) et ジャンク empilé (rose)
    img = allumer(img, poser_ligne('KUZU YARD', marge + 1100, 1000 + 10 * S1, S1 * 0.7, SHEAR), (155, 255, 58), S1 * 0.7)
    img = allumer(img, poser_colonne('ジャンク', Wp - 670, 260, S3 * 2), ROSE, S3 * 2)

    d = ImageDraw.Draw(img)
    try:
        f = ImageFont.truetype('arial.ttf', 18)
    except OSError:
        f = ImageFont.load_default()
    d.text((marge, Hp - 40), 'Police NEON (Riftborn) : double trait de tube, %d caractères' % len(G), fill=(120, 110, 150), font=f)
    img.save(os.path.join(out_dir, 'neon_planche.png'))

    # gros plan sans halo, pour juger le dessin
    S4 = 22
    plan = Image.new('RGB', (int((largeur_ligne(titre) + 4) * S4), 15 * S4), FOND)
    plan = allumer(plan, poser_ligne(titre, 2 * S4, 12 * S4, S4, SHEAR), ROSE, S4)
    plan.save(os.path.join(out_dir, 'neon_titre.png'))
    n = sum(len(t) - 1 for ch in '24/7RIFT-MART' for t in TUBES[ch])
    print('caractères', len(G), '- segments de tube dans 24/7 RIFT-MART :', n, '(~%d triangles en tube à 6 faces)' % (n * 12))


if __name__ == '__main__':
    main()
