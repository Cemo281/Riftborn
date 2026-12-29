# Épicerie 24/7 RIFT-MART (boutique du Nexus), modélisée dans Blender. Remplace l'immeuble de blender_konbini.py.
# Non visitable (DA § 2.4 bis) : l'intérieur n'est qu'un décor vu de la rue.
#
# Une vraie supérette de quartier, basse et large, dans le style Shibuya de la ville (mêmes teintes que la forge v5) :
#   angle   vitré arrondi (-X), rayons et frigos visibles ; tourelle ronde au-dessus : écran courbe et onigiri holographique
#   étal    de fruits et légumes sous un store rayé, devant la vitrine
#   caisse  ouverte sur la rue, autour du Comptoir (x -5..5, y -3..0, haut de 2), robot vendeur abîmé, écrans de menu
#   entrée  portes automatiques, puis deux distributeurs encastrés
#   bandeau à trois traits lumineux (rose, blanc, cyan) qui fait le tour, enseigne sur fond sombre, réserve en retrait
#
# Dans le Blender ouvert, scène à part (« RIFT-MART épicerie ») :
#   exec(open(r"<worktree>\tools\blender_epicerie.py", encoding="utf-8").read()); res = construire(); decor_rendu()
# puis rendre() et, une fois les rendus validés, exporter().
#
# Les cotes de construire() ont l'angle vitré en -X ; objets() retourne tout en miroir (x -> -x) : dans le Nexus,
# le côté ouvert sur la rue est à +X dans Blender (-X dans Roblox). ANCRES est dans le repère final.
#
# 1 unité = 1 stud avant pose (nexus.luau pose à l'échelle 1,5). Pivot : au sol, milieu de la façade, y = 0.
# La façade regarde -Y (Roblox -Z). Une MeshPart par matière ; l'onigiri est à part (il tourne).
import bpy, bmesh, math, json, os, random
from mathutils import Vector, Matrix

OUTILS = globals().get("OUTILS_EPICERIE", r"C:\Users\alice\Documents\Roblox\Riftborn-epicerie\tools")
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\epicerie"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\boutique\rendus\epicerie"
SCENE = "RIFT-MART épicerie"
COLL = "Epicerie"

# rôle : (couleur, matière Roblox, force d'émission dans les rendus)
MATIERES = {
    "Corps": ("909BA9", "SmoothPlastic", 0),
    "Corps2": ("758293", "SmoothPlastic", 0),
    "Alu": ("758396", "Metal", 0),
    "Cadre": ("2A3040", "SmoothPlastic", 0),
    "Fond": ("14162A", "SmoothPlastic", 0),
    "Verre": ("1C3166", "Glass", 0),
    "Vitre": ("7290B2", "Glass", 0),            # transparence 0,75
    "Interieur": ("C9D0D8", "SmoothPlastic", 0),
    "LED": ("4EAECA", "Neon", 3.0),
    "Blanc": ("DCEBFF", "Neon", 1.6),           # tubes du plafond, frigos, trait du milieu
    "Rose": ("FF4FD8", "Neon", 2.2),
    "Ambre": ("E8A05A", "Neon", 1.8),           # étal, menus, réserve habitée
    "EcranRose": ("A8307F", "Neon", 0.8),       # écran courbe de la tourelle
    "Ecran": ("2E8BFF", "Neon", 0.6),           # écran plat (une SurfaceGui le remplace dans Roblox)
    "StoreRose": ("C2417F", "Fabric", 0),
    "StoreBlanc": ("D8DCE4", "Fabric", 0),
    "Cageot": ("8A6A48", "Wood", 0),
    "ProduitA": ("E8603A", "SmoothPlastic", 0),
    "ProduitB": ("3FA7D6", "SmoothPlastic", 0),
    "ProduitC": ("F2D04A", "SmoothPlastic", 0),
    "ProduitD": ("4CC26A", "SmoothPlastic", 0),
    "Riz": ("E4EEFF", "SmoothPlastic", 0),      # onigiri
    "Delave": ("85607A", "Fabric", 0),          # casquette et tablier usés du robot
    "Rouille": ("6E4A34", "CorrodedMetal", 0),  # robot seulement : la boutique reste propre
    "Ruban": ("B9AB82", "SmoothPlastic", 0),    # ruban adhésif du robot
    "Nori": ("1E3A46", "SmoothPlastic", 0),
}
TRANSPARENCES = {"Vitre": 0.75}
PRODUITS = ("ProduitA", "ProduitB", "ProduitC", "ProduitD")

ANCRES = {  # repère Blender ; pivot des enseignes en bas, au milieu, devant
    "Ancre_EnseigneNom": (-4.9, -0.32, 9.0),
    "Ancre_EnseigneKana": (22.2, 9.0, 5.4),
    "Ancre_Picto": (12.4, -0.3, 8.25),              # à l'échelle 0,82
    "Ancre_Onigiri": (15.0, 5.0, 20.9),
}

# outils partagés : formes de la forge, lettres néon des enseignes
_F = {"__name__": "forge"}
exec(open(os.path.join(OUTILS, "blender_forge_usine.py"), encoding="utf-8").read(), _F)
_F["MATIERES"] = MATIERES
_E = {"__name__": "enseignes"}
exec(open(os.path.join(OUTILS, "blender_enseignes.py"), encoding="utf-8").read(), _E)
G, angs, _lin = _F["G"], _F["angs"], _F["_lin"]
AV, GA, DR, AR, HT, BS = (0, -1, 0), (-1, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0, 0, -1)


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
    m = bpy.data.materials.get("Epicerie_" + nom) or bpy.data.materials.new("Epicerie_" + nom)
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


def objets(g, prefixe, coll):
    res = []
    for nom, bm in g.bm.items():
        if not bm.faces:
            bm.free()
            continue
        for v in bm.verts:             # miroir : l'angle vitré passe du côté ouvert de la rue
            v.co.x = -v.co.x
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new(prefixe + nom)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(materiau(nom))
        o = bpy.data.objects.new(prefixe + nom, me)
        o["matiere"] = nom
        coll.objects.link(o)
        res.append(o)
    return res


def construire():
    coll = collection(COLL)
    g = G()
    rnd = random.Random(24)
    X0, X1, D = -20.0, 20.0, 20.0
    H, HA = 12.0, 12.9                 # toit, haut de l'acrotère
    R, C = 5.0, (-15.0, 5.0)           # angle vitré et tourelle
    ARC = angs(math.pi, 1.5 * math.pi, 8)
    Z0, Z1 = 0.4, 6.6                  # vitrines

    def fr(mat, x0, x1, z0, z1, y=0.0, n=AV):
        g.face(mat, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], n)

    def cote(mat, x, y0, y1, z0, z1, n):
        g.face(mat, [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], n)

    def hz(mat, x0, x1, y0, y1, z, n=HT):
        g.face(mat, [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], n)

    def tour(mat, z0, z1, e=0.0, yfin=D, xfin=X1):
        """Bande qui suit le flanc -X, l'angle rond et la façade, à e de saillie."""
        cote(mat, X0 - e, C[1], yfin, z0, z1, GA)
        g.arc(mat, C, R + e, z0, z1, ARC)
        fr(mat, C[0], xfin + (e if xfin == X1 else 0), z0, z1, -e)
        if xfin == X1 and z0 > 6:
            cote(mat, X1 + e, -e, D, z0, z1, DR)

    def nez(mat, z0, z1, e):
        """Bandeau en saillie : face, dessus et dessous."""
        tour(mat, z0, z1, e)
        for z, n in ((z1, HT), (z0, BS)):
            hz(mat, C[0], X1, -e, 0, z, n)
            g.anneau(mat, C, R, R + e, z, ARC, n == HT)
            hz(mat, X0 - e, X0, C[1], D, z, n)
            hz(mat, X1, X1 + e, -e, D, z, n)

    # ---------------- enveloppe ----------------
    YV = 11.0                          # fin de la vitrine sur le flanc
    tour("Cadre", 0, Z0, 0.08, xfin=-5.9)
    for a, b in ((-5.9, -5.4), (5.4, 6.5), (13.5, X1)):   # plinthe coupée devant la caisse et l'entrée
        fr("Cadre", a, b, 0, Z0, -0.31 if b < 6.1 else -0.08)
    hz("Cadre", X0, C[0], C[1], YV, Z0)
    g.anneau("Cadre", C, 0.0, R + 0.08, Z0, ARC)
    cote("Corps", X0, YV, D, Z0, H, GA)
    cote("Corps", X1, 0, D, 0, HA, DR)
    g.face("Corps2", [(X0, D, 0), (X1, D, 0), (X1, D, HA), (X0, D, HA)], AR)
    cote("Cadre", X1 + 0.01, 0, D, 0, 0.4, DR)
    for y in (5.0, 10.0, 15.0):
        cote("Cadre", X1 + 0.01, y, y + 0.08, 0.4, H, DR)
    cote("Cadre", X0 - 0.01, 15.5, 15.58, Z0, 6.6, GA)

    # flanc droit : affiches lumineuses
    for ya, m in ((3.0, "EcranRose"), (8.0, "Ambre")):
        cote("Cadre", X1 + 0.06, ya, ya + 3.4, 1.2, 5.8, DR)
        cote(m, X1 + 0.08, ya + 0.15, ya + 3.25, 1.35, 5.65, DR)
        yc = ya + 1.7
        if m == "Ambre":               # bol fumant
            g.face("Fond", [(X1 + 0.1, yc + 1.1 * math.cos(t), 3.3 + 1.0 * math.sin(t)) for t in angs(math.pi, 2 * math.pi, 7)], DR)
            for dy in (-0.5, 0.0, 0.5):
                cote("Fond", X1 + 0.1, yc + dy - 0.07, yc + dy + 0.07, 3.6, 4.6, DR)
        else:                          # onigiri
            g.face("Blanc", [(X1 + 0.1, yc + dy, z) for dy, z in ((-1.1, 2.2), (1.1, 2.2), (1.25, 2.6), (0.3, 4.6), (-0.3, 4.6), (-1.25, 2.6))], DR)
            cote("Fond", X1 + 0.12, yc - 0.5, yc + 0.5, 2.2, 3.0, DR)

    # bandeau de l'épicerie : trois traits lumineux qui font le tour, entre deux nez d'aluminium
    nez("Alu", 6.6, 6.8, 0.35)
    tour("Rose", 6.8, 7.15, 0.18)
    tour("Blanc", 7.15, 7.55, 0.2)
    tour("LED", 7.55, 7.9, 0.18)
    nez("Alu", 7.9, 8.1, 0.35)
    # bandeau d'enseigne sombre, puis panneau clair et couvertine
    tour("Cadre", 8.1, 11.9, 0.1)
    for x in (-9.6, 19.4):
        g.boite("Alu", x, x + 0.14, -0.3, -0.1, 8.1, 11.9, sans=("arriere", "bas", "haut"))
    tour("Corps", 11.9, HA, 0.1)
    nez("Alu", HA, HA + 0.15, 0.3)
    tour("LED", HA + 0.03, HA + 0.12, 0.32)
    # toit
    hz("Cadre", C[0], X1, 0, C[1], H)
    hz("Cadre", X0, X1, C[1], D, H)
    fr("Corps2", C[0] + R, X1, H, HA, 0.25, AR)
    cote("Corps2", X1 - 0.25, 0.25, D, H, HA, GA)
    cote("Corps2", X0 + 0.25, C[1] + R, D, H, HA, DR)
    fr("Corps2", X0, X1, H, HA, D - 0.25)
    for a, b in (((X0, X0 + 0.25), (C[1] + R, D)), ((X1 - 0.25, X1), (0, D)), ((X0, X1), (D - 0.25, D)), ((C[0] + R, X1), (0, 0.25))):
        hz("Alu", a[0], a[1], b[0], b[1], HA + 0.02)

    # ---------------- vitrine d'angle : rayons, frigos ----------------
    XV = -5.9                          # la vitrine s'arrête au pilier de la caisse
    g.arc("Vitre", C, R, Z0, Z1, ARC)
    fr("Vitre", C[0], XV, Z0, Z1)
    cote("Vitre", X0, C[1], YV, Z0, Z1, GA)
    for a in ARC[::2]:
        g.montant("Cadre", C, R, a, 0.07, 0.1, Z0, Z1)
    for x in (-12.0, -9.0):
        g.boite("Cadre", x - 0.07, x + 0.07, -0.1, 0.0, Z0, Z1, sans=("arriere", "bas", "haut"))
    for y in (8.0,):
        g.boite("Cadre", X0 - 0.1, X0, y - 0.07, y + 0.07, Z0, Z1, sans=("droite", "bas", "haut"))
    # pièce vue à travers la vitre
    YF = YV
    g.anneau("Interieur", C, 0.0, R - 0.02, Z0 + 0.02, ARC)
    hz("Interieur", X0 + 0.02, C[0], C[1], YF, Z0 + 0.02)
    hz("Interieur", C[0], XV, 0.02, YF, Z0 + 0.02)
    hz("Interieur", X0, XV, 0, YF, Z1, BS)
    fr("Interieur", X0, XV, Z0, Z1, YF)
    cote("Interieur", XV, 0, YF, Z0, Z1, GA)
    for ya, za, m in ((0.7, 3.6, "EcranRose"), (0.7, 1.6, "Ambre")):
        cote(m, XV - 0.04, ya, ya + 1.5, za, za + 1.7, GA)
    for y in (2.6, 5.6, 8.6):          # tubes du plafond
        hz("Blanc", -17.0 if y > 3 else -14.5, XV - 0.6, y - 0.16, y + 0.16, Z1 - 0.04, BS)

    def rangee(x0, x1, y, z, hmin, hmax, prof=0.5, mats=PRODUITS):
        """Produits serrés sur une étagère, vus de devant : face et dessus seulement."""
        # pénurie : chaque étagère a un grand trou, soit environ la moitié des produits
        x, vide = x0, (x1 - x0) * rnd.uniform(0.35, 0.55)
        trou = x0 + rnd.random() * (x1 - x0 - vide)
        while x < x1 - 0.3:
            l = rnd.uniform(0.32, 0.7)
            if not trou < x + l / 2 < trou + vide and rnd.random() < 0.88:
                h, m = rnd.uniform(hmin, hmax), rnd.choice(mats)
                g.boite(m, x, min(x + l - 0.06, x1), y, y + prof, z, z + h, sans=("arriere", "bas", "gauche", "droite"))
            x += l

    # frigos du fond : portes éclairées pleines de boissons
    for i in range(5):
        a = -19.0 + i * 2.6
        g.boite("Cadre", a, a + 2.6, YF - 0.9, YF, Z0, 6.1, sans=("arriere", "bas"))
        fr("Blanc", a + 0.16, a + 2.44, 0.9, 5.8, YF - 0.92)
        for z in (1.0, 2.2, 3.4, 4.6):
            rangee(a + 0.25, a + 2.4, YF - 1.05, z, 0.6, 0.85, 0.1)
            fr("Alu", a + 0.16, a + 2.44, z - 0.1, z, YF - 0.96)
    # deux gondoles parallèles à la rue, la plus basse devant
    for x0, x1, y, etag, dessus in ((-15.5, -7.0, 3.0, (0.7, 1.7), 2.7), (-17.5, -7.0, 6.4, (0.7, 1.75, 2.8), 3.85)):
        g.boite("Corps2", x0, x1, y + 0.5, y + 0.7, Z0, dessus, sans=("bas",))
        for z in etag:
            g.boite("Alu", x0, x1, y - 0.25, y + 0.5, z - 0.1, z, sans=("arriere", "bas"))
            rangee(x0 + 0.1, x1 - 0.1, y - 0.15, z, 0.45, 0.8)
        fr("Rose", x0, x1, dessus, dessus + 0.12, y + 0.48)

    # ---------------- étal de fruits et légumes, store rayé ----------------
    EX0, EX1 = -14.4, -6.6
    nb = 13
    for i in range(nb):
        a, b = EX0 + (EX1 - EX0) * i / nb, EX0 + (EX1 - EX0) * (i + 1) / nb
        m = "StoreRose" if i % 2 == 0 else "StoreBlanc"
        g.face(m, [(a, -0.3, 6.5), (b, -0.3, 6.5), (b, -3.1, 5.5), (a, -3.1, 5.5)], (0, -0.3, 1), double=True)
        g.face(m, [(a, -3.1, 5.5), (b, -3.1, 5.5), (b, -3.12, 5.1), ((a + b) / 2, -3.12, 4.95), (a, -3.12, 5.1)], AV, double=True)
    for x in (EX0 + 0.1, EX1 - 0.1):
        g.tube("Alu", (x, -0.1, 5.2), (x, -3.05, 5.45), 0.05, 4)
    cols, pas = 4, (EX1 - EX0 - 0.2) / 4
    fruits = (("ProduitA", "ProduitD", "ProduitC", "ProduitA"), ("ProduitC", "ProduitA", "ProduitD", "ProduitD"))
    for rang, (ya, yb, za, zb) in enumerate(((-2.9, -1.6, 1.15, 1.7), (-1.55, -0.25, 2.0, 2.55))):
        for k in range(cols):
            xa = EX0 + 0.1 + k * pas
            xb = xa + pas - 0.1
            # cageot incliné vers la rue
            g.face("Cageot", [(xa, ya, za), (xb, ya, za), (xb, yb, zb), (xa, yb, zb)], (0, -0.4, 1))
            for (pa, pb), n in ((((xa, ya, za), (xb, ya, za)), AV), (((xa, ya, za), (xa, yb, zb)), GA), (((xb, ya, za), (xb, yb, zb)), DR)):
                g.face("Cageot", [(pa[0], pa[1], pa[2] - 0.12), (pb[0], pb[1], pb[2] - 0.12), (pb[0], pb[1], pb[2] + 0.28), (pa[0], pa[1], pa[2] + 0.28)], n, double=True)
            m = fruits[rang][k]
            r = 0.2 if m != "ProduitD" else 0.24
            for i in range(4):
                for j in range(3):
                    if (rang, k) == (1, 2) or ((rang, k) == (0, 3) and i + j > 2):
                        continue           # un cageot vide, un autre presque fini
                    t = (j + 0.5) / 3
                    c = Vector((xa + (i + 0.5) * (xb - xa) / 4 + rnd.uniform(-0.05, 0.05), ya + t * (yb - ya), za + t * (zb - za) + r * 0.75))
                    b = g.bm[m]
                    A = angs(0.4, 0.4 + 2 * math.pi, 6)[:-1]
                    s, t2 = ([b.verts.new(c + Vector((k_ * r * math.cos(q), k_ * r * math.sin(q), dz * r))) for q in A] for k_, dz in ((1.12, 0.0), (0.72, 0.82)))
                    for q in range(6):
                        b.faces.new((s[q], s[(q + 1) % 6], t2[(q + 1) % 6], t2[q]))
                    b.faces.new(t2)
            g.boite("Ambre", (xa + xb) / 2 - 0.3, (xa + xb) / 2 + 0.3, ya - 0.06, ya - 0.02, za - 0.02, za + 0.3, sans=("arriere",))
    # meuble sous les cageots, en gradins, sur la roue d'un chariot
    g.boite("Cadre", EX0, EX1, -2.8, -0.2, 0.35, 1.0, sans=("arriere",))
    g.boite("Cadre", EX0, EX1, -1.5, -0.2, 1.0, 1.85, sans=("arriere", "bas"))
    for x in (EX0 + 0.5, EX1 - 0.7):
        g.boite("Alu", x, x + 0.2, -2.6, -2.4, 0, 0.35, sans=("bas", "haut"))
    for x in (-13.2, -10.5, -7.8):     # ampoules chaudes sous le store
        g.tube("Cadre", (x, -1.7, 6.0), (x, -1.7, 5.0), 0.025, 3)
        g.cylindre("Ambre", x, -1.7, 4.7, 5.0, 0.16, 6)

    # ---------------- caisse ouverte sur la rue ----------------
    KX0, KX1, KY = -5.4, 5.4, 4.0
    for x0, x1 in ((XV, KX0), (KX1, 6.0)):
        g.boite("Corps", x0, x1, -0.3, 0.2, 0, Z1, sans=("bas", "arriere", "haut"))
    hz("Interieur", KX0, KX1, 0, KY, 0.05)
    hz("Interieur", KX0, KX1, 0, KY, Z1, BS)
    cote("Interieur", KX0, 0, KY, 0, Z1, DR)
    cote("Interieur", KX1, 0, KY, 0, Z1, GA)
    fr("Cadre", KX0, KX1, 0, Z1, KY)
    hz("Blanc", KX0 + 0.8, KX1 - 0.8, 1.4, 1.75, Z1 - 0.04, BS)
    # rayon de derrière la caisse et écrans de menu
    for z in (2.0, 3.1):
        g.boite("Alu", KX0 + 0.3, KX1 - 0.3, KY - 0.7, KY, z - 0.1, z, sans=("arriere", "bas"))
        rangee(KX0 + 0.4, KX1 - 0.4, KY - 0.6, z, 0.45, 0.85)
    for i, m in enumerate(("Ambre", "EcranRose", "Ambre")):
        a = KX0 + 0.45 + i * 3.35
        g.boite("Fond", a - 0.1, a + 3.25, KY - 0.35, KY, 4.2, 6.3, sans=("arriere",))
        fr(m, a, a + 3.15, 4.3, 6.2, KY - 0.37)
        # pictos : bol fumant, onigiri, canettes
        y = KY - 0.39
        cx = a + 1.57
        if i == 0:
            g.face("Fond", [(cx + 0.85 * math.cos(t), y, 5.2 + 0.7 * math.sin(t)) for t in angs(math.pi, 2 * math.pi, 7)], AV)
            for dx in (-0.35, 0.0, 0.35):
                fr("Fond", cx + dx - 0.05, cx + dx + 0.05, 5.35, 5.9, y)
        elif i == 1:
            g.face("Interieur", [(cx - 0.8, y, 4.6), (cx + 0.8, y, 4.6), (cx + 0.9, y, 4.85), (cx + 0.2, y, 5.95), (cx - 0.2, y, 5.95), (cx - 0.9, y, 4.85)], AV)
            fr("Fond", cx - 0.35, cx + 0.35, 4.6, 5.1, y - 0.02)
        else:
            for dx in (-0.7, 0.0, 0.7):
                fr("Fond", cx + dx - 0.24, cx + dx + 0.24, 4.6, 5.75, y)
                fr("Ambre", cx + dx - 0.24, cx + dx + 0.24, 5.05, 5.35, y - 0.02)
    # banque arrondie (habille le Comptoir), liseré rose
    rb = 0.9
    bq = [(-5.05 + rb + rb * math.cos(a), -3.05 + rb + rb * math.sin(a)) for a in angs(math.pi, 1.5 * math.pi, 3)]
    bq += [(5.05 - rb + rb * math.cos(a), -3.05 + rb + rb * math.sin(a)) for a in angs(1.5 * math.pi, 2 * math.pi, 3)]
    bq += [(5.05, 0.1), (-5.05, 0.1)]

    def ceinture(mat, z0, z1, e):
        pts = [(x + e * (1 if x > 0 else -1), y + e * (1 if y > -1.5 else -1)) for x, y in bq]
        for (xa, ya), (xb, yb) in zip(pts, pts[1:] + pts[:1]):
            g.face(mat, [(xa, ya, z0), (xb, yb, z0), (xb, yb, z1), (xa, ya, z1)], (yb - ya, -(xb - xa), 0))
        return pts
    ceinture("Cadre", 0, 0.25, -0.12)
    ceinture("Corps", 0.25, 1.72, 0.0)
    ceinture("Rose", 1.72, 1.8, -0.02)
    haut = ceinture("Alu", 1.8, 2.05, 0.12)
    g.face("Cadre", [(x, y, 2.05) for x, y in haut], HT)
    fr("Cadre", -3.9, 3.9, 0.5, 1.5, -3.06)
    for i, m in enumerate(PRODUITS * 2):   # bonbons dans la façade de la banque
        fr(m, -3.7 + i * 0.95, -3.0 + i * 0.95, 0.7, 1.3, -3.08)
    # sur la banque : vitrine chaude, écran de caisse, plateau d'onigiris
    ZB = 2.05
    g.boite("Cadre", -4.6, -2.0, -1.9, -0.6, ZB, ZB + 0.2, sans=("bas",))
    g.boite("Vitre", -4.6, -2.0, -1.9, -0.6, ZB + 0.2, ZB + 1.2, sans=("bas", "haut"))
    g.boite("Cadre", -4.65, -1.95, -1.95, -0.55, ZB + 1.2, ZB + 1.3)
    hz("Ambre", -4.5, -2.1, -1.4, -1.1, ZB + 1.18, BS)
    hz("Ambre", -4.5, -2.1, -1.8, -0.7, ZB + 0.21)
    for i in range(5):
        g.boite("Cageot", -4.4 + i * 0.47, -4.1 + i * 0.47, -1.6, -0.9, ZB + 0.22, ZB + 0.5, sans=("bas",))
    g.boite("Cadre", 3.0, 4.3, -1.2, -1.1, ZB + 0.3, ZB + 1.15)
    fr("LED", 3.08, 4.22, ZB + 0.38, ZB + 1.07, -1.22)
    g.boite("Cadre", 3.55, 3.75, -1.1, -0.9, ZB, ZB + 0.5, sans=("bas",))
    g.boite("Alu", -1.2, 1.0, -2.2, -1.2, ZB, ZB + 0.08, sans=("bas",))
    for i in range(3):
        cx = -0.8 + i * 0.7
        tri_ = [(cx - 0.27, ZB + 0.08), (cx + 0.27, ZB + 0.08), (cx, ZB + 0.58)]
        for ya, n in ((-1.95, AV), (-1.5, AR)):
            g.face("StoreBlanc", [(x, ya, z) for x, z in tri_], n)
        g.face("StoreBlanc", [(tri_[0][0], -1.95, tri_[0][1]), (cx, -1.95, ZB + 0.58), (cx, -1.5, ZB + 0.58), (tri_[0][0], -1.5, tri_[0][1])], (-1, 0, 0.5))
        g.face("StoreBlanc", [(tri_[1][0], -1.95, tri_[1][1]), (cx, -1.95, ZB + 0.58), (cx, -1.5, ZB + 0.58), (tri_[1][0], -1.5, tri_[1][1])], (1, 0, 0.5))
        fr("Nori", cx - 0.11, cx + 0.11, ZB + 0.08, ZB + 0.3, -1.97)
    # robot vendeur : le seul élément abîmé. Il entretient la boutique, personne ne le répare.
    rx, ry = 1.0, 1.5

    def penche(debut, M):
        """Applique M aux sommets ajoutés depuis debut (nombre de sommets par matière)."""
        for k_, bm_ in g.bm.items():
            for v in list(bm_.verts)[debut[k_]:]:
                v.co = M @ v.co
    compte = lambda: {k_: len(bm_.verts) for k_, bm_ in g.bm.items()}
    g.cylindre("Corps", rx, ry, 0.05, 2.9, 0.75, 8)
    g.boite("Delave", rx - 0.55, rx + 0.55, ry - 0.8, ry - 0.6, 1.75, 2.75, sans=("arriere",))
    g.face("Delave", [(rx - 0.55, ry - 0.8, 1.75), (rx + 0.55, ry - 0.8, 1.75), (rx + 0.5, ry - 0.8, 1.3), (rx + 0.2, ry - 0.8, 1.55), (rx - 0.15, ry - 0.8, 1.25), (rx - 0.5, ry - 0.8, 1.5)], AV, double=True)
    for x0, x1, z0, z1 in ((-0.5, -0.1, 1.85, 2.15), (0.2, 0.5, 2.35, 2.6)):   # pièces recousues
        fr("Ruban", rx + x0, rx + x1, z0, z1, ry - 0.82)
    g.boite("Rouille", rx + 0.45, rx + 0.78, ry - 0.5, ry + 0.2, 2.2, 2.92)     # épaule écaillée
    # tête penchée : écran fissuré, œil droit mort, joue rouillée, ruban
    n1 = compte()
    g.boite("Corps", rx - 0.75, rx + 0.75, ry - 0.55, ry + 0.55, 3.1, 4.15)
    fr("Fond", rx - 0.62, rx + 0.62, 3.22, 4.0, ry - 0.56)
    fr("LED", rx - 0.4, rx - 0.16, 3.52, 3.86, ry - 0.58)
    fr("Cadre", rx + 0.14, rx + 0.42, 3.64, 3.7, ry - 0.58)
    for (xa, za), (xb, zb) in (((0.62, 3.98), (0.3, 3.8)), ((0.3, 3.8), (0.36, 3.55)), ((0.36, 3.55), (0.02, 3.42)), ((0.3, 3.8), (0.0, 3.92))):
        g.face("Interieur", [(rx + xa, ry - 0.59, za), (rx + xb, ry - 0.59, zb), (rx + xb, ry - 0.59, zb + 0.035), (rx + xa, ry - 0.59, za + 0.035)], AV)
    g.face("LED", [(rx - 0.3, ry - 0.58, 3.38), (rx + 0.02, ry - 0.58, 3.31), (rx + 0.02, ry - 0.58, 3.37), (rx - 0.3, ry - 0.58, 3.44)], AV)
    g.boite("Rouille", rx + 0.5, rx + 0.79, ry - 0.59, ry - 0.1, 3.06, 3.36)
    g.boite("Ruban", rx - 0.79, rx - 0.6, ry - 0.59, ry + 0.59, 3.62, 3.78)
    g.boite("Delave", rx - 0.78, rx + 0.78, ry - 0.58, ry + 0.58, 4.15, 4.42, sans=("bas",))
    g.boite("Delave", rx - 0.6, rx + 0.6, ry - 1.1, ry - 0.58, 4.15, 4.23)
    g.tube("Cadre", (rx + 0.55, ry + 0.2, 4.4), (rx + 0.75, ry + 0.2, 5.0), 0.035, 4)  # antenne tordue
    g.tube("Cadre", (rx + 0.75, ry + 0.2, 5.0), (rx + 1.1, ry + 0.2, 5.05), 0.035, 4)
    pv = Vector((rx, ry, 3.05))
    penche(n1, Matrix.Translation(pv) @ Matrix.Rotation(math.radians(11), 4, "Y") @ Matrix.Translation(-pv))
    # cou à nu : ressort sombre et câbles qui pendent
    g.cylindre("Cadre", rx, ry, 2.85, 3.2, 0.2, 6, haut=False)
    for m, pts in (("ProduitA", ((-0.3, -0.35, 3.15), (-0.5, -0.75, 2.85), (-0.42, -0.86, 2.3))), ("ProduitC", ((0.05, -0.4, 3.12), (0.18, -0.8, 2.9), (0.1, -0.88, 2.5)))):
        for q0, q1 in zip(pts, pts[1:]):
            g.tube(m, (rx + q0[0], ry + q0[1], q0[2]), (rx + q1[0], ry + q1[1], q1[2]), 0.04, 4)
    # bras gauche d'origine ; bras droit bricolé : tuyau, ruban, pince
    g.tube("Alu", (rx - 0.75, ry, 2.5), (rx - 1.15, ry - 0.7, 1.9), 0.12, 5)
    g.tube("Alu", (rx - 1.15, ry - 0.7, 1.9), (rx - 0.8, ry - 1.6, 2.15), 0.12, 5)
    g.tube("Rouille", (rx + 0.7, ry, 2.55), (rx + 1.45, ry - 0.3, 2.3), 0.09, 5)
    g.tube("Ruban", (rx + 1.3, ry - 0.24, 2.35), (rx + 1.55, ry - 0.42, 2.4), 0.15, 5)
    g.tube("Rouille", (rx + 1.45, ry - 0.3, 2.3), (rx + 1.6, ry - 1.2, 2.95), 0.09, 5)
    for dx in (-0.2, 0.2):
        g.tube("Alu", (rx + 1.6, ry - 1.2, 2.95), (rx + 1.6 + dx, ry - 1.4, 3.2), 0.05, 4)
        g.tube("Alu", (rx + 1.6 + dx, ry - 1.4, 3.2), (rx + 1.6 + dx * 0.4, ry - 1.55, 3.45), 0.05, 4)

    # marquise fine au-dessus de la caisse et de l'entrée
    ZA, ZH, MX0, MX1 = 6.2, 6.42, -6.2, 13.9
    contour = [(MX0, -0.2)] + [(MX0 + 1.2 + 1.2 * math.cos(a), -3.0 + 1.2 * math.sin(a)) for a in angs(math.pi, 1.5 * math.pi, 4)]
    contour += [(MX1 - 1.2 + 1.2 * math.cos(a), -3.0 + 1.2 * math.sin(a)) for a in angs(1.5 * math.pi, 2 * math.pi, 4)] + [(MX1, -0.2)]
    g.face("Corps", [(x, y, ZH) for x, y in contour], HT)
    g.face("Corps", [(x, y, ZA) for x, y in contour], BS)
    for (xa, ya), (xb, yb) in zip(contour, contour[1:]):
        nn = Vector((yb - ya, -(xb - xa), 0))
        g.face("Alu", [(xa, ya, ZA), (xb, yb, ZA), (xb, yb, ZH), (xa, ya, ZH)], nn)
        e = nn.normalized() * 0.02
        g.face("LED", [(xa + e.x, ya + e.y, ZA + 0.06), (xb + e.x, yb + e.y, ZA + 0.06), (xb + e.x, yb + e.y, ZA + 0.15), (xa + e.x, ya + e.y, ZA + 0.15)], nn)
    for x in (-3.0, 3.0, 10.0):
        hz("Blanc", x - 1.0, x + 1.0, -2.3, -2.0, ZA - 0.02, BS)

    # ---------------- entrée : portes automatiques ----------------
    PX0, PX1, PZ = 6.9, 13.1, 5.6
    fr("Corps", 6.0, PX0, 0, Z1, 0.0)
    fr("Corps", PX1, 13.9, 0, Z1, 0.0)
    fr("Corps", PX0, PX1, PZ, Z1, 0.0)
    g.boite("Cadre", PX0 - 0.4, PX1 + 0.4, -0.45, 0, PZ, PZ + 0.5, sans=("arriere",))
    for x0, x1 in ((PX0 - 0.4, PX0), (PX1, PX1 + 0.4)):
        g.boite("Cadre", x0, x1, -0.45, 0, 0, PZ, sans=("arriere", "bas", "haut"))
    fr("Rose", PX0 - 0.22, PX1 + 0.22, PZ + 0.2, PZ + 0.32, -0.47)
    for x in (PX0 - 0.22, PX1 + 0.1):
        fr("Rose", x, x + 0.12, 0.2, PZ + 0.2, -0.47)
    # allée en profondeur : rayons des deux côtés, frigos éclairés au fond
    YA = 8.0
    hz("Interieur", PX0, PX1, -0.2, YA, 0.05)
    hz("Interieur", PX0, PX1, 0, YA, PZ, BS)
    fr("Interieur", PX0, PX1, 0, PZ, YA)
    cote("Interieur", PX0, 0, YA, 0, PZ, DR)
    cote("Interieur", PX1, 0, YA, 0, PZ, GA)
    for x in (PX0 + 1.9, PX1 - 1.9):
        hz("Blanc", x - 0.12, x + 0.12, 0.6, YA - 0.6, PZ - 0.04, BS)
    for i in range(3):
        xa = PX0 + 0.3 + i * 1.87
        fr("Blanc", xa + 0.06, xa + 1.8, 0.5, 4.7, YA - 0.1)
        for z in (0.6, 1.7, 2.8, 3.8):
            fr("Cadre", xa + 0.06, xa + 1.8, z - 0.1, z, YA - 0.14)
            rangee(xa + 0.1, xa + 1.76, YA - 0.16, z, 0.5, 0.75, 0.05)
    for sx, x in ((1, PX0), (-1, PX1)):
        for z in (0.6, 1.7, 2.8):
            xe = x + sx * 1.0
            g.boite("Alu", min(x, xe), max(x, xe), 0.7, YA - 1.0, z - 0.1, z, sans=("arriere", "gauche" if sx > 0 else "droite"))
            y = 0.8
            while y < YA - 1.4:
                l, hh = rnd.uniform(0.4, 0.8), rnd.uniform(0.5, 0.85)
                x_ = (x + sx * 0.1, xe - sx * 0.08)
                if rnd.random() < 0.5:
                    g.boite(rnd.choice(PRODUITS), min(x_), max(x_), y, y + l - 0.07, z, z + hh, sans=("arriere", "bas", "gauche" if sx > 0 else "droite"))
                y += l
    fr("Vitre", PX0, PX1, 0.05, PZ, -0.2)
    xm = (PX0 + PX1) / 2
    for x in (PX0 + 0.08, xm - 0.1, xm + 0.1, PX1 - 0.08):
        g.boite("Alu", x - 0.07, x + 0.07, -0.3, -0.2, 0.05, PZ, sans=("arriere", "bas", "haut"))
    for x in (PX0 + 0.15, xm + 0.17):
        fr("LED", x, x + 2.75, 2.55, 2.68, -0.23)
    hz("Cadre", PX0, PX1, -2.6, -0.45, 0.04)
    hz("Rose", PX0 + 0.3, PX1 - 0.3, -2.45, -2.35, 0.06)

    # ---------------- distributeurs encastrés ----------------
    fr("Corps", 13.9, X1, 0, Z1, 0.0)
    for k, m in enumerate(("StoreRose", "Verre")):
        a = 14.35 + k * 2.75
        b = a + 2.55
        g.boite(m, a, b, -1.4, 0, 0.1, 5.4, sans=("arriere", "bas"))
        g.boite("Cadre", a + 0.1, b - 0.1, -1.3, 0, 0, 0.1, sans=("arriere", "bas", "haut"))
        fr("Blanc", a + 0.2, b - 0.2, 2.3, 4.6, -1.42)
        fr("Rose" if k else "LED", a + 0.2, b - 0.2, 4.75, 5.2, -1.42)
        for z in (2.4, 3.15, 3.9):
            for i in range(4):
                xx = a + 0.32 + i * 0.5
                g.boite(PRODUITS[(i + int(z * 2) + k) % 4], xx, xx + 0.34, -1.5, -1.42, z, z + 0.52, sans=("arriere", "bas"))
        fr("Fond", a + 0.3, b - 0.3, 0.6, 1.2, -1.42)
        fr("LED", b - 0.6, b - 0.3, 1.5, 1.95, -1.42)

    # ---------------- tourelle ronde : écran courbe, projecteur ----------------
    CP = angs(0, 2 * math.pi, 24)
    TR = 4.75
    g.arc("Cadre", C, TR, H, 13.4, CP)
    g.arc("EcranRose", C, TR + 0.12, 13.4, 17.0, CP)
    for a in CP[:-1:4]:
        g.montant("Cadre", C, TR + 0.12, a, 0.05, 0.06, 13.4, 17.0)
    for z0, z1, m in ((13.1, 13.4, "Alu"), (17.0, 17.3, "Alu")):
        g.arc(m, C, TR + 0.35, z0, z1, CP)
        g.anneau(m, C, TR, TR + 0.35, z1, CP)
        g.anneau(m, C, TR, TR + 0.35, z0, CP, haut=False)
        g.arc("LED", C, TR + 0.37, z0 + 0.1, z0 + 0.2, CP)
    g.anneau("Cadre", C, 0.0, TR + 0.1, 17.3, CP)
    CS = angs(0, 2 * math.pi, 12)
    g.arc("Alu", C, 2.2, 17.3, 17.9, CS)
    g.anneau("Fond", C, 0.0, 1.8, 17.9, CS)
    g.anneau("LED", C, 1.8, 2.2, 17.9, CS)

    def ruban(mat, pts, larg, a0, z0, r):
        """Trait plat (lettre de la police NÉON) enroulé sur la tourelle, centré sur l'angle a0."""
        P = lambda s, z: (C[0] + r * math.cos(a0 + s / r), C[1] + r * math.sin(a0 + s / r), z0 + z)
        for (xa, za), (xb, zb) in zip(pts, pts[1:]):
            d = Vector((xb - xa, zb - za))
            if d.length < 1e-6:
                continue
            u = d.normalized()
            n = Vector((-u.y, u.x)) * larg / 2
            u = u * larg * 0.35
            q = [(xa - u.x + n.x, za - u.y + n.y), (xa - u.x - n.x, za - u.y - n.y), (xb + u.x - n.x, zb + u.y - n.y), (xb + u.x + n.x, zb + u.y + n.y)]
            am = a0 + (xa + xb) / 2 / r
            g.face(mat, [P(s, z) for s, z in q], (math.cos(am), math.sin(am), 0))
    for a0 in (math.radians(276), math.radians(96)):
        groupes, _ = _E["tubes_ligne"]("OPEN 24H", 0.2, _E["F"]["SHEAR"])
        for _c, polys in groupes:
            for p in polys:
                ruban("Blanc", [(-x_, z_) for x_, z_ in p], 0.12, a0, 14.2, TR + 0.16)

    # ---------------- réserve en retrait et équipement du toit ----------------
    RX0, RX1, RY0, RZ = 3.0, 18.5, 8.0, 17.5
    rc, RA = (RX0 + 2, RY0 + 2), angs(math.pi, 1.5 * math.pi, 4)
    def reserve(mat, z0, z1, e=0.0):
        cote(mat, RX0 - e, RY0 + 2, D - 0.6, z0, z1, GA)
        g.arc(mat, rc, 2 + e, z0, z1, RA)
        fr(mat, RX0 + 2, RX1, z0, z1, RY0 - e)
    reserve("Corps", H, 13.4)
    reserve("Verre", 13.4, 15.9, -0.06)
    reserve("Corps", 15.9, RZ)
    cote("Corps", RX1, RY0, D - 0.6, H, RZ, DR)
    fr("Corps2", RX0, RX1, H, RZ, D - 0.6, AR)
    hz("Cadre", RX0 + 2, RX1, RY0, D - 0.6, RZ)
    hz("Cadre", RX0, RX0 + 2, RY0 + 2, D - 0.6, RZ)
    g.anneau("Cadre", rc, 0.0, 2.0, RZ, RA)
    reserve("Alu", RZ, RZ + 0.15, 0.15)
    reserve("LED", RZ + 0.03, RZ + 0.12, 0.17)
    for a, b in ((6.6, 8.1), (16.6, 18.1)):
        fr("Ambre", a, b, 13.4, 15.9, RY0 + 0.04)
    for x in (5.1, 6.6, 8.1, 16.6, 18.1):
        g.boite("Alu", x - 0.06, x + 0.06, RY0 - 0.1, RY0 + 0.06, 13.4, 15.9, sans=("arriere", "bas", "haut"))
    # écran plat de pub, tourné vers la rue
    g.boite("Cadre", 8.6, 16.2, RY0 - 1.0, RY0 - 0.5, 13.3, 17.2)
    fr("Ecran", 8.8, 16.0, 13.5, 17.0, RY0 - 1.02)
    for x in (9.6, 15.0):
        g.boite("Alu", x, x + 0.2, RY0 - 0.7, RY0, 13.0, 13.3)
    # climatiseurs, gaine, citerne, antenne
    for x in (-8.0, -4.4):
        g.boite("Corps2", x, x + 2.8, 9.0, 11.2, H, H + 2.0, sans=("bas",))
        fr("Fond", x + 0.2, x + 2.6, H + 0.3, H + 1.7, 8.98)
        for z in (0.55, 0.9, 1.25):
            fr("Alu", x + 0.2, x + 2.6, H + z, H + z + 0.1, 8.95)
        g.cylindre("Cadre", x + 1.4, 10.1, H + 2.0, H + 2.2, 0.85, 8)
    g.boite("Alu", -9.0, RX0, 12.4, 13.4, H + 0.3, H + 1.2, sans=("bas", "droite"))
    g.cylindre("Corps", -12.5, 15.0, H + 0.6, H + 4.0, 1.8, 10)
    g.cylindre("Alu", -12.5, 15.0, H + 2.1, H + 2.3, 1.86, 10)
    for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        g.tube("Alu", (-12.5 + dx, 15 + dy, H), (-12.5 + dx, 15 + dy, H + 0.6), 0.12, 4)
    g.tube("Alu", (16.8, 17.0, RZ), (16.8, 17.0, RZ + 7), 0.1, 5)
    for z, l in ((3.5, 1.4), (4.6, 1.0), (5.7, 0.7)):
        g.tube("Alu", (16.8 - l, 17.0, RZ + z), (16.8 + l, 17.0, RZ + z), 0.05, 4)
    g.cylindre("Rose", 16.8, 17.0, RZ + 7, RZ + 7.3, 0.18, 6)

    res = objets(g, "Epicerie_", coll)

    # ---------------- onigiri holographique (modèle à part, il tourne) ----------------
    h = G()
    ox, oy, oz = ANCRES["Ancre_Onigiri"]
    ox = -ox                           # avant miroir
    ct = []                            # triangle arrondi, centre au tiers
    for k, a in enumerate((90, 210, 330)):
        c = Vector((math.cos(math.radians(a)), math.sin(math.radians(a)))) * 1.75
        ct += [(c.x + 1.15 * math.cos(math.radians(b)), c.y + 1.15 * math.sin(math.radians(b))) for b in angs(a - 60, a + 60, 4)]
    P = lambda x, z, y, k=1.0: (ox + x * k, oy + y, oz + z * k)
    ep = 0.85
    for s in (-1, 1):
        h.face("Riz", [P(x, z, s * ep, 0.86) for x, z in ct], (0, s, 0))
    for (xa, za), (xb, zb) in zip(ct, ct[1:] + ct[:1]):
        n = Vector((xa + xb, 0, za + zb))
        h.face("Riz", [P(xa, za, -ep + 0.35), P(xb, zb, -ep + 0.35), P(xb, zb, ep - 0.35), P(xa, za, ep - 0.35)], n)
        for s in (-1, 1):
            h.face("Riz", [P(xa, za, s * (ep - 0.35)), P(xb, zb, s * (ep - 0.35)), P(xb, zb, s * ep, 0.86), P(xa, za, s * ep, 0.86)], n + Vector((0, s * 2, 0)))
    for (xa, za), (xb, zb) in zip(ct, ct[1:] + ct[:1]):
        h.tube("LED", P(xa, za, 0, 1.04), P(xb, zb, 0, 1.04), 0.08, 4)
    zb = min(z for _, z in ct)
    for s in (-1, 1):                  # feuille de nori, yeux et sourire des deux côtés
        y = s * (ep + 0.04)
        h.face("Nori", [P(-0.95, zb - 0.04, y), P(0.95, zb - 0.04, y), P(0.95, -0.75, y), P(-0.95, -0.75, y)], (0, s, 0))
        for dx in (-0.62, 0.62):
            h.face("Nori", [P(dx + 0.17 * math.cos(t), 0.35 + 0.27 * math.sin(t), y) for t in angs(0, 2 * math.pi, 8)[:-1]], (0, s, 0))
            h.face("Rose", [P(dx * 1.75 + 0.22 * math.cos(t), -0.12 + 0.13 * math.sin(t), y) for t in angs(0, 2 * math.pi, 6)[:-1]], (0, s, 0))
        h.face("Nori", [P(0.27 * math.cos(t), 0.05 + 0.2 * math.sin(t), y) for t in angs(math.pi, 2 * math.pi, 5)], (0, s, 0))
    h.face("Nori", [P(-0.95, zb - 0.04, -ep - 0.04), P(0.95, zb - 0.04, -ep - 0.04), P(0.95, zb - 0.04, ep + 0.04), P(-0.95, zb - 0.04, ep + 0.04)], BS)
    res += objets(h, "Onigiri_", coll)
    # anneau holographique autour, incliné
    an = G()
    for r0, r1, ang in ((3.75, 3.9, 14), (4.05, 4.12, -10)):
        M = Matrix.Translation((ox, oy, oz)) @ Matrix.Rotation(math.radians(ang), 4, "X")
        for a, b in zip(CP, CP[1:]):
            pts = [M @ Vector((r * math.cos(t), r * math.sin(t), 0)) for r, t in ((r0, a), (r1, a), (r1, b), (r0, b))]
            an.face("LED" if ang > 0 else "Rose", pts, HT, double=True)
    res += objets(an, "Anneau_", coll)

    total = 0
    for o in res:
        t = sum(len(p.vertices) - 2 for p in o.data.polygons)
        total += t
        print(f"{o.name:26s} {t}")
    print("total", total, "triangles,", len(res), "pièces")
    return res


# --- décor de rendu ------------------------------------------------------------------------------------
def decor_rendu():
    """Sol, enseignes existantes (posées sur les ancres), immeubles du kit, lumières de nuit. Rien de tout cela n'est exporté."""
    cr = collection("Epicerie_Rendu")
    sc = scene()
    for moteur in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            sc.render.engine = moteur
            break
        except TypeError:
            pass
    w = bpy.data.worlds.get("Epicerie_Nuit") or bpy.data.worlds.new("Epicerie_Nuit")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = _lin("1A0F3A")
    bg.inputs["Strength"].default_value = 0.7
    me = bpy.data.meshes.new("Epicerie_Sol")
    me.from_pydata([(-90, -90, 0), (90, -90, 0), (90, 90, 0), (-90, 90, 0)], [], [(0, 1, 2, 3)])
    ms = bpy.data.materials.get("Epicerie_Sol") or bpy.data.materials.new("Epicerie_Sol")
    ms.use_nodes = True
    b = next(n for n in ms.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = _lin("1C1D23")
    b.inputs["Roughness"].default_value = 0.22
    me.materials.append(ms)
    cr.objects.link(bpy.data.objects.new("Epicerie_Sol", me))
    # enseignes : lettres seules pour le nom (posées à plat sur le bandeau), caisson complet pour les katakana
    M = {"rose": materiau("Rose"), "cyan": materiau("LED"), "metal": materiau("Cadre")}
    groupes, _ = _E["tubes_ligne"]("24/7 RIFT-MART", 0.232, _E["F"]["SHEAR"])
    x, y, z = ANCRES["Ancre_EnseigneNom"]
    for o in _E["lettres"]("Apercu_Nom", groupes, 0.075, M["rose"], cr, 0)[0]:
        o.location = (x, y, z)
        if o.name.startswith("Apercu_Nom_Lettre_6"):   # le I de RIFT : NexusGresille en jeu, éteint ici
            o.data.materials[0] = materiau("EcranRose")
    _E["DECALE"]["Enseigne_Kana"] = 0.0
    for o in _E["enseigne_kana"](cr, M):
        o.location = ANCRES["Ancre_EnseigneKana"]
        if o.name.startswith("Enseigne_Kana_Support"):
            o.scale.x = -1             # équerres vers le mur, à gauche de l'enseigne
    _E["DECALE"]["Picto_Ramen"] = 0.0
    for o in _E["picto_ramen"](cr, {"rose": materiau("Rose"), "ambre": materiau("Ambre"), "metal": M["metal"]}):
        o.location, o.scale = ANCRES["Ancre_Picto"], (0.82, 0.82, 0.82)
    _F["voisins"](cr)
    for o in cr.objects:               # les voisins de la forge sont trop près de l'épicerie, plus large d'un côté
        if o.name.split("__")[0] in ("Angle_R6_RDC", "Angle_R6_Bandeau", "Angle_R6_Acrotere", "RDC_Vitrine_8", "Etage_Bandeau_8", "Acrotere_8"):
            o.location.y += 8
    for nom, typ, e, pos, rot, coul, taille in (
            ("Lune", "SUN", 1.4, (0, 0, 50), (0.7, 0.3, -0.6), "8FA8FF", 0),
            ("Rue", "AREA", 4500, (0, -45, 18), (1.25, 0, 0), "B8C6F0", 20),
            ("Vitrine", "AREA", 500, (-12.5, 4.5, 6.3), (0, 0, 0), "DCEBFF", 6),
            ("Caisse", "AREA", 160, (0, 1.6, 6.3), (0, 0, 0), "DCEBFF", 3),
            ("Etal", "POINT", 130, (-10.5, -2.6, 4.7), (0, 0, 0), "E8A05A", 0),
            ("Marquise", "AREA", 260, (4, -2.4, 6.1), (0, 0, 0), "DCEBFF", 5),
            ("Entree", "AREA", 220, (10, 4, 5.4), (0, 0, 0), "DCEBFF", 4),
            ("Enseigne", "AREA", 500, (4.9, -4, 9.5), (0.9, 0, 0), "FF4FD8", 14),
            ("Onigiri", "POINT", 700, (-16, -1.5, 19), (0, 0, 0), "9FC8FF", 0)):
        ld = bpy.data.lights.new("Epicerie_" + nom, typ)
        ld.energy, ld.color = e, _lin(coul)[:3]
        if typ == "AREA":
            ld.size = taille
        lo = bpy.data.objects.new("Epicerie_" + nom, ld)
        lo.location, lo.rotation_euler = (-pos[0], pos[1], pos[2]), rot
        cr.objects.link(lo)
    cam = bpy.data.objects.new("Epicerie_Cam", bpy.data.cameras.new("Epicerie_Cam"))
    cam.data.lens = 30
    cr.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
    if not getattr(sc, "compositing_node_group", None):
        _F["_halo"](sc)
    viser("trois_quarts")


VUES = {
    "trois_quarts": ((-38, -42, 10), (-2, 6, 9)), "face": ((0, -56, 6), (0, 8, 9.5)),
    "droite": ((42, -32, 8), (3, 6, 8.5)), "rue": ((-14, -26, 3.3), (-3, 0, 6)),
    "etal": ((-16, -13, 4), (-10, 0, 3.4)), "caisse": ((1, -13, 3.8), (0, 0, 3.6)), "robot": ((-0.8, -5.2, 3.9), (1.1, 1.5, 3.1)),
    "entree": ((13, -15, 3.6), (12, 0, 3.6)), "toit": ((-34, -26, 30), (-2, 8, 12)),
}


def montrer(cible=(1, 6, 9), direction=(0.62, -0.76, 0.2), distance=62):
    """Cadre la fenêtre Blender du développeur sur l'épicerie, en rendu, pour suivre le travail en direct."""
    scene()
    for w in bpy.context.window_manager.windows:
        for a in w.screen.areas:
            if a.type == "VIEW_3D":
                e = a.spaces.active
                e.shading.type = "RENDERED"
                e.overlay.show_overlays = False
                r = e.region_3d
                r.view_perspective = "PERSP"
                r.view_location = cible
                r.view_distance = distance
                r.view_rotation = Vector(direction).to_track_quat("Z", "Y")
                a.tag_redraw()


def viser(nom):
    pos, cible = (Vector((-v[0], v[1], v[2])) for v in VUES[nom])   # cotes d'avant miroir
    cam = scene().camera
    cam.location = pos
    cam.rotation_euler = (Vector(cible) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()


def rendre(suffixe="v1", seules=()):
    sc = scene()
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    for nom in seules or VUES:
        viser(nom)
        sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"epicerie_{nom}_{suffixe}.png")
        bpy.ops.render.render(write_still=True, scene=sc.name)
        print(sc.render.filepath)
    viser("trois_quarts")


# --- export (après validation des rendus) --------------------------------------------------------------
def exporter(suffixe="v1"):
    res = list(bpy.data.collections[COLL].objects)
    pieces = {}
    for o in res:
        pts = [o.matrix_world @ v.co for v in o.data.vertices]
        lo = [min(p[i] for p in pts) for i in range(3)]
        hi = [max(p[i] for p in pts) for i in range(3)]
        h, matiere, _ = MATIERES[o["matiere"]]
        pieces[o.name] = {"centre": [(a + b) / 2 for a, b in zip(lo, hi)], "taille": [b - a for a, b in zip(lo, hi)],
                          "triangles": sum(len(p.vertices) - 2 for p in o.data.polygons),
                          "couleur": h, "matiere": matiere, "transparence": TRANSPARENCES.get(o["matiere"], 0)}
    scene()
    for o in bpy.context.view_layer.objects:
        o.select_set(o in res)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, f"epicerie_{suffixe}.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, f"epicerie_{suffixe}.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": pieces, "ancres": ANCRES}, f, indent=1, ensure_ascii=False)
    print(chemin, os.path.getsize(chemin))
