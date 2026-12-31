# Centre d'entraînement du Nexus (T2c.31), modélisé dans Blender : grande façade au bout de la rue de la Fêlure
# et hall fermé derrière elle. Un dojo de mégapole : béton, verre et LED dehors, bois, tatamis et bannières dedans.
#
# Dans le Blender ouvert, scène à part (« Centre d'entraînement ») :
#   exec(open(r"<worktree>\tools\blender_centre.py", encoding="utf-8").read()); res = construire(); decor_rendu()
# puis rendre() et, une fois les rendus validés, exporter().
#
# 1 unité = 1 stud, posé à l'échelle 1. Pivot : au sol, milieu de la façade (y = 0), qui regarde -Y (Roblox -Z).
# Hall : x -70..70, y 8..178, haut de 45. En entrant : box de frappe à droite (+X), esquive à gauche (-X),
# arène au milieu, couloir de dash au fond. Une MeshPart par matière et par partie (Facade_, Hall_, Toit_).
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
    "Bois": ("9A6238", "WoodPlanks", 0), "Bois2": ("5A3826", "Wood", 0), "Tatami": ("A9A868", "Fabric", 0),
    "Tapis": ("2C3148", "Fabric", 0), "Banniere": ("5B3FC0", "Fabric", 0), "Banniere2": ("C98A3C", "Fabric", 0),
    "LED": ("4EAECA", "Neon", 2.4), "Violet": ("7A4DFF", "Neon", 2.6), "Ambre": ("E8A05A", "Neon", 1.7),
    "Blanc": ("DCEBFF", "Neon", 1.8), "Vert": ("3FD98A", "Neon", 1.8),
    "Papier": ("C99A60", "Neon", 0.85), "Rouleau": ("E2D8C0", "Fabric", 0), "Feuille": ("A565DC", "Fabric", 0), "Feuille2": ("CFA2F2", "Fabric", 0), "Pierre": ("7C808C", "Slate", 0),
    "Gravier": ("B9B4AA", "Pebble", 0), "Laque": ("8E2F2A", "SmoothPlastic", 0), "Or": ("C9963E", "Metal", 0), "Cuir": ("3A2A2C", "Leather", 0),
    "Fresque1": ("3D3478", "Plaster", 0), "Fresque2": ("2B2658", "Plaster", 0), "Fresque3": ("17163A", "Plaster", 0), "Soleil": ("D8894A", "Plaster", 0),
    "Sol2": ("41455A", "Concrete", 0), "Acier": ("98A2B4", "Metal", 0), "Acier2": ("4C566C", "DiamondPlate", 0), "Cuivre": ("B0703E", "Metal", 0), "Robot": ("D07A2C", "SmoothPlastic", 0), "Ecran": ("151033", "Neon", 0.8),
}
MATIERES.update(Parquet=("A86C3E", "WoodPlanks", 0), Bois2H=MATIERES["Bois2"])
# matière -> (texture de tools/textures_centre.py, studs par carreau, métal) ; dans Studio : MaterialVariant « Centre_<texture> »
IMAGES = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\images\centre"
TEXTURES = {"Bois": ("Lambris", 11, 0), "Parquet": ("Parquet", 12, 0), "Bois2": ("Poutre", 5, 0), "Bois2H": ("PoutreH", 5, 0),
    "Beton": ("Beton", 10, 0), "Beton2": ("Banche", 12, 0), "Sol": ("SolPoli", 20, 0), "Sol2": ("SolPoli", 20, 0), "Crepi": ("Enduit", 8, 0),
    "Fresque1": ("Enduit", 8, 0), "Fresque2": ("Enduit", 8, 0), "Fresque3": ("Enduit", 8, 0), "Soleil": ("Enduit", 8, 0),
    "Acier": ("Acier", 5, .7), "Alu": ("Acier", 5, .6), "Cuivre": ("Acier", 5, .75), "Or": ("Acier", 5, .75), "Acier2": ("Hexa", 5, .6),
    "Tatami": ("Tatami", 5, 0), "Tapis": ("Tapis", 10, 0), "Banniere": ("Soie", 4, 0), "Banniere2": ("Soie", 4, 0), "Rouleau": ("Washi", 8, 0),
    "Pierre": ("Granit", 5, 0), "Gravier": ("Gravier", 6, 0), "Cuir": ("Cuir", 3, 0), "Feuille": ("Feuillage", 5, 0), "Feuille2": ("Feuillage", 5, 0)}
ANCRES = {  # x, y, z (Blender)
    "Ancre_Ecran": (0, -1.7, 45), "Ancre_Records": (0, 176.2, 26), "Ancre_Arene": (0, 93, 1.2), "Ancre_Borne": (20, 31, 0),
    **{f"Ancre_Box{i+1}": (62, 20.5 + 15 * i, 0.4) for i in range(10)},
    **{f"Ancre_Esquive{i+1}": (-51, 43 + 36 * i, 0.3) for i in range(4)},
    **{f"Ancre_Laser{i+1}": (-28 + 14 * i, 166, 0) for i in range(5)},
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
    if kind == "Neon":
        s = nt.nodes.new("ShaderNodeEmission")
        s.inputs["Color"].default_value = _lin(h)
        s.inputs["Strength"].default_value = force
    else:
        s = nt.nodes.new("ShaderNodeBsdfPrincipled")
        s.inputs["Base Color"].default_value = _lin(h)
        s.inputs["Roughness"].default_value = {"Glass": 0.1, "Metal": 0.32, "DiamondPlate": 0.45}.get(kind, 0.75)
        s.inputs["Metallic"].default_value = 0.6 if kind in ("Metal", "DiamondPlate") else 0.0
        if nom in ("Laque", "Robot"): s.inputs["Roughness"].default_value = .22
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
    def co(s, m, x, y0, y1, z0, z1, n): s.face(m, [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], n)
    def hz(s, m, x0, x1, y0, y1, z, n=HT): s.face(m, [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], n)
    def b(s, m, x0, x1, y0, y1, z0, z1, sans=()):
        if max(abs(x1 - x0), abs(y1 - y0)) > abs(z1 - z0): m = {"Bois": "Parquet", "Bois2": "Bois2H"}.get(m, m)   # fil du bois dans le sens de la pièce
        s.boite(m, x0, x1, y0, y1, z0, z1, sans)


def silhouette(g, x, z, y, k=1.0, s=1):
    """Combattant en ombre chinoise derrière une vitre : garde ou coup de pied."""
    if s:
        L = [[(-.5, 3), (.7, 3.2), (.9, 5.2), (-.4, 5.3)], [(-.5, 3.1), (.1, 3.1), (-.3, 0), (-.9, 0)],
             [(.3, 3.7), (.5, 3), (3.4, 4.6), (3.3, 5.2)], [(.6, 5.1), (.5, 4.5), (1.9, 4.2), (2, 4.7)], [(-.4, 5.2), (-.2, 4.6), (-1.7, 4), (-1.8, 4.5)]]
    else:
        L = [[(-.6, 3), (.6, 3), (.8, 5.2), (-.6, 5.2)], [(-.6, 3), (0, 3), (-1.1, 0), (-1.8, 0)], [(0, 3), (.6, 3), (1.7, 0), (1, 0)],
             [(.5, 5.1), (.5, 4.5), (2.3, 5), (2.3, 5.5)], [(-.5, 5.1), (-.4, 4.4), (1, 3.9), (1.1, 4.4)]]
    for p in L:
        g.face("Fond", [(x + a * k, y, z + c * k) for a, c in p], AV)
    cx = .3 if s else .2
    g.face("Fond", [(x + (cx + .55 * math.cos(t)) * k, y, z + (5.95 + .6 * math.sin(t)) * k) for t in angs(0, 2 * PI, 8)[:-1]], AV)


def facade():
    g = T()
    PX, PH = 22, 26                                         # portail : 44 x 26
    # ---- portail profond, piédroits arrondis, cadre violet
    for s in (-1, 1):
        n = (-s, 0, 0)
        c = (s * (PX + 4), 4)
        A = angs(1.5 * PI, PI if s > 0 else 2 * PI, 5)
        g.arc("Beton", c, 4, 0, PH + 4, A)
        g.co("Beton", s * PX, 4, 10, 0, PH, n)
        g.arc("Violet", c, 4.1, 0.6, PH, [A[2], A[2] + .09])
        g.b("Cadre", min(s * PX, s * (PX - .5)), max(s * PX, s * (PX - .5)), 5, 10, 0, 3)
        g.co("LED", s * (PX - .52), 5.2, 9.8, 2.7, 2.9, n)
    g.hz("Cadre", -PX, PX, 0, 10, PH, BS)
    for y in (2.2, 4.6, 7):                                  # rampes du plafond du portail
        g.hz("Violet" if y == 4.6 else "Blanc", -PX + 3, PX - 3, y, y + .45, PH - .05, BS)
    # auvent : dalle épaisse, nez lumineux, suspentes
    g.b("Alu", -27, 27, -9, 0, PH, PH + 1.4)
    g.fr("Violet", -27, 27, PH + .35, PH + .95, -9.06)
    for s in (-1, 1): g.co("Violet", s * 27.06, -9, 0, PH + .35, PH + .95, (s, 0, 0))
    g.hz("Bois", -26.5, 26.5, -8.6, 0, PH - .06, BS)
    for i in range(9): g.b("Bois2", -24.3 + i * 6, -23.7 + i * 6, -8.6, 0, PH - .7, PH - .06, sans=("haut",))
    for x in (-24, -8, 8, 24): g.tube("Alu", (x, -8, PH + 1.4), (x, -.2, PH + 9), .14, 4)
    # ---- corps central : écran géant dans un cadre, lames verticales au-dessus
    g.fr("Beton2", -27, 27, PH + 1.4, 65, 0)
    g.b("Cadre", -26, 26, -1.4, 0, 31, 59, sans=("arriere",))
    g.fr("Ecran", -24.6, 24.6, 32.4, 57.6, -1.45)
    for z in (31.3, 58.4): g.b("Violet", -26, 26, -1.75, -1.4, z, z + .35, sans=("arriere",))
    for x in (-25.9, 25.55): g.b("Violet", x, x + .35, -1.75, -1.4, 31.3, 58.75, sans=("arriere",))
    for i in range(28): g.b("Alu", -26.6 + i * 1.95, -26.1 + i * 1.95, -.8, 0, 60, 65, sans=("arriere", "bas"))
    g.b("Alu", -27.5, 27.5, -.9, 2, 65, 65.8); g.fr("LED", -27.5, 27.5, 65.2, 65.5, -.95)
    # ---- aile gauche : salles d'étage vitrées, en retrait et en saillie, combattants en ombre chinoise
    x0, x1 = -47, -26
    def vitrage(x0, x1, z0, z1, y, lits, pas=3.5):
        n = round((x1 - x0) / pas); p = (x1 - x0) / n
        for i in range(n):
            g.fr(lits.get(i, "Verre"), x0 + i * p, x0 + (i + 1) * p, z0, z1, y)
        for i in range(n + 1): g.b("Alu", x0 + i * p - .1, x0 + i * p + .1, y - .35, y, z0, z1, sans=("arriere", "bas", "haut"))
        g.b("Alu", x0, x1, y - .25, y, z0 + 2.4, z0 + 2.6, sans=("arriere",))
    g.fr("Beton2", x0, x1, 0, 2, 0); vitrage(x0, x1, 2, 11, .6, {0: "Ambre", 1: "Ambre", 2: "Ambre", 3: "Ambre", 4: "Ambre", 5: "Ambre"})
    silhouette(g, -41, 2, .5, 1.05, 0); silhouette(g, -34, 2, .5, 1.05, 1)
    lits = [{1: "Violet", 2: "Violet", 3: "Violet"}, {4: "Ambre"}, {0: "Ambre", 1: "Ambre", 5: "Ambre"}, {3: "Violet"}]
    for k in range(4):
        z = 11 + k * 11.5; e = -2.2 if k in (0, 2) else 0
        g.b("Beton" if k != 1 else "Crepi", x0, x1, e, 1, z, z + 3.4, sans=("arriere",))
        g.fr("LED", x0, x1, z + .25, z + .5, e - .05)
        vitrage(x0, x1, z + 3.4, z + 10.6, e + .5, lits[k])
        for x, n in ((x0, GA), (x1, DR)):
            if e: g.co("Beton", x, e, 1, z + 3.4, z + 10.6, n)
        g.b("Alu", x0, x1, e - .1, 1, z + 10.6, z + 11.5, sans=("arriere",))
    silhouette(g, -37, 14.4, -1.75, .95, 1)
    # ---- aile droite : mur plein en crépi violet, bardage bois, enseigne verticale, fentes de lumière
    x0, x1 = 26, 47
    g.fr("Beton2", x0, x1, 0, 1.6, -.3); g.fr("Bois", x0, x1, 1.6, 12, 0); g.hz("Beton2", x0, x1, -.3, 0, 1.6)
    for i in range(14): g.b("Bois2", x0 + .4 + i * 1.5, x0 + .8 + i * 1.5, -.45, 0, 1.6, 12, sans=("arriere", "bas"))
    g.b("Alu", x0, x1, -1.6, 0, 12, 12.7, sans=("arriere",)); g.fr("Ambre", x0, x1, 12.15, 12.45, -1.65)
    g.fr("Crepi", x0, x1, 12.7, 53, 0)
    for z in (22.8, 32.9, 43): g.b("Cadre", x0, x1, -.08, 0, z - .1, z + .1, sans=("arriere",))
    for x in (30.5, 40): g.b("Cadre", x - .1, x + .1, -.08, 0, 12.7, 53, sans=("arriere",))
    for z, a, b, m in ((16, 41, 46, "Ambre"), (26, 41, 46, "Verre"), (36, 41, 46, "Violet"), (46, 41, 46, "Verre")):
        g.b("Alu", a - .3, b + .3, -.35, 0, z - .3, z + 4.3, sans=("arriere",)); g.fr(m, a, b, z, z + 4, -.4)
    g.b("Alu", x0, x1, -.4, 2, 53, 53.8); g.fr("LED", x0, x1, 53.2, 53.5, -.45)
    g.b("Cadre", 33, 37.6, -5.2, -.9, 17, 47)                 # lame de l'enseigne verticale
    for z in (20, 32, 44): g.b("Alu", 34.6, 36, -.9, 0, z, z + .5)
    for y in (-5.25, -.95): g.b("Ambre", 32.9, 37.7, y - .12, y + .12, 17, 47)
    g.fr("Ecran", 33.3, 37.3, 17.4, 46.6, -5.42)
    # ---- murs pleins au-delà des ailes de l'esplanade, dos et dessus de la façade
    for a, b, hh in ((-70, -47, 57), (47, 70, 53)): g.fr("Beton2", a, b, 0, hh, 0); g.hz("Cadre", a, b, 0, 8, hh)
    g.fr("Cadre", -70, -27, H, 57, 8, AR); g.fr("Cadre", -27, 27, H, 65, 8, AR); g.fr("Cadre", 27, 70, H, 53, 8, AR)
    g.hz("Cadre", -47, -27, 0, 8, 57); g.hz("Cadre", -27, 27, 0, 8, 65); g.hz("Cadre", 27, 47, 0, 8, 53)
    g.co("Beton2", -70, 0, 8, 0, 57, GA); g.co("Beton2", 70, 0, 8, 0, 53, DR)
    g.co("Beton2", -27, 0, 8, 57, 65, GA); g.co("Beton2", 27, 0, 8, 53, 65, DR)
    # toits : groupes froids et antenne
    for x in (-42, -35): g.b("Beton", x, x + 5, 2, 6, 57, 60.5, sans=("bas",)); g.fr("Fond", x + .5, x + 4.5, 57.5, 60, 1.95)
    g.tube("Alu", (42, 4, 53), (42, 4, 70), .25, 5); g.cylindre("Violet", 42, 4, 70, 70.8, .4, 6)
    return g


def hall():
    g = T()
    CY = 93
    # ---- sol et murs
    g.hz("Sol", -X, X, 0, Y1, 0)
    g.hz("Tapis", -9, 9, 10, 62, .06); 
    for x in (-9, 8.7): g.hz("Violet", x, x + .3, 10, 62, .08)
    for s in (-1, 1):
        n = (-s, 0, 0); x = s * X
        g.co("Bois", x, Y0, Y1, 0, 11, n); g.co("Crepi" if s < 0 else "Beton2", x, Y0, Y1, 11, 33, n)
        g.co("Verre", x, Y0, Y1, 33, 39, n); g.co("Cadre", x, Y0, Y1, 39, H, n)
        a, b = sorted((x, x - s * .5))
        g.b("Alu", a, b, Y0, Y1, 10.8, 11.4); g.b("Alu", a, b, Y0, Y1, 32.6, 33); 
        g.co("LED", x - s * .52, Y0, Y1, 32.7, 32.9, n)
        for i in range(11):                                  # poteaux
            y = 9 + i * 16.7; p, q = sorted((x, x - s * 1.6)); g.b("Beton", p, q, y, y + 1.6, 0, 41, sans=("bas", "haut"))
    g.fr("Bois", -X, X, 0, 11, Y1); g.fr("Beton2", -X, X, 11, H, Y1)
    for i in range(9): g.b("Beton", -65 + i * 16 , -63.4 + i * 16, Y1 - 1.4, Y1, 0, 41, sans=("arriere", "bas", "haut"))
    for a, b in ((-X, -22), (22, X)): g.fr("Beton2", a, b, 0, H, Y0, AR); g.fr("Bois", a, b, 0, 11, Y0 + .05, AR)
    g.fr("Beton2", -22, 22, 26, H, Y0, AR)
    g.b("Violet", -22.4, 22.4, Y0, Y0 + .25, 26, 26.4, sans=("avant",))
    # ---- records, au fond
    g.b("Cadre", -29, 29, Y1 - 2, Y1 - .8, 15, 37); g.fr("Ecran", -27.8, 27.8, 16.2, 35.8, Y1 - 2.05)
    for z in (14.7, 36.9): g.b("Violet", -29, 29, Y1 - 2.3, Y1 - 2, z, z + .4)
    # ---- arène centrale : plancher de bois, anneau, trois gradins au fond
    A = angs(0, 2 * PI, 40)
    g.arc("Beton", (0, CY), 26, 0, .8, A); g.arc("Violet", (0, CY), 26.05, .8, 1.05, A); g.arc("Beton", (0, CY), 26, 1.05, 1.2, A)
    g.anneau("Beton", (0, CY), 23.6, 26, 1.2, A); g.anneau("Parquet", (0, CY), 0, 23.6, 1.2, A)
    g.anneau("Violet", (0, CY), 23.4, 23.8, 1.24, A); g.anneau("Blanc", (0, CY), 7.8, 8.05, 1.24, angs(0, 2 * PI, 28))
    AG = angs(math.radians(48), math.radians(132), 14)
    for k in range(3):
        r0, h = 30.5 + 3.4 * k, 1.6 * (k + 1)
        for a, b in zip(AG, AG[1:]):
            m = (a + b) / 2; P = lambda r, t, z: (r * math.cos(t), CY + r * math.sin(t), z)
            g.face("Beton", [P(r0, a, h - 1.6), P(r0, b, h - 1.6), P(r0, b, h), P(r0, a, h)], (-math.cos(m), -math.sin(m), 0))
        g.anneau("Parquet", (0, CY), r0, r0 + 3.4, h, AG); g.anneau("Violet", (0, CY), r0, r0 + .2, h + .03, AG)
    g.arc("Beton2", (0, CY), 40.7, 0, 4.8, AG)
    for t in (AG[0], AG[-1]):
        d = (math.sin(t), -math.cos(t), 0) if t < PI / 2 else (-math.sin(t), math.cos(t), 0)
        for k in range(3):
            q = [(r * math.cos(t), CY + r * math.sin(t), z) for r, z in ((30.5 + 3.4 * k, 0), (33.9 + 3.4 * k, 0), (33.9 + 3.4 * k, 1.6 * (k + 1)), (30.5 + 3.4 * k, 1.6 * (k + 1)))]
            g.face("Beton2", q, d)
    # ---- dix box de frappe à droite : tatami, claustras de bois, enseigne d'écran
    for i in range(11):
        y = 13 + 15 * i
        g.b("Bois2", 45, 68.4, y - .25, y + .25, 0, 1.2, sans=("bas",)); g.b("Bois2", 45, 68.4, y - .25, y + .25, 5.2, 5.8)
        for k in range(9): g.b("Bois", 46.6 + k * 2.5, 47.3 + k * 2.5, y - .15, y + .15, 1.2, 5.2, sans=("bas", "haut"))
        g.b("Bois2", 44.4, 45.4, y - .5, y + .5, 0, 9, sans=("bas",)); g.b("Ambre", 44.3, 45.5, y - .6, y + .6, 7.6, 8.2)
    for i in range(10):
        y = 20.5 + 15 * i
        g.b("Tatami", 46, 68.4, y - 6.9, y + 6.9, 0, .3, sans=("bas",))
        for k in (-2.3, 2.3): g.hz("Bois2", 46, 68.4, y + k - .12, y + k + .12, .32)
        g.cylindre("Alu", 62, y, .3, .6, 2, 12)
        g.b("Cadre", 68.2, 69.4, y - 5, y + 5, 12.5, 17.7); g.co("Ecran", 68.15, y - 4.6, y + 4.6, 12.9, 17.3, GA)
        g.b("LED", 68, 68.3, y - 5, y + 5, 12.2, 12.5)
    # ---- quatre cercles d'esquive à gauche
    for i in range(4):
        c = (-51, 43 + 36 * i); A = angs(0, 2 * PI, 32)
        g.anneau("Tapis", c, 0, 15, .1, A); g.anneau("Ambre", c, 14.6, 15.2, .14, A); g.anneau("Ambre", c, 6, 6.2, .14, angs(0, 2 * PI, 20))
        g.anneau("Alu", c, 0, 2, .16, angs(0, 2 * PI, 12))
    # ---- couloir de dash, au fond : piste, rails, cinq arches (lasers posés dans Roblox)
    g.hz("Tapis", -38, 38, 158, 174, .1)
    for y in (157.4, 174): g.b("Cadre", -38, 38, y, y + .6, 0, 1.6, sans=("bas",)); g.b("Vert", -38, 38, y + .1, y + .5, 1.6, 1.8, sans=("bas",))
    for i in range(5):
        x = -28 + 14 * i
        for y in (157, 173.6): g.b("Alu", x - .7, x + .7, y, y + 1.4, 0, 9, sans=("bas",)); g.b("Vert", x - .75, x + .75, y + .5, y + .9, 2.4, 8.4)
        g.b("Alu", x - .7, x + .7, 157, 175, 9, 10)
    # ---- accueil : comptoir de la borne, bancs
    g.b("Bois2", 15, 25, 29.6, 32.4, 0, 3.2, sans=("bas",)); g.b("Alu", 14.6, 25.4, 29.2, 32.8, 3.2, 3.6); g.fr("Ambre", 15.2, 24.8, .5, .8, 29.55)
    g.b("Cadre", 16.5, 23.5, 31.2, 31.8, 3.6, 8.6); g.fr("Ecran", 16.9, 23.1, 4, 8.2, 31.15)
    for y in (16, 24): g.b("Bois", -32, -20, y, y + 2.4, 1.4, 1.8); [g.b("Alu", x, x + .6, y + .3, y + 2.1, 0, 1.4, sans=("bas", "haut")) for x in (-31, -21.6)]
    # ---- bannières pendues entre les poteaux
    for s in (1,):
        for i in range(5):
            y = 17.8 + i * 33.4 + 8; m = "Banniere" if (i + (s > 0)) % 2 == 0 else "Banniere2"
            x = s * (X - 2.2)
            g.face(m, [(x, y - 3.5, 13 if s < 0 else 19), (x, y, 11.5 if s < 0 else 17.8), (x, y + 3.5, 13 if s < 0 else 19), (x, y + 3.5, 31), (x, y - 3.5, 31)], (-s, 0, 0), True)
            g.b("Bois2", x - .2, x + .2, y - 4, y + 4, 31, 31.5)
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
    for r, z, m in ((22, 34, "Violet"),):
        g.arc("Cadre", (0, 93), r, z, z + 1, A); g.anneau(m, (0, 93), r - 1, r, z, A, False); g.anneau("Cadre", (0, 93), r - 1, r, z + 1, A)
        for a, b in zip(A, A[1:]):
            P = lambda t, h: ((r - 1) * math.cos(t), 93 + (r - 1) * math.sin(t), h); t = (a + b) / 2
            g.face("Cadre", [P(a, z), P(b, z), P(b, z + 1), P(a, z + 1)], (-math.cos(t), -math.sin(t), 0))
    for k in range(4):
        t = PI / 4 + k * PI / 2; g.tube("Alu", (21.5 * math.cos(t), 93 + 21.5 * math.sin(t), 35), (21.5 * math.cos(t), 93 + 21.5 * math.sin(t), H - 1), .1, 4)
    # lanternes de papier de l'entrée
    for x in (-17, -11, 11, 17):
        for y in (22, 40):
            g.cylindre("Ambre", x, y, 17, 21, 1.5, 8); g.cylindre("Bois2", x, y, 21, 21.5, 1.1, 8); g.cylindre("Bois2", x, y, 16.5, 17, 1.1, 8); g.tube("Cadre", (x, y, 21.5), (x, y, H - 6), .06, 4)
    return g


def deco():
    """Ce qui donne vie au hall : fresque, torii, jardins, cloisons de papier, tambour, armures, sacs, guirlandes."""
    g = T(); rnd = random.Random(7); CY = 93
    def boule(m, c, r, sub=1, ecrase=1.0, jeu=.18):
        bm = g.bm[m]; vs = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)["verts"]
        for v in vs: v.co = Vector(c) + Vector((v.co.x * r, v.co.y * r, v.co.z * r * ecrase)) * rnd.uniform(1 - jeu, 1 + jeu)
    # ---- fresque du mur gauche : la ville, la faille dans le ciel, un combattant seul sur la crête
    xm = -X + .12
    def peint(m, pts, d=0.0): g.face(m, [(xm + d, y, z) for y, z in pts], DR)
    peint("Fresque1", [(9, 11.4), (177, 11.4), (177, 32.6), (9, 32.6)])
    peint("Soleil", [(118 + 8.6 * math.cos(t), 22.5 + 8.6 * math.sin(t)) for t in angs(0, 2 * PI, 24)[:-1]], .04)
    y = 9
    while y < 176:                                           # tours lointaines
        w = rnd.uniform(4, 9); h = rnd.uniform(15, 25); b = min(y + w, 177); peint("Fresque2", [(y, 11.4), (b, 11.4), (b, h), (y, h + rnd.choice((0, 0, 1.6)))], .08)
        for k in range(int(h - 14) // 3): peint("Papier" if rnd.random() < .5 else "Fresque1", [(y + 1, 13.4 + 3 * k), (y + 1.9, 13.4 + 3 * k), (y + 1.9, 14.6 + 3 * k), (y + 1, 14.6 + 3 * k)], .1)
        y += w + rnd.uniform(-.5, 2)
    crete = [(9, 14), (30, 17.5), (52, 14.5), (78, 16), (100, 13.8), (122, 18.6), (146, 14), (163, 16.5), (177, 13.5)]
    for (a, za), (b, zb) in zip(crete, crete[1:]): peint("Fresque3", [(a, 11.4), (b, 11.4), (b, zb), (a, za)], .14)
    F = [(26, 32.2), (37, 27.5), (34, 24.6), (50, 21.5), (46, 26), (61, 28), (72, 23.4), (69, 27), (88, 31.8)]
    for i, ((a, za), (b, zb)) in enumerate(zip(F, F[1:])):   # la faille, en zigzag, plus épaisse au milieu
        e = .35 + .5 * math.sin(PI * (i + .5) / 8); peint("Violet", [(a, za - e), (b, zb - e), (b, zb + e), (a, za + e)], .18)
    L = [[(-.5, 3), (.7, 3), (.8, 5.2), (-.5, 5.2)], [(-.5, 3), (0, 3), (-1, 0), (-1.7, 0)], [(0, 3), (.7, 3), (1.6, 0), (.9, 0)],
         [(.5, 5.1), (.6, 4.4), (2.2, 3.3), (2.4, 3.8)], [(2, 3.2), (2.3, 3), (6.2, 6.8), (6, 7)], [(-.5, 5), (-.4, 3.4), (-3.4, 2.2), (-2.9, 4.4)]]
    for q in L: peint("Fresque3", [(119 + a * 1.35, 18 + c * 1.35) for a, c in q], .2)
    peint("Fresque3", [(119.2 + .85 * math.cos(t), 26 + .85 * math.sin(t)) for t in angs(0, 2 * PI, 8)[:-1]], .2)
    # ---- cloisons de papier éclairées (shoji), entre les poteaux des deux grands murs
    for s in (-1, 1):
        for i in range(10):
            y0 = 11.6 + i * 16.7; x = s * (X - .15); n = (-s, 0, 0)
            g.co("Papier", x, y0 + 1, y0 + 12.6, 1.4, 9.8, n)
            p, q = sorted((x, x - s * .35))
            for k in range(6): g.b("Bois2", p, q, y0 + .85 + k * 2.32, y0 + 1.1 + k * 2.32, 1.1, 10.1, sans=("bas",))
            for z in (1.1, 3.9, 6.7, 9.8): g.b("Bois2", p, q, y0 + .85, y0 + 12.75, z, z + .3)
    for a in (-66, 41):                                      # et au fond, de part et d'autre de l'écran
        g.fr("Papier", a, a + 25, 1.4, 9.8, Y1 - .12)
        for k in range(11): g.b("Bois2", a - .12 + 2.5 * k, a + .12 + 2.5 * k, Y1 - .5, Y1 - .1, 1.1, 10.1, sans=("bas", "arriere"))
        for z in (1.1, 3.9, 6.7, 9.8): g.b("Bois2", a, a + 25, Y1 - .5, Y1 - .1, z, z + .3, sans=("arriere",))
    # ---- colombages du mur de droite et deux grands rouleaux peints au fond
    for z in (18.4, 25.2): g.b("Bois2", X - .5, X, Y0, Y1, z, z + .7, sans=("droite",))
    for i in range(10):
        y0 = 10.6 + i * 16.7; g.co("Tatami" if i % 2 else "Fresque1", X - .06, y0, y0 + 15.1, 18.4, 32.6, GA)
        for k in (5, 10): g.b("Bois2", X - .4, X, y0 + k - .2, y0 + k + .4, 19.1, 32.6, sans=("droite", "bas", "haut"))
    for i, a in enumerate((-49.5, 35.5)):
        c = a + 7; y = Y1 - 1.75; g.fr("Bois2", a - .6, a + 14.6, 12.6, 38.4, y + .08); g.fr("Rouleau", a, a + 14, 13.6, 37.4, y)
        for z in (12.2, 38.2): g.b("Bois2", a - 1.4, a + 15.4, y - .5, y + .3, z, z + .8)
        for k, (t0, t1, ep) in enumerate(((.5, 2.2, 1.1), (2.2, 3.9, .8), (3.9, 5.4, .45), (5.4, 6.4, .2))):   # cercle à l'encre, ouvert
            for t, u_ in zip(angs(t0, t1, 6), angs(t0, t1, 6)[1:]):
                e0, e1 = ep, ep * .93; Q = lambda R, t_: (c + R * math.cos(t_), y - .05, 27 + R * math.sin(t_)); g.face("Fond", [Q(4.8 - e0, t), Q(4.8 + e0 * .3, t), Q(4.8 + e1 * .3, u_), Q(4.8 - e1, u_)], AV)
        g.fr("Laque", a + 10.8, a + 12.4, 15, 16.6, y - .05)
    # ---- grand torii de bois laqué, sur l'allée, face à l'arène
    ty = 60
    for s in (-1, 1):
        x = s * 13; g.cylindre("Pierre", x, ty, 0, 1.6, 2, 10); g.cylindre("Laque", x, ty, 1.6, 21, 1.15, 10); g.cylindre("Or", x, ty, 3, 3.6, 1.25, 10); g.cylindre("Or", x, ty, 17, 17.6, 1.25, 10)
    g.b("Laque", -16, 16, ty - .7, ty + .7, 16, 17.6); g.b("Cadre", -1.8, 1.8, ty - .9, ty + .9, 17.6, 21); g.b("Or", -1.4, 1.4, ty - 1, ty - .9, 18, 20.6)
    N = 8                                                    # linteau courbe
    P = lambda i: (-19 + 38 * i / N, 21 + 1.9 * abs(2 * i / N - 1) ** 2.2)
    for i in range(N):
        (a, za), (b, zb) = P(i), P(i + 1)
        for m, z0, z1, e in (("Laque", 0, 1.5, .9), ("Cadre", 1.5, 2.2, 1.35)):
            for yy, n in ((ty - e, AV), (ty + e, AR)): g.face(m, [(a, yy, za + z0), (b, yy, zb + z0), (b, yy, zb + z1), (a, yy, za + z1)], n)
            g.face(m, [(a, ty - e, za + z1), (b, ty - e, zb + z1), (b, ty + e, zb + z1), (a, ty + e, za + z1)], HT); g.face(m, [(a, ty - e, za + z0), (b, ty - e, zb + z0), (b, ty + e, zb + z0), (a, ty + e, za + z0)], BS)
    for s in (-1, 1): g.co("Cadre", s * 19, ty - 1.35, ty + 1.35, 24.4, 25.1, (s, 0, 0)); g.co("Laque", s * 19, ty - .9, ty + .9, 22.9, 24.4, (s, 0, 0))
    # ---- deux jardins secs avec un arbre violet, de part et d'autre de l'allée
    for s, cy in ((-1, 47), (1, 50)):
        cx = 24 * s; a, b, c, d = cx - 9.5, cx + 9.5, cy - 9, cy + 7
        for q in ((a, b, c, c + .7), (a, b, d - .7, d), (a, a + .7, c + .7, d - .7), (b - .7, b, c + .7, d - .7)): g.b("Pierre", *q, 0, 1.2, sans=("bas",))
        g.hz("Gravier", a + .7, b - .7, c + .7, d - .7, .7)
        for k in range(4): g.anneau("Pierre", (cx + 2 * s, cy + 1), 3 + 1.1 * k, 3.18 + 1.1 * k, .73, angs(0, 2 * PI, 18))
        for x, y, r in ((cx + 2 * s, cy + 1, 2.1), (cx - 5 * s, cy - 5.5, 1.5), (cx - 3.4 * s, cy - 6.4, .9), (cx + 6.6 * s, cy + 4, 1.1)): boule("Pierre", (x, y, .9), r, 1, .75)
        T0 = [(cx + 2 * s, cy + 1, 1.5), (cx + 1.2 * s, cy + 1.4, 5), (cx + 3.2 * s, cy + .6, 8.4), (cx + 2 * s, cy + 1, 12)]
        for i, (p, q) in enumerate(zip(T0, T0[1:])): g.tube("Bois2", p, q, .75 - .15 * i, 6)
        for p, q in (((cx + 1.4 * s, cy + 1.3, 5.6), (cx - 3.6 * s, cy - 1.6, 9)), ((cx + 3 * s, cy + .7, 8), (cx + 7 * s, cy - 1.5, 10.4)), ((cx + 2.4 * s, cy + .8, 9), (cx + .5 * s, cy + 4.5, 11.5))): g.tube("Bois2", p, q, .32, 5)
        for i, (x, y, z, r) in enumerate(((2, 1, 14.4, 2.9), (-4.6, -2.2, 9.8, 2.1), (-2.6, -1, 10.9, 2.2), (-5, .2, 11, 1.7), (7.6, -1.9, 11, 2.1), (6, -.4, 12.3, 2), (8.6, .2, 11.6, 1.5), (.4, 4.8, 12, 2.3), (4.4, 2.4, 14, 2.1), (-.6, -.6, 13.2, 2.2), (2.6, -1.8, 13.2, 1.9))): boule("Feuille2" if i % 3 == 1 else "Feuille", (cx + x * s, cy + y, z), r, 2 if r > 2.8 else 1, .62, .12)
        for i in range(26):                                  # feuilles tombées
            x, y = rnd.uniform(a + 1, b - 1), rnd.uniform(c + 1, d - 1); t = rnd.uniform(0, 6); g.face("Feuille2", [(x + .3 * math.cos(t + k), y + .3 * math.sin(t + k), .76) for k in (0, 1.6, 3.1, 4.7)], HT)
        lx, ly = cx - 6.6 * s, cy + 3.6                      # lanterne de pierre
        g.cylindre("Pierre", lx, ly, .7, 1.3, 1, 6); g.cylindre("Pierre", lx, ly, 1.3, 3.6, .45, 6); g.cylindre("Pierre", lx, ly, 3.6, 4, 1.1, 6); g.cylindre("Ambre", lx, ly, 4, 5.3, .75, 6); g.cylindre("Pierre", lx, ly, 5.3, 5.7, 1.5, 6); g.cylindre("Pierre", lx, ly, 5.7, 6.4, .7, 6)
    # ---- cube d'écrans au-dessus de l'arène et guirlandes de lanternes vers les murs
    g.b("Cadre", -8, 8, CY - 8, CY + 8, 24, 32)
    for y, n in ((CY - 8.05, AV), (CY + 8.05, AR)): g.fr("Ecran", -7.4, 7.4, 24.6, 31.4, y, n)
    for x, n in ((-8.05, GA), (8.05, DR)): g.co("Ecran", x, CY - 7.4, CY + 7.4, 24.6, 31.4, n)
    for z in (23.7, 32):
        for a, b, c, d in ((-8.3, 8.3, -8.3, -7.9), (-8.3, 8.3, 7.9, 8.3), (-8.3, -7.9, -7.9, 7.9), (7.9, 8.3, -7.9, 7.9)): g.b("Violet", a, b, CY + c, CY + d, z, z + .35)
    g.anneau("Papier", (0, CY), 3, 5, 23.95, angs(0, 2 * PI, 20), False)
    for x in (-6, 6): g.tube("Alu", (x, CY, 32.4), (x, CY, H - 1), .2, 4)
    for k in range(10):
        t = 2 * PI * k / 10 + .31; c, d = math.cos(t), math.sin(t); R = min(66 / max(abs(c), .01), 74); Q = []
        for i in range(8): u = i / 7; Q.append((c * (21 + (R - 21) * u), CY + d * (21 + (R - 21) * u), 34 + 3 * u - 5.5 * 4 * u * (1 - u) * .5))
        for p, q in zip(Q, Q[1:]): g.tube("Cadre", p, q, .07, 3)
        for i in (1, 2, 3, 4, 5, 6):
            x, y, z = Q[i]; m = ("Ambre", "Papier", "Violet")[(i + k) % 3] if i % 3 == 0 else "Papier"; g.cylindre(m, x, y, z - 2, z - .3, .62, 6); g.cylindre("Bois2", x, y, z - .3, z - .1, .45, 6)
    # ---- tambour géant sur son chevalet, angle avant gauche
    c = Vector((-59, 15.5, 7)); n1 = Vector((.45, 1, 0)).normalized(); u = Vector((n1.y, -n1.x, 0)); A = angs(0, 2 * PI, 16)
    P = lambda r, t, d: c + n1 * d + (u * math.cos(t) + Vector((0, 0, 1)) * math.sin(t)) * r
    for a, b in zip(A, A[1:]):
        w = u * math.cos((a + b) / 2) + Vector((0, 0, 1)) * math.sin((a + b) / 2)
        for (r0, d0), (r1, d1), m in (((4.4, -3), (5.2, -1), "Laque"), ((5.2, -1), (5.2, 1), "Laque"), ((5.2, 1), (4.4, 3), "Laque"), ((4.6, 2.5), (4.6, 3), "Or")): g.face(m, [P(r0, a, d0), P(r0, b, d0), P(r1, b, d1), P(r1, a, d1)], w)
    for d, n in ((3.02, n1), (-3.02, -n1)): g.face("Rouleau", [P(4.5, t, d) for t in A[:-1]], n)
    for k in range(3): t = PI / 2 + 2 * PI * k / 3; g.face("Violet", [P(1.7, t, 3.06), P(1.1, t + .9, 3.06), P(.3, t + .5, 3.06)], n1)
    for d in (-2, 2):
        for e in (-1, 1): p = c + n1 * d; g.tube("Bois2", p + u * e * 5.5 + Vector((0, 0, -7)), p + u * e * 3.4 + Vector((0, 0, -3)), .5, 4)
        g.tube("Bois2", c + n1 * d - u * 5.6 + Vector((0, 0, -6.3)), c + n1 * d + u * 5.6 + Vector((0, 0, -6.3)), .4, 4)
    # ---- armures anciennes sur socle, près de l'entrée
    def armure(x, y, m, s):                                  # s : -1 regarde -Y, 1 regarde +Y
        b = lambda mt, x0, x1, y0, y1, z0, z1: g.b(mt, x + x0, x + x1, *sorted((y + s * y0, y + s * y1)), z0, z1)
        g.b("Pierre", x - 2.6, x + 2.6, y - 2, y + 2, 0, 1.6, sans=("bas",)); g.b("Violet", x - 2.65, x + 2.65, y - 2.05, y + 2.05, 1.1, 1.3)
        b("Bois2", -.2, .2, -.2, .2, 1.6, 4); b(m, -1.3, 1.3, -.7, .7, 4.6, 7.4); b("Or", -1.35, 1.35, -.75, .75, 5.7, 5.95); b("Cadre", -1.1, 1.1, -.6, .6, 7.4, 7.8)
        for e in (-1, 1):
            for k in range(3): xx = sorted((e * 1.4, e * (2.5 + .12 * k))); b(m if k % 2 == 0 else "Cadre", *xx, -.75, .75, 6.5 - .75 * k, 7.2 - .75 * k)
        for k in range(4): b(m if k % 2 else "Cadre", -1.5 + .8 * k, -.8 + .8 * k, .1, .8, 2.7, 4.6)
        b("Cadre", -.7, .7, -.6, .55, 7.9, 9); b("Laque", -.55, .55, .55, .72, 7.95, 8.5); b(m, -1.05, 1.05, -.95, .95, 9, 9.35); b(m, -.75, .75, -.7, .7, 9.35, 9.95)
        for e in (-1, 1): g.tube("Or", (x + e * .3, y + s * .75, 9.5), (x + e * 1.5, y + s * .9, 11.3), .13, 4)
    for x, m in ((-27, "Banniere"), (27, "Laque")): armure(x, 12, m, 1)
    # ---- coin échauffement : sacs de frappe et mannequins de bois, à droite de l'entrée
    for x in (33, 42.6): g.b("Alu", x - .3, x + .3, 9, 21, 12, 12.6); g.b("Alu", x - .3, x + .3, 20.4, 21, 0, 12, sans=("bas",)); g.b("Alu", x - .3, x + .3, 9, 9.6, 0, 12, sans=("bas",))
    g.b("Alu", 33, 42.6, 14.7, 15.3, 12, 12.6)
    for x, m in ((35.4, "Cuir"), (40.2, "Banniere")): g.tube("Alu", (x, 15, 12), (x, 15, 8.6), .08, 4); g.cylindre(m, x, 15, 2.6, 8.6, 1.15, 10); g.cylindre("Or", x, 15, 7.2, 7.6, 1.2, 10); g.cylindre("Or", x, 15, 3.6, 4, 1.2, 10)
    # ---- distributeurs de boissons et fontaine, à gauche de l'entrée
    for i, m in enumerate(("LED", "Violet", "Ambre")):
        x = -44 + 4.4 * i - 0; y = 8.3
        g.b("Beton2", x, x + 4, y, y + 2.8, 0, 8.4, sans=("bas", "avant")); g.fr("Ecran", x + .3, x + 2.9, 3.2, 7.4, y + 2.84, AR); g.fr(m, x + .3, x + 3.7, 7.6, 8.1, y + 2.84, AR); g.fr("Fond", x + .5, x + 3.5, .8, 1.9, y + 2.84, AR); g.fr(m, x + 3.1, x + 3.6, 4.6, 6, y + 2.84, AR)
        for a in range(4):
            for b_ in range(3): g.b(("Laque", "LED", "Or", "Vert")[(a + b_ + i) % 4], x + .5 + .6 * a, x + .85 + .6 * a, y + 2.84, y + 2.95, 3.5 + 1.3 * b_, 4.4 + 1.3 * b_, sans=("avant",))
    # ---- sol : dalle sombre autour de l'arène, joints, trois lignes de couleur qui mènent aux zones, lames du plancher
    g.anneau("Acier2", (0, CY), 26, 30.2, .03, angs(0, 2 * PI, 40)); g.anneau("LED", (0, CY), 30.2, 30.45, .05, angs(0, 2 * PI, 40))
    for y in range(22, 158, 17): g.hz("Sol2", -36, 45, y, y + .14, .015)
    for x in (-34, -17, 17, 34): g.hz("Sol2", x, x + .14, 10, 157, .015)
    def ligne(m, *pts):
        for (a, b), (c_, d) in zip(pts, pts[1:]):
            if a == c_: g.hz(m, a - .3, a + .3, min(b, d) - .3, max(b, d) + .3, .055)
            else: g.hz(m, min(a, c_) - .3, max(a, c_) + .3, b - .3, b + .3, .055)
    ligne("LED", (11, 12), (11, 36), (39, 36), (39, 156)); ligne("Ambre", (-11, 12), (-11, 36), (-35, 36), (-35, 150)); ligne("Vert", (-12.2, 12), (-12.2, 34.6), (-33.8, 34.6), (-33.8, 157))
    return g


def cyber():
    """La couche machine : gardiens mécas, bras robotisés, capsules de recharge, acier, câbles et turbines."""
    g = T(); CY = 93; V = Vector
    def tronc(m, c, z0, z1, b0, b1, dec=(0, 0)):             # bloc évasé : dessous b0 (l, p), dessus b1, décalé de dec
        q = lambda b, z, d: [V((c[0] + d[0] + sx * b[0] / 2, c[1] + d[1] + sy * b[1] / 2, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        a, b = q(b0, z0, (0, 0)), q(b1, z1, dec); mid = sum(a + b, V()) / 8
        for f in (a, b, *[[a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]] for k in range(4)]): g.face(m, f, sum(f, V()) / 4 - mid)
    def rotule(m, p, axe, r, l, n=10):                       # articulation : cylindre court avec ses deux flasques
        axe = V(axe).normalized(); a, b = V(p) - axe * l / 2, V(p) + axe * l / 2; g.tube(m, a, b, r, n)
        u = axe.cross(V((0, 0, 1)) if abs(axe.z) < .9 else V((1, 0, 0))).normalized(); w = axe.cross(u)
        for c, d, k, mm in ((a, -axe, 1, m), (b, axe, 1, m), (a - axe * .03, -axe, .5, "Acier"), (b + axe * .03, axe, .5, "Acier")): g.face(mm, [c + (u * math.cos(t) + w * math.sin(t)) * r * k for t in angs(0, 2 * PI, n)[:-1]], d)
    def bras(pts, axe, e, feu, coul="Robot"):                # bras robotisé : base, segments, vérins, projecteur au bout
        x, y, z = pts[0]
        for k, (p, q) in enumerate(zip(pts, pts[1:])):
            p, q = V(p), V(q); f = e * (1 - .2 * k); g.tube(coul if k % 2 == 0 else "Acier", p, q, f * .55, 6); g.tube("Acier", p + V((0, 0, f * .8)), p.lerp(q, .7) + V((0, 0, f * .75)), f * .18, 4); g.tube("Cadre", p - V((0, 0, f * .7)), q - V((0, 0, f * .6)), f * .13, 4)
        for k, p in enumerate(pts): rotule("Acier2" if k else "Cadre", p, axe, e * (1 - .15 * k), e * (1.9 - .25 * k))
        p, d = V(pts[-1]), (V(pts[-1]) - V(pts[-2])); d.z = -abs(d.length); d.normalize()
        g.tube("Cadre", p, p + d * e * 1.6, e * .7, 8); u = d.orthogonal().normalized(); w = d.cross(u); g.face(feu, [p + d * e * 1.62 + (u * math.cos(t) + w * math.sin(t)) * e * .62 for t in angs(0, 2 * PI, 8)[:-1]], d)
    # ---- deux gardiens mécas de 28 studs, sabre d'énergie planté devant eux, de part et d'autre du fond
    for s in (-1, 1):
        cx, cy = s * 58.5, 170.5; c = lambda dx, dy=0: (cx + dx, cy + dy)
        g.b("Acier2", cx - 8, cx + 8, cy - 5.5, cy + 6, 0, 1.6, sans=("bas",)); g.b("Violet", cx - 8.05, cx + 8.05, cy - 5.55, cy + 6, 1, 1.25, sans=("arriere",))
        for e in (-1, 1):
            tronc("Acier2", c(e * 2.6, -.8), 1.6, 2.9, (3, 5), (2.4, 3.6)); tronc("Acier", c(e * 2.6), 2.9, 7.6, (2, 2.2), (2.8, 2.8)); g.b("Cuivre", cx + e * 2.6 - 1.2, cx + e * 2.6 + 1.2, cy - 1.75, cy - 1.3, 6.7, 8.5)
            tronc("Cadre", c(e * 2.5), 7.6, 12, (2, 2), (2.6, 2.6)); g.b("Violet", cx + e * 2.6 - .15, cx + e * 2.6 + .15, cy - 1.45, cy - 1.1, 3.4, 6.4)
            for k in range(3): tronc("Laque" if k % 2 == 0 else "Acier2", c(e * (3 + .25 * k), -1.2), 11.6 - 1.7 * k, 13.2 - 1.7 * k, (3.6 + .2 * k, 1), (3.2, .8))   # tassettes
            for k in range(4): tronc("Laque" if k % 2 == 0 else "Acier2", c(e * (6.2 + .28 * k)), 20.6 - 1.45 * k, 22.3 - 1.45 * k, (3.3, 4.4), (2.8, 3.8), (-e * .3, 0))   # épaulières
            g.b("Ambre", *sorted((cx + e * 4.7, cx + e * 7.4)), cy - 2.35, cy - 2.1, 21.2, 21.45)
            A_, B_, C_ = V((cx + e * 5.6, cy, 20)), V((cx + e * 6.6, cy - 1.6, 14.8)), V((cx + e * .7, cy - 5, 13.6))
            g.tube("Cadre", A_, B_, 1, 6); g.tube("Acier", B_, C_, .95, 6); rotule("Cuivre", B_, (1, 0, 0), 1.25, 2.4, 8); g.b("Acier2", cx + e * .7 - .8, cx + e * .7 + .8, cy - 5.9, cy - 4.3, 12.6 + (e > 0) * 1.5, 14.2 + (e > 0) * 1.5)
            g.tube("Cadre", (cx + e * 1.4, cy + 1.8, 22.6), (cx + e * 3.6, cy + 2.4, 17), .25, 5); g.tube("Cuivre", (cx + e * 1, cy + 1.9, 22.8), (cx + e * 2.8, cy + 2.6, 15), .2, 5)
            g.tube("Or", (cx + e * .5, cy - 1.7, 26.2), (cx + e * 1.9, cy - 2, 28.2), .22, 4); g.tube("Or", (cx + e * 1.9, cy - 2, 28.2), (cx + e * 2.2, cy - 1.9, 30.4), .15, 4)   # cornes
            g.b("Violet", *sorted((cx + e * .25, cx + e * 1)), cy - 1.52, cy - 1.4, 24.5, 24.85)      # yeux
        tronc("Cadre", c(0), 12, 14.4, (6, 3.2), (4.4, 2.8)); tronc("Acier", c(0), 14.4, 21.8, (5, 3.4), (8.6, 4.4)); tronc("Laque", c(0, -1.9), 15.4, 21, (3.6, .8), (6, 1.2), (0, -.4)); g.b("Or", cx - 3, cx + 3, cy - 2.6, cy + 1.8, 12.6, 13.2)
        rotule("Cadre", (cx, cy - 2.6, 18.6), (0, 1, 0), 1.35, .9, 12)
        g.face("Violet", [(cx + .95 * math.cos(t), cy - 3.12, 18.6 + .95 * math.sin(t)) for t in angs(0, 2 * PI, 12)[:-1]], AV)
        tronc("Cadre", c(0), 21.8, 23.2, (2, 2), (1.8, 1.8)); tronc("Acier2", c(0), 23.2, 25.6, (2.2, 2.4), (2.7, 2.8)); tronc("Laque", c(0, -1.35), 23.2, 24.3, (1.3, .5), (1.9, .5))
        tronc("Acier", c(0, .1), 25.4, 26, (4.8, 4.8), (3.4, 3.6)); tronc("Acier", c(0, .1), 26, 27.4, (3.4, 3.6), (1.6, 1.8)); tronc("Acier2", c(0, 1.6), 22.6, 25.4, (4.4, .8), (3.8, .8))
        g.b("Bois2", cx - .4, cx + .4, cy - 5.5, cy - 4.7, 11.6, 16.8); g.b("Or", cx - 1.3, cx + 1.3, cy - 5.9, cy - 4.3, 11.1, 11.6); g.b("Violet", cx - .5, cx + .5, cy - 5.2, cy - 5, 1.6, 11.1); g.b("Acier", cx - .7, cx - .5, cy - 5.25, cy - 4.95, 1.6, 11.1)
    # ---- deux grands bras robotisés qui éclairent et filment l'arène
    for s in (-1, 1):
        x, y = s * 34, 68; g.cylindre("Acier2", x, y, 0, 1, 3.4, 12); g.cylindre("Cadre", x, y, 1, 2.6, 2.4, 12); g.cylindre("Ambre", x, y, 1.9, 2.2, 2.45, 12)
        bras([(x, y, 3.6), (x + s * 3.4, y - 2.4, 12.6), (x - s * 5.5, y + 5, 19.5), (x - s * 11, y + 9.4, 17.4)], (.6, .8 * s, 0), 1.35, "Blanc")
        for k in range(6): t = 2 * PI * k / 6; g.cylindre("Acier", x + 2.9 * math.cos(t), y + 2.9 * math.sin(t), 1, 1.2, .22, 6)
    # ---- box : rail d'acier et un bras de maintenance par mannequin, socle lumineux
    g.b("Acier", 67.2, 68.2, 13, 163, 11.5, 12.1)
    for i in range(10):
        y = 20.5 + 15 * i + 5.4; g.b("Acier2", 66.6, 68.3, y - .9, y + .9, 10.8, 12.3); bras([(66.4, y, 11), (63.6, y - .6, 13), (61.6, y - 2.6, 9.6)], (0, 1, 0), .5, "LED")
        g.anneau("LED", (62, 20.5 + 15 * i), 2.1, 2.35, .36, angs(0, 2 * PI, 14)); g.tube("Cadre", (68, 20.5 + 15 * i - 2, 9), (63.6, 20.5 + 15 * i - 1.2, .5), .14, 4)
    # ---- cercles d'esquive : plaque d'acier, crans, quatre bornes émettrices
    for i in range(4):
        c = (-51, 43 + 36 * i); g.anneau("Acier2", c, 2, 4.6, .13, angs(0, 2 * PI, 16)); g.anneau("Violet", c, 4.6, 4.8, .15, angs(0, 2 * PI, 16))
        for k in range(4):
            t = PI / 4 + k * PI / 2; x, y = c[0] + 16.2 * math.cos(t), c[1] + 16.2 * math.sin(t); tronc("Acier2", (x, y), 0, 2.6, (1.7, 1.7), (1.1, 1.1)); g.b("Ambre", x - .57, x + .57, y - .57, y + .57, 2.6, 2.9, sans=("bas",))
    # ---- arène : seize mâchoires d'acier avec projecteur
    for k in range(16):
        t = 2 * PI * (k + .5) / 16; n = V((math.cos(t), math.sin(t), 0)); u = V((-n.y, n.x, 0)); o = V((0, CY, 0))
        P = lambda a, b, z: o + n * a + u * b + V((0, 0, z))
        g.face("Acier2", [P(24.2, -1.5, 1.5), P(24.2, 1.5, 1.5), P(26.6, 2, 1.5), P(26.6, -2, 1.5)], HT); g.face("Acier2", [P(26.6, -2, 1.5), P(26.6, 2, 1.5), P(27.4, 2.3, 0), P(27.4, -2.3, 0)], n); g.face("Acier2", [P(24.2, -1.5, 1.2), P(24.2, 1.5, 1.2), P(24.2, 1.5, 1.5), P(24.2, -1.5, 1.5)], -n)
        for e in (-1, 1): g.face("Acier2", [P(24.2, e * 1.5, 1.2), P(24.2, e * 1.5, 1.5), P(26.6, e * 2, 1.5), P(27.4, e * 2.3, 0), P(26, e * 1.9, 0)], u * e)
        g.face("LED" if k % 2 else "Violet", [P(24.8, -.7, 1.53), P(24.8, .7, 1.53), P(25.3, .7, 1.53), P(25.3, -.7, 1.53)], HT)
    # ---- poteaux gainés d'acier, trait de lumière ; câbles et tuyaux de cuivre le long des murs
    for s in (-1, 1):
        for i in range(11):
            y = 9.8 + i * 16.7; x = s * (X - .9); tronc("Acier2", (x, y), 0, 12.6, (2.6, 2.8), (2.2, 2.2)); g.b("Violet" if i % 2 else "LED", *sorted((s * (X - 2.35), s * (X - 2.1))), y - .14, y + .14, 2, 11.6)
            tronc("Acier", (x, y), 12.6, 13.2, (2.7, 2.7), (2.7, 2.7)); tronc("Acier", (x, y), 40, 41.4, (2.4, 2.4), (3.6, 3.6))
        for z, rr, m in ((35.4, .5, "Cuivre"), (36.8, .35, "Acier"), (37.7, .25, "Cadre")): g.tube(m, (s * (X - 2.4), Y0, z), (s * (X - 2.4), Y1, z), rr, 6)
        for i in range(10):                                  # faisceaux de câbles qui pendent entre les fermes
            y0, y1 = 9.8 + 16.7 * i, 26.5 + 16.7 * i; Q = [(s * (X - 3.2), y0 + (y1 - y0) * u, 39.5 - 9 * u * (1 - u)) for u in (0, .25, .5, .75, 1)]
            for p, q in zip(Q, Q[1:]): g.tube("Cadre", p, q, .16, 3)
    # ---- torii : colliers d'acier boulonnés, liserés de lumière, câbles qui descendent dans le sol
    for s in (-1, 1):
        x = 13 * s; g.cylindre("Acier2", x, 60, 1.6, 2.9, 1.5, 10); g.cylindre("Acier", x, 60, 9, 11, 1.32, 10); g.cylindre("Violet", x, 60, 9.8, 10.2, 1.38, 10); g.cylindre("Acier2", x, 60, 15.5, 16.4, 1.35, 10); g.b("Acier", *sorted((s * 14.6, s * 16.2)), 59.1, 60.9, 15.8, 17.8)
        for d in (-.5, .5): g.tube("Cadre", (x + s * 1.35, 60 + d, 15.8), (x + s * 1.75, 60 + d, 1.6), .16, 4)
    g.b("Violet", -11.7, 11.7, 59.2, 60.8, 15.8, 16, sans=("haut",)); g.b("Violet", -10, 10, 58.98, 59.1, 22.2, 22.4)
    for s, cy in ((-1, 47), (1, 50)):                        # bacs des jardins : cornières d'acier et trait violet
        cx = 24 * s; a, b, c, d = cx - 9.55, cx + 9.55, cy - 9.05, cy + 7.05
        for q in ((a, b, c, c + .1), (a, b, d - .1, d), (a, a + .1, c, d), (b - .1, b, c, d)): g.b("Violet", *q, .35, .55)
        for x in (a, b):
            for y in (c, d): g.b("Acier", x - .5, x + .5, y - .5, y + .5, 0, 1.5, sans=("bas",))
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
    # ---- allée : plaques d'acier striées de part et d'autre du tapis
    for x in (-10.8, 9.3):
        for k in range(6): g.b("Acier2", x, x + 1.5, 10.4 + 8 * k, 17.8 + 8 * k, 0, .12, sans=("bas",))
    return g


def construire():
    coll = collection(COLL)
    res = []
    for nom, f in (("Facade_", facade), ("Hall_", hall), ("Toit_", toit), ("Deco_", deco), ("Cyber_", cyber)):
        r = objets(f(), nom, coll); n = sum(len(p.vertices) - 2 for o in r for p in o.data.polygons)
        print(nom, n, "triangles,", len(r), "pièces ; max", max((sum(len(p.vertices) - 2 for p in o.data.polygons), o.name) for o in r)); res += r
    return res


def nom_neon(cr):
    """ENTRAÎNEMENT en tubes, sur le nez de l'auvent (l'accent circonflexe est ajouté au I)."""
    gr, l = _E["tubes_ligne"]("ENTRAINEMENT", .32, _E["F"]["SHEAR"])
    obj, _ = _E["lettres"]("Nom", gr, .11, materiau("Blanc"), cr, 0)
    for o in obj: o.location = (0, -8.4, 27.7)
    x = [sum(v.co.x for v in o.data.vertices) / len(o.data.vertices) for o in obj][5] + .25
    h = T(); a, b, c = (x - .6, -8.3, 31.2), (x, -8.3, 31.8), (x + .6, -8.3, 31.2); h.tube("Blanc", a, b, .11, 6); h.tube("Blanc", b, c, .11, 6)
    return obj + objets(h, "Nom_Accent_", cr)


def texte(cr, t, pos, taille, m, rot=(PI / 2, 0, 0), police="YuGothB.ttc"):
    c = bpy.data.curves.new("Apercu", "FONT"); c.body = t; c.size = taille; c.align_x = c.align_y = "CENTER"
    c.font = bpy.data.fonts.load("C:/Windows/Fonts/" + police, check_existing=True); c.materials.append(materiau(m))
    o = bpy.data.objects.new("Apercu_" + t, c); o.location, o.rotation_euler = pos, rot; cr.objects.link(o); return o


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
    texte(cr, "訓練所", (0, -1.6, 50), 11.5, "Violet"); texte(cr, "FRAPPE  ·  ESQUIVE  ·  DÉFIS", (0, -1.6, 41), 2.8, "Blanc", police="segoeuib.ttf")
    for i, c in enumerate("訓練所"): texte(cr, c, (35.3, -5.5, 41.5 - 9.5 * i), 3.6, "Ambre")
    texte(cr, "RECORDS", (0, Y1 - 2.2, 28.4), 3.6, "Violet", police="segoeuib.ttf")
    for i, t in enumerate(("1.  S   4 820", "2.  A   4 310", "3.  A   3 975")): texte(cr, t, (0, Y1 - 2.2, 25 - 3.1 * i), 2.5, "Blanc", police="segoeuib.ttf")
    for i in range(10): texte(cr, "LIBRE" if i in (3, 7) else f"DPS {38 + 17 * i}", (68, 20.5 + 15 * i, 15), 2.2, "LED", (PI / 2, 0, -PI / 2), "segoeuib.ttf")
    for i, c in enumerate("心技体速勇"): texte(cr, c, (67.65, 25.8 + 33.4 * i, 25.5), 5, "Blanc", (PI / 2, 0, -PI / 2))   # esprit, technique, corps, vitesse, courage
    for pos, rot in (((0, 84.9, 28), 0), ((8.1, 93, 28), PI / 2), ((-8.1, 93, 28), -PI / 2)): texte(cr, "闘", (pos[0], pos[1], pos[2]), 5.5, "Violet", (PI / 2, 0, rot))
    texte(cr, "道", (0, 58.95, 19.3), 2.1, "Fond")
    for x, c in ((-42.5, "静"), (42.5, "動")): texte(cr, c, (x, Y1 - 1.85, 27), 4.4, "Fond")   # le calme, le mouvement
    texte(cr, "DÉFIS", (20, 31.1, 6.1), 1.7, "Ambre", police="segoeuib.ttf")
    las = T()
    for i in (0, 2, 4):
        for z in (1.5, 3.5, 5.5, 7.5): las.tube("Violet", (-28 + 14 * i, 158, z), (-28 + 14 * i, 174, z), .12, 4)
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
    for i in range(10):
        perso(62, 20.5 + 15 * i, 90, "LED", .6)
        if i not in (3, 7): perso(57, 20.5 + 15 * i, -90, "Beton", .3)
    for i in range(4): perso(-51, 43 + 36 * i, 0, "Banniere", .1)
    for a in ((-51, 34, 0, "Beton", .1), (-44, 86, 60, "Beton", .1), (-6, 93, -90, "Beton", 1.2), (6, 93, 90, "Banniere", 1.2), (-9, 125, 180, "Beton", 1.6), (4, 128.8, 180, "Beton", 3.2), (14, 130, 160, "Beton", 3.2),
              (0, 166, -90, "Beton", .1), (20, 27, 0, "Beton", 0), (-4, 4, 0, "Beton", 0), (9, -14, 10, "Beton", 0), (-15, -24, -20, "Beton", 0), (3, -47, 0, "Beton", 0)): perso(*a)
    def lum(n, typ, e, pos, coul, taille=10, cible=None):
        l = bpy.data.lights.new("Centre_" + n, typ); l.energy, l.color = e, _lin(coul)[:3]
        if typ == "AREA": l.size = taille
        o = bpy.data.objects.new("Centre_" + n, l); o.location = pos; cr.objects.link(o)
        if cible: o.rotation_euler = (Vector(cible) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    lum("Lune", "SUN", .5, (0, 0, 90), "8FA8FF", cible=(20, 40, 0))
    lum("Facade", "AREA", 26000, (0, -42, 40), "8E8CFF", 40, (0, 0, 28)); lum("Auvent", "AREA", 5000, (0, -4, 25), "FFD9A8", 22, (0, -5, 0))
    for y in (30, 72, 114, 156):
        for x in (-42, 42): lum("Hall", "AREA", 9000, (x, y, 37), "FFE6CC" if x > 0 else "C9D6FF", 26, (x, y, 0))
    for y in (30, 63, 97, 130, 160):
        for x in (-66, 66): lum("Papier", "AREA", 900, (x, y, 6), "FFC98A", 8, (0, y, 3))
    for x in (-50, 50): lum("Gardien", "AREA", 3800, (x, 150, 20), "D8CCFF", 8, (x * 1.16, 170, 15))
    for x, y in ((-24, 44), (24, 47)): lum("Jardin", "POINT", 900, (x, y - 4, 5), "B79AFF")
    lum("Fresque", "AREA", 7000, (-46, 90, 34), "CFC6FF", 50, (-70, 90, 20))
    lum("Arene", "AREA", 14000, (0, 93, 23), "E4DBFF", 20, (0, 93, 0))
    cam = bpy.data.objects.new("Centre_Cam", bpy.data.cameras.new("Centre_Cam")); cr.objects.link(cam); sc.camera = cam; cam.data.clip_end = 2000
    sc.render.resolution_x, sc.render.resolution_y = 1700, 1000
    if not getattr(sc, "compositing_node_group", None): _F["_halo"](sc)
    viser("rue")


VUES = {"rue": ((3, -92, 8), (0, 0, 28), 26), "esplanade": ((-30, -37, 7), (6, 0, 27), 17), "entree": ((4, 10, 10), (-2, 93, 10), 18),
        "arene": ((-30, 62, 14), (14, 110, 5), 20), "box": ((38, 52, 8), (64, 120, 8), 20), "esquive": ((-20, 22, 12), (-54, 90, 5), 20), "jardin": ((-7, 24, 6), (-22, 58, 9), 20), "fresque": ((22, 104, 11), (-70, 88, 17), 20), "fond": ((22, 132, 9), (58, 178, 9), 22), "tambour": ((-34, 40, 8), (-60, 10, 8), 22), "gardien": ((34, 138, 7), (58, 171, 16), 20), "bras": ((10, 72, 8), (42, 74, 12), 20), "capsules": ((36, 40, 9), (54, 8, 10), 24), "accueil": ((6, 52, 8), (-14, 8, 9), 18), "dash": ((-44, 146, 9), (10, 170, 6), 20)}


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
