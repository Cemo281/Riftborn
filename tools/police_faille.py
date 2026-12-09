"""
Police sur mesure « FAILLE » de Riftborn : génère les planches de lettres pour Roblox.

    python tools/police_faille.py <dossier_images> <module_luau>

Sorties :
  - <dossier_images>/faille_lettres.png : lettres nettes, blanches (le jeu les teinte)
  - <dossier_images>/faille_halo.png    : les mêmes, floues, pour le halo néon
  - <module_luau> : position de chaque lettre sur les planches (FailleGlyphs.luau)

Lettres dessinées sur une grille : capitale de 10 unités de haut, trait de 2 (lignes
médianes à 1 du bord), y vers le haut. Coins coupés à 45° en haut à gauche et en bas à
droite, italique, et une faille en zigzag qui fend chaque lettre à mi-hauteur (la moitié
haute glisse vers la droite ; les failles se raccordent d'une lettre à l'autre).
Les identifiants des images publiées se mettent à la main dans le module Luau généré
(champs FILL_IMAGE et HALO_IMAGE), qui les garde d'une génération à l'autre.
"""
import math
import os
import random
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# ---------- Dessin ----------
L, R, B, T, M, C = 1, 6, 1, 9, 5, 1.6
W = 7
STROKE = 2.0
Y_MIN, Y_MAX = -2.0, 12.7  # cédille et virgule en bas, accents en haut
SHEAR = 0.26  # italique (penché autour du milieu de la capitale)
CRACK_Y, CRACK_GAP, CRACK_SHIFT = 5.3, 0.42, 0.5
GAP = 1.6  # espace entre deux lettres


def O_path(l=L, r=R):
    return [(l + C, T), (r, T), (r, B + C), (r - C, B), (l, B), (l, T - C), (l + C, T)]


# (largeur, traits du corps (coupés à la boîte de la lettre), marques libres (accents...))
G = {
    'A': (W, [[(L, B), (L, T - C), (L + C, T), (R, T), (R, B)], [(L, M), (R, M)]]),
    'B': (W, [[(L, M), (R, M), (R, B + C), (R - C, B), (L, B), (L, T), (R - 0.6 - C, T), (R - 0.6, T - C), (R - 0.6, M)]]),
    'C': (W, [[(R, T), (L + C, T), (L, T - C), (L, B), (R, B)]]),
    'D': (W, [[(L, T), (R - C, T), (R, T - C), (R, B + C), (R - C, B), (L, B), (L, T)]]),
    'E': (W, [[(R, T), (L, T), (L, B), (R, B)], [(L, M), (R - 1, M)]]),
    'F': (W, [[(R, T), (L, T), (L, B)], [(L, M), (R - 1, M)]]),
    'G': (W, [[(R, T), (L + C, T), (L, T - C), (L, B), (R, B), (R, M), (3.6, M)]]),
    'H': (W, [[(L, B), (L, T)], [(R, B), (R, T)], [(L, M), (R, M)]]),
    'I': (3, [[(1, B), (1, T)]]),
    'J': (W, [[(R, T), (R, B + C), (R - C, B), (L, B), (L, B + 2.2)]]),
    'K': (W, [[(L, B), (L, T)], [(L, M), (2.6, M), (R, T)], [(2.6, M), (R, B)]]),
    'L': (W - 0.5, [[(L, T), (L, B), (R - 0.5, B)]]),
    'M': (8, [[(L, B), (L, T), (4, M + 0.6), (7, T), (7, B)]]),
    'N': (W, [[(L, B), (L, T), (R, B), (R, T)]]),
    'O': (W, [O_path()]),
    'P': (W, [[(L, B), (L, T), (R, T), (R, M + C), (R - C, M), (L, M)]]),
    'Q': (W, [O_path(), [(3.8, B + 2.6), (R + 1, B - 1.6)]]),
    'R': (W, [[(L, B), (L, T), (R, T), (R, M + C), (R - C, M), (L, M)], [(R - C, M), (R, M - 1.4), (R, B)]]),
    'S': (W, [[(R, T), (L + C, T), (L, T - C), (L, M), (R, M), (R, B + C), (R - C, B), (L, B)]]),
    'T': (W, [[(0, T), (W, T)], [(3.5, T), (3.5, B)]]),
    'U': (W, [[(L, T), (L, B), (R - C, B), (R, B + C), (R, T)]]),
    'V': (W, [[(L, T), (L, M - 0.5), (3.5, B), (R, M - 0.5), (R, T)]]),
    'W': (8, [[(L, T), (L, B), (4, M - 0.6), (7, B), (7, T)]]),
    'X': (W, [[(L, T), (L, T - 1), (R, B + 1), (R, B)], [(R, T), (R, T - 1), (L, B + 1), (L, B)]]),
    'Y': (W, [[(L, T), (L, M + 1), (3.5, M - 1), (R, M + 1), (R, T)], [(3.5, M - 1), (3.5, B)]]),
    'Z': (W, [[(L, T), (R, T), (R, T - 1), (L, B + 1), (L, B), (R, B)]]),
    'Œ': (11, [[(6, T), (L + C, T), (L, T - C), (L, B), (6, B)], [(6, B), (6, T)], [(6, T), (10, T)], [(6, B), (10, B)], [(6, M), (9, M)]]),
    '0': (W, [O_path(), [(L + 1, B + 1.5), (R - 1, T - 1.5)]]),
    '1': (5, [[(1, T - 2.2), (3.2, T), (3.2, B)], [(1, B), (4.8, B)]]),
    '2': (W, [[(L, T), (R, T), (R, M + C), (R - C, M), (L, M), (L, B), (R, B)]]),
    '3': (W, [[(L, T), (R, T), (R, B + C), (R - C, B), (L, B)], [(L + 1.6, M), (R, M)]]),
    '4': (W, [[(L, T), (L, M), (R, M)], [(R, T), (R, B)]]),
    '5': (W, [[(R, T), (L, T), (L, M), (R, M), (R, B + C), (R - C, B), (L, B)]]),
    '6': (W, [[(R, T), (L + C, T), (L, T - C), (L, B), (R - C, B), (R, B + C), (R, M), (L, M)]]),
    '7': (W, [[(L, T), (R, T), (R, M + 0.5), (3, B)]]),
    '8': (W, [O_path(), [(L, M), (R, M)]]),
    '9': (W, [[(R, M), (L, M), (L, T - C), (L + C, T), (R, T), (R, B), (L, B)]]),
    '-': (5, [[(0.8, M), (4.2, M)]]),
    '+': (6, [[(0.8, M), (5.2, M)], [(3, M - 2.2), (3, M + 2.2)]]),
    '/': (5, [[(0.6, B - 0.4), (4.4, T + 0.4)]]),
    '%': (7, [[(1, T), (1, T - 2)], [(6, B), (6, B + 2)], [(0.6, B - 0.4), (6.4, T + 0.4)]]),
    '.': (3, [[(1, B), (1, B + 0.2)]]),
    ':': (3, [[(1, B), (1, B + 0.2)], [(1, M + 1.5), (1, M + 1.7)]]),
    '!': (3, [[(1, T), (1, M - 0.5)], [(1, B), (1, B + 0.2)]]),
    '?': (6, [[(1, T), (5, T), (5, M + 1), (3, M + 1), (3, M - 1)], [(3, B), (3, B + 0.2)]]),
    "'": (3, [[(1, T), (1, T - 2.4)]]),
    ',': (3, [[(1, B), (1, B + 0.2)]], [[(1.4, 0.4), (0.4, -1.6)]]),
    ' ': (4, []),
}


def accent(base, kind):
    w, paths = G[base][0], G[base][1]
    cx = w / 2
    marks = {
        'aigu': [[(cx - 1.1, 10.9), (cx + 1.1, 12.2)]],
        'grave': [[(cx - 1.1, 12.2), (cx + 1.1, 10.9)]],
        'circ': [[(cx - 1.7, 10.9), (cx, 12.2), (cx + 1.7, 10.9)]],
        'trema': [[(cx - 1.5, 11.2), (cx - 1.5, 11.9)], [(cx + 1.5, 11.2), (cx + 1.5, 11.9)]],
        'cedille': [[(cx, 0.3), (cx, -0.6), (cx - 1.3, -1.6)]],
    }[kind]
    return (w, paths, marks)


for ch, base, kind in [('É', 'E', 'aigu'), ('È', 'E', 'grave'), ('Ê', 'E', 'circ'), ('Ë', 'E', 'trema'),
                       ('À', 'A', 'grave'), ('Â', 'A', 'circ'), ('Ç', 'C', 'cedille'), ('Î', 'I', 'circ'),
                       ('Ï', 'I', 'trema'), ('Ô', 'O', 'circ'), ('Û', 'U', 'circ'), ('Ù', 'U', 'grave'),
                       ('Ü', 'U', 'trema')]:
    G[ch] = accent(base, kind)

MARK_STROKE = 0.85


def seg_poly(p, q, hw, to_px):
    (x1, y1), (x2, y2) = p, q
    dx, dy = x2 - x1, y2 - y1
    n = math.hypot(dx, dy) or 1e-6
    ux, uy = dx / n, dy / n
    nx, ny = -uy, ux
    a = (x1 - ux * hw, y1 - uy * hw)
    b = (x2 + ux * hw, y2 + uy * hw)
    pts = [(a[0] + nx * hw, a[1] + ny * hw), (b[0] + nx * hw, b[1] + ny * hw),
           (b[0] - nx * hw, b[1] - ny * hw), (a[0] - nx * hw, a[1] - ny * hw)]
    return [to_px(x, y) for x, y in pts]


def glyph_mask(ch, S, pad):
    """Masque d'une lettre (Image L) et coordonnées (unités) de son coin haut gauche."""
    entry = G[ch]
    w, body = entry[0], entry[1]
    marks = entry[2] if len(entry) > 2 else []
    over = SHEAR * max(Y_MAX - 5, 5 - Y_MIN)
    x0, x1 = -over - pad, w + over + CRACK_SHIFT + pad
    y0, y1 = Y_MIN - pad, Y_MAX + pad
    SS = 4
    s = S * SS
    size = (int(round((x1 - x0) * S)) * SS, int(round((y1 - y0) * S)) * SS)

    def to_px(x, y):
        return ((x - x0) * s, (y1 - y) * s)

    # corps de la lettre, coupé à sa boîte (bords nets)
    body_img = Image.new('L', size, 0)
    d = ImageDraw.Draw(body_img)
    for path in body:
        for p, q in zip(path, path[1:]):
            d.polygon(seg_poly(p, q, STROKE / 2, to_px), fill=255)
    box = Image.new('L', size, 0)
    bx0, by0 = to_px(0, 10)
    bx1, by1 = to_px(w, 0)
    ImageDraw.Draw(box).rectangle([bx0, by0, bx1, by1], fill=255)
    a = np.minimum(np.asarray(body_img), np.asarray(box))
    # marques (accents, cédille, virgule) : traits fins, non coupés
    mark_img = Image.new('L', size, 0)
    d = ImageDraw.Draw(mark_img)
    for path in marks:
        for p, q in zip(path, path[1:]):
            d.polygon(seg_poly(p, q, MARK_STROKE / 2, to_px), fill=255)
    a = np.maximum(a, np.asarray(mark_img)).astype(np.float32)

    # faille : zigzag d'un bord à l'autre (même hauteur aux bords, pour se raccorder)
    rng = random.Random(ord(ch) * 7919)
    kx = w * rng.uniform(0.3, 0.7)
    ky = CRACK_Y + rng.uniform(-0.45, 0.45)
    xs_u = x0 + (np.arange(size[0]) + 0.5) / s
    yc_u = np.interp(xs_u, [0, kx, w], [CRACK_Y, ky, CRACK_Y])
    yc_px = (y1 - yc_u) * s
    yy = np.arange(size[1])[:, None]
    top = yy < (yc_px[None, :] - CRACK_GAP * s / 2)
    bot = yy > (yc_px[None, :] + CRACK_GAP * s / 2)
    shift = int(round(CRACK_SHIFT * s))
    top_part = np.roll(np.where(top, a, 0), shift, axis=1)
    top_part[:, :shift] = 0
    a = np.maximum(top_part, np.where(bot, a, 0))

    # italique : x' = x + SHEAR * (y - 5)
    img = Image.fromarray(a.astype(np.uint8))
    yc_mid = (y1 - 5) * s
    img = img.transform(size, Image.AFFINE, (1, SHEAR, -SHEAR * yc_mid, 0, 1, 0), resample=Image.BICUBIC)
    img = img.resize((size[0] // SS, size[1] // SS), Image.LANCZOS)
    return img, (x0, y1)


def pack(images, width):
    """Rangement en étagères ; renvoie la planche et la position de chaque image."""
    x = y = row_h = 0
    pos = {}
    for key, im in images.items():
        w, h = im.size
        if x + w > width:
            x, y = 0, y + row_h + 2
            row_h = 0
        pos[key] = (x, y)
        x += w + 2
        row_h = max(row_h, h)
    sheet = Image.new('RGBA', (width, y + row_h), (255, 255, 255, 0))
    for key, im in images.items():
        white = Image.new('RGBA', im.size, (255, 255, 255, 255))
        white.putalpha(im)
        sheet.paste(white, pos[key])
    return sheet, pos


FILL_S, FILL_PAD = 9, 0.25
HALO_S, HALO_PAD, HALO_BLUR = 4.5, 2.4, 0.75


def main():
    out_dir, luau_path = sys.argv[1], sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    fills, halos, origins_fill, origins_halo = {}, {}, {}, {}
    for ch in G:
        if ch == ' ':
            continue
        im, org = glyph_mask(ch, FILL_S, FILL_PAD)
        fills[ch], origins_fill[ch] = im, org
        big, org_h = glyph_mask(ch, FILL_S, HALO_PAD)
        blur = big.filter(ImageFilter.GaussianBlur(HALO_BLUR * FILL_S))
        blur = blur.point(lambda v: min(255, int(v * 1.8)))
        halos[ch] = blur.resize((int(big.size[0] * HALO_S / FILL_S), int(big.size[1] * HALO_S / FILL_S)), Image.LANCZOS)
        origins_halo[ch] = org_h
    fill_sheet, fill_pos = pack(fills, 1024)
    halo_sheet, halo_pos = pack(halos, 1024)
    assert fill_sheet.size[1] <= 1024 and halo_sheet.size[1] <= 1024, (fill_sheet.size, halo_sheet.size)
    fill_sheet.save(os.path.join(out_dir, 'faille_lettres.png'))
    halo_sheet.save(os.path.join(out_dir, 'faille_halo.png'))

    # identifiants déjà publiés : gardés d'une génération à l'autre
    ids = {'FILL_IMAGE': '', 'HALO_IMAGE': ''}
    if os.path.exists(luau_path):
        old = open(luau_path, encoding='utf-8').read()
        for k in ids:
            m = re.search(k + r' = "([^"]*)"', old)
            if m:
                ids[k] = m.group(1)

    def rect(pos, im, org, S):
        x, y = pos
        w, h = im.size
        return '{ %d, %d, %d, %d, %.4f, %.4f, %.4f, %.4f }' % (x, y, w, h, org[0], org[1], w / S, h / S)

    lines = []
    for ch in G:
        adv = G[ch][0]
        if ch == ' ':
            lines.append('\t[" "] = { adv = %g },' % adv)
            continue
        key = ch.replace('\\', '\\\\').replace('"', '\\"')
        lines.append('\t["%s"] = { adv = %g, fill = %s, halo = %s },' % (
            key, adv,
            rect(fill_pos[ch], fills[ch], origins_fill[ch], FILL_S),
            rect(halo_pos[ch], halos[ch], origins_halo[ch], HALO_S)))
    luau = f'''--!strict
--[[
	FailleGlyphs (généré par tools/police_faille.py : ne pas modifier à la main,
	sauf FILL_IMAGE et HALO_IMAGE, gardés à chaque génération)

	Position des lettres de la police FAILLE sur ses deux planches.
	Chaque rectangle : x, y, largeur, hauteur (pixels de la planche), puis le coin haut
	gauche de l'image en unités de la grille (x, y ; y vers le haut, ligne de base à 0,
	capitale de 0 à 10) et la taille de l'image en unités.
]]

return {{
	FILL_IMAGE = "{ids['FILL_IMAGE']}",
	HALO_IMAGE = "{ids['HALO_IMAGE']}",
	GAP = {GAP},
	CAP = 10,
	glyphs = {{
{chr(10).join(lines)}
	}},
}}
'''
    open(luau_path, 'w', encoding='utf-8', newline='\n').write(luau)
    print('planches', fill_sheet.size, halo_sheet.size, '-', len(G), 'caractères')


if __name__ == '__main__':
    main()
