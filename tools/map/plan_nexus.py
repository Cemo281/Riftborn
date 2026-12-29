"""Plan du Nexus « l'Éclair » (tour 10, T2c.27).

python tools/map/plan_nexus.py            -> vérifie le plan, dessine docs/NEXUS_PLAN.png
                                             et réécrit la section 0 (PLAN) de tools/map/nexus.luau
python tools/map/plan_nexus.py --sans-luau -> seulement les vérifications et le dessin

Coordonnées relatives au centre C = (-2000, 100, 0) : la statue est en (0, 0), X est, Z sud (nord = −Z).
Échelle du joueur (gabarit de T2c.27 à T2c.29) : le R6 fait 5 studs ≈ 1,75 m, donc 1 m ≈ 3 studs.
Une grande rue en zigzag du nord au sud (la Grand-Rue), une place ronde autour de la statue sur le coude
central, une rue à l'ouest (la Fêlure) vers l'entraînement. Chaque lieu ferme l'axe d'un segment : on le
voit au bout de la rue, l'angle du coude en cache une partie. Les îlots (immeubles) sont posés
automatiquement le long des rues et des places (graine fixe), puis le cœur des îlots et la ville
lointaine sont comblés.
Dépendances : Pillow, shapely.
"""
from __future__ import annotations

import heapq
import math
import sys
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw, ImageFont
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from shapely.geometry.polygon import orient

RACINE = Path(__file__).resolve().parents[2]
PNG = RACINE / 'docs' / 'NEXUS_PLAN.png'
LUAU = RACINE / 'tools' / 'map' / 'nexus.luau'
rng = Random(10)
sys.stdout.reconfigure(encoding='utf-8')
PI = math.pi
MARCHE = 16          # vitesse de marche du R6 (studs/s)

# --- Gabarit (studs) ------------------------------------------------------------------------
GRANDE_RUE = 22      # chaussée de la Grand-Rue (20 à 24)
TROTTOIR = 7         # chaque trottoir de la Grand-Rue (6 à 8)
RUELLE, TROTTOIR_RUELLE = 14, 4   # la Fêlure, rue secondaire vers l'entraînement
VENELLE = 10         # venelles et impasses (9 à 12), sans trottoir
PLACE_R = 38         # rayon de la place ronde (dallage), statue au centre
# Hauteurs des immeubles : rez-de-chaussée 12 + étages de 9,5
def etages(a, b):
    return (round(12 + a * 9.5), round(12 + b * 9.5))
HAUTEURS = {'Habitat': etages(3, 6), 'Commerce': etages(2, 4), 'Industrie': etages(1, 2),
            'Coeur': etages(2, 3), 'Lointain': (110, 230)}
LARGEURS = (18, 34)  # façade d'un immeuble (6 à 11 m)
PROFONDEURS = (26, 44)


def unite(v):
    L = math.hypot(*v)
    return (v[0] / L, v[1] / L)


def ajoute(p, v, k=1.0):
    return (p[0] + v[0] * k, p[1] + v[1] * k)


# --- Tracé de l'Éclair ----------------------------------------------------------------------
# Coudes de la Grand-Rue (choisis le 18/12, zigzag nord resserré : Terminal ≈ 10 s de la statue).
C = (0.0, 0.0)
B = ajoute(C, unite((-45, -78)), 76)          # coude nord-ouest (Forge dans l'axe C→B)
A = ajoute(B, unite((60, -62)), 56)           # bout nord (Terminal dans l'axe B→A)
D = (52.0, 72.0)                               # coude sud-est (RIFT-MART dans l'axe C→D)
E = (-12.0, 138.0)                             # bout sud (KUZU YARD dans l'axe D→E)
FELURE = [C, (-55, 4), (-75, 22), (-118, 22)]  # vers l'entraînement


def axe_bout(p0, p1):
    return unite((p1[0] - p0[0], p1[1] - p0[1]))


def exterieur(d1, d2):
    """Côté extérieur d'un coude (opposé au virage) : normale à d1, du côté opposé à d2."""
    n = (-d1[1], d1[0])
    return n if n[0] * d2[0] + n[1] * d2[1] < 0 else (-n[0], -n[1])


def angle_facade(nx: float, nz: float) -> float:
    """Angle tel que le −Z local (LookVector) pointe vers (nx, nz)."""
    return math.atan2(-nx, -nz)


def lieu_au_bout(coude, d, recul, emprise, decale=(0, 0), k=0.0):
    """Lieu qui ferme l'axe d : façade à `recul` du coude, tournée vers lui, décalé de k sur `decale`."""
    front = ajoute(ajoute(coude, d, recul), decale, k)
    centre = ajoute(front, d, emprise[1] / 2)
    return (round(centre[0], 1), 0, round(centre[1], 1)), angle_facade(-d[0], -d[1]), emprise, front


DEMI = GRANDE_RUE / 2 + TROTTOIR
dCB, dBA, dCD, dDE = axe_bout(C, B), axe_bout(B, A), axe_bout(C, D), axe_bout(D, E)
dF = axe_bout(FELURE[-2], FELURE[-1])
# Emprises à la nouvelle échelle : modèles Blender ×1,5 environ (porte de quai, vitrine, guérite au gabarit).
LIEUX_CALC = {
    'Portes': lieu_au_bout(A, dBA, DEMI + 6, (124, 56)),
    'Forge': lieu_au_bout(B, dCB, DEMI + 12, (72, 66), exterieur(dCB, dBA), 14),
    'Boutique': lieu_au_bout(D, dCD, DEMI + 10, (60, 34), exterieur(dCD, dDE), 10),
    'Casse': lieu_au_bout(E, dDE, DEMI + 4, (84, 64)),
    'Entrainement': lieu_au_bout(FELURE[-1], dF, RUELLE / 2 + TROTTOIR_RUELLE + 10, (64, 64)),
}
LIEUX = {'Fontaine': ((0, 0, 0), PI, (22, 22))}
for n, (c, a, e, _) in LIEUX_CALC.items():
    LIEUX[n] = (c, a, e)

# Rues : nom, genre, largeur de chaussée, trottoir de chaque côté, points (x, z).
RUES = [
    ('Grand-Rue', 'rue', GRANDE_RUE, TROTTOIR, [A, B, C, D, E]),
    ('Rue de la Fêlure', 'rue', RUELLE, TROTTOIR_RUELLE, FELURE),
    # impasses : elles finissent contre une façade (jamais sur le vide)
    ('Impasse des Lanternes', 'venelle', VENELLE, 0, [(30, 40), (66, 16)]),
    ('Impasse du Linge', 'venelle', VENELLE, 0, [(-22, -38), (16, -60)]),
    ('Impasse des Cuves', 'venelle', VENELLE, 0, [(-60, 6), (-66, -34)]),
    ('Impasse du Bouilleur', 'venelle', VENELLE, 0, [(22, 104), (56, 132)]),
]


def parvis(coude, front, d, largeur):
    """Dallage entre le coude et la façade d'un lieu (au moins la largeur de la rue)."""
    n = (-d[1], d[0])
    a, b = ajoute(coude, d, -2), ajoute(front, d, -0.4)
    w = largeur / 2
    return [ajoute(a, n, w), ajoute(b, n, w), ajoute(b, n, -w), ajoute(a, n, -w)]


def parvis_lieu(nom, coude, d, largeur):
    c, a, e, front = LIEUX_CALC[nom]
    # le parvis couvre la rue et la façade du lieu (2 studs de moins de chaque côté)
    return parvis(coude, front, d, max(largeur, e[0] - 4) if nom in ('Portes', 'Casse') else largeur)


cercle = Point(C).buffer(PLACE_R, quad_segs=24)
PLACES = [
    ('Place de la Statue', list(cercle.exterior.coords)[:-1]),
    ('Parvis du Terminal', parvis_lieu('Portes', A, dBA, 2 * DEMI)),
    ('Cour de la Forge', parvis_lieu('Forge', B, dCB, 2 * DEMI)),
    ('Seuil du Konbini', parvis_lieu('Boutique', D, dCD, 2 * DEMI)),
    ('Seuil de la Casse', parvis_lieu('Casse', E, dDE, 2 * DEMI)),
    ('Seuil de la Cour', parvis_lieu('Entrainement', FELURE[-1], dF, RUELLE + 2 * TROTTOIR_RUELLE)),
]
SPAWN_R = 27
_t = unite((LIEUX['Portes'][0][0], LIEUX['Portes'][0][2]))
DEPART = dict(spawn=(round(-_t[0] * SPAWN_R, 1), 0, round(-_t[1] * SPAWN_R, 1)), regard=(0, 0, 0))


def quartier(x: float, z: float) -> str:
    """Genre d'immeuble : ateliers près de la forge et de la casse, commerces autour de la place et du konbini."""
    if (x < -40 and z < -60) or (x < -50 and z > 90) or z > 150:
        return 'Industrie'
    if math.hypot(x, z) < 80 or math.hypot(x - 80, z - 110) < 50:
        return 'Commerce'
    return 'Habitat'


# --- Géométrie ------------------------------------------------------------------------------
def axes(angle: float):
    """Axes X et Z locaux d'un repère CFrame.Angles(0, angle, 0), en (x, z) monde."""
    return (math.cos(angle), -math.sin(angle)), (math.sin(angle), math.cos(angle))


def rect(cx: float, cz: float, angle: float, sx: float, sz: float) -> Polygon:
    ex, ez = axes(angle)
    pts = []
    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        pts.append((cx + ex[0] * a * sx / 2 + ez[0] * b * sz / 2, cz + ex[1] * a * sx / 2 + ez[1] * b * sz / 2))
    return Polygon(pts)


def emprise_de_rue(larg, trot, pts):
    marge = larg / 2 + (trot if trot else 0.5)
    morceaux = [LineString(pts).buffer(marge, cap_style='flat', join_style='round')]
    for p in (pts[0], pts[-1]):
        morceaux.append(Point(p).buffer(marge))
    return unary_union(morceaux)


emprise_rue = [emprise_de_rue(larg, trot, pts) for _, _, larg, trot, pts in RUES]
places = [Polygon(c) for _, c in PLACES]
marchable = unary_union(emprise_rue + places)
lieux_poly = {n: rect(c[0], c[2], a, e[0], e[1]) for n, (c, a, e) in LIEUX.items()}
lieux_union = unary_union([p for n, p in lieux_poly.items() if n != 'Fontaine'])
interdit = unary_union([marchable.buffer(0.3), lieux_union.buffer(1.0)])
tout = unary_union([marchable, lieux_union])
bx = tout.bounds
# la ville jouable suit le tracé : une épaisseur d'immeubles (≈ 50) autour des rues et des lieux, puis la ville lointaine
LIMITE = tout.buffer(52, quad_segs=4).simplify(2)
MONDE = int(max(abs(v) for v in LIMITE.bounds) + 110)

# --- Îlots : immeubles le long des rues et des places ----------------------------------------
ilots: list[dict] = []
bati = []


def essaie(cx, cz, ang, sx, sz, genre=None):
    poly = rect(cx, cz, ang, sx, sz)
    if not LIMITE.contains(poly):
        return False
    if poly.intersects(interdit):
        return False
    for b in bati:
        if poly.intersection(b).area > 0.6:
            return False
    bati.append(poly)
    g = genre or quartier(cx, cz)
    lo, hi = HAUTEURS[g]
    ilots.append(dict(centre=(cx, cz), taille=(sx, sz), angle=ang, genre=g, hauteur=(lo, hi), poly=poly))
    return True


def border(p0, p1, decalage, cote):
    """Pose des immeubles le long du segment p0→p1, du côté `cote` (+1 gauche, −1 droite), à `decalage` de l'axe."""
    dx, dz = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(dx, dz)
    if L < 8:
        return
    ux, uz = dx / L, dz / L
    nx, nz = -uz * cote, ux * cote          # normale vers les immeubles
    ang = angle_facade(-nx, -nz)            # façade tournée vers la rue
    t = -6.0
    while t < L + 6:
        w = rng.uniform(*LARGEURS)
        recul = rng.choice((0, 0, 0, 1.0, 2.0, 3.0))
        pose = False
        for d in (rng.uniform(*PROFONDEURS), 24, 16):
            for ww in (w, w * 0.7, 12):
                if ww < 11:
                    continue
                o = decalage + recul + d / 2
                cx = p0[0] + ux * (t + ww / 2) + nx * o
                cz = p0[1] + uz * (t + ww / 2) + nz * o
                if essaie(cx, cz, ang, ww, d):
                    t += ww
                    pose = True
                    break
            if pose:
                break
        if not pose:
            t += 2


for nom, genre, larg, trot, pts in RUES:
    marge = larg / 2 + (trot if trot else 0.5) + 0.4
    for i in range(len(pts) - 1):
        for cote in (1, -1):
            border(pts[i], pts[i + 1], marge, cote)
for nom, contour in PLACES:
    poly = orient(Polygon(contour), sign=1.0)
    c = list(poly.exterior.coords)
    for i in range(len(c) - 1):
        border(c[i], c[i + 1], 0.7, -1)
# autour des lieux (sauf la fontaine) : ateliers et entrepôts serrés sur les côtés sans façade
for n, (c, a, e) in LIEUX.items():
    if n == 'Fontaine':
        continue
    poly = orient(lieux_poly[n].buffer(1.2, join_style='mitre'), sign=1.0)
    cc = list(poly.exterior.coords)
    for i in range(len(cc) - 1):
        border(cc[i], cc[i + 1], 0.2, -1)

# cœur des îlots : ce qui reste entre les immeubles de rue, comblé par des blocs plus bas (vus d'en haut)
CASE = 8
x0, z0, x1, z1 = LIMITE.bounds
nx_c, nz_c = int((x1 - x0) // CASE), int((z1 - z0) // CASE)
bati_union = unary_union(bati)
libre = [[False] * nz_c for _ in range(nx_c)]
for i in range(nx_c):
    for j in range(nz_c):
        cell = box(x0 + i * CASE, z0 + j * CASE, x0 + (i + 1) * CASE, z0 + (j + 1) * CASE)
        libre[i][j] = LIMITE.contains(cell) and not cell.intersects(interdit) and cell.intersection(bati_union).area < 1
for i in range(nx_c):
    for j in range(nz_c):
        if not libre[i][j]:
            continue
        w = 1
        while i + w < nx_c and w < 6 and libre[i + w][j]:
            w += 1
        h = 1
        while j + h < nz_c and h < 6 and all(libre[i + k][j + h] for k in range(w)):
            h += 1
        for a in range(w):
            for b in range(h):
                libre[i + a][j + b] = False
        if w * h < 2:
            continue
        cx, cz = x0 + (i + w / 2) * CASE, z0 + (j + h / 2) * CASE
        ilots.append(dict(centre=(cx, cz), taille=(w * CASE, h * CASE), angle=0.0, genre='Coeur',
                          hauteur=HAUTEURS['Coeur'], poly=rect(cx, cz, 0, w * CASE, h * CASE), coeur=True))

# ville lointaine : tours au-delà des bords, façade vers le centre
for k in range(500):
    x, z = rng.uniform(-MONDE, MONDE), rng.uniform(-MONDE, MONDE)
    if LIMITE.buffer(8).contains(Point(x, z)):
        continue
    s = rng.uniform(34, 56)
    L = math.hypot(x, z)
    ang = angle_facade(-x / L, -z / L)
    poly = rect(x, z, ang, s, s * 0.85)
    if poly.intersects(LIMITE.buffer(4)):
        continue
    if any(poly.buffer(6).intersects(il['poly']) for il in ilots if il['genre'] == 'Lointain'):
        continue
    lo, hi = HAUTEURS['Lointain']
    ilots.append(dict(centre=(x, z), taille=(s, s * 0.85), angle=ang, genre='Lointain', hauteur=(lo, hi), poly=poly))


# façades : normales des côtés de l'îlot qui donnent sur une rue, une place ou un lieu (à 3 studs)
def facades(il) -> list[tuple[float, float]]:
    if il.get('coeur'):
        return []
    ex, ez = axes(il['angle'])
    if il['genre'] == 'Lointain':
        return [(-ez[0], -ez[1])]
    cx, cz = il['centre']
    sx, sz = il['taille']
    res = []
    for (nx, nz), demi in (((-ez[0], -ez[1]), sz / 2), ((ez[0], ez[1]), sz / 2), ((ex[0], ex[1]), sx / 2), ((-ex[0], -ex[1]), sx / 2)):
        p = Point(cx + nx * (demi + 3), cz + nz * (demi + 3))
        if marchable.contains(p) or lieux_union.buffer(2).contains(p):
            res.append((nx, nz))
    return res


for il in ilots:
    il['facades'] = facades(il)

# --- Retouche du quartier de la forge (T2c.29h) ----------------------------------------------
# TETSU FORGE est parallèle au segment B→A qui passe devant elle, avec une cour ouverte à sa gauche.
# Faite après la pose automatique : le tirage, donc le reste de la ville, ne change pas. Chaque îlot déplacé
# garde son rang et son état d'origine (`avant`), que nexus.luau rejoue pour garder ses propres tirages.
# Repère local : u le long de la rue (B→A), n vers la forge, origine au coude B.
FU = dBA
FN = exterieur(dBA, axe_bout(B, C))
FORGE_U, FORGE_N = 2, 38      # milieu de la forge ; début de son emprise (façade 6 studs plus loin)
COUR_G, COUR_FOND = -56, 51.5   # bord gauche et fond de la cour


def local(u, n):
    return (B[0] + FU[0] * u + FN[0] * n, B[1] + FU[1] * u + FN[1] * n)


A_RUE = angle_facade(-FN[0], -FN[1])      # façade vers la rue
A_COUR = angle_facade(FU[0], FU[1])       # façade vers la cour et la halle
FORGE_L = LIEUX['Forge'][2]
_c = local(FORGE_U, FORGE_N + FORGE_L[1] / 2)
LIEUX['Forge'] = ((round(_c[0], 1), 0, round(_c[1], 1)), A_RUE, FORGE_L)
_g, _d = FORGE_U - FORGE_L[0] / 2, FORGE_U + FORGE_L[0] / 2
cours = [
    ('Cour de la Forge', [local(COUR_G, 8.4), local(_d, 8.4), local(_d, FORGE_N - 0.4), local(COUR_G, FORGE_N - 0.4)]),
    ('Cour du Marteau', [local(COUR_G, FORGE_N - 0.4), local(_g - 0.4, FORGE_N - 0.4), local(_g - 0.4, COUR_FOND), local(COUR_G, COUR_FOND)]),
    # l'impasse des Cuves débouche dans la cour : deuxième accès, depuis la rue de la Fêlure
    ('Passage des Cuves', [local(-49, 0), local(-37.5, 0), local(-37.5, 8.4), local(-49, 8.4)]),
]
PLACES = [p for p in PLACES if p[0] != 'Cour de la Forge']
PLACES[2:2] = cours
places = [Polygon(c) for _, c in PLACES]
marchable = unary_union(emprise_rue + places)
lieux_poly['Forge'] = rect(_c[0], _c[1], A_RUE, *FORGE_L)
lieux_union = unary_union([p for n, p in lieux_poly.items() if n != 'Fontaine'])
_fond = FORGE_N + FORGE_L[1] + 1
_bord = _g - 1.2
_s = axe_bout(B, C)                       # le long du segment C→B
_imm4 = (-48.88, -31.89)                 # immeuble voisin sur ce segment
RETOUCHES = {
    # (centre d'origine) : centre, angle, taille (None = inchangée)
    (-94.15, -40.69): (local(COUR_G - 12.4, 18.6), A_COUR, (26.48, 24)),
    (-79, -62.63): (local(COUR_G - 8.4, 42), A_COUR, (19.5, 16)),
    (-62.55, -51.61): (ajoute(_imm4, _s, -16.1), -1.0475, None),
    (-108.38, -68.96): (local(_bord - 15.2, COUR_FOND + 8.4), A_RUE, None),
    (-126.86, -87.61): (local(_bord - 14.8, COUR_FOND + 27), A_COUR, None),
    (-144.01, -104.12): (local(_bord - 20.4, COUR_FOND + 50), A_COUR, None),
    (-151.1, -129.07): (local(_bord - 15.1, COUR_FOND + 75.4), A_COUR, None),
    (-126.38, -147.99): (local(-18, _fond + 18.1), A_RUE, None),
    (-100.74, -162.33): (local(11.6, _fond + 17.7), A_RUE, None),
    (-81.77, -177.62): (local(35.9, _fond + 21.5), A_RUE, None),
}
for (ox, oz), (c, a, t) in RETOUCHES.items():
    il = next(i for i in ilots if math.hypot(i['centre'][0] - ox, i['centre'][1] - oz) < 0.02)
    il['avant'] = dict(il)
    il.update(centre=c, angle=a, taille=t or il['taille'])
    il['poly'] = rect(*c, a, *il['taille'])
    il['facades'] = facades(il)
_touches = [il for il in ilots if 'avant' in il]
for il in _touches:
    for b in ilots:
        x = il['poly'].intersection(b['poly']).area if b is not il else 0
        if x > 1:
            print(f"  chevauchement {x:.0f} : {il['genre']} ({il['centre'][0]:.0f}, {il['centre'][1]:.0f}) / {b['genre']} ({b['centre'][0]:.0f}, {b['centre'][1]:.0f})")

# --- Départ et orbite de l'écran titre -------------------------------------------------------
sx, _, sz = DEPART['spawn']
cible = (0, 14, 0)
ORBIT_RAYON = 100
haut_max = max(il['hauteur'][1] for il in ilots
               if il['genre'] != 'Lointain' and il['poly'].distance(Point(cible[0], cible[2])) < ORBIT_RAYON + 12)
ORBIT_HAUTEUR = haut_max + 20 - cible[1]

# --- Vérifications ---------------------------------------------------------------------------
erreurs = []
carre = box(sx - 7, sz - 7, sx + 7, sz + 7)
if not marchable.contains(carre):
    erreurs.append('spawn : le carré 14 × 14 sort des rues et places')
if any(carre.intersects(il['poly']) for il in ilots) or any(carre.intersects(p) for p in lieux_poly.values()):
    erreurs.append('spawn : un immeuble ou un lieu touche le carré 14 × 14')
for il in ilots:
    if il['poly'].intersection(marchable).area > 0.5:
        erreurs.append(f"îlot sur une rue en ({il['centre'][0]:.0f}, {il['centre'][1]:.0f})")
for n, p in lieux_poly.items():
    if n != 'Fontaine' and p.intersection(marchable).area > 1:
        erreurs.append(f'lieu {n} sur une rue ({p.intersection(marchable).area:.0f} studs²)')
for n1, p1 in lieux_poly.items():
    for n2, p2 in lieux_poly.items():
        if n1 < n2 and p1.intersects(p2):
            erreurs.append(f'lieux {n1} et {n2} se chevauchent')
for nom, genre, larg, trot, pts in RUES:
    if LineString(pts).intersects(lieux_poly['Casse'].buffer(-1)):
        erreurs.append(f'{nom} traverse la casse')
if not LIMITE.buffer(-30).contains(marchable):
    erreurs.append('une rue ou une place approche le bord de la carte')
# gabarit : largeurs des rues
for nom, genre, larg, trot, pts in RUES:
    if nom == 'Grand-Rue' and not (20 <= larg <= 24 and 6 <= trot <= 8):
        erreurs.append('Grand-Rue hors gabarit (chaussée 20-24, trottoirs 6-8)')
    if genre == 'venelle' and not 9 <= larg <= 12:
        erreurs.append(f'{nom} hors gabarit (venelle 9-12)')

# distances à pied : plus court chemin sur une grille de 2 studs, 16 voisins (erreur < 3 %)
PAS = 2
bx0, bz0, bx1, bz1 = LIMITE.bounds
W, H = int((bx1 - bx0) / PAS), int((bz1 - bz0) / PAS)
pieton = marchable.buffer(-1.5)        # le joueur ne frôle pas les murs
ok = [[pieton.contains(Point(bx0 + (i + .5) * PAS, bz0 + (j + .5) * PAS)) for j in range(H)] for i in range(W)]
VOISINS = [(a, b) for a in range(-2, 3) for b in range(-2, 3) if (a, b) != (0, 0) and math.gcd(abs(a), abs(b)) == 1]


def case(x, z):
    return int((x - bx0) / PAS), int((z - bz0) / PAS)


def distances(depart):
    i0, j0 = case(*depart)
    dist = {(i0, j0): 0.0}
    tas = [(0.0, i0, j0)]
    while tas:
        d, i, j = heapq.heappop(tas)
        if d > dist.get((i, j), 1e18):
            continue
        for a, b in VOISINS:
            u, v = i + a, j + b
            if not (0 <= u < W and 0 <= v < H and ok[u][v]):
                continue
            if abs(a) == 2 or abs(b) == 2:      # le pas long ne doit pas sauter un mur
                if not ok[i + (a // 2 if abs(a) == 2 else 0)][j + (b // 2 if abs(b) == 2 else 0)]:
                    continue
            nd = d + math.hypot(a, b) * PAS
            if nd < dist.get((u, v), 1e18):
                dist[(u, v)] = nd
                heapq.heappush(tas, (nd, u, v))
    return dist


devants = {}
for n, (c, a, e) in LIEUX.items():
    if n == 'Fontaine':
        continue
    ex, ez = axes(a)
    devants[n] = (c[0] - ez[0] * (e[1] / 2 + 3), c[2] - ez[1] * (e[1] / 2 + 3))   # 3 studs devant la façade
d_statue = distances((0, PLACE_R - 22))          # devant la statue (au bord de la fontaine)
d_spawn = distances((sx, sz))
longueurs, depuis_spawn = {}, {}
for n, (fx, fz) in devants.items():
    k = case(fx, fz)
    if k not in d_spawn:
        erreurs.append(f'{n} : devant de la façade ({fx:.0f}, {fz:.0f}) non relié au spawn')
        continue
    longueurs[n] = d_statue[k] + (PLACE_R - 22)   # depuis le centre de la statue
    depuis_spawn[n] = d_spawn[k]
if 'Portes' in longueurs and not 140 <= longueurs['Portes'] <= 180:
    erreurs.append(f"Terminal à {longueurs['Portes']:.0f} studs de la statue (viser ≈ 160)")

# --- Dessin ----------------------------------------------------------------------------------
ECH = 2.0
MARGE_G, MARGE_H = 70, 110
TAILLE = int(2 * MONDE * ECH)
img = Image.new('RGB', (TAILLE + MARGE_G + 440, TAILLE + MARGE_H + 40), '#0F1622')
dr = ImageDraw.Draw(img)


def police(t, gras=True):
    for f in (('C:/Windows/Fonts/segoeuib.ttf' if gras else 'C:/Windows/Fonts/segoeui.ttf'), 'C:/Windows/Fonts/arialbd.ttf'):
        try:
            return ImageFont.truetype(f, t)
        except OSError:
            pass
    return ImageFont.load_default()


def px(x, z):
    return (MARGE_G + (x + MONDE) * ECH, MARGE_H + (z + MONDE) * ECH)


def poly_draw(p, fill, outline=None, w=1):
    if p.is_empty:
        return
    for g in getattr(p, 'geoms', [p]):
        dr.polygon([px(x, z) for x, z in g.exterior.coords], fill=fill, outline=outline, width=w)


COUL = dict(Habitat='#526E89', Commerce='#D89557', Industrie='#985D51', Coeur='#3A4658', Lointain='#2C3A4C',
            Rue='#364454', Trottoir='#8C96A0', Venelle='#4F6070', Place='#CEC4AB', Lieu='#F1C641',
            Portes='#C08AFB', Spawn='#39F5BF', Fond='#1B232E')
dr.rectangle([px(-MONDE, -MONDE), px(MONDE, MONDE)], fill=COUL['Fond'])
poly_draw(LIMITE, '#222C38')
for il in ilots:
    if il['genre'] == 'Lointain':
        poly_draw(il['poly'], COUL['Lointain'], '#3A4A5E')
for nom, genre, larg, trot, pts in RUES:
    if trot:
        poly_draw(LineString(pts).buffer(larg / 2 + trot, cap_style='flat', join_style='round'), COUL['Trottoir'])
for nom, genre, larg, trot, pts in RUES:
    poly_draw(LineString(pts).buffer(larg / 2, cap_style='flat', join_style='round'),
              COUL['Rue'] if genre == 'rue' else COUL['Venelle'])
for nom, contour in PLACES:      # les places et parvis sont dallés par-dessus la chaussée
    poly_draw(Polygon(contour), COUL['Place'])
for il in ilots:
    if il['genre'] == 'Lointain':
        continue
    poly_draw(il['poly'], COUL[il['genre']], '#1B232E')
    cx, cz = il['centre']
    ex, ez = axes(il['angle'])
    for nx, nz in il['facades']:
        avant = abs(nx * ez[0] + nz * ez[1]) > 0.5
        demi = il['taille'][1] / 2 if avant else il['taille'][0] / 2
        lat = il['taille'][0] / 2 if avant else il['taille'][1] / 2
        ox, oz = cx + nx * (demi - 0.8), cz + nz * (demi - 0.8)
        tx, tz = -nz, nx
        dr.line([px(ox - tx * (lat - 2), oz - tz * (lat - 2)), px(ox + tx * (lat - 2), oz + tz * (lat - 2))], fill='#E8E4D8', width=2)
for n, p in lieux_poly.items():
    if n == 'Fontaine':
        dr.ellipse([px(-11, -11), px(11, 11)], fill=COUL['Lieu'], outline='#FFFFFF', width=2)
        continue
    poly_draw(p, COUL['Portes'] if n == 'Portes' else COUL['Lieu'], '#FFFFFF', 2)
    c, a, e = LIEUX[n]
    ex, ez = axes(a)
    f0 = (c[0] - ez[0] * e[1] / 2, c[2] - ez[1] * e[1] / 2)
    dr.line([px(*f0), px(f0[0] - ez[0] * 10, f0[1] - ez[1] * 10)], fill='#FFFFFF', width=3)
# axes de vue : chaque segment qui part de la place, prolongé jusqu'au lieu qu'il montre
for p0, p1 in ((C, B), (C, D), (B, A), (D, E)):
    d = axe_bout(p0, p1)
    dr.line([px(*p0), px(*ajoute(p1, d, 60))], fill='#FF4FD8', width=1)
# spawn, vue de départ vers la statue et le Terminal
dr.rectangle([px(sx - 6, sz - 6), px(sx + 6, sz + 6)], outline=COUL['Spawn'], width=3)
porte = LIEUX['Portes'][0]
dr.line([px(sx, sz), px(porte[0], porte[2])], fill=COUL['Spawn'], width=1)
dr.ellipse([px(-ORBIT_RAYON, -ORBIT_RAYON), px(ORBIT_RAYON, ORBIT_RAYON)], outline='#5CE1FF', width=1)
# noms
f_lieu, f_rue, f_titre, f_leg = police(18), police(13, False), police(34), police(17)
NOMS = {'Entrainement': 'ENTRAÎNEMENT', 'Casse': 'KUZU YARD', 'Forge': 'TETSU FORGE',
        'Boutique': 'RIFT-MART', 'Portes': 'TERMINAL DES FAILLES', 'Fontaine': 'STATUE'}
for n, p in lieux_poly.items():
    c = p.centroid
    dr.text(px(c.x, c.y + (16 if n == 'Fontaine' else 0)), NOMS[n], font=f_lieu, fill='#101010', anchor='mm')
for nom, genre, larg, trot, pts in RUES:
    ls = LineString(pts)
    for t in ((0.2, 0.78) if nom == 'Grand-Rue' else (0.5,)):
        m = ls.interpolate(t, normalized=True)
        dr.text(px(m.x, m.y), nom, font=f_rue, fill='#FFFFFF', anchor='mm', stroke_width=2, stroke_fill='#1B232E')
for v in range(-(MONDE // 50) * 50, MONDE + 1, 50):
    dr.text((px(v, -MONDE)[0], MARGE_H - 18), str(v), font=f_rue, fill='#AAB4C0', anchor='mm')
    dr.text((MARGE_G - 30, px(0, v)[1]), str(v), font=f_rue, fill='#AAB4C0', anchor='mm')
dr.text((MARGE_G, 30), "NEXUS  /  L'ÉCLAIR", font=f_titre, fill='#FFFFFF')
dr.text((MARGE_G + 380, 42), 'tour 10, à l\'échelle du joueur (R6 = 5 studs, 1 m ≈ 3 studs)', font=f_leg, fill='#5CE1FF')
lx = MARGE_G + TAILLE + 30
y = MARGE_H
dr.text((lx, y), 'N ↑  −Z     X → E', font=f_leg, fill='#FFFFFF')
y += 40
for k, lab in (('Habitat', 'Habitat (3-6 étages)'), ('Commerce', 'Commerces (2-4)'), ('Industrie', 'Ateliers (1-2)'),
               ('Coeur', "Cœur d'îlot (bas)"), ('Lointain', 'Ville lointaine'), ('Rue', 'Chaussée'),
               ('Trottoir', 'Trottoirs'), ('Venelle', 'Venelles, impasses'), ('Place', 'Places, parvis'),
               ('Lieu', 'Lieux de jeu'), ('Portes', 'Terminal des Failles')):
    dr.rectangle([lx, y, lx + 26, y + 18], fill=COUL[k])
    dr.text((lx + 36, y - 2), lab, font=f_leg, fill='#FFFFFF')
    y += 28
dr.text((lx, y + 4), 'Trait blanc = façade', font=f_leg, fill='#FFFFFF')
y += 30
dr.text((lx, y), 'Trait rose = axe de vue de chaque segment', font=f_leg, fill='#FF4FD8')
y += 26
dr.text((lx, y), 'Carré vert = spawn, trait = vers le Terminal', font=f_leg, fill=COUL['Spawn'])
y += 26
dr.text((lx, y), f'Cercle cyan = orbite titre ({ORBIT_RAYON}, h {ORBIT_HAUTEUR:.0f})', font=f_leg, fill='#5CE1FF')
y += 40
dr.text((lx, y), f'Gabarit : Grand-Rue {GRANDE_RUE} + 2 × {TROTTOIR}', font=f_leg, fill='#FFFFFF')
y += 24
dr.text((lx, y), f'Fêlure {RUELLE} + 2 × {TROTTOIR_RUELLE}, venelles {VENELLE}', font=f_leg, fill='#FFFFFF')
y += 24
dr.text((lx, y), f'Place ronde r {PLACE_R}', font=f_leg, fill='#FFFFFF')
y += 40
dr.text((lx, y), 'À pied depuis la statue (s à 16/s)', font=f_leg, fill='#FFFFFF')
y += 28
for n in ('Portes', 'Forge', 'Boutique', 'Entrainement', 'Casse'):
    if n in longueurs:
        dr.text((lx, y), f'{NOMS[n]} : {longueurs[n]:.0f}  ({longueurs[n] / MARCHE:.1f} s)', font=f_leg, fill='#D8DEE6')
        y += 24
y += 20
nb = {g: sum(1 for il in ilots if il['genre'] == g) for g in HAUTEURS}
dr.text((lx, y), f"Îlots : {len(ilots)}", font=f_leg, fill='#FFFFFF')
y += 24
for g, k in nb.items():
    dr.text((lx, y), f'  {g} : {k}', font=f_leg, fill='#D8DEE6')
    y += 22
y += 20
dr.line([(lx, y), (lx + 100 * ECH, y)], fill='#FFFFFF', width=3)
dr.text((lx, y + 8), '0', font=f_rue, fill='#FFFFFF')
dr.text((lx + 100 * ECH, y + 8), '100 studs ≈ 33 m', font=f_rue, fill='#FFFFFF', anchor='ma')
if erreurs:
    dr.text((MARGE_G, TAILLE + MARGE_H + 6), 'ERREURS : ' + ' ; '.join(erreurs)[:180], font=f_rue, fill='#FF3B5C')
img.save(PNG)


# --- Section 0 du Luau -------------------------------------------------------------------------
def f(v):
    s = f'{v:.2f}'.rstrip('0').rstrip('.')
    return '0' if s in ('-0', '') else s


def v2(p):
    return f'Vector2.new({f(p[0])}, {f(p[1])})'


def v3(p):
    return f'Vector3.new({f(p[0])}, {f(p[1])}, {f(p[2])})'


def ang(a):
    for k, t in ((PI, 'math.pi'), (-PI, '-math.pi'), (PI / 2, 'math.pi / 2'), (-PI / 2, '-math.pi / 2'), (0, '0')):
        if abs(a - k) < 1e-9:
            return t
    return f'{a:.4f}'


def ilot_luau(il):
    fac = ', '.join(f'Vector3.new({f(nx)}, 0, {f(nz)})' for nx, nz in il['facades'])
    avant = f', avant = {ilot_luau(il["avant"])}' if 'avant' in il else ''
    return (f'{{ centre = {v2(il["centre"])}, taille = {v2(il["taille"])}, angle = {ang(il["angle"])}, genre = "{il["genre"]}", '
            f'hauteur = {{ {il["hauteur"][0]}, {il["hauteur"][1]} }}, facades = {{ {fac} }}{avant} }}')


L = []
L.append('PLAN.rues = {')
for nom, genre, larg, trot, pts in RUES:
    L.append(f'\t{{ nom = "{nom}", genre = "{genre}", largeur = {f(larg)}, trottoir = {f(trot)}, points = {{ {", ".join(v2(p) for p in pts)} }} }},')
for nom, contour in PLACES:
    if nom == 'Place de la Statue':
        L.append(f'\t{{ nom = "{nom}", genre = "place", largeur = 0, trottoir = 0, points = {{ {v2(C)} }}, rayon = {PLACE_R} }},')
    else:
        L.append(f'\t{{ nom = "{nom}", genre = "place", largeur = 0, trottoir = 0, points = {{ {", ".join(v2(p) for p in contour)} }} }},')
L.append('}')
L.append('PLAN.lieux = {')
for n, (c, a, e) in LIEUX.items():
    L.append(f'\t{n} = {{ centre = {v3(c)}, angle = {ang(a)}, emprise = {v2(e)} }},')
L.append('}')
L.append('-- genre "Coeur" = cœur d\'îlot sans façade (blocs bas vus d\'en haut) ; "Lointain" = hors de la ville jouable')
L.append('PLAN.ilots = {')
for il in ilots:
    L.append(f'\t{ilot_luau(il)},')
L.append('}')
L.append('PLAN.depart = {')
L.append(f'\tspawn = {v3(DEPART["spawn"])},')
L.append(f'\tregard = {v3(DEPART["regard"])},')
L.append(f'\tcible = {v3(cible)},')
L.append(f'\torbitRayon = {ORBIT_RAYON},')
L.append(f'\torbitHauteur = {f(ORBIT_HAUTEUR)},')
L.append('}')
L.append(f'PLAN.trottoir = {f(TROTTOIR)} -- trottoir de la Grand-Rue (chaque rue porte aussi le sien : rue.trottoir)')
L.append(f'PLAN.gabarit = {{ rdc = 12, etage = 9.5, porte = Vector2.new(3, 7), auvent = 9, comptoir = 3, fenetre = Vector2.new(4, 5), allege = 3, '
         f'marche = Vector2.new(0.6, 1), fourgon = Vector2.new(15, 7), lampadaire = 15 }} -- studs (R6 = 5)')
L.append(f'PLAN.limite = {{ min = Vector2.new({f(LIMITE.bounds[0])}, {f(LIMITE.bounds[1])}), max = Vector2.new({f(LIMITE.bounds[2])}, {f(LIMITE.bounds[3])}) }} -- ville jouable')
L.append(f'PLAN.contour = {{ {", ".join(v2(q) for q in list(LIMITE.exterior.coords)[:-1])} }} -- contour de la ville jouable (au-delà : ville lointaine)')
DONNEES = '\n'.join(L)

print(f'îlots : {len(ilots)} ' + str(nb))
print('lieux : ' + ', '.join(f'{n} ({c[0]:.0f}, {c[2]:.0f})' for n, (c, a, e) in LIEUX.items()))
print(f'coudes : A ({A[0]:.0f}, {A[1]:.0f}) B ({B[0]:.0f}, {B[1]:.0f}) ; spawn {DEPART["spawn"]}')
print('depuis la statue : ' + ', '.join(f'{n} {v:.0f} ({v / MARCHE:.1f} s)' for n, v in longueurs.items()))
print('depuis le spawn : ' + ', '.join(f'{n} {v:.0f}' for n, v in depuis_spawn.items()))
print(f'ville jouable (rues et lieux) : {tout.bounds[2] - tout.bounds[0]:.0f} × {tout.bounds[3] - tout.bounds[1]:.0f}')
print(f'limite {LIMITE.bounds} ({LIMITE.bounds[2] - LIMITE.bounds[0]:.0f} × {LIMITE.bounds[3] - LIMITE.bounds[1]:.0f})')
print(f'orbite : rayon {ORBIT_RAYON}, hauteur {ORBIT_HAUTEUR:.0f} (toits jusqu\'à {haut_max})')
print('PNG :', PNG)
if erreurs:
    print('ERREURS :')
    for e in erreurs:
        print('  -', e)
if '--sans-luau' not in sys.argv:
    src = LUAU.read_text(encoding='utf-8')
    debut, fin = '-- PLAN:DEBUT', '-- PLAN:FIN'
    a, b = src.index(debut), src.index(fin)
    a = src.index('\n', a) + 1
    LUAU.write_text(src[:a] + DONNEES + '\n' + src[b:], encoding='utf-8', newline='\n')
    print('section 0 réécrite')
sys.exit(1 if erreurs else 0)
