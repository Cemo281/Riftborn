# Images des petites enseignes et affiches du fouillis de façade (immeuble témoin des murs v5).
# Marques inventées uniquement (KAIRO, SOMA, ZEN-9, NEURO+, RAMEN 24/24), katakana en police Yu Gothic (Windows).
#   python tools/textures_facade.py
# Sortie : Riftborn-uploads/nexus/facade/*.png (RGBA : les affiches ont des bords déchirés en transparence).
import os
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

RACINE = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
SORTIE = os.path.join(RACINE, "Riftborn-uploads", "nexus", "facade")
POLICE_JP = r"C:\Windows\Fonts\YuGothB.ttc"
POLICE_LAT = r"C:\Windows\Fonts\arialbd.ttf"


def police(chemin, taille):
    return ImageFont.truetype(chemin, taille)


def vertical(d, texte, x, y, taille, couleur, pas=1.02):
    f = police(POLICE_JP, taille)
    for i, c in enumerate(texte):
        w = d.textlength(c, font=f)
        d.text((x - w / 2, y + i * taille * pas), c, font=f, fill=couleur)


def halo(img, rayon=10, force=1.6):
    """Halo de néon : copie floutée ajoutée sous les traits."""
    flou = img.filter(ImageFilter.GaussianBlur(rayon))
    px = flou.load()
    w, h = flou.size
    for j in range(h):
        for i in range(w):
            r, g, b, a = px[i, j]
            px[i, j] = (min(255, int(r * force)), min(255, int(g * force)), min(255, int(b * force)), min(255, int(a * force)))
    return Image.alpha_composite(flou, img)


def enseigne_verticale(nom, texte, sous, couleur, fond=(14, 10, 22, 255)):
    """Caisson vertical 1 × 3 (128 × 384 px) : katakana en néon, petit texte latin en bas."""
    w, h = 128, 384
    traits = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(traits)
    vertical(d, texte, w / 2, 18, 74, couleur + (255,))
    f = police(POLICE_LAT, 20)
    d.text((w / 2 - d.textlength(sous, font=f) / 2, h - 40), sous, font=f, fill=couleur + (255,))
    img = Image.new("RGBA", (w, h), fond)
    ImageDraw.Draw(img).rectangle((3, 3, w - 4, h - 4), outline=tuple(c // 2 for c in couleur) + (255,), width=3)
    img = Image.alpha_composite(img, halo(traits))
    img.save(os.path.join(SORTIE, f"Enseigne_{nom}.png"))


def affiche(nom, texte, marque, fond, encre, graine):
    """Affiche 2 × 3 (256 × 384 px), délavée, bords déchirés (alpha), coin arraché."""
    rnd = random.Random(graine)
    w, h = 256, 384
    img = Image.new("RGBA", (w, h), fond + (255,))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, w, 70), fill=encre + (255,))
    f = police(POLICE_LAT, 40)
    d.text((14, 14), marque, font=f, fill=fond + (255,))
    vertical(d, texte, w - 50, 92, min(62, int(270 / len(texte))), encre + (255,))
    for k in range(9):  # lignes de petit texte
        y = 100 + k * 24
        d.rectangle((16, y, 16 + rnd.randint(70, 150), y + 8), fill=encre + (200,))
    d.ellipse((24, 300, 84, 360), outline=encre + (255,), width=6)
    # délavé : bruit et taches
    bruit = Image.effect_noise((w, h), 60).convert("L").filter(ImageFilter.GaussianBlur(1.2))
    sale = Image.new("RGBA", (w, h), (40, 36, 30, 0))
    sale.putalpha(bruit.point(lambda v: max(0, v - 120)))
    img = Image.alpha_composite(img, sale)
    # bords déchirés et coin arraché
    masque = Image.new("L", (w, h), 0)
    dm = ImageDraw.Draw(masque)
    pts = []
    for i in range(0, w + 1, 8):
        pts.append((i, rnd.randint(0, 9)))
    for j in range(0, h + 1, 8):
        pts.append((w - rnd.randint(0, 9), j))
    for i in range(w, -1, -8):
        pts.append((i, h - rnd.randint(0, 9) - (60 if i < 110 and rnd.random() < 0.85 else 0)))
    for j in range(h, -1, -8):
        pts.append((rnd.randint(0, 9), j))
    dm.polygon(pts, fill=255)
    img.putalpha(masque)
    img.save(os.path.join(SORTIE, f"Affiche_{nom}.png"))


if __name__ == "__main__":
    os.makedirs(SORTIE, exist_ok=True)
    enseigne_verticale("Ramen", "ラーメン", "24/24", (255, 79, 216))
    enseigne_verticale("Kairo", "カイロ", "KAIRO", (92, 225, 255))
    enseigne_verticale("Zen", "ゼン", "ZEN-9", (255, 79, 216))
    affiche("Soma", "ソーマ", "SOMA", (230, 205, 70), (25, 20, 30), 1)
    affiche("Neuro", "ニューロ", "NEURO+", (92, 225, 255), (20, 14, 40), 2)
    affiche("Zen", "ゼンナイン", "ZEN-9", (255, 79, 216), (20, 10, 25), 3)
    print("\n".join(sorted(os.listdir(SORTIE))))
