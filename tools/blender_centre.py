# Centre d'entraînement du Nexus (T2c.31), modélisé dans Blender : grande façade au bout de la rue de la Fêlure
# et hall fermé derrière elle. Un labo de recherche cyberpunk : panneaux techniques, cuves, galerie d'observation ;
# le dojo n'est plus qu'une touche (disque de parquet au centre de l'arène, trois bannières).
#
# Dans le Blender ouvert, scène à part (« Centre d'entraînement ») :
#   exec(open(r"<worktree>\tools\blender_centre.py", encoding="utf-8").read()); res = construire(); decor_rendu()
# puis rendre() et, une fois les rendus validés, exporter().
#
# 1 unité = 1 stud, posé à l'échelle 1. Pivot : au sol, milieu de la façade (y = 0), qui regarde -Y (Roblox -Z).
# Hall : x -70..70, y 8..178, haut de 45. En entrant : 8 box de frappe à droite (+X), esquive à gauche (-X),
# arène au milieu, piste de dash au fond. Une MeshPart par matière et par partie (Facade_, Hall_, Toit_).
# Mannequins, lasers, écrans (SurfaceGui) et collisions sont posés dans Roblox, sur ANCRES.
import bpy, bmesh, math, json, os, random
from mathutils import Vector

OUTILS = globals().get("OUTILS_CENTRE", r"C:\Users\alice\Documents\Roblox\Riftborn-entrainement\tools")
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\centre-entrainement"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\entrainement\rendus"
SCENE, COLL = "Centre d'entraînement", "Centre"

# rôle : (couleur, matière Roblox, émission dans les rendus)
MATIERES = {
    "Beton": ("9AA0AC", "Concrete", 0), "Beton2": ("5C6478", "Concrete", 0), "Crepi": ("6A5F86", "Plaster", 0),
    "Sol": ("6E7078", "Concrete", 0), "Alu": ("758396", "Metal", 0), "Cadre": ("232838", "SmoothPlastic", 0),
    "Fond": ("14162A", "SmoothPlastic", 0), "Verre": ("1C3166", "Glass", 0),
    "Banniere": ("5B3FC0", "Fabric", 0),
    "LED": ("4EAECA", "Neon", 2.4), "Violet": ("7A4DFF", "Neon", 2.6), "Ambre": ("E8A05A", "Neon", 1.7),
    "Blanc": ("DCEBFF", "Neon", 1.8), "Vert": ("3FD98A", "Neon", 1.8),
    "Laque": ("8E2F2A", "SmoothPlastic", 0),
    "Sol2": ("41455A", "Concrete", 0), "Acier": ("98A2B4", "Metal", 0), "Acier2": ("4C566C", "DiamondPlate", 0), "Cuivre": ("B0703E", "Metal", 0), "Ecran": ("151033", "Neon", 0.8),
}
MATIERES.update(Parquet=("A86C3E", "WoodPlanks", 0), Labo=("C6CEDC", "SmoothPlastic", 0), Labo2=("39425F", "SmoothPlastic", 0), Dalle=("2A3044", "DiamondPlate", 0),
    Rose=("FF3FA8", "Neon", 2.2),
    Vitre=("9FDCFF", "Glass", .05), Cuve=("1FC8E0", "Glass", .9), CuveV=("8A3FFF", "Glass", 1.3), Holo=("49D0FF", "ForceField", 1.5))
MATIERES.update(Coeur=("B9F4FF", "Neon", 3), CoeurV=("D2B8FF", "Neon", 3))
ALPHA = {"Vitre": .1, "Cuve": .2, "CuveV": .22, "Holo": .4}   # matières transparentes
# matière -> (texture de tools/textures_centre.py, studs par carreau, métal) ; dans Studio : MaterialVariant « Centre_<texture> »
IMAGES = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\images\centre"
TEXTURES = {"Labo": ("Panneau", 12, .1), "Labo2": ("Panneau", 12, .3), "Dalle": ("Hexa", 5, .5), "Parquet": ("Parquet", 12, 0),
    "Beton": ("Beton", 10, 0), "Beton2": ("Banche", 12, 0), "Sol": ("SolPoli", 20, 0), "Sol2": ("SolPoli", 20, 0), "Crepi": ("Enduit", 8, 0),
    "Acier": ("Acier", 5, .7), "Alu": ("Acier", 5, .6), "Cuivre": ("Acier", 5, .75), "Acier2": ("Hexa", 5, .6),
    "Banniere": ("Soie", 4, 0),
    }
_T = {"__name__": "ecrans"}
exec(open(os.path.join(OUTILS, "ecrans_centre.py"), encoding="utf-8").read(), _T)
TUILES = _T["TUILES"]
exec(open(os.path.join(OUTILS, "logo_centre.py"), encoding="utf-8").read(), _L := {"__name__": "logo"}); LOGO = _L["LOGO"]
ECRANS = []                                                 # x, y, z, largeur, hauteur, sens (0 = vers la rue, 90 = +X), penché, tuile ; posés en SurfaceGui dans Roblox
CY, RA = 91, 31                                             # arène : centre, rayon
CERCLES, CEX, RC = (37, 73, 109, 145), -48, 16              # esquive : centres y, x, rayon
BOX, BOX_P, BOX_X = [21.75 + 17.5 * i for i in range(8)], 17.5, 41   # box de frappe : centres y, largeur, entrée
DX0, DX1, DY0, DY1, ARCHES = -34, 58, 155, 174, [-26 + 15 * i for i in range(6)]   # piste de dash
ANCRES = {  # x, y, z (Blender)
    "Ancre_Ecran": (0, -1.7, 45), "Ancre_Records": (0, 176.2, 26), "Ancre_Arene": (0, CY, 1.2), "Ancre_Borne": (29, 27, 0),
    **{f"Ancre_Box{i+1}": (62, y, 0.4) for i, y in enumerate(BOX)},
    **{f"Ancre_Esquive{i+1}": (CEX, y, 0.3) for i, y in enumerate(CERCLES)},
    **{f"Ancre_Laser{i+1}": (x, (DY0 + DY1) / 2, 0) for i, x in enumerate(ARCHES)},
}
_F = {"__name__": "forge"}
exec(open(os.path.join(OUTILS, "blender_forge_usine.py"), encoding="utf-8").read(), _F)
_F["MATIERES"] = MATIERES
_E = {"__name__": "enseignes"}
exec(open(os.path.join(OUTILS, "blender_enseignes.py"), encoding="utf-8").read(), _E)
G, angs, _lin = _F["G"], _F["angs"], _F["_lin"]
AV, GA, DR, AR, HT, BS = (0, -1, 0), (-1, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1), (0, 0, -1)
PI = math.pi
X, Y0, Y1, H = 70, 8, 178, 45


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
    m = bpy.data.materials.get("Centre_" + nom) or bpy.data.materials.new("Centre_" + nom)
    m.use_nodes = True
    m.diffuse_color = _lin(h)
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    if nom in ALPHA:
        m.surface_render_method = "BLENDED"; s = nt.nodes.new("ShaderNodeBsdfPrincipled")
        for k, v in (("Base Color", _lin(h)), ("Emission Color", _lin(h)), ("Emission Strength", force), ("Alpha", ALPHA[nom]), ("Roughness", .1)): s.inputs[k].default_value = v
    elif kind == "Neon":
        s = nt.nodes.new("ShaderNodeEmission")
        s.inputs["Color"].default_value = _lin(h)
        s.inputs["Strength"].default_value = force
    else:
        s = nt.nodes.new("ShaderNodeBsdfPrincipled")
        s.inputs["Base Color"].default_value = _lin(h)
        s.inputs["Roughness"].default_value = {"Glass": 0.1, "Metal": 0.32, "DiamondPlate": 0.45}.get(kind, 0.75)
        s.inputs["Metallic"].default_value = 0.6 if kind in ("Metal", "DiamondPlate") else 0.0
        if nom == "Laque": s.inputs["Roughness"].default_value = .22
        if nom in TEXTURES:                                  # projection par boîte en studs, comme les matières de Roblox
            tex, studs, metal = TEXTURES[nom]; s.inputs["Metallic"].default_value = metal
            tc = nt.nodes.new("ShaderNodeTexCoord"); mp = nt.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (1 / studs,) * 3
            nt.links.new(tc.outputs["Object"], mp.inputs["Vector"]); im = {}
            for k in "crh":
                t = im[k] = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(IMAGES, f"{tex}_{k}.png"), check_existing=True); t.image.reload()
                t.image.colorspace_settings.name = "sRGB" if k == "c" else "Non-Color"; t.projection = "BOX"; t.projection_blend = .05; nt.links.new(mp.outputs[0], t.inputs[0])
            mix = nt.nodes.new("ShaderNodeMixRGB"); mix.blend_type = "MULTIPLY"; mix.inputs[0].default_value = 1; mix.inputs[1].default_value = tuple(min(1, 1.35 * v) for v in _lin(h)[:3]) + (1,)
            nt.links.new(im["c"].outputs[0], mix.inputs[2]); nt.links.new(mix.outputs[0], s.inputs["Base Color"]); nt.links.new(im["r"].outputs[0], s.inputs["Roughness"])
            bp = nt.nodes.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = .5; bp.inputs["Distance"].default_value = .06; nt.links.new(im["h"].outputs[0], bp.inputs["Height"]); nt.links.new(bp.outputs[0], s.inputs["Normal"])
    nt.links.new(s.outputs[0], out.inputs["Surface"])
    return m


def objets(g, prefixe, coll):
    res = []
    for nom, bm in g.bm.items():
        if bm.faces:
            me = bpy.data.meshes.new(prefixe + nom)
            bm.to_mesh(me)
            me.materials.append(materiau(nom))
            o = bpy.data.objects.new(prefixe + nom, me)
            o["matiere"] = nom
            coll.objects.link(o)
            res.append(o)
        bm.free()
    return res


class T(G):
    """G, avec les raccourcis de face."""
    def fr(s, m, x0, x1, z0, z1, y=0.0, n=AV): s.face(m, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], n)
    def co2(s, m, x0, x1, y, z0, z1): s.face(m, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], AV, True)   # vitre vue des deux côtés
    def co(s, m, x, y0, y1, z0, z1, n): s.face(m, [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], n)
    def hz(s, m, x0, x1, y0, y1, z, n=HT): s.face(m, [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], n)
    def b(s, m, x0, x1, y0, y1, z0, z1, sans=()):
        s.boite(m, x0, x1, y0, y1, z0, z1, sans)


def repere(x, y, z, sens=0, penche=0):
    """Repère d'un panneau : P(a, b, e) = a vers la droite de celui qui regarde, b vers le haut, e vers lui."""
    t, k = math.radians(sens), math.radians(penche); n0 = Vector((math.sin(t), -math.cos(t), 0)); u = Vector((math.cos(t), math.sin(t), 0)); hz = Vector(HT)
    n = n0 * math.cos(k) - hz * math.sin(k); h = hz * math.cos(k) + n0 * math.sin(k); c = Vector((x, y, z))
    return (lambda a, b, e: c + u * a + h * b + n * e), u, h, n


def logo(g, P, k, roles, pas=.04, relief=0):
    """Le logo du centre à plat sur un repère P, à l'échelle k ; roles : Blanc, Violet, Fond -> matière. Le poing peut ressortir."""
    o = P(0, 0, 0); u, v, n = P(1, 0, 0) - o, P(0, 1, 0) - o, P(0, 0, 1) - o
    for m, p, e in LOGO:
        h = pas * e + (relief if e == 4 else 0); g.face(roles[m], [P(a * k, b * k, h) for a, b in p], n)
        if relief and e == 4:
            cx, cy = (sum(q[i] for q in p) / len(p) for i in (0, 1))
            for (a, b), (c, d) in zip(p, p[1:] + p[:1]): g.face("Cadre", [P(a * k, b * k, h), P(c * k, d * k, h), P(c * k, d * k, 0), P(a * k, b * k, 0)], u * ((a + c) / 2 - cx) + v * ((b + d) / 2 - cy))


def cadre(g, x, y, z, l, h, sens, tuile, penche=0, led="LED", ep=.7):
    """Un écran : boîtier à coins coupés, dalle en retrait, voyant dessous. L'image est posée à part (ECRANS)."""
    P, u, v, n = repere(x, y, z, sens, penche); b = min(.45, .09 * h); k = min(.9, .16 * h)
    F = lambda L, H_, c: [(-L + c, -H_), (L - c, -H_), (L, -H_ + c), (L, H_ - c), (L - c, H_), (-L + c, H_), (-L, H_ - c), (-L, -H_ + c)]
    A, B = F(l / 2 + b, h / 2 + b, k), F(l / 2, h / 2, .01)
    for i in range(8):
        j = (i + 1) % 8; m = (Vector(A[i]) + Vector(A[j])) / 2; d = u * m.x / (l / 2) ** 2 + v * m.y / (h / 2) ** 2
        g.face("Cadre", [P(*A[i], -ep), P(*A[j], -ep), P(*A[j], .12), P(*A[i], .12)], d); g.face("Cadre", [P(*B[i], .12), P(*B[j], .12), P(*A[j], .12), P(*A[i], .12)], n)
    g.face("Ecran", [P(a, c, 0) for a, c in ((-l / 2, -h / 2), (l / 2, -h / 2), (l / 2, h / 2), (-l / 2, h / 2))], n)
    w = .18 * l; q = -h / 2 - b / 2; g.face(led, [P(a, c, .15) for a, c in ((-w, q - .07), (w, q - .07), (w, q + .07), (-w, q + .07))], n)
    c = P(0, 0, .06); ECRANS.append([round(t, 3) for t in c] + [l, h, sens, penche, tuile])


def facade():
    """Un bloc d'entraînement blindé : portail hexagonal, logo dans un anneau d'acier au-dessus, contreforts d'acier sur les ailes."""
    g = T(); V = Vector
    def prisme(m, pts, y0, y1, bord=None):                   # polygone convexe (x, z) épais, face vers la rue
        g.face(m, [(x, y0, z) for x, z in pts], AV); cx, cz = (sum(p[i] for p in pts) / len(pts) for i in (0, 1))
        for (a, b), (c, d) in zip(pts, pts[1:] + pts[:1]): g.face(bord or m, [(a, y0, b), (c, y0, d), (c, y1, d), (a, y1, b)], ((a + c) / 2 - cx, 0, (b + d) / 2 - cz))
    def profil(m, pts, x0, x1):                              # profil (y, z) tiré en largeur
        cy, cz = (sum(p[i] for p in pts) / len(pts) for i in (0, 1))
        for x, n in ((x0, GA), (x1, DR)): g.face(m, [(x, y, z) for y, z in pts], n)
        for (a, b), (c, d) in zip(pts, pts[1:] + pts[:1]): g.face(m, [(x0, a, b), (x1, a, b), (x1, c, d), (x0, c, d)], (0, (a + c) / 2 - cy, (b + d) / 2 - cz))
    # ---- portail : ouverture hexagonale de 44 x 26 dans un cadre clair, tunnel blindé
    I = [(-22, 0), (-22, 20), (-16, 26), (16, 26), (22, 20), (22, 0)]; O = [(-30, 0), (-30, 24), (-21, 33), (21, 33), (30, 24), (30, 0)]
    L = lambda t: [(a + (c - a) * t, b + (d - b) * t) for (a, b), (c, d) in zip(I, O)]
    def bande(m, t0, t1, y):
        A, B = L(t0), L(t1)
        for i in range(5): g.face(m, [(A[i][0], y, A[i][1]), (A[i + 1][0], y, A[i + 1][1]), (B[i + 1][0], y, B[i + 1][1]), (B[i][0], y, B[i][1])], AV)
    def chant(m, A, y0, y1, s):
        for (a, b), (c, d) in zip(A, A[1:]): g.face(m, [(a, y0, b), (c, y0, d), (c, y1, d), (a, y1, b)], (s * (a + c) / 2, 0, s * ((b + d) / 2 - 12)))
    bande("Cadre", 0, .3, -6); bande("Labo", .3, 1, -6.5); chant("Labo", L(.3), -6.5, -6, -1); chant("Acier2", I, -6, 8, -1); chant("Labo2", O, -6.5, 0, 1); bande("Violet", .12, .19, -6.05)
    for s in (-1, 1):
        for z in (8, 16): g.b("Cadre", *sorted((s * 24.4, s * 30.03)), -6.54, -6.4, z, z + .2, sans=("arriere",))
        for x in (7, ): g.b("Cadre", s * x - .1, s * x + .1, -6.54, -6.4, 28.1, 33.03, sans=("arriere",))
        g.face("Beton2", [(s * 22, 8.03, 20), (s * 22, 8.03, 26), (s * 16, 8.03, 26)], AR)
        # vantail blindé, rentré dans le mur : dents d'acier et trait de lumière
        g.b("Acier", *sorted((s * 19.6, s * 22)), 2.6, 5.4, 0, 20.5, sans=("bas",)); g.b("Cadre", *sorted((s * 19.3, s * 19.6)), 3, 5, .6, 19.6)
        g.b("Violet", *sorted((s * 19.2, s * 19.32)), 3.8, 4.2, 1, 19.2)
        for z in (3, 8, 13): g.b("Ambre", *sorted((s * 20, s * 21.6)), 2.5, 2.6, z, z + .5, sans=("arriere",))
        for y in (-3.4, .6): g.b("Blanc", *sorted((s * 21.85, s * 22)), y, y + .5, 2, 19)
    for y in (-3.4, .6, 6.6): g.hz("Blanc", -14, 14, y, y + .5, 25.95, BS)
    # ---- corps central : bandeau du nom, puis le logo
    prisme("Beton2", [(-31, 26), (31, 26), (31, 60), (24, 67), (-24, 67), (-31, 60)], 0, 8, "Cadre")
    for s in (-1, 1): g.fr("Beton2", *sorted((s * 29, s * 31)), 0, 26, 0)
    prisme("Cadre", [(-27, 34), (27, 34), (29.5, 36.5), (29.5, 41.5), (27, 44), (-27, 44), (-29.5, 41.5), (-29.5, 36.5)], -4, 0)
    for z in (34.5, 43.1): g.b("Violet", -26, 26, -4.12, -4, z, z + .35, sans=("arriere",))
    Z = 55; A = angs(0, 2 * PI, 32); Q = lambda r, t, y: (r * math.cos(t), y, Z + r * math.sin(t))
    def couronne(m, r0, r1, y, pas=1):
        for a, b in list(zip(A, A[1:]))[::pas]: g.face(m, [Q(r0, a, y), Q(r0, b, y), Q(r1, b, y), Q(r1, a, y)], AV)
    def jante(m, r, y0, y1, s=1):
        for a, b in zip(A, A[1:]): t = (a + b) / 2; g.face(m, [Q(r, a, y0), Q(r, b, y0), Q(r, b, y1), Q(r, a, y1)], (s * math.cos(t), 0, s * math.sin(t)))
    g.face("Ecran", [Q(7.9, t, -.8) for t in A[:-1]], AV); couronne("Violet", 7.9, 8.4, -1.6); couronne("Acier", 8.4, 9.9, -2); jante("Acier2", 9.9, -2, 0); jante("Cadre", 7.9, -1.6, -.8, -1)
    logo(g, repere(0, -.86, Z)[0], .067, {"Blanc": "Blanc", "Violet": "Violet", "Fond": "Ecran"}, .06, .3)
    for k in range(4):                                       # griffes qui tiennent l'anneau
        t = PI / 4 + k * PI / 2; d, w = V((math.cos(t), 0, math.sin(t))), V((-math.sin(t), 0, math.cos(t))); c = V((0, 0, Z)); R = [c + d * a + w * e for a, e in ((8.9, -1), (8.9, 1), (11.6, 2), (11.6, -2))]
        g.face("Acier2", [v + V((0, -2.7, 0)) for v in R], AV)
        for a, b in zip(R, R[1:] + R[:1]): g.face("Acier2", [a + V((0, -2.7, 0)), b + V((0, -2.7, 0)), b, a], (a + b) / 2 - (R[0] + R[2]) / 2)
    for s in (-1, 1):                                        # plaques de part et d'autre
        for z0, z1 in ((46, 52.2), (52.7, 59)): prisme("Labo2", [(s * 14, z0), (s * 29, z0), (s * 29, z1), (s * 14, z1)], -.7, 0)
        g.b("LED", *sorted((s * 14, s * 29)), -.5, 0, 52.35, 52.55, sans=("arriere",))
    g.b("Alu", -24.5, 24.5, -.8, 2, 66.4, 67.3)
    # ---- ailes : contreforts d'acier, panneaux inclinés au sol, brise-soleil éclairé entre eux
    CO = (31.6, 40.6, 49.6, 58.6, 67.6)
    for s in (-1, 1):
        g.fr("Beton2", *sorted((s * 31, s * 70)), 0, 57, 0)
        for x in CO: profil("Acier", [(-5.4, 0), (-5.4, 5), (-3, 15), (-3, 49), (-.6, 58.5), (0, 58.5), (0, 0)], s * x - .9, s * x + .9); g.b("Violet", s * x - .12, s * x + .12, -3.08, -3, 17, 47, sans=("arriere",))
        for i, c in enumerate((36.1, 45.1, 54.1, 63.1)):
            x0, x1 = sorted((s * (c - 3.6), s * (c + 3.6)))
            g.b("Cadre", x0, x1, -3.9, 0, 0, 1.4, sans=("bas", "arriere")); g.face("Labo", [(x0, -3.6, 1.4), (x1, -3.6, 1.4), (x1, -3.6, 8), (x0, -3.6, 8)], AV); g.face("Labo", [(x0, -3.6, 8), (x1, -3.6, 8), (x1, -1, 13), (x0, -1, 13)], (0, -1, .5)); g.hz("Cadre", x0, x1, -1, 0, 13)
            g.b("LED", x0, x1, -3.72, -3.6, 7.7, 7.95, sans=("arriere",))
            if i == 0:                                       # enseigne verticale encastrée
                g.b("Cadre", x0 + .5, x1 - .5, -2, 0, 16, 48, sans=("arriere",)); g.fr("Ecran", x0 + 1, x1 - 1, 16.5, 47.5, -2.05)
                for z in (16.5, 47.2): g.b("Violet", x0 + 1, x1 - 1, -2.15, -2, z, z + .3, sans=("arriere",))
            else:
                g.fr("Fond", x0, x1, 15, 49, -.06); g.fr("LED" if i % 2 else "Violet", (x0 + x1) / 2 - .3, (x0 + x1) / 2 + .3, 15.6, 48.4, -.12)
                for k in range(11): z = 15.5 + 3.05 * k; g.face("Alu", [(x0, -2.1, z), (x1, -2.1, z), (x1, -.3, z + 1.7), (x0, -.3, z + 1.7)], (0, -1, .9), True)
            g.b("Labo2", x0, x1, -1.4, 0, 50, 56, sans=("arriere",))
        g.b("Alu", *sorted((s * 31, s * 70)), -.6, 2, 57, 57.8)
        # dessus, côtés et dos
        g.hz("Cadre", *sorted((s * 31, s * 70)), 0, 8, 57); g.fr("Cadre", *sorted((s * 31, s * 70)), H, 57, 8, AR); g.co("Beton2", s * 70, 0, 8, 0, 57, (s, 0, 0))
        g.b("Acier2", *sorted((s * 36, s * 46)), 2.5, 7, 57, 61, sans=("bas",)); g.fr("Fond", *sorted((s * 37, s * 45)), 57.8, 60.2, 2.45)
        g.b("Acier2", *sorted((s * 9, s * 19)), 3, 7.5, 67, 70, sans=("bas",))
    g.face("Cadre", [(-31, 8, H), (31, 8, H), (31, 8, 60), (24, 8, 67), (-24, 8, 67), (-31, 8, 60)], AR)
    for x, h in ((40, 74), (43, 69)): g.tube("Alu", (x, 4.5, 61), (x, 4.5, h), .22, 5); g.cylindre("Violet", x, 4.5, h, h + .7, .36, 6)
    for s in (-1, 1): g.hz("Violet", *sorted((s * 17, s * 17.4)), -38, -6.5, .04)   # lignes au sol vers le portail
    return g


def hall():
    g = T()
    # ---- sol et murs
    g.hz("Sol", -X, X, 0, Y1, 0)
    g.hz("Dalle", -9, 9, 10, 55, .06)
    for k in range(5):                                       # chevrons lumineux vers l'arène
        for e in (-1, 1): g.face("Violet", [(0, 17 + 8 * k, .09), (0, 16.4 + 8 * k, .09), (e * 2.4, 14.6 + 8 * k, .09), (e * 2.4, 15.2 + 8 * k, .09)], HT)
    for x in (-9, 8.7): g.hz("Violet", x, x + .3, 10, 55, .08)
    for s in (-1, 1):
        n = (-s, 0, 0); x = s * X
        g.co("Labo", x, Y0, Y1, 0, 11, n); g.co("Labo2" if s < 0 else "Beton2", x, Y0, Y1, 11, 33, n)
        g.co("Verre", x, Y0, Y1, 33, 39, n); g.co("Cadre", x, Y0, Y1, 39, H, n)
        a, b = sorted((x, x - s * .5))
        g.b("Alu", a, b, Y0, Y1, 10.8, 11.4); g.b("Alu", a, b, Y0, Y1, 32.6, 33); 
        g.co("LED", x - s * .52, Y0, Y1, 32.7, 32.9, n)
        for i in range(11):                                  # poteaux
            y = 9 + i * 16.7; p, q = sorted((x, x - s * 1.6)); g.b("Beton", p, q, y, y + 1.6, 0, 41, sans=("bas", "haut"))
    g.fr("Labo", -X, X, 0, 11, Y1); g.fr("Beton2", -X, X, 11, H, Y1)
    for i in range(9): g.b("Beton", -65 + i * 16 , -63.4 + i * 16, Y1 - 1.4, Y1, 0, 41, sans=("arriere", "bas", "haut"))
    for a, b in ((-X, -22), (22, X)): g.fr("Beton2", a, b, 0, H, Y0, AR); g.fr("Labo", a, b, 0, 11, Y0 + .05, AR)
    g.fr("Beton2", -22, 22, 26, H, Y0, AR)
    g.b("Violet", -22.4, 22.4, Y0, Y0 + .25, 26, 26.4, sans=("avant",))
    # ---- records, au fond
    cadre(g, 0, Y1 - 2, 26, 54, 19, 0, "Records", led="Violet", ep=1.3)
    # ---- arène centrale : plancher de bois, anneau, trois gradins au fond
    A = angs(0, 2 * PI, 40)
    g.arc("Beton", (0, CY), RA, 0, .8, A); g.arc("Violet", (0, CY), RA + .05, .8, 1.05, A); g.arc("Beton", (0, CY), RA, 1.05, 1.2, A)
    g.anneau("Beton", (0, CY), RA - 2.4, RA, 1.2, A); g.anneau("Dalle", (0, CY), 14, RA - 2.4, 1.2, A); g.anneau("Parquet", (0, CY), 0, 14, 1.2, A); g.anneau("LED", (0, CY), 13.9, 14.15, 1.23, A)
    g.anneau("Violet", (0, CY), RA - 2.6, RA - 2.2, 1.24, A); g.anneau("Blanc", (0, CY), 7.8, 8.05, 1.24, angs(0, 2 * PI, 28))
    logo(g, lambda a, b, e: Vector((a, CY + b, 1.24 + e)), .07, {"Blanc": "Cadre", "Violet": "Violet", "Fond": "Parquet"}, .03)   # marqué au sol
    AG = angs(math.radians(48), math.radians(132), 14)
    for k in range(3):
        r0, h = RA + 4.5 + 3.4 * k, 1.6 * (k + 1)
        for a, b in zip(AG, AG[1:]):
            m = (a + b) / 2; P = lambda r, t, z: (r * math.cos(t), CY + r * math.sin(t), z)
            g.face("Beton", [P(r0, a, h - 1.6), P(r0, b, h - 1.6), P(r0, b, h), P(r0, a, h)], (-math.cos(m), -math.sin(m), 0))
        g.anneau("Labo2", (0, CY), r0, r0 + 3.4, h, AG); g.anneau("Violet", (0, CY), r0, r0 + .2, h + .03, AG)
    g.arc("Beton2", (0, CY), RA + 14.7, 0, 4.8, AG)
    for t in (AG[0], AG[-1]):
        d = (math.sin(t), -math.cos(t), 0) if t < PI / 2 else (-math.sin(t), math.cos(t), 0)
        for k in range(3):
            q = [(r * math.cos(t), CY + r * math.sin(t), z) for r, z in ((RA + 4.5 + 3.4 * k, 0), (RA + 7.9 + 3.4 * k, 0), (RA + 7.9 + 3.4 * k, 1.6 * (k + 1)), (RA + 4.5 + 3.4 * k, 1.6 * (k + 1)))]
            g.face("Beton2", q, d)
    # ---- huit box de frappe à droite : dalle, cloisons de verre, enseigne d'écran
    for i in range(len(BOX) + 1):
        y = 13 + BOX_P * i
        g.b("Acier2", BOX_X, 68.4, y - .25, y + .25, 0, 1.2, sans=("bas",)); g.b("Acier2", BOX_X, 68.4, y - .25, y + .25, 5.2, 5.8)
        g.co2("Vitre", BOX_X + .4, 68.4, y, 1.2, 5.2)
        g.b("Acier2", BOX_X - .6, BOX_X + .4, y - .5, y + .5, 0, 9, sans=("bas",)); g.b("LED", BOX_X - .7, BOX_X + .5, y - .6, y + .6, 7.6, 8.2)
    for y in BOX:
        g.b("Dalle", BOX_X + 1, 68.4, y - 8.2, y + 8.2, 0, .3, sans=("bas",))
        g.hz("LED", BOX_X + 1, BOX_X + 1.3, y - 7.8, y + 7.8, .32)
        g.cylindre("Alu", 62, y, .3, .6, 2, 12)
        cadre(g, 68.1, y, 15.3, 9.2, 4.4, -90, "Box", 8, ep=1)
    # ---- quatre cercles d'esquive à gauche
    for y in CERCLES:
        c = (CEX, y); A = angs(0, 2 * PI, 32)
        g.anneau("Dalle", c, 0, RC, .1, A); g.anneau("Rose", c, RC - .4, RC, .14, A); g.anneau("Rose", c, 6, 6.2, .14, angs(0, 2 * PI, 20))
        g.anneau("Alu", c, 0, 2, .16, angs(0, 2 * PI, 12))
    # ---- piste de dash, au fond : rails, six arches (lasers posés dans Roblox)
    g.hz("Dalle", DX0, DX1, DY0, DY1, .1)
    for y in (DY0 - .6, DY1): g.b("Cadre", DX0, DX1, y, y + .6, 0, 1.6, sans=("bas",)); g.b("Vert", DX0, DX1, y + .1, y + .5, 1.6, 1.8, sans=("bas",))
    for x in ARCHES:
        for y in (DY0 - 1, DY1 - .4): g.b("Alu", x - .7, x + .7, y, y + 1.4, 0, 9, sans=("bas",)); g.b("Vert", x - .75, x + .75, y + .5, y + .9, 2.4, 8.4)
        g.b("Alu", x - .7, x + .7, DY0 - 1, DY1 + 1, 9, 10)
    # ---- accueil : comptoir de la borne, bancs
    g.b("Labo", 24, 34, 25.6, 28.4, 0, 3.2, sans=("bas",)); g.b("Acier2", 23.6, 34.4, 25.2, 28.8, 3.2, 3.6); g.fr("LED", 24.2, 33.8, .5, .8, 25.55)
    g.b("Cadre", 26, 32, 27.2, 27.7, 3.6, 7.6); g.fr("Ecran", 26.3, 31.7, 3.9, 7.3, 27.15)
    for y in (16, 24): g.b("Labo", -32, -20, y, y + 2.4, 1.4, 1.8); [g.b("Alu", x, x + .6, y + .3, y + 2.1, 0, 1.4, sans=("bas", "haut")) for x in (-31, -21.6)]
    # ---- bannières pendues entre les poteaux
    for s in (1,):
        for i in range(5):
            if i % 2: continue
            y = 17.8 + i * 33.4 + 8; m = "Banniere"
            x = s * (X - 2.2)
            g.face(m, [(x, y - 3.5, 13 if s < 0 else 19), (x, y, 11.5 if s < 0 else 17.8), (x, y + 3.5, 13 if s < 0 else 19), (x, y + 3.5, 31), (x, y - 3.5, 31)], (-s, 0, 0), True)
            g.b("Acier2", x - .2, x + .2, y - 4, y + 4, 31, 31.5)
    return g


def toit():
    g = T()
    g.hz("Cadre", -X, X, Y0, Y1, H, BS); g.hz("Beton2", -X, X, Y0, Y1, H + 1.5)
    for s in (-1, 1): g.co("Beton2", s * X * 1.0005, Y0, Y1, 0, H + 1.5, (s, 0, 0))
    g.fr("Beton2", -X, X, 0, H + 1.5, Y1 + .05, AR)
    for i in range(8):                                       # fermes treillis, rampe lumineuse dessous
        y = 19 + 21 * i
        g.b("Alu", -X, X, y - .5, y + .5, H - 1, H - .2, sans=("haut",)); g.b("Alu", -X, X, y - .5, y + .5, H - 6, H - 5.3)
        for k in range(14):
            a = -X + 10 * k; z = (H - 5.3, H - 1) if k % 2 else (H - 1, H - 5.3)
            g.tube("Alu", (a, y, z[0]), (a + 10, y, z[1]), .22, 4)
        for a, b in ((-58, -14), (14, 58)): g.b("Blanc", a, b, y - .3, y + .3, H - 6.3, H - 6, sans=("haut",))
    for x in (-34, 34): g.tube("Beton", (x, Y0, H - 9), (x, Y1, H - 9), 1.5, 8)   # gaines
    # couronne au-dessus de l'arène
    A = angs(0, 2 * PI, 36)
    for r, z, m in ((27, 34, "Violet"),):
        g.arc("Cadre", (0, CY), r, z, z + 1, A); g.anneau(m, (0, CY), r - 1, r, z, A, False); g.anneau("Cadre", (0, CY), r - 1, r, z + 1, A)
        for a, b in zip(A, A[1:]):
            P = lambda t, h: ((r - 1) * math.cos(t), CY + (r - 1) * math.sin(t), h); t = (a + b) / 2
            g.face("Cadre", [P(a, z), P(b, z), P(b, z + 1), P(a, z + 1)], (-math.cos(t), -math.sin(t), 0))
    for k in range(4):
        t = PI / 4 + k * PI / 2; g.tube("Alu", (26.5 * math.cos(t), CY + 26.5 * math.sin(t), 35), (26.5 * math.cos(t), CY + 26.5 * math.sin(t), H - 1), .1, 4)
    return g


def labo():
    """L'habillage du labo : galerie d'observation, cuves, serveurs, scanner, écrans pendus."""
    g = T(); rnd = random.Random(7); V = Vector
    def cuve(x, y, r, z0, z1, m, n=12):                      # cylindre de verre plein de liquide, entre deux bagues d'acier
        g.cylindre("Acier2", x, y, 0, z0, r + .5, n); g.cylindre("LED" if m == "Cuve" else "Violet", x, y, z0 - .5, z0 - .25, r + .56, n, False)
        g.cylindre(m, x, y, z0, z1, r, n, False); g.anneau("Blanc", (x, y), 0, r * .8, z0 + .03, angs(0, 2 * PI, n)); g.anneau("Cadre", (x, y), 0, r + .4, z1, angs(0, 2 * PI, n), False)
        g.cylindre("Acier2", x, y, z1, z1 + 1.1, r + .4, n); g.cylindre("LED" if m == "Cuve" else "Violet", x, y, z1 + .3, z1 + .5, r + .46, n, False)
    def coeur(x, y, r, z0, z1, m, tours):                    # énergie de faille contenue : deux émetteurs, un fuseau de lumière, une double spirale
        nv = "CoeurV" if m == "CuveV" else "Coeur"; h = z1 - z0; A = angs(0, 2 * PI, 8)
        def tour(mm, prof):
            for (ra, za), (rb, zb) in zip(prof, prof[1:]):
                for a, b in zip(A, A[1:]): t = (a + b) / 2; g.face(mm, [(x + q * math.cos(w), y + q * math.sin(w), z) for q, w, z in ((ra, a, za), (ra, b, za), (rb, b, zb), (rb, a, zb))], (math.cos(t), math.sin(t), (ra - rb) / max(.01, abs(zb - za))))
        e = .5 * r
        tour("Acier", [(.72 * r, z0), (.62 * r, z0 + .35 * e), (.26 * r, z0 + e), (.1 * r, z0 + 1.3 * e)]); tour("Acier", [(.1 * r, z1 - 1.3 * e), (.26 * r, z1 - e), (.62 * r, z1 - .35 * e), (.72 * r, z1)])
        n = 12; tour(nv, [((.05 + .13 * math.sin(PI * k / n) ** .7) * r, z0 + 1.25 * e + (h - 2.5 * e) * k / n) for k in range(n + 1)])
        N = int(tours * 12)
        for f in (0, PI):
            S = [(x + q * math.cos(w), y + q * math.sin(w), z0 + e + (h - 2 * e) * k / N) for k in range(N + 1) for q, w in (((.24 + .34 * math.sin(PI * k / N)) * r, f + 2 * PI * tours * k / N),)]
            for p, q in zip(S, S[1:]): g.tube("Violet" if m == "CuveV" else "LED", p, q, .045 * r + .02, 3)
    MUR = ("Impact", "Faille", "Reflexe", "Cardio"); HAUT = ("Corps", "Radar", "Spectre", "Suivi")
    BAIES = [18.15 + 16.7 * i for i in range(10)]
    # ---- mur gauche, en bas : cuves à spécimens et baies de serveurs, une travée sur deux
    for i, yc in enumerate(BAIES[1:9], 1):
        if i % 2:
            for k, dy in enumerate((-3.7, 3.7)):
                m = "CuveV" if (i // 2 + k) % 2 else "Cuve"; x, y = -66.6, yc + dy; cuve(x, y, 2.1, 1.4, 10.2, m)
                coeur(x, y, 2.1, 1.45, 10.2, m, 1.5)
                g.tube("Cadre", (x - .8, y, 11.2), (x - .8, y, 13), .5, 6)
            g.b("Labo", -69.6, -67.6, yc - .9, yc + .9, 0, 7, sans=("bas", "gauche")); cadre(g, -67.4, yc, 5.2, 1.4, 2.2, 90, "Console", ep=.2)
        else:
            for k in range(3):
                a = yc - 6 + 4.05 * k; g.b("Cadre", -69.8, -66.9, a, a + 3.8, 0, 9.6, sans=("bas", "gauche"))
                for z in range(8):
                    g.co("Acier2", -66.86, a + .3, a + 3.5, .7 + 1.1 * z, 1.45 + 1.1 * z, DR)
                    for q in range(rnd.randint(1, 3)): g.co(rnd.choice(("LED", "LED", "Violet", "Rose", "Vert")), -66.82, a + .5 + .75 * q, a + .9 + .75 * q, .95 + 1.1 * z, 1.15 + 1.1 * z, DR)
    # ---- galerie d'observation vitrée, suspendue au mur gauche sur 150 studs
    GX, z0, z1 = -62.5, 13.8, 24.4
    g.b("Labo", -70, GX, 10, 160, 13, z0, sans=("gauche",)); g.b("Labo", -70, GX, 10, 160, z1, z1 + 1, sans=("gauche",)); g.co("Labo", -69.9, 10, 160, z0, z1, DR)
    for z in (13.3, 24.8): g.co("LED", GX + .04, 10, 160, z, z + .22, DR)
    g.hz("Rose", GX - .8, GX - .5, 10, 160, 12.96, BS); g.hz("Blanc", -67, -66.3, 10, 160, z1 - .05, BS)
    g.co("Vitre", GX, 10, 160, z0, z1, DR)
    for y in (10, 160): g.face("Labo2", [(-70, y, z0), (GX, y, z0), (GX, y, z1), (-70, y, z1)], AV, True)
    for i in range(19): y = 10 + 150 * i / 18; g.b("Acier", GX - .15, GX + .2, y - .15, y + .15, z0, z1, sans=("bas", "haut"))
    g.b("Acier", GX - .1, GX + .15, 10, 160, 16.6, 16.8)
    for i, yc in enumerate(BAIES[:9]):
        m = ("LED", "Violet", "Rose")[i % 3]
        if i % 3 == 2: g.b("Labo2", -70, GX - .2, yc + 8, yc + 8.4, z0, z1, sans=("bas", "haut"))
        cadre(g, -69.3, yc, 20.4, 11, 4.98, 90, MUR[(i + 1) % 4], led=m, ep=.5)
        g.b("Labo", -65.4, -63.8, yc - 4.5, yc + 4.5, 16.2, 16.5); g.b("Cadre", -65, -64.2, yc - 4.2, yc + 4.2, z0, 16.2, sans=("bas", "haut"))
    for i in range(10): y = 9.8 + 16.7 * i; g.face("Acier2", [(-68, y, 9), (GX + .6, y, 13), (-68, y, 13)], AV, True) if y < 160 else None   # consoles
    for i, yc in enumerate(BAIES[:9]):                       # au-dessus : écrans de mesure et grilles
        if i % 2 == 0: cadre(g, -69, yc, 29.6, 11, 4.98, 90, MUR[(i // 2 + 2) % 4], led="Violet", ep=.9)
        else: [g.b("Acier2", -70, -69.5, yc - 5, yc + 5, 26.6 + .9 * k, 27.1 + .9 * k, sans=("gauche",)) for k in range(6)]
    # ---- mur droit : panneaux clairs et sombres en alternance, fentes de lumière, conduits
    for i, yc in enumerate(BAIES):
        g.co("Labo" if i % 2 else "Labo2", X - .06, yc - 7, yc + 7, 18.4, 32.6, GA)
        for dy in (-6.2, 6): g.co("LED", X - .1, yc + dy, yc + dy + .22, 19.4, 31.6, GA)
        if i % 2: cadre(g, X - .9, yc, 25.5, 6.8, 7.77, -90, HAUT[i // 2 % 4], led=("LED", "Violet")[i // 2 % 2], ep=.8)
        for dy in (-4.5, 0, 4.5): g.co("LED", X - .08, yc + dy - .15, yc + dy + .15, 1.6, 9.4, GA)
    # ---- au fond : deux colonnes de faille contenue, du sol au plafond
    for s in (-1, 1):
        x, y = s * 64, 171.5; cuve(x, y, 3, 2.4, 34, "CuveV", 14)
        for z in (10, 18, 26): g.cylindre("Acier2", x, y, z, z + 1, 3.35, 14); g.anneau("Cadre", (x, y), 3, 3.35, z, angs(0, 2 * PI, 14), False); g.cylindre("Violet", x, y, z + .4, z + .6, 3.42, 14, False)
        coeur(x, y, 3, 2.45, 34, "CuveV", 4)
        for d in (-1.6, 1.6): g.tube("Acier2", (x + d, y + 1, 35), (x + d, y + 1, H), .6, 6)
    # ---- scanner corporel, angle avant gauche : anneau, table, corps en hologramme
    c = V((-54, 17, 5.6)); A = angs(0, 2 * PI, 20)
    for x0, x1, r0, r1, m in ((-1.6, 1.6, 4.9, 4.9, "Labo"), (-1.1, 1.1, 3.4, 3.4, "Cadre"), (-.15, .15, 3.34, 3.34, "LED"), (-.25, .25, 4.95, 4.95, "Violet")):
        for a, b in zip(A, A[1:]): w = V((0, math.cos((a + b) / 2), math.sin((a + b) / 2))); Q = lambda x, t, r: c + V((x, r * math.cos(t), r * math.sin(t))); g.face(m, [Q(x0, a, r0), Q(x0, b, r0), Q(x1, b, r1), Q(x1, a, r1)], w if r0 > 4 else -w)
    for e in (-1, 1):
        for a, b in zip(A, A[1:]): Q = lambda x, t, r: c + V((x, r * math.cos(t), r * math.sin(t))); g.face("Labo", [Q(e * 1.6, a, 4.9), Q(e * 1.6, b, 4.9), Q(e * 1.1, b, 3.4), Q(e * 1.1, a, 3.4)], (e, 0, 0))
    g.b("Acier2", -57, -51, 14, 20, 0, 1.2, sans=("bas",)); g.b("Labo", -61, -47, 15.7, 18.3, 3.4, 4); g.b("LED", -61, -47, 15.65, 18.35, 3.6, 3.75); g.b("Cadre", -60, -58.6, 16.3, 17.7, 0, 3.4, sans=("bas", "haut")); g.b("Cadre", -49.4, -48, 16.3, 17.7, 0, 3.4, sans=("bas", "haut"))
    for a, b, d in ((-54.6, -52.6, 1), (-52.5, -50.5, .95), (-55.8, -54.7, .5)): g.b("Holo", a, b, 17 - d, 17 + d, 4.2, 5.1)
    # ---- deux logos en hologramme (posés dans Roblox) sur leur socle, de part et d'autre de l'entrée
    for x in (-25.5, 25.5):
        g.cylindre("Acier2", x, 13, 0, 1.2, 2.8, 10); g.cylindre("LED", x, 13, .6, .8, 2.86, 10, False); g.anneau("LED", (x, 13), 1.9, 2.2, 1.24, angs(0, 2 * PI, 14));
        for z in (3.4, 6.2, 9.2): g.anneau("LED", (x, 13), 3, 3.1, z, angs(0, 2 * PI, 14)); g.anneau("LED", (x, 13), 3, 3.1, z, angs(0, 2 * PI, 14), False)
    # ---- cube d'écrans au-dessus de l'arène
    g.b("Cadre", -6.4, 6.4, CY - 6.4, CY + 6.4, 24, 32.4)
    for a in (0, 90, 180, 270): t = math.radians(a); cadre(g, 8.2 * math.sin(t), CY - 8.2 * math.cos(t), 28, 14, 6.42, a, "Cube", 12, "Violet", 1)
    g.arc("Violet", (0, CY), 9.3, 32.6, 33, angs(PI / 8, 2 * PI + PI / 8, 8)); g.anneau("Cadre", (0, CY), 0, 9.3, 32.6, angs(PI / 8, 2 * PI + PI / 8, 8), False); g.anneau("Cadre", (0, CY), 0, 9.3, 33, angs(PI / 8, 2 * PI + PI / 8, 8))
    g.anneau("Blanc", (0, CY), 3, 5, 23.95, angs(0, 2 * PI, 20), False)
    for x in (-6, 6): g.tube("Alu", (x, CY, 32.4), (x, CY, H - 1), .2, 4)
    # ---- ce qui pend du plafond : faisceaux de câbles vers les murs
    for k in range(10):
        t = 2 * PI * k / 10 + .31; c_, d = math.cos(t), math.sin(t); R = min(64 / max(abs(c_), .01), 74)
        for o, rr in ((0, .2), (.8, .12)):
            Q = [(c_ * (26 + (R - 26) * u) - d * o, CY + d * (26 + (R - 26) * u) + c_ * o, 35.5 + 2 * u - (9 + 3 * o) * u * (1 - u)) for u in (0, .2, .4, .6, .8, 1)]
            for p, q in zip(Q, Q[1:]): g.tube("Cadre", p, q, rr, 4)
    # ---- coin échauffement : sacs de frappe bardés de capteurs
    for x in (31, 39): g.b("Acier2", x - .3, x + .3, 9, 21, 12, 12.6); g.b("Acier2", x - .3, x + .3, 20.4, 21, 0, 12, sans=("bas",)); g.b("Acier2", x - .3, x + .3, 9, 9.6, 0, 12, sans=("bas",))
    g.b("Acier2", 31, 39, 14.7, 15.3, 12, 12.6)
    for x in (33, 37): g.tube("Alu", (x, 15, 12), (x, 15, 8.6), .08, 4); g.cylindre("Cadre", x, 15, 2.6, 8.6, 1.15, 10); [g.cylindre("LED", x, 15, z, z + .2, 1.2, 10, False) for z in (3.6, 5.5, 7.4)]
    # ---- distributeurs de boissons, à gauche de l'entrée
    for i, m in enumerate(("LED", "Violet", "Rose")):
        x = -44 + 4.4 * i; y = 8.3
        g.b("Labo2", x, x + 4, y, y + 2.8, 0, 8.4, sans=("bas", "avant")); cadre(g, x + 1.6, y + 2.95, 5.2, 2.6, 4.2, 180, "Boissons", led=m, ep=.1); g.fr(m, x + .3, x + 3.7, 7.6, 8.1, y + 2.84, AR); g.fr("Fond", x + .5, x + 3.5, .8, 1.9, y + 2.84, AR); g.fr(m, x + 3.1, x + 3.6, 4.6, 6, y + 2.84, AR)
    # ---- sol : couronne sombre autour de l'arène, joints, une ligne de couleur par zone
    g.anneau("Acier2", (0, CY), RA, RA + 4.2, .03, angs(0, 2 * PI, 40)); g.anneau("Violet", (0, CY), RA + 4.2, RA + 4.4, .05, angs(0, 2 * PI, 40))
    for y in range(22, 158, 17): g.hz("Sol2", -36, 45, y, y + .14, .015)
    for x in (-34, -17, 17, 34): g.hz("Sol2", x, x + .14, 10, 157, .015)
    def ligne(m, *pts):
        for (a, b), (c_, d) in zip(pts, pts[1:]):
            if a == c_: g.hz(m, a - .15, a + .15, min(b, d) - .15, max(b, d) + .15, .055)
            else: g.hz(m, min(a, c_) - .15, max(a, c_) + .15, b - .15, b + .15, .055)
    ligne("LED", (11, 12), (11, 36), (38.5, 36), (38.5, 152)); ligne("Rose", (-11, 12), (-11, 20), (-38, 20), (-38, 24))
    return g


def cyber():
    """La couche machine : capsules de recharge, acier, câbles et turbines."""
    g = T(); V = Vector
    def tronc(m, c, z0, z1, b0, b1, dec=(0, 0)):             # bloc évasé : dessous b0 (l, p), dessus b1, décalé de dec
        q = lambda b, z, d: [V((c[0] + d[0] + sx * b[0] / 2, c[1] + d[1] + sy * b[1] / 2, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        a, b = q(b0, z0, (0, 0)), q(b1, z1, dec); mid = sum(a + b, V()) / 8
        for f in (a, b, *[[a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]] for k in range(4)]): g.face(m, f, sum(f, V()) / 4 - mid)
    # ---- box : rail d'acier, socle lumineux et câble par mannequin
    g.b("Acier", 67.2, 68.2, 13, 153, 11.5, 12.1)
    for c in BOX:
        g.anneau("LED", (62, c), 2.1, 2.35, .36, angs(0, 2 * PI, 14)); g.tube("Cadre", (68, c - 2, 9), (63.6, c - 1.2, .5), .14, 4)
    # ---- cercles d'esquive : plaque d'acier, crans, quatre bornes émettrices
    for y0 in CERCLES:
        c = (CEX, y0); g.anneau("Acier2", c, 2, 4.6, .13, angs(0, 2 * PI, 16)); g.anneau("Rose", c, 4.6, 4.8, .15, angs(0, 2 * PI, 16))
        for k in range(4):
            t = PI / 4 + k * PI / 2; x, y = c[0] + (RC + 2) * math.cos(t), c[1] + (RC + 2) * math.sin(t); tronc("Acier2", (x, y), 0, 2.6, (1.7, 1.7), (1.1, 1.1)); g.b("Rose", x - .57, x + .57, y - .57, y + .57, 2.6, 2.9, sans=("bas",))
    # ---- arène : vingt mâchoires d'acier avec projecteur
    for k in range(20):
        t = 2 * PI * (k + .5) / 20; n = V((math.cos(t), math.sin(t), 0)); u = V((-n.y, n.x, 0)); o = V((0, CY, 0))
        P = lambda a, b, z: o + n * a + u * b + V((0, 0, z))
        g.face("Acier2", [P(RA - 1.8, -1.5, 1.5), P(RA - 1.8, 1.5, 1.5), P(RA + 0.6, 2, 1.5), P(RA + 0.6, -2, 1.5)], HT); g.face("Acier2", [P(RA + 0.6, -2, 1.5), P(RA + 0.6, 2, 1.5), P(RA + 1.4, 2.3, 0), P(RA + 1.4, -2.3, 0)], n); g.face("Acier2", [P(RA - 1.8, -1.5, 1.2), P(RA - 1.8, 1.5, 1.2), P(RA - 1.8, 1.5, 1.5), P(RA - 1.8, -1.5, 1.5)], -n)
        for e in (-1, 1): g.face("Acier2", [P(RA - 1.8, e * 1.5, 1.2), P(RA - 1.8, e * 1.5, 1.5), P(RA + 0.6, e * 2, 1.5), P(RA + 1.4, e * 2.3, 0), P(RA + 0.0, e * 1.9, 0)], u * e)
        g.face("LED" if k % 2 else "Violet", [P(RA - 1.2, -.7, 1.53), P(RA - 1.2, .7, 1.53), P(RA - 0.7, .7, 1.53), P(RA - 0.7, -.7, 1.53)], HT)
    # ---- poteaux gainés d'acier, trait de lumière ; câbles et tuyaux de cuivre le long des murs
    for s in (-1, 1):
        for i in range(11):
            y = 9.8 + i * 16.7; x = s * (X - .9); tronc("Acier2", (x, y), 0, 12.6, (2.6, 2.8), (2.2, 2.2)); g.b("Violet" if i % 2 else "LED", *sorted((s * (X - 2.35), s * (X - 2.1))), y - .14, y + .14, 2, 11.6)
            tronc("Acier", (x, y), 12.6, 13.2, (2.7, 2.7), (2.7, 2.7)); tronc("Acier", (x, y), 40, 41.4, (2.4, 2.4), (3.6, 3.6))
        for z, rr, m in ((35.4, .5, "Cuivre"), (36.8, .35, "Acier"), (37.7, .25, "Cadre")): g.tube(m, (s * (X - 2.4), Y0, z), (s * (X - 2.4), Y1, z), rr, 6)
        for i in range(10):                                  # faisceaux de câbles qui pendent entre les fermes
            y0, y1 = 9.8 + 16.7 * i, 26.5 + 16.7 * i; Q = [(s * (X - 3.2), y0 + (y1 - y0) * u, 39.5 - 9 * u * (1 - u)) for u in (0, .25, .5, .75, 1)]
            for p, q in zip(Q, Q[1:]): g.tube("Cadre", p, q, .16, 3)
    # ---- trois capsules où se rechargent les mannequins, mur d'entrée à droite
    avant = {m: len(b.verts) for m, b in g.bm.items()}
    for k in range(3):
        x, y = 49 + 6.6 * k, 9.8; g.b("Acier2", x - 2.9, x + 2.9, 8, 12.2, 0, .9, sans=("bas",)); g.b("Acier2", x - 2.9, x + 2.9, 8, 12.2, 9.4, 11, sans=()); g.fr("Violet", x - 2.4, x + 2.4, .9, 9.4, 8.12, AR); g.b("LED", x - 2.95, x + 2.95, 12.2, 12.3, 9.9, 10.3)
        for e in (-1, 1): g.b("Acier", *sorted((x + e * 2.3, x + e * 2.9)), 8, 11.6, .9, 9.4); g.tube("Cadre", (x + e * 1.2, 9, 11), (x + e * 1.6, 8.6, 20), .3, 5)
        for (a, b, z0, z1), m in (((-1, 1, 3.9, 5.9), "Acier"), ((-2, -1.05, 3.9, 5.9), "Cadre"), ((1.05, 2, 3.9, 5.9), "Cadre"), ((-1, -.05, 1.9, 3.8), "Cadre"), ((.05, 1, 1.9, 3.8), "Cadre"), ((-.6, .6, 6, 7.1), "Acier")): g.b(m, x + a, x + b, y - .5, y + .5, z0, z1)
        g.b("LED", x - .45, x + .45, y + .5, y + .6, 6.5, 6.75); g.b("LED", x - .3, x + .3, y + .5, y + .6, 4.8, 5.3)
    for m, b in g.bm.items():                                # accrochées en hauteur : visibles par-dessus la barrière du premier box
        b.verts.ensure_lookup_table()
        for v in b.verts[avant.get(m, 0):]: v.co.z += 5.2
    for k in range(4): g.b("Acier", 45.4 + 6.6 * k, 46 + 6.6 * k, 8, 11.4, 3.6, 5.2)
    # ---- murs d'entrée blindés : plaques d'acier boulonnées, joints lumineux
    for s in (-1, 1):
        for i in range(4):
            a, b = sorted((s * (23.5 + 11 * i), s * (34 + 11 * i)))
            for j, (z0, z1) in enumerate(((12, 21.6), (22.2, 32.4))):
                g.b("Acier2" if (i + j) % 2 else "Acier", a, b, 8, 8.35, z0, z1, sans=("avant",))
                for x in (a + .7, b - .7):
                    for z in (z0 + .7, z1 - .7): g.b("Cadre", x - .22, x + .22, 8.35, 8.5, z - .22, z + .22, sans=("avant",))
        a, b = sorted((s * 23.5, s * 67.5)); g.b("Violet", a, b, 8, 8.25, 21.75, 22.05, sans=("avant",))
    # ---- turbines d'aération au plafond
    for x, y in ((-46, 50), (46, 50), (-46, 134), (46, 134)):
        A = angs(0, 2 * PI, 18); g.arc("Acier2", (x, y), 6, 36.6, 38.6, A); g.anneau("Acier", (x, y), 5.5, 6, 36.6, A, False); g.anneau("Ambre", (x, y), 5.2, 5.5, 36.7, A, False); g.cylindre("Cadre", x, y, 36.8, 38.4, 1, 8); g.hz("Cadre", x - 1, x + 1, y - 1, y + 1, 36.75, BS)
        for k in range(6):
            t = 2 * PI * k / 6; g.face("Acier", [(x + rr * math.cos(t + d), y + rr * math.sin(t + d), z) for rr, d, z in ((.9, 0, 37.2), (5.1, 0, 37.2), (5.1, .5, 38.2), (.9, .8, 38.2))], BS, True)
    return g


def construire():
    coll = collection(COLL)
    res = []; ECRANS.clear()
    for nom, f in (("Facade_", facade), ("Hall_", hall), ("Toit_", toit), ("Labo_", labo), ("Cyber_", cyber)):
        r = objets(f(), nom, coll); n = sum(len(p.vertices) - 2 for o in r for p in o.data.polygons)
        print(nom, n, "triangles,", len(r), "pièces ; max", max((sum(len(p.vertices) - 2 for p in o.data.polygons), o.name) for o in r)); res += r
    return res


NOM_Z = 36.7


def nom_neon(cr):
    """ENTRAÎNEMENT en tubes, sur le bandeau de la façade (l'accent circonflexe est ajouté au I)."""
    gr, l = _E["tubes_ligne"]("ENTRAINEMENT", .42, _E["F"]["SHEAR"])
    obj, _ = _E["lettres"]("Nom", gr, .17, materiau("Blanc"), cr, 0)
    for o in obj: o.location = (0, -4.5, NOM_Z)
    x = [sum(v.co.x for v in o.data.vertices) / len(o.data.vertices) for o in obj][5] + .25
    h = T(); z = NOM_Z + 4.55; a, b, c = (x - .9, -4.4, z), (x, -4.4, z + .85), (x + .9, -4.4, z); h.tube("Blanc", a, b, .17, 6); h.tube("Blanc", b, c, .17, 6)
    return obj + objets(h, "Nom_Accent_", cr)


def texte(cr, t, pos, taille, m, rot=(PI / 2, 0, 0), police="YuGothB.ttc"):
    c = bpy.data.curves.new("Apercu", "FONT"); c.body = t; c.size = taille; c.align_x = c.align_y = "CENTER"
    c.font = bpy.data.fonts.load("C:/Windows/Fonts/" + police, check_existing=True); c.materials.append(materiau(m))
    o = bpy.data.objects.new("Apercu_" + t, c); o.location, o.rotation_euler = pos, rot; cr.objects.link(o); return o


def images(cr):
    """Aperçu des écrans : les mêmes planches que dans Roblox, une face par écran."""
    for pl in (1, 2, 3, 4):
        m = bpy.data.materials.get(f"Centre_Planche{pl}") or bpy.data.materials.new(f"Centre_Planche{pl}"); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
        t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(IMAGES, f"Ecrans{pl}.png"), check_existing=True); t.image.reload()
        e = nt.nodes.new("ShaderNodeEmission"); e.inputs[1].default_value = 1.5; o = nt.nodes.new("ShaderNodeOutputMaterial"); nt.links.new(t.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], o.inputs[0])
        vs, uv = [], []
        for x, y, z, l, h, sens, pen, tu in ECRANS:
            p, a, b, w, k = TUILES[tu]
            if p == pl: P = repere(x, y, z, sens, pen)[0]; vs += [P(i * l / 2, j * h / 2, 0) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; uv += [(i / 1024, 1 - j / 1024) for i, j in ((a, b + k), (a + w, b + k), (a + w, b), (a, b))]
        me = bpy.data.meshes.new("Images"); me.from_pydata(vs, [], [tuple(range(i, i + 4)) for i in range(0, len(vs), 4)]); u = me.uv_layers.new()
        for q, c in zip(u.data, uv): q.uv = c
        me.materials.append(m); cr.objects.link(bpy.data.objects.new("Images", me))


def decor_rendu():
    """Aperçu seulement, jamais exporté : esplanade, voisins, textes des écrans, personnages R6, lumières."""
    cr = collection("Centre_Rendu"); sc = scene(); nom_neon(cr)
    for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try: sc.render.engine = e; break
        except TypeError: pass
    w = bpy.data.worlds.get("Centre_Nuit") or bpy.data.worlds.new("Centre_Nuit"); sc.world = w; w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[0].default_value = _lin("1B1A4A"); bg.inputs[1].default_value = .8
    v = T()
    v.b("Sol", -46, 46, -40, 0, -1, -.02); v.b("Sol", -11, 11, -110, -40, -1, -.02)
    for x0, x1, y0, y1, h, m in ((46, 72, -46, 0, 45, "Beton2"), (-72, -46, -39, 0, 45, "Crepi"), (11, 30, -80, -40, 50, "Beton2"), (-32, -11, -80, -40, 55, "Beton2")):
        v.b(m, x0, x1, y0, y1, 0, h)
        for z in range(14, h - 6, 9):
            xs = x0 if x0 > 0 else x1; n = GA if x0 > 0 else DR; e = -.1 if x0 > 0 else .1
            for k in range(int((y1 - y0) // 5)): v.co("Ambre" if (k * 7 + z) % 5 == 0 else "Verre", xs + e, y0 + 1 + 5 * k, y0 + 4.5 + 5 * k, z, z + 5, n)
            if y1 == -40: [v.fr("Verre", x0 + 1 + 5 * k, x0 + 4.5 + 5 * k, z, z + 5, -39.9, AR) for k in range(int((x1 - x0) // 5))]
    objets(v, "Voisin_", cr)
    lo = T(); net = {"Blanc": "Blanc", "Violet": "Violet", "Fond": "Ecran"}
    for x, s_ in ((-25.5, 0), (25.5, 0), (-25.5, 180), (25.5, 180)): logo(lo, repere(x, 13 - (.02 if s_ == 0 else -.02), 6.6, s_)[0], .03, {"Blanc": "LED", "Violet": "Violet", "Fond": "Ecran"}, .005)
    for x, y, z, l, h, sens, pen, tu in ECRANS:
        if tu == "Cube": logo(lo, repere(x, y, z, sens, pen)[0], .026, net, .02)
    objets(lo, "Logo_", cr)
    for x, mot in ((-36.1, "訓練所"), (36.1, "心技体")):
        for i, c in enumerate(mot): texte(cr, c, (x, -2.2, 42 - 10 * i), 4.6, "Blanc")
    images(cr)
    for n, x, y, z, l, h, sens, pen, tu in [(k, *e) for k, e in enumerate(ECRANS)]:
        P = repere(x, y, z, sens, pen)[0]; t = {"Records": "RECORDS"}.get(tu) or (f"BOX {[round(b, 2) for b in BOX].index(round(y, 2)) + 1}" if tu == "Box" else None)
        if t: o = texte(cr, t, P(0, 0, .12), .5 * h if tu != "Records" else .3 * h, "LED" if tu == "Box" else "Violet", (PI / 2 - math.radians(pen), 0, math.radians(sens)), "segoeuib.ttf")
    for i, c in zip((0, 2, 4), "心技体"): texte(cr, c, (67.65, 25.8 + 33.4 * i, 25.5), 5, "Blanc", (PI / 2, 0, -PI / 2))
    texte(cr, "DÉFIS", (29, 27.1, 5.6), 1.5, "LED", police="segoeuib.ttf")
    las = T()
    for i in (0, 2, 4):
        for z in (1.5, 3.5, 5.5, 7.5): las.tube("Violet", (ARCHES[i], DY0, z), (ARCHES[i], DY1, z), .12, 4)
    objets(las, "Laser_", cr)
    # personnages : pièces du rig R6 du projet, en copie locale
    rig = r"C:\Users\alice\Documents\Roblox\Riftborn\blender\rig_r6.blend"
    corps = bpy.data.collections.get("Centre_R6") or bpy.data.collections.new("Centre_R6")
    if not corps.objects:
        data = json.load(open(os.path.join(DOSSIER_RENDUS, "r6.json")))
        for k, (vs, fs) in enumerate(data):
            me = bpy.data.meshes.new(f"Centre_R6_{k}"); me.from_pydata(vs, [], fs); corps.objects.link(bpy.data.objects.new(me.name, me))
    def perso(x, y, rot, m, z=0):
        for o in corps.objects:
            q = bpy.data.objects.new("Perso", o.data.copy()); q.data.materials.append(materiau(m)); q.location = (x, y, z); q.rotation_euler.z = math.radians(rot); cr.objects.link(q)
    for i, y in enumerate(BOX):
        perso(62, y, 90, "LED", .6)
        if i not in (3, 6): perso(57, y, -90, "Beton", .3)
    for y in CERCLES: perso(CEX, y, 0, "Banniere", .1)
    for a in ((-48, 27, 0, "Beton", .1), (-40, 80, 60, "Beton", .1), (-6, CY, -90, "Beton", 1.2), (6, CY, 90, "Banniere", 1.2), (-9, 127, 180, "Beton", 1.6), (4, 131, 180, "Beton", 3.2), (14, 130.5, 160, "Beton", 3.2),
              (0, 166, -90, "Beton", .1), (29, 23, 0, "Beton", 0), (-4, 4, 0, "Beton", 0), (9, -14, 10, "Beton", 0), (-15, -24, -20, "Beton", 0), (3, -47, 0, "Beton", 0)): perso(*a)
    def lum(n, typ, e, pos, coul, taille=10, cible=None):
        l = bpy.data.lights.new("Centre_" + n, typ); l.energy, l.color = e, _lin(coul)[:3]
        if typ == "AREA": l.size = taille
        o = bpy.data.objects.new("Centre_" + n, l); o.location = pos; cr.objects.link(o)
        if cible: o.rotation_euler = (Vector(cible) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    lum("Lune", "SUN", .5, (0, 0, 90), "8FA8FF", cible=(20, 40, 0))
    lum("Facade", "AREA", 26000, (0, -42, 40), "8E8CFF", 40, (0, 0, 28)); lum("Auvent", "AREA", 5000, (0, -4, 25), "FFD9A8", 22, (0, -5, 0))
    for y in (30, 72, 114, 156):
        for x in (-38, 38): lum("Hall", "AREA", 12000, (x, y, 36), "DCE8FF" if x > 0 else "CFE0FF", 26, (x, y, 0))
        lum("Plafond", "AREA", 5000, (0, y, 30), "6A7CFF", 60, (0, y, 60))
    for k, y in enumerate((30, 63, 97, 130, 160)):
        lum("Cuves", "AREA", 1500, (-63, y, 6), "3FD8F0" if k % 2 else "B060FF", 8, (0, y, 2)); lum("Box", "AREA", 1100, (66, y, 9), "59D6FF", 8, (30, y, 0))
    for y in (28, 60, 93, 126, 150): lum("Galerie", "AREA", 1100, (-66.5, y, 24), "E8F4FF", 6, (-66.5, y, 13))
    lum("Arene", "AREA", 26000, (0, CY, 23), "ECE8FF", 26, (0, CY, 0))
    cam = bpy.data.objects.new("Centre_Cam", bpy.data.cameras.new("Centre_Cam")); cr.objects.link(cam); sc.camera = cam; cam.data.clip_end = 2000
    sc.render.resolution_x, sc.render.resolution_y = 1700, 1000
    sc.view_settings.view_transform = "Standard"; sc.view_settings.exposure = -.35   # néons saturés
    if not getattr(sc, "compositing_node_group", None): _F["_halo"](sc)
    viser("rue")


VUES = {"logo": ((5, -30, 30), (0, 0, 50), 24), "sol": ((0, 62, 16), (0, 92, 1), 24), "tubes": ((-50, 46, 7), (-66, 50.5, 6.5), 24), "colonne": ((-44, 150, 10), (-64, 172, 18), 20), "ecrans": ((-30, 66, 18), (-69, 84, 22), 24), "rue": ((3, -92, 8), (0, 0, 30), 24), "esplanade": ((-30, -37, 7), (6, 0, 27), 17), "entree": ((4, 10, 10), (-2, 93, 10), 18),
        "arene": ((-33, 55, 15), (14, 110, 5), 20), "box": ((36, 66, 9), (64, 120, 8), 20), "esquive": ((-20, 22, 12), (-54, 90, 5), 20), "ensemble": ((0, 12, 34), (0, 92, 0), 17), "galerie": ((4, 112, 9), (-68, 84, 14), 20), "fond": ((22, 132, 9), (58, 178, 9), 22), "scanner": ((-34, 40, 8), (-60, 10, 8), 22), "capsules": ((36, 40, 9), (54, 8, 10), 24), "accueil": ((6, 52, 8), (-14, 8, 9), 18), "dash": ((-40, 148, 11), (20, 168, 4), 20)}


def viser(nom):
    pos, cible, f = VUES[nom]; cam = scene().camera; cam.location = pos; cam.data.lens = f
    cam.rotation_euler = (Vector(cible) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()


def montrer():
    """La fenêtre du développeur suit la caméra de la scène, en matières."""
    scene()
    for w in bpy.context.window_manager.windows:
        for a in w.screen.areas:
            if a.type == "VIEW_3D":
                e = a.spaces.active; e.shading.type = "MATERIAL"; e.shading.use_scene_lights = e.shading.use_scene_world = True
                e.overlay.show_overlays = False; e.region_3d.view_perspective = "CAMERA"; a.tag_redraw()


def rendre(suffixe="v1", seules=()):
    sc = scene(); os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    for nom in seules or VUES:
        viser(nom); sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"centre_{nom}_{suffixe}.png"); bpy.ops.render.render(write_still=True, scene=sc.name)


def exporter(suffixe="v12"):
    """Le centre et son nom en tubes en un FBX, avec un json : centre et taille de chaque pièce, rôle, triangles, ancres."""
    coll = bpy.data.collections[COLL]; cr = bpy.data.collections["Centre_Rendu"]
    for o in [o for o in coll.objects if o.name.startswith("Nom_")]: bpy.data.objects.remove(o, do_unlink=True)
    bm = bmesh.new(); dg = bpy.context.evaluated_depsgraph_get()
    for o in cr.objects:                                     # lettres d'ENTRAÎNEMENT, réunies en une pièce
        if o.name.startswith("Nom"):
            me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world); bm.from_mesh(me); bpy.data.meshes.remove(me)
    me = bpy.data.meshes.new("Nom_Blanc"); bm.to_mesh(me); bm.free(); me.materials.clear(); me.materials.append(materiau("Blanc"))
    o = bpy.data.objects.new("Nom_Blanc", me); o["matiere"] = "Blanc"; coll.objects.link(o)
    pieces = {}
    for o in coll.objects:
        P = [v.co for v in o.data.vertices]; lo, hi = ([f(p[i] for p in P) for i in range(3)] for f in (min, max))
        pieces[o.name] = {"centre": [round((a + b) / 2, 4) for a, b in zip(lo, hi)], "taille": [round(b - a, 4) for a, b in zip(lo, hi)], "role": o["matiere"], "triangles": sum(len(p.vertices) - 2 for p in o.data.polygons)}
    bpy.context.view_layer.update()
    for o in bpy.context.view_layer.objects: o.select_set(o.name in pieces and coll in o.users_collection)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True); f = os.path.join(DOSSIER_EXPORT, f"centre_{suffixe}")
    bpy.ops.export_scene.fbx(filepath=f + ".fbx", use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    json.dump({"pieces": pieces, "ancres": ANCRES, "ecrans": ECRANS, "tuiles": TUILES, "matieres": {n: MATIERES[n] for n in {p["role"] for p in pieces.values()}}, "textures": {n: TEXTURES[n] for n in {p["role"] for p in pieces.values()} if n in TEXTURES}}, open(f + ".json", "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    bpy.ops.object.select_all(action="DESELECT"); print(f, os.path.getsize(f + ".fbx"), len(pieces), sum(p["triangles"] for p in pieces.values()))
