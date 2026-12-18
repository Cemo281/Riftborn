# Kit d'immeubles du Nexus, style Shibuya la nuit (T2c.30, 2026-12-18).
# A lancer dans Blender (fichier Riftborn-modeles\nexus\kit-shibuya\kit-shibuya.blend, copie du rig R6) :
#   exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn-kit-shibuya\tools\blender_kit_shibuya.py", encoding="utf-8").read())
#   construire_kit()        # modules dans la collection KitShibuya, triangles comptés
#   apercu()                # 3 immeubles assemblés + mannequin R6, de nuit (collection ApercuShibuya)
#   exporter_kit()          # FBX + modules.json
#
# Échelle : 1 unité = 1 stud. Gabarit de T2c.28 : rez-de-chaussée 12, étage 9,5, fenêtre 4 × 5 (allège 3), porte 3 × 7.
# Repère d'un module dans Blender : X = largeur (droite vue de la rue), Y = profondeur (+Y vers l'intérieur),
# Z = hauteur. La façade est le plan Y = 0, tournée vers -Y (Roblox : -Z, côté rue). Origine = pivot :
# en bas, au milieu, devant. Pièces d'angle et tour ronde : pivot au centre de courbure, en bas.
#
# Pas de texture : chaque module est fait de quelques MeshParts, une par rôle (matériau et couleur réglés
# dans Roblox, liste ROLES). Les lumières (Lumiere, LED) sont des pièces à part, en Neon, pour le Bloom.
# Léger : au plus 400 triangles par module, faces cachées (dos, dessous) non modélisées.
import bpy, bmesh, math, json, os
from mathutils import Vector, Matrix

COLL = "KitShibuya"
COLL_APERCU = "ApercuShibuya"
DOSSIER = r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\kit-shibuya"
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\kit-shibuya"
RDC = 12.0
ETAGE = 9.5
MAX_TRI = 400
UP = Vector((0, 0, 1))

# rôle : (couleur, émission dans Blender, matériau Roblox, transparence Roblox, reflectance Roblox)
ROLES = {
    "Corps":   ("E6E4DE", 0.0, "SmoothPlastic", 0.0, 0.0),   # panneaux clairs, blanc cassé
    "Alu":     ("AEB6C4", 0.0, "Metal",         0.0, 0.0),   # meneaux, nez, appuis, couvertines
    "Cadre":   ("2A3040", 0.0, "SmoothPlastic", 0.0, 0.0),   # menuiseries sombres, socles, fonds d'écran
    "Verre":   ("1C3166", 0.0, "Glass",         0.0, 0.25),  # verre bleu nuit (murs-rideaux, allèges vitrées)
    "Vitre":   ("A8D2FF", 0.0, "Glass",         0.6, 0.1),   # vitrines, portes, garde-corps : transparent
    "Lumiere": ("DCEBFF", 2.5, "Neon",          0.0, 0.0),   # fenêtres allumées, fonds de vitrine
    "LED":     ("5CE1FF", 6.0, "Neon",          0.0, 0.0),   # bandes LED d'arête (facultatives)
}


# ---------------------------------------------------------------------------------------------- outils
class Mod:
    def __init__(s, nom, type_, largeur, hauteur, **info):
        s.nom, s.type, s.larg, s.haut = nom, type_, largeur, hauteur
        s.info = info
        s.bm = {}
        s.ancres = {}

    def _b(s, role):
        if role not in s.bm:
            s.bm[role] = bmesh.new()
        return s.bm[role]

    def face(s, role, pts, n, double=False):
        pts = [Vector(p) for p in pts]
        nn = (pts[1] - pts[0]).cross(pts[2] - pts[0])
        if nn.dot(Vector(n)) < 0:
            pts.reverse()
        bm = s._b(role)
        bm.faces.new([bm.verts.new(p) for p in pts])
        if double:
            bm.faces.new([bm.verts.new(p) for p in reversed(pts)])

    def fr(s, role, x0, x1, z0, z1, y=0.0, n=(0, -1, 0), double=False):
        """Rectangle vertical dans le plan Y = y (par défaut tourné vers la rue)."""
        s.face(role, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], n, double)

    def hz(s, role, x0, x1, y0, y1, z, haut=True, double=False):
        s.face(role, [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], (0, 0, 1 if haut else -1), double)

    def box(s, role, x0, x1, y0, y1, z0, z1, faces="vgdh"):
        """Boîte alignée. Faces : v avant (-Y), a arrière (+Y), g gauche (-X), d droite (+X), h haut, b bas."""
        P = lambda x, y, z: (x, y, z)
        if "v" in faces: s.face(role, [P(x0, y0, z0), P(x1, y0, z0), P(x1, y0, z1), P(x0, y0, z1)], (0, -1, 0))
        if "a" in faces: s.face(role, [P(x0, y1, z0), P(x1, y1, z0), P(x1, y1, z1), P(x0, y1, z1)], (0, 1, 0))
        if "g" in faces: s.face(role, [P(x0, y0, z0), P(x0, y1, z0), P(x0, y1, z1), P(x0, y0, z1)], (-1, 0, 0))
        if "d" in faces: s.face(role, [P(x1, y0, z0), P(x1, y1, z0), P(x1, y1, z1), P(x1, y0, z1)], (1, 0, 0))
        if "h" in faces: s.hz(role, x0, x1, y0, y1, z1, True)
        if "b" in faces: s.hz(role, x0, x1, y0, y1, z0, False)

    def obox(s, role, c, u, n, hw, d0, d1, z0, z1, faces="vgd"):
        """Boîte orientée : c = pied sur la façade, u = tangente, n = normale sortante (horizontales)."""
        c, u, n = Vector(c), Vector(u), Vector(n)
        P = lambda a, t, z: c + u * a + n * t + UP * z
        if "v" in faces: s.face(role, [P(-hw, d1, z0), P(hw, d1, z0), P(hw, d1, z1), P(-hw, d1, z1)], n)
        if "a" in faces: s.face(role, [P(-hw, d0, z0), P(hw, d0, z0), P(hw, d0, z1), P(-hw, d0, z1)], -n)
        if "g" in faces: s.face(role, [P(-hw, d0, z0), P(-hw, d1, z0), P(-hw, d1, z1), P(-hw, d0, z1)], -u)
        if "d" in faces: s.face(role, [P(hw, d0, z0), P(hw, d1, z0), P(hw, d1, z1), P(hw, d0, z1)], u)
        if "h" in faces: s.face(role, [P(-hw, d0, z1), P(hw, d0, z1), P(hw, d1, z1), P(-hw, d1, z1)], UP)
        if "b" in faces: s.face(role, [P(-hw, d0, z0), P(hw, d0, z0), P(hw, d1, z0), P(-hw, d1, z0)], -UP)

    def barre(s, role, p0, p1, e):
        """Tige de section carrée e entre p0 et p1 (4 faces)."""
        p0, p1 = Vector(p0), Vector(p1)
        u = (p1 - p0).normalized()
        a = u.cross(Vector((1, 0, 0)))
        if a.length < 0.1:
            a = u.cross(Vector((0, 1, 0)))
        a.normalize()
        b = u.cross(a)
        h = e / 2
        for v in (a, b, -a, -b):
            w = v.cross(u)
            s.face(role, [p0 + v * h - w * h, p0 + v * h + w * h, p1 + v * h + w * h, p1 + v * h - w * h], v)

    def octo(s, role, c, r, axe_u, axe_v, n):
        c, axe_u, axe_v = Vector(c), Vector(axe_u), Vector(axe_v)
        s.face(role, [c + axe_u * r * math.cos(k * math.pi / 4) + axe_v * r * math.sin(k * math.pi / 4) for k in range(8)], n)

    # --- arcs (centre de courbure à l'origine) ---
    def arc(s, role, r, z0, z1, A, dehors=True, garde=None):
        for i in range(len(A) - 1):
            if garde and not garde(i):
                continue
            a, b = A[i], A[i + 1]
            m = (a + b) / 2
            n = Vector((math.cos(m), math.sin(m), 0)) * (1 if dehors else -1)
            s.face(role, [pol(r, a, z0), pol(r, b, z0), pol(r, b, z1), pol(r, a, z1)], n)

    def anneau(s, role, r0, r1, z, A, haut=True):
        for i in range(len(A) - 1):
            a, b = A[i], A[i + 1]
            s.face(role, [pol(r0, a, z), pol(r0, b, z), pol(r1, b, z), pol(r1, a, z)], (0, 0, 1 if haut else -1))

    def secteur(s, role, r, z, A):
        for i in range(len(A) - 1):
            s.face(role, [(0, 0, z), pol(r, A[i], z), pol(r, A[i + 1], z)], (0, 0, 1))

    def montant(s, role, r, a, hw, d0, d1, z0, z1, faces="vgd"):
        n = Vector((math.cos(a), math.sin(a), 0))
        u = Vector((-math.sin(a), math.cos(a), 0))
        s.obox(role, pol(r, a, 0), u, n, hw, d0, d1, z0, z1, faces)

    def ancre(s, nom, centre, taille, normale=(0, -1, 0)):
        s.ancres[nom] = {"centre": list(centre), "taille": list(taille), "normale": list(normale)}


def pol(r, a, z):
    return Vector((r * math.cos(a), r * math.sin(a), z))


def angs(a0, a1, n):
    return [a0 + (a1 - a0) * i / n for i in range(n + 1)]


def motif(chaine, i):
    return chaine[i % len(chaine)] == "L"


# ---------------------------------------------------------------------------------------------- éléments
def nez(m, W, role="Corps", saillie=0.3, h=0.6, led=False):
    """Nez d'étage : bandeau en saillie au niveau du plancher."""
    m.box(role, -W / 2, W / 2, -saillie, 0, 0, h, "vhb")
    if led:
        m.fr("LED", -W / 2, W / 2, 0.12, 0.3, y=-saillie - 0.01)


def joints(m, W, z0, z1):
    """Joints de panneaux aux bords du module (deux modules voisins font un trait de 0,16)."""
    m.fr("Cadre", -W / 2, -W / 2 + 0.08, z0, z1, y=-0.01)
    m.fr("Cadre", W / 2 - 0.08, W / 2, z0, z1, y=-0.01)


def embrasure(m, x0, x1, z0, z1, p, role="Corps", appui=True):
    m.face(role, [(x0, 0, z0), (x0, p, z0), (x0, p, z1), (x0, 0, z1)], (1, 0, 0))
    m.face(role, [(x1, 0, z0), (x1, p, z0), (x1, p, z1), (x1, 0, z1)], (-1, 0, 0))
    if appui:
        m.hz(role, x0, x1, 0, p, z0, True)
    m.hz(role, x0, x1, 0, p, z1, False)


def mur_perce(m, W, x0, x1, z0, z1, zb=0.6, H=ETAGE, role="Corps"):
    """Mur de façade (plan Y = 0) percé d'une ouverture [x0, x1] × [z0, z1]."""
    m.fr(role, -W / 2, x0, zb, H)
    m.fr(role, x1, W / 2, zb, H)
    if z0 > zb:
        m.fr(role, x0, x1, zb, z0)
    if z1 < H:
        m.fr(role, x0, x1, z1, H)


def fenetre(m, x0, x1, z0, z1, p, lum=True, meneaux=(), traverse=None):
    m.fr("Lumiere" if lum else "Verre", x0, x1, z0, z1, y=p)
    for xm in meneaux:
        m.box("Cadre", xm - 0.08, xm + 0.08, p - 0.15, p, z0, z1, "vgd")
    if traverse:
        m.box("Cadre", x0, x1, p - 0.15, p, traverse - 0.08, traverse + 0.08, "vhb")


# ---------------------------------------------------------------------------------------------- étages
def etage_panneau(W):
    m = Mod(f"Etage_Panneau_{W}", "etage", W, ETAGE, style="panneau")
    nez(m, W)
    x0, x1, zs, zh = -2, 2, 3, 8
    mur_perce(m, W, x0, x1, zs, zh)
    embrasure(m, x0, x1, zs, zh, 0.5)
    fenetre(m, x0, x1, zs, zh, 0.5, True, meneaux=(0,), traverse=6.6)
    m.box("Alu", x0 - 0.2, x1 + 0.2, -0.25, 0, zs - 0.15, zs, "vgdhb")           # appui
    m.box("Alu", x0 - 0.3, x1 + 0.3, -0.7, 0, zh + 0.1, zh + 0.3, "vgdhb")       # brise-soleil
    joints(m, W, 0.6, ETAGE)
    m.fr("Cadre", -W / 2, W / 2, 1.7, 1.78, y=-0.01)                               # joint horizontal
    return m


def etage_bandeau(W):
    m = Mod(f"Etage_Bandeau_{W}", "etage", W, ETAGE, style="panneau")
    nez(m, W)
    zs, zh, p = 3, 8, 0.4
    m.fr("Corps", -W / 2, W / 2, 0.6, zs)
    m.fr("Corps", -W / 2, W / 2, zh, ETAGE)
    m.hz("Corps", -W / 2, W / 2, 0, p, zh, False)
    pat = "LLV" if W == 6 else "VLLL"
    n = W // 2
    for i in range(n):
        xa = -W / 2 + i * 2
        m.fr("Lumiere" if motif(pat, i) else "Verre", xa, xa + 2, zs, zh, y=p)
    for i in range(1, n):
        x = -W / 2 + i * 2
        m.box("Alu", x - 0.1, x + 0.1, -0.1, p, zs, zh, "vgd")
    m.box("Alu", -W / 2, -W / 2 + 0.1, -0.1, p, zs, zh, "vd")
    m.box("Alu", W / 2 - 0.1, W / 2, -0.1, p, zs, zh, "vg")
    m.box("Alu", -W / 2, W / 2, -0.3, p, zs - 0.2, zs, "vhb")                     # appui filant
    m.fr("LED", -W / 2, W / 2, zs - 0.17, zs - 0.05, y=-0.31)
    joints(m, W, 0.6, zs)
    return m


def etage_verre(W):
    m = Mod(f"Etage_Verre_{W}", "etage", W, ETAGE, style="verre")
    nez(m, W, "Alu", saillie=0.45, led=True)
    m.fr("Verre", -W / 2, W / 2, 0.6, 1.8)
    pat = "LVL" if W == 6 else "LLVL"
    n = W // 2
    for i in range(n):
        xa = -W / 2 + i * 2
        m.fr("Lumiere" if motif(pat, i) else "Verre", xa, xa + 2, 1.8, ETAGE, y=0.08)
    for i in range(1, n):
        x = -W / 2 + i * 2
        m.box("Alu", x - 0.1, x + 0.1, -0.35, 0.08, 0.6, ETAGE, "vgd")
    m.box("Alu", -W / 2, -W / 2 + 0.1, -0.35, 0.08, 0.6, ETAGE, "vd")
    m.box("Alu", W / 2 - 0.1, W / 2, -0.35, 0.08, 0.6, ETAGE, "vg")
    m.box("Alu", -W / 2, W / 2, -0.15, 0.08, 1.72, 1.88, "vhb")                    # traverse
    return m


def etage_balcon(W):
    m = Mod(f"Etage_Balcon_{W}", "etage", W, ETAGE, style="panneau")
    x0, x1, z0, z1 = -1.5, 1.5, 0.6, 7.6                                          # porte-fenêtre 3 × 7
    mur_perce(m, W, x0, x1, z0, z1)
    embrasure(m, x0, x1, z0, z1, 0.5, appui=False)
    fenetre(m, x0, x1, z0, z1, 0.5, True, meneaux=(0,), traverse=6.2)
    e = W / 2 - 0.4
    m.box("Corps", -e, e, -2.2, 0, 0.2, 0.6, "vgdhb")                              # dalle fine
    m.box("Corps", -W / 2, -e, -0.3, 0, 0, 0.6, "vhb")                             # nez de part et d'autre
    m.box("Corps", e, W / 2, -0.3, 0, 0, 0.6, "vhb")
    m.fr("LED", -e, e, 0.24, 0.4, y=-2.21)
    g = e - 0.1
    m.fr("Vitre", -g, g, 0.6, 3.6, y=-2.05, double=True)                            # garde-corps vitré
    m.face("Vitre", [(-g, -2.05, 0.6), (-g, 0, 0.6), (-g, 0, 3.6), (-g, -2.05, 3.6)], (1, 0, 0), True)
    m.face("Vitre", [(g, -2.05, 0.6), (g, 0, 0.6), (g, 0, 3.6), (g, -2.05, 3.6)], (1, 0, 0), True)
    m.box("Alu", -g - 0.07, g + 0.07, -2.12, -1.98, 3.6, 3.75, "vhb")              # main courante
    m.box("Alu", -g - 0.07, -g + 0.07, -2.12, 0, 3.6, 3.75, "gdh")
    m.box("Alu", g - 0.07, g + 0.07, -2.12, 0, 3.6, 3.75, "gdh")
    joints(m, W, 0.6, ETAGE)
    return m


def etage_clim(W):
    m = etage_panneau(W)
    m.nom = f"Etage_Clim_{W}"
    m.box("Alu", -1.3, 1.3, -1.3, -0.05, 0.9, 2.6, "vgdhb")                        # climatiseur propre
    m.octo("Cadre", (0.5, -1.31, 1.75), 0.62, (1, 0, 0), (0, 0, 1), (0, -1, 0))     # hélice
    for k in range(3):
        z = 1.2 + k * 0.4
        m.fr("Cadre", -1.1, -0.3, z, z + 0.12, y=-1.31)                              # ouïes
    for x in (-0.9, 0.9):
        m.box("Cadre", x - 0.07, x + 0.07, -1.3, 0, 0.75, 0.9, "vgdb")              # équerres
    return m


# ---------------------------------------------------------------------------------------------- rez-de-chaussée
def bandeau_rdc(m, W):
    """Socle, bandeau d'enseigne (cadre SurfaceGui posé par nexus.luau) et LED sous le bandeau."""
    m.box("Cadre", -W / 2, W / 2, -0.25, 0, 0, 0.5, "vh")
    m.box("Corps", -W / 2, W / 2, -0.35, 0, 8.8, RDC, "vhb")
    m.box("LED", -W / 2, W / 2, -0.36, -0.2, 8.8, 8.95, "vb")
    m.fr("Cadre", -W / 2, -W / 2 + 0.08, 8.8, RDC, y=-0.36)
    m.fr("Cadre", W / 2 - 0.08, W / 2, 8.8, RDC, y=-0.36)
    m.ancre("enseigne", (0, -0.37, 10.55), (W - 0.6, 2.3))


def interieur(m, x0, x1, p=3.0, z0=0.5, z1=8.5, rayons=True):
    """Intérieur peu profond vu de la rue : fond lumineux, sol, plafond, murs latéraux, rayons sombres."""
    m.fr("Lumiere", x0, x1, z0, z1, y=p)
    m.hz("Cadre", x0, x1, 0, p, z0, True)
    m.hz("Corps", x0, x1, 0, p, z1, False)
    m.face("Corps", [(x0, 0, z0), (x0, p, z0), (x0, p, z1), (x0, 0, z1)], (1, 0, 0))
    m.face("Corps", [(x1, 0, z0), (x1, p, z0), (x1, p, z1), (x1, 0, z1)], (-1, 0, 0))
    if rayons:
        L = x1 - x0
        k = max(1, int(L // 3))
        for i in range(k):
            xc = x0 + L * (i + 0.5) / k
            m.box("Cadre", xc - L / k * 0.35, xc + L / k * 0.35, p - 0.8, p - 0.1, z0, z0 + 3.4, "vgdh")
            m.box("Alu", xc - L / k * 0.35, xc + L / k * 0.35, p - 0.85, p - 0.1, z0 + 1.6, z0 + 1.7, "vh")


def rdc_vitrine(W):
    m = Mod(f"RDC_Vitrine_{W}", "rdc", W, RDC, style="vitrine")
    bandeau_rdc(m, W)
    m.fr("Vitre", -W / 2, W / 2, 0.5, 8.5)
    for i in range(1, W // 2):
        x = -W / 2 + i * 2
        m.box("Alu", x - 0.1, x + 0.1, -0.2, 0, 0.5, 8.5, "vgd")
    m.box("Alu", -W / 2, -W / 2 + 0.1, -0.2, 0, 0.5, 8.5, "vd")
    m.box("Alu", W / 2 - 0.1, W / 2, -0.2, 0, 0.5, 8.5, "vg")
    m.box("Alu", -W / 2, W / 2, -0.2, 0, 8.5, 8.8, "vb")
    m.box("Alu", -W / 2, W / 2, -0.2, 0, 2.5, 2.62, "vhb")                         # traverse basse
    interieur(m, -W / 2, W / 2)
    return m


def rdc_porte(W, double=False):
    nom = f"RDC_Double_{W}" if double else f"RDC_Porte_{W}"
    m = Mod(nom, "rdc", W, RDC, style="porte")
    bandeau_rdc(m, W)
    lp = 6 if double else 3
    x0, x1 = -lp / 2, lp / 2
    m.fr("Corps", -W / 2, x0 - 0.1, 0.5, 8.8)
    m.fr("Corps", x1 + 0.1, W / 2, 0.5, 8.8)
    m.box("Alu", x0 - 0.1, x0, -0.15, 0.4, 0.5, 8.8, "vgd")                       # dormants
    m.box("Alu", x1, x1 + 0.1, -0.15, 0.4, 0.5, 8.8, "vgd")
    m.box("Alu", x0, x1, -0.15, 0.4, 7.5, 7.65, "vhb")                             # linteau de porte (7)
    m.fr("Vitre", x0, x1, 0.5, 7.5, y=0.4)
    m.fr("Vitre", x0, x1, 7.65, 8.8, y=0.2)
    if double:
        m.box("Alu", -0.06, 0.06, 0.25, 0.4, 0.5, 7.5, "vgd")
        poignees = (-0.35, 0.35)
    else:
        poignees = (1.1,)
    for xp in poignees:
        m.box("Alu", xp - 0.05, xp + 0.05, 0.2, 0.4, 2.6, 4.6, "vgd")
    for i, x in enumerate((-W / 2 + 0.6, W / 2 - 0.6)):
        if abs(x) > lp / 2 + 0.6:
            m.fr("Cadre", x - 0.25, x + 0.25, 3.5, 5.5, y=-0.01)                    # plaque d'interphone
    interieur(m, x0, x1, p=3.0, z0=0.5, z1=8.8, rayons=False)
    m.ancre("porte", (0, 0.4, 0.5 + 3.5), (lp, 7))
    return m


def marquise(W):
    """Marquise de verre fine, dessous à 9 (gabarit) ; posée avec le même CFrame que le rez-de-chaussée."""
    m = Mod(f"Marquise_{W}", "accessoire", W, 12.0, pose="même CFrame que le module de rez-de-chaussée")
    e = W / 2 - 0.2
    m.hz("Vitre", -e, e, -3.2, 0, 9.15, True)
    m.hz("Vitre", -e, e, -3.2, 0, 9.15, False)
    m.box("Alu", -e, e, -3.35, -3.2, 9.0, 9.22, "vhb")
    m.box("Alu", -e - 0.12, -e, -3.35, 0, 9.0, 9.22, "gdhb")
    m.box("Alu", e, e + 0.12, -3.35, 0, 9.0, 9.22, "gdhb")
    m.hz("LED", -e, e, -3.35, -3.22, 8.99, False)
    for x in (-e + 0.6, e - 0.6):
        m.barre("Cadre", (x, -0.05, 11.8), (x, -3.25, 9.22), 0.1)
    return m


# ---------------------------------------------------------------------------------------------- couronnements
def acrotere(W):
    m = Mod(f"Acrotere_{W}", "couronnement", W, 2.05)
    m.box("Corps", -W / 2, W / 2, -0.3, 0.3, 0, 1.8, "va")
    m.box("Alu", -W / 2, W / 2, -0.45, 0.45, 1.8, 2.05, "vahb")
    m.fr("LED", -W / 2, W / 2, 1.86, 2.0, y=-0.46)
    joints(m, W, 0, 1.8)
    return m


def terrasse(W):
    m = Mod(f"Terrasse_{W}", "couronnement", W, 2.25, retrait=3.0,
            pose="au niveau du toit d'un étage ; les étages au-dessus reculent de 3 (Y + 3)")
    m.box("Corps", -W / 2, W / 2, -0.45, 3.0, 0, 0.6, "vhb")
    m.fr("LED", -W / 2, W / 2, 0.15, 0.35, y=-0.46)
    m.fr("Vitre", -W / 2, W / 2, 0.6, 2.1, y=-0.25, double=True)
    m.box("Alu", -W / 2, W / 2, -0.35, -0.15, 2.1, 2.25, "vahb")
    return m


def ecran_cadre(W, H=19.0):
    m = Mod(f"Ecran_Cadre_{W}x{int(H)}", "ecran", W, H, remplace="2 étages de la même largeur")
    m.fr("Cadre", -W / 2, W / 2, 0, H)
    f = 0.6
    m.box("Alu", -W / 2, -W / 2 + f, -0.8, 0, 0, H, "vgd")
    m.box("Alu", W / 2 - f, W / 2, -0.8, 0, 0, H, "vgd")
    m.box("Alu", -W / 2 + f, W / 2 - f, -0.8, 0, H - f, H, "vhb")
    m.box("Alu", -W / 2 + f, W / 2 - f, -0.8, 0, 0, f, "vhb")
    led = 0.14
    m.fr("LED", -W / 2 + f - led, -W / 2 + f, f, H - f, y=-0.81)
    m.fr("LED", W / 2 - f, W / 2 - f + led, f, H - f, y=-0.81)
    m.fr("LED", -W / 2 + f, W / 2 - f, H - f, H - f + led, y=-0.81)
    m.fr("LED", -W / 2 + f, W / 2 - f, f - led, f, y=-0.81)
    for x in (-W / 2 + 1.5, W / 2 - 1.5):
        m.box("Cadre", x - 0.2, x + 0.2, -1.2, 0, H - 0.2, H + 0.6, "vgdh")         # attaches
    m.ancre("ecran", (0, -0.03, H / 2), (W - 2 * f, H - 2 * f))
    return m


def toit_enseigne(W=12):
    m = Mod(f"Toit_Enseigne_{W}", "couronnement", W, 8.0, pose="sur le toit, à l'aplomb de la façade (Z = toit)")
    for x in (-W / 2 + 1, 0, W / 2 - 1):
        for y in (1.2, 2.6):
            m.box("Cadre", x - 0.15, x + 0.15, y - 0.15, y + 0.15, 0, 3, "vgdah")
        m.barre("Cadre", (x, 1.2, 0.2), (x, 2.6, 2.9), 0.12)
    m.box("Cadre", -W / 2, W / 2, 1.0, 1.6, 3, 8, "vgdahb")
    l = 0.15
    m.fr("LED", -W / 2, W / 2, 7.85, 8.0, y=0.99)
    m.fr("LED", -W / 2, W / 2, 3.0, 3.15, y=0.99)
    m.fr("LED", -W / 2, -W / 2 + l, 3.15, 7.85, y=0.99)
    m.fr("LED", W / 2 - l, W / 2, 3.15, 7.85, y=0.99)
    m.ancre("enseigne", (0, 0.98, 5.5), (W - 0.6, 4.4))
    return m


def toit_ecran(W=16):
    m = Mod(f"Toit_Ecran_{W}", "couronnement", W, 11.5, pose="sur le toit, à l'aplomb de la façade (Z = toit)")
    for x in (-W / 2 + 1.5, 0, W / 2 - 1.5):
        m.box("Cadre", x - 0.2, x + 0.2, 2.8, 3.2, 0, 2.5, "vgdah")
        m.barre("Cadre", (x, 4.6, 0.1), (x, 3.0, 2.4), 0.14)
    m.box("Cadre", -W / 2, W / 2, 2.0, 2.8, 2.5, 11.5, "vgdahb")
    f = 0.4
    m.box("Alu", -W / 2, W / 2, 1.7, 2.0, 11.5 - f, 11.5, "vhb")
    m.box("Alu", -W / 2, W / 2, 1.7, 2.0, 2.5, 2.5 + f, "vhb")
    m.box("Alu", -W / 2, -W / 2 + f, 1.7, 2.0, 2.5 + f, 11.5 - f, "vg")
    m.box("Alu", W / 2 - f, W / 2, 1.7, 2.0, 2.5 + f, 11.5 - f, "vd")
    m.box("Alu", -W / 2, W / 2, 0.8, 2.0, 2.0, 2.15, "vhb")                          # passerelle
    m.fr("LED", -W / 2, W / 2, 11.5, 11.65, y=1.69)
    m.ancre("ecran", (0, 1.69, 7.0), (W - 2 * f, 9 - 2 * f))
    return m


def toit_edicule():
    m = Mod("Toit_Edicule", "couronnement", 10, 10.4, pose="sur le toit (Z = toit), en retrait de 3 derrière la façade")
    m.box("Corps", -5, 5, 3, 9, 0, 4.5, "vgdah")
    m.box("Alu", -5.1, 5.1, 2.9, 9.1, 4.5, 4.7, "vgdah")
    for i in range(5):
        z = 1.2 + i * 0.55
        m.fr("Cadre", 0.5, 4.5, z, z + 0.25, y=2.99)                                 # grille d'aération
    m.fr("Cadre", -4, -2.2, 0, 3.8, y=2.99)                                           # porte technique
    for x0 in (-4.2, 0.6):
        m.box("Alu", x0, x0 + 3, 4.0, 7.5, 4.7, 6.0, "vgdah")
        m.octo("Cadre", (x0 + 1.5, 5.75, 6.01), 1.2, (1, 0, 0), (0, 1, 0), (0, 0, 1))
    m.box("Alu", 3.8, 4.0, 8.0, 8.2, 4.7, 10.0, "vgdah")
    m.box("LED", 3.72, 4.08, 7.92, 8.28, 10.0, 10.4, "vgdah")
    return m


# ---------------------------------------------------------------------------------------------- angles arrondis
SEG = {6: 4, 9: 6, 12: 8}
QUART = (-math.pi / 2, 0.0)   # de (0, -r) (façade avant) à (r, 0) (façade de droite, tournée vers +X)


def angle_rdc(r):
    A = angs(*QUART, SEG[r])
    m = Mod(f"Angle_R{r}_RDC", "angle", r, RDC, rayon=r)
    m.arc("Cadre", r + 0.25, 0, 0.5, A)
    m.anneau("Cadre", r, r + 0.25, 0.5, A)
    m.arc("Vitre", r, 0.5, 8.5, A)
    for a in A:
        m.montant("Alu", r, a, 0.1, 0, 0.2, 0.5, 8.5)
    m.arc("Alu", r + 0.2, 8.5, 8.8, A)
    m.arc("Corps", r + 0.35, 8.8, RDC, A)
    m.anneau("Corps", r, r + 0.35, 8.8, A, haut=False)
    m.anneau("Corps", r, r + 0.35, RDC, A)
    m.arc("LED", r + 0.36, 8.8, 8.95, A)
    m.anneau("LED", r + 0.2, r + 0.36, 8.79, A, haut=False)
    m.arc("Lumiere", r - 3, 0.5, 8.5, A)
    m.anneau("Cadre", r - 3, r, 0.5, A)
    m.anneau("Corps", r - 3, r, 8.5, A, haut=False)
    return m


def angle_verre(r):
    A = angs(*QUART, SEG[r])
    m = Mod(f"Angle_R{r}_Verre", "angle", r, ETAGE, rayon=r, style="verre")
    m.arc("Alu", r + 0.45, 0, 0.6, A)
    m.anneau("Alu", r, r + 0.45, 0.6, A)
    m.anneau("Alu", r, r + 0.45, 0, A, haut=False)
    m.arc("LED", r + 0.46, 0.12, 0.3, A)
    m.arc("Verre", r, 0.6, 1.8, A)
    m.arc("Lumiere", r - 0.08, 1.8, ETAGE, A, garde=lambda i: i % 3 != 2)
    m.arc("Verre", r - 0.08, 1.8, ETAGE, A, garde=lambda i: i % 3 == 2)
    for a in A:
        m.montant("Alu", r, a, 0.1, -0.08, 0.35, 0.6, ETAGE)
    m.arc("Alu", r + 0.15, 1.72, 1.88, A)
    return m


def angle_bandeau(r):
    A = angs(*QUART, SEG[r])
    m = Mod(f"Angle_R{r}_Bandeau", "angle", r, ETAGE, rayon=r, style="panneau")
    m.arc("Corps", r + 0.3, 0, 0.6, A)
    m.anneau("Corps", r, r + 0.3, 0, A, haut=False)
    m.anneau("Corps", r, r + 0.3, 0.6, A)
    m.arc("Corps", r, 0.6, 3, A)
    m.arc("Corps", r, 8, ETAGE, A)
    m.anneau("Corps", r - 0.4, r, 8, A, haut=False)
    m.arc("Lumiere", r - 0.4, 3, 8, A, garde=lambda i: i % 4 != 3)
    m.arc("Verre", r - 0.4, 3, 8, A, garde=lambda i: i % 4 == 3)
    m.arc("Alu", r + 0.3, 2.8, 3, A)
    m.anneau("Alu", r - 0.4, r + 0.3, 3, A)
    m.arc("LED", r + 0.31, 2.83, 2.95, A)
    for a in A[1:-1]:
        m.montant("Alu", r - 0.4, a, 0.1, 0, 0.5, 3, 8)
    return m


def angle_acrotere(r):
    A = angs(*QUART, SEG[r])
    m = Mod(f"Angle_R{r}_Acrotere", "angle", r, 2.05, rayon=r)
    m.arc("Corps", r + 0.3, 0, 1.8, A)
    m.arc("Corps", r - 0.3, 0, 1.8, A, dehors=False)
    m.arc("Alu", r + 0.45, 1.8, 2.05, A)
    m.anneau("Alu", r - 0.45, r + 0.45, 2.05, A)
    m.anneau("Alu", r + 0.3, r + 0.45, 1.8, A, haut=False)
    m.arc("LED", r + 0.46, 1.86, 2.0, A)
    m.secteur("Cadre", r - 0.3, 0.02, A)                                            # toit du quart de cercle
    return m


# ---------------------------------------------------------------------------------------------- tour ronde
TOUR_R = 10
TOUR_N = 16


def tour_rdc():
    r = TOUR_R
    A = angs(0, 2 * math.pi, TOUR_N)
    m = Mod("Tour_RDC", "tour", 2 * r, RDC, rayon=r)
    m.arc("Cadre", r + 0.25, 0, 0.5, A)
    m.arc("Vitre", r, 0.5, 8.5, A)
    for a in A[:-1:2]:
        m.montant("Alu", r, a, 0.1, 0, 0.2, 0.5, 8.5)
    m.arc("Alu", r + 0.2, 8.5, 8.8, A)
    m.arc("Corps", r + 0.35, 8.8, RDC, A)
    m.anneau("Corps", r, r + 0.35, 8.8, A, haut=False)
    m.anneau("Corps", r, r + 0.35, RDC, A)
    m.arc("LED", r + 0.36, 8.8, 8.95, A)
    m.anneau("LED", r + 0.2, r + 0.36, 8.79, A, haut=False)
    m.arc("Lumiere", r - 3, 0.5, 8.5, A)
    return m


def tour_etage():
    r = TOUR_R
    A = angs(0, 2 * math.pi, TOUR_N)
    m = Mod("Tour_Etage", "tour", 2 * r, ETAGE, rayon=r, style="verre")
    m.arc("Alu", r + 0.45, 0, 0.6, A)
    m.anneau("Alu", r, r + 0.45, 0, A, haut=False)
    m.arc("LED", r + 0.46, 0.12, 0.3, A)
    m.arc("Verre", r, 0.6, 2.6, A)                                                   # allège vitrée sombre, large
    m.arc("Lumiere", r - 0.08, 2.6, ETAGE, A, garde=lambda i: i % 8 != 5)
    m.arc("Verre", r - 0.08, 2.6, ETAGE, A, garde=lambda i: i % 8 == 5)
    for a in A[:-1]:
        m.montant("Alu", r, a, 0.1, -0.08, 0.35, 0.6, ETAGE)
    m.arc("Alu", r + 0.15, 2.52, 2.68, A)
    for a in A[:-1:4]:
        m.montant("LED", r + 0.35, a, 0.06, 0, 0.1, 0.6, ETAGE)                      # filets LED verticaux
    return m


def tour_couronne():
    r = TOUR_R
    A = angs(0, 2 * math.pi, TOUR_N)
    m = Mod("Tour_Couronne", "tour", 2 * r, 12.0, rayon=r)
    m.arc("Corps", r + 0.3, 0, 1.8, A)
    m.arc("Corps", r - 0.3, 0, 1.8, A, dehors=False)
    m.anneau("Alu", r - 0.45, r + 0.45, 2.05, A)
    m.arc("Alu", r + 0.45, 1.8, 2.05, A)
    m.arc("LED", r + 0.46, 1.86, 2.0, A)
    for a in A[:-1]:
        m.montant("Alu", r - 0.9, a, 0.15, 0, 0.6, 2.05, 9.5)                       # lames de la couronne
    m.arc("Alu", r - 0.3, 9.5, 10.2, A)
    m.arc("LED", r - 0.29, 9.6, 9.8, A)
    m.secteur("Cadre", r - 0.3, 0.02, A)
    m.box("Alu", -0.25, 0.25, -0.25, 0.25, 0, 11.4, "vgdah")                        # mât
    m.box("LED", -0.4, 0.4, -0.4, 0.4, 11.4, 12.0, "vgdah")
    return m


# ---------------------------------------------------------------------------------------------- kit
def liste_modules():
    mods = []
    for W in (6, 8):
        mods += [etage_panneau(W), etage_bandeau(W), etage_verre(W), etage_balcon(W), etage_clim(W),
                 rdc_vitrine(W), marquise(W), acrotere(W), terrasse(W)]
    mods += [rdc_porte(6), rdc_porte(8, double=True)]
    mods += [ecran_cadre(8), ecran_cadre(12), ecran_cadre(18)]
    mods += [toit_enseigne(12), toit_ecran(16), toit_edicule()]
    for r in (6, 9, 12):
        mods += [angle_rdc(r), angle_verre(r), angle_bandeau(r), angle_acrotere(r)]
    mods += [tour_rdc(), tour_etage(), tour_couronne()]
    return mods


def _srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (1.0,)


def materiau(role):
    nom = "KS_" + role
    hexa, em, rb, tr, refl = ROLES[role]
    m = bpy.data.materials.get(nom) or bpy.data.materials.new(nom)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    b.inputs["Base Color"].default_value = _srgb(hexa)
    b.inputs["Roughness"].default_value = 0.08 if rb == "Glass" else (0.3 if rb == "Metal" else 0.5)
    if rb == "Metal":
        b.inputs["Metallic"].default_value = 0.7
    if em:
        b.inputs["Emission Color"].default_value = _srgb(hexa)
        b.inputs["Emission Strength"].default_value = em
    if tr:
        b.inputs["Alpha"].default_value = 0.25          # aperçu : laisse voir l'intérieur (Roblox : transparence de ROLES)
        b.inputs["Roughness"].default_value = 0.0
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            pass
    nt.links.new(b.outputs["BSDF"], out.inputs["Surface"])
    m.diffuse_color = _srgb(hexa)
    return m


def collection(nom):
    c = bpy.data.collections.get(nom)
    if not c:
        c = bpy.data.collections.new(nom)
        bpy.context.scene.collection.children.link(c)
    return c


def vider(nom):
    c = bpy.data.collections.get(nom)
    if c:
        for o in list(c.objects):
            me = o.data
            bpy.data.objects.remove(o, do_unlink=True)
            if isinstance(me, bpy.types.Mesh) and me.users == 0:
                bpy.data.meshes.remove(me)


def tri(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


KIT = {}   # nom du module -> {"mod": Mod, "slot": Vector, "objets": {role: objet}}


def construire_kit():
    vider(COLL)
    c = collection(COLL)
    KIT.clear()
    x, y, rang = 0.0, 0.0, 0
    erreurs = []
    for m in liste_modules():
        larg = max(m.larg, 2 * m.info.get("rayon", 0)) + 6
        if x + larg > 260:
            x, y = 0.0, y + 40
        slot = Vector((x + larg / 2, y, 0))
        x += larg
        objs = {}
        total = 0
        for role, bm in m.bm.items():
            me = bpy.data.meshes.new(f"{m.nom}__{role}")
            bm.to_mesh(me)
            bm.free()
            o = bpy.data.objects.new(f"{m.nom}__{role}", me)
            me.materials.append(materiau(role))
            o.location = slot
            c.objects.link(o)
            objs[role] = o
            total += tri(me)
        m.bm = {}
        KIT[m.nom] = {"mod": m, "slot": slot, "objets": objs, "triangles": total}
        if total > MAX_TRI:
            erreurs.append((m.nom, total))
    for nom, k in KIT.items():
        print(f"{nom:24s} {k['triangles']:4d} triangles  {sorted(k['objets'])}")
    print("modules", len(KIT), "triangles en tout", sum(k["triangles"] for k in KIT.values()))
    if erreurs:
        print("TROP DE TRIANGLES :", erreurs)
    return erreurs


# ---------------------------------------------------------------------------------------------- aperçu
def placer(nom, x, y, rot_deg=0.0, z=0.0):
    c = collection(COLL_APERCU)
    k = KIT[nom]
    M = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rot_deg), 4, "Z")
    for role, o in k["objets"].items():
        cp = o.copy()
        cp.name = f"AP_{nom}__{role}"
        cp.matrix_world = M
        c.objects.link(cp)
    return M


def bloc(nom, x0, x1, y0, y1, z0, z1, hexa="14182A"):
    c = collection(COLL_APERCU)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co.x = x0 + (v.co.x + 0.5) * (x1 - x0)
        v.co.y = y0 + (v.co.y + 0.5) * (y1 - y0)
        v.co.z = z0 + (v.co.z + 0.5) * (z1 - z0)
    me = bpy.data.meshes.new(nom)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(nom, me)
    mat = bpy.data.materials.get("AP_" + hexa) or bpy.data.materials.new("AP_" + hexa)
    mat.use_nodes = True
    p = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = _srgb(hexa)
    me.materials.append(mat)
    c.objects.link(o)
    return o


def ecran_apercu(nom, centre, taille, rot_deg, couleurs):
    """Écran d'aperçu (dans Roblox, c'est un SurfaceGui posé par nexus.luau) : dégradé émissif."""
    c = collection(COLL_APERCU)
    me = bpy.data.meshes.new(nom)
    w, h = taille
    me.from_pydata([(-w / 2, 0, -h / 2), (w / 2, 0, -h / 2), (w / 2, 0, h / 2), (-w / 2, 0, h / 2)], [], [(0, 1, 2, 3)])
    me.uv_layers.new()
    for i, uv in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        me.uv_layers[0].data[i].uv = uv
    o = bpy.data.objects.new(nom, me)
    o.matrix_world = Matrix.Translation(centre) @ Matrix.Rotation(math.radians(rot_deg), 4, "Z")
    mat = bpy.data.materials.new("AP_" + nom)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 3.0
    tex = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = _srgb(couleurs[0])
    ramp.color_ramp.elements[1].color = _srgb(couleurs[1])
    nt.links.new(tex.outputs["UV"], sep.inputs[0])
    nt.links.new(sep.outputs["Y"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    me.materials.append(mat)
    c.objects.link(o)
    return o


def ancre_monde(nom_mod, ancre, M):
    a = KIT[nom_mod]["mod"].ancres[ancre]
    return M @ Vector(a["centre"]), a["taille"]


def apercu():
    """3 immeubles le long d'une rue (façades au nord, sur Y = 8) et le mannequin R6 sur le trottoir."""
    vider(COLL_APERCU)
    Y = 8.0
    # --- Immeuble 1 : panneaux clairs à bandeaux, 24 de large, 5 étages, enseigne de toit
    x0 = -34.0
    rdc = ["RDC_Vitrine_6", "RDC_Porte_6", "RDC_Vitrine_6", "RDC_Vitrine_6"]
    etages = [["Etage_Bandeau_6"] * 4,
              ["Etage_Panneau_6", "Etage_Clim_6", "Etage_Panneau_6", "Etage_Balcon_6"],
              ["Etage_Balcon_6", "Etage_Panneau_6", "Etage_Clim_6", "Etage_Panneau_6"],
              ["Etage_Bandeau_6"] * 4,
              ["Etage_Panneau_6", "Etage_Panneau_6", "Etage_Balcon_6", "Etage_Clim_6"]]
    ens1 = []
    for i, nom in enumerate(rdc):
        M = placer(nom, x0 + 3 + 6 * i, Y, 0)
        ens1.append(M)
    placer("Marquise_6", x0 + 9, Y, 0)
    for e, rang in enumerate(etages):
        for i, nom in enumerate(rang):
            placer(nom, x0 + 3 + 6 * i, Y, 0, RDC + e * ETAGE)
    ztoit1 = RDC + len(etages) * ETAGE
    for i in range(4):
        placer("Acrotere_6", x0 + 3 + 6 * i, Y, 0, ztoit1)
    Mt = placer("Toit_Enseigne_12", x0 + 12, Y, 0, ztoit1)
    bloc("AP_Coeur1", x0 + 0.05, x0 + 23.95, Y + 0.6, Y + 20, 0, ztoit1, "CFCBC4")
    # --- Immeuble 2 : mur-rideau bleu nuit, angle arrondi R9, écran sur 2 étages, terrasse en retrait
    r = 9
    cx = 10.0                               # fin de la façade avant = début de l'arc
    cy = Y + r
    avant = ["RDC_Vitrine_8", "RDC_Porte_6", "RDC_Vitrine_6"]
    xs = cx - 20
    s = xs
    for nom in avant:
        w = KIT[nom]["mod"].larg
        placer(nom, s + w / 2, Y, 0)
        s += w
    placer("Angle_R9_RDC", cx, cy, 0)
    cote = ["RDC_Vitrine_6", "RDC_Vitrine_8"]
    t = 0.0
    for nom in cote:
        w = KIT[nom]["mod"].larg
        placer(nom, cx + r, cy + t + w / 2, 90)
        t += w
    n_et = 6
    for e in range(n_et):
        z = RDC + e * ETAGE
        rang = ["Etage_Verre_8", "Etage_Verre_6", "Etage_Verre_6"]
        s = xs
        for i, nom in enumerate(rang):
            w = KIT[nom]["mod"].larg
            if not (e in (1, 2) and i in (1, 2)):
                placer(nom, s + w / 2, Y, 0, z)
            s += w
        placer("Angle_R9_Verre", cx, cy, 0, z)
        t = 0.0
        for nom in ["Etage_Verre_6", "Etage_Verre_8"]:
            w = KIT[nom]["mod"].larg
            placer(nom, cx + r, cy + t + w / 2, 90, z)
            t += w
    Me = placer("Ecran_Cadre_12x19", xs + 14, Y, 0, RDC + ETAGE)          # remplace 2 × Etage_Verre_6 sur 2 étages
    ztoit2 = RDC + n_et * ETAGE
    s = xs
    for nom in ["Acrotere_8", "Acrotere_6", "Acrotere_6"]:
        w = KIT[nom]["mod"].larg
        placer(nom, s + w / 2, Y, 0, ztoit2)
        s += w
    placer("Angle_R9_Acrotere", cx, cy, 0, ztoit2)
    t = 0.0
    for nom in ["Acrotere_6", "Acrotere_8"]:
        w = KIT[nom]["mod"].larg
        placer(nom, cx + r, cy + t + w / 2, 90, ztoit2)
        t += w
    Mte = placer("Toit_Ecran_16", xs + 10, Y, 0, ztoit2)
    placer("Toit_Edicule", cx - 6, Y + 6, 0, ztoit2)
    bloc("AP_Coeur2a", xs + 0.05, cx, Y + 0.6, Y + 26, 0, ztoit2)
    bloc("AP_Coeur2b", cx, cx + r - 0.6, cy, Y + 26, 0, ztoit2)
    # --- Tour ronde repère, en arrière
    tx, ty = 44.0, 62.0
    placer("Tour_RDC", tx, ty, 0)
    n_t = 10
    for e in range(n_t):
        placer("Tour_Etage", tx, ty, (e * 7 % 16) * 22.5, RDC + e * ETAGE)   # tourner d'un multiple de 22,5° varie les fenêtres
    placer("Tour_Couronne", tx, ty, 0, RDC + n_t * ETAGE)
    # --- écrans d'aperçu
    c1, t1 = ancre_monde("Ecran_Cadre_12x19", "ecran", Me)
    ecran_apercu("AP_Ecran1", c1 + Vector((0, -0.02, 0)), t1, 0, ("FF4FD8", "2E8BFF"))
    c2, t2 = ancre_monde("Toit_Ecran_16", "ecran", Mte)
    ecran_apercu("AP_Ecran2", c2 + Vector((0, -0.02, 0)), t2, 0, ("5CE1FF", "8A3FFF"))
    c3, t3 = ancre_monde("Toit_Enseigne_12", "enseigne", Mt)
    ecran_apercu("AP_Enseigne1", c3 + Vector((0, -0.02, 0)), t3, 0, ("FF2E9A", "FF4FD8"))
    for i, M in enumerate(ens1):
        cc, tt = ancre_monde("RDC_Vitrine_6", "enseigne", M)
        ecran_apercu(f"AP_EnseigneRdc{i}", cc + Vector((0, -0.02, 0)), tt, 0,
                     [("2E8BFF", "5CE1FF"), ("FF4FD8", "FF2E9A"), ("E8A05A", "FF4FD8"), ("5CE1FF", "8A3FFF")][i])
    # --- sol : chaussée mouillée et trottoir
    bloc("AP_Chaussee", -80, 120, -40, Y - 8, -0.3, 0, "15161D")
    bloc("AP_Trottoir", -80, 120, Y - 8, 120, -0.3, 0.25, "6E7380")
    sol = bpy.data.materials.get("AP_15161D")
    p = next(n for n in sol.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Roughness"].default_value = 0.08
    print("aperçu posé")


def scene_nuit(vue=1):
    """Nuit bleue (aperçu seulement) : ciel sombre, lumières de rue cyan et rose, caméra, mannequin R6 orange."""
    sc = bpy.context.scene
    for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = e
            break
        except TypeError:
            pass
    try:
        sc.eevee.use_raytracing = True
    except Exception:
        pass
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    try:
        sc.view_settings.view_transform = "Standard"   # garde la teinte des néons (AgX les blanchit)
    except TypeError:
        pass
    w = sc.world or bpy.data.worlds.new("Nuit")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.010, 0.012, 0.035, 1)
    c = collection("ApercuScene")

    def obj(nom, data):
        o = bpy.data.objects.get(nom)
        if not o:
            o = bpy.data.objects.new(nom, data)
            c.objects.link(o)
        return o

    for nom, loc, col, p in (("AP_LumCyan", (-20, -30, 8), (0.35, 0.8, 1), 35000),
                             ("AP_LumRose", (40, -25, 4), (1, 0.35, 0.85), 15000)):
        o = obj(nom, bpy.data.lights.new(nom, "AREA"))
        o.data.size, o.data.energy, o.data.color = 30, p, col
        o.location = loc
        o.rotation_euler = (Vector((0, 20, 15)) - o.location).to_track_quat("-Z", "Y").to_euler()
    o = obj("AP_LumLune", bpy.data.lights.new("AP_LumLune", "SUN"))
    o.data.energy, o.data.color = 0.25, (0.5, 0.6, 1)
    o.rotation_euler = (math.radians(50), 0, math.radians(30))
    cam = obj("AP_Camera", bpy.data.cameras.new("AP_Camera"))
    vues = {1: ((80, -95, 12), (8, 30, 42), 30),       # rue, depuis la droite : angle arrondi et tour
            2: ((-30, -14, 4.5), (-22, 8, 8), 24),      # à hauteur d'homme : rez-de-chaussée et mannequin
            3: ((100, -25, 55), (28, 45, 85), 28)}      # haut : angle arrondi, couronnements, tour
    loc, cible, lens = vues[vue]
    cam.location = loc
    cam.data.lens = lens
    cam.rotation_euler = (Vector(cible) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    arm = bpy.data.objects.get("__PrimaryArmature")
    if arm:
        arm.location, arm.rotation_euler = (-23.5, 3.0, 0.25), (0, 0, math.pi)
    mat = bpy.data.materials.get("AP_Mannequin") or bpy.data.materials.new("AP_Mannequin")
    mat.use_nodes = True
    p = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = (1, 0.35, 0.05, 1)
    p.inputs["Emission Color"].default_value = (1, 0.35, 0.05, 1)
    p.inputs["Emission Strength"].default_value = 0.6
    for n in ("Head_MBlocky", "Left Arm_MBlocky", "Left Leg_MBlocky", "Right Arm_MBlocky", "Right Leg_MBlocky", "Torso_MBlocky"):
        o = bpy.data.objects.get(n)
        if o:
            for s in o.material_slots:
                s.link = "OBJECT"
                s.material = mat
    k = bpy.data.collections.get(COLL)
    if k:
        k.hide_render = k.hide_viewport = True
    # teinte dominante des fenêtres par immeuble (dans Roblox : Color de la pièce Lumiere, réglée par nexus.luau)
    teintes = {}
    for o in bpy.data.collections[COLL_APERCU].objects:
        if "__Lumiere" not in o.name:
            continue
        x, y = o.matrix_world.translation.x, o.matrix_world.translation.y
        h = "FFD39A" if x < -10.5 else ("7FE6FF" if y > 40 else "BFD8FF")
        if h not in teintes:
            mt = materiau("Lumiere").copy()
            mt.name = "AP_Lumiere_" + h
            b = next(n for n in mt.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            b.inputs["Base Color"].default_value = _srgb(h)
            b.inputs["Emission Color"].default_value = _srgb(h)
            b.inputs["Emission Strength"].default_value = 0.7
            teintes[h] = mt
        o.material_slots[0].link = "OBJECT"
        o.material_slots[0].material = teintes[h]


def scene_vraies_couleurs(vue=1):
    """Vraies couleurs du kit : lumière neutre et grise, sans lumière colorée, néons à leur couleur (sans saturer)."""
    scene_nuit(vue)
    for n in ("AP_LumCyan", "AP_LumRose"):
        o = bpy.data.objects.get(n)
        if o:
            o.hide_render = o.hide_viewport = True
    sun = bpy.data.objects["AP_LumLune"]
    sun.data.color, sun.data.energy = (1, 1, 1), 2.0
    sc = bpy.context.scene
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.25, 0.25, 0.25, 1)
    for m in bpy.data.materials:
        if m.name.startswith("AP_Lumiere_") or m.name in ("KS_Lumiere", "KS_LED"):
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            b.inputs["Base Color"].default_value = (0, 0, 0, 1)        # Neon de Roblox : sa couleur seule, sans ombre
            b.inputs["Emission Strength"].default_value = 1.0
        if m.name == "KS_Vitre":
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            b.inputs["Alpha"].default_value = 1 - ROLES["Vitre"][3]


def remettre_nuit():
    for n in ("AP_LumCyan", "AP_LumRose"):
        o = bpy.data.objects.get(n)
        if o:
            o.hide_render = o.hide_viewport = False


def _roblox(v):
    """Blender (x, y, z) -> repère local Roblox du module (x, y, z) = (-x, z, y) : façade vers -Z, droite vue de la rue = -X."""
    return [round(-v[0], 4), round(v[2], 4), round(v[1], 4)]


def exporter_kit():
    """FBX de tout le kit (une MeshPart par module et par rôle) + modules.json (contrat avec nexus.luau)."""
    c = bpy.data.collections[COLL]
    c.hide_viewport = c.hide_render = False
    bpy.context.view_layer.update()
    modules = {}
    for nom, k in KIT.items():
        m = k["mod"]
        slot = k["slot"]
        pieces = {}
        for role, o in k["objets"].items():
            bb = [Vector(v) for v in o.bound_box]          # coordonnées locales = relatives au pivot du module
            lo = Vector([min(p[i] for p in bb) for i in range(3)])
            hi = Vector([max(p[i] for p in bb) for i in range(3)])
            ctr, t = (lo + hi) / 2, hi - lo
            hexa, _, mat, tr, refl = ROLES[role]
            pieces[role] = {"objet_fbx": o.name, "centre_blender": [round(x, 4) for x in ctr],
                            "taille_blender": [round(x, 4) for x in t],
                            "centre_roblox": _roblox(ctr), "taille_roblox": [round(t.x, 4), round(t.z, 4), round(t.y, 4)],
                            "triangles": tri(o.data), "materiau": mat, "couleur": "#" + hexa,
                            "transparence": tr, "reflectance": refl}
        ancres = {}
        for an, a in m.ancres.items():
            ancres[an] = {"centre_roblox": _roblox(a["centre"]), "taille": a["taille"], "normale_roblox": _roblox(a["normale"])}
        modules[nom] = {"type": m.type, "largeur": m.larg, "hauteur": m.haut, "triangles": k["triangles"],
                        "pivot_blender": [round(x, 4) for x in slot], "pieces": pieces, "ancres": ancres,
                        **{cle: v for cle, v in m.info.items()}}
    doc = {
        "version": 1,
        "kit": "KitShibuya (T2c.30, 2026-12-18)",
        "emplacement_roblox": "ServerStorage.DecorModels.Nexus.KitShibuya.<Module> (Model, WorldPivot = pivot du module)",
        "gabarit": {"rdc": RDC, "etage": ETAGE, "fenetre": [4, 5], "allege": 3, "porte": [3, 7], "porte_double": [6, 7],
                    "dessous_marquise": 9},
        "repere": ("Coordonnées *_roblox relatives au pivot, module non tourné : façade tournée vers -Z (rue), "
                   "Y vers le haut, droite vue de la rue = -X. Pivot : en bas, au milieu, devant (plan de façade). "
                   "Angles et tour : pivot au centre de courbure, en bas."),
        "angles": ("Angle_R<r>_* : quart de cercle de rayon r, de (0, 0, -r) (fin de la façade avant, qui continue vers +X "
                   "en Roblox, c'est-à-dire à gauche vue de la rue) à (-r, 0, 0) (début de la façade de droite, tournée vers -X). "
                   "Pour l'autre coin, tourner le module de 90° autour de Y. Les façades droites voisines ont leur plan à r du pivot."),
        "tour": "Tour_* : cylindre de rayon 10 (16 pans), pivot au centre. Tourner chaque Tour_Etage d'un multiple de 22,5° pour varier les fenêtres.",
        "roles": {r: {"materiau": v[2], "couleur": "#" + v[0], "transparence": v[3], "reflectance": v[4]} for r, v in ROLES.items()},
        "teintes": ("Couleurs validées par le développeur le 2026-12-18 (rendu de nuit apercu_3_angle_tour.png) : "
                    "fenêtres allumées blanc bleuté (Lumiere #DCEBFF), LED cyan. Lumiere peut être teintée par immeuble "
                    "ou éteinte (Material Glass, Color #1C3166). LED facultative (la retirer sur un immeuble sobre)."),
        "modules": modules,
    }
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in c.objects:
        o.select_set(True)
    chemin = os.path.join(DOSSIER_EXPORT, "kit_shibuya.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER, "modules.json"), "w", encoding="utf-8") as f:
        json.dump(doc, f, indent=1, ensure_ascii=False)
    print(chemin, os.path.getsize(chemin), "objets", len(c.objects))
