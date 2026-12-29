"""Peint le ciel du Nexus : 6 faces de skybox 1024 x 1024 et un aperçu panoramique.

Nuit après la pluie : nuages bas éclairés par la ville (bleu, un peu de rose), haut du ciel
noir violet, et au nord les nuages s'enroulent autour de la faille (lueur violette).

Usage : python tools/ciel_nexus.py <dossier de sortie> [--apercu] (aperçu seul, quelques secondes)
Orientation relevée dans Studio : Ft = -Z (nord), Bk = +Z, Lf = +X, Rt = -X ;
Up a son haut vers +X et sa droite vers -Z.
Roblox noircit tout skybox la nuit : l'ambiance doit rester à ClockTime 12,2 (soleil masqué).
"""
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

T = 1024
rng = np.random.default_rng(7)
PERM = rng.permutation(256)
ANG = rng.uniform(0, 2 * np.pi, 256)
GX, GY = np.cos(ANG), np.sin(ANG)


def srgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float) / 255


ZENITH = srgb("#0B0618")
NIGHT = srgb("#101A38")
HORIZON = srgb("#1B2C4C")  # proche de la couleur du brouillard : la ville lointaine s'y fond
BLUE = srgb("#2C6FA8")
CYAN = srgb("#3F9FBF")
PINK = srgb("#B8408F")
VIOLET = srgb("#8A3FFF")
MAGENTA = srgb("#C04BFF")
RIFT = np.array([-.01, .37, -.93])  # direction de Decor.Ville.FailleCiel vue de la place
RIFT /= np.linalg.norm(RIFT)


def perlin(x, y):
    xi, yi = np.floor(x).astype(int), np.floor(y).astype(int)
    xf, yf = x - xi, y - yi
    u, v = (t * t * t * (t * (t * 6 - 15) + 10) for t in (xf, yf))

    def g(i, j):
        h = PERM[(PERM[(xi + i) & 255] + yi + j) & 255]
        return GX[h] * (xf - i) + GY[h] * (yf - j)
    a = g(0, 0) + u * (g(1, 0) - g(0, 0))
    b = g(0, 1) + u * (g(1, 1) - g(0, 1))
    return (a + v * (b - a)) * 1.5


def fbm(x, y, octaves):
    total, amp = 0, .5
    for _ in range(octaves):
        total = total + amp * perlin(x, y)
        x, y, amp = 1.63 * x - 1.18 * y + 17.3, 1.18 * x + 1.63 * y - 9.1, amp * .52
    return total


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t[..., None]


def sky(d):
    """Couleur (0-1) pour un tableau de directions (x, y haut, z)."""
    d = d / np.linalg.norm(d, axis=-1, keepdims=True)
    x, y, z = d[..., 0], d[..., 1], d[..., 2]
    up = np.maximum(y, 0)
    near = d @ RIFT  # 1 au centre de la faille
    # plafond de nuages vu en perspective
    k = 1 / (up + .16)
    px, pz = x * k * 1.05, z * k * 1.05
    # les nuages s'enroulent autour de la faille
    kr = 1 / (RIFT[1] + .16)
    cx, cz = RIFT[0] * kr * 1.05, RIFT[2] * kr * 1.05
    rx, rz = px - cx, pz - cz
    r = np.hypot(rx, rz)
    turn = 2.6 * np.exp(-r * 1.15)
    qx = cx + rx * np.cos(turn) - rz * np.sin(turn)
    qz = cz + rx * np.sin(turn) + rz * np.cos(turn)

    wx, wz = fbm(qx * .8 + 3, qz * .8, 4), fbm(qx * .8, qz * .8 + 8, 4)
    big = fbm(qx * .62 + 1.5 * wx, qz * .62 + 1.5 * wz, 7)
    fine = fbm(qx * 1.9 + 1.2 * wz + 40, qz * 1.9 - 1.2 * wx, 6)
    cover = step(-.62, .12, big + .32 * fine)
    # relief : dessous des nuages plus clair là où la masse descend
    belly = step(-.32, .50, big + .75 * fine)

    c = mix(NIGHT, ZENITH, step(.05, .75, up))
    low = np.exp(-up * 3.1)  # la lueur de la ville baisse avec la hauteur
    az = np.arctan2(x, -z)  # 0 = nord, positif vers l'est
    pink = np.exp(-((np.abs(az) - 2.0) / .55) ** 2) * (.65 + .8 * fbm(az * 1.3 + 5, up * 2, 3))
    glow = mix(BLUE, CYAN, step(-.3, .5, fbm(az * 1.1, up * 2 + 30, 3)))
    glow = mix(glow, PINK, np.clip(pink, 0, .85))
    light = (.13 + .50 * low) * (.20 + .80 * belly)
    clouds = ZENITH * 1.25 + glow * light[..., None]
    c = mix(c, clouds, cover * (.55 + .45 * step(0, .12, up)))

    # faille : halo dans les nuages, plus vif sur leurs bords
    halo = np.exp(-(1 - near) * 9) * .50 + np.exp(-(1 - near) * 42) * .42
    edge = 1 - np.abs(cover * 2 - 1)
    c = c + mix(VIOLET, MAGENTA, step(.9, 1, near)) * (halo * (.28 + .5 * belly + .45 * edge))[..., None]

    # horizon : tout se fond dans la brume de la ville
    c = mix(c, HORIZON, np.exp(-up * 11) * .9)
    below = step(0, -.12, y)
    return mix(c, HORIZON * .8, below)


def save(rgb, path):
    noise = (rng.random(rgb.shape[:2]) - rng.random(rgb.shape[:2]))[..., None] / 255  # contre les bandes
    Image.fromarray((np.clip(rgb + noise, 0, 1) * 255 + .5).astype(np.uint8)).save(path)


def face(job):
    out, name = job
    n = 64 if name == "Dn" else T  # sous l'horizon : une couleur unie
    s = (np.arange(n) + .5) / n * 2 - 1
    u, v = np.meshgrid(s, -s)  # u vers la droite, v vers le haut
    o = np.ones_like(u)
    axes = {"Ft": (u, v, -o), "Bk": (-u, v, o), "Lf": (o, v, u), "Rt": (-o, v, -u),
            "Up": (v, o, -u), "Dn": (v, -o, u)}[name]
    save(sky(np.stack(axes, -1)), out / f"nexus_{name}.png")


def preview(out):
    lon, lat = np.meshgrid((np.arange(1200) + .5) / 1200 * 2 * np.pi - np.pi,
                           np.pi / 2 - (np.arange(450) + .5) / 450 * np.pi * .56)
    save(sky(np.stack((np.sin(lon) * np.cos(lat), np.sin(lat), -np.cos(lon) * np.cos(lat)), -1)),
         out / "apercu.png")


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    preview(out)
    if "--apercu" not in sys.argv:
        with ProcessPoolExecutor(3) as pool:
            list(pool.map(face, [(out, n) for n in ("Ft", "Bk", "Lf", "Rt", "Up", "Dn")]))
