# Déchetterie KUZU YARD, version visitable : le portique d'entrée, le hall de rachat et le ferrailleur Kuzu.
# Les machines et la petite ferraille de la cour restent celles de blender_dechetterie.py.
#
#   Portique  dans l'axe de la Grand-Rue : deux piliers clairs aux angles ronds, bandeau sombre KUZU YARD (des deux côtés), deux battants ouverts
#   Tas       trois tas de vraies pièces (épaves, cubes pressés, poutres, tuyaux…)
#   Hall      au fond de la cour, on y entre : grande porte, angles vitrés, comptoir de pesée, murs de pièces triées
#   Logo      trois flèches de recyclage au-dessus du toit (tourne en jeu)
#   Kuzu      le ferrailleur : habillage posé sur un corps R6 (mêmes cotes que blender/rig_r6.blend), une pièce par membre
#
# Dans le Blender ouvert, scène à part (« KUZU YARD ») :
#   OUTILS_CASSE = r"<worktree>\tools"; exec(open(OUTILS_CASSE + r"\blender_dechetterie_hall.py", encoding="utf-8").read())
#   construire(); decor_rendu(); montrer()        puis rendre(), et exporter() une fois les rendus bons
#
# 1 unité = 1 stud, à l'échelle finale du jeu. La façade regarde -Y (Roblox -Z). Roblox = (-x, z, y).
# Pivots : au sol, au milieu de la façade. Une MeshPart par matière, sans texture.
import bpy, bmesh, math, json, os, random
from mathutils import Vector, Matrix

OUTILS = globals().get("OUTILS_CASSE", r"C:\Users\alice\Documents\Roblox\Riftborn\tools")
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\dechetterie"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\dechetterie\rendus\hall"
SCENE = "KUZU YARD"

# rôle : (couleur, matière Roblox, force d'émission dans les rendus)
MATIERES = {
    "Corps": ("909BA9", "SmoothPlastic", 0),
    "Corps2": ("758293", "SmoothPlastic", 0),
    "Alu": ("758396", "Metal", 0),
    "Cadre": ("2A3040", "SmoothPlastic", 0),
    "Fond": ("14162A", "SmoothPlastic", 0),
    "Vitre": ("7290B2", "Glass", 0),
    "Sol": ("4A505C", "Concrete", 0),
    "Tole": ("4E5665", "DiamondPlate", 0),
    "Rayures": ("E0B020", "SmoothPlastic", 0),
    "Bois": ("8A6A48", "Wood", 0),
    "Rouille": ("7A4A2E", "CorrodedMetal", 0),
    "PieceA": ("C8553A", "SmoothPlastic", 0),
    "PieceB": ("3F7FA6", "SmoothPlastic", 0),
    "PieceC": ("D9A93A", "SmoothPlastic", 0),
    "Vert": ("2BFF5E", "Neon", 2.4),
    "Blanc": ("DCEBFF", "Neon", 1.6),
    "Ambre": ("E8A05A", "Neon", 2.0),
    "Ecran": ("2E8BFF", "Neon", 0.6),
    # ferraille
    "Suie": ("1E1F26", "SmoothPlastic", 0),
    "Acier": ("8A94A3", "Metal", 0),
    "Rouille2": ("5E3A2A", "CorrodedMetal", 0),
    "Cuivre": ("B87045", "Metal", 0),
    "CarroR": ("A63D32", "SmoothPlastic", 0),
    "CarroV": ("2F6F73", "SmoothPlastic", 0),
    "CarroJ": ("C79A3A", "SmoothPlastic", 0),
    "CarroB": ("5B6B80", "SmoothPlastic", 0),
    "Email": ("C9CDD2", "SmoothPlastic", 0),
    # Kuzu
    "Peau": ("B98A68", "SmoothPlastic", 0),
    "Barbe": ("D9DCE0", "SmoothPlastic", 0),
    "Cuir": ("5A3A28", "Fabric", 0),
    "Tissu": ("3E5A52", "Fabric", 0),
    "Echarpe": ("B8452F", "Fabric", 0),
    "Gomme": ("1B1C20", "SmoothPlastic", 0),
}
TRANSPARENCES = {"Vitre": 0.75}

_F = {"__name__": "forge"}
exec(open(os.path.join(OUTILS, "blender_forge_usine.py"), encoding="utf-8").read(), _F)
_F["MATIERES"] = MATIERES
_E = {"__name__": "enseignes"}
exec(open(os.path.join(OUTILS, "blender_enseignes.py"), encoding="utf-8").read(), _E)
G, angs, _lin = _F["G"], _F["angs"], _F["_lin"]
AV, GA, DR, AR, HT, BS = (0, -1, 0), (-1, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0, 0, -1)
PI = math.pi


def scene():
    sc = bpy.data.scenes.get(SCENE) or bpy.data.scenes.new(SCENE)
    for w in bpy.context.window_manager.windows:
        w.scene = sc
    return sc


def collection(nom):
    sc = scene()
    c = bpy.data.collections.get(nom) or bpy.data.collections.new(nom)
    if c.name not in sc.collection.children:
        sc.collection.children.link(c)
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    return c


def materiau(nom):
    h, kind, force = MATIERES[nom]
    m = bpy.data.materials.get("Casse_" + nom) or bpy.data.materials.new("Casse_" + nom)
    m.use_nodes = True
    m.diffuse_color = _lin(h)
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    if kind == "Neon":
        s = nt.nodes.new("ShaderNodeEmission")
        s.inputs["Color"].default_value = _lin(h)
        s.inputs["Strength"].default_value = force
    else:
        s = nt.nodes.new("ShaderNodeBsdfPrincipled")
        s.inputs["Base Color"].default_value = _lin(h)
        s.inputs["Roughness"].default_value = {"Glass": 0.12, "Metal": 0.4}.get(kind, 0.6)
        s.inputs["Metallic"].default_value = 0.5 if kind == "Metal" else 0.0
        if nom == "Vitre":
            s.inputs["Alpha"].default_value = 0.12
            m.surface_render_method = "BLENDED"
    nt.links.new(s.outputs[0], out.inputs["Surface"])
    return m


def objets(g, prefixe, coll, decal=(0, 0, 0)):
    res = []
    for nom, bm in g.bm.items():
        if not bm.faces:
            bm.free()
            continue
        me = bpy.data.meshes.new(prefixe + nom)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(materiau(nom))
        o = bpy.data.objects.new(prefixe + nom, me)
        o["matiere"] = nom
        o.location = decal
        coll.objects.link(o)
        res.append(o)
    return res


def texte_neon(prefixe, texte, s, r, pos, mat, coll, decal=(0, 0, 0)):
    """Lettres de la police NÉON, une pièce par lettre ; pos = milieu bas, devant."""
    groupes, larg = _E["tubes_ligne"](texte, s, _E["F"]["SHEAR"])
    objs = _E["lettres"](prefixe, groupes, r, materiau(mat), coll, 0)[0]
    for o in objs:
        o["matiere"] = mat
        o.data.transform(Matrix.Translation(pos))
        o.location = decal
    return objs, larg


class F(G):
    """Raccourcis : plan de face, de côté, horizontal, et boîte tournée."""
    def fr(self, mat, x0, x1, z0, z1, y=0.0, n=AV):
        self.face(mat, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], n)

    def cote(self, mat, x, y0, y1, z0, z1, n):
        self.face(mat, [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], n)

    def hz(self, mat, x0, x1, y0, y1, z, n=HT):
        self.face(mat, [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], n)

    def bloc(self, mat, M, sx, sy, sz):
        """Boîte centrée sur le repère M."""
        bm = self.bm[mat]
        v = [bm.verts.new(M @ Vector((x * sx / 2, y * sy / 2, z * sz / 2))) for z in (-1, 1) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for f in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            bm.faces.new([v[i] for i in f])

    def tore(self, mat, M, R, r, n=12, m=6):
        """Pneu : tore d'axe z dans le repère M."""
        bm = self.bm[mat]
        v = [[bm.verts.new(M @ Vector(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b))))
              for b in angs(0, 2 * PI, m)[:-1]] for a in angs(0, 2 * PI, n)[:-1]]
        for i in range(n):
            for j in range(m):
                bm.faces.new((v[i][j], v[(i + 1) % n][j], v[(i + 1) % n][(j + 1) % m], v[i][(j + 1) % m]))

    def disque(self, mat, M, r0, r1, ep, n=10):
        """Tronc de cône d'axe z (rayon r0 en bas, r1 en haut), bouché en haut et en bas."""
        bm = self.bm[mat]
        A = angs(0, 2 * PI, n)[:-1]
        a = [bm.verts.new(M @ Vector((r0 * math.cos(t), r0 * math.sin(t), -ep / 2))) for t in A]
        b = [bm.verts.new(M @ Vector((r1 * math.cos(t), r1 * math.sin(t), ep / 2))) for t in A]
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        bm.faces.new(b)
        bm.faces.new(list(reversed(a)))


T = lambda x, y, z: Matrix.Translation((x, y, z))
RX = lambda d: Matrix.Rotation(math.radians(d), 4, "X")
RY = lambda d: Matrix.Rotation(math.radians(d), 4, "Y")
RZ = lambda d: Matrix.Rotation(math.radians(d), 4, "Z")


OUVERT = 74                            # ouverture des battants (degrés, 0 = fermé)
def vantail(g, M):
    """Battant du portail : repère M au gond, x vers le bord libre, vu des deux côtés."""
    L, H = PASSAGE - 0.15, 10.2
    B = lambda mat, x0, x1, z0, z1, e: g.bloc(mat, M @ T((x0 + x1) / 2, 0, (z0 + z1) / 2), x1 - x0, e, z1 - z0)
    B("Cadre", 0.1, 0.5, 0.25, H, 0.4)
    B("Cadre", L - 0.4, L, 0.25, H, 0.4)
    for z in (0.25, 3.9, H - 0.4):
        B("Cadre", 0.5, L - 0.4, z, z + 0.4, 0.4)
    B("Vert", 0.1, L, H, H + 0.14, 0.2)
    # bas plein, tôle claire et chevrons
    B("Corps2", 0.5, L - 0.4, 0.65, 3.9, 0.16)
    # haut : barreaux, et une écharpe en biais
    n = 9
    for k in range(n):
        x = 0.5 + (k + 0.5) * (L - 0.9) / n
        B("Cadre", x - 0.09, x + 0.09, 4.3, H - 0.4, 0.18)
    for sy in (-1, 1):
        q = lambda x, z, e=0.1: M @ Vector((x, sy * e, z))
        nf = (M.to_3x3() @ Vector((0, sy, 0)))
        g.face("Fond", [q(0.8, 1.2), q(L - 0.7, 1.2), q(L - 0.7, 2.6), q(0.8, 2.6)], nf)
        x = 0.8
        while x + 1.3 < L - 0.7:
            g.face("Rayures", [q(x, 1.2, 0.12), q(x + 0.55, 1.2, 0.12), q(x + 1.25, 2.6, 0.12), q(x + 0.7, 2.6, 0.12)], nf)
            x += 1.1
        # plaque ronde au milieu des barreaux : anneau vert, flèche
        C = M @ T(L / 2, sy * 0.2, 7.0) @ RX(-90 * sy)
        g.disque("Fond", C, 1.5, 1.5, 0.12, 14)
        A = angs(0, 2 * PI, 14)
        for a, b in zip(A, A[1:]):
            P = lambda r, t: C @ Vector((r * math.cos(t), r * math.sin(t), 0.08))
            g.face("Vert", [P(1.2, a), P(1.2, b), P(1.38, b), P(1.38, a)], nf)
        for k in range(3):                 # trois flèches de recyclage
            R3 = C @ Matrix.Rotation(k * 2 * PI / 3, 4, "Z")
            P = lambda x, y: R3 @ Vector((x, y, 0.08))
            g.face("Vert", [P(-0.5, 0.45), P(0.2, 0.45), P(0.2, 0.72), P(-0.5, 0.72)], nf)
            g.face("Vert", [P(0.2, 0.28), P(0.62, 0.58), P(0.2, 0.9)], nf)
    # serrure au bord libre
    B("Rayures", L - 0.9, L + 0.05, 4.6, 5.8, 0.56)


# --- portique d'entrée ---------------------------------------------------------------------------------
PASSAGE = 7.5                          # demi-ouverture
def portique(coll, decal):
    g = F()
    XP, LP, PP = PASSAGE + 1.8, 1.8, 1.5       # centre du pilier, demi-largeur, demi-profondeur
    ZB0, ZB1 = 11.0, 16.2                      # bandeau
    r = 0.9

    def contour(cx, e=0.0):
        pts = []
        for sx, sy, a in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
            for t in angs(math.radians(a), math.radians(a + 90), 3):
                pts.append((cx + sx * (LP - r) + (r + e) * math.cos(t), sy * (PP - r) + (r + e) * math.sin(t)))
        return pts

    def gaine(mat, cx, z0, z1, e=0.0, bouts=True):
        c = contour(cx, e)
        for p, q in zip(c, c[1:] + c[:1]):
            m = ((p[0] + q[0]) / 2 - cx, (p[1] + q[1]) / 2, 0)
            g.face(mat, [(*p, z0), (*q, z0), (*q, z1), (*p, z1)], m)
        if bouts:
            g.face(mat, [(*p, z1) for p in c], HT)
            if z0 > 0.1:
                g.face(mat, [(*p, z0) for p in c], BS)

    for s in (-1, 1):
        cx = s * XP
        gaine("Cadre", cx, 0, 0.6, 0.18)
        gaine("Corps", cx, 0.6, ZB0, bouts=False)
        gaine("Alu", cx, 4.4, 4.65, 0.1)
        gaine("Vert", cx, 4.65, 4.78, 0.06)
        # bas du pilier rayé, côté rue
        g.fr("Fond", cx - 0.95, cx + 0.95, 0.9, 4.1, -PP - 0.02)
        g.rayures(cx - 0.95, cx + 0.95, 0.9, 4.1, -PP - 0.04, 0.4)
        # ligne verte verticale, vers le passage
        xi = cx - s * (LP + 0.03)
        g.cote("Vert", xi, -0.12, 0.12, 5.2, ZB0, (-s, 0, 0))
        # borne d'accueil (boîtier et voyant)
        g.boite("Cadre", cx - 0.6, cx + 0.6, -PP - 0.25, -PP, 5.6, 7.4, sans=("arriere",))
        g.fr("Ecran" if s < 0 else "Ambre", cx - 0.45, cx + 0.45, 5.8, 7.2, -PP - 0.27)
        vantail(g, T(s * PASSAGE, PP + 0.3, 0) @ RZ(OUVERT if s < 0 else 180 - OUVERT))
        for z in (1.6, 5.4, 9.2):          # gonds
            g.cylindre("Alu", s * PASSAGE, PP + 0.3, z - 0.35, z + 0.35, 0.28, 8)
            g.boite("Alu", *sorted((s * PASSAGE, s * (PASSAGE + 0.9))), PP - 0.05, PP + 0.3, z - 0.2, z + 0.2)

    # bandeau : boîte aux bouts arrondis, fond sombre, trois traits lumineux dessous, couvertine
    XB, DB = XP + LP + 0.5, 1.25
    def bande(mat, z0, z1, e=0.0, bouts=False):
        ar = angs(PI / 2, 3 * PI / 2, 6)
        c = [(-(XB - DB) + (DB + e) * math.cos(t), (DB + e) * math.sin(t)) for t in ar]
        c += [(-x, -y) for x, y in c]
        for p, q in zip(c, c[1:] + c[:1]):
            m = Vector(((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, 0))
            if abs(p[1] - q[1]) < 1e-6:
                m.x = 0
            g.face(mat, [(*p, z0), (*q, z0), (*q, z1), (*p, z1)], m)
        if bouts:
            g.face(mat, [(*p, z1) for p in c], HT)
            g.face(mat, [(*p, z0) for p in c], BS)
    bande("Alu", ZB0, ZB0 + 0.2, 0.3, True)
    bande("Vert", ZB0 + 0.2, ZB0 + 0.5, 0.12)
    bande("Blanc", ZB0 + 0.5, ZB0 + 0.72, 0.14)
    bande("Ambre", ZB0 + 0.72, ZB0 + 0.95, 0.12)
    bande("Alu", ZB0 + 0.95, ZB0 + 1.15, 0.3, True)
    bande("Fond", ZB0 + 1.15, ZB1, 0.0)
    bande("Alu", ZB1, ZB1 + 0.22, 0.3, True)
    bande("Vert", ZB1 + 0.05, ZB1 + 0.16, 0.34)
    # sous-face éclairée du passage
    for x in (-4.6, 0, 4.6):
        g.hz("Blanc", x - 1.5, x + 1.5, -0.35, 0.35, ZB0 - 0.02, BS)
    # deux gyrophares sur le bandeau
    for s in (-1, 1):
        g.cylindre("Cadre", s * 10.2, 0, ZB1 + 0.22, ZB1 + 0.5, 0.45, 8)
        g.cylindre("Ambre", s * 10.2, 0, ZB1 + 0.5, ZB1 + 1.1, 0.34, 8)
    # crochet de grue et câbles qui pendent du bandeau, à gauche de la rue : la casse déborde sur son enseigne
    g.tube("Cadre", (6.9, 0.2, ZB0), (6.9, 0.2, ZB0 - 1.1), 0.05, 4)
    res = objets(g, "Portique_", coll, decal)
    lt, larg = texte_neon("PortiqueNom", "KUZU YARD", 0.31, 0.095, (0, -DB - 0.2, ZB0 + 1.45), "Vert", coll, decal)
    # la même enseigne au dos, pour ceux qui ressortent
    dos, _ = texte_neon("PortiqueDos", "KUZU YARD", 0.31, 0.095, (0, -DB - 0.2, ZB0 + 1.45), "Vert", coll, decal)
    for o in dos:
        o.data.transform(RZ(180))
    return res + lt + dos


# --- hall de rachat --------------------------------------------------------------------------------------
HX, HD, HH = 13.0, 17.0, 12.6          # demi-largeur, profondeur, toit
PX, PH = 7.0, 9.4                      # demi-largeur et hauteur de la porte
def hall(coll, decal):
    g = F()
    rnd = random.Random(7)
    R, HA = 3.4, HH + 1.0
    Z0, Z1 = 0.7, 7.4                  # angle vitré
    CG, CD = (-HX + R, R), (HX - R, R)
    AG, AD = angs(PI, 1.5 * PI, 6), angs(1.5 * PI, 2 * PI, 6)

    def tour(mat, z0, z1, e=0.0, porte=False, dos=True):
        """Ceinture extérieure : flancs, angles ronds, façade (coupée par la porte), dos."""
        g.cote(mat, -HX - e, R, HD, z0, z1, GA)
        g.cote(mat, HX + e, R, HD, z0, z1, DR)
        g.arc(mat, CG, R + e, z0, z1, AG)
        g.arc(mat, CD, R + e, z0, z1, AD)
        if porte:
            g.fr(mat, -HX + R, -PX - 0.6, z0, z1, -e)
            g.fr(mat, PX + 0.6, HX - R, z0, z1, -e)
        else:
            g.fr(mat, -HX + R, HX - R, z0, z1, -e)
        if dos:
            g.fr(mat, -HX - e, HX + e, z0, z1, HD + e, AR)

    def nez(mat, z0, z1, e):
        tour(mat, z0, z1, e)
        for z, n in ((z1, HT), (z0, BS)):
            g.hz(mat, -HX + R, HX - R, -e, 0, z, n)
            g.anneau(mat, CG, R, R + e, z, AG, n == HT)
            g.anneau(mat, CD, R, R + e, z, AD, n == HT)
            g.hz(mat, -HX - e, -HX, R, HD, z, n)
            g.hz(mat, HX, HX + e, R, HD, z, n)

    # enveloppe extérieure
    tour("Cadre", 0, Z0, 0.08, porte=True)
    for s in (-1, 1):
        n = (s, 0, 0)
        g.cote("Corps", s * HX, R + 3.0, HD, Z0, HA, n)
        g.cote("Corps", s * HX, R, R + 3.0, Z1, HA, n)
        for y in (9.8, 13.4):
            g.cote("Cadre", s * (HX + 0.01), y, y + 0.08, Z0, 8.4, n)
    g.fr("Corps2", -HX, HX, 0, HA, HD, AR)
    for A, C in ((AG, CG), (AD, CD)):
        g.arc("Corps", C, R, Z1, HA, A)
    g.fr("Corps", -HX + R, HX - R, PH + 0.4, HA)
    for s in (-1, 1):
        a, b = sorted((s * (PX + 0.6), s * (HX - R)))
        g.fr("Corps", a, b, 0, PH + 0.4)
    # angles vitrés
    for s, A, C in ((-1, AG, CG), (1, AD, CD)):
        g.arc("Vitre", C, R - 0.05, Z0, Z1, A)
        g.cote("Vitre", s * (HX - 0.05), R, R + 3.0, Z0, Z1, (s, 0, 0))
        for a in A[::2]:
            g.montant("Cadre", C, R - 0.05, a, 0.08, 0.14, Z0, Z1)
        g.boite("Cadre", *sorted((s * (HX - 0.12), s * (HX + 0.1))), R + 2.9, R + 3.1, Z0, Z1, sans=("bas", "haut"))
        g.anneau("Cadre", C, R - 0.6, R, Z0, A)
    # encadrement de porte : profond, rayé, avec un filet vert
    for s in (-1, 1):
        a, b = sorted((s * PX, s * (PX + 0.6)))
        g.boite("Cadre", a, b, -0.35, 0.7, 0, PH + 0.4, sans=("bas",))
        g.fr("Vert", s * (PX + 0.3) - 0.09, s * (PX + 0.3) + 0.09, 4.3, PH + 0.1, -0.37)
        g.rayures(a + 0.04, b - 0.04, 0.3, 4.0, -0.37, 0.35)
    g.boite("Cadre", -PX - 0.6, PX + 0.6, -0.35, 0.7, PH, PH + 0.4)
    # rideau de fer relevé, dernière lame rayée
    for k in range(3):
        g.boite("Alu", -PX, PX, 0.12, 0.26, PH - 0.36 * (k + 1), PH - 0.36 * k - 0.05)
    g.boite("Fond", -PX, PX, 0.1, 0.28, PH - 1.42, PH - 1.1)
    g.rayures(-PX, PX, PH - 1.42, PH - 1.1, 0.08, 0.4, True)
    # bandeau : trois traits, enseigne sombre RACHAT, couvertine
    nez("Alu", PH + 0.4, PH + 0.58, 0.32)
    tour("Vert", PH + 0.58, PH + 0.84, 0.16)
    tour("Blanc", PH + 0.84, PH + 1.04, 0.18)
    tour("Ambre", PH + 1.04, PH + 1.24, 0.16)
    nez("Alu", PH + 1.24, PH + 1.42, 0.32)
    nez("Alu", HA, HA + 0.18, 0.3)
    tour("Vert", HA + 0.04, HA + 0.14, 0.33)
    # caisson d'enseigne posé au-dessus de la porte
    g.boite("Fond", -7.4, 7.4, -0.5, 0.4, HA - 1.9, HA + 1.9)
    g.boite("Alu", -7.6, 7.6, -0.6, 0.5, HA + 1.9, HA + 2.08)
    g.boite("Alu", -7.6, 7.6, -0.6, 0.5, HA - 2.08, HA - 1.9)
    # toit et équipements
    g.hz("Cadre", -HX, HX, R, HD, HH)
    g.hz("Cadre", -HX + R, HX - R, 0.0, R, HH)
    for C, A in ((CG, AG), (CD, AD)):
        g.anneau("Cadre", C, 0.0, R, HH, A)
        for a, b in zip(A, A[1:]):         # dos de l'acrotère, vu du toit
            q = lambda t, z: (C[0] + (R - 0.25) * math.cos(t), C[1] + (R - 0.25) * math.sin(t), z)
            g.face("Corps2", [q(a, HH), q(b, HH), q(b, HA), q(a, HA)], (-math.cos((a + b) / 2), -math.sin((a + b) / 2), 0))
        g.anneau("Alu", C, R - 0.25, R, HA + 0.02, A)
    for s in (-1, 1):
        g.cote("Corps2", s * (HX - 0.25), R, HD, HH, HA, (-s, 0, 0))
        g.hz("Alu", *sorted((s * (HX - 0.25), s * HX)), R, HD, HA + 0.02)
    g.fr("Corps2", -HX, HX, HH, HA, HD - 0.25)
    g.hz("Alu", -HX, HX, HD - 0.25, HD, HA + 0.02)
    g.boite("Corps2", -10.5, -6.5, 10, 14, HH, HH + 2.2, sans=("bas",))
    g.fr("Fond", -10.2, -6.8, HH + 0.4, HH + 1.8, 9.98)
    for k in range(4):
        g.fr("Alu", -10.2, -6.8, HH + 0.55 + k * 0.33, HH + 0.68 + k * 0.33, 9.95)
    for x, h in ((8.2, 5.4), (9.9, 4.2)):  # cheminées des filtres
        g.cylindre("Alu", x, 13, HH, HH + h, 0.55, 8, haut=False)
        g.cylindre("Cadre", x, 13, HH + h, HH + h + 0.4, 0.75, 8)
        g.cylindre("Ambre", x, 13, HH + h - 0.9, HH + h - 0.7, 0.6, 8, haut=False)
    g.cylindre("Cadre", 0, 8, HH, HH + 2.6, 0.4, 8)     # mât du logo
    g.cylindre("Vert", 0, 8, HH + 2.6, HH + 2.8, 0.55, 8)

    # ---- intérieur (on y entre) ----
    e = 0.45
    xi, yi, zi = HX - e, HD - e, HH - 0.3
    g.hz("Sol", -HX + 0.1, HX - 0.1, R, yi, 0.05)
    g.hz("Sol", -HX + R, HX - R, 0.0, R, 0.05)
    for C, A in ((CG, AG), (CD, AD)):
        g.anneau("Sol", C, 0.0, R - 0.1, 0.05, A)
    g.fr("Corps", -xi, xi, 5.2, zi, yi)
    g.fr("Corps2", -xi, xi, 0, 5.2, yi)
    for s in (-1, 1):
        n = (-s, 0, 0)
        g.cote("Corps", s * xi, R + 3.0, yi, 5.2, zi, n)
        g.cote("Corps2", s * xi, R + 3.0, yi, 0, 5.2, n)
        g.cote("Corps", s * xi, R, R + 3.0, Z1, zi, n)
        g.fr("Corps", *sorted((s * (PX + 0.6), s * (HX - R))), 0, zi, 0.45, AR)
    for C, A in ((CG, AG), (CD, AD)):
        for a, b in zip(A, A[1:]):
            m = (a + b) / 2
            q = lambda t, z: (C[0] + (R - e) * math.cos(t), C[1] + (R - e) * math.sin(t), z)
            g.face("Corps", [q(a, Z1), q(b, Z1), q(b, zi), q(a, zi)], (-math.cos(m), -math.sin(m), 0))
    g.fr("Corps", -HX + R, HX - R, PH, zi, 0.7, AR)
    g.hz("Cadre", -xi, xi, R, yi, zi, BS)
    g.hz("Cadre", -HX + R, HX - R, 0.3, R, zi, BS)
    for C, A in ((CG, AG), (CD, AD)):
        g.anneau("Cadre", C, 0.0, R - e, zi, A, False)
    # fermes du plafond et tubes
    for y in (4.2, 8.4, 12.6):
        g.boite("Alu", -xi, xi, y - 0.15, y + 0.15, zi - 0.7, zi - 0.45)
        for x in range(-12, 12, 3):
            g.tube("Alu", (x, y, zi - 0.45), (x + 1.5, y, zi), 0.07, 3)
            g.tube("Alu", (x + 1.5, y, zi), (x + 3 if x < 9 else xi, y, zi - 0.45), 0.07, 3)
    for x in (-7.2, 7.2):
        g.boite("Cadre", x - 0.35, x + 0.35, 2.2, 15.4, zi - 0.95, zi - 0.75)
        g.hz("Blanc", x - 0.2, x + 0.2, 2.4, 15.2, zi - 0.97, BS)
    # allée peinte jusqu'au comptoir
    for s in (-1, 1):
        g.hz("Rayures", s * 4.2 - 0.12, s * 4.2 + 0.12, 0.6, 5.8, 0.07)
    # plateau de pesée devant le comptoir
    g.boite("Tole", -3.2, 3.2, 5.9, 8.6, 0.05, 0.22, sans=("bas",))
    for x0, x1, y0, y1 in ((-3.35, 3.35, 5.75, 5.9), (-3.35, 3.35, 8.6, 8.75), (-3.35, -3.2, 5.9, 8.6), (3.2, 3.35, 5.9, 8.6)):
        g.boite("Vert", x0, x1, y0, y1, 0.05, 0.16, sans=("bas",))

    # comptoir (x -5..5, y 9.2..11.2, haut de 3) : façade sombre, plaque rayée, plan de travail
    KY0, KY1 = 9.2, 11.2
    g.boite("Cadre", -5, 5, KY0, KY1, 0.05, 2.8, sans=("bas",))
    g.boite("Tole", -5.25, 5.25, KY0 - 0.25, KY1 + 0.1, 2.8, 3.0)
    g.boite("Corps", -4.7, 4.7, KY0 - 0.08, KY0, 0.6, 2.4, sans=("arriere",))
    g.fr("Fond", -4.7, 4.7, 1.2, 1.8, KY0 - 0.1)
    g.rayures(-4.7, 4.7, 1.2, 1.8, KY0 - 0.12, 0.42, True)
    g.fr("Vert", -5, 5, 2.62, 2.74, KY0 - 0.03)
    g.fr("Vert", -5, 5, 0.18, 0.3, KY0 - 0.03)
    # sur le comptoir : balance, terminal, pièces à peser
    g.boite("Alu", -4.6, -2.4, KY0 + 0.3, KY1 - 0.4, 3.0, 3.35, sans=("bas",))
    g.boite("Tole", -4.75, -2.25, KY0 + 0.15, KY1 - 0.25, 3.35, 3.47)
    g.fr("Vert", -4.1, -2.9, 3.08, 3.28, KY0 + 0.28)
    g.tore("Alu", T(-3.7, KY0 + 0.95, 3.6) , 0.4, 0.13, 10, 6)
    g.bloc("PieceA", T(-3.0, KY0 + 0.8, 3.68) @ RZ(25), 0.5, 0.4, 0.42)
    g.boite("Cadre", 2.9, 4.3, KY0 + 0.9, KY0 + 1.1, 3.35, 4.5)
    g.boite("Cadre", 3.4, 3.8, KY0 + 0.8, KY0 + 1.2, 3.0, 3.35, sans=("bas",))
    g.fr("Ambre", 3.0, 4.2, 3.45, 4.4, KY0 + 1.12, AR)
    g.fr("Corps2", 3.0, 4.2, 3.45, 4.4, KY0 + 0.88)
    for k in range(3):
        g.cylindre("Rayures", 2.2 - k * 0.42, KY0 + 0.5 + 0.12 * (k % 2), 3.0, 3.12 + k * 0.14, 0.17, 6)

    # mur du fond : grand écran des cours, panneau d'outils, étagères
    g.boite("Cadre", -4.2, 4.2, yi - 0.25, yi, 6.2, 10.4, sans=("arriere",))
    g.fr("Ecran", -4.0, 4.0, 6.4, 10.2, yi - 0.27)
    g.fr("Bois", -4.2, 4.2, 2.6, 5.7, yi - 0.05)
    ym = yi - 0.16
    for k, (x, l) in enumerate(((-3.6, 1.6), (-2.9, 2.0), (-2.2, 1.3), (2.2, 1.9), (2.9, 1.5), (3.6, 2.1))):  # clés et marteaux
        g.boite("Alu", x - 0.09, x + 0.09, ym, ym + 0.1, 5.3 - l, 5.3, sans=("arriere",))
        g.boite("Cadre" if k % 2 else "Alu", x - 0.28, x + 0.28, ym - 0.06, ym + 0.1, 5.1, 5.45, sans=("arriere",))
    # trois lames brisées reprises aux joueurs, accrochées en éventail
    for a in (-38, 0, 38):
        M = T(0, ym, 3.3) @ RY(a)
        g.bloc("Alu", M @ T(0, 0, 0.95), 0.26, 0.06, 1.5)
        g.bloc("Vert" if a == 0 else "Rouille", M @ T(0, -0.02, 0.2), 0.7, 0.1, 0.13)
        g.bloc("Cuir", M @ T(0, 0, -0.12), 0.14, 0.12, 0.5)

    def rayonnage(x0, x1, y0, y1, vers, etages=(0.5, 2.6, 4.7, 6.8)):
        """Rayonnage le long d'un mur : montants, tablettes, bacs de couleur et pièces. vers = côté allée."""
        long_x = (x1 - x0) > (y1 - y0)
        for x in (x0, x1 - 0.18):
            for y in (y0, y1 - 0.18):
                g.boite("Cadre", x, x + 0.18, y, y + 0.18, 0.05, etages[-1] + 1.4, sans=("bas",))
        for z in etages:
            g.boite("Alu", x0, x1, y0, y1, z - 0.14, z)
            t, fin = (y0, y1) if not long_x else (x0, x1)
            t += 0.25
            while t < fin - 0.9:
                l = rnd.uniform(0.9, 1.5)
                l = min(l, fin - 0.2 - t)
                h = rnd.uniform(0.6, 1.25)
                tir = rnd.random()
                bx = (x0 + 0.12, x1 - 0.12, t, t + l - 0.12) if not long_x else (t, t + l - 0.12, y0 + 0.12, y1 - 0.12)
                if tir < 0.55:
                    g.boite(rnd.choice(("PieceA", "PieceB", "PieceC", "Cadre")), *bx, z, z + h, sans=("bas",))
                elif tir < 0.75:
                    c = T((bx[0] + bx[1]) / 2, (bx[2] + bx[3]) / 2, z + 0.24)
                    g.tore("Gomme", c, 0.42, 0.22, 8, 6)
                    g.tore("Gomme", c @ T(0, 0, 0.44), 0.42, 0.22, 8, 6)
                elif tir < 0.9:
                    g.boite("Rouille", *bx, z, z + h * 0.6, sans=("bas",))
                t += l
    for s in (-1, 1):
        a, b = sorted((s * (xi - 1.7), s * xi))
        rayonnage(a, b, 7.0, 15.9, -s)
    for a, b in ((-10.6, -5.2), (5.2, 10.6)):
        rayonnage(a, b, yi - 1.5, yi, 0, (0.5, 2.6, 4.7))
    # vitrines d'angle : moteur et robot cassé en exposition
    g.boite("Tole", -12.0, -9.0, 2.0, 5.2, 0.05, 1.0, sans=("bas",))
    g.boite("Rouille", -11.5, -9.6, 2.7, 4.5, 1.0, 2.4, sans=("bas",))
    for k in range(3):
        g.cylindre("Alu", -11.1 + k * 0.6, 3.6, 2.4, 3.1, 0.22, 6)
    g.boite("Tole", 9.0, 12.0, 2.0, 5.2, 0.05, 1.0, sans=("bas",))
    g.boite("Corps2", 9.7, 11.3, 2.9, 4.1, 1.0, 2.7, sans=("bas",))     # buste de robot
    g.boite("Corps", 9.9, 11.1, 2.9, 3.9, 2.8, 3.8)
    g.fr("Fond", 10.0, 11.0, 3.1, 3.6, 2.88)
    g.fr("Ambre", 10.1, 10.35, 3.25, 3.45, 2.86)
    # palan au plafond, au-dessus du plateau de pesée
    g.boite("Rayures", -0.9, 0.9, 7.0, 7.9, zi - 1.7, zi - 0.75)
    g.tube("Gomme", (0, 7.45, zi - 1.7), (0, 7.45, 8.1), 0.06, 4)
    g.disque("Cadre", T(0, 7.45, 7.85), 1.05, 0.75, 0.55, 10)
    g.disque("Vert", T(0, 7.45, 7.54), 0.8, 0.8, 0.06, 10)

    res = objets(g, "Hall_", coll, decal)
    lt, _ = texte_neon("HallNom", "RACHAT", 0.27, 0.085, (0, -0.72, HA - 1.4), "Ambre", coll, decal)
    return res + lt


def logo(coll, decal):
    """Trois flèches qui se suivent en triangle ; centre à l'origine."""
    g = F()
    for k in range(3):
        M = RY(120 * k)
        # barre du bas du triangle, puis pointe tournée vers la barre suivante
        g.bloc("Vert", M @ T(-0.35, 0, -1.35), 2.3, 0.5, 0.72)
        bm = g.bm["Vert"]
        pts = [(0.8, -2.15), (2.05, -1.35), (0.8, -0.55)]
        a = [bm.verts.new(M @ Vector((x, -0.25, z))) for x, z in pts]
        b = [bm.verts.new(M @ Vector((x, 0.25, z))) for x, z in pts]
        bm.faces.new(a)
        bm.faces.new(list(reversed(b)))
        for i in range(3):
            j = (i + 1) % 3
            bm.faces.new((a[j], a[i], b[i], b[j]))
    for r, ang in ((3.2, 12), (3.5, -9)):
        M = RX(ang)
        for a, b in zip(angs(0, 2 * PI, 24), angs(0, 2 * PI, 24)[1:]):
            g.face("Ambre" if ang < 0 else "Blanc", [M @ Vector((q * math.cos(t), q * math.sin(t), 0)) for q, t in ((r, a), (r + 0.1, a), (r + 0.1, b), (r, b))], HT, double=True)
    return objets(g, "Logo_", coll, decal)


# --- Kuzu, le ferrailleur ----------------------------------------------------------------------------------
# Corps R6 : jambes z 0..2, torse 2..4 (x -1..1, y -0,5..0,5), bras x 1..2, tête centrée en z 4,5. Il regarde -Y.
# Sa droite est à -X. Une pièce par membre et par matière : chaque pièce se soude à son membre dans Roblox.
def kuzu(coll, decal):
    res = []

    def membre(nom, g):
        res.extend(objets(g, f"Kuzu_{nom}_", coll, decal))

    # tête : visage, gros nez, barbe fournie, lunettes de soudeur, bonnet à revers
    g = F()
    g.disque("Peau", T(0, 0, 4.5), 0.58, 0.6, 1.0, 12)
    g.bloc("Peau", T(0, -0.64, 4.42) @ RX(8), 0.26, 0.26, 0.32)
    for s in (-1, 1):
        g.bloc("Peau", T(s * 0.62, 0.02, 4.45), 0.14, 0.26, 0.34)
        g.bloc("Barbe", T(s * 0.29, -0.8, 4.2) @ RY(s * 16), 0.58, 0.26, 0.2)     # moustache
        g.bloc("Barbe", T(s * 0.52, -0.2, 4.15), 0.24, 0.7, 0.62)
    g.bloc("Barbe", T(0, -0.62, 3.95), 1.06, 0.44, 0.5)
    g.bloc("Barbe", T(0, -0.8, 3.58) @ RX(-8), 0.82, 0.36, 0.44)
    g.bloc("Barbe", T(0, -0.86, 3.24) @ RX(-8), 0.48, 0.3, 0.34)
    for s in (-1, 1):
        g.disque("Cadre", T(s * 0.29, -0.62, 4.68) @ RX(90), 0.27, 0.25, 0.26, 10)
        g.disque("Vert", T(s * 0.29, -0.765, 4.68) @ RX(90), 0.19, 0.19, 0.04, 10)
    g.disque("Cuir", T(0, 0, 4.7), 0.635, 0.635, 0.17, 12)
    g.disque("Echarpe", T(0, 0.02, 5.02), 0.68, 0.68, 0.26, 12)
    g.disque("Echarpe", T(0, 0.05, 5.3), 0.64, 0.42, 0.34, 12)
    g.bloc("Echarpe", T(0, 0.12, 5.52) @ RX(12), 0.3, 0.3, 0.2)
    membre("Head", g)

    # torse : ventre rond, tablier de cuir, écharpe, pneu en épaulière, ceinture à outils
    g = F()
    g.bloc("Tissu", T(0, 0, 3.0), 2.04, 1.04, 2.0)
    g.bloc("Tissu", T(0, -0.5, 2.75), 1.7, 0.5, 1.15)
    g.bloc("Cuir", T(0, -0.62, 3.45), 1.25, 0.2, 0.9)
    g.bloc("Cuir", T(0, -0.8, 2.72), 1.82, 0.1, 1.2)
    for s in (-1, 1):
        g.bloc("Cuir", T(s * 0.52, -0.1, 4.0), 0.2, 1.2, 0.08)
        g.bloc("Rayures", T(s * 0.52, -0.74, 3.78), 0.2, 0.06, 0.16)
    g.bloc("Bois", T(0.35, -0.89, 2.85), 0.6, 0.1, 0.5)       # poche
    g.bloc("Alu", T(0.25, -0.9, 3.2) @ RY(8), 0.1, 0.08, 0.5)
    g.bloc("Alu", T(0.48, -0.9, 3.15) @ RY(-6), 0.12, 0.08, 0.4)
    g.bloc("Gomme", T(0, -0.05, 2.12), 2.14, 1.7, 0.2)
    g.bloc("Rayures", T(0, -0.93, 2.12), 0.36, 0.08, 0.26)
    for x, m in ((-0.95, "PieceA"), (0.95, "Alu")):
        g.bloc(m, T(x, -0.55, 1.95), 0.3, 0.36, 0.5)
    g.tore("Echarpe", T(0, 0.12, 4.0), 0.56, 0.17, 10, 5)
    g.bloc("Echarpe", T(-0.72, -0.62, 3.6) @ RY(8), 0.3, 0.14, 0.85)
    membre("Torso", g)

    # bras gauche (+X) : manche retroussée, gros gant, pneu en épaulière
    g = F()
    g.bloc("Tissu", T(1.5, 0, 3.45), 1.06, 1.06, 1.12)
    g.bloc("Peau", T(1.5, 0, 2.75), 0.9, 0.9, 0.5)
    g.bloc("Cuir", T(1.5, 0, 2.5), 1.14, 1.14, 0.24)
    g.bloc("Cuir", T(1.5, 0, 2.18), 1.0, 1.0, 0.46)
    g.tore("Gomme", T(1.62, 0, 3.98) @ RY(28), 0.46, 0.25, 12, 6)
    g.disque("Alu", T(1.62, 0, 3.98) @ RY(28), 0.36, 0.3, 0.3, 8)
    membre("Left_Arm", g)

    # bras droit (-X) : bras mécanique récupéré, articulation verte, pince
    g = F()
    g.disque("Alu", T(-1.45, 0, 3.75) @ RY(90), 0.5, 0.5, 0.9, 10)
    g.disque("Vert", T(-1.93, 0, 3.75) @ RY(90), 0.24, 0.24, 0.08, 10)
    g.bloc("Rayures", T(-1.5, 0, 3.2), 0.62, 0.62, 0.75)
    g.disque("Cadre", T(-1.5, 0, 2.82), 0.36, 0.36, 0.2, 8)
    g.bloc("Alu", T(-1.5, 0, 2.5), 0.72, 0.8, 0.5)
    g.tube("Gomme", (-1.2, 0.35, 3.6), (-1.25, 0.42, 2.6), 0.08, 5)
    for y, a in ((-0.3, 12), (0.3, -12)):
        g.bloc("Cadre", T(-1.5, y, 2.08) @ RX(a), 0.42, 0.18, 0.5)
    membre("Right_Arm", g)

    # jambes : pantalon, genouillère, bottes
    for s, nom in ((1, "Left_Leg"), (-1, "Right_Leg")):
        g = F()
        g.bloc("Cadre", T(s * 0.5, 0, 1.3), 0.98, 1.0, 1.4)
        g.bloc("Alu" if s > 0 else "Gomme", T(s * 0.5, -0.52, 1.15), 0.6, 0.12, 0.5)
        g.bloc("Gomme", T(s * 0.5, -0.08, 0.32), 1.04, 1.24, 0.64)
        g.bloc("Alu", T(s * 0.5, -0.66, 0.2), 0.8, 0.14, 0.36)
        # pan du tablier, fendu entre les jambes
        g.bloc("Cuir", T(s * 0.47, -0.62, 1.72), 0.9, 0.1, 0.8)
        membre(nom, g)
    return res


# --- tas de ferraille ------------------------------------------------------------------------------------------
# De vraies pièces empilées, reconnaissables de loin : épaves de voitures, cubes sortis de la presse, poutres, tuyaux,
# tôles ondulées, engrenages, pneus, fûts, électroménager. Le noyau sombre ne sert qu'à boucher les trous.
CARRO = ["CarroR", "CarroV", "CarroJ", "CarroB"]

def epave(g, M, mat, rnd):
    """Voiture écrasée : caisse, capot plié, habitacle sans vitres, roues (une manque)."""
    B = lambda m, x, y, z, a, b, c, rot=Matrix(): g.bloc(m, M @ T(x, y, z) @ rot, a, b, c)
    B(mat, 0, 0, 0.95, 6.4, 2.7, 0.8)
    B("Suie", 0, 0, 0.5, 5.6, 2.3, 0.3)
    B(mat, 2.3, 0, 1.45, 1.9, 2.5, 0.12, RY(-14))          # capot soulevé
    B(mat, -2.5, 0, 1.5, 1.3, 2.5, 0.3)
    # habitacle : toit porté par des montants, intérieur noir
    B("Suie", -0.3, 0, 1.7, 2.7, 2.2, 0.75)
    B(mat, -0.35, 0, 2.15, 2.3, 2.3, 0.16, RX(rnd.uniform(-6, 6)))
    for x, r in ((1.05, -28), (-1.65, 22), (-0.3, 0)):
        for y in (-1.12, 1.12):
            B(mat, x, y, 1.75, 0.16, 0.14, 0.95, RY(r))
    B("Acier", 3.28, 0, 0.75, 0.2, 2.8, 0.28)              # pare-chocs
    B("Acier", -3.28, 0, 0.75, 0.2, 2.8, 0.28)
    for y in (-0.9, 0.9):
        B("Email", 3.22, y, 1.1, 0.1, 0.5, 0.26)
        B("CarroR" if mat != "CarroR" else "CarroJ", -3.22, y, 1.1, 0.1, 0.5, 0.22)
    B("Rouille", 0.2, -1.37, 0.95, 1.5, 0.05, 0.55)
    B("Rouille", -1.2, 1.37, 0.9, 1.9, 0.05, 0.5)
    manque = rnd.randrange(4)
    for k, (x, y) in enumerate(((2, -1.35), (2, 1.35), (-2, -1.35), (-2, 1.35))):
        W = M @ T(x, y, 0.62) @ RX(90)
        if k != manque:
            g.disque("Gomme", W, 0.72, 0.72, 0.5, 10)
        g.disque("Acier", W, 0.36, 0.36, 0.56, 6)


def cube(g, M, rnd, c=2.6):
    """Cube sorti de la presse : couches de tôles de toutes les couleurs, serrées par deux sangles."""
    z = -c / 2
    while z < c / 2 - 0.1:
        h = min(rnd.uniform(0.3, 0.65), c / 2 - z)
        g.bloc(rnd.choice(CARRO + ["Acier", "Rouille", "Rouille2", "Email"]), M @ T(rnd.uniform(-.1, .1), rnd.uniform(-.1, .1), z + h / 2) @ RZ(rnd.uniform(-4, 4)),
               c * rnd.uniform(0.92, 1.05), c * rnd.uniform(0.92, 1.05), h)
        z += h
    for x in (-0.6, 0.6):
        g.bloc("Suie", M @ T(x, 0, 0), 0.14, c * 1.1, c * 1.04)


def poutre(g, M, L, mat):
    """Poutre en I, axe x."""
    g.bloc(mat, M @ T(0, 0, 0.36), L, 0.75, 0.12)
    g.bloc(mat, M @ T(0, 0, -0.36), L, 0.75, 0.12)
    g.bloc(mat, M, L, 0.12, 0.62)


def tuyau(g, M, L, r, mat):
    """Tuyau creux, axe x."""
    A = angs(0, 2 * PI, 8)
    P = lambda x, q, t: M @ Vector((x, q * math.cos(t), q * math.sin(t)))
    R = M.to_3x3()
    for a, b in zip(A, A[1:]):
        n = R @ Vector((0, math.cos((a + b) / 2), math.sin((a + b) / 2)))
        g.face(mat, [P(-L / 2, r, a), P(-L / 2, r, b), P(L / 2, r, b), P(L / 2, r, a)], n)
        for x, s in ((-L / 2, -1), (L / 2, 1)):
            g.face(mat, [P(x, r, a), P(x, r, b), P(x, r * .75, b), P(x, r * .75, a)], R @ Vector((s, 0, 0)))
            g.face("Suie", [P(x, r * .75, a), P(x, r * .75, b), P(x - s * .7, r * .75, b), P(x - s * .7, r * .75, a)], -n)
            g.face("Suie", [P(x - s * .7, 0, 0), P(x - s * .7, r * .75, a), P(x - s * .7, r * .75, b)], R @ Vector((s, 0, 0)))


def ondulee(g, M, a, b, mat):
    """Tôle ondulée, un peu cintrée."""
    n, R = 10, M.to_3x3()
    pts = [(-a / 2 + a * k / n, 0.12 * (-1) ** k + 0.5 * ((k / n - .5) * 2) ** 2) for k in range(n + 1)]
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        q = [M @ Vector(v) for v in ((x0, -b / 2, z0), (x1, -b / 2, z1), (x1, b / 2, z1), (x0, b / 2, z0))]
        nn = R @ Vector((z0 - z1, 0, x1 - x0))
        g.face(mat, q, nn)
        g.face(mat, q, -nn)


def engrenage(g, M, r, mat):
    g.disque(mat, M, r, r, 0.4, 12)
    for k in range(10):
        g.bloc(mat, M @ RZ(36 * k) @ T(r + 0.12, 0, 0), 0.42, r * 0.3, 0.38)
    g.disque("Suie", M, r * 0.3, r * 0.3, 0.46, 8)


def lave_linge(g, M):
    g.bloc("Email", M, 1.8, 1.7, 2.2)
    g.disque("Acier", M @ T(0, -0.88, -0.1) @ RX(90), 0.62, 0.62, 0.12, 10)
    g.disque("Suie", M @ T(0, -0.93, -0.1) @ RX(90), 0.46, 0.46, 0.12, 10)
    g.bloc("Suie", M @ T(0, -0.87, 0.82), 1.6, 0.06, 0.3)


def frigo(g, M):
    g.bloc("CarroV", M, 1.9, 1.7, 3.8)
    g.bloc("Suie", M @ T(0, -0.86, 0.7), 1.86, 0.06, 0.08)
    g.bloc("Acier", M @ T(0.7, -0.93, -0.2), 0.12, 0.14, 1.2)
    g.bloc("Rouille", M @ T(-0.3, -0.87, -1.2), 1.0, 0.05, 0.7)


def fut(g, M, mat):
    g.disque(mat, M, 0.8, 0.8, 2.3, 10)
    for z in (-0.4, 0.4):
        g.disque(mat, M @ T(0, 0, z), 0.88, 0.88, 0.12, 10)


def robot(g, M):
    """Tête de robot de combat, un œil encore allumé."""
    g.bloc("Acier", M, 1.9, 1.7, 1.6)
    g.bloc("CarroJ", M @ T(0, 0, 0.9), 1.5, 1.8, 0.3)
    g.bloc("Suie", M @ T(0, -0.86, 0.1), 1.5, 0.08, 0.6)
    g.bloc("Vert", M @ T(0.38, -0.92, 0.1), 0.42, 0.06, 0.24)
    g.bloc("Cadre", M @ T(0, -0.8, -0.65), 1.2, 0.5, 0.4)
    for s in (-1, 1):
        g.disque("Cadre", M @ T(s * 1.05, 0, 0) @ RY(90), 0.5, 0.5, 0.3, 8)


def tas(prefixe, coll, decal, rx, ry, h, graine, gros, menus):
    """gros : pièces posées à la main (nature, azimut°, distance 0-1, lacet°, inclinaison en plus°, hauteur en plus)."""
    g, rnd = F(), random.Random(graine)
    pente = math.degrees(math.atan2(h, (rx + ry) / 2))
    def repere(az, d, haut=0.0, lacet=0.0, plus=0.0):
        a = math.radians(az)
        z = h * max(0.0, 1 - d) ** 0.85
        return T(rx * d * math.cos(a), ry * d * math.sin(a), z + haut) @ RZ(az) @ RY(pente * min(1, d * 2.2) * 0.85 + plus) @ RZ(lacet - az)
    # noyau
    n, an = 12, []
    for t, k in ((0.0, 0.96), (0.3, 0.66), (0.62, 0.34), (0.8, 0.12)):
        an.append([Vector((rx * k * rnd.uniform(.9, 1.08) * math.cos(2 * PI * i / n), ry * k * rnd.uniform(.9, 1.08) * math.sin(2 * PI * i / n), h * t)) for i in range(n)])
    for a, b in zip(an, an[1:]):
        for i in range(n):
            j = (i + 1) % n
            m = (a[i] + a[j]) / 2
            for tri in ((a[i], a[j], b[j]), (a[i], b[j], b[i])):
                g.face(rnd.choice(["Suie", "Rouille2", "Rouille2", "Cadre"]), tri, (m.x, m.y, 2))
    g.face("Suie", an[-1], HT)
    for q in gros:
        nature, az, d, lacet, plus, haut = q[:6]
        M = repere(az, d, haut, lacet, plus)
        if nature.startswith("epave"):
            epave(g, M, CARRO[int(nature[-1])], rnd)
        elif nature == "cube":
            cube(g, T(M.translation.x, M.translation.y, 1.3 + haut) @ RZ(lacet) @ RX(plus), rnd)
        elif nature == "poutre":
            poutre(g, M, rnd.uniform(6, 8.5), rnd.choice(["Rouille", "Acier", "CarroR"]))
        elif nature == "tuyau":
            tuyau(g, M, rnd.uniform(4, 6.5), rnd.uniform(0.45, 0.75), rnd.choice(["Acier", "Rouille", "Cuivre"]))
        elif nature == "ondulee":
            ondulee(g, M, 4.2, 3.4, rnd.choice(["Acier", "Rouille", "CarroB"]))
        elif nature == "engrenage":
            engrenage(g, M, rnd.uniform(1.1, 1.6), rnd.choice(["Acier", "Rouille2"]))
        elif nature == "pneu":
            g.tore("Gomme", M, 0.95, 0.38, 10, 5)
        elif nature == "fut":
            fut(g, M @ RX(90), rnd.choice(["CarroR", "CarroB", "Rouille", "CarroJ"]))
        else:
            {"lave": lave_linge, "frigo": frigo, "robot": robot}[nature](g, M)
    # menue ferraille : tôles, plats, bouts de tuyau, serrés contre la pente
    for k in range(menus):
        d = math.sqrt(rnd.uniform(0.03, 1.02))          # réparties sur toute la pente, l'azimut par angle d'or
        M = repere(k * 137.5 + rnd.uniform(-12, 12), d, rnd.uniform(-0.25, 0.05) if d < 0.9 else 0.12, rnd.uniform(0, 360), rnd.uniform(-14, 14))
        mat = rnd.choice(CARRO + ["Acier", "Acier", "Rouille", "Rouille", "Rouille2", "Rouille2", "Email", "Cuivre"])
        t = rnd.random()
        if t < 0.55:
            g.bloc(mat, M, rnd.uniform(1.8, 3.4), rnd.uniform(1.2, 2.3), rnd.uniform(0.12, 0.25))
        elif t < 0.75:
            g.bloc(mat, M, rnd.uniform(0.9, 1.8), rnd.uniform(0.9, 1.6), rnd.uniform(0.7, 1.2))
        elif t < 0.92:
            g.bloc(mat, M @ RY(rnd.uniform(-30, 30)), rnd.uniform(2, 3.6), 0.22, 0.22)
        else:
            g.tore("Gomme", M, 0.8, 0.32, 9, 4)
    return objets(g, prefixe + "_", coll, decal)


def tas_grand(coll, decal):
    return tas("TasGrand", coll, decal, 9.4, 10.4, 8.0, 5, [
        ("epave0", 180, 0.50, 80, 0, 0.5), ("epave1", 250, 0.52, 15, 0, 0.4), ("epave2", 60, 0.12, 40, 8, 0.0),
        ("epave3", 110, 0.58, 170, 0, 0.3), ("epave1", 20, 0.55, 100, 0, 0.3),
        ("cube", 205, 0.98, 12, 0, 0), ("cube", 222, 1.0, -8, 0, 0), ("cube", 213, 0.93, 25, 0, 2.6),
        ("cube", 150, 1.0, 40, 0, 0), ("cube", 285, 0.98, 5, 0, 0), ("cube", 60, 0.95, 20, 0, 0),
        ("poutre", 200, 0.28, 200, -42, 1.4), ("poutre", 300, 0.35, 120, 30, 1.2), ("poutre", 135, 0.62, 60, -10, 0.7),
        ("tuyau", 228, 0.70, 60, 0, 0.8), ("tuyau", 165, 0.72, 170, 6, 0.8), ("tuyau", 280, 0.55, 95, -25, 1.0), ("tuyau", 40, 0.7, 20, 0, 0.6),
        ("ondulee", 190, 0.80, 80, 6, 0.6), ("ondulee", 265, 0.78, 10, -8, 0.6), ("ondulee", 90, 0.8, 30, 0, 0.5),
        ("engrenage", 175, 0.86, 0, 18, 0.9), ("engrenage", 240, 0.36, 0, 20, 1.0), ("engrenage", 310, 0.75, 0, 10, 0.7),
        ("lave", 168, 1.02, 250, -25, 1.0), ("frigo", 262, 0.98, 20, 28, 1.0), ("robot", 196, 0.66, 275, -30, 1.3),
        ("fut", 188, 1.06, 40, -30, 0.8), ("fut", 245, 0.9, 120, 0, 1.0), ("fut", 330, 0.9, 10, 0, 0.8),
        ("pneu", 180, 1.08, 0, -30, 0.4), ("pneu", 236, 1.08, 0, -34, 0.4), ("pneu", 215, 0.62, 0, 10, 1.0), ("pneu", 128, 0.9, 0, 0, 0.6)], 185)


def tas_moyen(coll, decal):
    return tas("TasMoyen", coll, decal, 7.6, 6.6, 5.6, 8, [
        ("epave3", 300, 0.45, 10, 0, 0.4), ("epave0", 60, 0.35, 120, 4, 0.3), ("epave2", 190, 0.6, 95, 0, 0.3),
        ("cube", 330, 1.0, 10, 0, 0), ("cube", 10, 0.98, -12, 0, 0), ("cube", 352, 0.94, 20, 0, 2.6), ("cube", 240, 0.96, 30, 0, 0),
        ("poutre", 20, 0.3, 30, -38, 1.0), ("poutre", 270, 0.5, 80, 12, 0.8), ("tuyau", 345, 0.62, 80, 0, 0.8), ("tuyau", 100, 0.6, 10, 0, 0.7),
        ("ondulee", 30, 0.8, 100, 0, 0.6), ("engrenage", 318, 0.75, 0, 15, 0.9), ("frigo", 45, 1.0, 60, 30, 0.9),
        ("lave", 285, 0.98, 10, -18, 0.9), ("fut", 0, 1.1, 60, -30, 0.8), ("pneu", 310, 1.12, 0, -34, 0.4), ("pneu", 25, 0.55, 0, 10, 0.9),
        ("robot", 5, 0.5, 80, -20, 1.2)], 115)


def tas_petit(coll, decal):
    return tas("TasPetit", coll, decal, 4.2, 3.8, 2.3, 3, [
        ("cube", 200, 0.6, 15, 0, 0), ("tuyau", 100, 0.4, 20, 0, 0.8), ("engrenage", 250, 0.8, 0, 20, 0.7), ("pneu", 170, 0.95, 0, -20, 0.4),
        ("fut", 300, 0.8, 30, 0, 0.8), ("poutre", 60, 0.3, 150, 10, 1.1), ("ondulee", 20, 0.6, 60, 0, 0.6), ("pneu", 185, 0.5, 0, 0, 2.2)], 40)


# centres dans la cour : x Blender = -x Roblox, y = z Roblox + 29,7
POSES = {"TasGrand": (-23.4, 24.7, 0), "TasMoyen": (26, 9.6, 0), "TasPetit": (-13.2, 33.5, 0), "Portique": (0, 0, 0), "Hall": (0, 41.2, 0), "Logo": (0, 49.2, 17.9 + 1.0), "Kuzu": (0, 41.2 + 13.0, 0.05)}


def construire():
    tous = {}
    for nom, f in (("Portique", portique), ("TasGrand", tas_grand), ("TasMoyen", tas_moyen), ("TasPetit", tas_petit), ("Hall", hall), ("Logo", logo), ("Kuzu", kuzu)):
        tous[nom] = f(collection("Casse_" + nom), POSES[nom])
        bpy.context.view_layer.update()
        n = [sum(len(p.vertices) - 2 for p in o.data.polygons) for o in tous[nom]]
        print(nom, sum(n), "triangles,", len(n), "pièces, max", max(n))
    return tous


# --- décor de rendu (rien n'est exporté) ----------------------------------------------------------------------
def decor_rendu():
    cr = collection("Casse_Rendu")
    sc = scene()
    for moteur in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = moteur
            break
        except TypeError:
            pass
    w = bpy.data.worlds.get("Casse_Nuit") or bpy.data.worlds.new("Casse_Nuit")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = _lin("1A0F3A")
    bg.inputs["Strength"].default_value = 0.7
    me = bpy.data.meshes.new("Casse_Sol")
    me.from_pydata([(-90, -60, 0), (90, -60, 0), (90, 100, 0), (-90, 100, 0)], [], [(0, 1, 2, 3)])
    ms = bpy.data.materials.get("Casse_SolRendu") or bpy.data.materials.new("Casse_SolRendu")
    ms.use_nodes = True
    b = next(n for n in ms.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = _lin("2A2B33")
    b.inputs["Roughness"].default_value = 0.3
    me.materials.append(ms)
    cr.objects.link(bpy.data.objects.new("Casse_Sol", me))
    # volumes repères : clôture et tas (les vrais modèles sont posés dans Roblox)
    g = F()
    for s in (-1, 1):
        g.boite("Cadre", *sorted((s * 11.5, s * 35)), -0.2, 0.2, 0, 2.2)
    objets(g, "Repere_", cr)
    y = POSES["Hall"][1]
    for nom, typ, e, pos, rot, coul, taille in (
            ("Lune", "SUN", 1.2, (0, 0, 50), (0.7, 0.3, -0.6), "8FA8FF", 0),
            ("Rue", "AREA", 4500, (0, -40, 18), (1.25, 0, 0), "B8C6F0", 20),
            ("Passage", "AREA", 500, (0, 0, 10.8), (0, 0, 0), "DCEBFF", 8),
            ("Enseigne", "AREA", 500, (0, -5, 13), (1.2, 0, 0), "2BFF5E", 12),
            ("HallG", "AREA", 900, (-6, y + 8, 11), (0, 0, 0), "DCEBFF", 8),
            ("HallD", "AREA", 900, (6, y + 8, 11), (0, 0, 0), "DCEBFF", 8),
            ("Comptoir", "POINT", 260, (0, y + 7.5, 6.8), (0, 0, 0), "FFD9A8", 0),
            ("TasG", "AREA", 2600, (-12, 12, 17), (0.5, -0.6, 0), "FFE3C0", 10), ("TasM", "AREA", 1600, (14, 0, 13), (0.7, 0.7, 0), "FFE3C0", 10),
            ("Allee", "AREA", 1400, (0, y - 8, 14), (0.3, 0, 0), "FFD9A8", 10)):
        ld = bpy.data.lights.new("Casse_" + nom, typ)
        ld.energy, ld.color = e, _lin(coul)[:3]
        if typ == "AREA":
            ld.size = taille
        lo = bpy.data.objects.new("Casse_" + nom, ld)
        lo.location, lo.rotation_euler = pos, rot
        cr.objects.link(lo)
    cam = bpy.data.objects.new("Casse_Cam", bpy.data.cameras.new("Casse_Cam"))
    cam.data.lens = 28
    cr.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
    if not getattr(sc, "compositing_node_group", None):
        _F["_halo"](sc)
    viser("rue")


VUES = {
    "tasg": ((-3, 14, 5.6), (-22, 25, 3.5)), "tasm": ((6, 20, 5.6), (25, 10, 2.5)), "tash": ((6, 2, 22), (-20, 24, 2)), "sortie": ((-2, 24, 5.6), (0, 0, 8)), "entree": ((-3, -16, 5.6), (0, 6, 6.5)),
    "rue": ((-7, -34, 6), (0, 10, 8)), "portique": ((14, -20, 5), (0, 0, 8.5)), "hall": ((-10, 16, 6), (0, 44, 7)),
    "interieur": ((-4.5, 40.5, 5.6), (0.6, 54, 4.4)), "comptoir": ((2.2, 46, 5.2), (-0.2, 54, 4.0)),
    "kuzu": ((-1.6, 48.6, 5.6), (0, 54.2, 3.9)), "coin": ((-9.5, 51, 6.2), (8, 44, 4)), "toit": ((-26, 14, 30), (0, 48, 9)),
}


def viser(nom):
    pos, cible = VUES[nom]
    cam = scene().camera
    cam.location = pos
    cam.rotation_euler = (Vector(cible) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()


def montrer(nom="rue"):
    """Met la fenêtre Blender du développeur sur la vue caméra, en rendu, pour suivre le travail en direct."""
    scene()
    viser(nom)
    for w in bpy.context.window_manager.windows:
        for a in w.screen.areas:
            if a.type == "VIEW_3D":
                e = a.spaces.active
                e.shading.type = "RENDERED"
                e.overlay.show_overlays = False
                e.region_3d.view_perspective = "CAMERA"
                a.tag_redraw()


def rendre(suffixe="v1", seules=()):
    sc = scene()
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    for nom in seules or VUES:
        viser(nom)
        sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"hall_{nom}_{suffixe}.png")
        bpy.ops.render.render(write_still=True, scene=sc.name)
        print(sc.render.filepath)
    viser("rue")


# --- export --------------------------------------------------------------------------------------------------
def exporter(suffixe="v1"):
    """Un FBX avec tout, chaque modèle ramené à son pivot ; centres et tailles (repère Blender) dans le json."""
    res = [o for n in POSES for o in bpy.data.collections["Casse_" + n].objects]
    pieces = {}
    for o in res:
        o.location = (0, 0, 0)
        pts = [v.co for v in o.data.vertices]
        lo = [min(p[i] for p in pts) for i in range(3)]
        hi = [max(p[i] for p in pts) for i in range(3)]
        h, matiere, _ = MATIERES[o["matiere"]]
        pieces[o.name] = {"centre": [round((a + b) / 2, 4) for a, b in zip(lo, hi)], "taille": [round(b - a, 4) for a, b in zip(lo, hi)],
                          "triangles": sum(len(p.vertices) - 2 for p in o.data.polygons),
                          "couleur": h, "matiere": matiere, "transparence": TRANSPARENCES.get(o["matiere"], 0)}
    scene()
    bpy.context.view_layer.update()
    for o in bpy.context.view_layer.objects:
        o.select_set(o in res)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, f"hall_{suffixe}.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, f"hall_{suffixe}.json"), "w", encoding="utf-8") as f:
        json.dump(pieces, f, indent=1, ensure_ascii=False)
    for n in POSES:
        for o in bpy.data.collections["Casse_" + n].objects:
            o.location = POSES[n]
            o.select_set(False)
    print(chemin, os.path.getsize(chemin), len(pieces), "pièces", sum(p["triangles"] for p in pieces.values()), "triangles")
