# Murs v6 : les plaques de brique rapiécées des détails d'étage (Details_Etage1 à 4) jurent à côté du béton photo
# (rouge vif, dessin à plat). On retouche leurs textures cuites : pixels de brique repérés par leur couleur,
# désaturés, assombris, avec le grain du béton photo Concrete Wall 006 (Poly Haven, CC0) et une salissure qui
# monte du bas de chaque plaque. Le bois brun des fenêtres condamnées n'est pas touché (rouge/vert plus faible).
#   python tools/retouche_briques.py [--apercu]
# Entrée : Riftborn-modeles/nexus/kit-immeuble/textures/T_Details_EtageN.png (jamais modifiés).
# Sortie : Riftborn-uploads/nexus/murs/T_Details_EtageN_v6.png
import os
import sys

from PIL import Image, ImageFilter

RACINE = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
ENTREE = os.path.join(RACINE, "Riftborn-modeles", "nexus", "kit-immeuble", "textures")
SORTIE = os.path.join(RACINE, "Riftborn-uploads", "nexus", "murs")
GRAIN = os.path.join(RACINE, "Riftborn-modeles", "textures", "polyhaven", "concrete_wall_006_diff_2k.jpg")


def masque_brique(im):
    """1 sur les pixels de brique : rouge nettement au-dessus du vert et du bleu."""
    px = im.load()
    w, h = im.size
    m = Image.new("L", (w, h), 0)
    pm = m.load()
    for j in range(h):
        for i in range(w):
            r, g, b = px[i, j]
            if r > 60 and r > g * 1.38 and r > b * 1.45:
                pm[i, j] = 255
    # on bouche les joints de mortier entre les briques (plus gris) : fermeture morphologique
    return m.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(3))


def retoucher(n, grain):
    im = Image.open(os.path.join(ENTREE, f"T_Details_Etage{n}.png")).convert("RGB")
    m = masque_brique(im)
    w, h = im.size
    g = grain.crop((n * 300, n * 170, n * 300 + 700, n * 170 + 700)).resize((w, h)).convert("L")
    src, pg, pm = im.load(), g.load(), m.load()
    out = im.copy()
    po = out.load()
    for j in range(h):
        for i in range(w):
            a = pm[i, j] / 255
            if a == 0:
                continue
            r, gg, b = src[i, j]
            lum = 0.3 * r + 0.59 * gg + 0.11 * b
            # désaturé à moitié, assombri, grain photo (0,55 à 1,15)
            k = 0.6
            r2, g2, b2 = (lum + (r - lum) * k, lum + (gg - lum) * k, lum + (b - lum) * k)
            f = 0.74 * (0.6 + 0.55 * pg[i, j] / 255)
            po[i, j] = tuple(int(c * (1 - a) + v * f * a) for c, v in zip(src[i, j], (r2, g2, b2)))
    out.save(os.path.join(SORTIE, f"T_Details_Etage{n}_v6.png"))
    return out, m


if __name__ == "__main__":
    os.makedirs(SORTIE, exist_ok=True)
    grain = Image.open(GRAIN).convert("RGB")
    planche = Image.new("RGB", (1024, 2048))
    for n in range(1, 5):
        out, m = retoucher(n, grain)
        avant = Image.open(os.path.join(ENTREE, f"T_Details_Etage{n}.png")).convert("RGB")
        planche.paste(avant, (0, (n - 1) * 512))
        planche.paste(out, (512, (n - 1) * 512))
        print("ÉCRIT", os.path.join(SORTIE, f"T_Details_Etage{n}_v6.png"), sum(1 for v in m.get_flattened_data() if v) , "pixels de brique")
    if "--apercu" in sys.argv:
        planche.save(sys.argv[sys.argv.index("--apercu") + 1])
