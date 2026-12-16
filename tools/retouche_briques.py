# Murs v7 : les plaques de brique rapiécées des détails d'étage (Details_Etage1 à 4).
# v6 (refusée par le cerveau) : la plaque faisait « autocollant » (orange vif et saturé, bord net de la découpe).
# v7 : on redessine l'intérieur de chaque plaque au lieu de seulement teinter l'ancien dessin :
#   - texture passée de 512 à 1024 (le reste de l'image est seulement agrandi) ;
#   - briques sombres et sales, proches du béton (brun gris), une teinte par brique, grain du béton photo
#     Concrete Wall 006 (Poly Haven, CC0), suie qui descend du haut de la plaque et monte de ses bords ;
#   - bord d'enduit cassé : une bande de béton de largeur irrégulière déborde sur les briques, avec une lèvre
#     éclairée sur le dessus et l'ombre de son épaisseur portée vers le bas ;
#   - quelques briques manquantes (trous noirs, fond plus sombre en haut).
# Le bord se calcule sur le polygone UV exact de chaque face de plaque (PLAQUES) : la v7 du 2026-12-16 le prenait
# sur la tache de couleur cuite, qui déborde dans la marge de cuisson, et l'enduit tombait hors de la face.
# Dans l'UV des plaques, les rangées de briques sont des colonnes : le haut du mur est vers -u (vers la gauche
# de l'image), vérifié sur les faces avant de Details_Etage2 et Details_Etage4 dans kit-immeuble.blend.
#   python tools/retouche_briques.py [--apercu <fichier.png>]
# Entrée : Riftborn-modeles/nexus/kit-immeuble/textures/T_Details_EtageN.png (jamais modifiés).
# Sortie : Riftborn-uploads/nexus/murs/T_Details_EtageN_v7.png
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

RACINE = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
ENTREE = os.path.join(RACINE, "Riftborn-modeles", "nexus", "kit-immeuble", "textures")
SORTIE = os.path.join(RACINE, "Riftborn-uploads", "nexus", "murs")
GRAIN = os.path.join(RACINE, "Riftborn-modeles", "textures", "polyhaven", "concrete_wall_006_diff_2k.jpg")
VERSION = "v7"
T = 1024  # taille de sortie
RANG, LONG, JOINT = 10, 22, 2  # pas d'une rangée (en u), longueur d'une brique (en v), joint, en pixels à 1024
ENDUIT = np.array([52.0, 55.0, 62.0])  # béton du mur une fois teinté (moyenne de la v6 en jeu, un peu assombrie), sRGB
MORTIER = np.array([34.0, 32.0, 31.0])
TROU = np.array([10.0, 9.0, 10.0])
# polygones UV (u, v de haut en bas, 0 à 1) des faces des plaques de brique (16 côtés, face avant puis arrière),
# relevés dans kit-immeuble.blend ; Details_Etage1 et 3 n'ont pas de plaque
PLAQUES = {
    2: [[(0.6695, 0.9932), (0.655, 0.9288), (0.6564, 0.8643), (0.6572, 0.7998), (0.6695, 0.7492), (0.6427, 0.7628), (0.6158, 0.763), (0.589, 0.762),
         (0.5649, 0.736), (0.5704, 0.8004), (0.5702, 0.8649), (0.5768, 0.9293), (0.5633, 0.949), (0.5902, 0.9509), (0.6172, 0.969), (0.6441, 0.9733)],
        [(0.5633, 0.7224), (0.5887, 0.7025), (0.6156, 0.6982), (0.6426, 0.6801), (0.6695, 0.6782), (0.656, 0.6585), (0.6626, 0.5941), (0.6624, 0.5296),
         (0.6679, 0.4651), (0.6438, 0.4912), (0.617, 0.4922), (0.5901, 0.492), (0.5633, 0.4784), (0.5756, 0.529), (0.5764, 0.5935), (0.5779, 0.658)]],
    4: [[(0.6863, 0.9934), (0.6872, 0.9359), (0.6813, 0.8785), (0.6839, 0.821), (0.6852, 0.7662), (0.6625, 0.7801), (0.64, 0.8014), (0.6169, 0.7972),
         (0.6055, 0.7652), (0.5981, 0.8228), (0.6044, 0.8802), (0.6014, 0.9377), (0.5981, 0.9883), (0.6211, 0.9905), (0.644, 0.9857), (0.6663, 0.9565)],
        [(0.5989, 0.7519), (0.6189, 0.7151), (0.6413, 0.7442), (0.6642, 0.7491), (0.6872, 0.7469), (0.6839, 0.6963), (0.6809, 0.6388), (0.6872, 0.5814),
         (0.6797, 0.5238), (0.6684, 0.5557), (0.6453, 0.56), (0.6227, 0.5387), (0.6001, 0.5247), (0.6014, 0.5796), (0.604, 0.6371), (0.5981, 0.6945)]],
}


def masque_brique(im):
    """Plaques de brique : pixels rouges nettement au-dessus du vert et du bleu, joints bouchés, trous remplis."""
    a = np.asarray(im).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = (r > 60) & (r > g * 1.38) & (r > b * 1.45)
    m = ndimage.binary_closing(m, np.ones((5, 5)))
    m = ndimage.binary_fill_holes(m)
    return ndimage.binary_opening(m, np.ones((3, 3)))


def bruit(rng, forme, sigma):
    """Bruit lisse entre 0 et 1 (bruit blanc flouté puis normalisé)."""
    x = ndimage.gaussian_filter(rng.random(forme), sigma)
    return (x - x.min()) / (x.max() - x.min() + 1e-9)


def retoucher(n, grain):
    rng = np.random.default_rng(700 + n)
    src = Image.open(os.path.join(ENTREE, f"T_Details_Etage{n}.png")).convert("RGB")
    out = np.asarray(src.resize((T, T), Image.BICUBIC)).astype(float)
    if n not in PLAQUES:
        return out.astype(np.uint8), 0
    # F : faces des plaques (polygones UV) ; d : distance au bord de sa face ; M : zone repeinte = faces + marge
    # de cuisson autour + ancienne tache de brique (repeinte en enduit hors des faces)
    F = np.zeros((T, T), bool)
    d = np.zeros((T, T))
    for poly in PLAQUES[n]:
        im = Image.new("L", (T, T), 0)
        ImageDraw.Draw(im).polygon([(a * T, b * T) for a, b in poly], fill=255)
        f = np.asarray(im) > 0
        F |= f
        d = np.maximum(d, ndimage.distance_transform_edt(f))
    ancienne = np.asarray(Image.fromarray(masque_brique(src)).resize((T, T), Image.NEAREST))
    M = F | ndimage.binary_dilation(F, np.ones((9, 9))) | ancienne
    v, u = np.mgrid[0:T, 0:T]  # v = ligne (le long des briques), u = colonne (vers le bas du mur)
    g = np.asarray(grain.crop((n * 300, n * 170, n * 300 + 900, n * 170 + 900)).resize((T, T)).convert("L")).astype(float) / 255

    # bord d'enduit cassé : bande de largeur irrégulière (gros bruit + dents fines) depuis le bord de la plaque
    largeur = 4 + 16 * bruit(rng, (T, T), 18) ** 1.5 + 6 * (bruit(rng, (T, T), 2.5) - 0.5)
    enduit = F & (d < largeur)
    enduit = ndimage.binary_opening(enduit, np.ones((2, 2))) | (F & (d < 2.5)) | (M & ~F)
    brique = M & ~enduit

    # quadrillage des briques (rangées le long de v, décalées d'une demi-brique une rangée sur deux)
    rangee = u // RANG
    vv = v + (rangee % 2) * (LONG // 2)
    num = vv // LONG
    joint = ((u % RANG) < JOINT) | ((vv % LONG) < JOINT)
    cle = rangee * 1000 + num  # identifiant de chaque brique
    ids = np.unique(cle[brique])
    teinte = {}
    for k in ids:
        f = rng.uniform(0.7, 1.12)
        chaud = rng.uniform(0.0, 1.0)  # 0 : brun gris, 1 : brique encore un peu rouge (rare)
        base = np.array([68.0, 50.0, 45.0]) * (1 - chaud ** 3 * 0.4) + np.array([96.0, 54.0, 42.0]) * chaud ** 3 * 0.4
        teinte[k] = base * f
    lut_k = np.array(list(teinte.keys())) if teinte else np.zeros(0)
    lut_c = np.array(list(teinte.values())) if teinte else np.zeros((0, 3))
    pos = np.searchsorted(lut_k, cle[brique])
    coul = np.zeros((T, T, 3))
    coul[brique] = lut_c[np.clip(pos, 0, len(lut_k) - 1)]
    coul[brique & joint] = MORTIER

    # briques manquantes : environ 5 % des briques entières (au moins 3 par plaque), plutôt près du bord cassé
    entiere = ndimage.binary_erosion(brique, np.ones((3, 3)))
    manquantes = set()
    if len(ids):
        dmin = {k: d[(cle == k) & brique].min() for k in ids}
        cand = [k for k in ids if (entiere & (cle == k)).sum() >= (RANG - JOINT) * (LONG - JOINT) * 0.9]
        poids = np.array([1.0 / (1 + dmin[k] / 15) for k in cand])
        if cand:
            nb = min(len(cand), max(3, int(len(ids) * 0.05)))
            manquantes = set(rng.choice(cand, nb, replace=False, p=poids / poids.sum()))
    trou = brique & np.isin(cle, list(manquantes)) & ~joint
    # fond du trou plus sombre en haut (ombre du rang du dessus), bord du bas un peu éclairé
    fond = 0.6 + 0.6 * ((u % RANG) - JOINT) / (RANG - JOINT)
    coul[trou] = TROU * fond[trou][:, None]

    # salissure : suie qui descend du haut de la plaque, monte de ses bords, taches ; grain du béton photo
    haut = np.zeros((T, T))
    for sl in ndimage.find_objects(ndimage.label(F)[0]):
        u0, u1 = sl[1].start, sl[1].stop
        haut[sl] = 1 - (u[sl] - u0) / max(1, u1 - u0)  # 1 en haut de la plaque, 0 en bas
    suie = np.clip(0.55 * haut ** 1.6 + 0.45 * np.exp(-np.maximum(d - largeur, 0) / 10) + 0.5 * (bruit(rng, (T, T), 7) - 0.45), 0, 1)
    f = (0.72 + 0.45 * g) * (1 - 0.5 * suie)
    coul[brique & ~trou] *= f[brique & ~trou][:, None]

    # enduit : béton du mur, grain photo ; lèvre éclairée là où l'enduit tient au-dessus des briques
    coul[enduit] = ENDUIT * (0.75 + 0.5 * g[enduit])[:, None]
    dessous = np.roll(brique, -1, axis=1) | np.roll(brique, -2, axis=1)  # une brique juste en dessous (+u)
    dessus = np.roll(brique, 1, axis=1) | np.roll(brique, 2, axis=1)  # une brique juste au-dessus (-u)
    coul[enduit & dessus] *= 1.15  # bord bas du trou : le dessus de l'épaisseur d'enduit prend la lumière
    coul[enduit & dessous & ~dessus] *= 0.85
    # ombre portée de l'épaisseur d'enduit : vers le bas (+u), sur 5 pixels, plus un liseré tout autour
    ombre = np.zeros((T, T))
    for k in range(1, 6):
        ombre = np.maximum(ombre, np.roll(enduit, k, axis=1) * (1 - (k - 1) / 5))
    autour = ndimage.binary_dilation(enduit, np.ones((3, 3))) & brique
    ombre = np.maximum(ombre, autour * 0.6)
    coul[brique] *= (1 - 0.6 * ombre[brique])[:, None]

    out[M] = coul[M]
    # liseré orange du contour (pixels de bord mêlés au fond noir, trop sombres pour le masque) : repeint en enduit ;
    # mêmes rapports de couleur que le masque, sans seuil de luminosité (le bois brun reste sous 1,38)
    franges = ndimage.binary_dilation(M, np.ones((9, 9))) & ~M
    rouge = franges & (out[..., 0] > 12) & (out[..., 0] > out[..., 1] * 1.38) & (out[..., 0] > out[..., 2] * 1.45)
    out[rouge] = ENDUIT * (0.75 + 0.5 * g[rouge])[:, None]
    res = np.clip(out, 0, 255).astype(np.uint8)
    Image.fromarray(res).save(os.path.join(SORTIE, f"T_Details_Etage{n}_{VERSION}.png"))
    return res, int(M.sum())


if __name__ == "__main__":
    os.makedirs(SORTIE, exist_ok=True)
    grain = Image.open(GRAIN).convert("RGB")
    planche = Image.new("RGB", (2048, 4096))
    for n in range(1, 5):
        res, nb = retoucher(n, grain)
        avant = Image.open(os.path.join(ENTREE, f"T_Details_Etage{n}.png")).convert("RGB").resize((T, T), Image.NEAREST)
        planche.paste(avant, (0, (n - 1) * T))
        planche.paste(Image.fromarray(res), (T, (n - 1) * T))
        print("ÉCRIT", os.path.join(SORTIE, f"T_Details_Etage{n}_{VERSION}.png"), nb, "pixels de plaque")
    if "--apercu" in sys.argv:
        planche.save(sys.argv[sys.argv.index("--apercu") + 1])
