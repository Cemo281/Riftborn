"""Combo simple du katana (R15, 5 coups) et sa pose de repos, relevés image par image sur la vidéo de référence
du développeur (combo classique, 4,9 à 6,6 s, 30 i/s). Sur place : 0,5 stud par coup.

Repos : bras et jambes droits, comme sur la vidéo. Coups : articulés en R15 comme les autres attaques, sans excès
(coude 10 degrés à l'impact, 60 au plus). Le bras libre se croise à l'armé, s'ouvre à l'opposé des coupes vers la droite
et se replie en arrière sur les coupes vers la gauche.
1 horizontale gauche -> droite, 2 montante bas droite -> haut gauche, 3 la lame tourne derrière la tête puis tombe
haut gauche -> bas droite, 4 moulinet puis tombante haut droite -> bas gauche, 5 grande horizontale gauche -> droite,
pose tenue. Contacts de la référence : 0 / 0,37 / 0,70 / 1,00 / 1,27 s, d'où un enchaînement par coup (LIENS).
Même format de clés que tools/combo_epee_r15.py (voir anim_arme_r15).

Usage : python tools/combo_katana_r15.py <dossier de sortie>   (les .rbxmx, prêts à publier)
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from anim_arme_r15 import controle, coup, ecrire, unit, vec

POINTE = 4.4  # main -> pointe (katana réduit à 78 % dans le jeu)
EPAULES = (.3, 0, .2, 0)  # pendant les coups : droite rentrée, droite avancée, gauche rentrée, gauche avancée (studs)
EPAULES_REPOS = (.38, -.27, .2, -.08)  # au repos, l'épaule du katana recule : le bras disparaît derrière le buste vu de face
POIGNET = 16  # pendant les coups, la main reste presque dans l'axe du bras (degrés)
LIEN = 17
LIENS = {"KatanaV6_1": 26, "KatanaV6_2": 20}
PAS = .5


def P(z, y, t, m, b, g, pd, pg, tete=(0, 2), poignet=POIGNET, ep=EPAULES, art=1):
    """z, y : bassin ; t = (lacet, penché, roulis) d'un seul bloc ; m = (az, el, pli du coude) bras droit ; b = (az, el) lame ;
    g = (az, el, pli) bras gauche, az vu du BUSTE (0 = devant lui, -90 = côté gauche, au-delà = derrière) ;
    pd, pg = (x, y, levé, lacet) ; art : 1 = genoux R15, 0 = jambes droites du repos."""
    m, pli = m[:2], m[2]; ecart = pd[1] - pg[1]  # le talon du pied arrière se lève avec l'écart des pieds
    talon = [art * float(np.clip((abs(ecart) - .5) * 26, 0, 24)) * (s * ecart < 0) for s in (1, -1)]
    a, v = vec(*m), vec(*b); n = np.degrees(np.arcsin(np.clip(v @ a, -1, 1)))
    if abs(n) > poignet:
        k = np.radians(np.sign(n) * poignet); v = a * np.sin(k) + unit(v - a * (v @ a)) * np.cos(k)
        b = (np.degrees(np.arctan2(v[0], v[1])), np.degrees(np.arcsin(v[2])))
    return dict(h=(0, y, z), t=(*t, 0), tete=tete, m=(*m, pli), b=b, g=(g[0] - t[0], *g[1:]), deux=0, ep=ep, art=art,
                pd=(*pd[:3], talon[0], pd[3]), pg=(*pg[:3], talon[1], pg[3]))


# Repos : debout, corps presque de profil, bras arrière caché derrière le buste vu de face, lame basse, regard devant.
REPOS = P(-.02, 0, (-60, 0, 0), (159, -72, 0), (99, -25), (-12, -52, 0), (.53, -.57, 0, -59), (-.34, .49, 0, -60), (0, 0), 90, EPAULES_REPOS, 0)
SOUFFLE = P(-.06, 0, (-60, 1.5, 0), (159, -70, 0), (99, -23), (-12, -49, 0), (.53, -.57, 0, -59), (-.34, .49, 0, -60), (0, 1), 90, EPAULES_REPOS, 0)


def avancer(cle, avance):
    k = dict(cle)
    for p in ("pd", "pg"):
        x, y, *r = k[p]; k[p] = (x, y + avance, *r)
    return k


def suite(cles, lien, avance=PAS):
    """Clé de départ du coup suivant : la clé à l'image `lien`, pieds ramenés dans le nouveau repère."""
    return avancer(cles[max(i for i in cles if i <= lien)], -avance)


def retour(cles, debut, fin, avance=PAS, gauche=False):
    """Retour au repos, coupé dès que le joueur bouge ou frappe. gauche : le bras revient en passant devant."""
    if gauche:
        pas = (fin - debut) // 4
        cles[debut + pas] = P(-.09, avance * .4, (50, 3, 0), (-55, 4, 34), (0, 62), (-70, -34, 46), (.48, .85, .02, 25), (-.48, .52, .02, 22))
        cles[debut + 2 * pas] = P(-.09, .10, (0, 4, 0), (25, -18, 30), (52, 56), (-40, -42, 34), (.40, .55, .05, -10), (-.38, .75, .04, -12))
        cles[debut + 3 * pas] = P(-.07, .04, (-42, 3, 0), (95, -50, 14), (92, 12), (-20, -50, 16), (.28, .15, .04, -45), (-.26, 1.0, .02, -46), art=.5)
        cles[fin] = avancer(REPOS, avance)
        return
    cles[fin] = avancer(REPOS, avance)
    m = dict(cles[fin]); m["h"] = (0, .05, -.09); m["pd"] = (*m["pd"][:2], .05, *m["pd"][3:]); m["t"] = (-58, 4, 0, 0); m["art"] = .5
    m["m"] = (*m["m"][:2], 16); m["g"] = (30, -44, 22)
    cles[(debut + fin) // 2 + 1] = m


# --- 1 : horizontale gauche -> droite ---------------------------------------------------------------
E1 = (PAS, 7, 14)
C1 = {
    0: REPOS,
    4: P(-.07, 0, (0, 6, 0), (40, -10, 25), (20, 60), (-15, -30, 45), (.40, -.45, .04, -20), (-.40, .50, .03, -20)),
    9: P(-.13, .02, (88, 6, 0), (-50, 10, 42), (-150, 0), (22, -8, 58), (.45, -.40, 0, 40), (-.45, .65, .08, 40)),
    12: P(-.14, .14, (45, 8, 0), (-15, 4, 28), (-90, 2), (5, -4, 52), (.48, -.35, 0, 20), (-.48, .92, .02, 20)),
    14: P(-.16, .22, (-8, 8, 0), (78, 2, 10), (-6, 3), (-45, 4, 34), (.50, -.25, 0, -10), (-.50, .95, 0, -5)),
    16: P(-.16, .22, (-30, 8, 0), (125, -10, 12), (62, 4), (-85, 12, 22), (.50, -.15, 0, -25), (-.50, .95, 0, -15)),
    19: P(-.16, .20, (-38, 8, 0), (146, -26, 20), (90, -2), (-108, 10, 20), (.50, -.10, 0, -30), (-.50, .95, 0, -18)),
    26: P(-.14, .17, (-40, 7, 0), (150, -30, 26), (95, -3), (-98, -14, 34), (.50, -.10, 0, -30), (-.50, .95, 0, -18)),
}
D2 = suite(C1, 26); retour(C1, 26, 44)

# --- 2 : montante bas droite -> haut gauche, la lame finit dressée -----------------------------------
E2 = (PAS, 3, 10)
C2 = {
    0: D2,
    3: P(-.13, .10, (-42, 9, 4), (124, 22, 34), (100, -30), (-45, 2, 36), (.50, -.30, .08, -25), (-.50, .45, 0, -15)),
    6: P(-.16, .10, (-34, 11, 4), (80, 10, 40), (150, -34), (-18, 8, 42), (.50, .40, .10, -15), (-.50, .45, 0, -10)),
    8: P(-.16, .18, (-4, 9, 2), (44, -8, 28), (104, -32), (-40, -2, 50), (.50, .85, .03, 0), (-.50, .45, 0, 5)),
    10: P(-.12, .24, (40, 3, -2), (-20, 6, 10), (28, -6), (-95, -26, 58), (.50, .95, 0, 20), (-.50, .46, 0, 20), (0, 0)),
    12: P(-.09, .24, (80, -2, -4), (-92, 18, 16), (-22, 24), (-128, -34, 62), (.50, .95, 0, 40), (-.50, .47, 0, 40), (0, -1)),
    14: P(-.08, .22, (96, -3, -4), (-122, 18, 24), (-34, 48), (-140, -30, 60), (.50, .95, 0, 50), (-.50, .48, 0, 48), (0, -1)),
    16: P(-.08, .21, (98, -3, -4), (-118, 20, 28), (-12, 66), (-136, -28, 58), (.50, .95, 0, 50), (-.50, .48, 0, 48), (0, -1)),
    20: P(-.08, .18, (86, -1, -3), (-86, 28, 32), (22, 66), (-108, -26, 52), (.50, .95, 0, 45), (-.50, .48, 0, 42)),
}
D3 = suite(C2, 20); retour(C2, 20, 44, gauche=True)

# --- 3 : la lame tourne derrière la tête, puis tombante haut gauche -> bas droite --------------------
E3 = (PAS, 3, 10)
C3 = {
    0: D3,
    2: P(-.08, .14, (68, 0, -2), (-62, 38, 36), (100, 62), (-70, -14, 50), (.50, .45, 0, 35), (-.50, .10, .08, 34)),
    4: P(-.09, .12, (50, 1, 0), (-44, 38, 42), (-170, 40), (-25, -4, 54), (.50, .45, 0, 28), (-.50, .45, .10, 26)),
    6: P(-.10, .14, (34, 4, 0), (-34, 32, 42), (-122, 24), (8, 2, 56), (.50, .45, 0, 18), (-.50, .80, .07, 16)),
    8: P(-.12, .20, (10, 9, 2), (0, 24, 28), (-70, 24), (0, 6, 46), (.50, .45, 0, 0), (-.50, .95, .01, 2)),
    10: P(-.16, .26, (-34, 13, 4), (86, -10, 10), (16, 4), (-55, 16, 26), (.50, .46, 0, -20), (-.50, .95, 0, -14)),
    12: P(-.18, .28, (-78, 13, 4), (158, -28, 12), (84, -12), (-95, 26, 18), (.50, .48, 0, -45), (-.50, .95, 0, -36), (0, 4)),
    14: P(-.18, .26, (-96, 12, 4), (184, -26, 20), (94, -6), (-112, 24, 18), (.50, .48, 0, -55), (-.50, .95, 0, -44), (0, 4)),
    17: P(-.17, .24, (-98, 10, 4), (188, -22, 26), (88, 4), (-102, 6, 28), (.50, .48, 0, -55), (-.50, .95, 0, -44), (0, 3)),
}
D4 = suite(C3, 17); retour(C3, 17, 38)

# --- 4 : moulinet derrière le corps, puis tombante haut droite -> bas gauche -------------------------
E4 = (PAS, 3, 10)
C4 = {
    0: D4,
    2: P(-.14, .18, (-98, 7, 3), (196, 0, 32), (0, 72), (-60, 14, 32), (.50, .10, .07, -50), (-.50, .45, 0, -44)),
    4: P(-.13, .14, (-94, 5, 2), (186, 10, 38), (-86, 26), (-28, 20, 28), (.50, .50, .10, -45), (-.50, .45, 0, -40)),
    6: P(-.12, .14, (-76, 4, 0), (140, 16, 42), (-150, 14), (-12, 16, 30), (.50, .80, .08, -35), (-.50, .45, 0, -32)),
    7: P(-.12, .18, (-44, 6, 0), (88, 22, 34), (170, 24), (-34, 6, 38), (.50, .93, .03, -18), (-.50, .45, 0, -18)),
    10: P(-.16, .28, (24, 13, -3), (0, 4, 10), (72, 14), (-90, -20, 54), (.50, .95, 0, 14), (-.50, .46, 0, 10), (0, 4)),
    12: P(-.20, .30, (72, 15, -4), (-84, -26, 14), (-22, -8), (-130, -30, 62), (.50, .95, 0, 38), (-.50, .47, 0, 34), (0, 5)),
    14: P(-.20, .28, (92, 13, -4), (-124, -30, 22), (-78, 4), (-142, -26, 60), (.50, .95, 0, 48), (-.50, .48, 0, 44), (0, 4)),
    17: P(-.18, .26, (94, 10, -4), (-126, -16, 30), (-52, 36), (-112, -24, 54), (.50, .95, 0, 48), (-.50, .48, 0, 44), (0, 3)),
}
D5 = suite(C4, 17); retour(C4, 17, 41, gauche=True)

# --- 5 : grande horizontale gauche -> droite, pose tenue de profil, lame loin derrière ------------------
E5 = (.8, 3, 11)
C5 = {
    0: D5,
    3: P(-.16, .16, (88, 8, 0), (-92, 0, 38), (-72, 58), (-48, -6, 52), (.50, .45, 0, 45), (-.50, .30, .10, 40)),
    5: P(-.14, .16, (70, 7, 0), (-48, 6, 42), (-112, 12), (-12, -2, 58), (.50, .45, 0, 36), (-.50, .70, .09, 32)),
    8: P(-.16, .24, (30, 8, 0), (-6, 4, 26), (-86, 4), (2, 6, 48), (.50, .45, 0, 14), (-.50, 1.25, .02, 12)),
    10: P(-.18, .32, (-26, 10, 2), (90, 0, 8), (10, 3), (-58, 14, 26), (.50, .46, 0, -16), (-.50, 1.32, 0, -12)),
    12: P(-.21, .34, (-78, 11, 4), (160, -14, 10), (84, 2), (-100, 22, 15), (.50, .48, 0, -45), (-.50, 1.32, 0, -38), (0, 3)),
    15: P(-.21, .33, (-102, 11, 4), (190, -24, 18), (102, -6), (-118, 24, 14), (.50, .48, 0, -58), (-.50, 1.32, 0, -50), (0, 3)),
    30: P(-.20, .30, (-103, 10, 4), (190, -24, 22), (100, -5), (-112, 12, 24), (.50, .48, 0, -58), (-.50, 1.32, 0, -50), (0, 3)),
}
retour(C5, 30, 52, .8)

COUPS = [("KatanaV6_1", C1, E1, (11, 18)), ("KatanaV6_2", C2, E2, (7, 14)), ("KatanaV6_3", C3, E3, (7, 14)),
         ("KatanaV6_4", C4, E4, (7, 14)), ("KatanaV6_5", C5, E5, (7, 15))]


def tout():
    return [(nom, coup(c, e, nom, libre=True), e, traine) for nom, c, e, traine in COUPS]


def repos():
    """Boucle de 3 s : la pose de repos qui respire à peine."""
    return coup({0: REPOS, 90: SOUFFLE, 180: REPOS}, nom="KatanaRepos", libre=True)


if __name__ == "__main__":
    for nom, poses, e, tr in tout():
        controle(poses, nom, POINTE)
        ecrire(poses, Path(sys.argv[1]) / f"{nom}.rbxmx")
        print("  traînée", [round(x / 60, 3) for x in tr], "élan", e[0], "de", round(e[1] / 60, 3), "à", round(e[2] / 60, 3), "s")
    r = repos(); controle(r, "KatanaRepos", POINTE); ecrire(r, Path(sys.argv[1]) / "KatanaRepos.rbxmx", priorite=1, boucle=True)
