# Bâtiment de l'usine TETSU FORGE (Nexus, forge), modélisé dans Blender. Non visitable (DA § 2.4 bis) :
# seule la cour devant reste libre ; l'intérieur visible n'est qu'une niche de 6 studs derrière la porte de quai.
#
# v4 (2026-12-16) : la v3 (tôle rouillée, toit en sheds) a été refusée (« trop rouillé », « tout en triangle »).
# Usine plus moderne, cyberpunk comme le reste du Nexus, mais pauvre : bardage de panneaux composites sombres à
# joints nets, béton banché (mêmes cartes photo que les murs v5), toit plat à acrotère chargé de matériel (groupes de
# ventilation, gaines, réservoirs, écran holo, antenne, câbles), bandes LED fines (orange près de la porte, cyan
# ailleurs). Usure sans rouille : panneaux dépareillés, une plaque tordue, un panneau manquant, autocollants, tags,
# suie sous les grilles ; rouille seulement en points (bas des montants, vis du coffre).
# Inchangés : ancres, plan de façade (y 0), pivot, niche et volet (7,5), annexe, passerelle, escalier, cheminées
# (bouches et balises aux mêmes points).
#
# En arrière-plan (fichier Riftborn-modeles\nexus\forge-usine\forge-usine-v4.blend, copie du fichier v3) :
#   blender -b --disable-autoexec forge-usine-v4.blend --python-expr "exec(open(r'<worktree>\tools\blender_forge_usine.py', encoding='utf-8').read()); tout('v4')"
#
# 1 unité = 1 stud. Pivot : au sol, au milieu de la façade (x = 0 : axe du Comptoir), y = 0 = plan de la façade.
# La façade regarde -Y dans Blender (-Z dans Roblox, vers la place). Une MeshPart par matière Roblox ; seul le béton
# a des UV (projection en boîte, 1 carreau = 8 studs) pour recevoir les cartes de béton en SurfaceAppearance.
#
# Plan (x de -22 à 22) :
#   halle   x -22..8, profondeur 34, murs de 15, toit plat, acrotère jusqu'à 16,35
#   porte   de quai x -20,5..-8,5, haute de 10, volet roulant descendu jusqu'à 7,5 ; niche de 6 derrière
#   auvent  du guichet x -6..6, jusqu'à y -8 (le Comptoir est en x 0, y -7,5..-4,5)
#   annexe  x 8..22, profondeur 22, 3 niveaux (21) ; passerelle à z 7 devant, escalier sur le flanc +X
#   cheminées x -17 et -9, y 28, jusqu'à 36, balise rouge
import bpy, bmesh, math, json, os, random
from mathutils import Vector, Matrix

DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\forge-usine"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\forge\rendus\Q"
TEXTURES = r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\textures\polyhaven"
MACHINES = r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\forge-machines\forge-machines.blend"
COLL = "Usine"
CARREAU = 8.0  # studs par répétition de la texture de béton

# teintes (rendus Blender ; dans Roblox : Color + Material, voir MATIERES)
MATIERES = {
    "Beton": ("8C8782", "Concrete"),         # béton banché photo (cartes des murs v5), teinte par SurfaceAppearance.Color
    "Bardage": ("2F3239", "Metal"),          # panneaux composites anthracite
    "Bardage2": ("3B3F48", "Metal"),         # panneaux remplacés, dépareillés
    "Bardage3": ("2A383C", "Metal"),         # quelques-uns d'un autre lot, vert de gris
    "Fond": ("17171B", "Concrete"),          # joints, niche, trous
    "Toit": ("222226", "Concrete"),          # membrane du toit plat
    "Acier": ("3B4252", "Metal"),
    "AcierFonce": ("262A31", "Metal"),       # conduits des cheminées
    "Galva": ("7C838C", "Metal"),            # passerelle, escalier, échelles, gaines, tuyaux
    "Equipement": ("596170", "Metal"),       # groupes de ventilation, réservoirs
    "Verriere": ("2C3A3C", "Glass"),
    "Rayures": ("E0B020", "SmoothPlastic"),
    "Suie": ("121214", "Concrete"),
    "Rouille": ("5A3322", "CorrodedMetal"),  # en points seulement
    "Autocollants": ("C9C1AC", "SmoothPlastic"),
    "Graffiti": ("8E3A82", "SmoothPlastic"), # tags magenta passés
    "Graffiti2": ("2F7F8E", "SmoothPlastic"),# tags cyan passés
    "Neon_Balise": ("FF3B5C", "Neon"),
    "Neon_Fenetres": ("6A7C98", "Neon"),
    "Neon_Tiede": ("8C6E52", "Neon"),
    "Neon_LedOrange": ("FF7A2F", "Neon"),    # près de la porte et bagues des cheminées
    "Neon_LedCyan": ("5CE1FF", "Neon"),      # bord du toit, antenne
    "Ecran": ("2E8BFF", "Neon"),             # écran holo du toit (une SurfaceGui le remplace dans Roblox)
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


def _image(nom):
    chemin = os.path.join(TEXTURES, nom)
    if not os.path.exists(chemin):
        return None
    return bpy.data.images.load(chemin, check_existing=True)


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
        em.inputs["Strength"].default_value = 2.0 if nom == "Ecran" else 4.0
        nt.links.new(em.outputs[0], out.inputs["Surface"])
        return m
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    b.inputs["Base Color"].default_value = _lin(h)
    b.inputs["Roughness"].default_value = {"Glass": 0.3, "Metal": 0.5}.get(kind, 0.85)
    b.inputs["Metallic"].default_value = 0.5 if kind in ("Metal", "CorrodedMetal") else 0.0
    nt.links.new(b.outputs[0], out.inputs["Surface"])
    if nom == "Beton":
        diff, rough, nor = (_image(f"concrete_wall_008_{k}_2k.jpg") for k in ("diff", "rough", "nor_gl"))
        uv = nt.nodes.new("ShaderNodeUVMap")
        if diff:
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = diff
            nt.links.new(uv.outputs[0], t.inputs["Vector"])
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            nt.links.new(t.outputs["Color"], mix.inputs[6])
            mix.inputs[7].default_value = _lin(h)
            nt.links.new(mix.outputs[2], b.inputs["Base Color"])
        if rough:
            rough.colorspace_settings.name = "Non-Color"
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = rough
            nt.links.new(uv.outputs[0], t.inputs["Vector"])
            nt.links.new(t.outputs["Color"], b.inputs["Roughness"])
        if nor:
            nor.colorspace_settings.name = "Non-Color"
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = nor
            nt.links.new(uv.outputs[0], t.inputs["Vector"])
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(t.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs[0], b.inputs["Normal"])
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

    def cable(self, a, b, fleche, r=0.045):
        a, b = Vector(a), Vector(b)
        pts = [a.lerp(b, i / 8) - Vector((0, 0, fleche * 4 * (i / 8) * (1 - i / 8))) for i in range(9)]
        for p, q in zip(pts, pts[1:]):
            self.tube("Acier", p, q, r, 4)


def construire(graine=11):
    rnd = random.Random(graine)
    g = G()
    X0, X1, D, H = -22.0, 8.0, 34.0, 15.0
    PX0, PX1, PH = -20.5, -8.5, 10.0  # porte de quai
    NICHE = 6.0
    HA = H + 1.2                      # haut de l'acrotère (couvertine au-dessus)

    # ---------------- bardage : panneaux composites à joints nets ----------------
    def panneaux(x0, x1, z0, z1, nx, nz, plan="y", pos=0.0, tordu=None, manque=None):
        """Grille de panneaux devant un fond sombre (les joints). plan 'y' : façade (face -Y) ;
        plan 'x' : flanc -X (x0, x1 sont alors des y). tordu / manque = (i, j) d'un panneau."""
        e, jt = 0.08, 0.05
        if plan == "y":
            g.quad("Fond", [(x0, pos, z0), (x1, pos, z0), (x1, pos, z1), (x0, pos, z1)])
        else:
            g.quad("Fond", [(pos, x1, z0), (pos, x0, z0), (pos, x0, z1), (pos, x1, z1)])
        dx, dz = (x1 - x0) / nx, (z1 - z0) / nz
        for i in range(nx):
            for j in range(nz):
                if manque == (i, j):
                    continue
                t = rnd.random()
                mat = "Bardage2" if t < 0.16 else ("Bardage3" if t < 0.24 else "Bardage")
                a, b = x0 + i * dx + jt, x0 + (i + 1) * dx - jt
                c, d = z0 + j * dz + jt, z0 + (j + 1) * dz - jt
                if tordu == (i, j):  # plaque tordue : un coin décollé
                    if plan == "y":
                        g.quad(mat, [(a, pos - e, c), (b, pos - e, c), (b, pos - 0.5, d), (a, pos - e, d)])
                    else:
                        g.quad(mat, [(pos - e, b, c), (pos - e, a, c), (pos - 0.5, a, d), (pos - e, b, d)])
                    continue
                if plan == "y":
                    g.boite(mat, a, b, pos - e, pos, c, d, sans=("arriere",))
                else:
                    g.boite(mat, pos - e, pos, a, b, c, d, sans=("droite",))

    # ---------------- halle ----------------
    # flanc -X : plinthe de béton, panneaux au-dessus ; arrière et flanc +X (caché par l'annexe) en bardage simple
    g.boite("Beton", X0 - 0.3, X0, 0.3, D, 0, 3.5, sans=("bas", "droite", "haut", "avant"))
    g.boite("Beton", X0 - 0.3, X0, 0.3, D, 3.45, 3.5, sans=("bas", "droite", "avant", "arriere", "gauche"))
    panneaux(0.4, D, 3.5, H, 12, 4, plan="x", pos=X0, tordu=(7, 1))
    g.quad("Bardage", [(X1, D, 0), (X0, D, 0), (X0, D, H), (X1, D, H)])
    g.quad("Bardage", [(X1, 22.0, 0), (X1, D, 0), (X1, D, H), (X1, 22.0, H)])
    # façade : plinthe de béton, panneaux au-dessus, pilastres de béton
    g.boite("Beton", PX1, X1, -0.25, 0.0, 0, 3.5, sans=("bas", "arriere"))
    panneaux(PX1 + 0.9, X1 - 0.9, 3.5, H, 5, 4, tordu=None, manque=(4, 0))
    panneaux(PX0, PX1, PH + 1.0, H, 4, 2)
    for x0, x1 in ((X0 - 0.3, X0 + 0.9), (PX0 - 0.9, PX0), (PX1, PX1 + 0.9), (X1 - 0.9, X1)):
        g.boite("Beton", x0, x1, -0.35, 0.3, 0, HA + 0.15, sans=("bas", "arriere"))
    # toit plat, acrotère bardé et couvertine d'acier
    g.quad("Toit", [(X0, 0.0, H), (X1, 0.0, H), (X1, D, H), (X0, D, H)])
    g.boite("Bardage", X0, X1, -0.3, 0.1, H, HA, sans=("bas",))
    g.boite("Bardage", X0 - 0.3, X0 + 0.1, 0.1, D, H, HA, sans=("bas", "avant"))
    g.boite("Bardage", X0, X1, D - 0.4, D, H, HA, sans=("bas", "avant", "gauche", "droite"))
    g.boite("Acier", X0 - 0.4, X1, -0.45, 0.2, HA, HA + 0.15)
    g.boite("Acier", X0 - 0.45, X0 + 0.2, 0.2, D, HA, HA + 0.15, sans=("avant",))
    # bande LED cyan sous la couvertine, côté guichet (au-dessus de la porte, l'enseigne orange suffit)
    g.boite("Neon_LedCyan", PX1 + 0.9, X1 - 0.9, -0.38, -0.3, HA - 0.28, HA - 0.2, sans=("arriere",))

    # ---------------- porte de quai ----------------
    g.boite("Fond", PX0, PX1, 0.3, NICHE, -0.05, 0.0, sans=("bas", "avant", "arriere", "gauche", "droite"))
    g.quad("Fond", [(PX0, 0.0, 0), (PX0, NICHE, 0), (PX0, NICHE, PH), (PX0, 0.0, PH)])
    g.quad("Fond", [(PX1, NICHE, 0), (PX1, 0.0, 0), (PX1, 0.0, PH), (PX1, NICHE, PH)])
    g.quad("Fond", [(PX0, NICHE, 0), (PX1, NICHE, 0), (PX1, NICHE, PH), (PX0, NICHE, PH)])
    g.quad("Fond", [(PX0, 0.0, PH), (PX0, NICHE, PH), (PX1, NICHE, PH), (PX1, 0.0, PH)])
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
    g.boite("Neon_LedOrange", PX0, PX1, -0.74, -0.66, PH + 0.02, PH + 0.1, sans=("arriere",))  # sous le coffre
    for x0, x1 in ((PX0 - 0.5, PX0), (PX1, PX1 + 0.5)):
        g.boite("Acier", x0, x1, -0.5, 0.3, 0, PH, sans=("arriere", "bas"))
        g.rayures(x0 + 0.02, x1 - 0.02, 0.2, PH - 0.3, -0.52, larg=0.35)
        xl = x0 - 0.06 if x0 < PX0 else x1 + 0.0
        g.boite("Neon_LedOrange", xl, xl + 0.06, -0.5, -0.42, 0.4, PH - 0.2, sans=("arriere",))
        g.quad("Rouille", [(x0 + 0.03, -0.54, 0.0), (x1 - 0.03, -0.54, 0.0), (x1 - 0.15, -0.54, 0.55), (x0 + 0.12, -0.54, 0.35)])
    g.boite("Acier", PX0, PX1, -1.0, 0.3, 0, 0.25, sans=("bas",))
    g.rayures(PX0 + 0.1, PX1 - 0.1, 0.01, 0.24, -1.02, larg=0.45, horizontal=True)
    for x in (-19.6, -16.4, -12.6, -9.4):  # vis du coffre, une petite coulure chacune
        g.quad("Rouille", [(x - 0.05, -0.71, PH + 0.5), (x + 0.05, -0.71, PH + 0.5), (x + 0.02, -0.71, PH + 0.12), (x - 0.02, -0.71, PH + 0.12)])

    # ---------------- auvent du guichet (x -6..6, jusqu'à y -8) : dalle de bardage, rive d'acier ----------------
    AZ = 4.8
    bm = g.bm["Bardage"]
    v = [bm.verts.new(p) for p in ((-6, -8, AZ - 0.55), (6, -8, AZ - 0.55), (6, 0, AZ), (-6, 0, AZ),
                                    (-6, -8, AZ - 0.8), (6, -8, AZ - 0.8), (6, 0, AZ - 0.25), (-6, 0, AZ - 0.25))]
    for f in ((0, 1, 2, 3), (7, 6, 5, 4), (4, 5, 1, 0), (5, 6, 2, 1), (7, 4, 0, 3)):
        bm.faces.new([v[i] for i in f])
    g.boite("Acier", -6.1, 6.1, -8.15, -7.9, AZ - 0.85, AZ - 0.5)
    g.boite("Neon_LedCyan", -6.0, 6.0, -8.19, -8.15, AZ - 0.72, AZ - 0.66, sans=("arriere",))
    for x in (-5.8, 5.8):
        g.tube("Galva", (x, 0.0, AZ + 3.2), (x, -7.9, AZ - 0.5), 0.05, 4)  # tirant
    g.boite("Neon_Fenetres", -1.2, 1.2, -4.2, -3.9, AZ - 0.62, AZ - 0.5)  # lampe sous l'auvent

    # ---------------- tuyaux de façade (acier galvanisé, colliers) ----------------
    for z, r, xc in ((9.4, 0.22, 8.35), (9.95, 0.16, 8.85)):
        g.tube("Galva", (-8.0, -0.4, z), (xc, -0.4, z), r)
        g.tube("Galva", (xc, -0.4, z), (xc, -0.4, 21.6), r)
    g.tube("Galva", (6.6, -0.4, 9.4), (6.6, -0.4, 0.0), 0.22)
    g.tube("Acier", (-21.4, -0.5, 0.0), (-21.4, -0.5, HA), 0.18)  # descente d'eau
    for x in (-6.0, 0.0, 6.0):
        g.boite("Acier", x - 0.06, x + 0.06, -0.62, 0.0, 9.1, 10.2, sans=("arriere",))
    # grilles d'aération sur le bardage, suie en dessous
    for xc, zc in ((-5.2, 8.0), (3.6, 8.4)):
        g.boite("Acier", xc - 0.7, xc + 0.7, -0.2, -0.08, zc - 0.45, zc + 0.45, sans=("arriere",))
        for k in range(4):
            z = zc - 0.33 + k * 0.22
            g.boite("Fond", xc - 0.6, xc + 0.6, -0.22, -0.2, z, z + 0.1, sans=("arriere",))
        g.quad("Suie", [(xc - 0.55, -0.09, zc - 1.5), (xc + 0.5, -0.09, zc - 1.25), (xc + 0.62, -0.09, zc - 0.45), (xc - 0.62, -0.09, zc - 0.45)])

    # ---------------- annexe (3 niveaux, béton banché) ----------------
    A0, A1, AD, AH = 8.0, 22.0, 22.0, 21.0
    g.boite("Beton", A0, A1, 0.0, AD, 0, AH, sans=("bas", "haut"))
    g.quad("Toit", [(A0, 0.0, AH), (A1, 0.0, AH), (A1, AD, AH), (A0, AD, AH)])
    g.boite("Beton", A0 - 0.2, A1 + 0.2, -0.3, 0.2, AH, AH + 0.8, sans=("bas",))  # acrotère
    g.boite("Beton", A1 - 0.2, A1 + 0.2, 0.2, AD + 0.2, AH, AH + 0.8, sans=("bas", "avant"))
    g.boite("Beton", A0 - 0.2, A1 - 0.2, AD - 0.2, AD + 0.2, AH, AH + 0.8, sans=("bas", "avant", "droite"))
    g.boite("Neon_LedCyan", A0 - 0.2, A1 + 0.2, -0.34, -0.3, AH + 0.62, AH + 0.7, sans=("arriere",))
    for z in (7.0, 14.0):
        g.boite("Beton", A0, A1 + 0.15, -0.25, 0.0, z - 0.15, z + 0.2, sans=("arriere",))
    for niveau, z0 in enumerate((2.0, 9.0, 16.0)):
        for xc in (10.5, 14.0, 17.5):
            if niveau == 0 and xc == 10.5:
                g.boite("Acier", xc - 0.9, xc + 0.9, -0.15, 0.0, 0.0, 3.2, sans=("arriere", "bas"))  # porte de service
                g.quad("Rouille", [(xc - 0.85, -0.17, 0.0), (xc + 0.85, -0.17, 0.0), (xc + 0.7, -0.17, 0.3), (xc - 0.6, -0.17, 0.45)])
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
                g.quad("Bardage2", [(x0, -0.05, z0 + 1.3), (x1, -0.05, z0 + 1.3), (x1, -0.05, z0 + 2.6), (x0, -0.05, z0 + 2.6)])
            if tirage > 0.8:  # fenêtre condamnée par une plaque de bardage vissée
                g.boite("Bardage3", x0 - 0.1, x1 + 0.1, -0.12, -0.04, z0 - 0.05, z0 + 2.65, sans=("arriere",))
    # toit de l'annexe : réservoir moderne sur pieds, groupes de ventilation, cabane de panneaux dépareillés
    g.cylindre("Equipement", 18.0, 15.0, AH + 1.8, AH + 4.6, 1.5, n=8)
    g.cylindre("Galva", 18.0, 15.0, AH + 4.6, AH + 4.8, 0.6, n=6)
    for dx in (-1.0, 1.0):
        for dy in (-1.0, 1.0):
            g.boite("Galva", 18 + dx - 0.1, 18 + dx + 0.1, 15 + dy - 0.1, 15 + dy + 0.1, AH, AH + 1.8, sans=("bas", "haut"))
    for x0, y0 in ((10.0, 3.0), (13.0, 6.5)):
        g.boite("Equipement", x0, x0 + 2.2, y0, y0 + 1.6, AH, AH + 1.3, sans=("bas",))
        g.cylindre("Fond", x0 + 1.1, y0 + 0.8, AH + 1.3, AH + 1.34, 0.6, n=8)
    CX0, CX1, CY0, CY1 = 9.0, 13.5, 12.0, 17.0
    g.boite("Bardage2", CX0, CX1, CY0, CY1, AH, AH + 2.6, sans=("bas", "haut"))
    g.boite("Bardage3", CX0 + 0.2, CX0 + 2.0, CY0 - 0.06, CY0, AH + 0.2, AH + 2.4, sans=("arriere",))
    g.quad("Acier", [(CX0 - 0.4, CY0 - 0.4, AH + 3.0), (CX1 + 0.4, CY0 - 0.4, AH + 2.7), (CX1 + 0.4, CY1 + 0.4, AH + 2.7), (CX0 - 0.4, CY1 + 0.4, AH + 3.0)])
    g.quad("Neon_Fenetres", [(CX0 + 2.6, CY0 - 0.02, AH + 1.2), (CX0 + 3.8, CY0 - 0.02, AH + 1.2), (CX0 + 3.8, CY0 - 0.02, AH + 2.1), (CX0 + 2.6, CY0 - 0.02, AH + 2.1)])
    # passerelle galvanisée à z 7 devant l'annexe, garde-corps
    PZ = 7.0
    g.boite("Galva", A0, A1 + 2.2, -1.7, 0.0, PZ - 0.15, PZ, sans=("arriere",))
    for x in [A0 + 0.1 + i * (A1 + 2.1 - A0) / 6 for i in range(7)]:
        g.boite("Galva", x - 0.05, x + 0.05, -1.7, -1.6, PZ, PZ + 1.1, sans=("arriere", "bas", "haut"))
    g.boite("Galva", A0, A1 + 2.2, -1.72, -1.6, PZ + 1.0, PZ + 1.1, sans=("arriere",))
    g.boite("Galva", A0, A1 + 2.2, -1.72, -1.6, PZ + 0.5, PZ + 0.56, sans=("arriere",))
    g.rayures(A0 + 0.1, A1 + 2.1, PZ - 0.15, PZ, -1.72, larg=0.4, horizontal=True)
    for x in (A0 + 0.3, 15.0, A1 + 1.9):
        g.tube("Acier", (x, -1.6, PZ - 0.15), (x, -0.05, PZ - 1.6), 0.06, 4)  # consoles
    # escalier sur le flanc +X : monte de y 13 (sol) à y 0 (z 7)
    SX0, SX1 = A1 + 0.1, A1 + 2.2
    nm = 14
    for i in range(nm):
        y = 13.0 - (i + 1) * 13.0 / nm
        z = (i + 1) * PZ / nm
        g.boite("Galva", SX0, SX1, y, y + 13.0 / nm, z - 0.12, z, sans=("arriere",) if i else ())
    for x in (SX0, SX1 - 0.08):
        g.quad("Galva", [(x, 13.0, 0.0), (x, 0.0, PZ - 0.2), (x, 0.0, PZ + 0.0), (x, 13.0, 0.4)])
    g.tube("Galva", (SX1 - 0.05, 13.0, 1.1), (SX1 - 0.05, 0.0, PZ + 1.1), 0.05, 4)

    # ---------------- toit de la halle : matériel moderne ----------------
    # groupes de ventilation (ventilateurs en dessus, grille sur le côté) et leurs gaines
    for x0, y0 in ((-5.0, 7.0), (0.5, 12.0)):
        g.boite("Equipement", x0, x0 + 4.0, y0, y0 + 2.6, H, H + 1.9, sans=("bas",))
        for k in range(2):
            g.cylindre("Fond", x0 + 1.0 + 2.0 * k, y0 + 1.3, H + 1.9, H + 1.95, 0.8, n=8)
            g.boite("Acier", x0 + 0.95 + 2.0 * k, x0 + 1.05 + 2.0 * k, y0 + 0.5, y0 + 2.1, H + 1.95, H + 2.0)
        for k in range(4):
            g.boite("Fond", x0 + 0.4, x0 + 3.6, y0 - 0.03, y0, H + 0.3 + k * 0.35, H + 0.45 + k * 0.35, sans=("arriere",))
        g.boite("Galva", x0 + 1.4, x0 + 2.6, y0 + 2.6, D - 3.0, H + 0.6, H + 1.6, sans=("avant",))
        g.boite("Galva", x0 + 1.4, x0 + 2.6, D - 3.0, D - 1.8, H, H + 1.6, sans=("bas",))
    # réservoirs entre les cheminées (sur berceaux)
    for cx, cy, r, h in ((-13.0, 31.0, 1.2, 3.4), (-20.0, 31.5, 1.0, 2.8), (-5.0, 27.0, 1.0, 2.6)):
        g.boite("Galva", cx - r, cx + r, cy - 0.15, cy + 0.15, H, H + 0.5)
        g.cylindre("Equipement", cx, cy, H + 0.5, H + 0.5 + h, r, n=8)
        g.cylindre("Galva", cx, cy, H + 0.5 + h * 0.3, H + 0.5 + h * 0.3 + 0.12, r + 0.03, n=8, haut=False)
    g.tube("Galva", (-13.0, 31.0, H + 3.9), (-13.0, 31.0, H + 4.6), 0.15)
    g.tube("Galva", (-13.0, 31.0, H + 4.6), (-9.0, 31.0, H + 4.6), 0.15)
    # écran holo sur pieds, tourné vers la place (une SurfaceGui le remplit dans Roblox), un coin mort
    EX0, EX1, EZ0, EZ1, EY = -4.5, 3.5, H + 1.8, H + 5.6, 3.0
    g.boite("Acier", EX0, EX1, EY, EY + 0.3, EZ0, EZ1)
    g.quad("Fond", [(EX0 + 0.25, EY - 0.01, EZ0 + 0.25), (EX1 - 0.25, EY - 0.01, EZ0 + 0.25), (EX1 - 0.25, EY - 0.01, EZ1 - 0.25), (EX0 + 0.25, EY - 0.01, EZ1 - 0.25)])
    for za, zb, xa, xb in ((EZ1 - 1.15, EZ1 - 0.45, EX0 + 0.6, EX1 - 2.6), (EZ0 + 1.5, EZ0 + 1.9, EX0 + 0.6, EX1 - 0.6),
                           (EZ0 + 0.75, EZ0 + 1.05, EX0 + 0.6, EX1 - 3.4), (EZ1 - 1.2, EZ1 - 0.4, EX1 - 2.0, EX1 - 0.6)):
        g.quad("Ecran", [(xa, EY - 0.02, za), (xb, EY - 0.02, za), (xb, EY - 0.02, zb), (xa, EY - 0.02, zb)])
    for x in (EX0 + 0.6, EX1 - 0.6):
        g.boite("Galva", x - 0.12, x + 0.12, EY + 0.05, EY + 0.29, H, EZ0, sans=("bas",))
        g.tube("Galva", (x, EY + 0.2, EZ0 + 1.6), (x, EY + 2.6, H), 0.06, 4)
    # antenne et parabole
    g.boite("Galva", 5.4, 5.56, 28.0, 28.16, H, H + 11.0, sans=("bas",))
    for z in (H + 7.0, H + 9.5):
        g.boite("Galva", 4.7, 6.26, 28.04, 28.12, z, z + 0.08)
    g.boite("Neon_LedCyan", 5.38, 5.58, 27.98, 28.18, H + 11.0, H + 11.2)
    for dx, dy in ((-2.5, -2.0), (2.0, -1.5), (0.0, 2.5)):
        g.tube("Acier", (5.48, 28.08, H + 8.0), (5.48 + dx, 28.08 + dy, H), 0.025, 4)  # haubans
    g.cylindre("Galva", -0.5, 22.0, H, H + 1.2, 0.1, n=4, haut=False)
    bm = g.bm["Galva"]
    c0 = Vector((-0.5, 21.75, H + 1.9))
    cercle = [bm.verts.new(c0 + Vector((0.9 * math.cos(2 * math.pi * i / 8), 0.25 * math.sin(2 * math.pi * i / 8) - 0.1, 0.9 * math.sin(2 * math.pi * i / 8)))) for i in range(8)]
    bm.faces.new(cercle)
    # câbles : antenne → écran, toit → annexe, toit → balises
    g.cable((5.48, 28.08, H + 10.4), (EX1 - 0.6, EY + 0.3, EZ1 - 0.2), 1.6)
    g.cable((7.8, 20.0, H + 1.1), (8.2, 14.0, AH + 0.6), 0.6)
    g.cable((2.5, 14.6, H + 1.6), (-9.0, 26.3, 27.0), 1.8)
    g.cable((-3.0, 9.6, H + 1.6), (-17.0, 26.3, 25.0), 2.2)

    # ---------------- cheminées : conduits industriels modernes ----------------
    for k, cx in enumerate((-17.0, -9.0)):
        cy = 28.0
        g.cylindre("AcierFonce", cx, cy, H, 26.0, 1.6, n=8, haut=False)
        g.cylindre("Galva", cx, cy, 25.7, 26.1, 1.8, n=8)          # bride et plateforme
        g.cylindre("AcierFonce", cx, cy, 26.1, 36.0, 1.3, n=8, haut=False)
        for z in (29.0, 33.2):                                       # bagues avec feux orange
            g.cylindre("Galva", cx, cy, z - 0.15, z + 0.15, 1.42, n=8, haut=False)
            for a in (math.pi * 1.5, math.pi * 0.25, math.pi * 0.75):
                px, py = cx + 1.46 * math.cos(a), cy + 1.46 * math.sin(a)
                g.boite("Neon_LedOrange", px - 0.09, px + 0.09, py - 0.09, py + 0.09, z - 0.09, z + 0.09)
        g.cylindre("Suie", cx, cy, 34.6, 35.6, 1.32, n=8, haut=False)  # haut noirci par la fumée
        g.cylindre("Fond", cx, cy, 35.6, 36.0, 1.31, n=8)
        g.cylindre("Galva", cx, cy, 35.6, 36.2, 1.45, n=8, haut=False)
        for ang in (0.6, 2.6, 4.4):                                   # haubans
            g.tube("Acier", (cx + 1.3 * math.cos(ang), cy + 1.3 * math.sin(ang), 31.2),
                   (cx + 6 * math.cos(ang), cy + 6 * math.sin(ang), H), 0.04, 4)
        g.boite("Acier", cx - 0.08, cx + 0.08, cy - 1.9, cy - 1.3, 35.9, 36.05)  # balise rouge
        g.boite("Neon_Balise", cx - 0.2, cx + 0.2, cy - 2.1, cy - 1.7, 36.05, 36.45)
        if k == 1:  # échelle côté place, du toit à la bouche
            for y_, z0, z1 in ((cy - 1.85, H, 25.7), (cy - 1.55, 26.1, 35.4)):
                for dx in (-0.4, 0.4):
                    g.boite("Galva", cx + dx - 0.06, cx + dx + 0.06, y_ - 0.06, y_ + 0.06, z0, z1, sans=("bas",))
                z = z0 + 0.6
                while z < z1 - 0.2:
                    g.boite("Galva", cx - 0.4, cx + 0.4, y_ - 0.04, y_ + 0.04, z, z + 0.08)
                    z += 0.8

    # ---------------- usure : autocollants et tags (pas de rouille) ----------------
    def autocollants(x0, x1, z0, z1, y, n):
        for _ in range(n):
            w, h = rnd.uniform(0.22, 0.55), rnd.uniform(0.18, 0.45)
            cx, cz = rnd.uniform(x0, x1), rnd.uniform(z0, z1)
            a = rnd.uniform(-0.25, 0.25)
            ca, sa = math.cos(a), math.sin(a)
            pts = [(cx + ca * dx - sa * dz, y, cz + sa * dx + ca * dz) for dx, dz in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2))]
            g.quad("Autocollants", pts)

    def tag(x0, z0, w, h, mat, y):
        n = 7
        pts = [(x0 + w * i / (n - 1), z0 + (h if i % 2 else 0) * rnd.uniform(0.5, 1.0) + rnd.uniform(0, 0.15)) for i in range(n)]
        for (xa, za), (xb, zb) in zip(pts, pts[1:]):
            g.quad(mat, [(xa, y, za - 0.07), (xb, y, zb - 0.07), (xb, y, zb + 0.07), (xa, y, za + 0.07)])
        g.quad(mat, [(x0, y, z0 - 0.35), (x0 + w, y, z0 - 0.3), (x0 + w, y, z0 - 0.2), (x0, y, z0 - 0.25)])  # soulignement

    autocollants(-6.5, -1.8, 0.9, 2.8, -0.27, 7)
    autocollants(2.0, 6.5, 0.9, 2.6, -0.27, 5)
    autocollants(PX1 + 0.05, PX1 + 0.45, 1.0, 2.4, -0.53, 3)
    autocollants(A0 + 2.5, A0 + 5.0, 0.8, 2.2, -0.02, 4)
    tag(-7.2, 1.6, 3.0, 1.0, "Graffiti", -0.27)
    tag(3.2, 0.9, 2.4, 0.8, "Graffiti2", -0.27)
    tag(14.2, 1.0, 3.4, 1.1, "Graffiti", -0.02)
    for y0, w, mat in ((5.0, 3.5, "Graffiti2"), (14.0, 4.0, "Graffiti")):
        n = 7
        pts = [(y0 + w * i / (n - 1), 1.2 + rnd.uniform(0, 1.0) * (i % 2)) for i in range(n)]
        for (ya, za), (yb, zb) in zip(pts, pts[1:]):
            g.quad(mat, [(X0 - 0.32, yb, zb - 0.07), (X0 - 0.32, ya, za - 0.07), (X0 - 0.32, ya, za + 0.07), (X0 - 0.32, yb, zb + 0.07)])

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
        if nom == "Beton":  # UV en boîte : 1 carreau de texture = CARREAU studs
            uv = bm.loops.layers.uv.new("UVMap")
            for f in bm.faces:
                n = f.normal
                ax = max(range(3), key=lambda i: abs(n[i]))
                for lp in f.loops:
                    p = lp.vert.co
                    a, b = ((p.y, p.z), (p.x, p.z), (p.x, p.y))[ax]
                    lp[uv].uv = (a / CARREAU, b / CARREAU)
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


def rendre(res, suffixe="v4"):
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
    # lune froide, feu du four dans la niche, lueur rose de la rue, lampe du guichet (comme dans le Nexus)
    for nom, typ, e, pos, rot, coul in (("Lune", "SUN", 0.8, (0, 0, 50), (0.7, 0.3, -0.6), "8FA8FF"),
                                         ("Four", "POINT", 2500, (-15.5, 3.6, 3.5), (0, 0, 0), "FF7A2F"),
                                         ("Rue", "AREA", 2200, (0, -28, 12), (1.2, 0, 0), "FF4FD8"),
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
            ("toit", (35, -25, 40), (-6, 18, 16))]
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
def exporter(res, suffixe="v4"):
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
    chemin = os.path.join(DOSSIER_EXPORT, f"forge_usine_{suffixe}.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, f"forge_usine_{suffixe}.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": pieces, "ancres": ANCRES}, f, indent=1, ensure_ascii=False)
    print(chemin, os.path.getsize(chemin))


def tout(suffixe="v4"):
    res = construire()
    rendre(res, suffixe)
    exporter(res, suffixe)
    bpy.ops.wm.save_mainfile()
