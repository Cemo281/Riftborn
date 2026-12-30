"""Sons de l'épée émoussée (synthèse, aucun échantillon) : souffles lourds, chocs sourds, lame contre le sol.

Usage : python tools/sons_epee.py <dossier>   (.wav mono 44,1 kHz)
"""
import sys
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

SR = 44100
rng = np.random.default_rng(7)


def t(d): return np.arange(int(d * SR)) / SR


def bruit(d, bas, haut):
    return sosfilt(butter(2, [bas, haut], "band", fs=SR, output="sos"), rng.standard_normal(int(d * SR)))


def souffle(d, grave, aigu, pic=.55):
    """Air déplacé par une lame large : le bruit monte vers l'aigu au passage, puis retombe."""
    x = t(d) / d; e = np.exp(-((x - pic) / .20) ** 2); m = np.exp(-((x - pic) / .13) ** 2)
    y = bruit(d, grave, grave * 2.4) * e * 1.3 + bruit(d, aigu, aigu * 2) * m * .55
    return y * np.minimum(1, np.minimum(x, 1 - x) / .06)


def choc(d, f0, f1, metal, sec, gravier=0.0):
    """Coup sourd (corps grave qui descend) + métal mat, très amorti : la lame ne chante pas."""
    x = t(d); phase = 2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-x / .03)) / SR
    y = np.sin(phase) * np.exp(-x / (d * .22)) + bruit(d, 200, 1800) * np.exp(-x / .018) * 1.2
    for f, a, k in ((413, 1, 1), (1127, .8, .7), (1873, .5, .5), (2690, .35, .35)):
        y += metal * a * np.sin(2 * np.pi * f * x + a) * np.exp(-x / (sec * k))
    if gravier:
        y += bruit(d, 900, 5000) * (rng.random(len(x)) < .012) * 9 * gravier * np.exp(-x / .14)
    return np.tanh(y * 1.4) * np.minimum(1, (x[-1] - x) / .03)


SONS = {
    "epee_souffle1": souffle(.34, 170, 620), "epee_souffle2": souffle(.32, 200, 760), "epee_souffle3": souffle(.34, 180, 850),
    "epee_souffle4": souffle(.44, 120, 480, .62), "epee_impact": choc(.32, 170, 62, .22, .07), "epee_sol": choc(.75, 120, 38, .34, .16, 1.0),
}
if __name__ == "__main__":
    d = Path(sys.argv[1]); d.mkdir(parents=True, exist_ok=True)
    for n, y in SONS.items():
        y = y / np.abs(y).max() * .9; wavfile.write(d / f"{n}.wav", SR, (y * 32767).astype("int16"))
        print(n, round(len(y) / SR, 2), "s, moyenne", round(float(np.sqrt((y ** 2).mean())), 2))
