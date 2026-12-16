# Machines et enseignes de la fonderie TETSU FORGE (Nexus, forge), modélisées dans Blender (T2c.19).
# Décor seulement (DA § 2.4 bis) : vu de la cour ou par la porte de quai, rien ne se visite.
#
# En arrière-plan (fichier Riftborn-modeles\nexus\forge-machines\forge-machines.blend, copie du rig R6) :
#   blender -b --disable-autoexec forge-machines.blend --python-expr "exec(open(r'<worktree>\tools\blender_forge_machines.py', encoding='utf-8').read()); tout()"
#
# 1 unité = 1 stud. Repère de chaque modèle : pivot au sol (z = 0), au milieu (x = 0), devant (y = 0) ; la face
# vue regarde -Y dans Blender (-Z dans Roblox, vers la place). Chaque modèle tient dans sa place libre
# (largeur L en x, profondeur P en y de 0 à P, hauteur H) : son centre au sol est en (0, P/2), donc
# pivot Roblox = ancre - (0, 0, P/2) dans le repère de l'usine (les ancres sont au centre de la place,
# au sol ; pour les enseignes, au milieu de la hauteur).
#
# Une MeshPart par matière et par groupe : le corps fixe (Corps) et les parties mobiles (Chariot, Creuset,
# Tete, Bras_1, Bras_2, Pince, Coeur), chacune avec son pivot (articulation) dans PIVOTS.
# Pas de textures : teinte et matière posées à l'import (MATIERES). Néons = MeshParts à part en Neon.
import bpy, bmesh, math, json, os
from mathutils import Vector, Matrix

OUTILS = os.path.dirname(r"C:\Users\alice\Documents\Roblox\Riftborn-forge-machines\tools\x")
GLYPHES_NEON = r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\forge-machines\police\neon_glyphes.json"
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\forge-machines"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\forge\rendus\R"
COLL = "ForgeMachines"

# couleur, matière Roblox, transparence
MATIERES = {
    "Acier": ("3B4252", "Metal", 0),
    "AcierUse": ("565E70", "Metal", 0),
    "Fonte": ("2A2C33", "Metal", 0),
    "Rouille": ("6E4A36", "CorrodedMetal", 0),
    "Brique": ("5A3226", "Brick", 0),
    "Peinture": ("7A5E22", "Metal", 0),      # jaune industriel sale, écaillé
    "Rayures": ("E0B020", "SmoothPlastic", 0),
    "Suie": ("1E1C1F", "Concrete", 0),
    "Caoutchouc": ("1C1D23", "SmoothPlastic", 0),
    "Verre": ("3A2A5C", "Glass", 0.45),
    "Huile": ("15181C", "Glass", 0),
    "Lame": ("8A92A0", "Metal", 0),
    "Cuir": ("3A2A22", "Fabric", 0),
    "Neon_Orange": ("FF7A2F", "Neon", 0),
    "Neon_Ambre": ("E8A05A", "Neon", 0),
    "Neon_Cyan": ("5CE1FF", "Neon", 0),
    "Neon_Violet": ("8A3FFF", "Neon", 0),
}

# place libre (L, P, H) de chaque modèle
PLACES = {
    "Four": (5, 5, 7.5), "Enclume": (6, 5, 7.5), "PontRoulant": (11.6, 5.4, 3.6), "Reacteur": (6, 5, 6.5),
    "MarteauPilon": (5, 5, 9), "BrasRobot": (4, 4, 7), "Cuve": (4, 4, 3.5), "Ratelier": (5, 1.2, 4.5),
    "Enseigne_Nom": (26, 1.2, 3.4), "Enseigne_Kana": (2.4, 1.0, 11.4),
}
ORDRE = ["Four", "Enclume", "PontRoulant", "Reacteur", "MarteauPilon", "BrasRobot", "Cuve", "Ratelier",
         "Enseigne_Nom", "Enseigne_Kana"]
DECALE = {}
_x = 0.0
for _m in ORDRE:
    DECALE[_m] = _x + PLACES[_m][0] / 2
    _x += PLACES[_m][0] + 8

# pivots des parties mobiles (repère du modèle, Blender) et mouvement conseillé (repère Roblox)
PIVOTS = {
    "PontRoulant": {"Chariot": (0, 2.7, 1.1), "Creuset": (0, 2.7, 1.1)},
    "MarteauPilon": {"Tete": (0, 2.5, 2.15)},
    "BrasRobot": {"Bras_1": (0, 2.0, 2.4), "Bras_2": (0, 2.6, 4.9), "Pince": (0, 0.6, 4.3)},
    "Reacteur": {"Coeur": (0, 2.5, 1.3)},
}


def _lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (1.0,)


def materiau(nom):
    h, kind, tr = MATIERES[nom]
    m = bpy.data.materials.get("Forge_" + nom) or bpy.data.materials.new("Forge_" + nom)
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
        b.inputs["Roughness"].default_value = 0.25 if kind == "Glass" else 0.75
        b.inputs["Metallic"].default_value = 0.6 if kind in ("Metal", "CorrodedMetal") else 0.0
        if tr:
            try:
                b.inputs["Alpha"].default_value = 1 - tr
                m.blend_method = "BLEND"
            except Exception:
                pass
        nt.links.new(b.outputs[0], out.inputs["Surface"])
    return m


# --- géométrie -----------------------------------------------------------------------------------------
class Machine:
    """Un bmesh par (groupe, matière)."""

    def __init__(self, nom):
        self.nom = nom
        self.bm = {}

    def _b(self, g, mat):
        k = (g, mat)
        if k not in self.bm:
            self.bm[k] = bmesh.new()
        return self.bm[k]

    def quad(self, mat, pts, g="Corps"):
        bm = self._b(g, mat)
        bm.faces.new([bm.verts.new(p) for p in pts])

    def boite(self, mat, x0, x1, y0, y1, z0, z1, g="Corps", sans=()):
        """Boîte alignée ; sans = faces omises parmi avant (-y), arriere, gauche (-x), droite, bas, haut."""
        bm = self._b(g, mat)
        v = [bm.verts.new(p) for p in ((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                                         (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))]
        faces = {"avant": (0, 1, 5, 4), "droite": (1, 2, 6, 5), "arriere": (2, 3, 7, 6), "gauche": (3, 0, 4, 7),
                 "haut": (4, 5, 6, 7), "bas": (0, 3, 2, 1)}
        for k, f in faces.items():
            if k not in sans:
                bm.faces.new([v[i] for i in f])

    def poutre(self, mat, a, b, larg, ep, g="Corps", cote=(1, 0, 0), bouts=True):
        """Boîte orientée de a à b : largeur `larg` le long de `cote`, épaisseur `ep`."""
        bm = self._b(g, mat)
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        u = Vector(cote)
        u = (u - d * u.dot(d)).normalized()
        w = d.cross(u)
        cs = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        ra = [bm.verts.new(a + u * (sx * larg / 2) + w * (sy * ep / 2)) for sx, sy in cs]
        rb = [bm.verts.new(b + u * (sx * larg / 2) + w * (sy * ep / 2)) for sx, sy in cs]
        for j in range(4):
            k = (j + 1) % 4
            bm.faces.new((ra[j], ra[k], rb[k], rb[j]))
        if bouts:
            bm.faces.new(list(reversed(ra)))
            bm.faces.new(rb)

    def cyl(self, mat, a, b, r, n=8, g="Corps", r2=None, bas=True, haut=True, tour=0.0):
        """Cylindre (ou tronc de cône si r2) à n faces de a à b."""
        bm = self._b(g, mat)
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        ref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
        u = d.cross(ref).normalized()
        w = d.cross(u)
        if abs(d.z) >= 0.9:  # axe vertical : u = x, w = y (face plate devant avec tour = pi/n)
            u, w = Vector((1, 0, 0)), Vector((0, 1, 0)) * (1 if d.z > 0 else -1)
        r2 = r if r2 is None else r2
        ang = [tour + 2 * math.pi * i / n for i in range(n)]
        ra = [bm.verts.new(a + (u * math.cos(t) + w * math.sin(t)) * r) for t in ang]
        rb = [bm.verts.new(b + (u * math.cos(t) + w * math.sin(t)) * r2) for t in ang]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((ra[i], ra[j], rb[j], rb[i]))
        if bas and r > 0.001:
            bm.faces.new(list(reversed(ra)))
        if haut and r2 > 0.001:
            bm.faces.new(rb)

    def vcyl(self, mat, cx, cy, z0, z1, r, n=8, g="Corps", r2=None, bas=True, haut=True, plat=True):
        """Cylindre vertical ; plat = une face plate tournée vers -Y (devant)."""
        self.cyl(mat, (cx, cy, z0), (cx, cy, z1), r, n, g, r2, bas, haut, tour=(-math.pi / n if plat else 0.0) - math.pi / 2)

    def disque(self, mat, cx, cy, z, r, n=8, g="Corps"):
        """Disque horizontal (face vers le haut), à face plate devant."""
        bm = self._b(g, mat)
        t0 = -math.pi / 2 - math.pi / n
        bm.faces.new([bm.verts.new((cx + r * math.cos(t0 + 2 * math.pi * i / n), cy + r * math.sin(t0 + 2 * math.pi * i / n), z)) for i in range(n)])

    def tube(self, mat, pts, r, g="Corps", n=6):
        for p, q in zip(pts, pts[1:]):
            self.cyl(mat, p, q, r, n, g, bas=False, haut=False)

    def chainette(self, mat, a, b, fleche, r, g="Corps", seg=6):
        a, b = Vector(a), Vector(b)
        pts = [a.lerp(b, i / seg) - Vector((0, 0, fleche * 4 * (i / seg) * (1 - i / seg))) for i in range(seg + 1)]
        self.tube(mat, pts, r, g, n=4)

    def plaque(self, mat, x0, x1, z0, z1, y, g="Corps"):
        """Plaque plate dans le plan y, face vers -Y (rouille, suie, écran)."""
        self.quad(mat, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], g)

    def plaque_x(self, mat, y0, y1, z0, z1, x, vers_plus=True, g="Corps"):
        """Plaque plate dans le plan x, face vers +X (ou -X)."""
        if vers_plus:
            self.quad(mat, [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], g)
        else:
            self.quad(mat, [(x, y1, z0), (x, y0, z0), (x, y0, z1), (x, y1, z1)], g)


# --- les machines ----------------------------------------------------------------------------------------
def four():
    """Four à creuset en briques réfractaires cerclées d'acier, bouche orange, bec qui verse dans une rigole.
    Haut de 6 au plus (le creuset du pont roulant passe au-dessus)."""
    m = Machine("Four")
    cy = 2.7
    m.boite("Acier", -2.3, 2.3, 0.55, 4.8, 0, 0.45, sans=("bas",))
    m.vcyl("Brique", 0, cy, 0.45, 4.2, 1.85, bas=False, haut=False)
    for z0 in (1.1, 3.35):
        m.vcyl("Acier", 0, cy, z0, z0 + 0.25, 1.93, bas=False, haut=False)
    # joint rougeoyant sous la hotte, hotte rouillée, conduit court avec chapeau
    m.vcyl("Neon_Ambre", 0, cy, 4.2, 4.32, 1.86, bas=False, haut=False)
    m.vcyl("Rouille", 0, cy, 4.32, 5.3, 1.98, r2=0.62, bas=True, haut=False)
    m.vcyl("Acier", 0, cy, 5.3, 5.75, 0.55, bas=False, haut=False)
    m.vcyl("Acier", 0, cy, 5.75, 6.0, 0.95, r2=0.2, bas=True, haut=True)
    m.vcyl("Suie", 0, cy, 5.62, 5.75, 0.57, bas=False, haut=True)
    # bouche du four (face avant de l'octogone en y = cy - 1,85 cos 22,5°)
    yf = cy - 1.85 * math.cos(math.pi / 8)
    m.plaque("Neon_Orange", -0.62, 0.62, 1.85, 2.85, yf - 0.02)
    m.boite("Fonte", -0.95, 0.95, yf - 0.22, yf + 0.05, 2.85, 3.15)
    for x0, x1 in ((-0.95, -0.62), (0.62, 0.95)):
        m.boite("Fonte", x0, x1, yf - 0.22, yf + 0.05, 1.7, 2.85, sans=("arriere",))
    # suie au-dessus de la bouche et traînées sur les briques
    m.quad("Suie", [(-0.85, yf - 0.03, 3.15), (0.85, yf - 0.03, 3.15), (0.45, yf - 0.03, 4.15), (-0.5, yf - 0.03, 4.15)])
    # bec verseur, métal en fusion qui coule dans la rigole
    m.boite("Fonte", -0.32, 0.32, 0.22, yf, 1.62, 1.85, sans=("arriere",))
    m.boite("Fonte", -0.32, 0.32, 0.22, 0.32, 1.85, 2.0, sans=("bas",))
    m.quad("Neon_Orange", [(-0.2, 0.34, 1.87), (0.2, 0.34, 1.87), (0.2, yf, 1.87), (-0.2, yf, 1.87)])
    m.boite("Neon_Orange", -0.08, 0.08, 0.3, 0.46, 0.22, 1.63, sans=("haut", "bas"))
    # rigole au sol, en U, pleine de métal en fusion
    m.boite("Fonte", -2.45, 2.45, 0.02, 0.66, 0, 0.12, sans=("bas",))
    m.boite("Fonte", -2.45, 2.45, 0.02, 0.14, 0.12, 0.34, sans=("bas",))
    m.boite("Fonte", -2.45, 2.45, 0.54, 0.66, 0.12, 0.34, sans=("bas",))
    m.quad("Neon_Orange", [(-2.4, 0.14, 0.26), (2.4, 0.14, 0.26), (2.4, 0.54, 0.26), (-2.4, 0.54, 0.26)])
    # cadran de température (écran cyan) sur le flanc droit, tuyaux d'air à gauche
    m.boite("Acier", 1.75, 2.35, 1.35, 2.05, 2.3, 3.3, sans=("gauche",))
    m.plaque("Neon_Cyan", 1.86, 2.24, 2.55, 3.05, 1.33)
    m.tube("Acier", [(-1.5, 3.9, 1.6), (-2.25, 4.5, 1.6), (-2.25, 4.5, 5.6)], 0.17)
    m.tube("Rouille", [(-1.7, 1.6, 0.8), (-2.3, 1.2, 0.8), (-2.3, 1.2, 0.45)], 0.14)
    # plaques de rouille et rapiéçage sur les cerclages
    for a in (0.6, 2.3, 3.9):
        x, y = 1.94 * math.cos(a), cy - 1.94 * math.sin(a)
        m.cyl("Rouille", (x, y, 1.0), (x * 1.01, y, 1.6), 0.28, 4, bas=False, haut=False)
    return m


def enclume():
    """Poste du forgeron : enclume sur billot, lingot chauffé à blanc, pinces, établi et panneau d'outils,
    lampe d'atelier au mur. Haut de 5,4 au plus (le creuset passe au-dessus)."""
    m = Machine("Enclume")
    cx, cy = -0.4, 2.2
    m.boite("Acier", cx - 1.15, cx + 1.15, cy - 0.85, cy + 0.85, 0, 0.2, sans=("bas",))
    # billot octogonal cerclé, enclume à pied évasé, table, bigorne pointue et talon
    m.vcyl("Fonte", cx, cy, 0.2, 1.35, 0.78, bas=False)
    for z0 in (0.35, 1.05):
        m.vcyl("Rouille", cx, cy, z0, z0 + 0.14, 0.82, bas=False, haut=False)
    m.boite("Fonte", cx - 0.7, cx + 0.7, cy - 0.5, cy + 0.5, 1.35, 1.6, sans=("bas",))
    m.boite("Fonte", cx - 0.36, cx + 0.36, cy - 0.32, cy + 0.32, 1.6, 2.02, sans=("bas", "haut"))
    m.boite("Fonte", cx - 1.0, cx + 0.95, cy - 0.45, cy + 0.45, 2.02, 2.58)
    m.cyl("Fonte", (cx - 1.0, cy, 2.36), (cx - 2.2, cy, 2.56), 0.3, 6, r2=0.02, bas=False)
    m.boite("Fonte", cx + 0.95, cx + 1.4, cy - 0.28, cy + 0.28, 2.28, 2.58, sans=("gauche",))
    m.boite("AcierUse", cx - 1.0, cx + 0.95, cy - 0.45, cy + 0.45, 2.58, 2.62, sans=("bas",))
    # lingot chauffé à blanc et pinces qui le tiennent
    m.boite("Neon_Orange", cx - 0.35, cx + 0.5, cy - 0.15, cy + 0.15, 2.62, 2.78, sans=("bas",))
    for dy in (-0.07, 0.07):
        m.cyl("Acier", (cx + 0.45, cy + dy, 2.74), (cx + 1.9, cy + dy * 6, 1.05), 0.045, 4, bas=False, haut=False)
    # établi au fond, panneau d'outils, marteaux accrochés
    y0, y1 = 3.9, 4.85
    m.boite("Acier", -2.85, 2.85, y0, y1, 2.35, 2.5)
    for x in (-2.75, 2.65):
        for y in (y0 + 0.08, y1 - 0.12):
            m.boite("Acier", x, x + 0.1, y, y + 0.08, 0, 2.35, sans=("bas", "haut"))
    m.boite("Rouille", -2.8, 2.8, y0 + 0.1, y1 - 0.05, 0.55, 0.65)
    m.plaque("Rouille", -2.85, 2.85, 2.5, 5.0, y1)
    for i, x in enumerate((-2.2, -1.5, -0.8, 0.6, 1.3)):
        hz = 4.3 - 0.25 * (i % 2)
        m.boite("Cuir", x - 0.04, x + 0.04, y1 - 0.1, y1 - 0.02, hz - 1.1, hz)
        m.boite("Fonte", x - 0.22, x + 0.22, y1 - 0.16, y1 - 0.02, hz - 0.05, hz + 0.2)
    # bac de lingots refroidis (un encore ambre), outils sur l'établi
    m.boite("Rouille", 1.5, 2.8, 0.35, 1.45, 0, 0.7, sans=("bas", "haut"))
    m.quad("Fonte", [(1.5, 0.35, 0.55), (2.8, 0.35, 0.55), (2.8, 1.45, 0.55), (1.5, 1.45, 0.55)])
    for i in range(3):
        mat = "Neon_Ambre" if i == 1 else "Fonte"
        m.boite(mat, 1.65 + i * 0.38, 1.95 + i * 0.38, 0.6, 1.2, 0.55, 0.72, sans=("bas",))
    m.boite("Fonte", -2.3, -1.6, 4.1, 4.5, 2.5, 2.8)
    m.boite("Acier", 0.4, 1.6, 4.2, 4.6, 2.5, 2.62)
    # lampe d'atelier au mur (ambre), avec son bras
    m.cyl("Acier", (1.9, y1, 4.6), (1.9, 4.1, 4.9), 0.05, 4, bas=False, haut=False)
    m.vcyl("Acier", 1.9, 4.1, 4.7, 5.1, 0.55, r2=0.15, bas=False, haut=True)
    m.vcyl("Neon_Ambre", 1.9, 4.1, 4.68, 4.7, 0.5, bas=True, haut=False)
    # suie sur le panneau au-dessus de l'enclume
    m.quad("Suie", [(-1.4, y1 - 0.01, 2.5), (0.6, y1 - 0.01, 2.5), (0.2, y1 - 0.01, 4.6), (-1.0, y1 - 0.01, 4.6)])
    return m


def pont_roulant():
    """Pont roulant suspendu sous une poutre en I le long de x (porte de quai). Le chariot roule sous la poutre ;
    le creuset pend à ses chaînes, rempli de métal en fusion. z = 0 : bas du creuset (6,4 dans l'usine) ;
    plafond de la niche en z = 3,6."""
    m = Machine("PontRoulant")
    cy = 2.7
    L = 5.75
    # poutre en I et suspentes au plafond
    m.boite("Acier", -L, L, cy - 0.5, cy + 0.5, 2.85, 3.0)
    m.boite("Acier", -L, L, cy - 0.08, cy + 0.08, 2.15, 2.85, sans=("haut", "bas"))
    m.boite("Acier", -L, L, cy - 0.5, cy + 0.5, 2.0, 2.15)
    for x in (-4.8, 0.0, 4.8):
        m.boite("AcierUse", x - 0.08, x + 0.08, cy - 0.08, cy + 0.08, 3.0, 3.55, sans=("bas",))
        m.boite("AcierUse", x - 0.3, x + 0.3, cy - 0.3, cy + 0.3, 3.5, 3.6, sans=("haut",))
    # butées rayées aux deux bouts, rouille sous la poutre
    for x0, x1 in ((-L, -L + 0.3), (L - 0.3, L)):
        m.boite("Rayures", x0, x1, cy - 0.45, cy + 0.45, 1.55, 2.0, sans=("haut",))
    m.plaque("Rouille", -3.4, -1.6, 2.18, 2.82, cy - 0.09)
    m.plaque("Rouille", 2.2, 3.1, 2.18, 2.82, cy - 0.09)
    # rayures sur l'âme de la poutre
    for x in (-2.6, 1.0, 4.0):
        m.quad("Rayures", [(x, cy - 0.09, 2.18), (x + 0.3, cy - 0.09, 2.18), (x + 0.6, cy - 0.09, 2.82), (x + 0.3, cy - 0.09, 2.82)])
    # ---- Chariot (roule le long de x) ----
    g = "Chariot"
    for y0, y1 in ((cy - 0.65, cy - 0.52), (cy + 0.52, cy + 0.65)):
        m.boite("Acier", -0.85, 0.85, y0, y1, 1.4, 2.4, g)
    for x in (-0.55, 0.55):
        m.cyl("Fonte", (x, cy - 0.5, 2.25), (x, cy + 0.5, 2.25), 0.16, 6, g)
    m.boite("Peinture", -0.75, 0.75, cy - 0.52, cy + 0.52, 1.1, 1.75, g)
    m.cyl("Fonte", (-0.95, cy, 1.45), (0.95, cy, 1.45), 0.3, 8, g)  # tambour du palan
    m.boite("Rayures", -0.76, 0.76, cy - 0.53, cy - 0.5, 1.15, 1.25, g, sans=("arriere",))
    m.boite("Neon_Ambre", 0.45, 0.65, cy - 0.6, cy - 0.5, 1.55, 1.68, g)  # voyant de marche
    m.boite("Acier", -0.25, 0.25, cy - 0.25, cy + 0.25, 1.0, 1.1, g)
    # ---- Creuset (pend au chariot ; pivot au crochet du palan) ----
    g = "Creuset"
    for x in (-0.14, 0.14):
        m.cyl("Acier", (x, cy, 1.05), (x * 0.5, cy, 0.95), 0.04, 4, g, bas=False, haut=False)
    m.boite("Fonte", -0.16, 0.16, cy - 0.1, cy + 0.1, 0.82, 0.97, g)
    for s in (-1, 1):
        m.cyl("Acier", (0, cy, 0.85), (s * 0.75, cy, 0.48), 0.045, 4, g, bas=False, haut=False)
        m.cyl("Fonte", (s * 0.68, cy, 0.48), (s * 0.85, cy, 0.48), 0.11, 6, g)
    m.vcyl("Brique", 0, cy, 0.04, 0.7, 0.5, r2=0.72, bas=True, haut=False, g=g)
    m.vcyl("Fonte", 0, cy, 0.62, 0.76, 0.75, bas=False, haut=False, g=g)
    m.disque("Neon_Orange", 0, cy, 0.66, 0.68, g=g)
    m.vcyl("Fonte", 0, cy, 0.0, 0.08, 0.42, bas=True, haut=False, g=g)
    m.boite("Fonte", -0.12, 0.12, cy - 0.95, cy - 0.68, 0.6, 0.72, g)  # bec
    m.quad("Neon_Orange", [(-0.08, cy - 0.93, 0.73), (0.08, cy - 0.93, 0.73), (0.08, cy - 0.7, 0.73), (-0.08, cy - 0.7, 0.73)], g)
    return m


def reacteur():
    """Réacteur de faille : cuve vitrée où tourne une énergie violette (Coeur), cage d'acier, console cyan,
    câbles vers le four. Seul élément violet de la forge."""
    m = Machine("Reacteur")
    cy = 2.5
    m.vcyl("Acier", 0, cy, 0, 0.5, 2.0, bas=False)
    m.vcyl("Rayures", 0, cy, 0.3, 0.45, 2.03, bas=False, haut=False)
    m.vcyl("Fonte", 0, cy, 0.5, 1.3, 1.5, bas=False)
    m.vcyl("Verre", 0, cy, 1.3, 4.8, 1.3, bas=False, haut=False)
    for i in range(6):
        a = 2 * math.pi * i / 6 + math.pi / 6
        x, y = 1.42 * math.cos(a), cy + 1.42 * math.sin(a)
        m.boite("AcierUse", x - 0.08, x + 0.08, y - 0.08, y + 0.08, 1.3, 4.8, sans=("haut", "bas"))
    m.vcyl("Fonte", 0, cy, 4.8, 5.4, 1.5)
    m.vcyl("Acier", 0, cy, 5.4, 5.9, 1.45, r2=0.55)
    m.vcyl("Acier", 0, cy, 5.9, 6.4, 0.3)
    m.vcyl("Rouille", 0, cy, 5.0, 5.4, 1.52, bas=False, haut=False)
    m.disque("Neon_Violet", 0, cy, 1.33, 0.85)  # lueur au fond de la cuve
    # bague violette sous le couvercle (fuite d'énergie)
    m.vcyl("Neon_Violet", 0, cy, 4.75, 4.8, 1.32, bas=False, haut=False)
    # ---- Coeur (tourne autour de Y) : colonne et deux spirales ----
    g = "Coeur"
    m.vcyl("Neon_Violet", 0, cy, 1.34, 4.76, 0.2, n=6, g=g, bas=False, haut=False)
    for k in range(2):
        pts = []
        for i in range(17):
            t = i / 16
            a = k * math.pi + t * 2 * 2 * math.pi
            rr = 0.55 + 0.35 * math.sin(t * math.pi)
            pts.append((rr * math.cos(a), cy + rr * math.sin(a), 1.45 + t * 3.2))
        m.tube("Neon_Violet", pts, 0.07, g)
    # câbles qui sortent du couvercle et filent au sol vers l'arrière (vers le four)
    for dx in (-0.5, 0.5):
        m.tube("Caoutchouc", [(dx, cy + 0.3, 6.2), (dx * 1.4, cy + 1.6, 6.0), (dx * 1.6, cy + 2.2, 4.5),
                               (dx * 1.6, cy + 2.2, 0.15), (dx * 1.8, 4.85, 0.12)], 0.11)
    # console à droite : pupitre incliné avec écran cyan
    m.boite("Acier", 1.95, 2.9, 1.7, 2.7, 0, 1.15, sans=("bas",))
    m.quad("Acier", [(1.95, 1.7, 1.15), (2.9, 1.7, 1.15), (2.9, 2.2, 1.45), (1.95, 2.2, 1.45)])
    m.quad("Neon_Cyan", [(2.05, 1.76, 1.2), (2.8, 1.76, 1.2), (2.8, 2.14, 1.42), (2.05, 2.14, 1.42)])
    m.boite("Acier", 1.95, 2.9, 2.2, 2.7, 1.15, 1.45, sans=("bas",))
    m.tube("Caoutchouc", [(2.4, 2.6, 1.0), (1.8, 2.9, 0.6), (1.4, 2.8, 0.6)], 0.06)
    m.plaque("Rouille", 2.0, 2.5, 0.2, 0.8, 1.69)
    # tuyau de purge à gauche
    m.tube("Acier", [(-1.5, cy, 5.1), (-2.2, cy, 5.1), (-2.2, cy, 0.1)], 0.14)
    return m


def marteau_pilon():
    """Marteau-pilon à vapeur : deux colonnes, traverse, cylindre ; la Tete (masse et tige) frappe un lingot
    orange sur la chabotte. Tete au repos posée sur le lingot (pivot sous la panne, z = 2,15)."""
    m = Machine("MarteauPilon")
    cy = 2.5
    m.boite("Acier", -2.4, 2.4, 0.3, 4.7, 0, 0.4, sans=("bas",))
    m.quad("Rayures", [(-2.35, 0.29, 0.05), (2.35, 0.29, 0.05), (2.35, 0.29, 0.35), (-2.35, 0.29, 0.35)])
    for s in (-1, 1):
        x0, x1 = (1.3, 1.9) if s > 0 else (-1.9, -1.3)
        m.boite("Acier", x0, x1, cy - 0.7, cy + 0.7, 0.4, 7.0, sans=("bas", "haut"))
        m.boite("AcierUse", x0 - 0.12, x1 + 0.12, cy - 0.82, cy + 0.82, 0.4, 1.0, sans=("bas",))
        # rayures jaunes et noires au pied des colonnes
        for z in (1.2, 1.75):
            m.quad("Rayures", [(x0, cy - 0.71, z), (x1, cy - 0.71, z + 0.35), (x1, cy - 0.71, z + 0.6), (x0, cy - 0.71, z + 0.25)])
        m.plaque("Rouille", x0 + 0.05, x1 - 0.1, 3.4 + s * 0.6, 4.6 + s * 0.6, cy - 0.71)
    m.boite("Acier", -2.15, 2.15, cy - 0.85, cy + 0.85, 7.0, 7.8)
    m.plaque("Suie", -1.2, 1.2, 7.05, 7.75, cy - 0.86)
    m.vcyl("Fonte", 0, cy, 7.8, 8.8, 0.82, bas=False)
    m.vcyl("Rouille", 0, cy, 8.8, 9.0, 0.9)
    m.vcyl("Acier", 0, cy, 8.2, 8.35, 0.86, bas=False, haut=False)
    m.tube("Acier", [(0.7, cy + 0.4, 8.4), (2.1, cy + 1.9, 8.4), (2.1, cy + 1.9, 0.4)], 0.15)
    m.vcyl("Neon_Ambre", -1.7, cy - 0.6, 7.8, 8.0, 0.12, n=6)  # feu de marche sur la traverse
    # manomètre cyan sur la colonne droite
    m.boite("Acier", 1.9, 2.3, cy - 0.3, cy + 0.3, 3.0, 3.6, sans=("gauche",))
    m.plaque_x("Neon_Cyan", cy - 0.22, cy + 0.22, 3.1, 3.5, 2.31, vers_plus=True)
    # chabotte, matrice basse, lingot
    m.boite("Fonte", -1.05, 1.05, cy - 0.9, cy + 0.9, 0.4, 1.4, sans=("bas",))
    m.boite("AcierUse", -0.7, 0.7, cy - 0.6, cy + 0.6, 1.4, 1.8, sans=("bas",))
    m.boite("Neon_Orange", -0.45, 0.45, cy - 0.3, cy + 0.3, 1.8, 2.15, sans=("bas",))
    # ---- Tete : panne, masse, tige ----
    g = "Tete"
    m.boite("AcierUse", -0.7, 0.7, cy - 0.6, cy + 0.6, 2.15, 2.5, g)
    m.boite("Peinture", -1.15, 1.15, cy - 0.62, cy + 0.62, 2.5, 4.3, g)
    m.quad("Rayures", [(-1.15, cy - 0.63, 3.45), (1.15, cy - 0.63, 3.45), (1.15, cy - 0.63, 3.75), (-1.15, cy - 0.63, 3.75)], g)
    m.quad("Rouille", [(-0.9, cy - 0.63, 2.6), (-0.2, cy - 0.63, 2.6), (-0.4, cy - 0.63, 3.3), (-0.9, cy - 0.63, 3.2)], g)
    m.vcyl("AcierUse", 0, cy, 4.3, 7.05, 0.2, n=6, g=g, bas=False, haut=False)
    return m


def bras_robot():
    """Bras robotisé industriel (un seul) : socle et tourelle fixes, Bras_1 (épaule), Bras_2 (coude), Pince
    (poignet) qui tient une lame encore orange. Le bras tend la pince vers l'avant (-Y)."""
    m = Machine("BrasRobot")
    cy = 2.0
    m.vcyl("Acier", 0, cy, 0, 0.25, 1.35)
    m.vcyl("Rayures", 0, cy, 0.05, 0.2, 1.37, bas=False, haut=False)
    m.vcyl("Peinture", 0, cy, 0.25, 1.25, 0.78, r2=0.7, bas=False)
    m.boite("Peinture", -0.6, 0.6, cy - 0.6, cy + 0.6, 1.25, 1.95)
    for s in (-1, 1):
        m.boite("Acier", s * 0.45 - 0.08, s * 0.45 + 0.08, cy - 0.45, cy + 0.45, 1.85, 2.75)
    m.boite("Neon_Cyan", -0.2, 0.2, cy - 0.81, cy - 0.76, 0.6, 0.8, sans=("arriere",))  # voyant d'état
    m.plaque("Rouille", -0.55, 0.1, 1.35, 1.85, cy - 0.61)
    m.tube("Caoutchouc", [(0.3, cy + 0.6, 1.5), (0.6, cy + 1.3, 0.7), (0.6, cy + 1.95, 0.1)], 0.09)
    # ---- Bras_1 : épaule (0, 2, 2,4) -> coude (0, 2,6, 4,9) ----
    g = "Bras_1"
    S, C = Vector((0, 2.0, 2.4)), Vector((0, 2.6, 4.9))
    m.cyl("Acier", (-0.36, S.y, S.z), (0.36, S.y, S.z), 0.4, 8, g)
    m.poutre("Peinture", S + Vector((0, 0, 0.2)), C - Vector((0, 0.05, 0.25)), 0.62, 0.55, g)
    m.poutre("Rayures", S + Vector((0, -0.05, 0.9)), S + Vector((0, 0.02, 1.15)), 0.64, 0.57, g)
    m.tube("Caoutchouc", [(0.36, S.y + 0.25, S.z + 0.2), (0.4, C.y + 0.3, C.z - 0.4)], 0.06, g)
    # ---- Bras_2 : coude -> poignet (0, 0,6, 4,3) ----
    g = "Bras_2"
    P = Vector((0, 0.6, 4.3))
    m.cyl("Acier", (-0.33, C.y, C.z), (0.33, C.y, C.z), 0.34, 8, g)
    m.boite("Fonte", -0.3, 0.3, C.y + 0.15, C.y + 0.75, C.z - 0.25, C.z + 0.25, g)  # moteur au dos du coude
    m.poutre("Peinture", C + Vector((0, -0.2, 0)), P + Vector((0, 0.15, 0.05)), 0.48, 0.42, g)
    m.plaque_x("Rouille", 1.3, 1.9, 4.45, 4.75, 0.25, vers_plus=True, g=g)
    # ---- Pince : poignet, mâchoires, lame orange tenue pointe en bas ----
    g = "Pince"
    m.vcyl("Acier", P.x, P.y, P.z - 0.3, P.z + 0.05, 0.24, g=g)
    m.boite("Fonte", -0.3, 0.3, P.y - 0.2, P.y + 0.2, P.z - 0.62, P.z - 0.3, g)
    for s in (-1, 1):
        m.boite("AcierUse", s * 0.12 - 0.06, s * 0.12 + 0.06, P.y - 0.14, P.y + 0.14, P.z - 1.08, P.z - 0.62, g)
    m.boite("Fonte", -0.04, 0.04, P.y - 0.08, P.y + 0.08, P.z - 1.0, P.z - 0.7, g)  # soie
    m.quad("Neon_Orange", [(0, P.y - 0.15, P.z - 1.0), (0, P.y + 0.15, P.z - 1.0), (0, P.y + 0.12, P.z - 2.5), (0, P.y, P.z - 2.75)], g)
    m.quad("Neon_Orange", [(0, P.y + 0.15, P.z - 1.0), (0, P.y - 0.15, P.z - 1.0), (0, P.y, P.z - 2.75), (0, P.y + 0.12, P.z - 2.5)], g)
    m.boite("Neon_Orange", -0.025, 0.025, P.y - 0.15, P.y + 0.15, P.z - 2.5, P.z - 1.0, g, sans=("haut", "bas"))
    return m


def cuve():
    """Cuve de trempe : bac d'huile sombre, une lame orange plongée à moitié (lueur ambre à la surface), pinces
    pendues à une barre, vanne de vidange. La fumée est ajoutée dans Roblox (surface en z = 2,15)."""
    m = Machine("Cuve")
    cy = 2.0
    for x in (-1.5, 1.5):
        for y in (cy - 1.5, cy + 1.5):
            m.boite("Acier", x - 0.15, x + 0.15, y - 0.15, y + 0.15, 0, 0.3, sans=("bas",))
    m.boite("Fonte", -1.7, 1.7, cy - 1.7, cy + 1.7, 0.3, 2.25, sans=("haut",))
    for x in (-1.7, 1.7):  # cornières aux angles
        for y in (cy - 1.7, cy + 1.7):
            m.boite("AcierUse", x - 0.1, x + 0.1, y - 0.1, y + 0.1, 0.3, 2.2, sans=("bas", "haut"))
    # rouille par plaques et coulures sous le rebord, rapiéçage boulonné
    m.quad("Rouille", [(-0.4, cy - 1.71, 2.2), (0.9, cy - 1.71, 2.2), (0.6, cy - 1.71, 1.2), (0.0, cy - 1.71, 0.7)])
    m.quad("Rouille", [(1.0, cy - 1.71, 0.4), (1.55, cy - 1.71, 0.4), (1.55, cy - 1.71, 1.1), (1.1, cy - 1.71, 0.9)])
    m.plaque_x("Rouille", cy - 1.2, cy + 0.4, 0.5, 1.5, 1.71, vers_plus=True)
    m.plaque_x("Rouille", cy - 0.2, cy + 1.3, 1.2, 2.2, -1.71, vers_plus=False)
    m.boite("Acier", -1.35, -0.45, cy - 1.76, cy - 1.7, 0.45, 0.85, sans=("arriere",))
    for z in (0.9, 1.6):
        m.boite("Acier", -1.74, 1.74, cy - 1.74, cy + 1.74, z, z + 0.14, sans=("haut", "bas"))
    for x0, x1, y0, y1 in ((-1.78, 1.78, cy - 1.78, cy - 1.6), (-1.78, 1.78, cy + 1.6, cy + 1.78),
                           (-1.78, -1.6, cy - 1.6, cy + 1.6), (1.6, 1.78, cy - 1.6, cy + 1.6)):
        m.boite("AcierUse", x0, x1, y0, y1, 2.2, 2.36, sans=("bas",))
    m.quad("Rayures", [(-1.6, cy - 1.79, 2.22), (1.6, cy - 1.79, 2.22), (1.6, cy - 1.79, 2.34), (-1.6, cy - 1.79, 2.34)])
    m.quad("Huile", [(-1.6, cy - 1.6, 2.15), (1.6, cy - 1.6, 2.15), (1.6, cy + 1.6, 2.15), (-1.6, cy + 1.6, 2.15)])
    m.quad("Suie", [(-1.6, cy - 1.71, 0.4), (-0.6, cy - 1.71, 0.4), (-0.9, cy - 1.71, 2.1), (-1.6, cy - 1.71, 2.1)])
    # lame plongée et sa lueur sur l'huile, pinces qui la tiennent
    a, b = Vector((0.2, cy - 0.1, 1.9)), Vector((0.75, cy - 0.65, 2.95))
    m.poutre("Neon_Orange", a, b, 0.22, 0.04, cote=(1, 1, 0))
    m.quad("Neon_Ambre", [(-0.05, cy - 0.45, 2.16), (0.6, cy - 0.45, 2.16), (0.6, cy + 0.2, 2.16), (-0.05, cy + 0.2, 2.16)])
    for d in (-0.06, 0.06):
        m.cyl("Acier", (0.75 + d, cy - 0.65, 2.95), (1.35 + d, cy - 1.25, 3.3), 0.04, 4, bas=False, haut=False)
    # potence arrière avec des pinces pendues
    for x in (-1.75, 1.75):
        m.boite("Acier", x - 0.07, x + 0.07, cy + 1.75, cy + 1.89, 0.3, 3.45, sans=("bas",))
    m.boite("Acier", -1.82, 1.82, cy + 1.75, cy + 1.89, 3.3, 3.45)
    for x in (-1.1, -0.6, 0.5):
        m.cyl("Fonte", (x, cy + 1.7, 3.3), (x - 0.05, cy + 1.68, 2.5), 0.035, 4, bas=False, haut=False)
        m.cyl("Fonte", (x + 0.1, cy + 1.7, 3.3), (x + 0.15, cy + 1.68, 2.5), 0.035, 4, bas=False, haut=False)
    # vanne de vidange sur le côté droit
    m.cyl("Acier", (1.7, cy - 0.6, 0.6), (1.9, cy - 0.6, 0.6), 0.12, 6, bas=False)
    m.cyl("Rayures", (1.9, cy - 0.6, 0.6), (1.96, cy - 0.6, 0.6), 0.26, 6)
    return m


def ratelier():
    """Râtelier d'armes plaqué contre le mur (y = 1,2) : cadre d'acier, lames forgées rangées pointe en bas,
    une encore orange au bout, une étiquette cyan."""
    m = Machine("Ratelier")
    yw = 1.2
    for x in (-2.3, 2.3):
        m.boite("Acier", x - 0.08, x + 0.08, 0.75, yw - 0.02, 0, 4.3, sans=("bas",))
        m.boite("Acier", x - 0.15, x + 0.15, yw - 0.06, yw, 0.3, 4.0, sans=("arriere",))
    m.boite("Acier", -2.45, 2.45, 0.7, yw - 0.02, 4.0, 4.2)
    m.boite("Rouille", -2.35, 2.35, 0.25, yw - 0.02, 0.35, 0.55)
    m.boite("Acier", -2.35, 2.35, 0.25, 0.35, 0.55, 0.7, sans=("bas",))
    m.boite("AcierUse", -2.35, 2.35, 0.62, 0.74, 2.75, 2.88)
    m.plaque("Rouille", -2.38, -2.22, 1.0, 2.2, 0.74)
    m.plaque("Rouille", 1.2, 1.9, 4.02, 4.18, 0.69)
    m.boite("Neon_Cyan", 1.95, 2.3, 0.66, 0.7, 4.05, 4.15, sans=("arriere",))
    # lames : (x, largeur, haut de la lame, inclinaison)
    lames = [(-1.95, 0.22, 3.2, 0.0), (-1.35, 0.3, 3.4, 0.04), (-0.7, 0.16, 3.5, 0.0), (-0.05, 0.38, 3.0, -0.03),
             (0.6, 0.2, 3.3, 0.0), (1.2, 0.26, 3.1, 0.05), (1.8, 0.18, 2.9, 0.0)]
    for i, (x, w, zh, inc) in enumerate(lames):
        y = 0.52
        zt = 0.6
        mat = "Lame"
        m.quad(mat, [(x, y, zt), (x + w / 2, y, zt + 0.35), (x + w / 2 + inc, y, zh), (x - w / 2 + inc, y, zh), (x - w / 2, y, zt + 0.35)])
        m.quad(mat, [(x - w / 2, y + 0.03, zt + 0.35), (x - w / 2 + inc, y + 0.03, zh), (x + w / 2 + inc, y + 0.03, zh), (x + w / 2, y + 0.03, zt + 0.35), (x, y + 0.03, zt)])
        if i == 3:  # lame tout juste forgée : bout encore orange
            m.quad("Neon_Orange", [(x, y - 0.01, zt), (x + w / 2, y - 0.01, zt + 0.35), (x + w / 2, y - 0.01, zt + 0.9), (x - w / 2, y - 0.01, zt + 0.9), (x - w / 2, y - 0.01, zt + 0.35)])
        gx = x + inc
        m.boite("Fonte", gx - w / 2 - 0.12, gx + w / 2 + 0.12, y - 0.07, y + 0.1, zh, zh + 0.1)
        m.boite("Cuir", gx - 0.05, gx + 0.05, y - 0.04, y + 0.07, zh + 0.1, zh + 0.7, sans=("bas",))
        m.boite("Fonte", gx - 0.08, gx + 0.08, y - 0.06, y + 0.09, zh + 0.7, zh + 0.82)
    return m


CONSTRUCTEURS = {"Four": four, "Enclume": enclume, "PontRoulant": pont_roulant, "Reacteur": reacteur,
                 "MarteauPilon": marteau_pilon, "BrasRobot": bras_robot, "Cuve": cuve, "Ratelier": ratelier}


def tri(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def collection(nom):
    c = bpy.data.collections.get(nom)
    if not c:
        c = bpy.data.collections.new(nom)
        bpy.context.scene.collection.children.link(c)
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    return c


def construire():
    coll = collection(COLL)
    res = {}
    for modele, f in CONSTRUCTEURS.items():
        mach = f()
        ox = DECALE[modele]
        objs = []
        for (g, mat), bm in mach.bm.items():
            if not bm.faces:
                bm.free()
                continue
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
            bmesh.ops.translate(bm, verts=bm.verts, vec=(ox, 0, 0))
            nom = f"{modele}__{g}__{mat}"
            me = bpy.data.meshes.new(nom)
            bm.to_mesh(me)
            bm.free()
            me.materials.append(materiau(mat))
            o = bpy.data.objects.new(nom, me)
            coll.objects.link(o)
            o["modele"], o["groupe"], o["nom"] = modele, g, mat
            o["couleur"], o["matiere"] = MATIERES[mat][0], MATIERES[mat][1]
            objs.append(o)
        res[modele] = objs
    # enseignes (tools/blender_enseignes.py, police NÉON)
    ns = {"GLYPHES_NEON": GLYPHES_NEON}
    exec(open(os.path.join(OUTILS, "blender_enseignes.py"), encoding="utf-8").read(), ns)
    ens = ns["enseignes_forge"](coll, DECALE["Enseigne_Nom"], DECALE["Enseigne_Kana"])
    res.update(ens)
    bilan = {}
    for modele, objs in res.items():
        t = sum(tri(o) for o in objs)
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = [min(p[i] for p in pts) for i in range(3)]
        hi = [max(p[i] for p in pts) for i in range(3)]
        lo[0] -= DECALE[modele]
        hi[0] -= DECALE[modele]
        bilan[modele] = {"triangles": t, "min": [round(v, 2) for v in lo], "max": [round(v, 2) for v in hi]}
        L, P, H = PLACES[modele]
        hors = (lo[0] < -L / 2 - 0.01 or hi[0] > L / 2 + 0.01 or lo[1] < -0.01 or hi[1] > P + 0.01 or hi[2] > H + 0.01)
        print(f"{modele:14s} {t:5d} tri  x {lo[0]:.2f}..{hi[0]:.2f}  y {lo[1]:.2f}..{hi[1]:.2f}  z {lo[2]:.2f}..{hi[2]:.2f}"
              + ("   HORS PLACE" if hors else "") + ("   TROP LOURD" if t >= 1500 else ""))
    return res, bilan


# --- rendus --------------------------------------------------------------------------------------------
def _glare(sc):
    if hasattr(sc, "compositing_node_group"):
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


def rendre(res, suffixe="v1", seulement=None):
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
    bg.inputs["Strength"].default_value = 0.6
    cr = collection("Rendu")
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.exclude = lc.name not in (COLL, "Rendu")
    for o in bpy.context.scene.collection.objects:
        o.hide_render = True
    me = bpy.data.meshes.new("Sol")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=200)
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
    # lune froide + reflet rose de la rue, comme sur la place la nuit
    for nom, typ, e, rot, coul in (("Lune", "SUN", 1.0, (0.8, 0.3, -0.7), "8FA8FF"),
                                   ("Rue", "SUN", 0.25, (1.2, 0.0, 0.5), "FF4FD8")):
        ld = bpy.data.lights.new(nom, typ)
        ld.energy = e
        ld.color = _lin(coul)[:3]
        lo = bpy.data.objects.new(nom, ld)
        lo.rotation_euler = rot
        cr.objects.link(lo)
    try:
        _glare(sc)
    except Exception as e:
        print("pas de halo :", e)
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    cam_d = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_d)
    cr.objects.link(cam)
    sc.camera = cam
    cam_d.lens = 35
    sc.render.resolution_x, sc.render.resolution_y = 1000, 800
    fichiers = []
    for modele, objs in res.items():
        if seulement and modele not in seulement:
            continue
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = Vector([min(p[i] for p in pts) for i in range(3)])
        hi = Vector([max(p[i] for p in pts) for i in range(3)])
        c = (lo + hi) / 2
        t = max(hi.x - lo.x, hi.z - lo.z, 2.5)
        d = t * 1.55 + 2
        large = modele == "Enseigne_Nom"
        if large:
            sc.render.resolution_x, sc.render.resolution_y = 1600, 500
            d = t * 1.2
        elif modele == "Enseigne_Kana":
            sc.render.resolution_x, sc.render.resolution_y = 500, 1200
            d = t * 1.1
        else:
            sc.render.resolution_x, sc.render.resolution_y = 1000, 800
        vues = [("face", Vector((0, -d, 0.15 * d))), ("trois_quarts", Vector((-0.7 * d, -0.75 * d, 0.3 * d))),
                ("cote", Vector((0.85 * d, -0.45 * d, -0.05 * d + 0.5)))]
        for nom, off in vues:
            cam.location = c + off
            if cam.location.z < 1.2:
                cam.location.z = 1.2
            cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"{modele}_{nom}_{suffixe}.png")
            bpy.ops.render.render(write_still=True)
            fichiers.append(sc.render.filepath)
    print("rendus :", len(fichiers))
    return fichiers


# --- export --------------------------------------------------------------------------------------------
def exporter(res, bilan):
    """Un FBX pour tous les modèles ; json : pour chaque pièce, modèle, groupe, nom Roblox, centre de la boîte
    relatif au pivot de son modèle (repère Blender), taille, triangles, couleur, matière, transparence."""
    pieces = {}
    for modele, objs in res.items():
        for o in objs:
            bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
            lo = [min(v[i] for v in bb) for i in range(3)]
            hi = [max(v[i] for v in bb) for i in range(3)]
            c = [(lo[i] + hi[i]) / 2 for i in range(3)]
            c[0] -= DECALE[modele]
            tr = MATIERES[o["nom"]][2] if modele in CONSTRUCTEURS else 0
            pieces[o.name] = {"modele": modele, "groupe": o["groupe"], "nom": o["nom"], "centre": c,
                              "taille": [hi[i] - lo[i] for i in range(3)], "triangles": tri(o),
                              "couleur": o["couleur"], "matiere": o["matiere"], "transparence": tr}
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for objs in res.values():
        for o in objs:
            o.select_set(True)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, "forge_machines.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, "forge_machines.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": pieces, "pivots": PIVOTS, "places": PLACES, "bilan": bilan}, f, indent=1, ensure_ascii=False)
    print(chemin, os.path.getsize(chemin))


def tout(suffixe="v1", rendus=True):
    res, bilan = construire()
    if rendus:
        rendre(res, suffixe)
    exporter(res, bilan)
    bpy.ops.wm.save_mainfile()
