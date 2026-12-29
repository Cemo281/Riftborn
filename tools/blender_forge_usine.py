# Bâtiment de TETSU FORGE (Nexus, forge), modélisé dans Blender. Non visitable (DA § 2.4 bis) :
# seule la cour devant reste libre ; l'intérieur visible n'est qu'une niche de 6 studs derrière la porte de quai.
#
# v5 (2026-12-29) : même forme que la v4, habillage refait dans le style Shibuya de la ville (kit T2c.30).
# Panneaux clairs à joints fins, angles arrondis, bandeaux de verre bleu nuit à meneaux d'aluminium, nez d'étage à
# LED, vitrine derrière le guichet, garde-corps vitrés. Plus de béton brut, de tuyaux en façade, de tags ni de rouille.
# La forge se reconnaît à son feu : porte de quai, LED orange, cheminées, enseigne ambre sur bandeau sombre.
# Inchangés : ancres, plan de façade (y 0), pivot, niche et volet (7,5), annexe, passerelle, escalier, cheminées.
# Couleurs : celles des immeubles posés dans le Nexus (panneaux 909BA9, aluminium 758396, menuiseries 2A3040...).
#
# En arrière-plan (fichier Riftborn-modeles\nexus\forge-usine\forge-usine-v5.blend, copie du fichier v4) :
#   blender -b --disable-autoexec forge-usine-v5.blend --python-expr "exec(open(r'<worktree>\tools\blender_forge_usine.py', encoding='utf-8').read()); tout('v5')"
#
# 1 unité = 1 stud avant pose ; nexus.luau pose l'usine à l'échelle 1,5 (étage de 7 ici = 10,5 en jeu).
# Pivot : au sol, au milieu de la façade (x = 0 : axe du Comptoir), y = 0 = plan de la façade.
# La façade regarde -Y dans Blender (-Z dans Roblox, vers la place). Une MeshPart par matière, sans texture.
#
# Plan (x de -22 à 22) :
#   halle   x -22..8, profondeur 34, murs de 15, toit plat, acrotère jusqu'à 16,35
#   porte   de quai x -20,5..-8,5, haute de 10, volet roulant descendu jusqu'à 7,5 ; niche de 6 derrière
#   auvent  du guichet x -6..6, jusqu'à y -8 (le Comptoir est en x 0, y -7,5..-4,5 ; habillé ici par la banque)
#   annexe  x 8..22, profondeur 22, 3 niveaux (21), angle avant arrondi de rayon 4 ; passerelle à z 7, escalier côté +X
#   cheminées x -17 et -9, y 28, jusqu'à 36, balise rouge
import bpy, bmesh, math, json, os, random
from mathutils import Vector, Matrix

DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\forge-usine"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\forge\rendus\Q"
MACHINES = r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\forge-machines\forge-machines.blend"
KIT_SHIBUYA = r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\kit-shibuya\kit-shibuya.blend"
COLL = "Usine"

# rôle : (couleur, matière Roblox)
MATIERES = {
    "Corps": ("909BA9", "SmoothPlastic"),      # panneaux clairs
    "Corps2": ("758293", "SmoothPlastic"),     # deuxième ton de la ville (soubassements, édicules)
    "Alu": ("758396", "Metal"),                # meneaux, nez, couvertines, garde-corps
    "Cadre": ("2A3040", "SmoothPlastic"),      # menuiseries, joints, bandeau d'enseigne, toits
    "Fond": ("14162A", "SmoothPlastic"),       # niche, trous
    "Verre": ("1C3166", "Glass"),              # verre bleu nuit (reflectance 0,25)
    "Vitre": ("7290B2", "Glass"),              # vitrine, garde-corps (transparence 0,6)
    "Lumiere": ("B8703C", "Neon"),             # fenêtres et vitrine allumées, ambre
    "LED": ("4EAECA", "Neon"),                 # nez d'étage, couvertines
    "Neon_LedOrange": ("FF7A2F", "Neon"),      # porte de quai, banque, bagues des cheminées
    "Neon_Balise": ("FF3B5C", "Neon"),
    "Rayures": ("E0B020", "SmoothPlastic"),    # bas du volet et seuil seulement
    "Ecran": ("2E8BFF", "Neon"),               # écran du toit (une SurfaceGui le remplace dans Roblox)
}

ANCRES = {
    # nom : (position, place libre autour (largeur x, profondeur y, hauteur z)), repère Blender
    "Ancre_Four": ((-17.3, 3.3, 0.0), (5.0, 5.0, 7.5)),
    "Ancre_Enclume": ((-11.8, 3.3, 0.0), (6.0, 5.0, 7.5)),
    "Ancre_PontRoulant": ((-14.5, 3.0, 7.2), (11.6, 5.4, 2.8)),
    "Ancre_Reacteur": ((15.0, -4.5, 0.0), (6.0, 5.0, 6.5)),
    "Ancre_Fumee1": ((-17.0, 28.0, 36.0), (0, 0, 0)),
    "Ancre_Fumee2": ((-9.0, 28.0, 36.0), (0, 0, 0)),
    "Ancre_EnseigneNom": ((-7.0, -1.2, 12.9), (26.0, 1.0, 3.4)),
    "Ancre_EnseigneKana": ((20.4, -1.0, 14.4), (2.4, 1.0, 11.4)),
}

# poses des machines du lot R dans le repère Roblox du modèle Usine (pour les rendus seulement)
POSES_MACHINES = {
    "Four": (17.3, 0, 0.8), "Enclume": (11.8, 0, 0.8), "PontRoulant": (14.5, 6.4, 0.3), "Reacteur": (-15, 0, -7),
    "MarteauPilon": (23, 0, -7), "Cuve": (-9, 0, -5.5), "Ratelier": (-21, 0, -1.3), "BrasRobot": (7.5, 0, -6),
    "Enseigne_Nom": (7, 11.2, -1.2), "Enseigne_Kana": (-20.4, 9.0, -1.0),
}
ORDRE_MACHINES = [("Four", 5), ("Enclume", 6), ("PontRoulant", 11.6), ("Reacteur", 6), ("MarteauPilon", 5),
                  ("BrasRobot", 4), ("Cuve", 4), ("Ratelier", 5), ("Enseigne_Nom", 26), ("Enseigne_Kana", 2.4)]


def _lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (1.0,)


def materiau(nom):
    h, kind = MATIERES[nom]
    m = bpy.data.materials.get("Usine_" + nom) or bpy.data.materials.new("Usine_" + nom)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    if kind == "Neon":
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = _lin(h)
        em.inputs["Strength"].default_value = {"Ecran": 0.6, "Lumiere": 1.3}.get(nom, 3.5)
        nt.links.new(em.outputs[0], out.inputs["Surface"])
        return m
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    b.inputs["Base Color"].default_value = _lin(h)
    b.inputs["Roughness"].default_value = {"Glass": 0.12, "Metal": 0.4}.get(kind, 0.55)
    b.inputs["Metallic"].default_value = 0.5 if kind == "Metal" else 0.0
    if nom == "Vitre":  # transparence 0,6 dans Roblox
        b.inputs["Alpha"].default_value = 0.2
        m.surface_render_method = "BLENDED"
    nt.links.new(b.outputs[0], out.inputs["Surface"])
    return m


# --- géométrie -----------------------------------------------------------------------------------------
class G:
    """Un bmesh par matière."""
    def __init__(self):
        self.bm = {k: bmesh.new() for k in MATIERES}

    def quad(self, mat, pts):
        bm = self.bm[mat]
        bm.faces.new([bm.verts.new(p) for p in pts])

    def boite(self, mat, x0, x1, y0, y1, z0, z1, sans=()):
        """Boîte ; sans = faces omises parmi 'avant' (-y), 'arriere', 'gauche' (-x), 'droite', 'bas', 'haut'."""
        bm = self.bm[mat]
        v = [bm.verts.new(p) for p in ((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                                         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))]
        faces = {"avant": (0, 1, 5, 4), "droite": (1, 2, 6, 5), "arriere": (2, 3, 7, 6), "gauche": (3, 0, 4, 7),
                 "haut": (4, 5, 6, 7), "bas": (0, 3, 2, 1)}
        for k, f in faces.items():
            if k not in sans:
                bm.faces.new([v[i] for i in f])

    def cylindre(self, mat, cx, cy, z0, z1, r, n=8, haut=True):
        bm = self.bm[mat]
        bas_ = [bm.verts.new((cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n), z0)) for i in range(n)]
        hau_ = [bm.verts.new((cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n), z1)) for i in range(n)]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((bas_[i], bas_[j], hau_[j], hau_[i]))
        if haut:
            bm.faces.new(hau_)

    def tube(self, mat, a, b, r, n=6):
        """Tuyau à n faces entre a et b, sans bouchons."""
        bm = self.bm[mat]
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        u = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
        w = d.cross(u)
        ra, rb = [], []
        for j in range(n):
            ang = 2 * math.pi * j / n
            off = (u * math.cos(ang) + w * math.sin(ang)) * r
            ra.append(bm.verts.new(a + off))
            rb.append(bm.verts.new(b + off))
        for j in range(n):
            k = (j + 1) % n
            bm.faces.new((ra[j], ra[k], rb[k], rb[j]))

    def rayures(self, x0, x1, z0, z1, y, larg=0.45, horizontal=False):
        """Bandes jaunes en biais sur un fond (le fond est posé à part), face vers -Y."""
        if not horizontal:
            n = int((z1 - z0) / (2 * larg))
            sk = x1 - x0
            for i in range(n):
                za = z0 + i * 2 * larg
                zb = za + larg
                pts = [(x0, y, za), (x1, y, min(za + sk, z1)), (x1, y, min(zb + sk, z1)), (x0, y, zb)]
                if pts[1][2] < z1:
                    self.quad("Rayures", pts)
        else:
            n = int((x1 - x0) / (2 * larg))
            sk = z1 - z0
            for i in range(n):
                xa = x0 + i * 2 * larg
                xb = xa + larg
                if xb + sk <= x1:
                    self.quad("Rayures", [(xa, y, z0), (xb, y, z0), (xb + sk, y, z1), (xa + sk, y, z1)])

    def face(self, mat, pts, n, double=False):
        """Face tournée vers n, quel que soit l'ordre des points."""
        pts = [Vector(p) for p in pts]
        nn = Vector((0, 0, 0))
        for p, q in zip(pts, pts[1:] + pts[:1]):
            nn += p.cross(q)
        if nn.dot(Vector(n)) < 0:
            pts.reverse()
        bm = self.bm[mat]
        bm.faces.new([bm.verts.new(p) for p in pts])
        if double:
            bm.faces.new([bm.verts.new(p) for p in reversed(pts)])

    def arc(self, mat, c, r, z0, z1, A):
        for a, b in zip(A, A[1:]):
            m = (a + b) / 2
            P = lambda t, z: (c[0] + r * math.cos(t), c[1] + r * math.sin(t), z)
            self.face(mat, [P(a, z0), P(b, z0), P(b, z1), P(a, z1)], (math.cos(m), math.sin(m), 0))

    def anneau(self, mat, c, r0, r1, z, A, haut=True):
        for a, b in zip(A, A[1:]):
            P = lambda r, t: (c[0] + r * math.cos(t), c[1] + r * math.sin(t), z)
            pts = [P(r0, a), P(r0, b), P(r1, b), P(r1, a)] if r0 else [(c[0], c[1], z), P(r1, b), P(r1, a)]
            self.face(mat, pts, (0, 0, 1 if haut else -1))

    def montant(self, mat, c, r, a, hw, saillie, z0, z1):
        """Meneau radial sur un mur courbe."""
        n, u = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        o = Vector((c[0], c[1], 0)) + n * r
        P = lambda s, d, z: o + u * s * hw + n * d + Vector((0, 0, z))
        self.face(mat, [P(-1, saillie, z0), P(1, saillie, z0), P(1, saillie, z1), P(-1, saillie, z1)], n)
        self.face(mat, [P(-1, 0, z0), P(-1, saillie, z0), P(-1, saillie, z1), P(-1, 0, z1)], -u)
        self.face(mat, [P(1, 0, z0), P(1, saillie, z0), P(1, saillie, z1), P(1, 0, z1)], u)


def angs(a0, a1, n):
    return [a0 + (a1 - a0) * i / n for i in range(n + 1)]


def construire():
    g = G()
    X0, X1, D, H = -22.0, 8.0, 34.0, 15.0
    PX0, PX1, PH = -20.5, -8.5, 10.0  # porte de quai
    NICHE = 6.0
    HA = H + 1.2                      # haut de l'acrotère (couvertine au-dessus)
    XF = X0 - 0.3                     # flanc -X
    AV, GA, DR, AR, HT, BS = (0, -1, 0), (-1, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0, 0, -1)

    def fr(mat, x0, x1, z0, z1, y=0.0, n=AV):
        g.face(mat, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], n)

    def cote(mat, x, y0, y1, z0, z1, n):
        g.face(mat, [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], n)

    def hz(mat, x0, x1, y0, y1, z, n=HT):
        g.face(mat, [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], n)

    # ---------------- halle : enveloppe ----------------
    # angle avant gauche arrondi (rayon 1,5), du flanc à la porte
    C1, R1, A1_ = (-20.8, 1.2), 1.5, angs(math.pi, 1.5 * math.pi, 4)
    g.arc("Cadre", C1, R1 + 0.06, 0, 0.4, A1_)
    g.arc("Corps", C1, R1, 0.4, HA, A1_)
    fr("Corps", -20.8, PX0 - 0.5, 0, HA, -0.3)
    # flanc -X : panneaux clairs, socle, deux nez d'aluminium, bandeau vitré en hauteur
    cote("Cadre", XF - 0.06, 1.2, D, 0, 0.4, GA)
    cote("Corps2", XF, 1.2, D, 0.4, 5.0, GA)
    cote("Corps", XF, 1.2, D, 5.0, 10.0, GA)
    cote("Corps", XF, 1.2, D, 13.0, HA, GA)
    g.boite("Alu", XF - 0.2, XF, 1.2, D, 4.85, 5.15, sans=("droite",))
    YB0, YB1 = 4.0, 30.0
    cote("Corps", XF, 1.2, YB0, 10.0, 13.0, GA)
    cote("Corps", XF, YB1, D, 10.0, 13.0, GA)
    for i in range(8):
        a = YB0 + i * (YB1 - YB0) / 8
        cote("Lumiere" if i in (2, 5) else "Verre", XF + 0.02, a, a + (YB1 - YB0) / 8, 10.0, 13.0, GA)
        g.boite("Alu", XF - 0.12, XF, a - 0.07, a + 0.07, 10.0, 13.0, sans=("droite", "bas", "haut"))
    g.boite("Alu", XF - 0.18, XF, YB0, YB1, 9.86, 10.0, sans=("droite",))
    for y in (1.3, 9.8, 18.3, 26.8):
        cote("Cadre", XF - 0.01, y, y + 0.08, 0.4, 10.0, GA)
    # arrière et flanc +X (derrière l'annexe)
    g.face("Corps2", [(X1, D, 0), (XF, D, 0), (XF, D, HA), (X1, D, HA)], AR)
    cote("Corps2", X1, 22.0, D, 0, HA, DR)
    # toit, acrotère, couvertine continue avec sa LED (suit l'arrondi)
    hz("Cadre", XF + 0.2, X1, 1.2, D, H)
    hz("Cadre", -20.8, X1, 0.0, 1.2, H)
    g.anneau("Cadre", C1, 0.0, R1 - 0.05, H, A1_)  # la dalle suit l'arrondi
    g.boite("Alu", -20.8, X1, -0.45, 0.2, HA, HA + 0.15)
    g.arc("Alu", C1, R1 + 0.15, HA, HA + 0.15, A1_)
    g.anneau("Alu", C1, 0.0, R1 + 0.15, HA + 0.15, A1_)
    g.anneau("Alu", C1, 0.0, R1 + 0.15, HA, A1_, haut=False)
    g.boite("Alu", XF - 0.15, XF + 0.35, 1.2, D, HA, HA + 0.15, sans=("avant",))
    fr("Corps2", XF + 0.55, X1, H, HA, 0.2, AR)  # s'arrête avant l'arrondi
    cote("Corps2", XF + 0.35, 1.2, D, H, HA, DR)
    fr("LED", -20.8, X1 - 0.6, HA + 0.03, HA + 0.12, -0.46)
    g.arc("LED", C1, R1 + 0.16, HA + 0.03, HA + 0.12, A1_)
    cote("LED", XF - 0.16, 1.2, D, HA + 0.03, HA + 0.12, GA)

    # ---------------- façade de la halle ----------------
    # bandeau d'enseigne sombre encadré d'aluminium : l'enseigne ambre ressort dessus
    fr("Corps", PX0 - 0.5, X1 - 0.6, 14.9, HA, -0.3)
    fr("Cadre", PX0 - 0.3, X1 - 0.8, 11.0, 14.9, -0.22)
    g.boite("Alu", PX0 - 0.5, X1 - 0.6, -0.42, -0.2, 14.8, 14.95, sans=("arriere",))
    g.boite("Alu", PX0 - 0.5, X1 - 0.6, -0.42, -0.2, 10.95, 11.1, sans=("arriere",))
    for x in (PX0 - 0.5, X1 - 0.75):
        g.boite("Alu", x, x + 0.15, -0.42, -0.2, 11.1, 14.8, sans=("arriere", "bas", "haut"))
    # pilastre entre la porte et le guichet, joint creux avec LED entre la halle et l'annexe
    GX0, GX1 = PX1 + 0.9, X1 - 0.6
    g.boite("Corps", PX1, GX0, -0.3, 0.3, 0, 11.0, sans=("bas", "arriere", "haut"))
    fr("Cadre", GX1, X1, 0, HA, 0.15)
    cote("Corps", GX1, -0.3, 0.15, 9.0, HA, DR)
    fr("LED", GX1 + 0.26, GX1 + 0.34, 0.4, HA - 0.5, 0.13)
    # guichet : vitrine derrière la banque, éclairée par le feu ; lames exposées
    n, pas = 10, (GX1 - GX0) / 10
    g.boite("Cadre", GX0, GX1, -0.18, 0.0, 0, 0.35, sans=("bas", "arriere"))
    fr("Vitre", GX0, GX1, 0.35, 4.5, 0.0)
    P = 1.3
    hz("Cadre", GX0, GX1, 0, P, 0.35)
    hz("Cadre", GX0, GX1, 0, P, 4.5, BS)
    cote("Cadre", GX0, 0, P, 0.35, 4.5, DR)
    cote("Cadre", GX1, 0, P, 0.35, 4.5, GA)
    fr("Cadre", GX0, GX1, 0.35, 4.5, P)
    for i in (1, 2, 4, 5, 7, 8):       # caissons lumineux du fond, un cadre sombre autour
        fr("Lumiere", GX0 + i * pas + (0.12 if i in (1, 4, 7) else 0), GX0 + (i + 1) * pas - (0.12 if i in (2, 5, 8) else 0), 2.1, 4.25, P - 0.02)
    for i in (2, 5, 8):                 # trois lames par caisson : silhouettes sombres
        xc = GX0 + i * pas
        for k, dx in enumerate((-0.85, 0.0, 0.85)):
            l = (1.25, 1.6, 1.4)[k]
            g.face("Cadre", [(xc + dx - 0.09, P - 0.1, 2.75), (xc + dx + 0.09, P - 0.1, 2.75), (xc + dx + 0.09, P - 0.1, 2.6 + l), (xc + dx - 0.09, P - 0.1, 2.8 + l - 0.4)], AV)
            fr("Cadre", xc + dx - 0.26, xc + dx + 0.26, 2.65, 2.77, P - 0.11)
            fr("Cadre", xc + dx - 0.05, xc + dx + 0.05, 2.25, 2.65, P - 0.11)
    for i in range(n + 1):
        x = GX0 + i * pas
        g.boite("Alu", x - 0.06, x + 0.06, -0.14, 0.0, 0.35, 4.5, sans=("arriere", "bas", "haut"))
    # nez d'étage et mur-rideau bleu nuit au-dessus de l'auvent
    g.boite("Alu", GX0, GX1, -0.32, 0.0, 4.5, 5.0, sans=("arriere",))
    fr("LED", GX0, GX1, 4.86, 4.95, -0.33)
    for i in range(n):
        a = GX0 + i * pas
        fr("Verre", a, a + pas, 5.0, 5.9, 0.0)
        fr("Lumiere" if i in (0, 6, 7) else "Verre", a, a + pas, 5.9, 9.0, 0.05)
    for i in range(n + 1):
        x = GX0 + i * pas
        g.boite("Alu", x - 0.06, x + 0.06, -0.22, 0.05, 5.0, 9.0, sans=("arriere", "bas", "haut"))
    g.boite("Alu", GX0, GX1, -0.12, 0.05, 5.84, 5.96, sans=("arriere",))
    # panneaux clairs entre le mur-rideau et l'enseigne
    g.boite("Corps", GX0, GX1, -0.3, 0.05, 9.0, 10.95, sans=("arriere", "haut"))
    for i in (2, 5, 8):
        fr("Cadre", GX0 + i * pas - 0.03, GX0 + i * pas + 0.03, 9.0, 10.95, -0.31)

    # ---------------- porte de quai : portail lisse, LED orange ----------------
    hz("Fond", PX0, PX1, 0.3, NICHE, 0.02)
    cote("Fond", PX0, 0.0, NICHE, 0, PH, DR)
    cote("Fond", PX1, 0.0, NICHE, 0, PH, GA)
    fr("Fond", PX0, PX1, 0, PH, NICHE)
    hz("Fond", PX0, PX1, 0.0, NICHE, PH, BS)
    VB = 7.5
    nl = 6
    for i in range(nl):               # volet à lames
        za = VB + 0.25 + i * (PH - VB - 0.25) / nl
        zb = za + (PH - VB - 0.25) / nl
        g.quad("Alu", [(PX0, 0.35, za), (PX1, 0.35, za), (PX1, 0.25, (za + zb) / 2), (PX0, 0.25, (za + zb) / 2)])
        g.quad("Alu", [(PX0, 0.25, (za + zb) / 2), (PX1, 0.25, (za + zb) / 2), (PX1, 0.35, zb), (PX0, 0.35, zb)])
    g.boite("Cadre", PX0, PX1, 0.15, 0.4, VB, VB + 0.25, sans=("arriere", "haut"))
    g.rayures(PX0 + 0.1, PX1 - 0.1, VB, VB + 0.25, 0.14, larg=0.4, horizontal=True)
    g.boite("Cadre", PX0 - 0.5, PX1 + 0.5, -0.6, 0.3, PH, 10.95, sans=("arriere",))
    for x0, x1 in ((PX0 - 0.5, PX0), (PX1, PX1 + 0.5)):
        g.boite("Cadre", x0, x1, -0.6, 0.3, 0, PH, sans=("arriere", "bas", "haut"))
    fr("Neon_LedOrange", PX0 - 0.3, PX1 + 0.3, PH + 0.2, PH + 0.32, -0.62)
    for x in (PX0 - 0.3, PX1 + 0.18):
        fr("Neon_LedOrange", x, x + 0.12, 0.3, PH + 0.2, -0.62)
    g.boite("Cadre", PX0, PX1, -1.0, 0.3, 0, 0.2, sans=("bas",))
    g.rayures(PX0 + 0.1, PX1 - 0.1, 0.01, 0.19, -1.02, larg=0.45, horizontal=True)

    # ---------------- auvent : marquise fine à coins ronds, tirants ----------------
    ZA, ZB = 4.35, 4.6
    contour = [(-6.0, -0.3)] + [(-4.5 + 1.5 * math.cos(a), -6.6 + 1.5 * math.sin(a)) for a in angs(math.pi, 1.5 * math.pi, 4)]
    contour += [(4.5 + 1.5 * math.cos(a), -6.6 + 1.5 * math.sin(a)) for a in angs(1.5 * math.pi, 2 * math.pi, 4)] + [(6.0, -0.3)]
    g.face("Corps", [(x, y, ZB) for x, y in contour], HT)
    g.face("Corps", [(x, y, ZA) for x, y in contour], BS)
    for (xa, ya), (xb, yb) in zip(contour, contour[1:]):
        nn = Vector((yb - ya, -(xb - xa), 0))
        g.face("Alu", [(xa, ya, ZA), (xb, yb, ZA), (xb, yb, ZB), (xa, ya, ZB)], nn)
        e = nn.normalized() * 0.02
        g.face("LED", [(xa + e.x, ya + e.y, ZA + 0.05), (xb + e.x, yb + e.y, ZA + 0.05), (xb + e.x, yb + e.y, ZA + 0.13), (xa + e.x, ya + e.y, ZA + 0.13)], nn)
    for x in (-5.2, 5.2):
        g.tube("Alu", (x, -0.3, 9.4), (x, -6.6, ZB), 0.05, 4)
    for x in (-3.2, 0.0, 3.2):         # réglettes sous l'auvent
        hz("Lumiere", x - 0.8, x + 0.8, -4.3, -4.0, ZA - 0.02, BS)

    # ---------------- banque du guichet (habille le Comptoir x -5..5, y -7,5..-4,5, z 0..2) ----------------
    rb = 0.9
    bq = [(-5.05 + rb + rb * math.cos(a), -7.55 + rb + rb * math.sin(a)) for a in angs(math.pi, 1.5 * math.pi, 3)]
    bq += [(5.05 - rb + rb * math.cos(a), -7.55 + rb + rb * math.sin(a)) for a in angs(1.5 * math.pi, 2 * math.pi, 3)]
    bq += [(5.05, -4.45), (-5.05, -4.45)]

    def ceinture(mat, z0, z1, e):
        """Bande verticale autour de la banque, décalée de e vers l'extérieur."""
        c = Vector((0, -6.0))
        pts = [(x + e * (1 if x > 0 else -1), y + e * (1 if y > c.y else -1)) for x, y in bq]
        for (xa, ya), (xb, yb) in zip(pts, pts[1:] + pts[:1]):
            g.face(mat, [(xa, ya, z0), (xb, yb, z0), (xb, yb, z1), (xa, ya, z1)], (yb - ya, -(xb - xa), 0))
        return pts
    ceinture("Cadre", 0, 0.25, -0.12)
    ceinture("Corps", 0.25, 1.72, 0.0)
    ceinture("Neon_LedOrange", 1.72, 1.8, -0.02)
    haut = ceinture("Alu", 1.8, 2.05, 0.12)
    g.face("Cadre", [(x, y, 2.05) for x, y in haut], HT)
    g.face("Alu", [(x, y, 1.8) for x, y in haut], BS)
    fr("Cadre", -3.9, 3.9, 0.5, 1.5, -7.56)   # panneau creux et ses joints
    for x in (-1.3, 1.3):
        fr("Alu", x - 0.03, x + 0.03, 0.5, 1.5, -7.57)

    # ---------------- annexe : 3 niveaux, angle avant arrondi ----------------
    A0, A1, AD, AH, R = 8.0, 22.0, 22.0, 21.0, 4.0
    CA = (A1 - R, R)
    ARC = angs(1.5 * math.pi, 2 * math.pi, 6)
    XD = A1 - R                        # fin de la partie droite

    def mur(mat, z0, z1, e=0.0, x0=A0, yfin=AD):
        """Bande de mur qui suit la façade, l'angle rond et le flanc, à e de saillie."""
        fr(mat, x0, XD, z0, z1, -e)
        g.arc(mat, CA, R + e, z0, z1, ARC)
        cote(mat, A1 + e, R, yfin, z0, z1, DR)

    def tablette(mat, z, e0, e1, n=HT):
        hz(mat, A0, XD, -e1, -e0, z, n)
        g.anneau(mat, CA, R + e0, R + e1, z, ARC, n == HT)
        hz(mat, A1 + e0, A1 + e1, R, AD, z, n)

    def nez(z, e, h, led=True, mat="Alu"):
        mur(mat, z, z + h, e)
        tablette(mat, z, 0, e, BS)
        tablette(mat, z + h, 0, e)
        cote(mat, A0, -e, 0, z, z + h, GA)
        if led:
            mur("LED", z + h - 0.16, z + h - 0.07, e + 0.01)

    # rez-de-chaussée : socle, porte éclairée, vitrine sombre qui tourne avec l'angle
    mur("Cadre", 0, 0.35, 0.12)
    tablette("Cadre", 0.35, 0, 0.12)
    mur("Corps", 5.0, 7.0)
    fr("Corps", A0, 9.4, 0.35, 5.0)
    fr("Corps", 11.6, 12.2, 0.35, 5.0)
    fr("Lumiere", 9.5, 11.5, 0.35, 4.7, 0.0)
    fr("Cadre", 9.4, 11.6, 4.7, 5.0, 0.0)
    for x in (9.4, 10.45, 11.5):
        g.boite("Alu", x, x + 0.1, -0.12, 0, 0.35, 4.75, sans=("arriere", "bas"))
    fr("Verre", 12.2, XD, 0.35, 5.0)
    g.arc("Verre", CA, R, 0.35, 5.0, ARC)
    cote("Corps", A1, R, AD, 0.35, 5.0, DR)
    for i in range(5):
        x = 12.2 + i * (XD - 12.2) / 4
        g.boite("Alu", x - 0.06, x + 0.06, -0.14, 0, 0.35, 5.0, sans=("arriere", "bas", "haut"))
    for a in ARC[2::2]:
        g.montant("Alu", CA, R, a, 0.06, 0.14, 0.35, 5.0)
    # étages : nez à LED, allège claire, bandeau de fenêtres en retrait, linteau clair
    allume = {7.0: {"f": (1, 2, 5), "a": (3,), "c": (2,)}, 14.0: {"f": (3, 4), "a": (), "c": (0, 5)}}
    nf, nc = 7, 7
    for z0, lum in allume.items():
        nez(z0, 0.3, 0.42)
        za, zb, p = z0 + 2.1, z0 + 5.5, 0.22
        mur("Corps", z0 + 0.42, za)
        mur("Corps", zb, z0 + 7.0)
        lf, lc = (XD - A0) / nf, (AD - R) / nc
        for i in range(nf):
            fr("Lumiere" if i in lum["f"] else "Verre", A0 + i * lf, A0 + (i + 1) * lf, za, zb, p)
            if i:
                g.boite("Alu", A0 + i * lf - 0.07, A0 + i * lf + 0.07, -0.08, p, za, zb, sans=("arriere", "bas", "haut"))
        for i in range(len(ARC) - 1):
            g.arc("Lumiere" if i in lum["a"] else "Verre", CA, R - p, za, zb, ARC[i:i + 2])
        for a in ARC[::2]:
            g.montant("Alu", CA, R - p, a, 0.07, p + 0.08, za, zb)
        for i in range(nc):
            cote("Lumiere" if i in lum["c"] else "Verre", A1 - p, R + i * lc, R + (i + 1) * lc, za, zb, DR)
            if i:
                g.boite("Alu", A1 - p, A1 + 0.08, R + i * lc - 0.07, R + i * lc + 0.07, za, zb, sans=("gauche", "bas", "haut"))
        tablette("Corps", zb, -p, 0, BS)
        mur("Alu", za - 0.14, za, 0.16)          # appui filant
        tablette("Alu", za, -p, 0.16)
        tablette("Alu", za - 0.14, 0, 0.16, BS)
        cote("Corps", A0, 0, p, za, zb, DR)
        # joints des panneaux
        for x in (A0 + 2 * lf, A0 + 5 * lf):
            fr("Cadre", x - 0.03, x + 0.03, z0 + 0.42, za - 0.14, -0.01)
            fr("Cadre", x - 0.03, x + 0.03, zb, z0 + 7.0, -0.01)
    # flanc -X de l'annexe, vu au-dessus de la halle, et arrière
    cote("Corps2", A0, 0, AD, 0, AH + 0.8, GA)
    fr("Corps2", A0, A1, 0, AH + 0.8, AD, AR)
    # acrotère et couvertine
    mur("Corps", AH, AH + 0.8, 0.2)
    tablette("Corps", AH, 0, 0.2, BS)
    mur("Alu", AH + 0.8, AH + 0.95, 0.35)
    tablette("Alu", AH + 0.8, 0.2, 0.35, BS)
    tablette("Alu", AH + 0.95, -0.2, 0.35)
    mur("LED", AH + 0.83, AH + 0.92, 0.36)
    g.face("Cadre", [(A0, 0, AH + 0.4), (XD, 0, AH + 0.4)] + [(CA[0] + R * math.cos(a), CA[1] + R * math.sin(a), AH + 0.4) for a in ARC[1:]] + [(A1, AD, AH + 0.4), (A0, AD, AH + 0.4)], HT)
    # attaches de l'enseigne verticale sur l'angle rond
    for z in (10.0, 14.6, 19.4):
        g.boite("Cadre", 19.7, 19.9, -0.75, 1.0, z - 0.1, z + 0.1, sans=("arriere",))
        g.boite("Cadre", 20.9, 21.1, -0.75, 1.6, z - 0.1, z + 0.1, sans=("arriere",))

    # toit de l'annexe : édicule de la ville, deux groupes, réservoir
    ZT = AH + 0.4
    g.boite("Corps2", 9.0, 13.5, 11.0, 17.0, ZT, ZT + 2.8, sans=("bas",))
    g.boite("Alu", 8.85, 13.65, 10.85, 17.15, ZT + 2.8, ZT + 2.95)
    for k in range(4):
        fr("Cadre", 11.2, 13.1, ZT + 0.7 + k * 0.42, ZT + 0.9 + k * 0.42, 10.99)
    fr("Cadre", 9.4, 10.6, ZT, ZT + 2.3, 10.99)
    for x0, y0 in ((10.0, 3.0), (13.4, 6.0)):
        g.boite("Alu", x0, x0 + 2.2, y0, y0 + 1.6, ZT, ZT + 1.3, sans=("bas",))
        g.cylindre("Cadre", x0 + 1.1, y0 + 0.8, ZT + 1.3, ZT + 1.34, 0.6, n=8)
    g.cylindre("Alu", 18.0, 15.0, ZT + 0.6, ZT + 3.6, 1.5, n=12)
    g.cylindre("Cadre", 18.0, 15.0, ZT, ZT + 0.6, 1.2, n=8, haut=False)
    g.cylindre("LED", 18.0, 15.0, ZT + 3.1, ZT + 3.2, 1.52, n=12, haut=False)

    # passerelle à z 7 : dalle fine, garde-corps vitré, LED en rive
    PZ, PX = 7.0, A1 + 2.2
    g.boite("Alu", A0, PX, -1.7, 0.0, PZ - 0.2, PZ)
    g.boite("Alu", XD, PX, 0.0, R, PZ - 0.2, PZ, sans=("avant", "gauche"))
    fr("LED", A0, PX, PZ - 0.14, PZ - 0.06, -1.71)
    g.face("Vitre", [(A0, -1.62, PZ), (PX, -1.62, PZ), (PX, -1.62, PZ + 1.3), (A0, -1.62, PZ + 1.3)], AV, True)
    g.face("Vitre", [(PX - 0.08, -1.62, PZ), (PX - 0.08, 0.0, PZ), (PX - 0.08, 0.0, PZ + 1.3), (PX - 0.08, -1.62, PZ + 1.3)], DR, True)
    g.boite("Alu", A0, PX, -1.7, -1.56, PZ + 1.3, PZ + 1.42)
    for i in range(5):
        x = A0 + 0.05 + i * (PX - A0 - 0.15) / 4
        g.boite("Alu", x, x + 0.08, -1.68, -1.58, PZ, PZ + 1.3, sans=("bas", "haut"))
    for x in (A0 + 0.4, 15.0, PX - 0.4):
        g.tube("Cadre", (x, -1.5, PZ - 0.2), (x, -0.05, PZ - 1.4), 0.07, 4)
    # escalier sur le flanc +X : monte de y 13 (sol) à y 0 (z 7) ; limons sombres, garde-corps vitré
    SX0, SX1 = A1 + 0.1, PX
    nm = 14
    for i in range(nm):
        y = 13.0 - (i + 1) * 13.0 / nm
        z = (i + 1) * PZ / nm
        g.boite("Alu", SX0, SX1, y, y + 13.0 / nm, z - 0.12, z, sans=("arriere",) if i else ())
    for x in (SX0, SX1):
        g.face("Cadre", [(x, 13.0, 0.0), (x, 12.4, 0.0), (x, 0.0, PZ - 0.45), (x, 0.0, PZ + 0.05), (x, 13.0, 0.55)], DR, True)
    g.face("Vitre", [(SX1 - 0.03, 13.0, 0.55), (SX1 - 0.03, 0.0, PZ + 0.05), (SX1 - 0.03, 0.0, PZ + 1.35), (SX1 - 0.03, 13.0, 1.85)], DR, True)
    g.tube("Alu", (SX1 - 0.05, 13.0, 1.9), (SX1 - 0.05, 0.0, PZ + 1.4), 0.07, 4)

    # ---------------- toit de la halle ----------------
    for x0, y0 in ((-5.0, 7.0), (0.5, 12.0)):
        g.boite("Alu", x0, x0 + 4.0, y0, y0 + 2.6, H, H + 1.9, sans=("bas",))
        for k in range(2):
            g.cylindre("Cadre", x0 + 1.0 + 2.0 * k, y0 + 1.3, H + 1.9, H + 1.95, 0.8, n=8)
        for k in range(3):
            fr("Cadre", x0 + 0.4, x0 + 3.6, H + 0.4 + k * 0.45, H + 0.6 + k * 0.45, y0 - 0.02)
        g.boite("Corps2", x0 + 1.4, x0 + 2.6, y0 + 2.6, D - 2.0, H, H + 1.5, sans=("avant", "bas"))
    for cx, cy, r, h in ((-13.0, 31.0, 1.2, 3.9), (-20.0, 31.5, 1.0, 3.3), (-5.0, 27.0, 1.0, 3.1)):
        g.cylindre("Alu", cx, cy, H, H + h, r, n=10)
        g.cylindre("Cadre", cx, cy, H + h * 0.7, H + h * 0.7 + 0.2, r + 0.03, n=10, haut=False)
    # écran du toit, cadre fin de la ville (ouverture 7,5 x 3,3 : la pub de nexus.luau ne bouge pas)
    EX0, EX1, EZ0, EZ1, EY = -4.5, 3.5, H + 1.8, H + 5.6, 3.0
    g.boite("Cadre", EX0, EX1, EY, EY + 0.4, EZ0, EZ1)
    fr("Ecran", EX0 + 0.25, EX1 - 0.25, EZ0 + 0.25, EZ1 - 0.25, EY - 0.02)
    f = 0.2
    g.boite("Alu", EX0 - 0.05, EX1 + 0.05, EY - 0.15, EY, EZ1 - f, EZ1 + 0.05, sans=("arriere",))
    g.boite("Alu", EX0 - 0.05, EX1 + 0.05, EY - 0.15, EY, EZ0 - 0.05, EZ0 + f, sans=("arriere",))
    for x in (EX0 - 0.05, EX1 - f + 0.05):
        g.boite("Alu", x, x + f, EY - 0.15, EY, EZ0 + f, EZ1 - f, sans=("arriere", "bas", "haut"))
    fr("LED", EX0, EX1, EZ1 - 0.06, EZ1 + 0.02, EY - 0.16)
    for x in (EX0 + 0.8, EX1 - 0.8):
        g.boite("Cadre", x - 0.15, x + 0.15, EY + 0.05, EY + 0.35, H, EZ0, sans=("bas", "haut"))
        g.tube("Cadre", (x, EY + 0.3, EZ0 + 1.6), (x, EY + 2.6, H), 0.08, 4)
    # antenne
    g.boite("Alu", 5.38, 5.58, 28.0, 28.2, H, H + 11.0, sans=("bas",))
    g.boite("LED", 5.28, 5.68, 27.9, 28.3, H + 11.0, H + 11.35)

    # ---------------- cheminées : fûts clairs, bagues lumineuses, tête sombre ----------------
    for cx in (-17.0, -9.0):
        cy = 28.0
        g.cylindre("Corps", cx, cy, H, 26.0, 1.6, n=12, haut=False)
        g.cylindre("Alu", cx, cy, 25.8, 26.2, 1.8, n=12)
        g.cylindre("Corps", cx, cy, 26.2, 33.4, 1.3, n=12, haut=False)
        g.cylindre("Cadre", cx, cy, 33.4, 36.0, 1.32, n=12)
        g.cylindre("Alu", cx, cy, 35.7, 36.2, 1.45, n=12, haut=False)
        for z in (20.5,):
            g.cylindre("Cadre", cx, cy, z, z + 0.12, 1.61, n=12, haut=False)
        for z in (29.8, 33.3):
            g.cylindre("Neon_LedOrange", cx, cy, z, z + 0.16, 1.36, n=12, haut=False)
        g.boite("Cadre", cx - 0.08, cx + 0.08, cy - 1.9, cy - 1.3, 35.9, 36.05)
        g.boite("Neon_Balise", cx - 0.2, cx + 0.2, cy - 2.1, cy - 1.7, 36.05, 36.45)

    # ---------------- objets Blender ----------------
    coll = bpy.data.collections.get(COLL) or bpy.data.collections.new(COLL)
    if coll.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(coll)
    for o in list(coll.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    res = []
    for nom, bm in g.bm.items():
        if not bm.faces:
            bm.free()
            continue
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        me = bpy.data.meshes.new("Usine_" + nom)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(materiau(nom))
        o = bpy.data.objects.new("Usine_" + nom, me)
        coll.objects.link(o)
        res.append(o)
    tot = 0
    for o in res:
        t = sum(len(p.vertices) - 2 for p in o.data.polygons)
        tot += t
        print(o.name, t)
    print("total", tot, "triangles")
    verifier_ancres(res)
    return res


def verifier_ancres(res):
    """Aucun sommet du bâtiment dans la place libre d'une ancre (bords exclus de 0,1)."""
    for nom, (pos, taille) in ANCRES.items():
        if not any(taille):
            continue
        lo = [pos[i] - taille[i] / 2 + 0.1 for i in range(3)]
        hi = [pos[i] + taille[i] / 2 - 0.1 for i in range(3)]
        if taille[2] and nom not in ("Ancre_EnseigneNom", "Ancre_EnseigneKana", "Ancre_PontRoulant"):
            lo[2], hi[2] = pos[2] + 0.1, pos[2] + taille[2] - 0.1  # machines : au sol
        dedans = {}
        for o in res:
            for v in o.data.vertices:
                p = o.matrix_world @ v.co
                if all(lo[i] < p[i] < hi[i] for i in range(3)):
                    dedans[o.name] = dedans.get(o.name, 0) + 1
        print(f"{nom:20s}", "libre" if not dedans else f"OCCUPÉ {dedans}")


# --- rendus --------------------------------------------------------------------------------------------
def _halo(sc):
    if not hasattr(sc, "compositing_node_group"):
        return
    ng = bpy.data.node_groups.new("Halo", "CompositorNodeTree")
    sc.compositing_node_group = ng
    rl = ng.nodes.new("CompositorNodeRLayers")
    gl = ng.nodes.new("CompositorNodeGlare")
    ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    go = ng.nodes.new("NodeGroupOutput")
    ng.links.new(rl.outputs["Image"], gl.inputs["Image"])
    ng.links.new(gl.outputs["Image"], go.inputs[0])
    for k, v in (("Type", "Bloom"), ("Threshold", 1.0), ("Size", 0.4), ("Strength", 0.4)):
        if k in gl.inputs:
            try:
                gl.inputs[k].default_value = v
            except Exception:
                pass
    try:
        gl.glare_type = "BLOOM"
    except Exception:
        pass


def machines(cr):
    """Ajoute les machines du lot R (fichier forge-machines.blend) à leurs poses, pour les rendus."""
    if not os.path.exists(MACHINES):
        print("pas de machines")
        return
    decale, x = {}, 0.0
    for m, l in ORDRE_MACHINES:
        decale[m] = x + l / 2
        x += l + 8
    with bpy.data.libraries.load(MACHINES, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if "__" in n]
    for o in dst.objects:
        if o is None:
            continue
        cr.objects.link(o)
        modele = o.get("modele") or o.name.split("__")[0]
        if modele not in POSES_MACHINES:
            o.hide_render = True
            continue
        rx, ry, rz = POSES_MACHINES[modele]
        m = Matrix.Translation((-rx, rz, ry))
        if modele == "BrasRobot":  # tourné vers la porte autour de l'axe du socle (local Roblox (0, 0, 2))
            p = Vector((0, 2, 0))
            m = m @ Matrix.Translation(p) @ Matrix.Rotation(math.radians(-90), 4, "Z") @ Matrix.Translation(-p)
        o.matrix_world = m @ Matrix.Translation((-decale[modele], 0, 0)) @ o.matrix_world


def voisins(cr):
    """Un immeuble du kit Shibuya de chaque côté (échelle 1 / 1,5) : contrôle du style, rendus seulement."""
    noms = ["Angle_R6_RDC", "Angle_R6_Bandeau", "Angle_R6_Acrotere", "RDC_Vitrine_8", "Etage_Bandeau_8", "Acrotere_8"]
    with bpy.data.libraries.load(KIT_SHIBUYA, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n.split("__")[0] in noms and not n.startswith("AP_")]
    kit = {}
    for o in dst.objects:
        kit.setdefault(o.name.split("__")[0], []).append(o)
    couleurs = {"Corps": "828E9E", "Alu": "758396", "Cadre": "2A3040", "Verre": "1C3166", "Lumiere": "121E2D", "LED": "4EAECA"}
    mats = {}
    for role, h in couleurs.items():
        m = mats[role] = bpy.data.materials.new("Voisin_" + role)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = _lin(h)
        if role == "LED":
            b.inputs["Emission Color"].default_value = _lin(h)
            b.inputs["Emission Strength"].default_value = 3.0
    k = 1 / 1.5

    def poser(nom, base, x, z):
        for o in kit.get(nom, []):
            c = o.copy()
            c.data = o.data.copy()
            role = o.name.split("__")[1].split(".")[0]
            if role in mats:
                c.data.materials.clear()
                c.data.materials.append(mats[role])
            c.matrix_world = base @ Matrix.Scale(k, 4) @ Matrix.Translation((x, 0, z))
            cr.objects.link(c)
    for base in (Matrix.Translation((-50, -4, 0)), Matrix.Translation((34, -4, 0))):
        for i in range(3):
            x = 4 + 8 * i
            poser("RDC_Vitrine_8", base, x, 0)
            for e in range(3):
                poser("Etage_Bandeau_8", base, x, 12 + 9.5 * e)
            poser("Acrotere_8", base, x, 12 + 28.5)
        coin = base @ Matrix.Translation((24 * k, 6 * k, 0))
        poser("Angle_R6_RDC", coin, 0, 0)
        for e in range(3):
            poser("Angle_R6_Bandeau", coin, 0, 12 + 9.5 * e)
        poser("Angle_R6_Acrotere", coin, 0, 12 + 28.5)


def rendre(res, suffixe="v5", seules=()):
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE"
    w = sc.world or bpy.data.worlds.new("Monde")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = _lin("1A0F3A")
    bg.inputs["Strength"].default_value = 0.7
    cr = bpy.data.collections.get("Rendu") or bpy.data.collections.new("Rendu")
    if cr.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(cr)
    for o in list(cr.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.exclude = lc.name not in (COLL, "Rendu")
    for o in bpy.context.scene.collection.objects:
        o.hide_render = True
    me = bpy.data.meshes.new("Sol")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=80)
    bm.to_mesh(me)
    bm.free()
    sol = bpy.data.objects.new("Sol", me)
    ms = bpy.data.materials.get("Rendu_Sol") or bpy.data.materials.new("Rendu_Sol")
    ms.use_nodes = True
    b = next(n for n in ms.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = _lin("1C1D23")
    b.inputs["Roughness"].default_value = 0.3
    me.materials.append(ms)
    cr.objects.link(sol)
    machines(cr)
    voisins(cr)
    # lune froide, feu du four dans la niche, lumière froide de la rue (neutre, pour juger les teintes), lampe du guichet (comme dans le Nexus)
    for nom, typ, e, pos, rot, coul in (("Lune", "SUN", 1.6, (0, 0, 50), (0.7, 0.3, -0.6), "8FA8FF"),
                                         ("Four", "POINT", 2500, (-15.5, 3.6, 3.5), (0, 0, 0), "FF7A2F"),
                                         ("Rue", "AREA", 5000, (0, -45, 16), (1.3, 0, 0), "B8C6F0"),
                                         ("Guichet", "POINT", 300, (0, -3.0, 4.0), (0, 0, 0), "DCEBFF"),
                                         ("Feu_Fut1", "POINT", 150, (-17, 25.4, 34.6), (0, 0, 0), "FF7A2F"),
                                         ("Feu_Fut2", "POINT", 150, (-9, 25.4, 34.6), (0, 0, 0), "FF7A2F")):
        ld = bpy.data.lights.new(nom, typ)
        ld.energy = e
        ld.color = _lin(coul)[:3]
        if typ == "AREA":
            ld.size = 20
        lo = bpy.data.objects.new(nom, ld)
        lo.location = pos
        lo.rotation_euler = rot
        cr.objects.link(lo)
    _halo(sc)
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    cam_d = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_d)
    cr.objects.link(cam)
    sc.camera = cam
    cam_d.lens = 30
    vues = [("face", (0, -60, 8), (0, 10, 13)), ("trois_quarts", (-45, -45, 12), (-2, 10, 13)),
            ("place", (30, -50, 2.5), (-4, 6, 12)), ("porte", (-12, -16, 2.5), (-14, 4, 4)),
            ("toit", (35, -25, 40), (-6, 18, 16)), ("guichet", (4, -19, 3.4), (-1, 0, 4.2)),
            ("angle_gauche", (-34, -14, 13), (-21, 0, 13)), ("angle_droit", (32, -20, 10), (18, 0, 11))]
    if seules:
        vues = [v for v in vues if v[0] in seules]
    sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
    fichiers = []
    for nom, pos, cible in vues:
        cam.location = pos
        cam.rotation_euler = (Vector(cible) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"usine_{nom}_{suffixe}.png")
        bpy.ops.render.render(write_still=True)
        fichiers.append(sc.render.filepath)
    print("rendus :", fichiers)


# --- export --------------------------------------------------------------------------------------------
def exporter(res, suffixe="v5"):
    pieces = {}
    for o in res:
        bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo = [min(v[i] for v in bb) for i in range(3)]
        hi = [max(v[i] for v in bb) for i in range(3)]
        pieces[o.name] = {"centre": [(lo[i] + hi[i]) / 2 for i in range(3)], "taille": [hi[i] - lo[i] for i in range(3)],
                          "triangles": sum(len(p.vertices) - 2 for p in o.data.polygons),
                          "couleur": MATIERES[o.name[6:]][0], "matiere": MATIERES[o.name[6:]][1]}
    for o in bpy.context.view_layer.objects:
        if o:
            o.select_set(False)
    for o in res:
        o.select_set(True)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, f"forge_usine_{suffixe}.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, f"forge_usine_{suffixe}.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": pieces, "ancres": ANCRES}, f, indent=1, ensure_ascii=False)
    print(chemin, os.path.getsize(chemin))


def tout(suffixe="v5"):
    """Construit et rend ; l'export (exporter) se lance après la validation des rendus."""
    res = construire()
    rendre(res, suffixe)
    bpy.ops.wm.save_mainfile()
