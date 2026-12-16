# Abords du konbini 24/7 RIFT-MART (Nexus, boutique), modélisés dans Blender. Lot P du tour 5 (T2c.17).
# A lancer dans Blender (fichier Riftborn-modeles\nexus\konbini-abords\konbini-abords.blend, copie du rig R6),
# en arrière-plan :
#   blender.exe -b --disable-autoexec konbini-abords.blend --python tools\blender_konbini_abords.py -- tout
# ou dans la console Python :
#   exec(open(r"<worktree>\tools\blender_konbini_abords.py", encoding="utf-8").read())
#   res = construire_abords(); cuire(res, 512); exporter_abords(res); rendre_abords()
#
# 1 unité = 1 stud. Style : stylisé, léger (moins de 800 triangles par objet), boîtes sans biseau, usure cuite
# dans la texture. Les lumières restent dans Roblox : chaque partie lumineuse est un objet « <Modèle>_Neon_<n> »
# exporté sans texture (matériau Neon et couleur réglés dans Roblox, voir NEONS).
#
# Repère de chaque modèle (avant de le décaler en x pour les ranger côte à côte, voir DECALE) :
#   origine = en bas, au milieu, devant ; face avant vers −Y (Roblox : vers la rue, LookVector du pivot).
#   Exceptions (objets suspendus) : Lanterne et Guirlande ont l'origine au point d'accroche, en haut.
#
# Modèles :
#   Distributeur  distributeur de boissons 3,6 × 6 × 2,6, vitrine éclairée (Neon_1 blanc bleuté), canettes,
#                 boutons (Neon_2 cyan) ; bandeau de marque et vitre ajoutés dans Roblox
#   Lanterne      lanterne en papier ambre (Neon_1), calottes et nervures sombres, cordon et gland ; accroche en haut
#   Guirlande     tronçon de 12 studs, câble en chaînette, 11 douilles, ampoules (Neon_1), une ampoule grillée ;
#                 origine = accroche gauche, l'autre accroche est en (12, 0, 0)
#   Tabouret      tabouret de comptoir en bois, coussin en skaï
#   Caisses       3 caisses de livraison en plastique empilées, bouteilles dans celle du haut
#   Cartons       cartons de livraison scotchés, un carton ouvert, un carton aplati
#   Poubelle      conteneur à roulettes, couvercle entrouvert
#   Sacs          tas de 4 sacs poubelle
#   Chevalet      chevalet en A ; le panneau « OUVERT 24H » (SurfaceGui) est posé dans Roblox, voir PANNEAUX
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn\tools\blender_escalier.py", encoding="utf-8").read())
exec("def fusionner" + open(r"C:\Users\alice\Documents\Roblox\Riftborn\tools\blender_fontaine.py", encoding="utf-8").read().split("\ndef fusionner")[1].split("\ndef exporter_fontaine")[0])

COLL = "Abords"
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\konbini-abords"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\boutique\rendus\P"
MODELES = ("Distributeur", "Lanterne", "Guirlande", "Tabouret", "Caisses", "Cartons", "Poubelle", "Sacs", "Chevalet")
DECALE = {"Distributeur": 0.0, "Lanterne": 4.5, "Guirlande": 7.0, "Tabouret": 22.0, "Caisses": 26.0, "Cartons": 30.5,
          "Poubelle": 35.0, "Sacs": 39.5, "Chevalet": 44.0}  # rangés côte à côte (la guirlande va de 7 à 19)
LEVE = 5.0  # pour les rendus seulement : hauteur où l'on accroche la lanterne et la guirlande
TEXTURES = MODELES  # le corps de chaque modèle est cuit en texture
NEONS = {
    "Distributeur_Neon_1": "CFE6FF",  # vitrine, blanc bleuté froid (comme la vitrine du konbini)
    "Distributeur_Neon_2": "5CE1FF",  # boutons
    "Lanterne_Neon_1": "E8A05A",      # papier ambre
    "Guirlande_Neon_1": "FFB866",     # ampoules chaudes
}
PANNEAUX = {}  # panneaux à SurfaceGui posés dans Roblox : modèle -> liste de {nom, centre, taille, inclinaison}
MAX_TRIANGLES = 800


def mats_abords():
    return {
        "metal": matiere("Ab_Metal", "5A606C", "2A2E36", echelle=4.0, rugo=0.5),
        "metal_noir": matiere("Ab_MetalNoir", "3B4252", "1C1E24", echelle=4.0, rugo=0.5),
        "rouille": matiere("Ab_Rouille", "6E5444", "3E302A", echelle=6.0, rugo=0.7),
        "carrosserie": matiere("Ab_Distrib", "2F7A7C", "174447", echelle=2.0, rugo=0.4),  # sarcelle usée
        "creux": matiere("Ab_Creux", "1E2027", "0E0F13", echelle=3.0),
        "bois": matiere("Ab_Bois", "9A6A40", "5A3A22", echelle=6.0, rugo=0.8),
        "skai": matiere("Ab_Skai", "B0662E", "6A3416", echelle=3.0, rugo=0.4),  # ambre brûlé
        "carton": matiere("Ab_Carton", "A47E52", "6A4E32", echelle=3.0, rugo=0.9),
        "scotch": matiere("Ab_Scotch", "C9B48A", "8E7C58", echelle=6.0, rugo=0.5, usure=False),
        "caisse_j": matiere("Ab_CaisseJaune", "D9A441", "8A6420", echelle=3.0, rugo=0.5),
        "caisse_s": matiere("Ab_CaisseSarcelle", "2F8C8A", "175250", echelle=3.0, rugo=0.5),
        "caisse_b": matiere("Ab_CaisseBleue", "2E5C9A", "16305A", echelle=3.0, rugo=0.5),
        "verre_v": matiere("Ab_VerreVert", "4E8A5C", "1E3E28", echelle=5.0, rugo=0.2, usure=False),
        "verre_a": matiere("Ab_VerreAmbre", "A0602A", "4A2A10", echelle=5.0, rugo=0.2, usure=False),
        "poubelle": matiere("Ab_Poubelle", "46544F", "232B29", echelle=2.0, rugo=0.6),  # vert de gris
        "sac": matiere("Ab_Sac", "2A3042", "101219", echelle=4.0, rugo=0.3),
        "sac_b": matiere("Ab_SacBleu", "34507A", "18253C", echelle=4.0, rugo=0.3),
        "sac_g": matiere("Ab_SacGris", "8C8A84", "4E4C48", echelle=4.0, rugo=0.4),
        "ardoise": matiere("Ab_Ardoise", "22242C", "121318", echelle=3.0),
        "canette_r": matiere("Ab_CanRose", "FF4FD8", "8A2070", echelle=8.0, usure=False),
        "canette_c": matiere("Ab_CanCyan", "5CE1FF", "1E6A80", echelle=8.0, usure=False),
        "canette_a": matiere("Ab_CanAmbre", "E8A05A", "7A4A1E", echelle=8.0, usure=False),
        "canette_b": matiere("Ab_CanBlanc", "E6E2DA", "8E8A84", echelle=8.0, usure=False),
        "canette_v": matiere("Ab_CanViolet", "8A3FFF", "3A1A70", echelle=8.0, usure=False),
        "grillee": matiere("Ab_AmpouleGrillee", "4A4438", "201C16", echelle=6.0, usure=False),
        "n_vitrine": neon("Ab_NeonVitrine", NEONS["Distributeur_Neon_1"], 4.0),
        "n_boutons": neon("Ab_NeonBoutons", NEONS["Distributeur_Neon_2"], 5.0),
        "n_papier": neon("Ab_NeonPapier", NEONS["Lanterne_Neon_1"], 4.0),
        "n_ampoule": neon("Ab_NeonAmpoule", NEONS["Guirlande_Neon_1"], 6.0),
    }


# --- formes en plus de celles de l'escalier ----------------------------------------------------------

def appliquer(o, m):
    """Transforme un objet dans le monde. matrix_world n'est calculée qu'après une mise à jour de la scène :
    sans elle, la position et la rotation données par location / rotation_euler seraient perdues."""
    bpy.context.view_layer.update()
    o.matrix_world = m @ o.matrix_world


def tour(nom, profil, n, mat, ox=0.0, oy=0.0, fermer=(True, True), lisse=True, decal=0.0):
    """Solide de révolution autour de z : profil = [(rayon, z)] de bas en haut, n côtés."""
    bm = bmesh.new()
    anneaux = []
    for r, z in profil:
        anneaux.append([bm.verts.new((ox + r * math.cos(2 * math.pi * k / n + decal), oy + r * math.sin(2 * math.pi * k / n + decal), z)) for k in range(n)])
    for a, b in zip(anneaux, anneaux[1:]):
        for k in range(n):
            j = (k + 1) % n
            bm.faces.new((a[k], a[j], b[j], b[k]))
    if fermer[0] and profil[0][0] > 0:
        bm.faces.new(list(reversed(anneaux[0])))
    if fermer[1] and profil[-1][0] > 0:
        bm.faces.new(anneaux[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = objet(nom, bm, mat)
    for p in o.data.polygons:
        p.use_smooth = lisse
    return o


def boule(nom, centre, taille, mat, rnd, defo=0.12, sub=2):
    """Sac ou ampoule : icosphère déformée et aplatie."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    for v in bm.verts:
        f = 1 + rnd.uniform(-defo, defo)
        v.co = Vector((v.co.x * taille[0] * f, v.co.y * taille[1] * f, v.co.z * taille[2] * f))
        if v.co.z < 0:
            v.co.z *= 0.55  # assis sur le sol
    o = objet(nom, bm, mat)
    o.location = centre
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def caisse_plastique(nom, x0, x1, y0, y1, z0, h, mat, L, ep=0.09, rot=None):
    """Caisse ouverte : fond et 4 parois, poignées marquées par une bande sombre."""
    piece = [
        boite(nom + "_Fond", x0, x1, y0, y1, z0, z0 + ep, mat, 0),
        boite(nom + "_Av", x0, x1, y0, y0 + ep, z0, z0 + h, mat, 0),
        boite(nom + "_Ar", x0, x1, y1 - ep, y1, z0, z0 + h, mat, 0),
        boite(nom + "_G", x0, x0 + ep, y0 + ep, y1 - ep, z0, z0 + h, mat, 0),
        boite(nom + "_D", x1 - ep, x1, y0 + ep, y1 - ep, z0, z0 + h, mat, 0),
    ]
    if rot is not None:
        c = Vector(((x0 + x1) / 2, (y0 + y1) / 2, z0))
        m = Matrix.Translation(c) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Translation(-c)
        for o in piece:
            appliquer(o, m)
    L += piece


# --- les modèles --------------------------------------------------------------------------------------

def distributeur(M, L, N, rnd):
    W, P, H = 3.6, 2.6, 6.0
    x0, x1 = -W / 2, W / 2
    L.append(boite("Socle", x0 + 0.1, x1 - 0.1, 0.1, P - 0.1, 0, 0.2, M["rouille"], 0))
    L.append(boite("Caisse", x0, x1, 0, P, 0.2, H, M["carrosserie"], 0))
    L.append(boite("Toit", x0 - 0.06, x1 + 0.06, -0.12, P + 0.06, H, H + 0.14, M["metal_noir"], 0))
    # bandeau de marque (SurfaceGui posé dans Roblox sur ce plan)
    L.append(boite("Bandeau", x0 + 0.15, x1 - 0.15, -0.12, 0, 5.35, 5.85, M["ardoise"], 0))
    PANNEAUX.setdefault("Distributeur", []).append({"nom": "Marque", "centre": [0, -0.13, 5.6], "taille": [W - 0.3, 0.5], "inclinaison": 0})
    # vitrine : fond lumineux, cadre, 3 étagères de canettes, rangées de boutons
    vx0, vx1, vz0, vz1 = x0 + 0.2, 0.7, 2.2, 5.15
    N["Distributeur_Neon_1"].append(boite("Vitrine", vx0, vx1, -0.06, 0, vz0, vz1, M["n_vitrine"], 0))
    for nom, a, b, c, d in (("CadreH", vx0 - 0.12, vx1 + 0.12, vz1, vz1 + 0.12), ("CadreB", vx0 - 0.12, vx1 + 0.12, vz0 - 0.12, vz0),
                            ("CadreG", vx0 - 0.12, vx0, vz0, vz1), ("CadreD", vx1, vx1 + 0.12, vz0, vz1)):
        L.append(boite(nom, a, b, -0.5, 0, c, d, M["metal_noir"], 0))
    PANNEAUX["Distributeur"].append({"nom": "Vitre", "centre": [(vx0 + vx1) / 2, -0.45, (vz0 + vz1) / 2], "taille": [vx1 - vx0, vz1 - vz0], "inclinaison": 0})
    couleurs = ("canette_r", "canette_c", "canette_a", "canette_b", "canette_v")
    for r in range(3):
        zr = vz0 + 0.12 + r * 0.98
        L.append(boite(f"Etagere{r}", vx0, vx1, -0.42, -0.06, zr - 0.06, zr, M["metal"], 0))
        N["Distributeur_Neon_2"].append(boite(f"Boutons{r}", vx0 + 0.1, vx1 - 0.1, -0.44, -0.4, zr - 0.05, zr - 0.01, M["n_boutons"], 0))
        for k in range(5):
            x = vx0 + 0.22 + k * (vx1 - vx0 - 0.44) / 4
            h = rnd.choice((0.55, 0.6, 0.7))
            L.append(boite(f"Canette{r}{k}", x - 0.15, x + 0.15, -0.36, -0.1, zr + 0.02, zr + h, M[rnd.choice(couleurs)], 0))
    # colonne de droite : monnayeur, fente à billets, écran de prix (cyan), autocollant décollé
    cx = (vx1 + x1) / 2
    L.append(boite("Monnayeur", cx - 0.3, cx + 0.3, -0.16, 0, 3.6, 4.4, M["metal"], 0))
    L.append(boite("FenteBillets", cx - 0.22, cx + 0.22, -0.24, 0, 3.0, 3.3, M["creux"], 0))
    N["Distributeur_Neon_2"].append(boite("Prix", cx - 0.25, cx + 0.25, -0.2, -0.14, 4.0, 4.25, M["n_boutons"], 0))
    L.append(boite("Autocollant", cx - 0.35, cx + 0.3, -0.03, 0, 4.7, 5.15, M["caisse_j"], 0, (0, 0.12, 0)))
    # trappe de distribution
    L.append(boite("Trappe", vx0, vx1, -0.3, 0, 0.6, 1.4, M["creux"], 0))
    L.append(boite("Volet", vx0 + 0.1, vx1 - 0.1, -0.34, -0.28, 0.75, 1.3, M["metal_noir"], 0, (0.25, 0, 0)))
    # câble électrique qui sort de derrière
    L.append(tube("Cable1", (x1 - 0.4, P + 0.05, 5.2), (x1 - 0.2, P + 0.4, 0.05), 0.07, M["creux"], 4))


def lanterne(M, L, N, rnd):
    # accroche en z = 0, la lanterne pend dessous
    R, h = 0.75, 1.7
    zt = -0.5          # haut du papier
    zb = zt - h        # bas du papier
    prof = [(0.32, zb), (0.62, zb + 0.25), (R, zb + 0.6), (R, zb + 1.1), (0.62, zb + 1.45), (0.32, zt)]
    N["Lanterne_Neon_1"].append(tour("Papier", prof, 8, M["n_papier"], fermer=(False, False)))
    L.append(tour("CalotteH", [(0.36, zt - 0.04), (0.36, zt + 0.16), (0.12, zt + 0.2)], 8, M["metal_noir"], lisse=False))
    L.append(tour("CalotteB", [(0.12, zb - 0.2), (0.36, zb - 0.16), (0.36, zb + 0.04)], 8, M["metal_noir"], lisse=False))
    for k, (r, z) in enumerate(((0.64, zb + 0.27), (R + 0.02, zb + 0.85), (0.64, zb + 1.43))):
        L.append(tour(f"Nervure{k}", [(r + 0.02, z - 0.035), (r + 0.02, z + 0.035)], 8, M["metal_noir"], fermer=(False, False), lisse=False))
    L.append(tube("Cordon", (0, 0, 0), (0, 0, zt + 0.2), 0.04, M["creux"], 4))
    L.append(boite("Crochet", -0.08, 0.08, -0.08, 0.08, -0.12, 0.02, M["metal"], 0))
    L.append(tube("Gland", (0, 0, zb - 0.2), (0, 0, zb - 0.75), 0.09, M["skai"], 4))


def guirlande(M, L, N, rnd):
    longueur, fleche, n = 12.0, 1.0, 12
    z = lambda x: -fleche * (1 - ((x - longueur / 2) / (longueur / 2)) ** 2)
    for k in range(n):
        a, b = k * longueur / n, (k + 1) * longueur / n
        L.append(tube(f"Cable{k}", (a, 0, z(a)), (b, 0, z(b)), 0.035, M["creux"], 4))
    grillee = 7
    for k in range(1, 12):
        x = k * longueur / 12
        zc = z(x)
        L.append(boite(f"Douille{k}", x - 0.07, x + 0.07, -0.07, 0.07, zc - 0.22, zc, M["metal_noir"], 0))
        amp = boule(f"Ampoule{k}", (x, 0, zc - 0.36), (0.12, 0.12, 0.2), M["grillee"] if k == grillee else M["n_ampoule"], rnd, defo=0.0, sub=1)
        if k == grillee:
            L.append(amp)
        else:
            N["Guirlande_Neon_1"].append(amp)
    for x in (0, longueur):
        L.append(boite(f"Attache{x:.0f}", x - 0.08, x + 0.08, -0.08, 0.08, -0.08, 0.08, M["metal"], 0))


def tabouret(M, L, N, rnd):
    hs = 2.5
    L.append(boite("Assise", -0.65, 0.65, 0, 1.3, hs - 0.2, hs, M["bois"], 0))
    L.append(boite("Coussin", -0.58, 0.58, 0.07, 1.23, hs, hs + 0.14, M["skai"], 0))
    pieds = []
    for sx in (-1, 1):
        for sy in (0, 1):
            haut = (sx * 0.5, 0.15 + sy * 1.0, hs - 0.2)
            bas = (sx * 0.62, 0.03 + sy * 1.24, 0)
            L.append(tube(f"Pied{sx}{sy}", bas, haut, 0.08, M["bois"], 4))
            pieds.append((Vector(bas), Vector(haut)))
    # barreaux à 0,8 (repose-pieds) entre les pieds
    t = 0.8 / (hs - 0.2)
    pts = [a.lerp(b, t) for a, b in pieds]  # ordre : (-1,0), (-1,1), (1,0), (1,1)
    for i, j in ((0, 2), (1, 3), (0, 1), (2, 3)):
        L.append(tube(f"Barreau{i}{j}", pts[i], pts[j], 0.05, M["metal"] if (i, j) == (0, 2) else M["bois"], 4))


def caisses(M, L, N, rnd):
    caisse_plastique("C1", -1.1, 1.1, 0, 1.6, 0, 1.0, M["caisse_s"], L)
    caisse_plastique("C2", -1.1, 1.1, 0, 1.6, 1.0, 1.0, M["caisse_j"], L, rot=math.radians(7))
    caisse_plastique("C3", -1.0, 1.2, 0.05, 1.65, 2.0, 1.0, M["caisse_b"], L, rot=math.radians(-4))
    # bouteilles dans la caisse du haut (2 rangées de 4), une couchée
    for i in range(4):
        for j in range(2):
            x, y = -0.65 + i * 0.5, 0.45 + j * 0.65
            mat = M["verre_v"] if (i + j) % 3 else M["verre_a"]
            if (i, j) == (2, 1):
                L.append(tube(f"Bout{i}{j}", (x - 0.3, y, 2.25), (x + 0.4, y + 0.1, 2.3), 0.15, mat, 4))
                continue
            L.append(tube(f"Bout{i}{j}", (x, y, 2.05), (x, y, 2.85), 0.16, mat, 4))
            L.append(tube(f"Goulot{i}{j}", (x, y, 2.85), (x, y, 3.2), 0.07, mat, 4))


def cartons(M, L, N, rnd):
    def carton(nom, x0, x1, y0, y1, z0, h, rot=0.0, ouvert=False):
        piece = [boite(nom, x0, x1, y0, y1, z0, z0 + h, M["carton"], 0)]
        xm = (x0 + x1) / 2
        if ouvert:
            for s in (-1, 1):  # rabats ouverts, penchés vers l'extérieur
                yy = y0 if s < 0 else y1
                piece.append(boite(nom + f"_Rabat{s}", x0, x1, yy - 0.03, yy + 0.03, z0 + h, z0 + h + 0.55, M["carton"], 0, (s * 0.6, 0, 0)))
                piece[-1].location.y += s * 0.18
        else:
            piece.append(boite(nom + "_Scotch", xm - 0.15, xm + 0.15, y0 - 0.01, y1 + 0.01, z0 + h - 0.005, z0 + h + 0.015, M["scotch"], 0))
            piece.append(boite(nom + "_ScotchAv", xm - 0.15, xm + 0.15, y0 - 0.015, y0, z0 + h - 0.5, z0 + h, M["scotch"], 0))
        if rot:
            c = Vector(((x0 + x1) / 2, (y0 + y1) / 2, z0))
            m = Matrix.Translation(c) @ Matrix.Rotation(rot, 4, "Z") @ Matrix.Translation(-c)
            for o in piece:
                appliquer(o, m)
        L.extend(piece)
    carton("Grand", -1.3, 0.5, 0.2, 1.8, 0, 1.5, math.radians(-5))
    carton("Moyen", -1.0, 0.2, 0.35, 1.5, 1.5, 1.0, math.radians(9))
    carton("Ouvert", 0.7, 1.9, 0.0, 1.1, 0, 1.1, math.radians(14), ouvert=True)
    L.append(boite("Aplati", -0.2, 1.6, 1.2, 2.6, 0, 0.08, M["carton"], 0, (0, 0.05, 0.3)))


def poubelle(M, L, N, rnd):
    # conteneur légèrement évasé vers le haut, couvercle entrouvert (charnière à l'arrière)
    b0, b1, t0, t1, H = 0.95, 0.95, 1.1, 1.15, 3.3
    bm = bmesh.new()
    vb = [bm.verts.new(p) for p in ((-b0, 0.15, 0.25), (b0, 0.15, 0.25), (b0, 0.15 + 2 * b1, 0.25), (-b0, 0.15 + 2 * b1, 0.25))]
    vh = [bm.verts.new(p) for p in ((-t0, 0.0, H), (t0, 0.0, H), (t0, 2 * t1 - 0.0, H), (-t0, 2 * t1, H))]
    bm.faces.new(list(reversed(vb)))
    bm.faces.new(vh)
    for k in range(4):
        j = (k + 1) % 4
        bm.faces.new((vb[k], vb[j], vh[j], vh[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    L.append(objet("Cuve", bm, M["poubelle"]))
    L.append(boite("Rebord", -t0 - 0.06, t0 + 0.06, -0.06, 2 * t1 + 0.06, H - 0.18, H, M["metal_noir"], 0))
    couv = boite("Couvercle", -t0 - 0.08, t0 + 0.08, -0.1, 2 * t1 + 0.1, H, H + 0.14, M["poubelle"], 0)
    pivot = Vector((0, 2 * t1 + 0.1, H))
    appliquer(couv, Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(-14), 4, "X") @ Matrix.Translation(-pivot))
    L.append(couv)
    # sac qui dépasse sous le couvercle
    L.append(boule("SacDepasse", (0.2, 0.6, H - 0.05), (0.6, 0.45, 0.5), M["sac"], rnd))
    # roues et axe à l'arrière, poignée
    for s in (-1, 1):
        L.append(tube(f"Roue{s}", (s * 0.85, 2.0, 0.3), (s * 1.1, 2.0, 0.3), 0.3, M["creux"], 6))
    L.append(tube("Axe", (-0.9, 2.0, 0.3), (0.9, 2.0, 0.3), 0.06, M["metal"], 4))
    L.append(tube("Poignee", (-0.8, 2 * t1 + 0.25, H - 0.35), (0.8, 2 * t1 + 0.25, H - 0.35), 0.07, M["metal_noir"], 4))
    # pieds avant
    for s in (-1, 1):
        L.append(boite(f"PiedAv{s}", s * 0.8 - 0.12, s * 0.8 + 0.12, 0.2, 0.45, 0, 0.27, M["metal_noir"], 0))
    # coulure de rouille sur la face avant
    L.append(boite("Coulure", 0.3, 0.75, 0.06, 0.08, 1.2, 2.9, M["rouille"], 0, (0.045, 0, 0)))


def sacs(M, L, N, rnd):
    for k, (c, t, m) in enumerate((((0, 0.9, 0.55), (0.85, 0.75, 0.75), "sac"), ((1.2, 1.1, 0.45), (0.7, 0.65, 0.62), "sac_b"),
                                   ((-1.05, 1.3, 0.45), (0.65, 0.7, 0.6), "sac"), ((0.45, 1.6, 1.1), (0.6, 0.55, 0.55), "sac_g"))):
        L.append(boule(f"Sac{k}", c, t, M[m], rnd))
        top = Vector(c) + Vector((0, 0, t[2]))
        L.append(tube(f"Noeud{k}", top - Vector((0, 0, 0.05)), top + Vector((rnd.uniform(-.1, .1), rnd.uniform(-.1, .1), 0.35)), 0.12, M[m], 4))


def chevalet(M, L, N, rnd):
    # chevalet en A : panneau avant de y = 0 (bas) à y = 0,7 (haut), panneau arrière symétrique
    H, W, dy = 3.5, 2.4, 0.7
    ang = math.atan2(dy, H)
    lg = math.hypot(dy, H)
    for s, nom in ((1, "Avant"), (-1, "Arriere")):
        yc = dy / 2 if s > 0 else dy * 1.5
        rx = -s * ang
        c = Vector((0, yc, H / 2))
        def piece(n, x0, x1, ya, yb, z0, z1, mat):
            o = boite(f"{nom}_{n}", x0, x1, ya, yb, z0, z1, mat, 0)
            o.data.transform(Matrix.Translation(-c))
            o.location = c
            o.rotation_euler = (rx, 0, 0)
            L.append(o)
        e = 0.14
        piece("Fond", -W / 2 + e, W / 2 - e, yc - 0.03, yc + 0.03, H / 2 - lg / 2 + e, H / 2 + lg / 2 - e, M["ardoise"])
        piece("MontantG", -W / 2, -W / 2 + e, yc - 0.07, yc + 0.07, H / 2 - lg / 2, H / 2 + lg / 2, M["bois"])
        piece("MontantD", W / 2 - e, W / 2, yc - 0.07, yc + 0.07, H / 2 - lg / 2, H / 2 + lg / 2, M["bois"])
        piece("TraverseH", -W / 2, W / 2, yc - 0.07, yc + 0.07, H / 2 + lg / 2 - e, H / 2 + lg / 2, M["bois"])
        piece("TraverseB", -W / 2, W / 2, yc - 0.07, yc + 0.07, H / 2 - lg / 2, H / 2 - lg / 2 + e, M["bois"])
    L.append(tube("Charniere", (-W / 2 + 0.1, dy, H - 0.02), (W / 2 - 0.1, dy, H - 0.02), 0.05, M["metal"], 4))
    L.append(tube("Chainette", (-W / 2 + 0.25, dy * 0.35, H * 0.35), (-W / 2 + 0.25, dy * 1.65, H * 0.35), 0.03, M["metal"], 4))
    # panneau du SurfaceGui : plan avant du fond, incliné de ang vers l'arrière
    PANNEAUX["Chevalet"] = [{"nom": "Ardoise", "centre": [0, dy / 2 - 0.05 * math.cos(ang), H / 2], "taille": [W - 2 * 0.14, lg - 2 * 0.14], "inclinaison": math.degrees(ang)}]


CONSTRUCTEURS = {"Distributeur": distributeur, "Lanterne": lanterne, "Guirlande": guirlande, "Tabouret": tabouret, "Caisses": caisses,
                 "Cartons": cartons, "Poubelle": poubelle, "Sacs": sacs, "Chevalet": chevalet}


def construire_abords(graine=11):
    rnd = random.Random(graine)
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")  # le rig s'ouvre en mode Pose
    vider()
    ce = bpy.data.collections.get("Export")
    if ce:  # sinon les nouveaux objets fusionnés prendraient des noms en « .001 »
        for o in list(ce.objects):
            bpy.data.objects.remove(o, do_unlink=True)
    for me in [m for m in bpy.data.meshes if m.users == 0]:
        bpy.data.meshes.remove(me)
    M = mats_abords()
    PANNEAUX.clear()
    groupes = {}
    for nom in MODELES:
        L = []
        N = {k: [] for k in NEONS if k.startswith(nom + "_")}
        CONSTRUCTEURS[nom](M, L, N, rnd)
        dec = Matrix.Translation((DECALE[nom], 0, 0))
        for o in L + [o for v in N.values() for o in v]:
            appliquer(o, dec)
        groupes[nom] = L
        groupes.update(N)
    bpy.context.view_layer.update()
    res = fusionner(groupes)
    for nom in MODELES:
        t = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for k, o in res.items() if k == nom or k.startswith(nom + "_"))
        print(f"{nom}: {t} triangles" + ("  TROP" if t > MAX_TRIANGLES else ""))
    return res


def exporter_abords(res):
    pieces = {}
    for nom, o in res.items():
        modele = nom.split("_")[0]
        bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo = [min(v[i] for v in bb) for i in range(3)]
        hi = [max(v[i] for v in bb) for i in range(3)]
        c = [(lo[i] + hi[i]) / 2 for i in range(3)]
        c[0] -= DECALE[modele]
        pieces[nom] = {"modele": modele, "centre": c, "taille": [hi[i] - lo[i] for i in range(3)],
                       "triangles": sum(len(p.vertices) - 2 for p in o.data.polygons), "neon": NEONS.get(nom)}
    bpy.ops.object.select_all(action="DESELECT")
    for o in res.values():
        o.select_set(True)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, "konbini_abords.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, use_mesh_modifiers=True, mesh_smooth_type="FACE",
                             path_mode="COPY", embed_textures=True, axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, "konbini_abords.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": pieces, "panneaux": PANNEAUX, "suspendus": ["Lanterne", "Guirlande"]}, f, indent=1)
    print(chemin, os.path.getsize(chemin))
    return pieces


# --- rendus de contrôle --------------------------------------------------------------------------------

def rendre_abords(res=None, taille=(960, 540)):
    """Rendus Cycles : vue d'ensemble de face et de 3/4 arrière, puis chaque modèle de près (nuit, ambre et cyan)."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 48
    try:
        sc.cycles.use_denoising = True
    except Exception:
        pass
    sc.render.resolution_x, sc.render.resolution_y = taille
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    # monde : nuit violette
    w = sc.world or bpy.data.worlds.new("Nuit")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = _srgb("1A0F3A")
    bg.inputs["Strength"].default_value = 0.6
    # cacher le rig et les objets de travail : ne garder que la collection Export (et le sol de rendu)
    def exclure(lc):
        for c in lc.children:
            c.exclude = c.name not in ("Export", COLL)
    exclure(bpy.context.view_layer.layer_collection)
    for o in sc.collection.objects:
        if o.type in ("MESH", "ARMATURE", "EMPTY"):
            o.hide_render = True
    for o in bpy.data.collections[COLL].objects:
        o.hide_render = True
    # objets suspendus : accrochés à LEVE studs pour les rendus
    leves = [o for n, o in bpy.data.collections["Export"].objects.items() if n.split("_")[0] in ("Lanterne", "Guirlande")]
    for o in leves:
        o.location.z = LEVE
    # sol mouillé
    sol = bpy.data.objects.get("Rendu_Sol")
    if not sol:
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=120)
        sol = objet("Rendu_Sol", bm, matiere("Ab_SolRendu", "26272F", "141519", echelle=0.8, rugo=0.15, usure=False))
        sol.location = (DECALE[MODELES[-1]] / 2, 30, -0.001)
    sol.hide_render = False
    for o in sc.objects:
        if o.visible_get() and not o.hide_render and True:
            print("VISIBLE", o.name, o.type, tuple(round(v, 1) for v in o.matrix_world.translation))
    # lumières : ambre chaud devant (la boutique), cyan froid de côté (la rue)
    def lampe(nom, typ, loc, coul, energie, taille_l=3.0):
        l = bpy.data.objects.get(nom)
        if not l:
            d = bpy.data.lights.new(nom, typ)
            l = bpy.data.objects.new(nom, d)
            sc.collection.objects.link(l)
        l.data.color = _srgb(coul)[:3]
        l.data.energy = energie
        if typ == "AREA":
            l.data.size = taille_l
        l.location = loc
        l.hide_render = False
        return l
    cam = bpy.data.objects.get("Rendu_Cam")
    if not cam:
        cam = bpy.data.objects.new("Rendu_Cam", bpy.data.cameras.new("Rendu_Cam"))
        sc.collection.objects.link(cam)
    sc.camera = cam
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)

    def viser(cible, depuis, focale=35):
        cam.location = depuis
        cam.rotation_euler = (Vector(cible) - Vector(depuis)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = focale

    def poser_lampes(cx, cz, ecart):
        s = lampe("Rendu_Ambre", "AREA", (cx - ecart * 0.4, -ecart * 0.9, cz + ecart * 0.6), "E8A05A", 14 * ecart ** 2, ecart * 1.5)
        s.rotation_euler = (Vector((cx, 0, cz)) - s.location).to_track_quat("-Z", "Y").to_euler()
        c = lampe("Rendu_Cyan", "AREA", (cx + ecart * 1.1, ecart * 0.3, cz + ecart * 0.4), "5CE1FF", 7 * ecart ** 2, ecart * 1.5)
        c.rotation_euler = (Vector((cx, 0.8, cz)) - c.location).to_track_quat("-Z", "Y").to_euler()
        r = lampe("Rendu_Rose", "AREA", (cx - ecart * 0.8, ecart * 1.2, cz + ecart), "FF4FD8", 6 * ecart ** 2, ecart * 1.5)
        r.rotation_euler = (Vector((cx, 0.8, cz)) - r.location).to_track_quat("-Z", "Y").to_euler()

    images = []
    xm = DECALE[MODELES[-1]] / 2
    poser_lampes(xm, 3, 25)
    viser((xm, 1, 2.5), (xm - 6, -44, 15), 40)
    sc.render.filepath = os.path.join(DOSSIER_RENDUS, "abords_ensemble_face.png")
    bpy.ops.render.render(write_still=True)
    images.append(sc.render.filepath)
    viser((xm, 1, 2.5), (xm + 22, 40, 17), 40)
    sc.render.filepath = os.path.join(DOSSIER_RENDUS, "abords_ensemble_arriere.png")
    bpy.ops.render.render(write_still=True)
    images.append(sc.render.filepath)
    sc.render.resolution_x, sc.render.resolution_y = (640, 640)
    for nom in MODELES:
        x = DECALE[nom]
        if nom == "Guirlande":
            cible, depuis, ecart = (x + 6, 0, LEVE - 0.9), (x + 2, -13, LEVE + 1.0), 8
        elif nom == "Lanterne":
            cible, depuis, ecart = (x, 0, LEVE - 1.4), (x - 2.2, -5.5, LEVE - 0.4), 4
        else:
            h = {"Distributeur": 6, "Poubelle": 3.5, "Caisses": 3.2, "Chevalet": 3.5, "Tabouret": 2.6, "Cartons": 2.5, "Sacs": 1.5}[nom]
            cible, depuis, ecart = (x, 1.0, h * 0.5), (x - h * 0.9 - 1.5, -h * 1.6 - 3.5, h * 0.95 + 1), max(4, h * 1.3)
        poser_lampes(cible[0], cible[2], ecart)
        viser(cible, depuis, 40)
        sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"abords_{nom.lower()}.png")
        bpy.ops.render.render(write_still=True)
        images.append(sc.render.filepath)
    for o in leves:
        o.location.z = 0
    print("\n".join(images))
    return images


if "--" in sys.argv:
    arg = sys.argv[sys.argv.index("--") + 1:]
    res = construire_abords()
    if "tout" in arg or "cuire" in arg:
        cuire(res, 512)
    if "tout" in arg or "exporter" in arg:
        exporter_abords(res)
    if "tout" in arg or "rendre" in arg:
        rendre_abords(res)
    if "tout" in arg or "sauver" in arg:
        bpy.ops.wm.save_mainfile()
