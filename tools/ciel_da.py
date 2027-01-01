"""Ciel du Nexus très sombre, violet calmé : mêmes nuages, teintes violettes tirées vers le bleu nuit.

Usage : python tools/ciel_da.py <dossier des faces nexus_*.png> <dossier de sortie>
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

GARDE = .42  # part du violet d'origine gardée
FORCE = .72  # luminosité des zones violettes
NOIR = .7  # luminosité de tout le ciel : ville dans le noir
NUIT = np.array([.56, .74, 1.25])  # teinte bleu nuit, à luminance proche


def calmer(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    # violet = le vert est bien plus bas que le rouge ET le bleu
    v = np.clip((np.minimum(r, b) - g) / .12, 0, 1)[..., None]
    lum = (rgb @ np.array([.30, .59, .11]))[..., None]
    calme = (rgb * GARDE + lum * 1.25 * NUIT * (1 - GARDE)) * FORCE
    return (rgb + (calme - rgb) * v) * NOIR


if __name__ == "__main__":
    source, sortie = Path(sys.argv[1]), Path(sys.argv[2])
    sortie.mkdir(parents=True, exist_ok=True)
    bruit = np.random.default_rng(3)
    for f in sorted(source.glob("*.png")):
        c = calmer(np.asarray(Image.open(f).convert("RGB"), float) / 255)
        c = c + (bruit.random(c.shape[:2]) - .5)[..., None] / 255  # contre les bandes
        Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).save(sortie / f.name.replace("nexus_", "da_ciel_nexus_"))
