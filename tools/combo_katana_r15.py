"""Combo simple du katana (R15, 5 coups) et sa pose de repos, relevés image par image sur la vidéo de référence
du développeur (combo classique, 4,9 à 6,6 s, 30 i/s). Sur place : 0,5 stud par coup.

Bras et jambes d'un seul bloc, jamais pliés, épaules rentrées dans le buste (EPAULES), comme sur la vidéo.
1 horizontale gauche -> droite, 2 montante bas droite -> haut gauche, 3 la lame tourne derrière la tête puis tombe
haut gauche -> bas droite, 4 moulinet puis tombante haut droite -> bas gauche, 5 grande horizontale gauche -> droite,
pose tenue. Contacts de la référence : 0 / 0,37 / 0,70 / 1,00 / 1,27 s, d'où un enchaînement par coup (LIENS).
Même format de clés que tools/combo_epee_r15.py (voir anim_arme_r15) ; la portée des bras est sans effet ici.

Usage : python tools/combo_katana_r15.py <dossier de sortie>   (les .rbxmx, prêts à publier)
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from anim_arme_r15 import controle, coup, ecrire, unit, vec

POINTE = 4.4  # main -> pointe (katana réduit à 78 % dans le jeu)
EPAULES = (.3, 0, .4, 0)  # pendant les coups : droite rentrée, droite avancée, gauche rentrée, gauche avancée (studs)
EPAULES_REPOS = (.38, -.27, .4, -.08)  # au repos, l'épaule du katana recule : le bras disparaît derrière le buste vu de face
POIGNET = 16  # pendant les coups, la main reste presque dans l'axe du bras (degrés)
LIEN = 17
LIENS = {"KatanaV5_1": 26, "KatanaV5_2": 20}
PAS = .5


def P(z, y, t, m, b, g, pd, pg, tete=(0, 2), poignet=POIGNET, ep=EPAULES):
    """z, y : bassin ; t = (lacet, penché, roulis) d'un seul bloc ; m, b, g = (az, el) bras droit, lame, bras gauche ;
    pd, pg = (x, y, levé, lacet)."""
    a, v = vec(*m), vec(*b); n = np.degrees(np.arcsin(np.clip(v @ a, -1, 1)))
    if abs(n) > poignet:
        k = np.radians(np.sign(n) * poignet); v = a * np.sin(k) + unit(v - a * (v @ a)) * np.cos(k)
        b = (np.degrees(np.arctan2(v[0], v[1])), np.degrees(np.arcsin(v[2])))
    return dict(h=(0, y, z), t=(*t, 0), tete=tete, m=(*m, 1), b=b, g=(*g, 1), deux=0, ep=ep,
                pd=(pd[0], pd[1], pd[2], 0, pd[3]), pg=(pg[0], pg[1], pg[2], 0, pg[3]))


# Repos : debout, corps presque de profil, bras arrière caché derrière le buste vu de face, lame basse, regard devant.
REPOS = P(-.02, 0, (-60, 0, 0), (159, -72), (99, -25), (48, -52), (.53, -.57, 0, -59), (-.34, .49, 0, -60), (0, 0), 90, EPAULES_REPOS)
SOUFFLE = P(-.06, 0, (-60, 1.5, 0), (159, -70), (99, -23), (48, -49), (.53, -.57, 0, -59), (-.34, .49, 0, -60), (0, 1), 90, EPAULES_REPOS)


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
        cles[debut + pas] = P(-.14, avance * .4, (50, 3, 0), (-55, 4), (0, 62), (150, -52), (.48, .85, .02, 25), (-.48, .52, .02, 22))
        cles[debut + 2 * pas] = P(-.14, .10, (0, 4, 0), (25, -18), (52, 56), (120, -64), (.40, .55, .05, -10), (-.38, .75, .04, -12))
        cles[debut + 3 * pas] = P(-.10, .04, (-42, 3, 0), (95, -50), (92, 12), (78, -62), (.28, .15, .04, -45), (-.26, 1.0, .02, -46))
        cles[fin] = avancer(REPOS, avance)
        return
    cles[fin] = avancer(REPOS, avance)
    m = dict(cles[fin]); m["h"] = (0, .05, -.14); m["pd"] = (*m["pd"][:2], .05, *m["pd"][3:]); m["t"] = (-58, 4, 0, 0)
    cles[(debut + fin) // 2 + 1] = m


# --- 1 : horizontale gauche -> droite ---------------------------------------------------------------
E1 = (PAS, 7, 14)
C1 = {
    0: REPOS,
    4: P(-.10, 0, (0, 6, 0), (40, -10), (20, 60), (150, -60), (.40, -.45, .04, -20), (-.40, .50, .03, -20)),
    9: P(-.20, .02, (88, 6, 0), (-50, 10), (-150, 0), (150, -42), (.45, -.40, 0, 40), (-.45, .65, .08, 40)),
    12: P(-.22, .14, (45, 8, 0), (-15, 4), (-90, 2), (178, -46), (.48, -.35, 0, 20), (-.48, .92, .02, 20)),
    14: P(-.24, .22, (-8, 8, 0), (78, 2), (-6, 3), (-155, -42), (.50, -.25, 0, -10), (-.50, .95, 0, -5)),
    16: P(-.24, .22, (-30, 8, 0), (125, -10), (62, 4), (-145, -36), (.50, -.15, 0, -25), (-.50, .95, 0, -15)),
    19: P(-.24, .20, (-38, 8, 0), (146, -26), (90, -2), (-140, -34), (.50, -.10, 0, -30), (-.50, .95, 0, -18)),
    26: P(-.22, .17, (-40, 7, 0), (150, -30), (95, -3), (-140, -36), (.50, -.10, 0, -30), (-.50, .95, 0, -18)),
}
D2 = suite(C1, 26); retour(C1, 26, 44)

# --- 2 : montante bas droite -> haut gauche, la lame finit dressée -----------------------------------
E2 = (PAS, 3, 10)
C2 = {
    0: D2,
    3: P(-.20, .10, (-42, 9, 4), (124, 22), (100, -30), (-140, -36), (.50, -.30, .08, -25), (-.50, .45, 0, -15)),
    6: P(-.24, .10, (-34, 11, 4), (80, 10), (150, -34), (-145, -36), (.50, .40, .10, -15), (-.50, .45, 0, -10)),
    8: P(-.24, .18, (-4, 9, 2), (44, -8), (104, -32), (-150, -36), (.50, .85, .03, 0), (-.50, .45, 0, 5)),
    10: P(-.18, .24, (40, 3, -2), (-20, 6), (28, -6), (-160, -38), (.50, .95, 0, 20), (-.50, .46, 0, 20), (0, 0)),
    12: P(-.14, .24, (80, -2, -4), (-92, 18), (-22, 24), (-172, -40), (.50, .95, 0, 40), (-.50, .47, 0, 40), (0, -1)),
    14: P(-.13, .22, (96, -3, -4), (-122, 18), (-34, 48), (178, -40), (.50, .95, 0, 50), (-.50, .48, 0, 48), (0, -1)),
    16: P(-.13, .21, (98, -3, -4), (-118, 20), (-12, 66), (172, -38), (.50, .95, 0, 50), (-.50, .48, 0, 48), (0, -1)),
    20: P(-.13, .18, (86, -1, -3), (-86, 28), (22, 66), (174, -40), (.50, .95, 0, 45), (-.50, .48, 0, 42)),
}
D3 = suite(C2, 20); retour(C2, 20, 44, gauche=True)

# --- 3 : la lame tourne derrière la tête, puis tombante haut gauche -> bas droite --------------------
E3 = (PAS, 3, 10)
C3 = {
    0: D3,
    2: P(-.13, .14, (68, 0, -2), (-62, 38), (100, 62), (176, -42), (.50, .45, 0, 35), (-.50, .10, .08, 34)),
    4: P(-.14, .12, (50, 1, 0), (-44, 38), (-170, 40), (178, -44), (.50, .45, 0, 28), (-.50, .45, .10, 26)),
    6: P(-.16, .14, (34, 4, 0), (-34, 32), (-122, 24), (-176, -44), (.50, .45, 0, 18), (-.50, .80, .07, 16)),
    8: P(-.18, .20, (10, 9, 2), (0, 24), (-70, 24), (-162, -42), (.50, .45, 0, 0), (-.50, .95, .01, 2)),
    10: P(-.24, .26, (-34, 13, 4), (86, -10), (16, 4), (-150, -36), (.50, .46, 0, -20), (-.50, .95, 0, -14)),
    12: P(-.28, .28, (-78, 13, 4), (158, -28), (84, -12), (-136, -28), (.50, .48, 0, -45), (-.50, .95, 0, -36), (0, 4)),
    14: P(-.28, .26, (-96, 12, 4), (184, -26), (94, -6), (-126, -26), (.50, .48, 0, -55), (-.50, .95, 0, -44), (0, 4)),
    17: P(-.26, .24, (-98, 10, 4), (188, -22), (88, 4), (-126, -28), (.50, .48, 0, -55), (-.50, .95, 0, -44), (0, 3)),
}
D4 = suite(C3, 17); retour(C3, 17, 38)

# --- 4 : moulinet derrière le corps, puis tombante haut droite -> bas gauche -------------------------
E4 = (PAS, 3, 10)
C4 = {
    0: D4,
    2: P(-.22, .18, (-98, 7, 3), (196, 0), (0, 72), (-122, -28), (.50, .10, .07, -50), (-.50, .45, 0, -44)),
    4: P(-.20, .14, (-94, 5, 2), (186, 10), (-86, 26), (-122, -28), (.50, .50, .10, -45), (-.50, .45, 0, -40)),
    6: P(-.18, .14, (-76, 4, 0), (140, 16), (-150, 14), (-126, -28), (.50, .80, .08, -35), (-.50, .45, 0, -32)),
    7: P(-.18, .18, (-44, 6, 0), (88, 22), (170, 24), (-136, -30), (.50, .93, .03, -18), (-.50, .45, 0, -18)),
    10: P(-.24, .28, (24, 13, -3), (0, 4), (72, 14), (-160, -38), (.50, .95, 0, 14), (-.50, .46, 0, 10), (0, 4)),
    12: P(-.30, .30, (72, 15, -4), (-84, -26), (-22, -8), (178, -42), (.50, .95, 0, 38), (-.50, .47, 0, 34), (0, 5)),
    14: P(-.30, .28, (92, 13, -4), (-124, -30), (-78, 4), (168, -42), (.50, .95, 0, 48), (-.50, .48, 0, 44), (0, 4)),
    17: P(-.28, .26, (94, 10, -4), (-126, -16), (-52, 36), (166, -42), (.50, .95, 0, 48), (-.50, .48, 0, 44), (0, 3)),
}
D5 = suite(C4, 17); retour(C4, 17, 41, gauche=True)

# --- 5 : grande horizontale gauche -> droite, pose tenue de profil, lame loin derrière ------------------
E5 = (.8, 3, 11)
C5 = {
    0: D5,
    3: P(-.24, .16, (88, 8, 0), (-92, 0), (-72, 58), (166, -42), (.50, .45, 0, 45), (-.50, .30, .10, 40)),
    5: P(-.22, .16, (70, 7, 0), (-48, 6), (-112, 12), (170, -44), (.50, .45, 0, 36), (-.50, .70, .09, 32)),
    8: P(-.24, .24, (30, 8, 0), (-6, 4), (-86, 4), (-176, -44), (.50, .45, 0, 14), (-.50, 1.25, .02, 12)),
    10: P(-.28, .32, (-26, 10, 2), (90, 0), (10, 3), (-152, -38), (.50, .46, 0, -16), (-.50, 1.32, 0, -12)),
    12: P(-.32, .34, (-78, 11, 4), (160, -14), (84, 2), (-134, -30), (.50, .48, 0, -45), (-.50, 1.32, 0, -38), (0, 3)),
    15: P(-.32, .33, (-102, 11, 4), (190, -24), (102, -6), (-126, -28), (.50, .48, 0, -58), (-.50, 1.32, 0, -50), (0, 3)),
    30: P(-.30, .30, (-103, 10, 4), (190, -24), (100, -5), (-126, -30), (.50, .48, 0, -58), (-.50, 1.32, 0, -50), (0, 3)),
}
retour(C5, 30, 52, .8)

COUPS = [("KatanaV5_1", C1, E1, (11, 18)), ("KatanaV5_2", C2, E2, (7, 14)), ("KatanaV5_3", C3, E3, (7, 14)),
         ("KatanaV5_4", C4, E4, (7, 14)), ("KatanaV5_5", C5, E5, (7, 15))]


def tout():
    return [(nom, coup(c, e, nom, droit=True), e, traine) for nom, c, e, traine in COUPS]


def repos():
    """Boucle de 3 s : la pose de repos qui respire à peine."""
    return coup({0: REPOS, 90: SOUFFLE, 180: REPOS}, nom="KatanaRepos", droit=True)


if __name__ == "__main__":
    for nom, poses, e, tr in tout():
        controle(poses, nom, POINTE)
        ecrire(poses, Path(sys.argv[1]) / f"{nom}.rbxmx")
        print("  traînée", [round(x / 60, 3) for x in tr], "élan", e[0], "de", round(e[1] / 60, 3), "à", round(e[2] / 60, 3), "s")
    r = repos(); controle(r, "KatanaRepos", POINTE); ecrire(r, Path(sys.argv[1]) / "KatanaRepos.rbxmx", priorite=1, boucle=True)
