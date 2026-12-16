# Konbini 24/7 RIFT-MART (boutique du Nexus, docs/NEXUS.md § 5.4), modélisé dans Blender.
# Fichier : Riftborn-modeles\nexus\konbini\konbini.blend (hors git). En arrière-plan :
#   blender.exe -b --disable-autoexec <konbini.blend> --python tools\blender_konbini.py -- construire rendre exporter
# ou dans Blender : exec(open(r"...\tools\blender_konbini.py", encoding="utf-8").read()) puis construire().
#
# 1 unité = 1 stud. Origine = pivot du modèle : en bas, au milieu, devant (façade du rez-de-chaussée en y = 0).
# Blender −Y = vers la rue (Roblox −Z) ; Blender X = −X de Roblox ; Blender Z = Roblox Y (convention du kit).
#
# Le bâtiment :
#   rez-de-chaussée (0 à 9) : vitrines éclairées de l'intérieur en blanc froid (étagères, frigos, caisse), guichet de
#     nuit à barreaux au milieu (autour du repère Nexus.Jeu.Stations.Boutique.Comptoir, 10 × 3,4, devant la façade),
#     rideau de fer relevé, grille de sécurité à moitié tirée, long bandeau lumineux ambre à pictos (onigiri, canette,
#     ramen, pile), auvent en tôle ondulée.
#   étages 1 et 2 (9 à 22,9) : façade en modules du kit d'immeubles (Mur_Etage, Details_Etage*, Mur_Corniche), posés
#     dans Roblox par tools/map/nexus.luau ; ici, seulement le corps en béton (et un aperçu du kit pour les rendus).
#   toit (22,5 et plus) : conteneur posé de travers en porte-à-faux, passerelle, petite tour vitrée au toit à chevrons
#     jaunes et noirs, panneaux sarcelle et orange, petits écrans, petites enseignes, citerne, antenne.
#
# Pièces exportées (une MeshPart chacune, une couleur chacune : couleur et matière réglées dans Roblox, voir PIECES).
# Ancres (Attachments créés dans Roblox d'après konbini.json) : Ancre_EnseigneNom, Ancre_EnseigneKana, Ancre_Picto.
import bpy, bmesh, math, random, os, sys, json
from mathutils import Vector, Matrix

COLL = "Konbini"
COLL_APERCU = "KitApercu"
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\konbini"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\boutique\rendus\O"
KIT_BLEND = r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\kit-immeuble\kit-immeuble.blend"

W = 36.0     # largeur de façade (3 modules du kit)
D = 18.0     # profondeur
H_RDC = 9.0  # rez-de-chaussée ; étages du kit de 9 à 21, corniche de 21 à 22,9
TOIT = 22.5
HX = W / 2

# nom : (couleur hex, émission dans les rendus, matière Roblox, transparence Roblox)
PIECES = {
    "Konbini_Structure": ("3B4252", 0, "Metal", 0),
    "Konbini_Beton": ("3A3F4A", 0, "Concrete", 0),
    "Konbini_Tole": ("565E70", 0, "CorrodedMetal", 0),
    "Konbini_Sarcelle": ("1F7A78", 0, "Metal", 0),
    "Konbini_Orange": ("C8642A", 0, "Metal", 0),
    "Konbini_Jaune": ("E8C23A", 0, "SmoothPlastic", 0),
    "Konbini_Vitre": ("A8C8D8", 0, "Glass", 0.65),
    "Konbini_TourVitre": ("16242C", 0, "Glass", 0.25),
    "Konbini_Interieur": ("C9D0D8", 0, "SmoothPlastic", 0),
    "Konbini_Lumiere": ("DCEBFF", 3, "Neon", 0),
    "Konbini_Bandeau": ("E8A05A", 2.2, "Neon", 0),
    "Konbini_Pictos": ("2A1810", 0, "SmoothPlastic", 0),
    "Konbini_ProduitsA": ("E8603A", 0, "SmoothPlastic", 0),
    "Konbini_ProduitsB": ("3FA7D6", 0, "SmoothPlastic", 0),
    "Konbini_ProduitsC": ("F2D04A", 0, "SmoothPlastic", 0),
    "Konbini_ProduitsD": ("4CC26A", 0, "SmoothPlastic", 0),
    "Konbini_Rouille": ("6E4A34", 0, "CorrodedMetal", 0),
    "Konbini_EcransCyan": ("5CE1FF", 5, "Neon", 0),
    "Konbini_EcransRose": ("FF4FD8", 5, "Neon", 0),
    "Konbini_Fenetres": ("E8A05A", 4, "Neon", 0.1),
    "Konbini_Affiches": ("D8D2B8", 0, "SmoothPlastic", 0),
}

# Ancres pour les enseignes du lot N : position (Blender) et lacet (degrés, autour de Z ; 0 = face vers −Y, la rue).
# Le pivot des enseignes (en bas, au milieu, devant) vient se poser sur l'ancre.
ANCRES = {
    "Ancre_EnseigneNom": ((0.0, -3.4, 11.5), 0.0),      # suspendue devant l'auvent, au-dessus du trottoir, 26 × 4,5
    "Ancre_EnseigneKana": ((-19.4, -0.65, 10.5), 0.0),  # angle de l'immeuble (Roblox +X), 2,5 × 12, équerres vers le mur
    "Ancre_Picto": ((14.2, 0.4, 1.4), 0.0),            # derrière la vitre à côté de l'entrée (Roblox −X), 4 × 4
}

# Comptoir (repère de jeu, Part de Roblox) : Blender x −5..5, y −3..0, z 0..3,4. Le guichet est au-dessus.
COMPTOIR = (-5.0, 5.0, -3.0, 0.0, 0.0, 3.4)


def _srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (1.0,)


def materiau(nom, h, emission):
    m = bpy.data.materials.get("M_" + nom) or bpy.data.materials.new("M_" + nom)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    if emission:
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = _srgb(h)
        em.inputs["Strength"].default_value = emission
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    else:
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        b.inputs["Base Color"].default_value = _srgb(h)
        b.inputs["Roughness"].default_value = 0.6
        nt.links.new(b.outputs["BSDF"], out.inputs["Surface"])
        if nom == "Konbini_Vitre":  # aperçu : vitre presque transparente, comme dans Roblox
            b.inputs["Alpha"].default_value = 0.2
            b.inputs["Roughness"].default_value = 0.05
            try:
                m.surface_render_method = "BLENDED"
            except Exception:
                m.blend_method = "BLEND"
    return m


# --- formes (ajoutées à un bmesh par pièce) ----------------------------------------------------------------

BM = {}


def bm(nom):
    if nom not in BM:
        BM[nom] = bmesh.new()
    return BM[nom]


def _faces(b, v, faces):
    for f in faces:
        b.faces.new([v[i] for i in f])


def box(p, x0, x1, y0, y1, z0, z1, dessous=False, M=None, arriere=True):
    """Boîte alignée ; M = matrice appliquée (rotation autour d'un point) ; dessous : garder la face du bas ;
    arriere=False : sans la face arrière (+Y), invisible depuis la rue."""
    b = bm(p)
    pts = [Vector((x, y, z)) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    if M is not None:
        pts = [M @ q for q in pts]
    v = [b.verts.new(q) for q in pts]
    faces = [(4, 5, 7, 6), (0, 1, 5, 4), (1, 3, 7, 5), (2, 0, 4, 6)]
    if arriere:
        faces.append((3, 2, 6, 7))
    if dessous:
        faces.append((0, 2, 3, 1))
    _faces(b, v, faces)


def poutre(p, a, c, l, h=None):
    """Poutre de section l × h entre deux points (4 faces, sans les bouts)."""
    a, c = Vector(a), Vector(c)
    d = (c - a)
    z = d.normalized()
    ref = Vector((0, 0, 1)) if abs(z.z) < 0.95 else Vector((1, 0, 0))
    x = z.cross(ref).normalized()
    y = z.cross(x).normalized()
    h = h or l
    b = bm(p)
    pts = []
    for e in (a, c):
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            pts.append(e + x * sx * l / 2 + y * sy * h / 2)
    v = [b.verts.new(q) for q in pts]
    _faces(b, v, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])  # sans bouts : ils sont noyés ou trop fins pour se voir


def tube(p, a, c, r, n=6):
    a, c = Vector(a), Vector(c)
    z = (c - a).normalized()
    ref = Vector((0, 0, 1)) if abs(z.z) < 0.95 else Vector((1, 0, 0))
    x = z.cross(ref).normalized()
    y = z.cross(x).normalized()
    b = bm(p)
    ra = [b.verts.new(a + (x * math.cos(t) + y * math.sin(t)) * r) for t in [2 * math.pi * k / n for k in range(n)]]
    rc = [b.verts.new(c + (x * math.cos(t) + y * math.sin(t)) * r) for t in [2 * math.pi * k / n for k in range(n)]]
    for k in range(n):
        j = (k + 1) % n
        b.faces.new((ra[k], ra[j], rc[j], rc[k]))
    b.faces.new(list(reversed(ra)))
    b.faces.new(rc)


def plaque(p, pts, ep, normale):
    """Polygone plat (liste de points) épaissi de ep le long de normale (vers l'arrière)."""
    b = bm(p)
    n = Vector(normale) * ep
    av = [b.verts.new(Vector(q)) for q in pts]
    ar = [b.verts.new(Vector(q) + n) for q in pts]
    b.faces.new(av)
    b.faces.new(list(reversed(ar)))
    for k in range(len(pts)):
        j = (k + 1) % len(pts)
        b.faces.new((av[j], av[k], ar[k], ar[j]))


def rot_z(deg, centre):
    c = Vector(centre)
    return Matrix.Translation(c) @ Matrix.Rotation(math.radians(deg), 4, "Z") @ Matrix.Translation(-c)


def tole_ondulee(p, x0, x1, ya, za, yb, zb, pas=1.2, amp=0.18):
    """Tôle ondulée : ondes le long de x, pente de (ya, za) à (yb, zb). Dessus en zigzag, dessous plat."""
    b = bm(p)
    n = max(2, int((x1 - x0) / (pas / 2)))
    hautA, hautB = [], []
    for k in range(n + 1):
        x = x0 + (x1 - x0) * k / n
        dz = amp if k % 2 else 0.0
        hautA.append(b.verts.new((x, ya, za + dz)))
        hautB.append(b.verts.new((x, yb, zb + dz)))
    for k in range(n):
        b.faces.new((hautA[k], hautA[k + 1], hautB[k + 1], hautB[k]))
    basA = [b.verts.new((x0, ya, za - 0.08)), b.verts.new((x1, ya, za - 0.08))]
    basB = [b.verts.new((x0, yb, zb - 0.08)), b.verts.new((x1, yb, zb - 0.08))]
    b.faces.new((basA[1], basA[0], basB[0], basB[1]))
    # bord avant (côté b) : bande entre le zigzag et le dessous
    b.faces.new([basB[0]] + hautB + [basB[1]][::-1])


# --- le bâtiment -------------------------------------------------------------------------------------------

def corps(rnd):
    S, B = "Konbini_Structure", "Konbini_Beton"
    # corps des étages (la façade y = 0..1 est faite des modules du kit dans Roblox)
    box(B, -HX, HX, 1, D, H_RDC, TOIT)
    # murs du rez-de-chaussée (côtés, fond) et dalle haute
    box(B, -HX, -HX + 0.6, 1, D, 0, H_RDC)
    box(B, HX - 0.6, HX, 1, D, 0, H_RDC)
    box(B, -HX, HX, D - 0.6, D, 0, H_RDC)
    # acrotère du toit (bord bas autour du toit)
    for (x0, x1, y0, y1) in ((-HX, HX, D - 0.5, D), (-HX, -HX + 0.5, 1, D), (HX - 0.5, HX, 1, D)):
        box(B, x0, x1, y0, y1, TOIT, TOIT + 0.9)
    # piliers de façade et linteau
    for x0, x1 in ((-HX, -HX + 1.2), (-6.2, -5.0), (5.0, 6.2), (HX - 1.2, HX)):
        box(S, x0, x1, -0.4, 1.0, 0, H_RDC)
    box(S, -HX, HX, -0.3, 1.0, 6.4, 6.5)
    box(S, -HX, HX, -0.2, 1.0, 8.7, H_RDC)
    # tuyau de descente à l'angle droit (Blender −X), câbles qui pendent le long de la façade
    tube(S, (-HX - 0.4, -0.2, 0.2), (-HX - 0.4, -0.2, TOIT + 0.5), 0.22)
    for z in (4, 12, 18):
        box(S, -HX - 0.7, -HX, -0.45, 0.05, z, z + 0.25)


def vitrines(rnd):
    S, V, A = "Konbini_Structure", "Konbini_Vitre", "Konbini_Affiches"
    for s in (-1, 1):
        xa, xb = sorted((s * 6.2, s * (HX - 1.2)))
        box(S, xa, xb, -0.3, 0.6, 0, 0.4)                       # allège basse
        box(V, xa, xb, 0.25, 0.35, 0.4, 6.4)                     # vitre sur toute la hauteur
        xm = (xa + xb) / 2
        box(S, xm - 0.12, xm + 0.12, 0.1, 0.5, 0.4, 6.4)         # meneau
        # affichettes scotchées (promos, petites annonces), de travers
        for _ in range(4):
            cx = rnd.uniform(xa + 0.6, xb - 0.6)
            if abs(cx - xm) < 0.6:
                continue
            cz = rnd.uniform(1.6, 3.2)
            w, h = rnd.uniform(0.7, 1.3), rnd.uniform(0.9, 1.5)
            M = Matrix.Translation((cx, 0.2, cz)) @ Matrix.Rotation(math.radians(rnd.uniform(-8, 8)), 4, "Y")
            box(A, -w / 2, w / 2, -0.03, 0.0, -h / 2, h / 2, M=M)
    # vitre fêlée (vitrine droite, Blender −X) réparée au ruban adhésif en croix
    cx, cz = -14.2, 4.6
    for ang in (20, 75, 140, 200, 260, 320):
        t = math.radians(ang)
        lg = rnd.uniform(0.9, 1.7)
        poutre("Konbini_Interieur", (cx, 0.22, cz), (cx + math.cos(t) * lg, 0.22, cz + math.sin(t) * lg), 0.02, 0.05)
    for ang in (35, -35):
        M = Matrix.Translation((cx, 0.19, cz)) @ Matrix.Rotation(math.radians(ang), 4, "Y")
        box(A, -1.5, 1.5, -0.02, 0.0, -0.13, 0.13, M=M)
    # grille de sécurité en accordéon, à moitié tirée devant la vitrine gauche (Blender +X)
    x0, x1 = 6.2, 11.0
    n = 7
    for k in range(n + 1):
        x = x0 + (x1 - x0) * k / n
        box(S, x - 0.06, x + 0.06, -0.3, -0.18, 0.1, 6.0)
    for k in range(n):
        xa_, xb_ = x0 + (x1 - x0) * k / n, x0 + (x1 - x0) * (k + 1) / n
        for za, zb in ((0.3, 3.0), (3.0, 5.8)):
            poutre(S, (xa_, -0.24, za), (xb_, -0.24, zb), 0.07)
            poutre(S, (xb_, -0.24, za), (xa_, -0.24, zb), 0.07)
    box(S, x0 - 0.1, x1 + 0.1, -0.35, -0.1, 5.9, 6.1)  # rail


def guichet(rnd):
    """Guichet de nuit au milieu : portes vitrées fermées derrière, grille, fenêtre à barreaux au-dessus du Comptoir."""
    S, V, T, L = "Konbini_Structure", "Konbini_Vitre", "Konbini_Tole", "Konbini_Lumiere"
    # portes coulissantes fermées (derrière)
    box(V, -5.0, 5.0, 0.4, 0.5, 0, 5.4)
    box(S, -0.1, 0.1, 0.3, 0.6, 0, 5.4)
    # cadre du guichet : jambages et traverse
    box(S, -5.0, -4.6, -0.5, 0.2, 3.4, 6.1)
    box(S, 4.6, 5.0, -0.5, 0.2, 3.4, 6.1)
    box(S, -5.0, 5.0, -0.5, 0.2, 5.5, 6.1)
    # barreaux
    k = -4.2
    while k <= 4.21:
        box(S, k - 0.07, k + 0.07, -0.32, -0.18, 3.55, 5.5)
        k += 0.6
    box(S, -4.6, 4.6, -0.34, -0.16, 4.55, 4.65)  # traverse des barreaux
    # tablette fine en métal sur le Comptoir (le Comptoir, Part de Roblox, devient le muret)
    box(S, -5.3, 5.3, -3.35, 0.0, 3.4, 3.55, dessous=True)
    box(S, -1.2, 1.2, -0.6, 0.1, 3.55, 3.62)                 # passe-monnaie
    # muret habillé : tôle sur la face avant et les côtés du Comptoir, affichettes et stickers
    box(T, -5.08, 5.08, -3.08, -3.0, 0.0, 3.4, arriere=False)
    for xx in (-5.08, 5.0):
        box(T, xx, xx + 0.08, -3.0, 0.0, 0.0, 3.4)
    couleurs = ("Konbini_Affiches", "Konbini_Affiches", "Konbini_ProduitsA", "Konbini_ProduitsC", "Konbini_Sarcelle", "Konbini_ProduitsD")
    for _ in range(11):
        cx = rnd.uniform(-4.5, 4.5)
        cz = rnd.uniform(0.5, 2.9)
        w, h = rnd.uniform(0.35, 1.2), rnd.uniform(0.35, 1.3)
        M = Matrix.Translation((cx, -3.1, cz)) @ Matrix.Rotation(math.radians(rnd.uniform(-12, 12)), 4, "Y")
        box(rnd.choice(couleurs), -w / 2, w / 2, -0.03, 0.0, -h / 2, h / 2, M=M, arriere=False)
    # rideau de fer relevé, roulé dans son caisson sous le bandeau
    box(T, -5.0, 5.0, -0.8, 0.2, 5.9, 6.4)
    tube(T, (-5.0, -0.35, 6.15), (5.0, -0.35, 6.15), 0.3)
    # lampe du guichet (tube froid au-dessus de la fenêtre, sous l'auvent)
    box(L, -2.5, 2.5, -0.95, -0.8, 6.0, 6.15)
    # la caisse, à l'intérieur derrière le guichet
    I = "Konbini_Interieur"
    box(I, -4.0, 4.0, 0.8, 1.8, 0, 3.4, arriere=False)
    box(S, -1.5, -0.3, 1.0, 1.6, 3.4, 4.0, arriere=False)  # tiroir-caisse
    box("Konbini_EcransCyan", -1.4, -0.4, 1.05, 1.1, 4.1, 4.7, arriere=False)
    box(S, -1.45, -0.35, 1.1, 1.2, 4.0, 4.75, arriere=False)
    # le vendeur de nuit, derrière la caisse (blouse bleue, casquette)
    box("Konbini_ProduitsB", 1.0, 2.8, 2.1, 2.8, 2.6, 4.9, arriere=False)
    box("Konbini_Affiches", 1.45, 2.35, 2.05, 2.8, 4.9, 5.8, arriere=False)
    box("Konbini_ProduitsA", 1.35, 2.45, 1.95, 2.85, 5.75, 6.0, arriere=False)
    box("Konbini_ProduitsA", 1.45, 2.35, 1.65, 2.1, 5.75, 5.85, arriere=False)
    # présentoir derrière la caisse (cigarettes, tickets)
    box(I, -5.0, 5.0, 3.6, 3.7, 0, 6.5, arriere=False)
    for z in (3.4, 4.6):  # (le bas est caché par la caisse)
        box(I, -4.0, 4.0, 3.2, 3.6, z, z + 0.1, arriere=False)
        prod_rangee(rnd, -3.8, 3.8, 3.25, 3.55, z + 0.1, 0.5, 0.9, densite=0.75)


def prod_rangee(rnd, x0, x1, y0, y1, z, hmin, hmax, densite=0.9, pieces=("Konbini_ProduitsA", "Konbini_ProduitsB", "Konbini_ProduitsC", "Konbini_ProduitsD")):
    """Une rangée de produits sur une étagère : blocs de largeurs et hauteurs variées, quelques trous."""
    x = x0
    while x < x1 - 0.3:
        w = rnd.uniform(0.5, 1.4)
        xb = min(x1, x + w)
        if rnd.random() < densite:
            box(rnd.choice(pieces), x + 0.03, xb - 0.03, y0, y1, z, z + rnd.uniform(hmin, hmax), arriere=False)
        x = xb


def interieur(rnd):
    """Décor peu profond (bâtiment non visitable, docs/NEXUS.md) : tout tient dans 4 studs derrière la vitre.
    Gondole basse plaquée contre le verre, frigos lumineux au fond, barres de néon froid au plafond."""
    I, L, S = "Konbini_Interieur", "Konbini_Lumiere", "Konbini_Structure"
    xi = HX - 1.2
    YF = 4.2  # fond du décor
    box(I, -xi, xi, 0.4, YF, -0.05, 0.02, arriere=False)              # carrelage clair
    box(I, -xi, xi, 0.4, YF, 6.5, 6.6, dessous=True, arriere=False)   # plafond (on n'en voit que le dessous)
    # barres de néon froid perpendiculaires à la façade, visibles à travers le verre
    for x in (-15.0, -12.0, -9.0, -2.5, 2.5, 9.0, 12.0, 15.0):
        box(L, x - 0.22, x + 0.22, 0.8, YF - 0.4, 5.95, 6.15, dessous=True, arriere=False)
    # frigos lumineux au fond, de chaque côté du présentoir de la caisse
    for s_ in (-1, 1):
        xa, xb = sorted((s_ * 5.2, s_ * xi))
        box(S, xa, xb, YF - 0.6, YF, 0, 0.6, arriere=False)
        box(S, xa, xb, YF - 0.6, YF, 5.6, 6.5, dessous=True, arriere=False)
        box(L, xa, xb, YF - 0.1, YF, 0.6, 5.6, arriere=False)
        x = xa
        while x < xb - 0.3:
            box(S, x, x + 0.2, YF - 0.6, YF - 0.1, 0.6, 5.6, arriere=False)
            x += 2.4
        for z in (2.5, 4.0):
            box(S, xa, xb, YF - 0.55, YF - 0.1, z - 0.06, z, arriere=False)
            prod_rangee(rnd, xa + 0.3, xb - 0.3, YF - 0.5, YF - 0.15, z, 0.8, 1.15, densite=0.7)
        # gondole basse contre la vitre : on voit les frigos par-dessus
        xa, xb = sorted((s_ * 7.0, s_ * (HX - 1.8)))
        box(I, xa, xb, 1.0, 1.75, 0, 0.5, arriere=False)
        box(I, xa, xb, 1.6, 1.75, 0.5, 3.1, arriere=False)
        for z in (1.4, 2.3):
            box(I, xa, xb, 1.0, 1.6, z, z + 0.08, arriere=False)
            prod_rangee(rnd, xa + 0.1, xb - 0.1, 1.05, 1.5, z + 0.08, 0.5, 0.8, densite=0.85)
        prod_rangee(rnd, xa + 0.1, xb - 0.1, 1.05, 1.7, 3.1, 0.6, 1.0, densite=0.8)
    # fond du décor (mur derrière les frigos et le présentoir), une seule face tournée vers la rue
    b = bm(I)
    v = [b.verts.new(q) for q in ((-xi, YF, 0), (xi, YF, 0), (xi, YF, 6.5), (-xi, YF, 6.5))]
    b.faces.new(v)


def bandeau(rnd):
    """Long bandeau lumineux ambre au-dessus de la vitrine : pictos des produits (onigiri, canette, ramen, pile)
    et コンビニ au milieu, en silhouettes sombres ; un peu sale aux bords."""
    S, N, P, A = "Konbini_Structure", "Konbini_Bandeau", "Konbini_Pictos", "Konbini_Affiches"
    box(S, -HX - 0.2, HX + 0.2, -1.3, 0.0, 6.5, 8.75, dessous=True)
    box(N, -HX + 0.2, HX - 0.2, -1.38, -1.3, 6.65, 8.6)
    yP = -1.38
    yT = yP - 0.03
    n = Vector((0, 1, 0))
    ep = 0.05

    def trait(p, a, c, epais=0.16):
        poutre(p, (a[0], yT, a[1]), (c[0], yT, c[1]), 0.05, epais)

    def poly(p, pts, decal=0.0):
        plaque(p, [(x, yP - ep - decal, z) for x, z in pts], ep, n)

    def onigiri(cx, cz):
        poly(A, [(cx - 0.8, cz - 0.6), (cx + 0.8, cz - 0.6), (cx + 0.15, cz + 0.62), (cx - 0.15, cz + 0.62)])
        poly(P, [(cx - 0.32, cz - 0.6), (cx + 0.32, cz - 0.6), (cx + 0.32, cz - 0.05), (cx - 0.32, cz - 0.05)], 0.02)  # algue

    def canette(cx, cz):
        poly(P, [(cx - 0.4, cz - 0.7), (cx + 0.4, cz - 0.7), (cx + 0.4, cz + 0.5), (cx + 0.3, cz + 0.7), (cx - 0.3, cz + 0.7), (cx - 0.4, cz + 0.5)])
        poly(A, [(cx - 0.4, cz - 0.15), (cx + 0.4, cz - 0.15), (cx + 0.4, cz + 0.1), (cx - 0.4, cz + 0.1)], 0.02)
        trait(P, (cx - 0.1, cz + 0.78), (cx + 0.15, cz + 0.78), 0.08)  # languette

    def ramen(cx, cz):
        poly(P, [(cx + 0.85 * math.cos(math.pi + t * math.pi / 6), cz - 0.15 + 0.7 * math.sin(math.pi + t * math.pi / 6)) for t in range(7)])
        trait(P, (cx + 0.1, cz - 0.1), (cx + 0.75, cz + 0.45), 0.08)
        trait(P, (cx + 0.3, cz - 0.1), (cx + 0.9, cz + 0.35), 0.08)
        for dx in (-0.45, -0.1, 0.25):  # 3 traits de vapeur en zigzag
            trait(P, (cx + dx, cz + 0.05), (cx + dx + 0.12, cz + 0.35), 0.07)
            trait(P, (cx + dx + 0.12, cz + 0.35), (cx + dx, cz + 0.65), 0.07)

    def pile(cx, cz):
        poly(P, [(cx - 0.34, cz - 0.7), (cx + 0.34, cz - 0.7), (cx + 0.34, cz + 0.5), (cx - 0.34, cz + 0.5)])
        poly(P, [(cx - 0.13, cz + 0.5), (cx + 0.13, cz + 0.5), (cx + 0.13, cz + 0.68), (cx - 0.13, cz + 0.68)])
        yA = yP - ep - 0.04
        poutre(A, (cx - 0.2, yA, cz + 0.1), (cx + 0.2, yA, cz + 0.1), 0.03, 0.09)  # « + »
        poutre(A, (cx, yA, cz - 0.1), (cx, yA, cz + 0.3), 0.03, 0.09)

    dessins = [onigiri, canette, ramen, pile]
    cz = 7.62
    for k, x in enumerate((-16.0, -13.0, -10.0, -7.0)):
        dessins[k](x, cz)
    for k, x in enumerate((7.0, 10.0, 13.0, 16.0)):
        dessins[3 - k](x, cz)
    # コンビニ au milieu, au-dessus du guichet
    h = 0.62
    x = -3.3  # コ
    trait(P, (x - 0.6, cz + h), (x + 0.6, cz + h)); trait(P, (x + 0.6, cz + h), (x + 0.6, cz - h)); trait(P, (x - 0.6, cz - h), (x + 0.6, cz - h))
    x = -1.1  # ン
    trait(P, (x - 0.55, cz + 0.5), (x - 0.2, cz + 0.25)); trait(P, (x - 0.55, cz - 0.62), (x + 0.05, cz - 0.3)); trait(P, (x + 0.05, cz - 0.3), (x + 0.6, cz + 0.5))
    x = 1.1  # ビ
    trait(P, (x - 0.45, cz + h), (x - 0.45, cz - 0.55)); trait(P, (x - 0.45, cz + 0.05), (x + 0.35, cz + 0.3))
    trait(P, (x - 0.45, cz - 0.55), (x + 0.55, cz - 0.55)); trait(P, (x + 0.38, cz + 0.68), (x + 0.48, cz + 0.4), 0.1); trait(P, (x + 0.65, cz + 0.62), (x + 0.75, cz + 0.36), 0.1)
    x = 3.3  # ニ
    trait(P, (x - 0.45, cz + 0.42), (x + 0.45, cz + 0.42)); trait(P, (x - 0.65, cz - 0.5), (x + 0.65, cz - 0.5))
    # saleté aux bords : traînées sombres en haut et en bas, coins encrassés
    for _ in range(6):
        x0 = rnd.uniform(-HX + 0.3, HX - 1.5)
        w = rnd.uniform(0.6, 2.2)
        if rnd.random() < 0.5:
            box(P, x0, x0 + w, yP - 0.02, yP, 8.6 - rnd.uniform(0.1, 0.3), 8.6, arriere=False)
        else:
            box(P, x0, x0 + w, yP - 0.02, yP, 6.65, 6.65 + rnd.uniform(0.08, 0.25), arriere=False)
    for xx in (-HX + 0.2, HX - 0.9):
        box(P, xx, xx + 0.7, yP - 0.02, yP, 6.65, 8.6, arriere=False)


def usure(rnd):
    """Rez-de-chaussée usé : coulures de rouille sous l'auvent, affiches déchirées et stickers sur les piliers."""
    R, A = "Konbini_Rouille", "Konbini_Affiches"
    # coulures sur les piliers et le cadre du bandeau
    for xc in (-HX + 0.6, -5.6, 5.6, HX - 0.6):
        for _ in range(2):
            x = xc + rnd.uniform(-0.4, 0.4)
            w = rnd.uniform(0.12, 0.3)
            box(R, x - w / 2, x + w / 2, -0.43, -0.4, rnd.uniform(2.5, 5.0), 6.5, arriere=False)
    for _ in range(9):
        x = rnd.uniform(-HX, HX)
        w = rnd.uniform(0.15, 0.5)
        box(R, x - w / 2, x + w / 2, -1.33, -1.3, 6.5, 6.65, dessous=True, arriere=False)
        box(R, x - w / 4, x + w / 4, -0.33, -0.3, rnd.uniform(5.3, 6.1), 6.4, arriere=False)
    # affiches déchirées (lambeaux de travers, couches) et stickers sur les piliers du milieu
    for xc in (-5.6, 5.6):
        for k in range(3):
            cz = 1.4 + k * 1.5 + rnd.uniform(-0.2, 0.2)
            w, h = rnd.uniform(0.7, 1.1), rnd.uniform(0.8, 1.3)
            M = Matrix.Translation((xc, -0.44 - k * 0.01, cz)) @ Matrix.Rotation(math.radians(rnd.uniform(-10, 10)), 4, "Y")
            pts = [(-w / 2, -h / 2), (w / 2, -h / 2 + rnd.uniform(0.1, 0.4)), (w / 2 - rnd.uniform(0, 0.3), h / 2), (-w / 2, h / 2 - rnd.uniform(0.2, 0.5))]
            plaque(A, [tuple(M @ Vector((x, 0, z))) for x, z in pts], 0.02, (0, 1, 0))
        for _ in range(4):
            cz = rnd.uniform(0.6, 5.8)
            sz = rnd.uniform(0.25, 0.45)
            x = xc + rnd.uniform(-0.3, 0.3)
            box(rnd.choice(("Konbini_ProduitsA", "Konbini_ProduitsC", "Konbini_Sarcelle", "Konbini_ProduitsD")),
                x - sz / 2, x + sz / 2, -0.5, -0.46, cz - sz / 2, cz + sz / 2, arriere=False)


def auvent(rnd):
    S, T = "Konbini_Structure", "Konbini_Tole"
    tole_ondulee(T, -HX - 0.3, HX + 0.3, 0.0, 9.35, -3.2, 8.95)
    # bord avant et tirants vers le mur
    box(S, -HX - 0.3, HX + 0.3, -3.3, -3.1, 8.75, 8.95)
    for x in (-HX + 0.6, -6.0, 6.0, HX - 0.6):
        poutre(S, (x, -3.2, 8.95), (x, 0.0, 11.4), 0.12)
        box(S, x - 0.25, x + 0.25, -0.2, 0.0, 11.1, 11.7)
    # bâche rapiécée sur un coin de l'auvent
    M = rot_z(4, (13, -1.6, 9.4))
    box("Konbini_Sarcelle", 10.0, 16.5, -2.9, -0.5, 9.3, 9.42, M=M)


def conteneur(rnd):
    """Étage en conteneur posé de travers sur le toit, en porte-à-faux vers la rue (Blender +X, côté gauche)."""
    S, SA, O, F = "Konbini_Structure", "Konbini_Sarcelle", "Konbini_Orange", "Konbini_Fenetres"
    x0, x1, y0, y1, z0, z1 = -3.0, 17.0, -2.2, 6.0, TOIT + 1.0, TOIT + 9.0
    M = rot_z(-4, ((x0 + x1) / 2, (y0 + y1) / 2, z0))
    box(SA, x0, x1, y0, y1, z0, z1, dessous=True, M=M)
    # nervures verticales en façade et sur le côté
    x = x0 + 0.8
    while x < x1 - 0.5:
        if not (4.0 < x < 9.0):
            box(SA, x - 0.12, x + 0.12, y0 - 0.12, y0, z0 + 0.3, z1 - 0.3, M=M)
        x += 1.1
    # cadre (poteaux d'angle et longerons)
    for xx in (x0, x1):
        for yy in (y0, y1):
            box(S, xx - 0.25, xx + 0.25, yy - 0.25, yy + 0.25, z0, z1, M=M)
    for zz in (z0, z1 - 0.4):
        box(S, x0, x1, y0 - 0.3, y0 + 0.1, zz, zz + 0.4, M=M)
    # fenêtre découpée au chalumeau, allumée ambre, avec barreaux
    box(F, 4.4, 8.6, y0 - 0.05, y0 + 0.1, z0 + 2.5, z0 + 6.0, M=M)
    for xx in (5.2, 6.0, 6.8, 7.6):
        box(S, xx - 0.06, xx + 0.06, y0 - 0.18, y0 - 0.05, z0 + 2.5, z0 + 6.0, M=M)
    box(S, 4.2, 8.8, y0 - 0.25, y0, z0 + 2.3, z0 + 2.5, M=M)
    # portes orange au bout (côté x1)
    box(O, x1, x1 + 0.12, y0 + 0.3, (y0 + y1) / 2 - 0.05, z0 + 0.3, z1 - 0.3, M=M)
    box(O, x1, x1 + 0.12, (y0 + y1) / 2 + 0.05, y1 - 0.3, z0 + 0.3, z1 - 0.3, M=M)
    for zz in (z0 + 1.5, z1 - 1.5):
        box(S, x1 + 0.1, x1 + 0.25, y0 + 1.0, y1 - 1.0, zz - 0.1, zz + 0.1, M=M)
    # panneau orange rapiécé en façade, plaque sarcelle de travers
    box(O, 10.5, 14.5, y0 - 0.25, y0 - 0.12, z0 + 0.8, z0 + 3.6, M=M)
    Mp = M @ rot_z(0, (0, 0, 0)) @ Matrix.Translation((0, 0, 0))
    box(SA, 0.0, 3.2, y0 - 0.25, y0 - 0.12, z0 + 4.2, z0 + 6.8, M=Mp)
    # climatiseur et petit écran sur la façade
    box(S, 12.0, 14.6, y0 - 1.2, y0 - 0.2, z0 + 4.5, z0 + 6.3, M=M)
    box("Konbini_Tole", 12.2, 14.4, y0 - 1.25, y0 - 1.15, z0 + 4.7, z0 + 6.1, M=M)
    box("Konbini_EcransCyan", 0.4, 2.8, y0 - 0.32, y0 - 0.26, z0 + 1.2, z0 + 3.0, M=M)
    box(S, 0.2, 3.0, y0 - 0.3, y0 - 0.12, z0 + 1.0, z0 + 3.2, M=M)
    # poutres de soutien (le conteneur dépasse du toit) : consoles diagonales vers la façade
    for xx in (1.0, 7.0, 13.0):
        poutre(S, (xx, y0 + 0.4, z0 - 0.1), (xx, 1.2, TOIT - 3.5), 0.35)
    box(S, x0, x1, y0, y1, TOIT + 0.4, z0, M=M)  # cales et poutres sous le conteneur
    # petite enseigne verticale rose sur le coin du conteneur
    box(S, x1 + 0.2, x1 + 0.6, y0 - 1.6, y0 - 0.2, z0 + 1.0, z1 + 1.5, M=M)
    box("Konbini_EcransRose", x1 + 0.6, x1 + 0.7, y0 - 1.5, y0 - 0.3, z0 + 1.2, z1 + 1.3, M=M)
    # garde-corps sur le toit du conteneur
    for xx in (x0 + 0.5, (x0 + x1) / 2, x1 - 0.5):
        box(S, xx - 0.08, xx + 0.08, y0 + 0.2, y0 + 0.36, z1, z1 + 2.0, M=M)
    box(S, x0 + 0.5, x1 - 0.5, y0 + 0.2, y0 + 0.36, z1 + 1.9, z1 + 2.05, M=M)
    return z1


def tour_vitree(rnd):
    """Petite tour vitrée (Blender −X, côté droit), toit à chevrons jaunes et noirs, antenne et crochet."""
    S, TV, SA, O, J = "Konbini_Structure", "Konbini_TourVitre", "Konbini_Sarcelle", "Konbini_Orange", "Konbini_Jaune"
    x0, x1, y0, y1 = -14.0, -5.0, 0.5, 9.5
    z0 = TOIT
    etages = [(z0, z0 + 6.0), (z0 + 6.0, z0 + 12.0), (z0 + 12.0, z0 + 18.0)]
    zt = etages[-1][1]
    # dalles et poteaux
    for za, zb in etages:
        box(S, x0 - 0.3, x1 + 0.3, y0 - 0.3, y1 + 0.3, za, za + 0.6, dessous=True)
    box(S, x0 - 0.3, x1 + 0.3, y0 - 0.3, y1 + 0.3, zt, zt + 0.5, dessous=True)
    for xx in (x0, x1):
        for yy in (y0, y1):
            box(S, xx - 0.35, xx + 0.35, yy - 0.35, yy + 0.35, z0, zt)
    # vitrages éclairés (façade, deux côtés), meneaux
    allumes = {(1, 1, 0): "Konbini_Fenetres", (2, 0, 1): "Konbini_EcransCyan", (2, 2, 1): "Konbini_Fenetres"}
    for e, (za, zb) in enumerate(etages):
        if e == 0:
            continue
        box(TV, x0 + 0.3, x1 - 0.3, y0 + 0.1, y1 - 0.1, za + 0.6, zb, dessous=False)
        for c in range(3):
            for r in range(2):
                p = allumes.get((e, c, r))
                if not p:
                    continue
                xa_, xb_ = x0 + 0.3 + 3.0 * c + 0.1, x0 + 3.0 * (c + 1) - 0.1
                zA, zB = (za + 0.7, za + 3.15) if r == 0 else (za + 3.4, zb - 0.1)
                box(p, xa_, xb_, y0 + 0.02, y0 + 0.09, zA, zB, arriere=False)
                if (e, c, r) == (2, 2, 1):  # store à moitié baissé
                    zs = zB
                    while zs > (zA + zB) / 2:
                        box("Konbini_Tole", xa_, xb_, y0 - 0.02, y0 + 0.01, zs - 0.16, zs - 0.02, arriere=False)
                        zs -= 0.2
        # un carreau allumé sur le côté (Blender −X)
        if e == 1:
            box("Konbini_Fenetres", x0 - 0.1, x0 + 0.05, y0 + 5.0, y0 + 8.2, za + 3.4, zb - 0.2)
        for xx in (x0 + 3.0, x0 + 6.0):
            box(S, xx - 0.1, xx + 0.1, y0 - 0.1, y0 + 0.15, za + 0.6, zb)
        box(S, x0, x1, y0 - 0.1, y0 + 0.15, za + 3.2, za + 3.35)
    # étage bas : panneaux orange et sarcelle (pas de vitre), porte sur la passerelle
    box(O, x0 + 0.3, x0 + 4.6, y0 - 0.05, y0 + 0.3, z0 + 0.6, z0 + 6.0)
    box(SA, x0 + 4.6, x1 - 0.3, y0 - 0.05, y0 + 0.3, z0 + 0.6, z0 + 6.0)
    box(SA, x0 - 0.05, x0 + 0.3, y0 + 0.3, y1 - 0.3, z0 + 0.6, z0 + 6.0)
    box(O, x1 - 0.3, x1 + 0.05, y0 + 0.3, y1 - 0.3, z0 + 0.6, z0 + 6.0)
    box(S, x1 - 0.2, x1 + 0.15, y0 + 2.5, y0 + 5.0, z0 + 0.6, z0 + 5.0)  # porte
    # panneau sarcelle rapporté sur un côté vitré, bandes orange
    box(SA, x0 - 0.25, x0 - 0.05, y0 + 1.0, y0 + 5.0, z0 + 7.0, z0 + 11.0)
    box(O, x0 - 0.3, x0 - 0.05, y0 + 0.5, y1 - 0.5, z0 + 12.6, z0 + 13.2)
    # petits écrans sur la façade de la tour
    box("Konbini_EcransRose", x0 + 0.8, x0 + 2.6, y0 - 0.25, y0 - 0.15, z0 + 1.6, z0 + 3.4)
    box(S, x0 + 0.6, x0 + 2.8, y0 - 0.2, y0 - 0.05, z0 + 1.4, z0 + 3.6)
    box("Konbini_EcransCyan", x1 - 3.0, x1 - 0.8, y0 - 0.25, y0 - 0.15, z0 + 13.4, z0 + 14.8)
    box(S, x1 - 3.2, x1 - 0.6, y0 - 0.2, y0 - 0.05, z0 + 13.2, z0 + 15.0)
    # toit en bâtière, faîtage le long de Y : pans noirs, chevrons jaunes en V sur le pignon avant et bandes sur les pans
    zr0, zr1 = zt + 0.5, zt + 5.0
    xa, xb, xc = x0 - 1.0, x1 + 1.0, (x0 + x1) / 2
    ya, yb = y0 - 1.2, y1 + 1.0
    b = bm(S)
    v = [b.verts.new(q) for q in ((xa, ya, zr0), (xb, ya, zr0), (xc, ya, zr1), (xa, yb, zr0), (xb, yb, zr0), (xc, yb, zr1))]
    _faces(b, v, [(0, 1, 2), (5, 4, 3), (0, 2, 5, 3), (2, 1, 4, 5), (3, 4, 1, 0)])
    # bandes jaunes sur les pans (dans le sens de la pente), une sur deux
    nb = 6
    for s in (-1, 1):
        xe = xa if s < 0 else xb
        for k in range(nb):
            if k % 2:
                continue
            ta, tb = k / nb, (k + 1) / nb
            yA, yB = ya + (yb - ya) * ta, ya + (yb - ya) * tb
            off = Vector((s * 0.06, 0, 0.06))
            pts = [Vector((xe, yA, zr0)) + off, Vector((xe, yB, zr0)) + off, Vector((xc, yB, zr1)) + Vector((0, 0, 0.08)), Vector((xc, yA, zr1)) + Vector((0, 0, 0.08))]
            if s > 0:
                pts = [pts[1], pts[0], pts[3], pts[2]]
            plaque(J, [tuple(p) for p in pts], 0.05, (-s * 0.7, 0, -0.7))
    # chevrons en V sur le pignon avant
    for k in range(3):
        h = 0.9 + k * 1.2
        t = 0.45
        cz = zr0 + h
        w = (zr1 - cz) / (zr1 - zr0) * (xb - xa) / 2
        yv = ya - 0.06
        pts = [(xc - w * 0.85, yv, cz - 0.6), (xc, yv, cz + 0.4), (xc + w * 0.85, yv, cz - 0.6),
               (xc + w * 0.85, yv, cz - 0.6 + t), (xc, yv, cz + 0.4 + t), (xc - w * 0.85, yv, cz - 0.6 + t)]
        plaque(J, pts, 0.05, (0, 1, 0))
    # antenne, mât et crochet de grue
    tube(S, (xc + 2.0, y1 - 1.5, zr0), (xc + 2.0, y1 - 1.5, zr1 + 7.0), 0.15)
    tube(S, (xc - 2.0, y0 + 2.0, zr1 - 1.0), (xc - 2.0, y0 + 2.0, zr1 + 3.5), 0.12)
    box(S, xc - 0.12, xc + 0.12, ya - 0.1, ya + 0.1, zr1, zr1 + 2.5)
    poutre(S, (xc, ya, zr1 + 2.4), (xc, ya - 3.0, zr1 + 2.4), 0.2)
    tube(S, (xc, ya - 2.9, zr1 + 2.4), (xc, ya - 2.9, zr1 + 0.4), 0.04, 4)
    box(J, xc - 0.25, xc + 0.25, ya - 3.15, ya - 2.65, zr1 - 0.2, zr1 + 0.4)
    box("Konbini_Fenetres", xc + 1.85, xc + 2.15, y1 - 1.65, y1 - 1.35, zr1 + 7.0, zr1 + 7.4, dessous=True)  # feu
    # petite enseigne verticale ambre sur le poteau avant gauche de la tour
    box(S, x1 + 0.4, x1 + 0.8, y0 - 1.8, y0 - 0.3, z0 + 6.5, z0 + 12.5)
    box("Konbini_Fenetres", x1 + 0.8, x1 + 0.9, y0 - 1.7, y0 - 0.4, z0 + 6.7, z0 + 12.3)
    return (x0, x1, y0, y1)


def passerelle_et_toit(rnd):
    S, T, O = "Konbini_Structure", "Konbini_Tole", "Konbini_Orange"
    # passerelle entre la tour (porte côté +X) et le conteneur, à hauteur du toit
    box(T, -5.0, -3.0, 2.0, 6.0, TOIT + 0.9, TOIT + 1.1, dessous=True)
    for y in (2.0, 6.0):
        box(S, -5.0, -3.0, y - 0.06, y + 0.06, TOIT + 2.0, TOIT + 2.15)
        for x in (-5.0, -3.0):
            box(S, x - 0.06, x + 0.06, y - 0.06, y + 0.06, TOIT + 1.1, TOIT + 2.15)
    # escalier de secours le long du flanc gauche (Blender +X) : paliers et volées
    xs = HX + 0.2
    for z in (H_RDC + 2.0, H_RDC + 8.0, TOIT + 1.0):
        box(S, xs, xs + 2.4, 3.0, 9.0, z - 0.15, z, dessous=True)
        box(S, xs + 2.3, xs + 2.4, 3.0, 9.0, z, z + 1.1)
    for za, zb, ya, yb in ((H_RDC + 2.0, H_RDC + 8.0, 9.0, 3.0), (H_RDC + 8.0, TOIT + 1.0, 3.0, 9.0)):
        poutre(S, (xs + 1.2, ya, za), (xs + 1.2, yb, zb), 1.8, 0.15)
    # panneaux rapiécés sur les flancs (sarcelle, orange, tôle)
    for (xf, ya, yb, za, zb, p) in ((-HX - 0.1, 3.0, 8.0, 10.0, 14.0, "Konbini_Sarcelle"), (-HX - 0.1, 11.0, 15.0, 15.0, 20.0, O),
                                   (HX + 0.05, 11.0, 16.5, 12.0, 16.0, O), (HX + 0.05, 2.0, 6.5, 2.0, 6.5, T),
                                   (-HX - 0.1, 12.0, 16.0, 2.0, 7.0, T)):
        box(p, xf - 0.05, xf + 0.06, ya, yb, za, zb)
    # citerne au fond du toit, sur pieds
    for x in (6.5, 9.5):
        for y in (12.5, 15.5):
            box(S, x - 0.15, x + 0.15, y - 0.15, y + 0.15, TOIT, TOIT + 3.0)
    tube(T, (8.0, 14.0, TOIT + 3.0), (8.0, 14.0, TOIT + 7.5), 2.2, 8)
    # climatiseurs et bouches sur le toit
    for x, y in ((-2.0, 13.0), (1.5, 13.5)):
        box(S, x - 1.2, x + 1.2, y - 1.0, y + 1.0, TOIT, TOIT + 1.6)
    # antenne parabolique (disque à 6 côtés incliné)
    tube(S, (14.0, 14.0, TOIT), (14.0, 14.0, TOIT + 2.0), 0.1, 4)
    tube("Konbini_Tole", (14.0, 13.6, TOIT + 2.4), (14.0, 13.3, TOIT + 2.6), 1.1, 6)
    # câbles tendus du toit vers la tour et le conteneur (fils fins)
    for a, c in (((-HX, 0.5, TOIT + 1), (-14.0, 0.5, TOIT + 15)), ((HX, 1.0, TOIT), (14.0, -1.5, TOIT + 9.5)), ((-5.0, 9.5, TOIT + 17), (6.0, 6.0, TOIT + 9.0))):
        tube(S, a, c, 0.05, 4)


def construire(graine=17):
    BM.clear()
    rnd = random.Random(graine)
    corps(rnd)
    vitrines(rnd)
    guichet(rnd)
    interieur(rnd)
    bandeau(rnd)
    usure(rnd)
    auvent(rnd)
    conteneur(rnd)
    tour_vitree(rnd)
    passerelle_et_toit(rnd)
    # objets
    c = bpy.data.collections.get(COLL)
    if not c:
        c = bpy.data.collections.new(COLL)
        bpy.context.scene.collection.children.link(c)
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    total = 0
    res = []
    for nom, b in BM.items():
        bmesh.ops.remove_doubles(b, verts=b.verts[:], dist=0.0005)
        me = bpy.data.meshes.new(nom)
        b.to_mesh(me)
        b.free()
        h, em, _, _ = PIECES[nom]
        me.materials.append(materiau(nom, h, em))
        o = bpy.data.objects.new(nom, me)
        c.objects.link(o)
        t = sum(len(p.vertices) - 2 for p in me.polygons)
        total += t
        res.append(o)
        print(f"{nom:24s} {t:5d} triangles")
    print("TOTAL", total, "triangles")
    BM.clear()
    return res


# --- aperçu du kit d'immeubles (étages 1 et 2, corniche), pour les rendus seulement -------------------------

def apercu_kit():
    c = bpy.data.collections.get(COLL_APERCU)
    if not c:
        c = bpy.data.collections.new(COLL_APERCU)
        bpy.context.scene.collection.children.link(c)
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    noms = ["Mur_Etage", "Mur_Corniche", "Details_Etage1", "Details_Etage2", "Details_Etage3", "Details_Etage4"]
    manquants = [n for n in noms if n not in bpy.data.objects]
    if manquants:
        with bpy.data.libraries.load(KIT_BLEND, link=False) as (src, dst):
            dst.objects = [n for n in src.objects if n in manquants]
    src = {n: bpy.data.objects[n] for n in noms}
    plan = [("Details_Etage1", "Details_Etage3", "Details_Etage2"), ("Details_Etage4", "Details_Etage1", "Details_Etage3")]
    for e, variantes in enumerate(plan):
        for k, x in enumerate((12.0, 0.0, -12.0)):
            for n in ("Mur_Etage", variantes[k]):
                o = src[n].copy()
                o.location = (x, 0.0, H_RDC + 6.0 * e)
                c.objects.link(o)
    for x in (12.0, 0.0, -12.0):
        o = src["Mur_Corniche"].copy()
        o.location = (x, 0.0, H_RDC + 12.0)
        c.objects.link(o)
    # fenêtres allumées dans les modules (comme nexus.luau : 3 par étage, blanc bleuté surtout)
    m = materiau("ApercuFenetre", "DCEBFF", 3)
    rnd = random.Random(5)
    for e in range(2):
        for x in (12.0, 0.0, -12.0):
            for bx in (-4, 0, 4):
                if rnd.random() < 0.65:
                    bpy.ops.mesh.primitive_plane_add(size=1, location=(x + bx, 0.34, H_RDC + 6 * e + 3.0), rotation=(math.pi / 2, 0, 0))
                    p = bpy.context.active_object
                    p.scale = (2.2, 2.6, 1)
                    p.data.materials.append(m)
                    for cc in p.users_collection:
                        cc.objects.unlink(p)
                    c.objects.link(p)
    # sources du kit cachées du rendu
    for n in noms:
        src[n].hide_render = True
        src[n].hide_viewport = True
    # repère : le Comptoir (Part de Roblox) en gris métal
    x0, x1, y0, y1, z0, z1 = COMPTOIR
    bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
    p = bpy.context.active_object
    p.scale = (x1 - x0, y1 - y0, z1 - z0)
    p.data.materials.append(materiau("ApercuComptoir", "3B4252", 0))
    for cc in p.users_collection:
        cc.objects.unlink(p)
    c.objects.link(p)
    # ancres (petits repères roses) et sol
    for nom, (pos, lacet) in ANCRES.items():
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.3, location=pos, segments=8, ring_count=4)
        s = bpy.context.active_object
        s.name = "Repere_" + nom
        s.data.materials.append(materiau("ApercuAncre", "FF4FD8", 8))
        for cc in s.users_collection:
            cc.objects.unlink(s)
        c.objects.link(s)
    bpy.ops.mesh.primitive_plane_add(size=160, location=(0, 20, -0.01))
    sol = bpy.context.active_object
    sol.data.materials.append(materiau("ApercuSol", "1C1D23", 0))
    for cc in sol.users_collection:
        cc.objects.unlink(sol)
    c.objects.link(sol)


# --- rendus ------------------------------------------------------------------------------------------------

def rendre(version="v1"):
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
        try:
            sc.render.engine = eng
            break
        except TypeError:
            pass
    if sc.render.engine == "CYCLES":
        sc.cycles.samples = 48
    sc.render.resolution_x, sc.render.resolution_y = 1280, 960
    w = sc.world or bpy.data.worlds.new("Monde")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = _srgb("1A0F3A")
    bg.inputs[1].default_value = 1.2
    for o in [o for o in bpy.data.objects if o.type in ("LIGHT", "CAMERA") and o.name.startswith("KB_")]:
        bpy.data.objects.remove(o, do_unlink=True)
    # le rig R6 du fichier (échelle) et ses lumières restent hors du rendu
    garder = set(bpy.data.collections[COLL].objects) | set(bpy.data.collections[COLL_APERCU].objects)
    for o in bpy.data.objects:
        if o not in garder and not o.name.startswith("KB_"):
            o.hide_render = True

    def lampe(nom, kind, loc, energy, couleur, taille=1.0):
        l = bpy.data.lights.new(nom, kind)
        l.energy = energy
        l.color = _srgb(couleur)[:3]
        if kind == "AREA":
            l.size = taille
        o = bpy.data.objects.new(nom, l)
        o.location = loc
        bpy.context.scene.collection.objects.link(o)
        return o
    lampe("KB_Vitrine", "AREA", (0, 1.0, 5.0), 3000, "DCEBFF", 30).rotation_euler = (math.radians(-90), 0, 0)
    lampe("KB_Interieur", "AREA", (0, 7, 6.3), 6000, "DCEBFF", 30)
    lampe("KB_Bandeau", "AREA", (0, -2.5, 7.5), 1500, "F0A845", 30).rotation_euler = (math.radians(-80), 0, 0)
    lampe("KB_Lune", "SUN", (0, 0, 50), 0.6, "8090FF").rotation_euler = (math.radians(50), 0, math.radians(30))
    lampe("KB_Rose", "POINT", (-14, -12, 14), 3500, "FF4FD8")
    lampe("KB_Rue", "AREA", (0, -6, 0.3), 1500, "DCEBFF", 30).rotation_euler = (math.radians(-90), 0, 0)
    lampe("KB_Cyan", "POINT", (16, -14, 30), 9000, "5CE1FF")
    cam_data = bpy.data.cameras.new("KB_Cam")
    cam = bpy.data.objects.new("KB_Cam", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    sc.camera = cam
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    vues = {
        "face": ((4, -62, 22), (0, 0, 20), 45),
        "trois_quarts": ((-40, -48, 18), (0, 4, 20), 45),
        "trois_quarts_gauche": ((42, -44, 30), (0, 4, 24), 45),
        "rdc_pres": ((-8, -16, 5.5), (2, 0, 5.0), 55),
        "toit": ((30, -30, 48), (0, 4, 30), 45),
    }
    chemins = []
    for nom, (loc, cible, lens) in vues.items():
        cam.location = loc
        d = Vector(cible) - Vector(loc)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        cam_data.lens = lens * 0.6
        sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"konbini_{version}_{nom}.png")
        bpy.ops.render.render(write_still=True)
        chemins.append(sc.render.filepath)
    print("RENDUS", chemins)


# --- export ------------------------------------------------------------------------------------------------

def exporter():
    c = bpy.data.collections[COLL]
    infos = {}
    for o in c.objects:
        bb = [o.matrix_world @ Vector(v) for v in o.bound_box]
        lo = [min(p[k] for p in bb) for k in range(3)]
        hi = [max(p[k] for p in bb) for k in range(3)]
        h, em, mat, tr = PIECES[o.name]
        infos[o.name] = {"centre": [(lo[k] + hi[k]) / 2 for k in range(3)], "taille": [hi[k] - lo[k] for k in range(3)],
                         "triangles": sum(len(p.vertices) - 2 for p in o.data.polygons),
                         "couleur": h, "matiere": mat, "transparence": tr}
    bpy.ops.object.select_all(action="DESELECT")
    for o in c.objects:
        o.select_set(True)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, "konbini.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    ancres = {n: {"position": list(p), "lacet": l} for n, (p, l) in ANCRES.items()}
    with open(os.path.join(DOSSIER_EXPORT, "konbini.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": infos, "ancres": ancres, "total_triangles": sum(i["triangles"] for i in infos.values())}, f, indent=1)
    print("EXPORT", chemin, os.path.getsize(chemin))


if __name__ == "__main__" and "--" in sys.argv:
    args = sys.argv[sys.argv.index("--") + 1:]
    version = next((a.split("=")[1] for a in args if a.startswith("version=")), "v1")
    if "construire" in args:
        construire()
        apercu_kit()
    if "rendre" in args:
        rendre(version)
    if "exporter" in args:
        exporter()
    if "enregistrer" in args:
        bpy.ops.wm.save_as_mainfile(filepath=bpy.data.filepath or os.path.join(
            r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\konbini", "konbini.blend"))
