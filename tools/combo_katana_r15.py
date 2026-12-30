"""Combo du katana (R15, 4 coups) : léger, rapide, glissé, le corps reste bas.

1 tranche montante hanche droite -> épaule gauche, 2 tranche tombante qui la croise (un X),
3 vrille sautée finie par une coupe à l'horizontale, 4 dash au travers de l'ennemi, pose tenue dos à lui,
puis coup sec du poignet : les entailles éclatent à l'image ECLAT.
Même format de clés que tools/combo_epee_r15.py (voir anim_arme_r15). Les coups 3 et 4 glissent :
leurs pieds sont donnés par rapport au corps, pas au sol.

Usage : python tools/combo_katana_r15.py <dossier de sortie>   (les .rbxmx, prêts à publier)
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from anim_arme_r15 import controle, coup, ecrire, garde

G = garde()
LIEN = 22
LIENS = {"KatanaV1_3": 29}
ECLAT = 47
POINTE = 4.4  # main -> pointe (katana réduit à 78 % dans le jeu)


def decale(cle, avance=0.0, tour=0):
    """Même pose, pieds avancés de `avance` studs et corps tourné de `tour` degrés (multiple de 360)."""
    k = dict(cle)
    for p in ("pd", "pg"):
        x, y, z, talon, lacet = k[p]; k[p] = (x, y + avance, z, talon, lacet + tour)
    k["t"] = (k["t"][0] + tour, *k["t"][1:]); k["tete"] = (k["tete"][0] + tour, k["tete"][1])
    return k


def suite(cles, avance, lien=LIEN, tour=0):
    k = {}
    for i in sorted(cles):
        if i <= lien: k = {**k, **cles[i]}
    return decale(k, -avance, -tour)


def pied(psi, dx, dy, z=0.0, talon=0, ouvert=0):
    """Pied donné dans le repère du corps tourné de psi degrés."""
    a = np.radians(psi); c, s = np.cos(a), np.sin(a)
    return (dx * c - dy * s, dx * s + dy * c, z, talon, psi + ouvert)


# --- 1 : montante, glissée du pied droit -----------------------------------------------------------
E1 = (2.2, 3, 9)
C1 = {
    0: G,
    3: dict(h=(.08, -.10, -.62), t=(-46, 14, 6, -14), tete=(0, 3), m=(90, -36, 1.32), b=(134, -4), g=(-46, -24, 1.3), pd=(.56, .9, .12, -4, -4), pg=(-.58, -.62, 0, 10, 32)),
    5: dict(h=(.10, .02, -.80), t=(-54, 18, 8, -18), m=(98, -40, 1.32), b=(156, -2), g=(-30, -10, 1.32), pd=(.54, 2.0, .10, -8, 0), pg=(-.58, -.55, 0, 30, 34)),
    8: dict(h=(.02, .26, -.76), t=(-12, 14, 0, 2), m=(42, -16, 1.44), b=(84, 12), g=(-66, -20, 1.36), pd=(.5, 3.05, .02, -4, 2), pg=(-.57, .1, .05, 42, 34)),
    10: dict(h=(-.04, .36, -.66), t=(18, 7, -6, 12), tete=(2, 0), m=(2, 8, 1.46), b=(40, 38), g=(-112, -26, 1.4), pd=(.5, 3.1, 0, 0, 4), pg=(-.56, .45, .04, 40, 32)),
    12: dict(h=(-.08, .38, -.56), t=(35, 1, -9, 16), m=(-34, 30, 1.46), b=(6, 64), g=(-142, -26, 1.42)),
    15: dict(h=(-.09, .36, -.52), t=(42, -3, -9, 18), tete=(2, -3), m=(-56, 40, 1.44), b=(-50, 82), g=(-154, -24, 1.42), pg=(-.55, .55, 0, 34, 30)),
    22: dict(h=(-.09, .30, -.50), t=(41, -2, -9, 17), m=(-58, 42, 1.4), b=(-86, 78), g=(-150, -30, 1.4), pg=(-.55, .55, 0, 28, 28)),
}
D2 = suite(C1, E1[0])
C1.update({
    32: dict(h=(0, .08, -.36), t=(8, 6, -2, 4), m=(8, -20, 1.38), b=(4, 54), g=(-60, -52, 1.38), pd=(.54, 2.9, .10, 0, -2), pg=(-.57, .9, .08, 12, 28)),
    44: decale(G, E1[0]),
})

# --- 2 : tombante, elle croise la première, glissée du pied gauche ----------------------------------
E2 = (2.2, 3, 9)
C2 = {
    0: D2,
    3: dict(h=(-.12, .08, -.40), t=(54, -3, -8, 22), tete=(4, 0), m=(-60, 56, 1.36), b=(-104, 62), g=(-140, -30, 1.36), pg=(-.52, -.7, .22, 26, 16)),
    5: dict(h=(-.12, .10, -.40), t=(56, 0, -7, 22), m=(-58, 54, 1.34), b=(-128, 46), g=(-120, -24, 1.34), pg=(-.48, .6, .22, 0, 8)),
    8: dict(h=(-.02, .26, -.62), t=(16, 15, 0, -2), m=(-20, 18, 1.44), b=(-56, 34), g=(-96, -14, 1.38), pg=(-.46, 2.35, .05, -10, 4), pd=(.5, .95, 0, 6, 0)),
    10: dict(h=(.06, .36, -.76), t=(-14, 23, 6, -14), tete=(0, 6), m=(20, -8, 1.46), b=(-2, 8), g=(-76, -6, 1.4), pg=(-.46, 2.55, 0, 0, 2), pd=(.5, 1.0, .02, 26, -8)),
    12: dict(h=(.10, .38, -.82), t=(-36, 25, 9, -20), m=(60, -26, 1.46), b=(46, -8), g=(-54, 4, 1.42), pd=(.52, 1.05, 0, 36, -14)),
    15: dict(h=(.12, .36, -.84), t=(-45, 25, 10, -22), m=(82, -31, 1.44), b=(84, -10), g=(-42, 8, 1.42), pd=(.52, 1.05, 0, 38, -18)),
    22: dict(h=(.11, .30, -.82), t=(-46, 24, 9, -20), m=(88, -31, 1.4), b=(98, -8), g=(-42, 2, 1.4), pd=(.52, 1.05, 0, 32, -18)),
}
D3 = suite(C2, E2[0])
C2.update({
    32: dict(h=(.04, .08, -.46), t=(-32, 14, 4, -6), m=(68, -44, 1.38), b=(54, 0), g=(-68, -46, 1.38), pd=(.56, 2.0, .14, 8, -10), pg=(-.52, 2.2, .06, 14, 14)),
    44: decale(G, E2[0]),
})

# --- 3 : vrille sautée vers la gauche, lame repliée, puis coupe à plat --------------------------------
E3 = (2.4, 4, 15)


def vrille(psi, z, bm, el, bb, bel, portee, saut, tete, talon=30, ecart=(.42, .15)):
    """bm, bb : azimut du bras et de la lame par rapport au corps."""
    return dict(h=(0, .05, z), t=(psi, 8, 4, -8), tete=(tete, 2), m=(bm - psi, el, portee), b=(bb - psi, bel), g=(-80 - psi, 0, 1.25),
                pd=pied(psi, ecart[0], ecart[1], saut, talon), pg=pied(psi, -ecart[0], -ecart[1], saut * .85, talon + 14))


C3 = {
    0: D3,
    4: dict(h=(.10, .10, -.98), t=(-60, 26, 9, -22), tete=(-14, 6), m=(100, -30, 1.3), b=(122, -4), g=(-20, -6, 1.3), pd=(.52, -.9, 0, 24, -20), pg=(-.46, .5, 0, 8, 6)),
    7: vrille(35, -.10, 66, -12, 126, 2, 1.2, .10, 10, 40),
    9: vrille(110, .52, 62, -8, 128, 4, 1.15, .62, 80),
    11: vrille(190, .78, 62, -5, 130, 4, 1.15, .86, 190),
    13: vrille(268, .62, 66, -4, 128, 3, 1.25, .66, 290),
    15: dict(vrille(328, .02, 78, -4, 116, 1, 1.4, .10, 345, 10), pd=(.5, .95, .10, -8, 356), pg=(-.55, -.85, .10, 30, 376)),
    17: dict(h=(-.02, .24, -.62), t=(366, 14, -3, 8), tete=(360, 4), m=(18, -8, 1.46), b=(66, 2), g=(-110, -10, 1.4), pd=(.5, 1.15, 0, 0, 362), pg=(-.58, -1.05, 0, 34, 390)),
    19: dict(h=(-.08, .34, -.84), t=(392, 18, -7, 16), m=(-26, -6, 1.46), b=(18, 8), g=(-140, -8, 1.42), pg=(-.58, -1.05, 0, 40, 392)),
    22: dict(h=(-.10, .34, -.90), t=(404, 19, -8, 18), m=(-68, -4, 1.44), b=(-32, 26), g=(-156, -6, 1.42)),
    29: dict(h=(-.09, .28, -.86), t=(403, 18, -8, 17), m=(-72, -4, 1.4), b=(-66, 40), g=(-152, -14, 1.4), pg=(-.58, -1.05, 0, 34, 390)),
}
D4 = suite(C3, 0, 29, 360)
C3.update({
    40: dict(h=(0, .06, -.42), t=(366, 10, -2, 4), m=(4, -30, 1.38), b=(0, 40), g=(-64, -50, 1.38), pd=(.54, .7, .10, 0, 358), pg=(-.58, -.8, .06, 14, 390)),
    52: decale(G, 0, 360),
})

# --- 4 : armé à la hanche gauche, dash, dos à l'ennemi, coup sec du poignet ---------------------------
E4 = (12, 17, 23)
C4 = {
    0: D4,
    6: dict(h=(-.06, .02, -.92), t=(48, 24, -5, 16), tete=(2, 4), m=(-54, -34, 1.1), b=(-134, 4), g=(-86, -40, 1.0), pd=(.56, .9, 0, 0, -6), pg=(-.6, -1.0, 0, 28, 32)),
    11: dict(h=(-.08, -.10, -1.14), t=(56, 32, -5, 18), tete=(0, 8), m=(-56, -44, .98), b=(-158, 6), g=(-74, -52, .95), pd=(.58, .85, 0, 0, -8), pg=(-.62, -1.1, 0, 36, 34)),
    16: dict(h=(-.08, -.16, -1.20), t=(58, 34, -5, 18), tete=(0, 10), m=(-56, -46, .96), b=(-162, 7), g=(-72, -54, .95), pg=(-.62, -1.1, 0, 44, 34)),
    18: dict(h=(-.04, .22, -.96), t=(38, 40, -3, 10), tete=(0, 12), m=(-46, -30, 1.2), b=(-128, 2), g=(-100, -30, 1.2), pd=(.5, 1.1, .12, -10, 0), pg=(-.5, -1.35, .22, 60, 14)),
    20: dict(h=(0, .34, -.92), t=(6, 36, 2, -4), m=(-8, -12, 1.44), b=(-54, -2), g=(-92, -8, 1.36), pd=(.48, 1.25, .08, -8, 0), pg=(-.5, -1.4, .20, 60, 10)),
    22: dict(h=(.06, .34, -.98), t=(-32, 28, 7, -16), tete=(-2, 8), m=(50, -8, 1.46), b=(4, 4), g=(-62, 4, 1.42), pd=(.52, 1.25, .02, -4, 0), pg=(-.56, -1.4, .08, 52, 20)),
    24: dict(h=(.09, .28, -1.06), t=(-52, 23, 9, -20), tete=(-4, 6), m=(88, -4, 1.46), b=(50, 18), g=(-48, 10, 1.44), pd=(.56, 1.2, 0, 0, -4), pg=(-.62, -1.45, 0, 44, 30)),
    28: dict(h=(.10, .22, -1.10), t=(-60, 21, 10, -22), tete=(-6, 5), m=(108, 0, 1.46), b=(104, 44), g=(-42, 12, 1.44)),
    40: dict(h=(.10, .20, -1.12), t=(-61, 21, 10, -22), m=(110, 0, 1.45), b=(118, 46), g=(-42, 10, 1.44)),
    44: dict(h=(.08, .18, -1.02), t=(-56, 17, 8, -20), m=(100, 18, 1.40), b=(96, 72), g=(-44, 2, 1.42)),
    47: dict(h=(.10, .20, -1.14), t=(-62, 22, 10, -22), tete=(-6, 12), m=(90, -18, 1.44), b=(48, -4), g=(-40, 16, 1.44)),
    58: dict(h=(.10, .18, -1.10), t=(-60, 21, 9, -21), m=(90, -18, 1.42), b=(50, -4), g=(-42, 8, 1.42)),
    68: dict(h=(.03, .05, -.60), t=(-38, 13, 4, -6), tete=(-2, 4), m=(62, -46, 1.40), b=(48, 0), g=(-60, -46, 1.38), pd=(.57, .8, .06, 4, -8), pg=(-.6, -1.0, .06, 22, 30)),
    80: G,
}

COUPS = [("KatanaV1_1", C1, E1, (6, 14), False), ("KatanaV1_2", C2, E2, (6, 14), False),
         ("KatanaV1_3", C3, E3, (14, 21), True), ("KatanaV1_4", C4, E4, (17, 25), True)]


def tout():
    return [(nom, coup(c, e, nom, glisse=g), e, traine) for nom, c, e, traine, g in COUPS]


if __name__ == "__main__":
    for nom, poses, e, tr in tout():
        controle(poses, nom, POINTE)
        ecrire(poses, Path(sys.argv[1]) / f"{nom}.rbxmx")
        print("  traînée", [round(x / 60, 3) for x in tr], "élan", e[0], "de", round(e[1] / 60, 3), "à", round(e[2] / 60, 3), "s")
