"""Largage du vaisseau en R15 : plongeon + salto (`Chute`), puis atterrissage une main au sol (`Atterrissage`).

    python tools/largage_r15.py <dossier>      écrit un .rbxmx par animation

Moteur et format des clés : tools/anim_arme_r15.py. Les poses sont décrites debout ; `BASCULE` tourne ensuite
tout le corps autour du bassin (degrés vers l'avant, 360 = un salto complet). Dernière pose de la chute =
première de l'atterrissage.
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from anim_arme_r15 import coup, ecrire, pchip, rot

EP = (0, 0, 0, 0)


def P(z, y, pen, tete, m, b, g, pd, pg, rou=0, lac=0):
    """z, y : bassin ; pen, rou, lac : buste ; m, g = (az, el, pli) bras ; b = (az, el) lame ; pd, pg = (x, y, z, talon)."""
    return dict(h=(0, y, z), t=(lac, pen, rou, 0), tete=(0, tete), m=m, b=b, g=g, deux=0, ep=EP, art=1,
                pd=(*pd, -8), pg=(*pg, 8))


PRET = P(-.12, 0, 8, 22, (82, 38, 28), (20, 62), (-82, 38, 28), (.62, .30, .05, 12), (-.62, -.25, .05, 30))
CHUTE = {
    0: P(-.55, -.1, 38, 10, (160, -38, 25), (175, 50), (-160, -38, 25), (.5, .1, 0, 0), (-.5, -.1, 0, 10)),
    8: P(.30, .1, -8, -25, (18, 58, 12), (30, -30), (-18, 58, 12), (.45, -.45, .0, 50), (-.5, .35, .95, 20)),
    20: P(.38, 0, -12, -42, (98, 14, 20), (20, 40), (-98, 14, 20), (.66, -.80, .10, 60), (-.66, -.60, .35, 60)),
    40: P(.42, 0, -6, -48, (150, -52, 8), (165, 38), (-150, -52, 8), (.42, -.30, .0, 62), (-.42, -.55, .05, 62)),
    49: P(0, 0, 22, 15, (60, -35, 55), (0, 50), (-60, -35, 55), (.42, .45, .75, 35), (-.42, .40, .70, 35)),
    57: P(0, 0, 48, 50, (26, -42, 75), (-10, 45), (-26, -42, 75), (.42, .62, 1.10, 25), (-.42, .62, 1.10, 25)),
    66: P(0, 0, 26, 35, (66, 0, 50), (10, 70), (-66, 0, 50), (.52, .50, .55, 15), (-.52, .30, .50, 20)),
    78: PRET,
}
BASCULE = {0: 0, 8: 22, 20: 92, 40: 116, 49: 185, 57: 268, 66: 338, 73: 360, 78: 360}

SOL = dict(pd=(.85, .62, 0, 0), pg=(-.72, -.72, 0, 58))
BAS = P(-1.22, -.05, 66, 12, (128, 22, 8), (40, 32), (-34, -46, 12), **SOL, rou=-10, lac=-14)
ATTERRISSAGE = {
    0: PRET,
    4: P(-.80, -.05, 44, 24, (108, 34, 14), (30, 45), (-40, -50, 12), (.80, .55, 0, 0), (-.70, -.65, 0, 45), -5, -8),
    8: BAS,
    13: {**BAS, "h": (0, -.05, -1.14)},
    26: {**BAS, "h": (0, -.05, -1.17), "tete": (0, -4)},
    39: P(-.55, 0, 30, 0, (100, -22, 24), (30, 35), (-50, -50, 30), (.72, .48, 0, 0), (-.64, -.45, 0, 30), -3, -8),
    54: P(-.06, 0, 4, 0, (50, -72, 16), (10, 12), (-50, -72, 16), (.55, .18, 0, 0), (-.55, -.12, 0, 0)),
}


def chute():
    poses = coup(CHUTE, nom="Chute", glisse=True, libre=True)
    k = sorted(BASCULE); angles = pchip(k, [[BASCULE[i]] for i in k], np.arange(len(poses)))[:, 0]
    for o, a in zip(poses, angles):
        G = rot([1, 0, 0], -a)
        for p in o:
            if p == "_lame":
                o[p] = (G @ o[p][0], o[p][1])
            elif not p.startswith("_"):
                o[p] = (G @ o[p][0], o[p][1])  # décalages : repère de la pièce parente, inchangés
    return poses


def atterrissage():
    return coup(ATTERRISSAGE, nom="Atterrissage", glisse=True, libre=True)


LIEN = 78


def tout():
    return [("Chute", chute(), (0, 0, 0), None), ("Atterrissage", atterrissage(), (0, 0, 0), None)]


if __name__ == "__main__":
    for nom, poses, *_ in tout():
        ecrire(poses, Path(sys.argv[1]) / f"{nom}.rbxmx", priorite=5)
    mains = [float(o["_mainG"][2]) for o in atterrissage()]
    print("main gauche au plus bas :", round(min(mains), 2), "stud du sol")
