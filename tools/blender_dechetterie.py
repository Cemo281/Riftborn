# Déchetterie du Nexus (casse KUZU YARD) : les vrais modèles, à la place de la maquette en blocs (T2c.14, étape 2).
# Décor seulement (DA § 2.4 bis) : on voit la cour depuis l'avenue et la rue nord, on n'y entre pas ; seul le
# Comptoir (repère Nexus.Jeu.Stations.Dechetterie.Comptoir, qui ne bouge pas) sert au jeu.
#
# En arrière-plan (fichier Riftborn-modeles\nexus\dechetterie\dechetterie.blend, copie du rig R6) :
#   blender -b --disable-autoexec dechetterie.blend --python-expr "exec(open(r'<worktree>\tools\blender_dechetterie.py', encoding='utf-8').read()); tout()"
#   tout(suffixe, rendus=True, scene=True) : modèles, rendus de chaque modèle, scène de nuit, export FBX + json
#
# 1 unité = 1 stud. Repère de chaque modèle : pivot au sol (z = 0), au milieu (x = 0), devant (y = 0) ; la face
# vue regarde -Y dans Blender (-Z dans Roblox). Une MeshPart par matière et par groupe : le corps fixe (Corps)
# et les parties mobiles (Balance, Gyrophare, Rouleau_1, Rouleau_2, Fleche, Crochet, Feu), chacune avec son
# pivot (articulation) dans PIVOTS. Pas de textures : teinte et matière Roblox posées à l'import (MATIERES).
# Néons = MeshParts à part en Neon (le Bloom de Roblox les fait rayonner).
#
# Implantation (IMPLANTATION) : positions relatives au Comptoir, axes du monde (x est, z sud), pour que la casse
# puisse changer de place ; la même table est recopiée dans tools/map/nexus.luau (section 6) par
# implantation_luau(). Les rendus de nuit reprennent la ville de la maquette (tools/blender_dechetterie_blocs.py).
import bpy, bmesh, math, json, os, random
from mathutils import Vector, Matrix, Euler

OUTILS = r"C:\Users\alice\Documents\Roblox\Riftborn-dechetterie\tools"
GLYPHES_NEON = r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\dechetterie\police\neon_glyphes.json"
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\dechetterie"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\dechetterie\rendus"
COLL = "Dechetterie"

# couleur, matière Roblox, transparence
MATIERES = {
    "Acier": ("3B4252", "Metal", 0),
    "AcierUse": ("565E70", "Metal", 0),
    "Fonte": ("2A2C33", "Metal", 0),
    "Rouille": ("6E4A36", "CorrodedMetal", 0),
    "Tole": ("6A5A4C", "CorrodedMetal", 0),       # teintée à la pose (tôles de couleurs passées)
    "Sarcelle": ("2F5552", "Metal", 0),           # peinture verte passée (guérite, carcasses)
    "Orange": ("7A4A2A", "Metal", 0),
    "Jaune": ("B08A26", "Metal", 0),              # grue : jaune industriel sale, assez clair pour la silhouette
    "Rayures": ("E0B020", "SmoothPlastic", 0),
    "Caoutchouc": ("1C1D23", "SmoothPlastic", 0),
    "Beton": ("4A4038", "Concrete", 0),
    "Bois": ("4A3626", "Wood", 0),
    "Suie": ("1E1C1F", "Concrete", 0),
    "Grillage": ("7A8290", "Metal", 0),
    "Verre": ("1E2A30", "Glass", 0.4),
    "Neon_Cyan": ("5CE1FF", "Neon", 0),
    "Neon_Violet": ("8A3FFF", "Neon", 0),
    "Neon_Rose": ("FF4FD8", "Neon", 0),
    "Neon_Vert": ("9BFF3A", "Neon", 0),
    "Neon_Ambre": ("E8A05A", "Neon", 0),
    "Neon_Orange": ("FF7A2F", "Neon", 0),
    "Neon_Rouge": ("FF3B5C", "Neon", 0),
    "Neon_Mercure": ("B4FF8C", "Neon", 0),
}

# pivots des parties mobiles (repère du modèle, Blender) ; mouvement côté client (tags, docs/NEXUS.md § 6)
PIVOTS = {
    "Guerite": {"Balance": (-2.6, -0.4, 3.62), "Gyrophare": (4.3, 6.6, 8.6)},
    "Broyeur": {"Rouleau_1": (0, 3.4, 6.1), "Rouleau_2": (0, 5.6, 6.1)},
    "Grue": {"Fleche": (0, 3, 22.6), "Crochet": (0, -18.6, 17.6)},
    "Brasero": {"Feu": (0, 0, 2.6)},
}
REPERES = {  # points utiles à la pose dans Roblox (repère du modèle, Blender)
    "Grue": {"Poulie": (0, -18.6, 22.4), "Projecteur": (0, -17.2, 22.6)},
    "Tapis": {},  # Bas et Haut : calculés avec TAPIS_A, TAPIS_B
    "Broyeur": {"Fente": (0, 6.6, 6.0)},
    "Guerite": {"Ecran": (1.6, 2.6, 5.0)},
}

TAPIS_A, TAPIS_B = Vector((-10.5, 0, 3.2)), Vector((10.5, 0, 15.2))  # bouts de la bande (axe, dessus)
for _n, _t in (("Bas", 0.06), ("Haut", 0.94)):
    _p = TAPIS_A.lerp(TAPIS_B, _t)
    REPERES["Tapis"][_n] = (round(_p.x, 2), 1.8, round(_p.z + 0.1, 2))
rng = random.Random(14)


def _lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (1.0,)


def materiau(nom, teinte=None):
    h, kind, tr = MATIERES[nom]
    h = teinte or h
    cle = "Casse_" + nom + ("_" + teinte if teinte else "")
    m = bpy.data.materials.get(cle)
    if m:
        return m
    m = bpy.data.materials.new(cle)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    if kind == "Neon":
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = _lin(h)
        em.inputs["Strength"].default_value = 5.0
        nt.links.new(em.outputs[0], out.inputs["Surface"])
    else:
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        b.inputs["Base Color"].default_value = _lin(h)
        b.inputs["Roughness"].default_value = 0.2 if kind == "Glass" else (0.55 if kind == "Metal" else 0.8)
        b.inputs["Metallic"].default_value = 0.5 if kind in ("Metal", "CorrodedMetal") else 0.0
        if tr:
            b.inputs["Alpha"].default_value = 1 - tr
            try:
                m.surface_render_method = "BLENDED"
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

    def quad(self, mat, pts, g="Corps", double=False):
        bm = self._b(g, mat)
        bm.faces.new([bm.verts.new(p) for p in pts])
        if double:
            bm.faces.new([bm.verts.new(p) for p in reversed(pts)])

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

    def bloc(self, mat, c, s, rot=(0, 0, 0), g="Corps", sans_bas=False):
        """Boîte de centre c, taille s, tournée (degrés, XYZ)."""
        bm = self._b(g, mat)
        R = Euler([math.radians(a) for a in rot], "XYZ").to_matrix()
        c = Vector(c)
        pts = [c + R @ Vector((sx * s[0] / 2, sy * s[1] / 2, sz * s[2] / 2))
               for sx, sy, sz in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1))]
        v = [bm.verts.new(p) for p in pts]
        faces = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)]
        if not sans_bas:
            faces.append((0, 3, 2, 1))
        for f in faces:
            bm.faces.new([v[i] for i in f])

    def poutre(self, mat, a, b, larg, ep, g="Corps", cote=(1, 0, 0), bouts=True):
        """Boîte orientée de a à b : largeur `larg` le long de `cote`, épaisseur `ep`."""
        bm = self._b(g, mat)
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        u = Vector(cote)
        if abs(u.dot(d)) > 0.95:
            u = Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))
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

    def barre(self, mat, a, b, e, g="Corps"):
        self.poutre(mat, a, b, e, e, g, bouts=False)

    def cyl(self, mat, a, b, r, n=8, g="Corps", r2=None, bas=True, haut=True, tour=0.0):
        """Cylindre (ou tronc de cône si r2) à n faces de a à b."""
        bm = self._b(g, mat)
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        ref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
        u = d.cross(ref).normalized()
        w = d.cross(u)
        if abs(d.z) >= 0.9:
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

    def vcyl(self, mat, cx, cy, z0, z1, r, n=8, g="Corps", r2=None, bas=True, haut=True):
        self.cyl(mat, (cx, cy, z0), (cx, cy, z1), r, n, g, r2, bas, haut, tour=-math.pi / n - math.pi / 2)

    def disque(self, mat, cx, cy, z, r, n=8, g="Corps", bas=False):
        bm = self._b(g, mat)
        t0 = -math.pi / 2 - math.pi / n
        pts = [(cx + r * math.cos(t0 + 2 * math.pi * i / n), cy + r * math.sin(t0 + 2 * math.pi * i / n), z) for i in range(n)]
        bm.faces.new([bm.verts.new(p) for p in (reversed(pts) if bas else pts)])

    def tube(self, mat, pts, r, g="Corps", n=6):
        for p, q in zip(pts, pts[1:]):
            self.cyl(mat, p, q, r, n, g, bas=False, haut=False)

    def plaque(self, mat, x0, x1, z0, z1, y, g="Corps"):
        """Plaque plate dans le plan y, face vers -Y."""
        self.quad(mat, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], g)

    def plaque_x(self, mat, y0, y1, z0, z1, x, vers_plus=True, g="Corps"):
        if vers_plus:
            self.quad(mat, [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], g)
        else:
            self.quad(mat, [(x, y1, z0), (x, y0, z0), (x, y0, z1), (x, y1, z1)], g)

    def prisme_x(self, mat, x0, x1, profil, g="Corps"):
        """Prisme le long de x : profil = polygone (y, z) dans le sens trigo vu depuis +x."""
        bm = self._b(g, mat)
        a = [bm.verts.new((x0, y, z)) for y, z in profil]
        b = [bm.verts.new((x1, y, z)) for y, z in profil]
        n = len(profil)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
        bm.faces.new(list(reversed(a)))
        bm.faces.new(b)

    def ondule(self, mat, x0, x1, z0, z1, y, amp=0.14, pas=0.55, ep=0.06, g="Corps"):
        """Tôle ondulée verticale dans le plan y (ondes le long de x), deux faces et tranches."""
        bm = self._b(g, mat)
        n = max(2, int(round((x1 - x0) / (pas / 2))))
        xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
        ys = [y + (amp if i % 2 else -amp) for i in range(n + 1)]
        av = [(bm.verts.new((x, yy, z0)), bm.verts.new((x, yy, z1))) for x, yy in zip(xs, ys)]
        ar = [(bm.verts.new((x, yy + ep, z0)), bm.verts.new((x, yy + ep, z1))) for x, yy in zip(xs, ys)]
        for i in range(n):
            bm.faces.new((av[i][0], av[i + 1][0], av[i + 1][1], av[i][1]))
            bm.faces.new((ar[i + 1][0], ar[i][0], ar[i][1], ar[i + 1][1]))
        bm.faces.new((ar[0][0], av[0][0], av[0][1], ar[0][1]))
        bm.faces.new((av[n][0], ar[n][0], ar[n][1], av[n][1]))


# --- guérite et comptoir -------------------------------------------------------------------------------
def guerite():
    """Guérite de pesée en tôle peinte (vert passé) : grande fenêtre de pesée éclairée en cyan, tablette au-dessus
    du Comptoir (devant, y < 0), balance holographique (Balance, flotte), toit en pente qui avance en auvent,
    climatiseur, antenne, gyrophare ambre (Gyrophare, tourne). Le Comptoir de Nexus.Jeu est devant, y -3..0."""
    m = Machine("Guerite")
    x0, x1, y0, y1 = -5.0, 5.0, 1.0, 7.0
    zs, zt = 0.4, 7.6
    m.boite("Beton", -5.5, 5.5, 0.5, 7.5, 0, zs, sans=("bas",))
    m.boite("Rayures", -5.52, 5.52, 0.48, 0.52, 0.05, 0.35, sans=("arriere", "bas", "haut"))
    # murs : fenêtre de pesée de x -3.4..3.4, z 3.6..6.4 dans la face avant
    fx0, fx1, fz0, fz1 = -3.4, 3.4, 3.6, 6.4
    m.boite("Sarcelle", x0, fx0, y0, y0 + 0.3, zs, zt, sans=("bas",))
    m.boite("Sarcelle", fx1, x1, y0, y0 + 0.3, zs, zt, sans=("bas",))
    m.boite("Sarcelle", fx0, fx1, y0, y0 + 0.3, zs, fz0, sans=("bas",))
    m.boite("Sarcelle", fx0, fx1, y0, y0 + 0.3, fz1, zt)
    m.boite("Sarcelle", x0, x0 + 0.3, y0 + 0.3, y1, zs, zt, sans=("bas",))
    m.boite("Sarcelle", x1 - 0.3, x1, y0 + 0.3, y1, zs, zt, sans=("bas",))
    m.boite("Sarcelle", x0 + 0.3, x1 - 0.3, y1 - 0.3, y1, zs, zt, sans=("bas",))
    # cadre de la fenêtre, 2 barreaux, rideau de fer à moitié baissé
    for (a, b, c, d) in ((fx0 - 0.15, fx1 + 0.15, fz0 - 0.15, fz0), (fx0 - 0.15, fx1 + 0.15, fz1, fz1 + 0.15),
                         (fx0 - 0.15, fx0, fz0, fz1), (fx1, fx1 + 0.15, fz0, fz1)):
        m.boite("Acier", a, b, y0 - 0.08, y0 + 0.05, c, d)
    for x in (-1.2, 1.2):
        m.boite("AcierUse", x - 0.05, x + 0.05, y0 - 0.02, y0 + 0.04, fz0, fz1, sans=("haut", "bas"))
    m.boite("Tole", fx0, fx1, y0 + 0.05, y0 + 0.2, fz1 - 0.75, fz1, sans=("arriere",))
    m.boite("Fonte", fx0 - 0.1, fx1 + 0.1, y0 - 0.12, y0 + 0.25, fz1, fz1 + 0.35)  # caisson du rideau
    # intérieur peu profond (vu par la fenêtre) : fond sombre, 2 écrans cyan, réglette cyan, caisses
    m.plaque("Fonte", fx0, fx1, zs, zt, 3.4)
    m.boite("Acier", fx0, fx1, 2.4, 3.4, zs, 3.2, sans=("bas", "arriere"))  # plan de travail
    m.quad("Neon_Cyan", [(0.4, 2.9, 3.35), (2.8, 2.9, 3.35), (2.8, 3.38, 5.0), (0.4, 3.38, 5.0)])
    m.boite("Fonte", 0.3, 2.9, 2.85, 3.4, 3.2, 3.32)
    m.plaque("Neon_Cyan", -2.8, -0.8, 4.4, 5.6, 3.38)  # écran mural
    m.boite("Fonte", -2.95, -0.65, 3.38, 3.42, 4.25, 5.75, sans=("avant",))
    m.boite("Neon_Cyan", fx0 + 0.2, fx1 - 0.2, 2.0, 2.15, fz1 - 0.2, fz1 - 0.08)  # réglette au plafond
    m.boite("Bois", -3.2, -1.7, 2.3, 3.3, zs, 1.6)
    m.boite("Bois", -3.0, -2.0, 2.5, 3.2, 1.6, 2.4)
    # tablette du comptoir (au-dessus du Comptoir de jeu) et balance holographique
    m.boite("Acier", -4.6, 4.6, -1.0, y0 + 0.1, 3.4, 3.6)
    m.boite("AcierUse", -4.6, 4.6, -1.04, -0.96, 3.25, 3.6, sans=("arriere",))
    for x in (-4.2, 4.2):
        m.poutre("Acier", (x, y0, 2.4), (x, -0.8, 3.38), 0.12, 0.12)  # équerres sous la tablette
    g = "Balance"
    bx, by, bz = PIVOTS["Guerite"]["Balance"]
    m.vcyl("Neon_Cyan", bx, by, bz, bz + 0.06, 1.05, n=12, g=g)
    m.vcyl("Acier", bx, by, bz - 0.02, bz + 0.04, 1.15, n=12, g=g, bas=False, haut=False)
    m.vcyl("Neon_Cyan", bx, by, bz + 0.9, bz + 0.94, 0.45, n=8, g=g)  # anneau de mesure, au-dessus
    m.vcyl("Fonte", bx, by, 3.6, bz - 0.02, 0.5, n=8)  # socle de la balance
    # toit en pente qui avance en auvent au-dessus de la tablette
    yt0, yt1, zh0, zh1 = -1.6, 7.6, 8.4, 7.7
    m.quad("Tole", [(-6.0, yt0, zh0), (6.0, yt0, zh0), (6.0, yt1, zh1), (-6.0, yt1, zh1)], double=True)
    m.boite("Fonte", -6.0, 6.0, yt0 - 0.05, yt0 + 0.1, zh0 - 0.3, zh0)
    m.boite("Acier", x0, x1, y0, y1, zt, zt + 0.12)
    for x in (-4.6, 4.6):
        m.poutre("Acier", (x, y0, zt), (x, yt0 + 0.2, zh0 - 0.05), 0.14, 0.14)
    m.boite("Neon_Cyan", -2.0, 2.0, yt0 + 0.3, yt0 + 0.45, zh0 - 0.32, zh0 - 0.2)  # tube sous l'auvent
    # climatiseur et antenne sur le toit, câbles qui pendent
    m.boite("AcierUse", -4.6, -2.4, 4.6, 6.6, zh1 + 0.15, zh1 + 1.5)
    m.disque("Fonte", -3.5, 4.58, zh1 + 0.8, 0.55, n=8)
    m.plaque("Fonte", -3.5 - 0.55, -3.5 + 0.55, zh1 + 0.3, zh1 + 1.3, 4.58)
    m.barre("Acier", (2.6, 6.2, zh1 + 0.1), (2.6, 6.2, zh1 + 4.5), 0.08)
    m.barre("Acier", (2.0, 6.2, zh1 + 3.5), (3.2, 6.2, zh1 + 3.5), 0.06)
    m.tube("Caoutchouc", [(5.0, 6.0, 7.0), (5.8, 5.5, 5.8), (5.9, 5.2, 2.2), (5.6, 5.0, 0.4)], 0.06, n=4)
    m.boite("Fonte", 5.0, 5.4, 4.3, 5.3, 2.0, 3.2)  # boîtier électrique
    # gyrophare ambre sur le toit (tourne)
    gx, gy, gz = PIVOTS["Guerite"]["Gyrophare"]
    m.vcyl("Fonte", gx, gy, zh1 + 0.1, gz, 0.35, n=6)
    g = "Gyrophare"
    m.vcyl("Neon_Ambre", gx, gy, gz, gz + 0.5, 0.3, n=6, g=g, bas=False)
    m.boite("Fonte", gx - 0.05, gx + 0.05, gy - 0.32, gy + 0.32, gz + 0.02, gz + 0.48, g=g)  # cache qui tourne
    # porte latérale, rouille, affichettes, coulures sous la fenêtre
    m.boite("Fonte", x0 - 0.05, x0, 2.4, 4.6, zs, 6.6, sans=("droite",))
    m.boite("Acier", x0 - 0.12, x0 - 0.04, 4.1, 4.3, 3.4, 3.8)
    m.plaque("Rouille", -4.7, -3.8, 0.6, 2.8, y0 - 0.01)
    m.plaque("Rouille", 3.7, 4.8, 5.0, 7.2, y0 - 0.01)
    m.quad("Rouille", [(-2.6, y0 - 0.01, 2.1), (2.4, y0 - 0.01, 2.1), (2.0, y0 - 0.01, 3.45), (-2.2, y0 - 0.01, 3.45)])
    m.plaque("AcierUse", 3.7, 4.5, 2.2, 3.2, y0 - 0.015)
    m.plaque_x("Rouille", 1.4, 3.6, 0.6, 3.0, x1 + 0.01, vers_plus=True)
    return m


# --- broyeur ---------------------------------------------------------------------------------------------
def rouleau(m, g, y, z, r):
    """Rouleau denté le long de x (12 dents), axe en (y, z)."""
    pts = []
    n = 12
    for i in range(n * 2):
        a = 2 * math.pi * i / (n * 2)
        rr = r if i % 2 == 0 else r * 0.72
        pts.append((y + rr * math.cos(a), z + rr * math.sin(a)))
    m.prisme_x("AcierUse", -3.9, 3.9, pts, g=g)
    m.cyl("Fonte", (-4.6, y, z), (-3.9, y, z), 0.35, 6, g=g)
    m.cyl("Fonte", (3.9, y, z), (4.6, y, z), 0.35, 6, g=g)
    for x in (-1.3, 1.3):  # bagues rouillées
        m.cyl("Rouille", (x - 0.15, y, z), (x + 0.15, y, z), r * 1.02, 12, g=g)


def broyeur():
    """Broyeur : caisson d'acier, trémie évasée en haut ; par une fente grillagée sur l'avant, on voit les 2 rouleaux
    dentés (Rouleau_1, Rouleau_2, tournent) en ombre sur la lueur violette du fond. Moteur à droite, échelle à
    gauche, pupitre cyan, goulotte de sortie et benne de cubes compressés."""
    m = Machine("Broyeur")
    x0, x1, y0, y1, zt = -5.2, 5.2, 1.0, 10.0, 8.0
    fz0, fz1 = 4.6, 7.6  # fente avant
    # caisson (face avant percée de la fente)
    m.boite("Acier", x0, x1, y0, y0 + 0.3, 0, fz0, sans=("bas",))
    m.boite("Acier", x0, x1, y0, y0 + 0.3, fz1, zt)
    m.boite("Acier", x0, -4.0, y0, y0 + 0.3, fz0, fz1)
    m.boite("Acier", 4.0, x1, y0, y0 + 0.3, fz0, fz1)
    m.boite("Acier", x0, x0 + 0.3, y0 + 0.3, y1, 0, zt, sans=("bas",))
    m.boite("Acier", x1 - 0.3, x1, y0 + 0.3, y1, 0, zt, sans=("bas",))
    m.boite("Acier", x0 + 0.3, x1 - 0.3, y1 - 0.3, y1, 0, zt, sans=("bas",))
    # nervures verticales et bandeau haut
    for x in (-3.0, 0.0, 3.0):
        m.boite("AcierUse", x - 0.15, x + 0.15, y0 - 0.15, y0, 0, fz0, sans=("arriere", "bas"))
    m.boite("AcierUse", x0 - 0.1, x1 + 0.1, y0 - 0.15, y1 + 0.1, zt - 0.4, zt)
    # rayures jaunes et noires en bas, rouille qui coule
    for i in range(7):
        x = x0 + 0.4 + i * 1.5
        m.quad("Rayures", [(x, y0 - 0.16, 0.4), (x + 0.7, y0 - 0.16, 0.4), (x + 1.1, y0 - 0.16, 1.1), (x + 0.4, y0 - 0.16, 1.1)])
    for x, l in ((-4.2, 2.4), (1.7, 3.1), (4.4, 1.6)):
        m.plaque("Rouille", x - 0.4, x + 0.35, fz0 - l, fz0 - 0.05, y0 - 0.17)
    # intérieur vu par la fente : rouleaux, fond violet (la faille dans la ferraille), bac sombre
    m.plaque("Fonte", -4.0, 4.0, fz0, fz1, 7.2)
    m.quad("Neon_Violet", [(-3.9, 7.0, 4.2), (3.9, 7.0, 4.2), (3.9, 7.0, 7.4), (-3.9, 7.0, 7.4)])
    m.quad("Neon_Violet", [(-3.8, 3.6, 4.4), (3.8, 3.6, 4.4), (3.8, 5.4, 4.4), (-3.8, 5.4, 4.4)])  # entre les rouleaux
    m.boite("Fonte", -4.0, 4.0, y0 + 0.3, 7.2, fz0 - 0.4, fz0 - 0.2, sans=("bas",))
    for k, (gy) in enumerate((PIVOTS["Broyeur"]["Rouleau_1"][1], PIVOTS["Broyeur"]["Rouleau_2"][1]), 1):
        rouleau(m, f"Rouleau_{k}", gy, PIVOTS["Broyeur"]["Rouleau_1"][2], 1.15)
    # grille de la fente
    for x in (-2.0, 0.0, 2.0):
        m.boite("AcierUse", x - 0.07, x + 0.07, y0 - 0.1, y0, fz0, fz1, sans=("haut", "bas", "arriere"))
    m.boite("AcierUse", -4.0, 4.0, y0 - 0.1, y0, 6.0, 6.12, sans=("arriere",))
    # trémie évasée (faces dedans et dehors)
    zb, zh = zt, 12.6
    b0 = [(x0, y0 - 0.0), (x1, y0), (x1, y1), (x0, y1)]
    h0 = [(x0 - 1.6, y0 - 1.6), (x1 + 1.6, y0 - 1.6), (x1 + 1.6, y1 + 1.6), (x0 - 1.6, y1 + 1.6)]
    for i in range(4):
        j = (i + 1) % 4
        q = [(b0[i][0], b0[i][1], zb), (b0[j][0], b0[j][1], zb), (h0[j][0], h0[j][1], zh), (h0[i][0], h0[i][1], zh)]
        m.quad("AcierUse", q, double=True)
        # bord rayé en haut
        a, b = Vector(h0[i] + (zh,)), Vector(h0[j] + (zh,))
        m.poutre("Rayures", a, b, 0.3, 0.3, cote=(0, 0, 1))
    m.quad("Rouille", [(x0 + 0.5, y0 - 0.12, zb + 0.3), (x0 + 3.0, y0 - 0.12, zb + 0.3), (x0 + 2.4, y0 - 1.3, zh - 0.6), (x0 - 0.2, y0 - 1.3, zh - 0.6)])
    m.disque("Fonte", 0, (y0 + y1) / 2, zb + 0.05, 4.6, n=4)  # fond de trémie sombre
    # moteur à droite : bloc, carter de courroie, pot d'échappement
    m.boite("Fonte", x1, x1 + 2.6, 2.5, 8.0, 0, 3.6, sans=("gauche", "bas"))
    m.boite("Orange", x1, x1 + 2.7, 2.4, 8.1, 3.6, 4.0)
    for y in (3.2, 4.2, 5.2, 6.2, 7.2):
        m.boite("AcierUse", x1 + 2.6, x1 + 2.7, y - 0.2, y + 0.2, 0.6, 3.2, sans=("gauche",))
    m.poutre("AcierUse", (x1 + 0.2, 4.5, 3.8), (x1 + 0.2, 4.5, 6.4), 0.5, 2.4, cote=(0, 1, 0))
    m.tube("Acier", [(x1 + 1.8, 7.4, 4.0), (x1 + 1.8, 7.4, 10.5)], 0.22, n=6)
    m.vcyl("Suie", x1 + 1.8, 7.4, 10.5, 10.9, 0.3, n=6, bas=False)
    # échelle à gauche
    for y in (3.2, 4.2):
        m.boite("Acier", x0 - 0.5, x0 - 0.38, y - 0.06, y + 0.06, 0, zt + 1.2, sans=("bas",))
    for k in range(12):
        z = 0.6 + k * 0.7
        m.boite("Acier", x0 - 0.5, x0 - 0.38, 3.2, 4.2, z, z + 0.07)
        m.barre("Acier", (x0 - 0.44, 3.2, z), (x0 - 0.44, 4.2, z), 0.07)
    # pupitre à gauche de la fente : écran cyan, bouton rouge
    m.boite("Acier", x0 - 1.7, x0 - 0.2, 0.2, 1.4, 0, 3.2, sans=("bas",))
    m.quad("Acier", [(x0 - 1.7, 0.2, 3.2), (x0 - 0.2, 0.2, 3.2), (x0 - 0.2, 1.0, 3.7), (x0 - 1.7, 1.0, 3.7)])
    m.quad("Neon_Cyan", [(x0 - 1.55, 0.18, 2.2), (x0 - 0.35, 0.18, 2.2), (x0 - 0.35, 0.18, 2.95), (x0 - 1.55, 0.18, 2.95)])
    m.boite("Neon_Rouge", x0 - 1.1, x0 - 0.8, 0.1, 0.2, 1.6, 1.9)
    # feu d'avertissement ambre sur le coin de la trémie
    m.vcyl("Neon_Ambre", x1 + 1.2, y0 - 1.2, zh + 0.15, zh + 0.6, 0.22, n=6)
    # goulotte de sortie sur la droite-avant et benne de cubes compressés
    m.quad("AcierUse", [(x1, 1.4, 2.6), (x1, 3.0, 2.6), (x1 + 2.2, 2.6, 1.2), (x1 + 2.2, 1.2, 1.2)], double=True)
    bx0, bx1, by0, by1 = x1 + 1.0, x1 + 4.0, -2.4, 1.2
    m.boite("Orange", bx0, bx1, by0, by1, 0.2, 1.6, sans=("haut",))
    m.boite("Fonte", bx0 + 0.1, bx1 - 0.1, by0 + 0.1, by1 - 0.1, 1.4, 1.5, sans=("bas",))
    for (cx, cy, c) in ((bx0 + 0.8, by0 + 0.9, "Rouille"), (bx0 + 2.0, by0 + 1.0, "Sarcelle"), (bx0 + 1.4, by0 + 2.5, "AcierUse")):
        m.bloc(c, (cx, cy, 1.9), (1.0, 1.0, 1.0), rot=(rng.uniform(-8, 8), rng.uniform(-8, 8), rng.uniform(0, 40)))
    m.plaque("Rouille", bx0 + 0.3, bx0 + 1.6, 0.3, 1.4, by0 - 0.01)
    return m


# --- tapis roulant ---------------------------------------------------------------------------------------
def tapis():
    """Tapis roulant en pente : monte le long de +x, de z 3,2 (x = -10,5) à z 15,2 (x = +10,5), au-dessus du bord
    de la trémie du broyeur (12,6).
    Châssis en U, bande en caoutchouc à tasseaux, tambours, pieds en A, carter du moteur en bas, bac de chargement."""
    m = Machine("Tapis")
    A, B = TAPIS_A, TAPIS_B
    d = (B - A).normalized()
    nrm = Vector((-d.z, 0, d.x))  # normale (vers le haut) dans le plan xz
    yc, lb = 1.8, 2.4  # milieu et largeur de bande
    def P(t, y, h=0.0):
        p = A.lerp(B, t) + nrm * h
        return Vector((p.x, y, p.z))
    # bande (dessus), tasseaux
    m.quad("Caoutchouc", [P(0, yc - lb / 2), P(1, yc - lb / 2), P(1, yc + lb / 2), P(0, yc + lb / 2)])
    m.quad("Caoutchouc", [P(0, yc - lb / 2, -0.5), P(0, yc + lb / 2, -0.5), P(1, yc + lb / 2, -0.5), P(1, yc - lb / 2, -0.5)])
    for k in range(1, 12):
        t = k / 12
        m.poutre("Caoutchouc", P(t, yc - lb / 2 + 0.1, 0.0), P(t, yc + lb / 2 - 0.1, 0.0), 0.12, 0.3, cote=tuple(d))
    # longerons en U de chaque côté, rebords anti-chute rouillés en haut
    for s in (-1, 1):
        y = yc + s * (lb / 2 + 0.12)
        m.poutre("Acier", P(-0.02, y, -0.25), P(1.02, y, -0.25), 0.24, 0.7, cote=(0, 1, 0))
        m.poutre("Rouille", P(0.35, y + s * 0.05, 0.55), P(0.98, y + s * 0.05, 0.55), 0.06, 0.9, cote=(0, 1, 0))
    # tambours aux deux bouts
    for t in (0.0, 1.0):
        p = P(t, 0, -0.25)
        m.cyl("Fonte", (p.x, yc - lb / 2 - 0.3, p.z), (p.x, yc + lb / 2 + 0.3, p.z), 0.32, 8)
    # pieds en A
    for t in (0.12, 0.5, 0.8):
        for s in (-1, 1):
            y = yc + s * (lb / 2 + 0.12)
            top = P(t, y, -0.6)
            m.boite("Acier", top.x - 0.12, top.x + 0.12, y - 0.12, y + 0.12, 0, top.z, sans=("bas",))
            m.boite("AcierUse", top.x - 0.3, top.x + 0.3, y - 0.3, y + 0.3, 0, 0.12, sans=("bas",))
        h = P(t, yc, -0.6).z
        m.barre("Acier", (top.x, yc - lb / 2 - 0.12, h * 0.4), (top.x, yc + lb / 2 + 0.12, h * 0.4), 0.1)
        m.barre("Acier", (top.x, yc - lb / 2 - 0.12, h * 0.1), (top.x, yc + lb / 2 + 0.12, h * 0.85), 0.08)
    # carter du moteur et bac de chargement en bas
    p = P(0.03, 0, -0.3)
    m.boite("Orange", p.x - 1.0, p.x + 0.6, yc + lb / 2 + 0.25, yc + lb / 2 + 1.25, 0, 1.6, sans=("bas",))
    m.boite("Fonte", p.x - 0.8, p.x + 0.4, yc + lb / 2 + 0.2, yc + lb / 2 + 0.3, 1.6, p.z)
    m.boite("Neon_Ambre", p.x - 0.55, p.x - 0.3, yc + lb / 2 + 1.24, yc + lb / 2 + 1.3, 1.1, 1.3)
    q0 = P(0.04, 0, 0.1)
    bx0, bx1 = q0.x - 1.6, q0.x + 1.6
    m.quad("Rouille", [(bx0, yc - 1.6, q0.z + 1.4), (bx1, yc - 1.6, q0.z + 1.4), (bx1, yc - 1.25, q0.z), (bx0, yc - 1.25, q0.z)], double=True)
    m.quad("Rouille", [(bx1, yc + 1.6, q0.z + 1.4), (bx0, yc + 1.6, q0.z + 1.4), (bx0, yc + 1.25, q0.z), (bx1, yc + 1.25, q0.z)], double=True)
    m.quad("Rouille", [(bx0, yc - 1.6, q0.z + 1.4), (bx0, yc + 1.6, q0.z + 1.4), (bx0 + 0.3, yc + 1.25, q0.z), (bx0 + 0.3, yc - 1.25, q0.z)], double=True)
    for t in (0.3, 0.62):
        m.quad("Rayures", [P(t, yc - lb / 2 - 0.25, -0.5), P(t + 0.05, yc - lb / 2 - 0.25, -0.5), P(t + 0.05, yc - lb / 2 - 0.25, 0.1), P(t, yc - lb / 2 - 0.25, 0.1)])
    return m


# --- grue magnétique ---------------------------------------------------------------------------------------
def grue():
    """Grue à tour : mât en treillis jaune sur un massif de béton ; Fleche (tourne autour de l'axe du mât) : cabine
    éclairée, flèche en treillis vers -Y, contre-flèche et lest, haubans, feux rouges, projecteur sous la poulie ;
    Crochet (monte et descend sous la poulie) : électro-aimant avec ses chaînes et un morceau de tôle collé."""
    m = Machine("Grue")
    cx, cy = 0.0, 3.0
    m.boite("Beton", -3.0, 3.0, 0.0, 6.0, 0, 1.2, sans=("bas",))
    m.boite("Rayures", -3.02, 3.02, -0.02, 0.0, 0.3, 0.8, sans=("arriere", "bas", "haut"))
    a = 1.1
    coins = [(cx - a, cy - a), (cx + a, cy - a), (cx + a, cy + a), (cx - a, cy + a)]
    z0, z1, pas = 1.2, 22.0, 2.6
    for (x, y) in coins:
        m.boite("Jaune", x - 0.14, x + 0.14, y - 0.14, y + 0.14, z0, z1, sans=("bas", "haut"))
        m.boite("Acier", x - 0.3, x + 0.3, y - 0.3, y + 0.3, z0, z0 + 0.15, sans=("bas",))
    n = int((z1 - z0) / pas)
    for k in range(n + 1):
        z = z0 + k * pas
        for i in range(4):
            p, q = coins[i], coins[(i + 1) % 4]
            m.barre("Jaune", (p[0], p[1], z), (q[0], q[1], z), 0.12)
            if k < n:
                if (k + i) % 2:
                    m.barre("Jaune", (p[0], p[1], z), (q[0], q[1], z + pas), 0.1)
                else:
                    m.barre("Jaune", (q[0], q[1], z), (p[0], p[1], z + pas), 0.1)
    m.vcyl("Fonte", cx, cy, z1, 22.6, 1.4, n=12)
    m.vcyl("Neon_Rouge", cx + a, cy + a, 12.0, 12.3, 0.12, n=6)  # feu à mi-hauteur
    # ---- Fleche ----
    g = "Fleche"
    zf = 22.6
    m.boite("Jaune", cx - 1.5, cx + 1.5, cy - 1.5, cy + 2.0, zf, zf + 0.6, g=g)
    # cabine accrochée à droite, vitrée, lampe ambre dedans
    kx0, kx1, ky0, ky1 = cx + 1.5, cx + 3.4, cy - 1.9, cy + 0.6
    m.boite("Jaune", kx0, kx1, ky0 + 0.6, ky1, zf - 1.8, zf + 0.8, g=g)
    m.boite("Verre", kx0, kx1, ky0, ky0 + 0.6, zf - 1.8, zf + 0.8, g=g, sans=("arriere",))
    m.boite("Jaune", kx0, kx1, ky0, ky0 + 0.6, zf - 1.8, zf - 1.1, g=g)
    m.boite("Neon_Ambre", kx0 + 0.4, kx1 - 0.4, ky0 + 0.7, ky0 + 0.8, zf + 0.2, zf + 0.6, g=g)
    m.boite("Suie", kx0, kx1, ky0 + 0.6, ky1, zf + 0.8, zf + 0.9, g=g)
    # flèche en treillis triangulaire vers -Y
    L = 22.0
    yb = cy - L
    bas_g, bas_d, haut = (cx - 0.7, zf + 0.6), (cx + 0.7, zf + 0.6), (cx, zf + 1.9)
    for (x, z) in (bas_g, bas_d, haut):
        m.barre("Jaune", (x, cy, z), (x, yb, z), 0.2, g=g)
    npan = 11
    for k in range(npan + 1):
        y = cy - k * L / npan
        m.barre("Jaune", (bas_g[0], y, bas_g[1]), (bas_d[0], y, bas_d[1]), 0.1, g=g)
        if k < npan:
            y2 = cy - (k + 1) * L / npan
            for (x, z) in (bas_g, bas_d):
                if k % 2:
                    m.barre("Jaune", (x, y, z), (haut[0], y2, haut[1]), 0.09, g=g)
                else:
                    m.barre("Jaune", (haut[0], y, haut[1]), (x, y2, z), 0.09, g=g)
    # contre-flèche vers +Y et lest en béton
    yc = cy + 7.5
    for x in (cx - 0.7, cx + 0.7):
        m.barre("Jaune", (x, cy, zf + 0.6), (x, yc, zf + 0.6), 0.2, g=g)
    for k in range(4):
        y = cy + 1.5 + k * 1.8
        m.barre("Jaune", (cx - 0.7, y, zf + 0.6), (cx + 0.7, y, zf + 0.6), 0.1, g=g)
    m.boite("Beton", cx - 1.2, cx + 1.2, yc - 2.6, yc, zf - 0.9, zf + 1.1, g=g)
    m.boite("Rayures", cx - 1.22, cx + 1.22, yc - 0.02, yc + 0.02, zf - 0.2, zf + 0.4, g=g)
    # mâture (pointe) et haubans vers le bout de flèche et le lest
    zp = zf + 5.4
    for x in (cx - 0.6, cx + 0.6):
        m.barre("Jaune", (x, cy - 0.6, zf + 0.6), (cx, cy, zp), 0.16, g=g)
        m.barre("Jaune", (x, cy + 0.9, zf + 0.6), (cx, cy, zp), 0.16, g=g)
    m.barre("Acier", (cx, cy, zp), (cx, yb + 0.4, haut[1]), 0.07, g=g)
    m.barre("Acier", (cx, cy, zp), (cx, cy - L * 0.5, haut[1]), 0.07, g=g)
    m.barre("Acier", (cx, cy, zp), (cx, yc - 1.2, zf + 1.1), 0.07, g=g)
    m.vcyl("Neon_Rouge", cx, cy, zp, zp + 0.3, 0.16, n=6, g=g)
    m.vcyl("Neon_Rouge", cx, yb + 0.2, haut[1] + 0.1, haut[1] + 0.4, 0.16, n=6, g=g)
    # poulie au bout et projecteur dessous (lumière vert mercure, ajoutée dans Roblox)
    px, py, pz = REPERES["Grue"]["Poulie"]
    m.boite("Fonte", px - 0.45, px + 0.45, py - 0.45, py + 0.45, pz - 0.2, zf + 0.6, g=g)
    m.cyl("AcierUse", (px - 0.5, py, pz + 0.15), (px + 0.5, py, pz + 0.15), 0.4, 8, g=g)
    jx, jy, jz = REPERES["Grue"]["Projecteur"]
    m.boite("Fonte", jx - 0.5, jx + 0.5, jy - 0.35, jy + 0.35, jz - 0.45, jz, g=g)
    m.quad("Neon_Mercure", [(jx - 0.4, jy - 0.28, jz - 0.46), (jx - 0.4, jy + 0.28, jz - 0.46), (jx + 0.4, jy + 0.28, jz - 0.46), (jx + 0.4, jy - 0.28, jz - 0.46)], g=g)
    # ---- Crochet : électro-aimant ----
    g = "Crochet"
    hx, hy, hz = PIVOTS["Grue"]["Crochet"]
    m.vcyl("Fonte", hx, hy, hz - 0.5, hz, 0.25, n=6, g=g)
    m.boite("AcierUse", hx - 0.35, hx + 0.35, hy - 0.08, hy + 0.08, hz - 0.8, hz - 0.4, g=g)
    zd = hz - 2.6
    for k in range(4):
        aa = math.pi / 4 + k * math.pi / 2
        m.barre("Acier", (hx, hy, hz - 0.6), (hx + 1.3 * math.cos(aa), hy + 1.3 * math.sin(aa), zd + 0.6), 0.07, g=g)
    m.vcyl("Fonte", hx, hy, zd - 0.6, zd + 0.6, 1.9, n=10, g=g)
    m.vcyl("Rayures", hx, hy, zd + 0.15, zd + 0.4, 1.93, n=10, g=g, bas=False, haut=False)
    m.vcyl("AcierUse", hx, hy, zd + 0.6, zd + 0.75, 1.2, n=10, g=g, bas=False)
    m.bloc("Rouille", (hx + 0.4, hy - 0.2, zd - 0.7), (2.6, 1.8, 0.12), rot=(6, -4, 20), g=g)  # tôle collée dessous
    m.bloc("Sarcelle", (hx - 0.7, hy + 0.5, zd - 0.8), (1.2, 0.8, 0.3), rot=(-10, 8, 60), g=g)
    return m


# --- ferraille (morceaux réutilisables) -----------------------------------------------------------------
def tas(nom, r, h, nb, graine, poutres=2):
    """Tas : monticule irrégulier à facettes, hérissé de plaques, tuyaux et poutres qui dépassent (silhouette
    découpée en contre-jour). Moins de 800 triangles."""
    m = Machine(nom)
    rg = random.Random(graine)
    n = 11
    anneaux = []
    for k, (t, f) in enumerate(((0.0, 1.0), (0.35, 0.78), (0.65, 0.48), (0.88, 0.2))):
        anneau = []
        for i in range(n):
            a = 2 * math.pi * i / n + k * 0.3
            rr = r * f * rg.uniform(0.82, 1.12)
            anneau.append((rr * math.cos(a), r + rr * math.sin(a) * 0.85, h * t * rg.uniform(0.9, 1.08) if k else 0.0))
        anneaux.append(anneau)
    bm = m._b("Corps", "Rouille")
    vs = [[bm.verts.new(p) for p in an] for an in anneaux]
    for k in range(len(vs) - 1):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((vs[k][i], vs[k][j], vs[k + 1][j], vs[k + 1][i]))
    som = bm.verts.new((rg.uniform(-0.1, 0.1) * r, r + rg.uniform(-0.1, 0.1) * r, h))
    for i in range(n):
        bm.faces.new((vs[-1][i], vs[-1][(i + 1) % n], som))
    # débris en surface
    mats = ["AcierUse", "Acier", "Sarcelle", "Tole", "Orange", "Rouille", "AcierUse", "Fonte"]
    for _ in range(nb):
        t = rg.uniform(0.05, 0.85)
        a = rg.uniform(0, 2 * math.pi)
        rr = r * (1 - t) * 0.92
        p = (rr * math.cos(a), r + rr * math.sin(a) * 0.85, h * t + 0.1)
        typ = rg.random()
        if typ < 0.55:
            m.bloc(rg.choice(mats), p, (rg.uniform(1.2, 3.2), rg.uniform(0.9, 2.4), rg.uniform(0.1, 0.25)),
                   rot=(rg.uniform(-50, 50), rg.uniform(-50, 50), rg.uniform(0, 360)))
        elif typ < 0.8:
            q = Vector(p) + Vector((rg.uniform(-1, 1), rg.uniform(-1, 1), rg.uniform(-0.2, 0.8))).normalized() * rg.uniform(1.5, 3.5)
            m.cyl(rg.choice(["AcierUse", "Rouille", "Acier"]), p, q, rg.uniform(0.2, 0.4), 6, bas=False)
        else:
            m.bloc(rg.choice(mats), p, (rg.uniform(0.8, 1.6),) * 2 + (rg.uniform(0.6, 1.2),),
                   rot=(rg.uniform(-30, 30), rg.uniform(-30, 30), rg.uniform(0, 360)))
    # poutres et tuyaux qui dépassent nettement du haut (silhouette)
    for k in range(poutres):
        a = rg.uniform(0, 2 * math.pi)
        base = Vector((0.35 * r * math.cos(a), r + 0.3 * r * math.sin(a), h * 0.55))
        tete = base + Vector((rg.uniform(-0.5, 0.5), rg.uniform(-0.5, 0.5), 1)).normalized() * h * rg.uniform(0.55, 0.8)
        if k % 2 == 0:
            m.poutre("Acier", base, tete, 0.5, 0.18, cote=(1, 0, 0))
        else:
            m.cyl("Rouille", base, tete, 0.3, 6, bas=False)
    return m


def carcasse_voiture():
    """Carcasse de voiture volante : coque en coin (peinture vert passé), verrière cassée, 2 réacteurs latéraux,
    portière arrachée posée contre. Posée de travers sur le grand tas."""
    m = Machine("Carcasse_Voiture")
    L, W = 7.0, 3.4
    # coque : profil le long de x (y, z) puis panneaux
    prof = [(0.4, 0.0), (W - 0.4, 0.0), (W, 0.6), (W - 0.2, 1.4), (0.2, 1.4), (0.0, 0.6)]
    m.prisme_x("Sarcelle", -L / 2, L / 2, prof)
    m.quad("Sarcelle", [(-L / 2, 0.2, 1.4), (-L / 2 - 1.2, 0.5, 0.7), (-L / 2 - 1.2, W - 0.5, 0.7), (-L / 2, W - 0.2, 1.4)], double=True)  # nez
    # verrière cassée : arceaux et un pan de verre
    for x in (-1.6, 0.4, 1.6):
        m.poutre("Fonte", (x, 0.4, 1.4), (x - 0.4, W / 2, 2.4), 0.14, 0.14)
        m.poutre("Fonte", (x - 0.4, W / 2, 2.4), (x, W - 0.4, 1.4), 0.14, 0.14)
    m.quad("Verre", [(0.4, 0.45, 1.45), (1.6, 0.45, 1.45), (1.2, W / 2, 2.35), (0.0, W / 2, 2.35)], double=True)
    # réacteurs
    for y in (-0.5, W + 0.5):
        m.cyl("AcierUse", (-1.5, y, 0.8), (2.2, y, 0.8), 0.7, 8)
        m.cyl("Suie", (2.2, y, 0.8), (2.5, y, 0.8), 0.55, 8, bas=False)
        m.poutre("Fonte", (0.0, y, 0.8), (0.0, (0.4 if y < 0 else W - 0.4), 0.8), 0.5, 0.2)
    m.plaque("Rouille", -2.8, -0.5, 0.2, 1.2, -0.01)
    m.plaque("Rouille", 1.0, 3.0, 0.5, 1.3, -0.01)
    m.bloc("Sarcelle", (2.8, W + 1.4, 0.6), (1.8, 0.1, 1.2), rot=(10, 0, 25))  # portière
    m.bloc("Neon_Rose", (-3.0, 1.2, 0.95), (0.08, 0.8, 0.1))  # feu avant encore allumé (rose)
    return m


def carcasse_mecha():
    """Carcasse de mécha de combat (débris de la faille) : torse à pans, tête à visière morte, épaule et bras
    arraché, câbles qui pendent. Affalée contre la clôture."""
    m = Machine("Carcasse_Mecha")
    prof = [(0.0, 0.0), (2.8, 0.0), (3.2, 2.6), (2.6, 4.2), (0.4, 4.2), (-0.2, 2.6)]
    m.prisme_x("AcierUse", -1.9, 1.9, prof)
    m.boite("Fonte", -1.6, 1.6, -0.1, 0.2, 1.0, 3.2)  # plastron
    m.plaque("Rouille", -1.4, 0.2, 1.2, 2.6, -0.11)
    m.boite("Rayures", 0.8, 1.6, -0.12, -0.1, 2.6, 3.0)
    # tête penchée, visière sombre
    m.bloc("Acier", (0.2, 1.2, 4.9), (1.6, 1.6, 1.2), rot=(18, 0, 14))
    m.bloc("Verre", (0.15, 0.4, 4.95), (1.2, 0.08, 0.35), rot=(18, 0, 14))
    # épaule et bras
    m.bloc("AcierUse", (2.6, 1.4, 3.6), (1.6, 2.0, 1.4), rot=(0, 20, 0))
    m.cyl("Fonte", (2.9, 1.2, 3.0), (3.6, 0.2, 0.7), 0.45, 8)
    m.bloc("Acier", (3.7, -0.2, 0.4), (1.2, 1.4, 0.8), rot=(0, 0, 30))
    m.cyl("Acier", (-2.0, 1.4, 3.6), (-2.4, 1.6, 3.4), 0.6, 8)  # moignon d'épaule gauche
    m.tube("Caoutchouc", [(-2.2, 1.0, 3.3), (-2.4, 0.4, 2.0), (-2.1, -0.2, 0.2)], 0.07, n=4)
    m.tube("Caoutchouc", [(-2.3, 1.4, 3.2), (-2.6, 0.9, 1.6), (-2.7, 0.5, 0.1)], 0.07, n=4)
    m.boite("Sarcelle", -1.9, 1.9, 2.6, 3.2, 0, 0.6)  # bassin
    return m


def balle():
    """Balle de ferraille compressée (cube de 3), cerclée de 2 feuillards, des bouts qui dépassent."""
    m = Machine("Balle")
    s = 3.0
    m.boite("Rouille", -s / 2, s / 2, 0.0, s, 0, s)
    for (x0, x1) in ((-0.9, -0.7), (0.7, 0.9)):
        m.boite("Acier", x0, x1, -0.04, s + 0.04, -0.01, s + 0.04, sans=("bas",))
    m.plaque("Sarcelle", -1.4, -0.2, 0.3, 1.4, -0.01)
    m.plaque("Tole", 0.1, 1.3, 1.6, 2.7, -0.01)
    m.plaque("AcierUse", -1.2, 0.4, 2.0, 2.8, -0.01)
    m.plaque_x("Orange", 0.4, 2.0, 0.5, 2.0, s / 2 + 0.01)
    m.plaque_x("AcierUse", 1.0, 2.6, 0.4, 1.8, -s / 2 - 0.01, vers_plus=False)
    m.quad("Sarcelle", [(-1.3, 0.5, s + 0.01), (0.2, 0.5, s + 0.01), (0.2, 1.8, s + 0.01), (-1.3, 1.8, s + 0.01)])
    m.cyl("AcierUse", (0.8, 0.6, s - 0.4), (1.9, -0.5, s + 0.4), 0.15, 6, bas=False)
    m.bloc("Tole", (-1.3, 2.2, s + 0.15), (1.2, 0.1, 0.8), rot=(70, 0, 30))
    return m


def fut():
    """Fût de 200 litres cabossé, 2 cerclages, couvercle, étiquette jaune."""
    m = Machine("Fut")
    m.vcyl("Orange", 0, 0.9, 0, 2.9, 0.9, n=10)
    for z in (0.95, 1.95):
        m.vcyl("Rouille", 0, 0.9, z, z + 0.12, 0.94, n=10, bas=False, haut=False)
    m.vcyl("Fonte", 0, 0.9, 2.9, 2.95, 0.8, n=10, bas=False)
    m.plaque("Rayures", -0.35, 0.35, 1.2, 1.7, 0.0)
    return m


def pneu():
    """Pneu de camion, posé à plat (tore à 10 × 5 faces)."""
    m = Machine("Pneu")
    bm = m._b("Corps", "Caoutchouc")
    R, r, n, k = 1.3, 0.45, 10, 5
    vs = []
    for i in range(n):
        a = 2 * math.pi * i / n
        ring = []
        for j in range(k):
            b = 2 * math.pi * j / k
            rr = R + r * math.cos(b)
            ring.append(bm.verts.new((rr * math.cos(a), R + r + rr * math.sin(a), r + r * math.sin(b))))
        vs.append(ring)
    for i in range(n):
        for j in range(k):
            bm.faces.new((vs[i][j], vs[(i + 1) % n][j], vs[(i + 1) % n][(j + 1) % k], vs[i][(j + 1) % k]))
    m.vcyl("Fonte", 0, R + r, 0.2, 0.7, 0.75, n=8)
    return m


def plaque():
    """Plaque de blindage pliée en deux (débris de combat), bord déchiré."""
    m = Machine("Plaque")
    m.bloc("AcierUse", (0, 1.2, 0.08), (3.6, 2.4, 0.16))
    m.bloc("AcierUse", (0, 2.8, 0.75), (3.6, 1.6, 0.16), rot=(55, 0, 0))
    m.quad("Rouille", [(-1.6, 0.4, 0.17), (0.4, 0.4, 0.17), (0.0, 1.8, 0.17), (-1.6, 2.0, 0.17)])
    m.quad("Sarcelle", [(0.8, 0.6, 0.17), (1.7, 0.6, 0.17), (1.7, 1.6, 0.17), (1.1, 1.9, 0.17)])
    return m


def tuyau():
    """Gros tuyau coudé, bride au bout."""
    m = Machine("Tuyau")
    pts = [(-2.6, 0.6, 0.6), (0.6, 0.6, 0.6), (1.6, 1.2, 1.2), (2.2, 1.8, 2.6)]
    m.tube("Rouille", pts, 0.55, n=8)
    m.cyl("AcierUse", (-2.7, 0.6, 0.6), (-2.5, 0.6, 0.6), 0.8, 8)
    m.cyl("AcierUse", (2.12, 1.72, 2.4), (2.26, 1.86, 2.75), 0.8, 8)
    return m


def moteur():
    """Bloc moteur arraché : carter, 4 cylindres, culasse, poulie, câbles."""
    m = Machine("Moteur")
    m.boite("Fonte", -1.4, 1.4, 0.2, 1.8, 0, 1.2, sans=("bas",))
    m.prisme_x("AcierUse", -1.3, 1.3, [(0.35, 1.2), (1.65, 1.2), (1.95, 2.2), (0.05, 2.2)])
    for x in (-0.9, -0.3, 0.3, 0.9):
        m.vcyl("Acier", x, 1.0, 2.2, 2.6, 0.24, n=6)
    m.cyl("Rouille", (1.4, 0.8, 0.8), (1.7, 0.8, 0.8), 0.55, 8)
    m.tube("Caoutchouc", [(-1.4, 1.2, 1.8), (-1.9, 0.6, 1.2), (-2.0, 0.2, 0.1)], 0.08, n=4)
    return m


def neon_casse():
    """Morceau d'enseigne cassée : cadre tordu, tube rose brisé (Neon, grésille dans Roblox), électrodes."""
    m = Machine("Neon_Casse")
    m.poutre("AcierUse", (-1.6, 0.3, 0.15), (1.8, 0.3, 0.5), 0.12, 0.3, cote=(0, 0, 1))
    m.poutre("AcierUse", (-1.6, 0.3, 0.15), (-1.4, 0.3, 2.2), 0.12, 0.3, cote=(1, 0, 0))
    m.tube("Neon_Rose", [(-1.2, 0.15, 0.6), (-1.2, 0.15, 1.9), (0.2, 0.15, 1.9), (0.2, 0.15, 1.2)], 0.07, n=6)
    m.tube("Neon_Rose", [(0.6, 0.15, 1.0), (1.2, 0.15, 0.6)], 0.07, n=6)
    for p in ((-1.2, 0.2, 0.55), (0.2, 0.2, 1.15), (1.25, 0.2, 0.55)):
        m.bloc("Fonte", p, (0.2, 0.25, 0.25))
    return m


def ecran_casse():
    """Vieil écran holographique fendu, posé de travers : boîtier, dalle cyan (grésille), pied tordu."""
    m = Machine("Ecran_Casse")
    m.boite("Fonte", -1.3, 1.3, 0.2, 0.9, 0.0, 1.8)
    m.quad("Neon_Cyan", [(-1.15, 0.19, 0.15), (1.15, 0.19, 0.15), (1.15, 0.19, 1.05), (-0.4, 0.19, 1.65)])
    m.quad("Fonte", [(-1.15, 0.185, 1.05), (1.15, 0.185, 1.05), (1.15, 0.185, 1.65), (-0.4, 0.185, 1.65)])
    m.cyl("Acier", (0.3, 0.9, 0.6), (1.4, 1.6, 0.05), 0.08, 4, bas=False)
    return m


def conteneur():
    """Conteneur maritime de 12 × 5,2 × 5,2 : flancs nervurés, portes au bout (+x), coins renforcés.
    Couleur de peinture choisie à la pose (Tole teintée)."""
    m = Machine("Conteneur")
    L, W, H = 12.0, 5.2, 5.2
    m.boite("Tole", -L / 2, L / 2, 0, W, 0.15, H)
    for k in range(13):
        x = -L / 2 + 0.5 + k * (L - 1.0) / 12
        for y, s in ((-0.06, 1), (W + 0.06, -1)):
            m.boite("Tole", x - 0.15, x + 0.15, min(y, y + s * 0.06), max(y, y + s * 0.06), 0.4, H - 0.3, sans=("haut", "bas"))
    for x in (-L / 2, L / 2):
        for y in (0, W):
            m.boite("Fonte", x - 0.25, x + 0.25, y - 0.25, y + 0.25, 0, H + 0.05)
    m.plaque_x("Fonte", 0.3, W - 0.3, 0.3, H - 0.3, L / 2 + 0.02)
    for y in (1.6, 2.5, 3.6):
        m.boite("AcierUse", L / 2 + 0.02, L / 2 + 0.1, y - 0.05, y + 0.05, 0.4, H - 0.4, sans=("gauche",))
    m.plaque("Rouille", -4.0, -1.8, 0.2, 2.0, -0.07)
    m.plaque("Rouille", 2.2, 3.6, 3.4, 5.0, -0.07)
    return m


def palette():
    m = Machine("Palette")
    for y in (0.1, 0.65, 1.2):
        m.boite("Bois", -0.9, 0.9, y - 0.1, y + 0.1, 0, 0.3)
    for x in (-0.75, -0.25, 0.25, 0.75):
        m.boite("Bois", x - 0.18, x + 0.18, 0.0, 1.3, 0.3, 0.38, sans=("bas",))
    return m


# --- clôture ---------------------------------------------------------------------------------------------
def grillage():
    """Module de grillage de 6 : poteaux, lisses haute et basse, treillis en losanges (rubans fins à 2 faces),
    barbelés en zigzag au-dessus. Pivot au pied, au milieu ; module de x -3 à 3."""
    m = Machine("Grillage")
    H = 6.6
    for x in (-3.0, 3.0):
        m.boite("Acier", x - 0.14, x + 0.14, -0.14, 0.14, 0, H + 1.0)
    m.boite("AcierUse", -3, 3, -0.07, 0.07, H - 0.1, H + 0.04)
    m.boite("AcierUse", -3, 3, -0.07, 0.07, 0.25, 0.35)
    # treillis : rubans en losange de 1,1 de pas, de z 0.35 à H - 0.1
    z0, z1 = 0.35, H - 0.1
    pas, w = 1.1, 0.045
    hz = z1 - z0
    k = -int(hz / pas) - 1
    while k * pas < 6:
        for sgn in (1, -1):
            # droite x = -3 + k pas + sgn (z - z0)
            pts = []
            for z in (z0, z1):
                x = -3 + k * pas + sgn * (z - z0) if sgn > 0 else 3 - k * pas - (z - z0)
                pts.append((x, z))
            (xa, za), (xb, zb) = pts
            # rogner à [-3, 3]
            def coupe(xa, za, xb, zb):
                if xb == xa:
                    return None
                ta, tb = 0.0, 1.0
                for lim in (-3.0, 3.0):
                    t = (lim - xa) / (xb - xa)
                    if lim == -3.0:
                        (ta, tb) = (max(ta, t), tb) if xb > xa else (ta, min(tb, t))
                    else:
                        (ta, tb) = (ta, min(tb, t)) if xb > xa else (max(ta, t), tb)
                if tb - ta < 0.02:
                    return None
                return (xa + (xb - xa) * ta, za + (zb - za) * ta, xa + (xb - xa) * tb, za + (zb - za) * tb)
            c = coupe(xa, za, xb, zb)
            if c:
                xa2, za2, xb2, zb2 = c
                d = Vector((xb2 - xa2, 0, zb2 - za2)).normalized()
                nn = Vector((-d.z, 0, d.x)) * w
                m.quad("Grillage", [(xa2 - nn.x, 0, za2 - nn.z), (xb2 - nn.x, 0, zb2 - nn.z), (xb2 + nn.x, 0, zb2 + nn.z), (xa2 + nn.x, 0, za2 + nn.z)], double=True)
        k += 1
    # barbelés : 2 brins en zigzag sur bras inclinés vers l'extérieur (-y)
    for x in (-3.0, 3.0):
        m.barre("Acier", (x, 0, H), (x, -0.7, H + 0.9), 0.08)
    for (dy, dz) in ((-0.3, 0.4), (-0.6, 0.8)):
        pts = []
        for i in range(13):
            x = -3 + i * 0.5
            pts.append((x, dy + (0.08 if i % 2 else -0.08), H + dz + (0.1 if i % 2 else -0.1)))
        m.tube("AcierUse", pts, 0.03, n=3)
    return m


def tole():
    """Module de tôle ondulée de 4,5 × 7 sur 2 lisses ; rouille en bas, pivot au pied, au milieu.
    Teinte de la tôle choisie à la pose (couleurs passées)."""
    m = Machine("Tole")
    m.ondule("Tole", -2.3, 2.3, 0.0, 7.0, 0.0)
    for z in (1.2, 5.6):
        m.boite("Acier", -2.25, 2.25, 0.18, 0.32, z, z + 0.18)
    m.boite("Acier", -2.3, -2.1, 0.2, 0.4, 0, 7.1)
    m.quad("Rouille", [(-2.2, -0.17, 0.0), (2.2, -0.17, 0.0), (1.8, -0.17, 1.4), (-0.4, -0.17, 0.9)])
    m.quad("Rouille", [(0.5, -0.17, 5.6), (1.2, -0.17, 5.6), (1.0, -0.17, 3.4), (0.7, -0.17, 3.8)])
    return m


def portail():
    """Portail coulissant de 6,4 (fermé) : cadre, treillis en losanges, roues sur un rail, panneau DANGER jaune."""
    m = Machine("Portail")
    W, H = 6.4, 6.8
    for (a, b, c, d) in ((-W / 2, W / 2, 0.45, 0.65), (-W / 2, W / 2, H - 0.2, H), (-W / 2, -W / 2 + 0.2, 0.45, H), (W / 2 - 0.2, W / 2, 0.45, H)):
        m.boite("AcierUse", a, b, -0.1, 0.1, c, d)
    m.barre("AcierUse", (-W / 2 + 0.2, 0, 0.65), (W / 2 - 0.2, 0, H - 0.2), 0.14)
    for i in range(14):
        x = -W / 2 + 0.2 + i * (W - 0.4) / 13
        m.boite("Grillage", x - 0.03, x + 0.03, -0.03, 0.03, 0.65, H - 0.2, sans=("haut", "bas"))
    for x in (-W / 2 + 0.8, W / 2 - 0.8):
        m.cyl("Fonte", (x, -0.15, 0.25), (x, 0.15, 0.25), 0.22, 8)
    m.boite("Fonte", -W / 2 - 3, W / 2 + 0.5, -0.12, 0.12, 0, 0.06, sans=("bas",))  # rail
    m.boite("Rayures", -0.9, 0.9, -0.16, -0.1, 3.0, 4.2)
    m.boite("Fonte", -0.6, 0.6, -0.17, -0.16, 3.3, 3.9, sans=("arriere",))
    return m


def barriere():
    """Barrière levante rayée, baissée : socle, bras de 6 jaune et noir, feu rouge."""
    m = Machine("Barriere")
    m.boite("Fonte", -3.6, -2.8, 0.0, 0.8, 0, 1.4, sans=("bas",))
    for i in range(6):
        x = -2.8 + i
        m.boite("Rayures" if i % 2 == 0 else "Fonte", x, x + 1.0, 0.3, 0.5, 1.05, 1.3)
    m.boite("Neon_Rouge", -3.4, -3.0, -0.02, 0.0, 1.1, 1.3, sans=("arriere",))
    m.boite("Acier", 2.9, 3.3, 0.2, 0.6, 0, 1.05, sans=("bas",))
    return m


# --- lumières du lieu ------------------------------------------------------------------------------------
def projecteur():
    """Mât d'éclairage de 16 : 2 projecteurs à vapeur de mercure (face vert pâle en Neon) tournés vers -Y."""
    m = Machine("Projecteur")
    m.boite("Beton", -0.7, 0.7, 0.0, 1.4, 0, 0.5, sans=("bas",))
    m.boite("Acier", -0.25, 0.25, 0.45, 0.95, 0.5, 16.0, sans=("bas",))
    m.boite("Acier", -1.6, 1.6, 0.5, 0.9, 15.6, 15.9)
    for x in (-1.1, 1.1):
        m.bloc("Fonte", (x, 0.2, 15.3), (1.1, 0.7, 0.8), rot=(-35, 0, 0))
        m.bloc("Neon_Mercure", (x, -0.15, 15.08), (0.9, 0.05, 0.6), rot=(-35, 0, 0))
    m.tube("Caoutchouc", [(0.3, 0.95, 15.6), (0.35, 1.0, 8.0), (0.3, 0.95, 0.5)], 0.05, n=4)
    m.boite("Fonte", 0.25, 0.75, 0.6, 1.0, 2.2, 3.2)
    return m


def brasero():
    """Brasero (fût percé) : feu orange en flammes croisées (Feu, vacille dans Roblox), grille, braises.
    Sert de contre-jour chaud derrière les tas."""
    m = Machine("Brasero")
    m.vcyl("Rouille", 0, 0.8, 0, 2.5, 0.8, n=8, haut=False)
    for k in range(6):
        a = 2 * math.pi * k / 6 + 0.3
        x, y = 0.81 * math.cos(a), 0.8 + 0.81 * math.sin(a)
        m.quad("Neon_Orange", [(x - 0.12 * math.sin(a), y + 0.12 * math.cos(a), 0.9), (x + 0.12 * math.sin(a), y - 0.12 * math.cos(a), 0.9),
                               (x + 0.12 * math.sin(a), y - 0.12 * math.cos(a), 1.2), (x - 0.12 * math.sin(a), y + 0.12 * math.cos(a), 1.2)])
    m.disque("Neon_Ambre", 0, 0.8, 2.3, 0.72, n=8)
    g = "Feu"
    for k in range(3):
        a = k * math.pi / 3
        dx, dy = 0.6 * math.cos(a), 0.6 * math.sin(a)
        m.quad("Neon_Orange", [(-dx, 0.8 - dy, 2.35), (dx, 0.8 + dy, 2.35), (dx * 0.3, 0.8 + dy * 0.3, 3.3), (-dx * 0.2, 0.8 - dy * 0.2, 3.6)], g=g, double=True)
    m.barre("Fonte", (-0.8, 0.8, 2.45), (0.8, 0.8, 2.45), 0.08)
    m.barre("Fonte", (0, 0.0, 2.45), (0, 1.6, 2.45), 0.08)
    return m


CONSTRUCTEURS = {
    "Guerite": guerite, "Broyeur": broyeur, "Tapis": tapis, "Grue": grue,
    "Tas_Grand": lambda: tas("Tas_Grand", 11.0, 13.0, 36, 1, poutres=4),
    "Tas_Moyen": lambda: tas("Tas_Moyen", 7.0, 6.5, 24, 2, poutres=2),
    "Tas_Petit": lambda: tas("Tas_Petit", 4.0, 2.8, 14, 3, poutres=1),
    "Carcasse_Voiture": carcasse_voiture, "Carcasse_Mecha": carcasse_mecha, "Balle": balle, "Fut": fut,
    "Pneu": pneu, "Plaque": plaque, "Tuyau": tuyau, "Moteur": moteur, "Neon_Casse": neon_casse,
    "Ecran_Casse": ecran_casse, "Conteneur": conteneur, "Palette": palette,
    "Grillage": grillage, "Tole": tole, "Portail": portail, "Barriere": barriere,
    "Projecteur": projecteur, "Brasero": brasero,
}
FERRAILLE = ["Tas_Grand", "Tas_Moyen", "Tas_Petit", "Carcasse_Voiture", "Carcasse_Mecha", "Balle", "Fut", "Pneu",
             "Plaque", "Tuyau", "Moteur", "Neon_Casse", "Ecran_Casse", "Palette"]
ORDRE = list(CONSTRUCTEURS) + ["Enseigne_Nom", "Enseigne_Kana"]
DECALE = {}
_x = 0.0
for _m in ORDRE:
    DECALE[_m] = _x
    _x += 40.0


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
    ns = {"GLYPHES_NEON": GLYPHES_NEON}
    exec(open(os.path.join(OUTILS, "blender_enseignes.py"), encoding="utf-8").read(), ns)
    res.update(ns["enseignes_casse"](coll, DECALE["Enseigne_Nom"], DECALE["Enseigne_Kana"]))
    bilan = {}
    for modele, objs in res.items():
        t = sum(tri(o) for o in objs)
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = [min(p[i] for p in pts) for i in range(3)]
        hi = [max(p[i] for p in pts) for i in range(3)]
        lo[0] -= DECALE[modele]
        hi[0] -= DECALE[modele]
        limite = 800 if modele in FERRAILLE else 6000
        bilan[modele] = {"triangles": t, "min": [round(v, 2) for v in lo], "max": [round(v, 2) for v in hi]}
        print(f"{modele:17s} {t:5d} tri  x {lo[0]:6.2f}..{hi[0]:6.2f}  y {lo[1]:6.2f}..{hi[1]:6.2f}  z {lo[2]:6.2f}..{hi[2]:6.2f}"
              + ("   TROP LOURD" if t >= limite else ""))
    print("TOTAL", sum(b["triangles"] for b in bilan.values()))
    return res, bilan


# --- implantation (repère du Comptoir) ---------------------------------------------------------------------
# Comptoir (Nexus.Jeu.Stations.Dechetterie.Comptoir) : en (66, 1.7, 64) du centre du Nexus, tourné vers la place.
# Chaque entrée : modèle, x, z (décalage depuis le Comptoir, axes du monde : x est, z sud), lacet en degrés
# (Roblox, CFrame.Angles(0, lacet, 0) : la face avant regarde (-sin, 0, -cos)), y, teinte, tags.
# "C" à la place de x : posé dans le repère du Comptoir lui-même (x à droite, z vers l'arrière, lacet relatif).
COMPTOIR = (66.0, 1.7, 64.0)
COULEURS_TOLE = ["6A5A4C", "6E4A36", "2F5552", "7A4A2A", "565E70", "5A4A3E"]


def _yaw_vers(dx, dz):
    return math.degrees(math.atan2(-dx, -dz))


def implantation():
    L = []
    def add(nom, x, z, lacet=0.0, y=0.0, teinte=None, repere="monde", **extra):
        e = {"modele": nom, "x": round(x, 2), "z": round(z, 2), "lacet": round(lacet, 1), "y": round(y, 2), "repere": repere}
        if teinte:
            e["teinte"] = teinte
        e.update(extra)
        L.append(e)
    # devant : guérite derrière le Comptoir (sa face avant au dos du Comptoir, 1,5 derrière son centre),
    # portique KUZU YARD juste derrière, ジャンク sur son mât à gauche (repère du Comptoir)
    add("Guerite", 0, 1.5, 0, repere="comptoir")
    add("Enseigne_Nom", 0, 2.2, 0, repere="comptoir")
    add("Enseigne_Kana", -11.0, 3.2, 0, repere="comptoir")
    # pan coupé de part et d'autre de la guérite : grillage (repère du Comptoir)
    for xx in (-8.4, 8.4):
        add("Grillage", xx, 1.8, 0, repere="comptoir")
    rg = random.Random(5)
    # clôtures : grillage au nord (rue de la boutique) et à l'ouest (avenue), barbelés vers l'extérieur ;
    # tôles au sud et à l'est, face rouillée vers la cour
    def cote(nom, a, b, pas, lacet, teinte=False):
        a, b = Vector(a), Vector(b)
        n = max(1, math.ceil((b - a).length / pas))
        for i in range(n):
            p = a.lerp(b, (i + 0.5) / n)
            add(nom, p.x, p.y, lacet + (rg.uniform(-2.5, 2.5) if nom == "Tole" else 0),
                teinte=rg.choice(COULEURS_TOLE) if teinte else None)
    add("Portail", 11.4, -6.0, 0)
    add("Barriere", 11.4, -8.6, 0)
    cote("Grillage", (14.6, -6.0), (56.0, -6.0), 6.0, 0)
    cote("Grillage", (-8.0, 8.5), (-8.0, 48.0), 6.0, 90)
    cote("Tole", (-8.0, 48.0), (56.0, 48.0), 4.5, 0, True)
    cote("Tole", (56.0, 48.0), (56.0, -6.0), 4.5, 90, True)

    def centre(nom, cx, cz, lacet, r, **k):
        # pivot d'un tas (centre en y = r dans Blender, soit r derrière le pivot)
        a = math.radians(lacet)
        add(nom, cx - r * math.sin(a), cz - r * math.cos(a), lacet, **k)
    # grue : mât en M (pivot 3 devant), flèche au repos vers le grand tas T1 ; elle va poser sur le petit tas T2
    # T1 : point de prise sur le flanc du grand tas (4 du centre C1, côté grue), T2 : sommet du petit tas
    M, T2 = Vector((47.0, 4.0)), Vector((36.2, 22.8))
    dir1 = Vector((-0.87, 0.49)).normalized()
    C1 = M + dir1 * 25.6
    T1 = M + dir1 * 21.6
    f1, f2 = (T1 - M).normalized(), (T2 - M).normalized()
    lacet_g = _yaw_vers(f1.x, f1.y)
    a = math.radians(lacet_g)
    tourne = math.degrees(math.atan2(f1.x * f2.y - f1.y * f2.x, f1.dot(f2)))
    add("Grue", M.x - 3 * math.sin(a), M.y - 3 * math.cos(a), lacet_g,
        grue={"Angle": round(-tourne, 1), "Descente1": 5.6, "Descente2": 11.0})
    # broyeur (fente au nord), tapis qui arrive de l'ouest au-dessus du bord de la trémie
    add("Broyeur", 48.5, 31.5, 0)
    add("Tapis", 33.5, 38.8, 180)
    # ferraille
    centre("Tas_Grand", C1.x, C1.y, 20, 11.0)
    centre("Tas_Moyen", 13.0, 33.0, 140, 7.0)
    centre("Tas_Petit", T2.x, T2.y, 250, 4.0)
    centre("Tas_Petit", 4.0, 20.0, 60, 4.0)
    add("Carcasse_Voiture", C1.x - 2.2, C1.y + 1.0, 35, y=8.6)
    add("Carcasse_Mecha", 52.0, 20.0, 90 - 25)
    for i, zz in enumerate((14.0, 17.2, 20.4, 23.6, 26.8, 30.0)):
        add("Balle", -5.4, zz, 90 + rg.uniform(-6, 6))
        if i % 3 != 2:
            add("Balle", -5.4, zz + 0.2, 90 + rg.uniform(-6, 6), y=3.0)
    add("Conteneur", 6.0, 44.6, 180 + 2, teinte="2F5552")
    add("Conteneur", 19.0, 44.6, 180 - 1, teinte="7A4A2A")
    add("Conteneur", 12.0, 44.8, 180 + 4, y=5.2, teinte="6E4A36")
    for (x, z, r) in ((30.0, 27.0, 10), (14.0, 24.0, 70), (32.0, 1.0, 200), (8.0, 12.0, 300), (40.0, 44.0, 30), (41.0, 45.6, 80)):
        add("Fut", x, z, r)
    add("Pneu", 20.0, 30.0, 15)
    add("Pneu", 20.4, 30.3, 70, y=0.9)
    add("Pneu", 38.0, 16.0, 40)
    add("Plaque", 16.0, 6.0, 30)
    add("Plaque", 33.0, 30.0, 110)
    add("Tuyau", 4.0, 40.0, 75)
    add("Moteur", 28.0, -1.0, 160)
    add("Palette", 2.0, 30.0, 10)
    add("Palette", 2.2, 30.1, 25, y=0.38)
    add("Neon_Casse", C1.x + 4.0, C1.y + 3.0, 220, y=6.4, tag="NexusGresille")
    add("Neon_Casse", 13.0, 30.5, 120, y=2.6, tag="NexusGresille")
    add("Ecran_Casse", 41.0, -2.0, 200, tag="NexusGresille")
    # lumières : projecteurs aux coins (celui du sud-est en contre-jour vert sur les tas vus de l'avenue),
    # braseros derrière les tas (contre-jour chaud)
    add("Projecteur", -6.0, 46.0, _yaw_vers(30, -30))
    add("Projecteur", 54.0, 46.0, _yaw_vers(-30, -34))
    add("Projecteur", 54.0, -4.0, _yaw_vers(-28, 18))
    add("Brasero", 36.0, 28.0, 0)
    add("Brasero", 26.0, 41.0, 0)
    return L


# --- scène de nuit (rendus) ---------------------------------------------------------------------------------
def _repere_monde(e):
    """Matrice Blender (monde) du pivot d'une entrée d'implantation."""
    cx, cy, cz = COMPTOIR
    look = Vector((-cx, -cz)).normalized()
    lacet_c = math.degrees(math.atan2(-look.x, -look.y))
    if e["repere"] == "comptoir":
        a = math.radians(lacet_c)
        # x à droite et z vers l'arrière du Comptoir (CFrame du Comptoir)
        dx = e["x"] * math.cos(a) + e["z"] * math.sin(a)
        dz = -e["x"] * math.sin(a) + e["z"] * math.cos(a)
        x, z, lacet = cx + dx, cz + dz, lacet_c + e["lacet"]
    else:
        x, z, lacet = cx + e["x"], cz + e["z"], e["lacet"]
    y = e["y"]
    # Roblox -> Blender : (x, y, z) -> (x, -z, y) ; modèle : Blender local (xb, yb, zb) -> Roblox local (-xb, zb, yb)
    Rw = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
    Ml = Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))
    a = math.radians(lacet)
    Ry = Matrix(((math.cos(a), 0, math.sin(a)), (0, 1, 0), (-math.sin(a), 0, math.cos(a))))
    rot = (Rw @ Ry @ Ml).to_4x4()
    return Matrix.Translation(Vector((x, -z, y))) @ rot


def scene_nuit(res, suffixe="v1", vues=None):
    """Recompose la casse dans la ville de la maquette et rend les vues de nuit (mêmes caméras que la maquette)."""
    src = open(os.path.join(OUTILS, "blender_dechetterie_blocs.py"), encoding="utf-8").read()
    src = src.split("bpy.ops.wm.read_factory_settings")[0]
    ns = {"__name__": "blocs"}
    exec(src, ns)
    sc = bpy.context.scene
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.exclude = True
    for o in list(sc.collection.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    ns["ville"]()
    # sol de la cour, flaques
    ns["boite"]((90, 0.05, 85), (64, 0.1, 54), "beton", rough=0.55)
    for (x, z, r) in ((76, 70, 3.5), (98, 72, 2.5), (70, 96, 2.8), (104, 92, 2)):
        o = ns["cylindre"]((x, 0.12, z), r, 0.02, "asphalte", faces=10)
        o.data.materials[0] = ns["mat"]("asphalte", rough=0.04)
    # pose des modèles (copies liées des objets, une teinte par copie si demandée)
    for e in implantation():
        objs = res.get(e["modele"])
        if not objs:
            continue
        M = _repere_monde(e)
        for o in objs:
            c = o.copy()
            c.matrix_world = M @ Matrix.Translation(Vector((-DECALE[e["modele"]], 0, 0)))
            sc.collection.objects.link(c)
            if e.get("teinte") and o["nom"] == "Tole":
                c.material_slots[0].link = "OBJECT"
                c.material_slots[0].material = materiau("Tole", e["teinte"])
    # objets sur le tapis
    t = next(e for e in implantation() if e["modele"] == "Tapis")
    Mt = _repere_monde(t)
    for k, f in enumerate((0.25, 0.55, 0.8)):
        a, b = Vector(REPERES["Tapis"]["Bas"]), Vector(REPERES["Tapis"]["Haut"])
        p = Mt @ (a.lerp(b, f) + Vector((0, 0, 0.5)))
        bpy.ops.mesh.primitive_cube_add(size=1, location=p)
        o = bpy.context.active_object
        o.scale = (1.4, 1.2, 0.9)
        o.rotation_euler = (0.2, 0.1, k)
        o.data.materials.append(materiau(["Rouille", "Sarcelle", "AcierUse"][k]))
    _lumieres_casse(ns)
    _rendre_vues(ns, suffixe, vues)


def _lampe(ns, nom, typ, pos, coul, energie, cible=None, taille=4, angle=70):
    ld = bpy.data.lights.new(nom, typ)
    ld.energy = energie
    ld.color = _lin(coul)[:3]
    if typ == "AREA":
        ld.size = taille
    if typ == "SPOT":
        ld.spot_size = math.radians(angle)
        ld.spot_blend = 0.6
    o = bpy.data.objects.new(nom, ld)
    o.location = Vector((pos[0], -pos[2], pos[1]))
    if cible is not None:
        c = Vector((cible[0], -cible[2], cible[1]))
        o.rotation_euler = (c - o.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)
    return o


def _monde(e, x, y, z):
    """Point (repère du modèle, Blender) d'une entrée d'implantation -> (x, y, z) Roblox relatif au centre."""
    p = _repere_monde(e) @ Vector((x, y, z))
    return (p.x, p.z, -p.y)


def _lumieres_casse(ns):
    """Les mêmes lumières que dans Roblox (section 6 de nexus.luau), en watts Blender."""
    imp = implantation()
    tg = next(e for e in imp if e["modele"] == "Tas_Grand")
    global C1_MONDE
    p = _monde(tg, 0, 11.0, 0)
    C1_MONDE = (p[0], p[2])
    def e_de(nom, k=0):
        return [e for e in imp if e["modele"] == nom][k]
    g = e_de("Guerite")
    _lampe(ns, "Guerite", "POINT", _monde(g, 0, 2.0, 5.0), "5CE1FF", 500)
    _lampe(ns, "Auvent", "POINT", _monde(g, 0, -1.0, 7.6), "5CE1FF", 200)
    en = e_de("Enseigne_Nom")
    _lampe(ns, "Enseigne", "AREA", _monde(en, 0, -2.5, 12.8), "9BFF3A", 900, cible=_monde(en, 0, -30, 0), taille=12)
    ek = e_de("Enseigne_Kana")
    _lampe(ns, "Kana", "POINT", _monde(ek, 0, -2.0, 12.5), "FF4FD8", 350)
    b = e_de("Broyeur")
    _lampe(ns, "FenteDedans", "POINT", _monde(b, 0, 6.4, 6.0), "8A3FFF", 500)
    _lampe(ns, "FenteDevant", "POINT", _monde(b, 0, -2.5, 5.5), "8A3FFF", 450)
    gr = e_de("Grue")
    _lampe(ns, "Cabine", "POINT", _monde(gr, 2.4, 1.3, 22.8), "E8A05A", 120)
    for i, br in enumerate([e for e in imp if e["modele"] == "Brasero"]):
        _lampe(ns, f"Brasero{i}", "POINT", _monde(br, 0, 0.8, 3.2), "FF7A2F", 9000)
    # contre-jour vert : le projecteur du fond (sud-est) découpe les tas vus de l'avenue
    for i, pj in enumerate([e for e in imp if e["modele"] == "Projecteur"]):
        tete = _monde(pj, 0, -0.6, 15.0)
        cible = _monde(pj, 0, -24, 0)
        if i == 1:  # sud-est : vise le dos du grand tas
            cible = (C1_MONDE[0], 4.0, C1_MONDE[1])
        _lampe(ns, f"Proj{i}", "SPOT", tete, "B4FF8C", 70000 if i == 1 else 14000, cible=cible, angle=55 if i == 1 else 70)
    # projecteur de la grue (depuis le bout de flèche, vers le bas)
    pt = _monde(gr, *REPERES["Grue"]["Projecteur"])
    _lampe(ns, "GrueProj", "SPOT", pt, "B4FF8C", 6000, cible=(pt[0], 0, pt[2]), angle=55)


def _rendre_vues(ns, suffixe, vues):
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE"
    w = sc.world or bpy.data.worlds.new("Monde")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = _lin("3A2E6E")
    bg.inputs["Strength"].default_value = 1.6
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Punchy"
    except Exception:
        pass
    lune = _lampe(ns, "Lune", "SUN", (0, 80, 0), "B8C8FF", 0.6)
    lune.rotation_euler = (0.6, 0.2, -0.7)
    _glare(sc)
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    cam_d = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
    toutes = [("avenue", (36, 10, 32), (92, 7, 88), 24), ("aerien", (22, 62, 18), (92, 0, 88), 26),
              ("nord", (96, 7, 34), (98, 6, 90), 24), ("guerite", (54, 4.5, 50), (70, 7, 68), 22),
              ("rue", (52, 5.5, 46), (90, 8, 88), 20)]
    for nom, pos, cible, lens in toutes:
        if vues and nom not in vues:
            continue
        cam_d.lens = lens
        cam.location = Vector((pos[0], -pos[2], pos[1]))
        c = Vector((cible[0], -cible[2], cible[1]))
        cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"detail_{nom}_{suffixe}.png")
        bpy.ops.render.render(write_still=True)


def _glare(sc):
    if not hasattr(sc, "compositing_node_group"):
        return
    ng = bpy.data.node_groups.new("Halo", "CompositorNodeTree")
    sc.compositing_node_group = ng
    sc.render.use_compositing = True
    rl = ng.nodes.new("CompositorNodeRLayers")
    gl = ng.nodes.new("CompositorNodeGlare")
    ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    go = ng.nodes.new("NodeGroupOutput")
    ng.links.new(rl.outputs["Image"], gl.inputs["Image"])
    ng.links.new(gl.outputs["Image"], go.inputs[0])
    for k, v in (("Type", "Bloom"), ("Threshold", 1.0), ("Size", 0.5), ("Strength", 0.5)):
        if k in gl.inputs:
            try:
                gl.inputs[k].default_value = v
            except Exception:
                pass
    try:
        gl.glare_type = "BLOOM"
    except Exception:
        pass


# --- rendus de chaque modèle --------------------------------------------------------------------------------
def rendus_modeles(res, suffixe="v1", seulement=None):
    """Chaque modèle sur un sol sombre, lune froide et reflet rose : 2 vues (trois quarts avant, trois quarts
    arrière haute). Sert à juger formes et triangles ; l'ambiance se juge sur la scène de nuit."""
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
    bg.inputs["Strength"].default_value = 0.8
    cr = collection("Rendu")
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.exclude = lc.name not in (COLL, "Rendu")
    for o in bpy.context.scene.collection.objects:
        o.hide_render = True
    me = bpy.data.meshes.new("Sol")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=600)
    bm.to_mesh(me)
    bm.free()
    sol = bpy.data.objects.new("Sol", me)
    sol.location.x = 400
    me.materials.append(materiau("Caoutchouc"))
    cr.objects.link(sol)
    for nom, typ, e, rot, coul in (("Lune", "SUN", 1.6, (0.8, 0.3, -0.7), "8FA8FF"),
                                   ("Rue", "SUN", 0.4, (1.2, 0.0, 0.5), "FF4FD8"),
                                   ("Fond", "SUN", 0.5, (-1.0, 0.0, 2.6), "B4FF8C")):
        ld = bpy.data.lights.new(nom, typ)
        ld.energy = e
        ld.color = _lin(coul)[:3]
        lo = bpy.data.objects.new(nom, ld)
        lo.rotation_euler = rot
        cr.objects.link(lo)
    _glare(sc)
    dossier = os.path.join(DOSSIER_RENDUS, "modeles")
    os.makedirs(dossier, exist_ok=True)
    cam_d = bpy.data.cameras.new("CamM")
    cam = bpy.data.objects.new("CamM", cam_d)
    cr.objects.link(cam)
    sc.camera = cam
    cam_d.lens = 35
    sc.render.resolution_x, sc.render.resolution_y = 800, 640
    for modele, objs in res.items():
        if seulement and modele not in seulement:
            continue
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        lo = Vector([min(p[i] for p in pts) for i in range(3)])
        hi = Vector([max(p[i] for p in pts) for i in range(3)])
        c = (lo + hi) / 2
        t = max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z, 2.5)
        d = t * 1.35 + 1.5
        for nom, off in (("avant", Vector((-0.6 * d, -0.8 * d, 0.3 * d))), ("arriere", Vector((0.75 * d, 0.6 * d, 0.55 * d)))):
            cam.location = c + off
            cam.location.z = max(cam.location.z, 1.2)
            cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(dossier, f"{modele}_{nom}_{suffixe}.png")
            bpy.ops.render.render(write_still=True)
    sol.hide_render = True


# --- export --------------------------------------------------------------------------------------------
def exporter(res, bilan):
    """Un FBX pour tous les modèles ; json : pour chaque pièce, modèle, groupe, nom Roblox, centre de la boîte
    relatif au pivot de son modèle (repère Blender), taille, triangles, couleur, matière, transparence ; plus
    pivots, repères, bilan et implantation."""
    pieces = {}
    for modele, objs in res.items():
        for o in objs:
            bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
            lo = [min(v[i] for v in bb) for i in range(3)]
            hi = [max(v[i] for v in bb) for i in range(3)]
            c = [(lo[i] + hi[i]) / 2 for i in range(3)]
            c[0] -= DECALE[modele]
            nom = o["nom"]
            tr = MATIERES[nom][2] if nom in MATIERES else 0
            pieces[o.name] = {"modele": modele, "groupe": o["groupe"], "nom": nom, "centre": c,
                              "taille": [hi[i] - lo[i] for i in range(3)], "triangles": tri(o),
                              "couleur": o["couleur"], "matiere": o["matiere"], "transparence": tr}
    bpy.context.view_layer.update()
    for o in list(bpy.context.view_layer.objects):
        if o is not None:
            o.select_set(False)
    for objs in res.values():
        for o in objs:
            o.select_set(True)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, "dechetterie.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, "dechetterie.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": pieces, "pivots": PIVOTS, "reperes": REPERES, "bilan": bilan,
                   "implantation": implantation()}, f, indent=1, ensure_ascii=False)
    print(chemin, os.path.getsize(chemin))


def implantation_luau():
    """Table Luau de l'implantation, à recopier dans tools/map/nexus.luau (section 6)."""
    lignes = []
    for e in implantation():
        champs = [f'"{e["modele"]}"', str(e["x"]), str(e["z"]), str(e["lacet"]), str(e["y"])]
        extra = []
        if e["repere"] == "comptoir":
            extra.append("comptoir = true")
        if e.get("teinte"):
            extra.append(f'teinte = "{e["teinte"]}"')
        if e.get("tag"):
            extra.append(f'tag = "{e["tag"]}"')
        if e.get("grue"):
            extra.append("grue = { " + ", ".join(f"{k} = {v}" for k, v in e["grue"].items()) + " }")
        lignes.append("\t{ " + ", ".join(champs + extra) + " },")
    texte = "local IMPLANTATION = {\n" + "\n".join(lignes) + "\n}\n"
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    with open(os.path.join(DOSSIER_EXPORT, "implantation.luau"), "w", encoding="utf-8") as f:
        f.write(texte)
    return texte


def tout(suffixe="v1", rendus=True, scene=True, export=True, vues=None):
    res, bilan = construire()
    if export:
        exporter(res, bilan)
        implantation_luau()
    if rendus:
        rendus_modeles(res, suffixe)
    bpy.ops.wm.save_mainfile()
    if scene:
        scene_nuit(res, suffixe, vues)
