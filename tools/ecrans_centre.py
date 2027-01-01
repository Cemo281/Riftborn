# Images des écrans du centre d'entraînement (T2c.31) : de fausses interfaces de labo, rangées dans quatre planches.
#   python tools/ecrans_centre.py      -> Riftborn-uploads\images\centre\Ecrans1..4.png
# Le décor ne montre aucun score : les textes qui comptent (RECORDS, BOX n) sont posés par-dessus dans Roblox.
import math, os, random

DOSSIER = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\images\centre"
# tuile : (planche, x, y, largeur, hauteur) en pixels
TUILES = {
    "Impact": (1, 0, 0, 1024, 464), "Faille": (1, 0, 464, 1024, 464), "Reflexe": (2, 0, 0, 1024, 464), "Cardio": (2, 0, 464, 1024, 464),
    "Corps": (3, 0, 0, 448, 512), "Radar": (3, 448, 0, 448, 512), "Spectre": (3, 0, 512, 448, 512), "Suivi": (3, 448, 512, 448, 512),
    "Records": (4, 0, 0, 1024, 360), "Box": (4, 0, 360, 512, 244), "Cube": (4, 512, 360, 512, 235), "Boissons": (4, 0, 610, 256, 414), "Console": (4, 256, 610, 256, 402),
}
FOND, GRILLE, CYAN, VIOLET, ROSE, BLANC, GRIS, AMBRE = "#070B1C", "#14203F", "#4FD3F2", "#8F63FF", "#F0569F", "#DCEBFF", "#5F74A6", "#E8A05A"


def dessiner():
    from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
    S = 2; rnd = random.Random(11)
    police = lambda t, gras=True: ImageFont.truetype("C:/Windows/Fonts/" + ("bahnschrift.ttf" if gras else "consola.ttf"), int(t * S))
    planches = {i: Image.new("RGB", (1024, 1024), FOND) for i in (1, 2, 3, 4)}

    class E:
        def __init__(s, nom):
            s.pl, s.x, s.y, s.w, s.h = TUILES[nom]; s.im = Image.new("RGB", (s.w * S, s.h * S), FOND); s.d = ImageDraw.Draw(s.im)
        def l(s, P, c, e=2): s.d.line([(x * S, y * S) for x, y in P], fill=c, width=int(e * S), joint="curve")
        def r(s, x0, y0, x1, y1, c=None, b=None, e=1): s.d.rectangle((x0 * S, y0 * S, x1 * S, y1 * S), fill=c, outline=b, width=int(e * S))
        def c(s, x, y, r, c=None, b=None, e=1): s.d.ellipse(((x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S), fill=c, outline=b, width=int(e * S))
        def a(s, x, y, r, a0, a1, c, e): s.d.arc(((x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S), a0, a1, fill=c, width=int(e * S))
        def p(s, P, c): s.d.polygon([(x * S, y * S) for x, y in P], fill=c)
        def t(s, x, y, t, k, c=BLANC, a="lm", g=True): s.d.text((x * S, y * S), t, font=police(k, g), fill=c, anchor=a)
        def base(s, titre, sous, teinte=CYAN):
            s.p([(0, 0), (s.w, 0), (s.w, 46), (0, 46)], "#0D1530"); s.r(16, 13, 22, 33, teinte); s.t(34, 24, titre, 25); s.l([(0, 46), (s.w, 46)], teinte, 2)
            if sous: s.t(s.w - 18, 24, sous, 17, GRIS, "rm", False)
        def cadre(s, x0, y0, x1, y1, titre=None, px=32, py=32):
            x = x0 + px
            while x < x1: s.l([(x, y0), (x, y1)], GRILLE, 1); x += px
            y = y0 + py
            while y < y1: s.l([(x0, y), (x1, y)], GRILLE, 1); y += py
            s.r(x0, y0, x1, y1, None, "#26386A", 1.5)
            if titre: s.r(x0, y0, x0 + 12 + 9 * len(titre), y0 + 22, "#26386A"); s.t(x0 + 7, y0 + 11, titre, 14)
        def aire(s, P, bas, c, e=2.5):                       # courbe remplie d'un voile
            v = Image.new("L", s.im.size, 0); ImageDraw.Draw(v).polygon([(x * S, y * S) for x, y in P + [(P[-1][0], bas), (P[0][0], bas)]], fill=60)
            s.im.paste(Image.new("RGB", s.im.size, c), (0, 0), v); s.d = ImageDraw.Draw(s.im); s.l(P, c, e)
        def fin(s):
            h = s.im.filter(ImageFilter.GaussianBlur(7 * S)); s.im = ImageChops.screen(s.im, h.point(lambda v: int(v * .55)))   # lueur
            planches[s.pl].paste(s.im.resize((s.w, s.h), Image.LANCZOS), (s.x, s.y))

    def cloche(x, c, l): return math.exp(-((x - c) / l) ** 2)
    def combattant(e, cx, y, k, zones):                      # silhouette de joueur R15 de face, zones de frappe colorées
        for n, (x0, y0, x1, y1) in {"tete": (-15, 0, 15, 30), "torse": (-27, 34, 27, 84), "bassin": (-27, 87, 27, 99), "bg": (-51, 34, -31, 64), "bd": (31, 34, 51, 64), "ag": (-51, 67, -31, 92), "ad": (31, 67, 51, 92),
                                 "mg": (-51, 95, -31, 105), "md": (31, 95, 51, 105), "cg": (-27, 102, -2, 134), "cd": (2, 102, 27, 134), "jg": (-27, 137, -2, 168), "jd": (2, 137, 27, 168), "pg": (-27, 171, -2, 180), "pd": (2, 171, 27, 180)}.items():
            c = zones.get(n); e.d.rounded_rectangle(((cx + x0 * k) * S, (y + y0 * k) * S, (cx + x1 * k) * S, (y + y1 * k) * S), radius=4 * k * S, fill=c or "#16264F", outline=c or CYAN, width=int(1.5 * S))

    # ---- grands écrans muraux
    e = E("Impact"); e.base("FORCE D'IMPACT", "LABO 01 / CAPTEURS")
    e.cadre(18, 64, 250, 446, "ZONES"); combattant(e, 134, 104, 1.72, {"torse": ROSE, "tete": VIOLET, "bd": "#5A3FB8", "cg": "#5A3FB8"})
    e.cadre(268, 64, 1006, 300, "COURBE")
    P = [(268 + 738 * i / 180, 284 - 190 * (.9 * cloche(i, 40, 7) + .55 * cloche(i, 76, 9) + cloche(i, 122, 6) + .35 * cloche(i, 152, 12)) - 5 * math.sin(i * .5)) for i in range(181)]
    e.aire(P, 300, CYAN)
    for i in (40, 76, 122): x, y = P[i]; e.c(x, y, 6, FOND, ROSE, 3); e.l([(x, y + 8), (x, 300)], "#7A3560", 1)
    for k, (n, v) in enumerate((("GAUCHE", .62), ("DROITE", .84), ("PIED", .47))):
        y = 334 + 40 * k; e.t(270, y, n, 19, GRIS); e.r(370, y - 8, 1004, y + 8, "#111C3A"); [e.r(372 + 15.8 * q, y - 6, 384 + 15.8 * q, y + 6, (CYAN if q < 25 else ROSE) if q < 40 * v else "#1B2A54") for q in range(40)]
    e.fin()
    e = E("Faille"); e.base("FLUX DE FAILLE", "CONFINEMENT STABLE", VIOLET)
    e.cadre(18, 64, 690, 446, "AMPLITUDE")
    for k, c in enumerate(("#3A2A80", "#5E45BE", VIOLET, "#D6C4FF")): e.l([(18 + 672 * i / 220, 262 + (52 + 30 * k) * math.sin(i * .085 + k * .55) * math.sin(math.pi * i / 220)) for i in range(221)], c, 2 + .5 * k)
    cx, cy = 850, 218
    for r in (118, 92, 66): e.c(cx, cy, r, None, "#2C2560", 1.5)
    for r, a0, a1, c, w in ((118, -90, 170, VIOLET, 9), (92, 20, 250, CYAN, 6), (66, -140, 60, ROSE, 5)): e.a(cx, cy, r, a0, a1, c, w)
    e.c(cx, cy, 34, "#2B1C66", "#D6C4FF", 3)
    for k in range(24): t = k * math.pi / 12; e.l([(cx + 130 * math.cos(t), cy + 130 * math.sin(t)), (cx + 138 * math.cos(t), cy + 138 * math.sin(t))], GRIS, 2)
    for k in range(3): e.r(712 + 100 * k, 384, 802 + 100 * k, 440, "#101A38", "#26386A"); e.t(757 + 100 * k, 402, ("CUVE A", "CUVE B", "CUVE C")[k], 16, GRIS, "mm"); e.r(724 + 100 * k, 420, 724 + 100 * k + (66, 48, 58)[k], 428, VIOLET)
    e.fin()
    e = E("Reflexe"); e.base("TEMPS DE RÉACTION", "ESQUIVE / 4 CERCLES", ROSE)
    e.cadre(18, 64, 640, 446, "ESSAIS"); rr = [.9, .82, .86, .7, .74, .6, .66, .52, .55, .43, .47, .36, .4, .31]
    for i, v in enumerate(rr): x = 44 + 42 * i; e.r(x, 428 - 320 * v, x + 26, 428, "#3B1F55"); e.r(x, 428 - 320 * v, x + 26, 434 - 320 * v, ROSE)
    e.l([(57 + 42 * i, 400 - 320 * v) for i, v in enumerate(rr)], CYAN, 3); [e.c(57 + 42 * i, 400 - 320 * v, 5, FOND, CYAN, 2.5) for i, v in enumerate(rr)]
    e.cadre(658, 64, 1006, 446, "TRAJECTOIRE", 29, 29); cx, cy = 832, 262
    for r in (150, 100, 50): e.c(cx, cy, r, None, "#3A4C86", 1.5)
    Q = [(cx + (30 + 12.5 * i) * math.cos(i * .62), cy + (30 + 12.5 * i) * math.sin(i * .62)) for i in range(10)]; e.l(Q, ROSE, 3)
    for i, (x, y) in enumerate(Q): e.c(x, y, 7 if i < 9 else 12, ROSE if i < 9 else BLANC)
    e.fin()
    e = E("Cardio"); e.base("SUIVI DES COMBATTANTS", "8 BOX CONNECTÉS")
    def ecg(u): return .12 * cloche(u, .2, .04) - .14 * cloche(u, .36, .012) + cloche(u, .4, .014) - .28 * cloche(u, .44, .014) + .22 * cloche(u, .64, .05)
    for k, (c, f) in enumerate(((CYAN, 5), (VIOLET, 6), (ROSE, 4.5))):
        y0 = 64 + 130 * k; e.cadre(18, y0, 760, y0 + 120, f"CAPTEUR {k + 1}", 26, 24); e.l([(18 + 742 * i / 900, y0 + 92 - 76 * ecg((i / 900 * f + .2 * k) % 1)) for i in range(901)], c, 2.5)
    for k in range(8):
        x, y = 780 + 116 * (k % 2), 64 + 97 * (k // 2); on = k not in (2, 5); e.r(x, y, x + 108, y + 88, "#101A38", CYAN if on else "#26386A", 1.5); e.t(x + 12, y + 22, f"BOX {k + 1}", 19, BLANC if on else GRIS)
        for q in range(6): e.r(x + 12 + 15 * q, y + 46, x + 22 + 15 * q, y + 72, (CYAN if q < 2 + (k * 3) % 5 else "#1B2A54") if on else "#1B2A54")
    e.fin()
    # ---- écrans en hauteur
    e = E("Corps"); e.base("ANALYSE", "")
    e.cadre(18, 62, 430, 494, None, 24, 24); combattant(e, 224, 96, 2.05, {"torse": VIOLET, "ad": ROSE, "ag": ROSE})
    for y in (118, 190, 262, 334): e.l([(330, y), (414, y)], CYAN, 2); e.l([(34, y + 24), (116, y + 24)], CYAN, 2); e.r(364, y + 8, 364 + rnd.randint(18, 48), y + 14, GRIS); e.r(34, y + 32, 34 + rnd.randint(30, 70), y + 38, GRIS)
    e.l([(18, 290), (430, 290)], BLANC, 2); e.fin()
    e = E("Radar"); e.base("PROFIL", "", VIOLET); cx, cy = 224, 278
    hexa = lambda r: [(cx + r * math.cos(math.pi / 3 * i - math.pi / 2), cy + r * math.sin(math.pi / 3 * i - math.pi / 2)) for i in range(7)]
    for r in (150, 112, 75, 38): e.l(hexa(r), "#2F3F78", 2)
    for x, y in hexa(150)[:6]: e.l([(cx, cy), (x, y)], "#2F3F78", 1.5)
    R = [(cx + r * math.cos(math.pi / 3 * i - math.pi / 2), cy + r * math.sin(math.pi / 3 * i - math.pi / 2)) for i, r in enumerate((138, 96, 120, 70, 110, 128, 138))]
    v = Image.new("L", e.im.size, 0); ImageDraw.Draw(v).polygon([(x * S, y * S) for x, y in R], fill=110); e.im.paste(Image.new("RGB", e.im.size, VIOLET), (0, 0), v); e.d = ImageDraw.Draw(e.im); e.l(R, "#D6C4FF", 3); [e.c(x, y, 6, BLANC) for x, y in R]
    for (x, y), n in zip(hexa(178), ("FORCE", "VITESSE", "PORTÉE", "GARDE", "SOUFFLE", "ESQUIVE")): e.t(min(max(x, 52), 396), y, n, 18, BLANC, "mm")
    e.fin()
    e = E("Spectre"); e.base("SPECTRE", "", ROSE); e.cadre(18, 62, 430, 300, None, 26, 26)
    for i in range(38): h = 30 + 190 * abs(math.sin(i * .21) * math.cos(i * .083 + .4)); c = CYAN if i < 14 else VIOLET if i < 27 else ROSE; [e.r(25 + 10.6 * i, 294 - 9 * (q + 1), 32.5 + 10.6 * i, 287.5 - 9 * q, c) for q in range(int(h / 9))]
    e.cadre(18, 318, 430, 494, None, 26, 26); e.aire([(18 + 412 * i / 120, 410 - 54 * math.sin(i * .16) * math.sin(i * .037 + .5)) for i in range(121)], 494, ROSE); e.fin()
    e = E("Suivi"); e.base("PROTOCOLES", "")
    for k, (n, v, c) in enumerate((("FRAPPE", .9, CYAN), ("ESQUIVE", .72, CYAN), ("DASH", .55, VIOLET), ("GARDE", .8, CYAN), ("SOUFFLE", .38, ROSE), ("RÉFLEXE", .64, VIOLET))):
        y = 64 + 73 * k; e.r(18, y, 430, y + 62, "#0D1733", "#26386A", 1.5); e.r(18, y, 25, y + 62, c); e.t(42, y + 21, n, 21); e.a(396, y + 31, 20, 0, 360, "#1B2A54", 6); e.a(396, y + 31, 20, -90, -90 + 360 * v, c, 6); e.r(42, y + 42, 350, y + 48, "#1B2A54"); e.r(42, y + 42, 42 + 308 * v, y + 48, c)
    e.fin()
    # ---- fonds des écrans à texte
    def fond(nom, c, coin):
        e = E(nom); x = 0
        while x < e.w + e.h: e.l([(x, 0), (x - e.h, e.h)], "#0B1230", 9); x += 30
        m = 10; q = [(m + coin, m), (e.w - m, m), (e.w - m, e.h - m - coin), (e.w - m - coin, e.h - m), (m, e.h - m), (m, m + coin), (m + coin, m)]; e.l(q, c, 3)
        for k in range(5): e.p([(e.w - m - 30 - 16 * k, m + 10), (e.w - m - 20 - 16 * k, m + 10), (e.w - m - 26 - 16 * k, m + 20), (e.w - m - 36 - 16 * k, m + 20)], c)
        return e
    e = fond("Records", VIOLET, 34)
    for s in (0, 1):
        for k in range(14): h = 20 + 60 * abs(math.sin(k * .7 + s)); x = 40 + 14 * k if not s else 984 - 14 * k; e.r(x - 4, 180 - h, x + 4, 180 + h, ("#2D2170", "#4A35A8", "#3A2A8C")[k % 3])
    e.fin(); e = fond("Box", CYAN, 20)
    for k in range(24): e.r(30 + 19 * k, 208, 43 + 19 * k, 218, CYAN if k < 15 else "#1B2A54")
    e.fin(); fond("Cube", VIOLET, 22).fin()
    e = E("Boissons"); e.r(0, 0, 256, 414, "#0B1330"); [e.r(0, 96 + 104 * k, 256, 103 + 104 * k, "#2A3A68") for k in range(4)]
    for k in range(4):
        for i in range(5):
            x, y = 18 + 46 * i, 22 + 104 * k; c = (CYAN, ROSE, VIOLET, AMBRE, "#3FD98A")[(i // 2 + k * 2) % 5]; e.d.rounded_rectangle((x * S, y * S, (x + 34) * S, (y + 73) * S), radius=6 * S, fill=c); e.r(x + 4, y - 4, x + 30, y + 3, "#AEB9CE"); e.r(x, y + 24, x + 34, y + 50, "#101A38"); e.p([(x + 20, y + 27), (x + 11, y + 39), (x + 16, y + 39), (x + 13, y + 48), (x + 24, y + 35), (x + 18, y + 35)], BLANC); e.r(x + 4, y + 5, x + 8, y + 70, "#FFFFFF" if i % 2 else "#E6F2FF")
    e.fin()
    e = E("Console"); e.r(0, 0, 256, 34, "#0D1530"); e.t(14, 18, "CUVE", 22); e.a(128, 128, 66, 135, 405, "#1B2A54", 14); e.a(128, 128, 66, 135, 330, VIOLET, 14); e.c(128, 128, 30, "#2B1C66", "#D6C4FF", 3)
    for k in range(6): e.r(18, 226 + 27 * k, 238, 243 + 27 * k, "#101A38"); e.r(18, 226 + 27 * k, 18 + (190, 130, 160, 90, 205, 120)[k], 243 + 27 * k, (CYAN, VIOLET, ROSE)[k % 3])
    e.fin()
    for i, im in planches.items(): im.save(os.path.join(DOSSIER, f"Ecrans{i}.png"))
    print("4 planches dans", DOSSIER)


if __name__ == "__main__":
    dessiner()
