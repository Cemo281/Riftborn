# Bâtiment de l'usine TETSU FORGE (Nexus, forge), modélisé dans Blender. Non visitable (DA § 2.4 bis) :
# seule la cour devant reste libre ; l'intérieur visible n'est qu'une niche de 6 studs derrière la porte de quai.
#
# En arrière-plan (fichier Riftborn-modeles\nexus\forge-usine\forge-usine.blend, copie du rig R6) :
#   blender -b --disable-autoexec forge-usine.blend --python-expr "exec(open(r'<worktree>\tools\blender_forge_usine.py', encoding='utf-8').read()); tout()"
#
# 1 unité = 1 stud. Pivot : au sol, au milieu de la façade (x = 0 : axe du Comptoir), y = 0 = plan de la façade.
# La façade regarde -Y dans Blender (-Z dans Roblox, vers la place). Pas de textures : une MeshPart par matière
# Roblox (béton, tôle rouillée, acier, brique, verre, rayures, néons), teintes et matières posées à l'import.
#
# Plan (x de -22 à 22) :
#   halle   x -22..8, profondeur 34, murs de 15, toit en 4 sheds (verrières vers -X) jusqu'à 19
#   porte   de quai x -20,5..-8,5, haute de 10, volet roulant descendu jusqu'à 7,5 ; niche de 6 derrière
#   auvent  du guichet x -6..6, jusqu'à y -8 (le Comptoir est en x 0, y -7,5..-4,5)
#   annexe  x 8..22, profondeur 22, 3 niveaux (21) ; passerelle à z 7 devant, escalier sur le flanc +X
#   cheminées x -17 et -9, y 28, jusqu'à 36, balise rouge
import bpy, bmesh, math, json, os, random
from mathutils import Vector

DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\forge-usine"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\forge\rendus\Q"
COLL = "Usine"

# teintes (rendus Blender ; dans Roblox : Color + Material, voir MATIERES)
MATIERES = {
    "Beton": ("4A4038", "Concrete"),
    "Tole": ("6E5444", "CorrodedMetal"),
    "Acier": ("3B4252", "Metal"),
    "Brique": ("6B3A2E", "Brick"),
    "Verriere": ("2C3A3C", "Glass"),
    "Rayures": ("E0B020", "SmoothPlastic"),
    "Fond": ("26242A", "Concrete"),
    "Neon_Balise": ("FF3B5C", "Neon"),
    "Neon_Fenetres": ("6A7C98", "Neon"),     # blanc bleuté froid : l'ambre reste au feu de la porte
    "Neon_Tiede": ("8C6E52", "Neon"),        # 1 ou 2 fenêtres tamisées, plus tièdes
    "Neon_Verriere": ("7A5226", "Neon"),     # lueur du four derrière quelques carreaux des sheds
    "Rapiece": ("3E5A5C", "CorrodedMetal"),  # plaques de tôle rapiécées (sarcelle passée), cabane du toit
    "Coulures": ("55301F", "CorrodedMetal"), # traînées de rouille (plus claires que le mur pour se lire la nuit)
}

ANCRES = {
    # nom : (position, place libre autour (largeur x, profondeur y, hauteur z)), repère Blender
    "Ancre_Four": ((-17.3, 3.3, 0.0), (5.0, 5.0, 7.5)),
    "Ancre_Enclume": ((-11.8, 3.3, 0.0), (6.0, 5.0, 7.5)),
    "Ancre_PontRoulant": ((-14.5, 3.0, 7.2), (11.6, 5.4, 2.8)),
    "Ancre_Reacteur": ((15.0, -4.5, 0.0), (6.0, 5.0, 6.5)),
    "Ancre_Fumee1": ((-17.0, 28.0, 36.0), (0, 0, 0)),
    "Ancre_Fumee2": ((-9.0, 28.0, 36.0), (0, 0, 0)),
    # v2 : remontées pour ne plus couvrir le coffre de la porte et les tuyaux (nom), ni la passerelle (kana)
    "Ancre_EnseigneNom": ((-7.0, -1.2, 12.9), (26.0, 1.0, 3.4)),
    "Ancre_EnseigneKana": ((20.4, -1.0, 14.4), (2.4, 1.0, 11.4)),
}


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
        em.inputs["Strength"].default_value = 4.0
        nt.links.new(em.outputs[0], out.inputs["Surface"])
    else:
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        b.inputs["Base Color"].default_value = _lin(h)
        b.inputs["Roughness"].default_value = 0.3 if kind == "Glass" else 0.8
        b.inputs["Metallic"].default_value = 0.6 if kind in ("Metal", "CorrodedMetal") else 0.0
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

    def tole_ondulee(self, mat, x0, x1, z0, z1, y, pas=0.8, prof=0.12):
        """Tôle ondulée verticale dans le plan y (face vers -Y) : profil en trapèze simplifié (zigzag)."""
        n = max(1, int(round((x1 - x0) / (pas / 2))))
        dx = (x1 - x0) / n
        for i in range(n):
            xa, xb = x0 + i * dx, x0 + (i + 1) * dx
            ya = y - (prof if i % 2 == 0 else 0)
            yb = y - (0 if i % 2 == 0 else prof)
            self.quad(mat, [(xa, ya, z0), (xb, yb, z0), (xb, yb, z1), (xa, ya, z1)])

    def rayures(self, x0, x1, z0, z1, y, larg=0.45, horizontal=False):
        """Bandes jaunes en biais sur un fond (le fond noir/acier est posé à part), face vers -Y."""
        if not horizontal:
            h = z1 - z0
            n = int(h / (2 * larg))
            for i in range(n):
                za = z0 + i * 2 * larg
                zb = za + larg
                sk = (x1 - x0)  # biais à 45°
                pts = [(x0, y, za), (x1, y, min(za + sk, z1)), (x1, y, min(zb + sk, z1)), (x0, y, zb)]
                if pts[1][2] < z1:
                    self.quad("Rayures", pts)
        else:
            L = x1 - x0
            n = int(L / (2 * larg))
            sk = z1 - z0
            for i in range(n):
                xa = x0 + i * 2 * larg
                xb = xa + larg
                if xb + sk <= x1:
                    self.quad("Rayures", [(xa, y, z0), (xb, y, z0), (xb + sk, y, z1), (xa + sk, y, z1)])


def construire(graine=11):
    rnd = random.Random(graine)
    g = G()
    # ---------------- halle ----------------
    X0, X1, D, H = -22.0, 8.0, 34.0, 15.0
    PX0, PX1, PH = -20.5, -8.5, 10.0  # porte de quai
    NICHE = 6.0
    # volume (côtés, arrière ; pas d'avant, pas de dessous) en tôle, plinthe de béton sur les côtés visibles
    g.boite("Tole", X0, X1, 0.3, D, 0, H, sans=("avant", "bas", "haut"))
    g.boite("Beton", X0 - 0.15, X0, 0.3, D, 0, 3.5, sans=("bas", "droite", "haut"))
    # façade : plinthe de béton, tôle ondulée au-dessus, sauf la porte
    g.boite("Beton", X0, PX0, -0.2, 0.3, 0, 3.5, sans=("bas", "arriere"))
    g.boite("Beton", PX1, X1, -0.2, 0.3, 0, 3.5, sans=("bas", "arriere"))
    g.tole_ondulee("Tole", X0, PX0, 3.5, H, 0.3)
    g.tole_ondulee("Tole", PX1, X1, 3.5, H, 0.3)
    g.tole_ondulee("Tole", PX0, PX1, PH + 1.0, H, 0.3)
    # pilastres de béton et corniche
    for x0, x1 in ((X0 - 0.3, X0 + 0.9), (PX0 - 0.9, PX0), (PX1, PX1 + 0.9), (X1 - 0.9, X1)):
        g.boite("Beton", x0, x1, -0.35, 0.3, 0, H + 0.4, sans=("bas", "arriere"))
    g.boite("Acier", X0 - 0.4, X1, -0.6, 0.3, H, H + 0.45, sans=("arriere",))
    # toit en sheds : 4 dents de 7,5 (face vitrée verticale à gauche de chaque dent, pente vers +x)
    dent = (X1 - X0) / 4
    hs = 4.0
    for k in range(4):
        xa = X0 + k * dent
        xb = xa + dent
        # pignon avant et arrière (triangles en tôle)
        g.quad("Tole", [(xa, 0.3, H), (xb, 0.3, H), (xa, 0.3, H + hs)])
        g.quad("Tole", [(xb, D, H), (xa, D, H), (xa, D, H + hs)])
        # pente du toit
        g.quad("Tole", [(xa, 0.3, H + hs), (xb, 0.3, H), (xb, D, H), (xa, D, H + hs)])
        # verrière : 6 travées de vitres, montants d'acier, quelques carreaux manquants (trou sombre)
        nt = 6
        pas = (D - 0.3) / nt
        for t in range(nt):
            ya = 0.3 + t * pas + 0.12
            yb = 0.3 + (t + 1) * pas - 0.12
            if rnd.random() < 0.18:
                g.quad("Fond", [(xa + 0.6, yb, H), (xa + 0.6, ya, H), (xa + 0.6, ya, H + hs), (xa + 0.6, yb, H + hs)])
            else:
                vitre = "Neon_Verriere" if rnd.random() < 0.35 else "Verriere"
                g.quad(vitre, [(xa, yb, H), (xa, ya, H), (xa, ya, H + hs), (xa, yb, H + hs)])
            g.boite("Acier", xa - 0.12, xa + 0.05, 0.3 + t * pas - 0.12, 0.3 + t * pas + 0.12, H, H + hs, sans=("bas", "haut"))
        g.boite("Acier", xa - 0.15, xa + 0.15, 0.3, D, H + hs - 0.05, H + hs + 0.25, sans=("avant", "arriere", "bas"))
    # ---------------- porte de quai ----------------
    # niche : sol, côtés, plafond, fond (le décor de R se pose dedans)
    g.boite("Fond", PX0, PX1, 0.3, NICHE, -0.05, 0.0, sans=("bas", "avant", "arriere", "gauche", "droite"))
    g.quad("Fond", [(PX0, 0.3, 0), (PX0, NICHE, 0), (PX0, NICHE, PH), (PX0, 0.3, PH)])
    g.quad("Fond", [(PX1, NICHE, 0), (PX1, 0.3, 0), (PX1, 0.3, PH), (PX1, NICHE, PH)])
    g.quad("Fond", [(PX0, NICHE, 0), (PX1, NICHE, 0), (PX1, NICHE, PH), (PX0, NICHE, PH)])
    g.quad("Fond", [(PX0, 0.3, PH), (PX0, NICHE, PH), (PX1, NICHE, PH), (PX1, 0.3, PH)])
    # volet roulant descendu jusqu'à 7,5 : lames horizontales, barre basse rayée, coffre
    VB = 7.5
    nl = 6
    for i in range(nl):
        za = VB + 0.25 + i * (PH - VB - 0.25) / nl
        zb = za + (PH - VB - 0.25) / nl
        g.quad("Acier", [(PX0, 0.35, za), (PX1, 0.35, za), (PX1, 0.25, (za + zb) / 2), (PX0, 0.25, (za + zb) / 2)])
        g.quad("Acier", [(PX0, 0.25, (za + zb) / 2), (PX1, 0.25, (za + zb) / 2), (PX1, 0.35, zb), (PX0, 0.35, zb)])
    g.boite("Acier", PX0, PX1, 0.15, 0.4, VB, VB + 0.25, sans=("arriere", "haut"))
    g.rayures(PX0 + 0.1, PX1 - 0.1, VB, VB + 0.25, 0.14, larg=0.4, horizontal=True)
    g.boite("Acier", PX0 - 0.2, PX1 + 0.2, -0.7, 0.3, PH, PH + 1.0, sans=("arriere",))
    # montants de la porte (acier, rayures jaunes et noires) et seuil de quai rayé
    for x0, x1 in ((PX0 - 0.5, PX0), (PX1, PX1 + 0.5)):
        g.boite("Acier", x0, x1, -0.5, 0.3, 0, PH, sans=("arriere", "bas"))
        g.rayures(x0 + 0.02, x1 - 0.02, 0.2, PH - 0.3, -0.52, larg=0.35)
    g.boite("Acier", PX0, PX1, -1.0, 0.3, 0, 0.25, sans=("bas",))
    g.rayures(PX0 + 0.1, PX1 - 0.1, 0.01, 0.24, -1.02, larg=0.45, horizontal=True)
    # ---------------- auvent du guichet (x -6..6, jusqu'à y -8) ----------------
    AZ = 4.8
    # tôle du dessus (ondes dans le sens de la pente) : faite en quads inclinés
    n = 14
    for i in range(n):
        xa = -6 + i * 12 / n
        xb = xa + 12 / n
        za = AZ + (0.1 if i % 2 == 0 else 0)
        zb = AZ + (0 if i % 2 == 0 else 0.1)
        g.quad("Tole", [(xa, -8.0, za - 0.5), (xb, -8.0, zb - 0.5), (xb, 0.0, zb), (xa, 0.0, za)])
    g.boite("Acier", -6.1, 6.1, -8.15, -7.85, AZ - 0.85, AZ - 0.45)  # rive avant
    for x in (-5.8, 5.8):
        g.boite("Acier", x - 0.1, x + 0.1, -8.0, 0.0, AZ - 0.75, AZ - 0.55, sans=("arriere",))
        g.tube("Acier", (x, 0.25, AZ + 3.2), (x, -7.9, AZ - 0.5), 0.05, 4)  # tirant
    # lampe sous l'auvent (néon ambre faible)
    g.boite("Neon_Fenetres", -1.2, 1.2, -4.2, -3.9, AZ - 0.42, AZ - 0.3)
    # ---------------- tuyaux de façade ----------------
    for z, r, xc in ((9.4, 0.22, 8.35), (9.95, 0.16, 8.85)):
        g.tube("Tole", (-8.0, -0.4, z), (xc, -0.4, z), r)
        g.tube("Tole", (xc, -0.4, z), (xc, -0.4, 21.6), r)  # remonte à l'angle de l'annexe
    g.tube("Tole", (6.6, -0.4, 9.4), (6.6, -0.4, 0.0), 0.22)
    g.tube("Acier", (-21.4, -0.5, 0.0), (-21.4, -0.5, H + 0.2), 0.18)  # descente d'eau
    for x in (-6.0, 0.0, 6.0):
        g.boite("Acier", x - 0.06, x + 0.06, -0.62, 0.3, 9.1, 10.2, sans=("arriere",))
    # ---------------- annexe (3 niveaux) ----------------
    A0, A1, AD, AH = 8.0, 22.0, 22.0, 21.0
    g.boite("Beton", A0, A1, 0.0, AD, 0, AH, sans=("bas",))
    g.boite("Beton", A0 - 0.2, A1 + 0.2, -0.3, AD + 0.2, AH, AH + 0.8, sans=("bas",))  # acrotère
    for z in (7.0, 14.0):
        g.boite("Beton", A0, A1 + 0.15, -0.25, 0.0, z - 0.15, z + 0.2, sans=("arriere",))
    for niveau, z0 in enumerate((2.0, 9.0, 16.0)):
        for xc in (10.5, 14.0, 17.5):
            if niveau == 0 and xc == 10.5:
                g.boite("Acier", xc - 0.9, xc + 0.9, -0.15, 0.0, 0.0, 3.2, sans=("arriere", "bas"))  # porte de service
                continue
            x0, x1 = xc - 1.1, xc + 1.1
            g.boite("Acier", x0 - 0.15, x1 + 0.15, -0.2, 0.0, z0 - 0.15, z0, sans=("arriere",))
            g.boite("Acier", x0 - 0.15, x1 + 0.15, -0.2, 0.0, z0 + 2.6, z0 + 2.75, sans=("arriere",))
            g.boite("Acier", xc - 0.06, xc + 0.06, -0.12, 0.0, z0, z0 + 2.6, sans=("arriere", "bas", "haut"))
            tirage = rnd.random()
            lumiere = "Verriere"
            if tirage < 0.5:
                lumiere = "Neon_Tiede" if (niveau, xc) in ((1, 10.5), (2, 14.0)) else "Neon_Fenetres"
            g.quad(lumiere, [(x0, -0.02, z0), (x1, -0.02, z0), (x1, -0.02, z0 + 2.6), (x0, -0.02, z0 + 2.6)])
            if tirage < 0.5 and rnd.random() < 0.4:  # store à moitié baissé
                g.quad("Rapiece", [(x0, -0.05, z0 + 1.3), (x1, -0.05, z0 + 1.3), (x1, -0.05, z0 + 2.6), (x0, -0.05, z0 + 2.6)])
            if tirage > 0.8:  # fenêtre condamnée : deux planches de tôle en croix
                for za, zb in ((z0 + 0.2, z0 + 2.4), (z0 + 2.4, z0 + 0.2)):
                    g.quad("Rapiece", [(x0, -0.06, za - 0.2), (x1, -0.06, zb - 0.2), (x1, -0.06, zb + 0.2), (x0, -0.06, za + 0.2)])
            elif tirage < 0.5:  # traînée de suie sous l'appui
                dx = rnd.uniform(-0.5, 0.5)
                g.quad("Coulures", [(xc + dx - 0.06, -0.21, z0 - 1.9), (xc + dx + 0.06, -0.21, z0 - 1.9), (xc + 0.7, -0.21, z0 - 0.16), (xc - 0.7, -0.21, z0 - 0.16)])
    # château d'eau et climatiseurs sur le toit
    g.cylindre("Tole", 18.0, 15.0, AH + 2.2, AH + 5.2, 1.6, n=8)
    g.cylindre("Tole", 18.0, 15.0, AH + 5.2, AH + 5.9, 0.9, n=8)
    for dx in (-1.0, 1.0):
        for dy in (-1.0, 1.0):
            g.boite("Acier", 18 + dx - 0.1, 18 + dx + 0.1, 15 + dy - 0.1, 15 + dy + 0.1, AH, AH + 2.2, sans=("bas", "haut"))
    g.boite("Acier", 10.0, 12.2, 8.0, 9.6, AH, AH + 1.2, sans=("bas",))
    g.boite("Acier", 13.0, 14.6, 4.0, 5.4, AH, AH + 1.0, sans=("bas",))
    # passerelle grillagée à z 7 devant l'annexe, garde-corps
    PZ = 7.0
    g.boite("Acier", A0, A1 + 2.2, -1.7, 0.0, PZ - 0.15, PZ, sans=("arriere",))
    for x in [A0 + 0.1 + i * (A1 + 2.1 - A0) / 6 for i in range(7)]:
        g.boite("Acier", x - 0.05, x + 0.05, -1.7, -1.6, PZ, PZ + 1.1, sans=("arriere", "bas", "haut"))
    g.boite("Acier", A0, A1 + 2.2, -1.72, -1.6, PZ + 1.0, PZ + 1.1, sans=("arriere",))
    g.boite("Acier", A0, A1 + 2.2, -1.72, -1.6, PZ + 0.5, PZ + 0.56, sans=("arriere",))
    g.rayures(A0 + 0.1, A1 + 2.1, PZ - 0.15, PZ, -1.72, larg=0.4, horizontal=True)
    for x in (A0 + 0.3, 15.0, A1 + 1.9):
        g.tube("Acier", (x, -1.6, PZ - 0.15), (x, -0.05, PZ - 1.6), 0.06, 4)  # consoles
    # escalier sur le flanc +X : monte de y 13 (sol) à y 0 (z 7), marches de 0,5
    SX0, SX1 = A1 + 0.1, A1 + 2.2
    nm = 14
    for i in range(nm):
        y = 13.0 - (i + 1) * 13.0 / nm
        z = (i + 1) * PZ / nm
        g.boite("Acier", SX0, SX1, y, y + 13.0 / nm, z - 0.12, z, sans=("arriere",) if i else ())
    for x in (SX0, SX1 - 0.08):
        g.quad("Acier", [(x, 13.0, 0.0), (x, 0.0, PZ - 0.2), (x, 0.0, PZ + 0.0), (x, 13.0, 0.4)])
    g.tube("Acier", (SX1 - 0.05, 13.0, 1.1), (SX1 - 0.05, 0.0, PZ + 1.1), 0.05, 4)
    # ---------------- cheminées ----------------
    for cx in (-17.0, -9.0):
        cy = 28.0
        g.cylindre("Brique", cx, cy, H, 26.0, 1.8, n=8, haut=False)
        g.cylindre("Acier", cx, cy, 25.6, 26.4, 1.95, n=8)
        g.cylindre("Acier", cx, cy, 26.0, 36.0, 1.3, n=8, haut=False)
        g.cylindre("Acier", cx, cy, 31.0, 31.5, 1.42, n=8, haut=False)
        g.cylindre("Fond", cx, cy, 35.6, 36.0, 1.31, n=8)  # bouche noircie
        g.cylindre("Acier", cx, cy, 35.6, 36.2, 1.45, n=8, haut=False)
        # haubans
        for ang in (0.6, 2.6, 4.4):
            g.tube("Acier", (cx + 1.3 * math.cos(ang), cy + 1.3 * math.sin(ang), 31.2),
                   (cx + 6 * math.cos(ang), cy + 6 * math.sin(ang), H + hs - 1.5), 0.04, 4)
        # balise rouge sur une console
        g.boite("Acier", cx - 0.08, cx + 0.08, cy - 1.9, cy - 1.3, 35.9, 36.05)
        g.boite("Neon_Balise", cx - 0.2, cx + 0.2, cy - 2.1, cy - 1.7, 36.05, 36.45)
    # ---------------- usure (v2) : la ville basse rafistole ----------------
    # plaques de tôle rapiécées sur la façade et le flanc -X (posées un peu devant la tôle)
    # (hors de la porte de quai et de la zone de l'enseigne, z 11,2 à 14,6)
    for x0, x1, z0, z1 in ((-6.6, -3.4, 5.4, 8.4), (2.0, 6.4, 4.0, 6.2), (-1.2, 1.6, 6.4, 8.6)):
        g.boite("Rapiece", x0, x1, -0.05, 0.05, z0, z1, sans=("arriere", "bas"))
    for y0, y1, z0, z1 in ((4.0, 9.5, 6.0, 9.0), (18.0, 21.5, 3.6, 6.8), (25.0, 31.0, 9.5, 12.5)):
        g.boite("Rapiece", X0 - 0.12, X0 - 0.02, y0, y1, z0, z1, sans=("droite", "bas"))
    # coulures de rouille sous les tuyaux, la corniche et les colliers (triangles qui s'effilent vers le bas)
    for x, z, l, h in ((-2.0, 9.1, 1.6, 3.6), (3.5, 9.1, 1.2, 4.2), (-6.0, 9.0, 0.8, 3.4), (6.0, 9.0, 0.8, 3.0),
                       (15.75, 21.0, 0.8, 4.0), (12.25, 21.0, 0.8, 4.5), (12.3, 13.85, 1.0, 2.0)):  # tuyaux, corniches de l'annexe
        g.quad("Coulures", [(x - l / 2, -0.08, z), (x + l / 2, -0.08, z), (x + 0.08, -0.08, z - h), (x - 0.08, -0.08, z - h)])
    for y, l, h in ((6.0, 2.0, 6.0), (14.0, 1.2, 4.5), (22.0, 2.4, 7.0), (29.0, 1.4, 5.0)):
        g.quad("Coulures", [(X0 - 0.03, y + l / 2, H), (X0 - 0.03, y - l / 2, H), (X0 - 0.03, y - 0.08, H - h), (X0 - 0.03, y + 0.08, H - h)])
    # cabane de tôle bricolée sur le toit de l'annexe (silhouette rafistolée), avec son toit en pente
    CX0, CX1, CY0, CY1 = 9.0, 13.5, 12.0, 17.0
    g.boite("Rapiece", CX0, CX1, CY0, CY1, AH + 0.8, AH + 3.4, sans=("bas", "haut"))
    g.quad("Tole", [(CX0 - 0.4, CY0 - 0.4, AH + 3.9), (CX1 + 0.4, CY0 - 0.4, AH + 3.3), (CX1 + 0.4, CY1 + 0.4, AH + 3.3), (CX0 - 0.4, CY1 + 0.4, AH + 3.9)])
    g.quad("Neon_Fenetres", [(CX0 + 1.0, CY0 - 0.02, AH + 1.8), (CX0 + 2.2, CY0 - 0.02, AH + 1.8), (CX0 + 2.2, CY0 - 0.02, AH + 2.8), (CX0 + 1.0, CY0 - 0.02, AH + 2.8)])
    # câbles qui pendent : de l'annexe aux cheminées, et en travers de la façade (chaînettes à 8 segments)
    def cable(a, b, fleche):
        a, b = Vector(a), Vector(b)
        pts = [a.lerp(b, i / 8) - Vector((0, 0, fleche * 4 * (i / 8) * (1 - i / 8))) for i in range(9)]
        for p, q in zip(pts, pts[1:]):
            g.tube("Acier", p, q, 0.045, 4)
    cable((8.2, 2.0, 18.5), (-9.0, 26.6, 27.0), 2.5)
    cable((8.2, 6.0, 17.5), (-17.0, 26.4, 25.0), 3.0)
    cable((-21.6, -0.7, 14.2), (8.2, -0.7, 16.5), 1.6)
    cable((8.4, -0.4, 6.4), (22.2, -0.4, 6.0), 0.8)
    # ---------------- panneaux キケン : posés dans Roblox (Parts + SurfaceGui) ----------------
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
    return res


# --- rendus --------------------------------------------------------------------------------------------
def rendre(res, suffixe="v1"):
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE"
    w = sc.world or bpy.data.worlds.new("Monde")
    sc.world = w
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = _lin("1A0F3A")
    bg.inputs["Strength"].default_value = 1.0
    cr = bpy.data.collections.get("Rendu") or bpy.data.collections.new("Rendu")
    if cr.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(cr)
    for o in list(cr.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.exclude = lc.name not in (COLL, "Rendu")
    for o in bpy.context.scene.collection.objects:
        o.hide_render = True
    # sol, lune froide, lueur orange du four dans la niche (pour juger, pas exporté)
    me = bpy.data.meshes.new("Sol")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=60)
    bm.to_mesh(me)
    bm.free()
    sol = bpy.data.objects.new("Sol", me)
    ms = bpy.data.materials.get("Rendu_Sol") or bpy.data.materials.new("Rendu_Sol")
    ms.use_nodes = True
    b = next(n for n in ms.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = _lin("1C1D23")
    b.inputs["Roughness"].default_value = 0.35
    me.materials.append(ms)
    cr.objects.link(sol)
    for nom, typ, e, pos, rot, coul in (("Lune", "SUN", 1.2, (0, 0, 50), (0.7, 0.3, -0.6), "8FA8FF"),
                                         ("Four", "POINT", 3000, (-14.5, 3.0, 3.0), (0, 0, 0), "FF7A2F"),
                                         ("Rue", "AREA", 2500, (0, -25, 12), (1.2, 0, 0), "FF4FD8")):
        ld = bpy.data.lights.new(nom, typ)
        ld.energy = e
        ld.color = _lin(coul)[:3]
        if typ == "AREA":
            ld.size = 20
        lo = bpy.data.objects.new(nom, ld)
        lo.location = pos
        lo.rotation_euler = rot
        cr.objects.link(lo)
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    cam_d = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_d)
    cr.objects.link(cam)
    sc.camera = cam
    cam_d.lens = 30
    vues = [("face", (0, -60, 8), (0, 10, 12)), ("trois_quarts", (-45, -45, 12), (-2, 10, 12)),
            ("place", (30, -50, 2.5), (-4, 6, 12)), ("porte", (-12, -16, 2.5), (-14, 4, 4)),
            ("arriere", (40, 60, 30), (0, 15, 12))]
    sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
    for nom, pos, cible in vues:
        cam.location = pos
        cam.rotation_euler = (Vector(cible) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"usine_{nom}_{suffixe}.png")
        bpy.ops.render.render(write_still=True)


# --- export --------------------------------------------------------------------------------------------
def exporter(res):
    pieces = {}
    for o in res:
        bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo = [min(v[i] for v in bb) for i in range(3)]
        hi = [max(v[i] for v in bb) for i in range(3)]
        pieces[o.name] = {"centre": [(lo[i] + hi[i]) / 2 for i in range(3)], "taille": [hi[i] - lo[i] for i in range(3)],
                          "triangles": sum(len(p.vertices) - 2 for p in o.data.polygons),
                          "couleur": MATIERES[o.name[6:]][0], "matiere": MATIERES[o.name[6:]][1]}
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in res:
        o.select_set(True)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, "forge_usine.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, "forge_usine.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": pieces, "ancres": ANCRES}, f, indent=1, ensure_ascii=False)
    print(chemin, os.path.getsize(chemin))


def tout(suffixe="v1"):
    res = construire()
    rendre(res, suffixe)
    exporter(res)
    bpy.ops.wm.save_mainfile()
