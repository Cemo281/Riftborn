"""Coup spécial du katana (R15) : armé à la hanche gauche, dash au travers de l'ennemi, pose tenue dos à lui,
puis coup sec du poignet : les entailles éclatent à l'image ECLAT. Part de la garde, hors du combo simple
(tools/combo_katana_r15.py). Les pieds sont donnés par rapport au corps, pas au sol.

Usage : python tools/special_katana_r15.py <dossier de sortie>   (le .rbxmx, prêt à publier)
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from anim_arme_r15 import controle, coup, ecrire, garde

G = garde()
ECLAT = 47
POINTE = 4.4  # main -> pointe (katana réduit à 78 % dans le jeu)

# --- armé à la hanche gauche, dash, dos à l'ennemi, coup sec du poignet ---------------------------
E = (12, 17, 23)
C = {
    0: G,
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

LIEN = 0
COUPS = [("KatanaDash", C, E, (17, 25), True)]


def tout():
    return [(nom, coup(c, e, nom, glisse=g), e, traine) for nom, c, e, traine, g in COUPS]


if __name__ == "__main__":
    for nom, poses, e, tr in tout():
        controle(poses, nom, POINTE)
        ecrire(poses, Path(sys.argv[1]) / f"{nom}.rbxmx")
        print("  traînée", [round(x / 60, 3) for x in tr], "élan", e[0], "de", round(e[1] / 60, 3), "à", round(e[2] / 60, 3), "s")
