# Gratte-ciel de la ville haute (au loin autour du Nexus), ambiance de nuit façon Blade Runner.
# A lancer dans Blender (fichier Riftborn-modeles\nexus\tours\tours.blend, copie du rig R6) :
#   exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn-nexus-blender\tools\blender_tours.py", encoding="utf-8").read())
#   construire_tours()
#
# 1 unité = 1 stud. Chaque tour est posée au sol en (x, 0, 0), sa façade principale vers -Y (Roblox +Z).
# Peu de triangles (jeu Roblox, tours vues de loin et répétées) : boîtes sans biseaux, fenêtres allumées
# regroupées en bandes horizontales (une bande = 2 triangles), rien sur les faces cachées (dessous).
#
# Pièces par tour (une MeshPart chacune, pas de texture : la couleur se règle dans Roblox, par tour) :
#   TourN_Corps      volumes à étages en retrait, couronne, antenne   (SmoothPlastic sombre)
#   TourN_FenetresA  fenêtres allumées, la plupart                    (Neon, blanc bleuté ou ambre)
#   TourN_FenetresB  fenêtres d'une 2e couleur, plus rares            (Neon, rose ou cyan)
#   TourN_Neon       arêtes et bandeaux lumineux des étages           (Neon, cyan, rose ou violet)
import bpy, bmesh, math, random
from mathutils import Vector

COLL = "Tours"
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\tours"
ETAGE = 4.0        # hauteur d'un étage
COL = 3.2          # largeur d'une travée de fenêtre
H_FEN = 2.3        # hauteur d'une fenêtre
DECOL = 0.06       # les fenêtres sont posées juste devant la façade

# (largeur, profondeur, [ (hauteur du gradin, retrait) ... ], couronne, antenne)
TOURS = [
    (44, 44, [(150, 0), (70, 6), (40, 12)], "pointe", 30),
    (36, 52, [(210, 0), (60, 5)], "plate", 18),
    (56, 40, [(110, 0), (90, 7), (50, 14), (30, 19)], "gradins", 40),
    (32, 32, [(260, 0), (40, 4)], "pointe", 50),
    (50, 50, [(90, 0), (80, 8), (60, 15)], "plate", 0),
]


def _srgb(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (1.0,)


def mat_plat(nom, h, emission=0.0):
    m = bpy.data.materials.get(nom) or bpy.data.materials.new(nom)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    if emission:
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = _srgb(h)
        em.inputs["Strength"].default_value = emission
        nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    else:
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        b.inputs["Base Color"].default_value = _srgb(h)
        b.inputs["Roughness"].default_value = 0.4
        nt.links.new(b.outputs["BSDF"], out.inputs["Surface"])
    return m


def collection():
    c = bpy.data.collections.get(COLL)
    if not c:
        c = bpy.data.collections.new(COLL)
        bpy.context.scene.collection.children.link(c)
    return c


def vider():
    c = bpy.data.collections.get(COLL)
    if c:
        for o in list(c.objects):
            bpy.data.objects.remove(o, do_unlink=True)


def objet(nom, bm, mat):
    me = bpy.data.meshes.new(nom)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(nom, me)
    me.materials.append(mat)
    collection().objects.link(o)
    return o


def boite_bm(bm, x0, x1, y0, y1, z0, z1, dessous=False):
    v = [bm.verts.new((x, y, z)) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    # indices : 0..3 bas, 4..7 haut ; ordre x puis y
    faces = [(4, 5, 7, 6), (0, 1, 5, 4), (1, 3, 7, 5), (3, 2, 6, 7), (2, 0, 4, 6)]
    if dessous:
        faces.append((0, 2, 3, 1))
    for f in faces:
        bm.faces.new([v[i] for i in f])


def quad(bm, centre, u, v, demi_u, demi_v):
    a = centre - u * demi_u - v * demi_v
    b = centre + u * demi_u - v * demi_v
    c = centre + u * demi_u + v * demi_v
    d = centre - u * demi_u + v * demi_v
    bm.faces.new([bm.verts.new(p) for p in (a, b, c, d)])


def facade(bmA, bmB, rnd, origine, u, normale, largeur, z0, z1, pA, pB):
    """Fenêtres d'une façade : origine = milieu du bas de la façade, u = sens de la largeur."""
    n = int(largeur // COL) - 1
    if n < 1:
        return
    marge = (largeur - n * COL) / 2
    etages = int((z1 - z0 - 1) // ETAGE)
    up = Vector((0, 0, 1))
    for e in range(etages):
        zc = z0 + 1.5 + e * ETAGE + H_FEN / 2
        if rnd.random() < 0.12:
            continue  # étage tout éteint
        fort = rnd.random() < 0.15  # étage de bureaux tout allumé
        etat = []
        for k in range(n):
            r = rnd.random()
            if fort:
                etat.append("A" if r < 0.9 else None)
            else:
                etat.append("A" if r < pA else "B" if r < pA + pB else None)
        k = 0
        while k < n:
            if etat[k] is None:
                k += 1
                continue
            j = k
            while j + 1 < n and etat[j + 1] == etat[k]:
                j += 1
            xa = -largeur / 2 + marge + k * COL + 0.5
            xb = -largeur / 2 + marge + (j + 1) * COL - 0.5
            centre = origine + u * ((xa + xb) / 2) + normale * DECOL + up * zc
            quad(bmA if etat[k] == "A" else bmB, centre, u, up, (xb - xa) / 2, H_FEN / 2)
            k = j + 1


def tour(i, spec, x_pos, rnd, M):
    larg, prof, gradins, couronne, antenne = spec
    bmC, bmA, bmB, bmN = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    z = 0.0
    hw, hd = larg / 2, prof / 2
    pA = rnd.uniform(0.3, 0.45)
    pB = rnd.uniform(0.05, 0.1)
    for g, (h, retrait) in enumerate(gradins):
        w, d = hw - retrait, hd - retrait
        boite_bm(bmC, x_pos - w, x_pos + w, -d, d, z, z + h)
        cote = (
            (Vector((x_pos, -d, 0)), Vector((1, 0, 0)), Vector((0, -1, 0)), 2 * w),
            (Vector((x_pos + w, 0, 0)), Vector((0, 1, 0)), Vector((1, 0, 0)), 2 * d),
            (Vector((x_pos, d, 0)), Vector((-1, 0, 0)), Vector((0, 1, 0)), 2 * w),
            (Vector((x_pos - w, 0, 0)), Vector((0, -1, 0)), Vector((-1, 0, 0)), 2 * d),
        )
        for o, u, nrm, L in cote:
            facade(bmA, bmB, rnd, o, u, nrm, L, z, z + h, pA, pB)
        # bandeau lumineux en haut du gradin, arêtes verticales du dernier gradin
        zb = z + h - 0.8
        boite_bm(bmN, x_pos - w - 0.15, x_pos + w + 0.15, -d - 0.15, d + 0.15, zb, zb + 0.5, dessous=True)
        if g == len(gradins) - 1:
            for sx in (-1, 1):
                for sy in (-1, 1):
                    cx, cy = x_pos + sx * (w + 0.1), sy * (d + 0.1)
                    boite_bm(bmN, cx - 0.25, cx + 0.25, cy - 0.25, cy + 0.25, z + 2, z + h - 1)
        z += h
    w, d = hw - gradins[-1][1], hd - gradins[-1][1]
    if couronne == "pointe":
        # pyramide tronquée qui finit en flèche
        bm = bmC
        b = [bm.verts.new((x_pos + sx * w, sy * d, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        t = [bm.verts.new((x_pos + sx * w * 0.35, sy * d * 0.35, z + w * 0.9)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for k in range(4):
            l = (k + 1) % 4
            bm.faces.new((b[k], b[l], t[l], t[k]))
        bm.faces.new(t)
        z += w * 0.9
        w, d = w * 0.35, d * 0.35
    elif couronne == "gradins":
        for k in range(3):
            w2, d2 = w * (0.8 - k * 0.2), d * (0.8 - k * 0.2)
            boite_bm(bmC, x_pos - w2, x_pos + w2, -d2, d2, z, z + 6)
            boite_bm(bmN, x_pos - w2 - 0.15, x_pos + w2 + 0.15, -d2 - 0.15, d2 + 0.15, z + 5.2, z + 5.6, dessous=True)
            z += 6
        w, d = w * 0.4, d * 0.4
    else:
        # toit plat avec édicule technique
        boite_bm(bmC, x_pos - w * 0.5, x_pos + w * 0.2, -d * 0.4, d * 0.5, z, z + 8)
        z += 8
    if antenne:
        boite_bm(bmC, x_pos - 0.6, x_pos + 0.6, -0.6, 0.6, z, z + antenne)
        boite_bm(bmN, x_pos - 0.9, x_pos + 0.9, -0.9, 0.9, z + antenne, z + antenne + 1.8, dessous=True)
    for bm in (bmC, bmN):  # volumes fermés : normales vers l'extérieur (les fenêtres sont déjà bien tournées)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    objs = [objet(f"Tour{i}_Corps", bmC, M["corps"]),objet(f"Tour{i}_FenetresA", bmA, M["fenA"]),
            objet(f"Tour{i}_FenetresB", bmB, M["fenB"]), objet(f"Tour{i}_Neon", bmN, M["neon"])]
    return objs


def construire_tours(graine=12):
    rnd = random.Random(graine)
    vider()
    M = {
        "corps": mat_plat("Tour_Corps", "14162A"),
        "fenA": mat_plat("Tour_FenA", "DCEBFF", 4.0),
        "fenB": mat_plat("Tour_FenB", "FF4FD8", 5.0),
        "neon": mat_plat("Tour_Neon", "5CE1FF", 6.0),
    }
    res = []
    x = 0.0
    for i, spec in enumerate(TOURS, start=1):
        res += tour(i, spec, x, rnd, M)
        x += spec[0] + 30
    tot = 0
    for o in res:
        t = sum(len(p.vertices) - 2 for p in o.data.polygons)
        tot += t
        print(o.name, t)
    print("total", tot)
    return res


def exporter_tours():
    """Une tour à la fois ramenée à l'origine (pied au milieu), export FBX unique, centres en JSON."""
    import os, json
    c = bpy.data.collections[COLL]
    centres = {}
    for o in c.objects:
        bb = [o.matrix_world @ Vector(v) for v in o.bound_box]
        lo = [min(p[k] for p in bb) for k in range(3)]
        hi = [max(p[k] for p in bb) for k in range(3)]
        centres[o.name] = {"centre": [(lo[k] + hi[k]) / 2 for k in range(3)], "taille": [hi[k] - lo[k] for k in range(3)],
                           "triangles": sum(len(p.vertices) - 2 for p in o.data.polygons)}
    # pied de chaque tour (pour la pose dans Roblox) : x de la tour dans Blender
    x = 0.0
    pieds = {}
    for i, spec in enumerate(TOURS, start=1):
        pieds[f"Tour{i}"] = [x, 0, 0]
        x += spec[0] + 30
    bpy.ops.object.select_all(action="DESELECT")
    for o in c.objects:
        o.select_set(True)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, "tours.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, "tours.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": centres, "pieds": pieds}, f, indent=1)
    print(chemin, os.path.getsize(chemin))


# --- panneaux de fenêtres de nuit pour les façades de fond des immeubles du Nexus ---------------------------
# Une MeshPart par façade (Neon, teinte de l'immeuble), étirée à la taille de la façade dans Roblox.
# Panneau de référence : 12 de large, 10 étages de 6 (60 de haut), 3 fenêtres par étage aux places du kit
# (x = -4, 0, 4 ; 2,2 × 2,6 ; centre à 3 au-dessus du plancher). Plan XZ, tourné vers -Y. Pivot au centre.
def construire_facades(graine=21, n=3):
    rnd = random.Random(graine)
    m = mat_plat("Facade_Fen", "DCEBFF", 4.0)
    res = []
    for v in range(1, n + 1):
        bm = bmesh.new()
        for e in range(10):
            if rnd.random() < 0.15:
                continue
            for bx in (-4, 0, 4):
                if rnd.random() < 0.6:
                    quad(bm, Vector((bx, 0, -30 + e * 6 + 3.0)), Vector((1, 0, 0)), Vector((0, 0, 1)), 1.1, 1.3)
        for cx in (-6, 6):  # coins minuscules : la boîte fait toujours 12 × 60, l'étirement tombe juste
            for cz in (-30, 30):
                quad(bm, Vector((cx - math.copysign(0.01, cx), 0, cz - math.copysign(0.01, cz))), Vector((1, 0, 0)), Vector((0, 0, 1)), 0.01, 0.01)
        o = objet(f"FacadeNuit{v}", bm, m)
        o.location.x = 400 + v * 20
        res.append(o)
        print(o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), "triangles")
    return res
