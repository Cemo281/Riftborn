"""Plan du Nexus reconstruit de zéro (tour 8, T2c.24).

python tools/map/plan_nexus.py            -> vérifie le plan, dessine docs/NEXUS_PLAN.png
                                             et réécrit la section 0 (PLAN) de tools/map/nexus.luau
python tools/map/plan_nexus.py --sans-luau -> seulement les vérifications et le dessin

Coordonnées relatives au centre C = (-2000, 100, 0), à l'échelle finale (×1,28 compris), X est, Z sud.
Rues, places et lieux sont dessinés à la main ; les îlots (immeubles) sont posés automatiquement le long
des rues et des places (graine fixe), puis le cœur des îlots et la ville lointaine sont comblés.
Dépendances : Pillow, shapely.
"""
from __future__ import annotations

import math
import sys
from collections import deque
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw, ImageFont
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from shapely.geometry.polygon import orient

RACINE = Path(__file__).resolve().parents[2]
PNG = RACINE / 'docs' / 'NEXUS_PLAN.png'
LUAU = RACINE / 'tools' / 'map' / 'nexus.luau'
rng = Random(11)

# --- Données dessinées à la main ------------------------------------------------------------
# Rues : nom, genre, largeur de chaussée, points (x, z). Les rues ont 2,5 de trottoir de chaque côté
# (compris dans l'emprise interdite aux immeubles), les venelles n'en ont pas.
TROTTOIR = 2.5
RUES = [
    ('Grand-Rue', 'rue', 12, [(-6, -116), (2, -70), (10, -27)]),
    ('Grand-Rue', 'rue', 12, [(19, 54), (12, 80), (-2, 106)]),
    ('Rue de la Forge', 'rue', 10, [(-2, -4), (-36, -12), (-66, -4), (-96, -10), (-110, -10)]),
    ('Rue du Marché', 'rue', 10, [(48, -4), (74, 6), (100, 2), (108, 6)]),
    ('Rue de la Casse', 'rue', 10, [(-16, 112), (-50, 103), (-78, 108), (-78, 112)]),
    ('Rue des Docks', 'rue', 10, [(20, 112), (48, 105), (70, 111), (72, 112)]),
    ('Venelle des Bains', 'venelle', 5, [(-50, -10), (-55, -50), (-47, -90), (-40, -116)]),
    ('Passage du Marché', 'venelle', 5, [(80, 4), (72, -38), (52, -82), (30, -114)]),
    ('Venelle des Cours', 'venelle', 5, [(-92, -9), (-99, 30), (-90, 70), (-70, 104)]),
    ('Impasse du Linge', 'venelle', 5, [(14, 68), (44, 62), (52, 74)]),
    ('Impasse des Lanternes', 'venelle', 5, [(90, 4), (94, 40), (84, 62)]),
    ('Impasse du Bouilleur', 'venelle', 5, [(-28, -10), (-32, 30), (-48, 50)]),
    ('Rue des Antennes', 'rue', 9, [(66, -66), (104, -56), (132, -74), (150, -70)]),
    ('Impasse des Cuves', 'venelle', 5, [(-54, -64), (-96, -72), (-130, -64)]),
    ('Rue des Fondeurs', 'rue', 9, [(-98, 44), (-136, 58), (-170, 52)]),
    ('Rue de la Digue', 'rue', 9, [(52, 104), (100, 90), (150, 98)]),
    ('Impasse du Phare', 'venelle', 5, [(-30, -118), (-70, -126), (-96, -116)]),
]
# Places : contour (x, z).
PLACES = [
    ('Place de la Fontaine', [(-4, -26), (40, -32), (52, -8), (44, 20), (32, 30), (30, 56), (8, 56), (6, 22), (-8, 4)]),
    ('Parvis des Portes', [(-52, -132), (44, -132), (34, -110), (-4, -104), (-46, -112)]),
    ('Cour de la Forge', [(-129, -40), (-108, -36), (-104, 16), (-129, 20)]),
    ('Seuil du Konbini', [(104, -18), (120.6, -21), (120.6, 33), (106, 30)]),
    ('Place Basse', [(-20, 100), (18, 96), (26, 118), (4, 127), (-22, 120)]),
    ('Seuil de la Casse', [(-92, 110), (-64, 110), (-64, 119.6), (-92, 119.6)]),
    ('Seuil de la Cour', [(56, 108), (88, 108), (88, 119.6), (56, 119.6)]),
]
# Lieux : centre (x, y, z), angle (CFrame.Angles(0, angle, 0) ; −Z = façade), emprise (X, Z locaux).
PI = math.pi
LIEUX = {
    'Fontaine': ((22, 0, -4), PI, (22, 22)),
    'Portes': ((-6, 0, -157), PI, (150, 50)),
    'Forge': ((-158, 0, -10), -PI / 2, (60, 58)),
    'Boutique': ((139, 0, 6), PI / 2, (52, 36)),
    'Casse': ((-78, 0, 149), 0.0, (68, 58)),
    'Entrainement': ((72, 0, 152), 0.0, (64, 64)),
}
DEPART = dict(spawn=(18, 0, 44), regard=(22, 0, -4))
LIMITE = box(-202, -198, 182, 198)      # la ville jouable (bords fermés par les immeubles)
MONDE = 300                              # la ville lointaine jusqu'à ±MONDE
HAUTEURS = {'Habitat': (22, 44), 'Commerce': (16, 30), 'Industrie': (14, 26), 'Lointain': (50, 110), 'Coeur': (18, 36)}


def quartier(x: float, z: float) -> str:
    """Genre d'immeuble selon le quartier : ateliers à l'ouest et au sud-ouest, commerces au centre et à l'est."""
    if x < -95 or (x < -40 and z > 70):
        return 'Industrie'
    if (x > 40 and -40 < z < 60) or (math.hypot(x - 22, z + 4) < 58):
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


def angle_facade(nx: float, nz: float) -> float:
    """Angle tel que le −Z local (LookVector) pointe vers (nx, nz)."""
    return math.atan2(-nx, -nz)


emprise_rue = []
for nom, genre, larg, pts in RUES:
    marge = larg / 2 + (TROTTOIR if genre == 'rue' else 0.5)
    emprise_rue.append(LineString(pts).buffer(marge, cap_style='flat', join_style='round'))
    # les bouts de rue s'arrondissent un peu pour rejoindre proprement le reste
    for p in (pts[0], pts[-1]):
        emprise_rue.append(Point(p).buffer(marge))
places = [Polygon(c) for _, c in PLACES]
marchable = unary_union(emprise_rue + places)
lieux_poly = {n: rect(c[0], c[2], a, e[0], e[1]) for n, (c, a, e) in LIEUX.items()}
lieux_union = unary_union([p for n, p in lieux_poly.items() if n != 'Fontaine'])
interdit = unary_union([marchable.buffer(0.3), lieux_union.buffer(1.0)])

# --- Îlots : immeubles le long des rues et des places ----------------------------------------
ilots: list[dict] = []
bati = []


def essaie(cx, cz, ang, sx, sz, nx, nz, genre=None):
    poly = rect(cx, cz, ang, sx, sz)
    if not LIMITE.contains(poly):
        return False
    if poly.intersects(interdit):
        return False
    for b in bati:
        if poly.intersection(b).area > 0.4:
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
    if L < 6:
        return
    ux, uz = dx / L, dz / L
    nx, nz = -uz * cote, ux * cote          # normale vers les immeubles
    ang = angle_facade(-nx, -nz)            # façade tournée vers la rue
    t = -4.0
    while t < L + 4:
        w = rng.uniform(10, 19)
        recul = rng.choice((0, 0, 0.8, 1.6, 2.4))
        pose = False
        for d in (rng.uniform(16, 26), 14, 10):
            for ww in (w, w * 0.7):
                if ww < 7:
                    continue
                o = decalage + recul + d / 2
                cx = p0[0] + ux * (t + ww / 2) + nx * o
                cz = p0[1] + uz * (t + ww / 2) + nz * o
                if essaie(cx, cz, ang, ww, d, -nx, -nz):
                    t += ww + rng.choice((0, 0, 0, 0.5))
                    pose = True
                    break
            if pose:
                break
        if not pose:
            t += 2


for nom, genre, larg, pts in RUES:
    marge = larg / 2 + (TROTTOIR if genre == 'rue' else 0.5) + 0.4
    for i in range(len(pts) - 1):
        for cote in (1, -1):
            border(pts[i], pts[i + 1], marge, cote)
for nom, contour in PLACES:
    poly = orient(Polygon(contour), sign=1.0)     # sens trigonométrique en (x, z)
    c = list(poly.exterior.coords)
    for i in range(len(c) - 1):
        # en (x, z) avec z vers le bas à l'écran, la gauche du sens trigo est l'intérieur : on borde à droite
        border(c[i], c[i + 1], 0.7, -1)
# autour des lieux (sauf la fontaine), sur les 3 côtés sans façade : ateliers et entrepôts serrés
for n, (c, a, e) in LIEUX.items():
    if n == 'Fontaine':
        continue
    poly = orient(lieux_poly[n].buffer(1.2, join_style='mitre'), sign=1.0)
    cc = list(poly.exterior.coords)
    for i in range(len(cc) - 1):
        border(cc[i], cc[i + 1], 0.2, -1)

# cœur des îlots : ce qui reste entre les immeubles de rue, comblé par des blocs plus bas (vus d'en haut)
CASE = 6
nx_c = int((LIMITE.bounds[2] - LIMITE.bounds[0]) // CASE)
nz_c = int((LIMITE.bounds[3] - LIMITE.bounds[1]) // CASE)
bati_union = unary_union(bati)
libre = [[False] * nz_c for _ in range(nx_c)]
x0, z0 = LIMITE.bounds[0], LIMITE.bounds[1]
for i in range(nx_c):
    for j in range(nz_c):
        cell = box(x0 + i * CASE, z0 + j * CASE, x0 + (i + 1) * CASE, z0 + (j + 1) * CASE)
        libre[i][j] = not cell.intersects(interdit) and cell.intersection(bati_union).area < 1
for i in range(nx_c):
    for j in range(nz_c):
        if not libre[i][j]:
            continue
        w = 1
        while i + w < nx_c and w < 7 and libre[i + w][j]:
            w += 1
        h = 1
        while j + h < nz_c and h < 7 and all(libre[i + k][j + h] for k in range(w)):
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
for k in range(400):
    x, z = rng.uniform(-MONDE, MONDE), rng.uniform(-MONDE, MONDE)
    if LIMITE.buffer(6).contains(Point(x, z)):
        continue
    s = rng.uniform(26, 44)
    n = (-x, -z)
    L = math.hypot(*n)
    ang = angle_facade(n[0] / L, n[1] / L)
    poly = rect(x, z, ang, s, s * rng.uniform(0.7, 1.0))
    if poly.intersects(LIMITE) or any(poly.intersects(b.buffer(3)) for b in bati if b.bounds[0] < -150 or b.bounds[2] > 150 or b.bounds[1] < -150 or b.bounds[3] > 150 and False):
        continue
    if any(poly.buffer(4).intersects(il['poly']) for il in ilots if il['genre'] == 'Lointain'):
        continue
    sx, sz = s, s
    lo, hi = HAUTEURS['Lointain']
    ilots.append(dict(centre=(x, z), taille=(sx, sz * 0.85), angle=ang, genre='Lointain', hauteur=(lo, hi), poly=poly))


# façades : normales des côtés de l'îlot qui donnent sur une rue, une place ou un lieu (à 3 studs)
def facades(il) -> list[tuple[float, float]]:
    if il.get('coeur'):
        return []
    if il['genre'] == 'Lointain':
        ex, ez = axes(il['angle'])
        return [(-ez[0], -ez[1])]
    ex, ez = axes(il['angle'])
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

# --- Départ et orbite de l'écran titre -------------------------------------------------------
sx, _, sz = DEPART['spawn']
cible = (LIEUX['Fontaine'][0][0], 8, LIEUX['Fontaine'][0][2])
ORBIT_RAYON = 84
haut_max = max(il['hauteur'][1] for il in ilots
               if il['genre'] != 'Lointain' and il['poly'].distance(Point(cible[0], cible[2])) < ORBIT_RAYON + 12)
ORBIT_HAUTEUR = haut_max + 20 - cible[1]

# --- Vérifications ---------------------------------------------------------------------------
erreurs = []
# 1. spawn dégagé d'au moins 12 × 12 (avec la marge du trottoir)
carre = box(sx - 7, sz - 7, sx + 7, sz + 7)
if not marchable.contains(carre):
    erreurs.append('spawn : le carré 14 × 14 sort des rues et places')
if any(carre.intersects(il['poly']) for il in ilots) or any(carre.intersects(p) for p in lieux_poly.values()):
    erreurs.append('spawn : un immeuble ou un lieu touche le carré 14 × 14')
# 2. aucun immeuble sur une rue ou dans un lieu, aucun lieu sur une rue (sauf la fontaine, posée sur sa place)
for il in ilots:
    if il['poly'].intersects(marchable.buffer(-0.01)) and not il.get('coeur'):
        if il['poly'].intersection(marchable).area > 0.5:
            erreurs.append(f"îlot sur une rue en {il['centre']}")
for n, p in lieux_poly.items():
    if n != 'Fontaine' and p.intersection(marchable).area > 1:
        erreurs.append(f'lieu {n} sur une rue ({p.intersection(marchable).area:.0f} studs²)')
# 3. rien ne traverse la casse : aucune rue n'entre dans son emprise
casse = lieux_poly['Casse']
for nom, genre, larg, pts in RUES:
    if LineString(pts).intersects(casse.buffer(-1)):
        erreurs.append(f'{nom} traverse la casse')
# 4. bords fermés : le marchable reste dans la ville, loin du bord
if not LIMITE.buffer(-12).contains(marchable):
    erreurs.append('une rue ou une place approche le bord de la carte')
# 5. chaque lieu est relié au spawn par les rues (grille de 2 studs)
PAS = 2
bx0, bz0, bx1, bz1 = LIMITE.bounds
W, H = int((bx1 - bx0) / PAS), int((bz1 - bz0) / PAS)
ok = [[marchable.contains(Point(bx0 + (i + .5) * PAS, bz0 + (j + .5) * PAS)) for j in range(H)] for i in range(W)]


def case(x, z):
    return int((x - bx0) / PAS), int((z - bz0) / PAS)


vu = [[False] * H for _ in range(W)]
i0, j0 = case(sx, sz)
q = deque([(i0, j0)])
vu[i0][j0] = True
while q:
    i, j = q.popleft()
    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        u, v = i + a, j + b
        if 0 <= u < W and 0 <= v < H and ok[u][v] and not vu[u][v]:
            vu[u][v] = True
            q.append((u, v))
trajets = {}
for n, (c, a, e) in LIEUX.items():
    ex, ez = axes(a)
    fx, fz = c[0] - ez[0] * (e[1] / 2 + 3), c[2] - ez[1] * (e[1] / 2 + 3)    # devant la façade
    i, j = case(fx, fz)
    if n != 'Fontaine' and not (0 <= i < W and 0 <= j < H and vu[i][j]):
        erreurs.append(f'{n} : devant de la façade ({fx:.0f}, {fz:.0f}) non relié au spawn')
    trajets[n] = (fx, fz)
# distances à pied (plus court chemin sur la grille)
dist = [[-1] * H for _ in range(W)]
dist[i0][j0] = 0
q = deque([(i0, j0)])
while q:
    i, j = q.popleft()
    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
        u, v = i + a, j + b
        if 0 <= u < W and 0 <= v < H and ok[u][v] and dist[u][v] < 0:
            dist[u][v] = dist[i][j] + 1
            q.append((u, v))
longueurs = {}
for n, (fx, fz) in trajets.items():
    i, j = case(fx, fz)
    if 0 <= i < W and 0 <= j < H and dist[i][j] >= 0:
        longueurs[n] = dist[i][j] * PAS * 1.08

# --- Dessin ----------------------------------------------------------------------------------
ECH = 2.0
MARGE_G, MARGE_H = 70, 110
TAILLE = int(2 * MONDE * ECH)
img = Image.new('RGB', (TAILLE + MARGE_G + 420, TAILLE + MARGE_H + 40), '#0F1622')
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
    geoms = getattr(p, 'geoms', [p])
    for g in geoms:
        dr.polygon([px(x, z) for x, z in g.exterior.coords], fill=fill, outline=outline, width=w)
        for h in g.interiors:
            dr.polygon([px(x, z) for x, z in h.coords], fill='#1B232E')


COUL = dict(Habitat='#526E89', Commerce='#D89557', Industrie='#985D51', Coeur='#3A4658', Lointain='#2C3A4C',
            Rue='#364454', Trottoir='#8C96A0', Venelle='#4F6070', Place='#CEC4AB', Lieu='#F1C641',
            Portes='#C08AFB', Spawn='#39F5BF', Fond='#1B232E')
dr.rectangle([px(-MONDE, -MONDE), px(MONDE, MONDE)], fill=COUL['Fond'])
poly_draw(LIMITE, '#222C38')
for il in ilots:
    if il['genre'] == 'Lointain':
        poly_draw(il['poly'], COUL['Lointain'], '#3A4A5E')
for nom, genre, larg, pts in RUES:
    if genre == 'rue':
        poly_draw(LineString(pts).buffer(larg / 2 + TROTTOIR, cap_style='flat'), COUL['Trottoir'])
for nom, contour in PLACES:
    poly_draw(Polygon(contour), COUL['Place'])
for nom, genre, larg, pts in RUES:
    poly_draw(LineString(pts).buffer(larg / 2, cap_style='flat'), COUL['Rue'] if genre == 'rue' else COUL['Venelle'])
for il in ilots:
    if il['genre'] != 'Lointain':
        poly_draw(il['poly'], COUL[il['genre']], '#1B232E')
        cx, cz = il['centre']
        for nx, nz in il['facades']:
            ex, ez = axes(il['angle'])
            # trait blanc sur le côté en façade
            demi = il['taille'][1] / 2 if abs(nx * ez[0] + nz * ez[1]) > 0.5 else il['taille'][0] / 2
            lat = il['taille'][0] / 2 if abs(nx * ez[0] + nz * ez[1]) > 0.5 else il['taille'][1] / 2
            ox, oz = cx + nx * (demi - 0.8), cz + nz * (demi - 0.8)
            tx, tz = -nz, nx
            dr.line([px(ox - tx * (lat - 2), oz - tz * (lat - 2)), px(ox + tx * (lat - 2), oz + tz * (lat - 2))], fill='#E8E4D8', width=2)
for n, p in lieux_poly.items():
    poly_draw(p, COUL['Portes'] if n == 'Portes' else COUL['Lieu'], '#FFFFFF', 2)
    c, a, e = LIEUX[n]
    ex, ez = axes(a)
    f0 = (c[0] - ez[0] * e[1] / 2, c[2] - ez[1] * e[1] / 2)
    dr.line([px(*f0), px(f0[0] - ez[0] * 10, f0[1] - ez[1] * 10)], fill='#FFFFFF', width=3)
# spawn, regard, axe de la vue de départ
dr.rectangle([px(sx - 6, sz - 6), px(sx + 6, sz + 6)], outline=COUL['Spawn'], width=3)
porte = LIEUX['Portes'][0]
dr.line([px(sx, sz), px(porte[0], porte[2] + 27)], fill=COUL['Spawn'], width=1)
cx_, cz_ = cible[0], cible[2]
dr.ellipse([px(cx_ - ORBIT_RAYON, cz_ - ORBIT_RAYON), px(cx_ + ORBIT_RAYON, cz_ + ORBIT_RAYON)], outline='#5CE1FF', width=1)
# noms
f_lieu, f_rue, f_titre, f_leg = police(18), police(13, False), police(34), police(17)
for n, p in lieux_poly.items():
    c = p.centroid
    dr.text(px(c.x, c.y), {'Entrainement': 'ENTRAÎNEMENT', 'Casse': 'KUZU YARD', 'Forge': 'TETSU FORGE',
                           'Boutique': 'RIFT-MART', 'Portes': 'TERMINAL DES FAILLES', 'Fontaine': 'FONTAINE'}[n],
            font=f_lieu, fill='#101010', anchor='mm')
for nom, genre, larg, pts in RUES:
    if genre == 'rue':
        ls = LineString(pts)
        m = ls.interpolate(0.45, normalized=True)
        dr.text(px(m.x, m.y), nom, font=f_rue, fill='#FFFFFF', anchor='mm', stroke_width=2, stroke_fill='#1B232E')
for nom, contour in PLACES:
    if nom in ('Place de la Fontaine', 'Place Basse', 'Parvis des Portes'):
        c = Polygon(contour).centroid
        dz = 16 if nom == 'Place de la Fontaine' else 0
        dr.text(px(c.x, c.y + dz), nom, font=f_rue, fill='#1B232E', anchor='mm')
# axes et graduations
for v in range(-MONDE, MONDE + 1, 50):
    dr.text((px(v, -MONDE)[0], MARGE_H - 18), str(v), font=f_rue, fill='#AAB4C0', anchor='mm')
    dr.text((MARGE_G - 30, px(0, v)[1]), str(v), font=f_rue, fill='#AAB4C0', anchor='mm')
dr.text((MARGE_G, 30), 'NEXUS  /  BAS-FONDS', font=f_titre, fill='#FFFFFF')
dr.text((MARGE_G + 420, 42), 'plan du tour 8, reconstruit de zéro, échelle finale', font=f_leg, fill='#5CE1FF')
# légende
lx = MARGE_G + TAILLE + 30
y = MARGE_H
dr.text((lx, y), 'N ↑  −Z     X → E', font=f_leg, fill='#FFFFFF')
y += 40
for k, lab in (('Habitat', 'Habitat'), ('Commerce', 'Commerces'), ('Industrie', 'Ateliers, entrepôts'),
               ('Coeur', "Cœur d'îlot (bas)"), ('Lointain', 'Ville lointaine'), ('Rue', 'Chaussée'),
               ('Trottoir', 'Trottoirs'), ('Venelle', 'Venelles, impasses'), ('Place', 'Places'),
               ('Lieu', 'Lieux de jeu'), ('Portes', 'Terminal des Failles')):
    dr.rectangle([lx, y, lx + 26, y + 18], fill=COUL[k])
    dr.text((lx + 36, y - 2), lab, font=f_leg, fill='#FFFFFF')
    y += 28
dr.text((lx, y + 4), 'Trait blanc = façade', font=f_leg, fill='#FFFFFF')
y += 30
dr.text((lx, y), 'Carré vert = spawn, trait = vue de départ', font=f_leg, fill=COUL['Spawn'])
y += 26
dr.text((lx, y), f'Cercle cyan = orbite titre ({ORBIT_RAYON}, h {ORBIT_HAUTEUR:.0f})', font=f_leg, fill='#5CE1FF')
y += 44
dr.text((lx, y), 'Trajets depuis le spawn (studs, s à 16/s)', font=f_leg, fill='#FFFFFF')
y += 28
for n in ('Boutique', 'Forge', 'Portes', 'Entrainement', 'Casse'):
    if n in longueurs:
        dr.text((lx, y), f'{n} : {longueurs[n]:.0f}  ({longueurs[n] / 16:.1f} s)', font=f_leg, fill='#D8DEE6')
        y += 24
y += 20
nb = {g: sum(1 for il in ilots if il['genre'] == g) for g in HAUTEURS}
dr.text((lx, y), f"Îlots : {len(ilots)}", font=f_leg, fill='#FFFFFF')
y += 24
for g, k in nb.items():
    dr.text((lx, y), f'  {g} : {k}', font=f_leg, fill='#D8DEE6')
    y += 22
# échelle
y += 20
dr.line([(lx, y), (lx + 100 * ECH, y)], fill='#FFFFFF', width=3)
dr.text((lx, y + 8), '0', font=f_rue, fill='#FFFFFF')
dr.text((lx + 100 * ECH, y + 8), '100 studs', font=f_rue, fill='#FFFFFF', anchor='ma')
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


L = []
L.append('PLAN.rues = {')
for nom, genre, larg, pts in RUES:
    L.append(f'\t{{ nom = "{nom}", genre = "{genre}", largeur = {f(larg)}, points = {{ {", ".join(v2(p) for p in pts)} }} }},')
for nom, contour in PLACES:
    L.append(f'\t{{ nom = "{nom}", genre = "place", largeur = 0, points = {{ {", ".join(v2(p) for p in contour)} }} }},')
L.append('}')
L.append('PLAN.lieux = {')
for n, (c, a, e) in LIEUX.items():
    L.append(f'\t{n} = {{ centre = {v3(c)}, angle = {ang(a)}, emprise = {v2(e)} }},')
L.append('}')
L.append('-- genre "Coeur" = cœur d\'îlot sans façade (blocs bas vus d\'en haut) ; "Lointain" = hors de la ville jouable')
L.append('PLAN.ilots = {')
for il in ilots:
    fac = ', '.join(f'Vector3.new({f(nx)}, 0, {f(nz)})' for nx, nz in il['facades'])
    L.append(f'\t{{ centre = {v2(il["centre"])}, taille = {v2(il["taille"])}, angle = {ang(il["angle"])}, genre = "{il["genre"]}", '
             f'hauteur = {{ {il["hauteur"][0]}, {il["hauteur"][1]} }}, facades = {{ {fac} }} }},')
L.append('}')
L.append('PLAN.depart = {')
L.append(f'\tspawn = {v3(DEPART["spawn"])},')
L.append(f'\tregard = {v3(DEPART["regard"])},')
L.append(f'\tcible = {v3(cible)},')
L.append(f'\torbitRayon = {ORBIT_RAYON},')
L.append(f'\torbitHauteur = {f(ORBIT_HAUTEUR)},')
L.append('}')
L.append(f'PLAN.trottoir = {f(TROTTOIR)} -- de chaque côté des rues de genre "rue" (compris dans leur emprise)')
L.append(f'PLAN.limite = {{ min = Vector2.new({f(LIMITE.bounds[0])}, {f(LIMITE.bounds[1])}), max = Vector2.new({f(LIMITE.bounds[2])}, {f(LIMITE.bounds[3])}) }} -- ville jouable')
DONNEES = '\n'.join(L)

print(f'îlots : {len(ilots)} ' + str(nb))
print('trajets : ' + ', '.join(f'{n} {v:.0f}' for n, v in longueurs.items()))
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
