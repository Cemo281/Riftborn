# Fontaine à sec, cristal de faille et ses 3 anneaux (place du Nexus), modélisés dans Blender.
# A lancer dans Blender (fichier Riftborn-modeles\nexus\fontaine\fontaine.blend, copie du rig R6) :
#   exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn-nexus-blender\tools\blender_fontaine.py", encoding="utf-8").read())
#   construire_fontaine()
#
# Reprend les aides et les matières de tools/blender_escalier.py (même style, mêmes réglages de cuisson).
# 1 unité = 1 stud. Origine = centre de la place au sol (Roblox : C = (-2000, 100, 0)). Blender Z = hauteur.
# Cotes de la maquette (tools/map/nexus.luau, section 1) : bassin r 8,6 à 10,4, haut 2 ; socle de 5 de côté, haut 5,2 ;
# cristal de 7 × 22 × 7 centré à 20 de haut ; anneaux de 18, 22 et 26 de diamètre, à plat (Roblox les incline).
#
# Peu de triangles (jeu Roblox) : pas de biseaux en géométrie, polygones à 8 ou 12 côtés, anneaux à 32 segments.
#
# Objets exportés (un MeshPart chacun) :
#   Fontaine_Pierre     bassin, margelle, socle fendu, becs rouillés, blocs tombés ; texture cuite
#   Fontaine_Faille     fissures violettes du socle (Neon)
#   Cristal_Coeur       grand éclat (Neon violet)     Cristal_Eclats   2 petits éclats (Neon magenta)
#   Anneau1/2/3         anneaux néon (cyan, bleu, violet), centrés     Anneau1/2/3_Attaches  attaches en métal
import bpy, bmesh, math, random
from mathutils import Vector, Matrix

exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn-nexus-blender\tools\blender_escalier.py", encoding="utf-8").read())
COLL = "Fontaine"
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\fontaine"
TEXTURES = ("Fontaine_Pierre",)
Y_CRISTAL = 20.0
ANNEAUX = ((18, "5CE1FF"), (22, "2E8BFF"), (26, "8A3FFF"))


def couronne_poly(nom, n, r_in, r_out, z0, z1, mat, garder=None, decal=0.0):
    """Couronne à n pans (pans plats), de z0 à z1. garder(i) -> None (pan absent) ou (z0, z1) propres au pan."""
    bm = bmesh.new()
    for i in range(n):
        h = (z0, z1) if garder is None else garder(i)
        if h is None:
            continue
        a, b = h
        a0 = 2 * math.pi * i / n + decal
        a1 = 2 * math.pi * (i + 1) / n + decal
        pts = []
        for r in (r_in, r_out):
            for ang in (a0, a1):
                pts.append((r * math.cos(ang), r * math.sin(ang)))
        # pts : in0, in1, out0, out1
        v = {}
        for k, (x, y) in enumerate(pts):
            v[(k, 0)] = bm.verts.new((x, y, a))
            v[(k, 1)] = bm.verts.new((x, y, b))
        quads = [((0, 1), (1, 1), (3, 1), (2, 1)),  # dessus
                 ((2, 0), (3, 0), (1, 0), (0, 0)),  # dessous
                 ((2, 0), (2, 1), (3, 1), (3, 0)),  # extérieur
                 ((1, 0), (1, 1), (0, 1), (0, 0)),  # intérieur
                 ((0, 0), (0, 1), (2, 1), (2, 0)),  # bout a0
                 ((3, 0), (3, 1), (1, 1), (1, 0))]  # bout a1
        for q in quads:
            bm.faces.new([v[k] for k in q])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return objet(nom, bm, mat)


def colonne(nom, n, r, z0, z1, mat, decal=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r, depth=z1 - z0)
    o = objet(nom, bm, mat)
    o.location = (0, 0, (z0 + z1) / 2)
    o.rotation_euler = (0, 0, decal)
    return o


def eclat(nom, longueur, rayon, pointe, mat, rnd, n=6):
    """Cristal : prisme à n pans, pointu aux deux bouts, un peu irrégulier. Axe = Z, centré."""
    bm = bmesh.new()
    h = longueur / 2 - pointe
    bas = [bm.verts.new((rayon * rnd.uniform(0.85, 1.1) * math.cos(2 * math.pi * i / n), rayon * rnd.uniform(0.85, 1.1) * math.sin(2 * math.pi * i / n), -h + rnd.uniform(-0.6, 0.6))) for i in range(n)]
    haut = [bm.verts.new((v.co.x * rnd.uniform(0.85, 1.0), v.co.y * rnd.uniform(0.85, 1.0), h + rnd.uniform(-0.8, 0.8))) for v in bas]
    p_bas = bm.verts.new((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), -longueur / 2))
    p_haut = bm.verts.new((rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), longueur / 2))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bas[i], bas[j], haut[j], haut[i]))
        bm.faces.new((haut[i], haut[j], p_haut))
        bm.faces.new((bas[j], bas[i], p_bas))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return objet(nom, bm, mat)


def anneau_segmente(nom, rayon, ep, mat, n=32, trous=(7, 15, 23, 31)):
    """Anneau plat (plan XY) à section carrée, coupé de petites brèches. Renvoie aussi les angles des brèches."""
    bm = bmesh.new()
    def section(ang):
        c, s = math.cos(ang), math.sin(ang)
        pts = [(rayon - ep / 2, -ep / 2), (rayon + ep / 2, -ep / 2), (rayon + ep / 2, ep / 2), (rayon - ep / 2, ep / 2)]
        return [bm.verts.new((r * c, r * s, z)) for r, z in pts]
    breches = []
    i = 0
    while i < n:
        if i in trous:
            breches.append(2 * math.pi * (i + 0.5) / n)
            i += 1
            continue
        # tronçon continu jusqu'à la prochaine brèche
        j = i
        while j + 1 < n and (j + 1) not in trous:
            j += 1
        secs = [section(2 * math.pi * (k + (0.08 if k == i else 0)) / n) for k in range(i, j + 1)]
        secs.append(section(2 * math.pi * (j + 1 - 0.08) / n))
        for a, b in zip(secs, secs[1:]):
            for k in range(4):
                l = (k + 1) % 4
                bm.faces.new((a[k], b[k], b[l], a[l]))
        bm.faces.new(list(reversed(secs[0])))
        bm.faces.new(secs[-1])
        i = j + 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return objet(nom, bm, mat), breches


def fissure_verticale(nom, r_face, ang, z0, z1, M, rnd, liste, larg=0.28):
    """Fissure lumineuse sur une face de la colonne octogonale (à l'angle ang), en zigzag de z0 à z1."""
    c, s = math.cos(ang), math.sin(ang)
    tang = Vector((-s, c, 0))
    nrm = Vector((c, s, 0))
    z = z0
    off = 0.0
    k = 0
    while z < z1:
        dz = rnd.uniform(0.5, 0.9)
        off2 = max(-0.9, min(0.9, off + rnd.uniform(-0.45, 0.45)))
        p = nrm * (r_face + 0.03) + tang * off + Vector((0, 0, z))
        q = nrm * (r_face + 0.03) + tang * off2 + Vector((0, 0, min(z1, z + dz)))
        w = larg * (1 - 0.5 * (z - z0) / (z1 - z0))
        bm = bmesh.new()
        v = [bm.verts.new(p - tang * w / 2), bm.verts.new(q - tang * w / 2), bm.verts.new(q + tang * w / 2), bm.verts.new(p + tang * w / 2)]
        bm.faces.new(v)
        liste.append(objet(f"{nom}_{k}", bm, M["faille"]))
        z += dz
        off = off2
        k += 1


def construire_fontaine(graine=5):
    rnd = random.Random(graine)
    vider()
    M = matieres()
    M["faille"] = neon("Fon_Faille", "C04BFF", 8.0)
    M["pierreF"] = matiere("Fon_Pierre", "B3AEA3", "817B71", echelle=2.4)
    M["pierreS"] = matiere("Fon_PierreSombre", "8E887E", "5F5A53", echelle=2.0)
    M["fond"] = matiere("Fon_Fond", "4A4840", "2C2B27", echelle=1.5)
    pierre, faille, coeur, eclats = [], [], [], []
    CASSE = (7, 8)  # pans effondrés du bassin (côté nord-est)
    # socle extérieur (une marche basse), bassin, margelle qui déborde, fond du bassin
    pierre.append(couronne_poly("Plinthe", 12, 10.0, 11.2, -0.4, 0.3, M["pierreS"], decal=0.13))
    def h_mur(i):
        if i == CASSE[0]:
            return (-0.2, 0.9)
        if i == CASSE[1]:
            return (-0.2, 1.4)
        return (-0.2, 1.65)
    pierre.append(couronne_poly("Bassin", 12, 8.6, 10.4, -0.2, 1.65, M["pierreF"], h_mur, decal=0.13))
    pierre.append(couronne_poly("Margelle", 12, 8.35, 10.7, 1.65, 2.0, M["pierre"], lambda i: None if i in CASSE else (1.65, 2.0), decal=0.13))
    pierre.append(colonne("Fond", 12, 8.7, -0.2, 0.35, M["fond"], 0.13))
    # blocs de margelle tombés hors du bassin, côté de la brèche
    a_casse = 2 * math.pi * (CASSE[0] + 1) / 12 + 0.13
    for k in range(3):
        a = a_casse + rnd.uniform(-0.35, 0.35)
        r = rnd.uniform(11.5, 13.2)
        o = boite(f"Bloc_{k}", -1.1, 1.1, -0.6, 0.6, -0.35, 0.35, M["pierre"], 0, (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.3, 0.3), rnd.uniform(0, 3)))
        o.location = (r * math.cos(a), r * math.sin(a), 0.25)
        pierre.append(o)
    # socle central : base moulurée, fût octogonal, chapiteau ébréché
    pierre.append(colonne("SocleBase", 8, 3.6, 0.3, 1.0, M["pierreS"], math.pi / 8))
    pierre.append(colonne("SocleFut", 8, 2.9, 1.0, 4.7, M["pierreF"], math.pi / 8))
    pierre.append(colonne("SocleChap", 8, 3.4, 4.7, 5.2, M["pierre"], math.pi / 8))
    # statue disparue : il ne reste que les pieds, cassés net (le foyer violet du jeu se pose entre eux)
    for k, (x, y, rz) in enumerate(((-1.25, 0.2, 0.2), (1.2, -0.35, -0.15))):
        pied = boite(f"Pied_{k}", -0.6, 0.6, -1.0, 1.0, 0, 0.55, M["pierreS"], 0, (0, 0, rz))
        pied.location = (x, y, 5.2)
        pierre.append(pied)
        jambe = boite(f"Jambe_{k}", -0.5, 0.5, -0.45, 0.45, 0, rnd.uniform(0.9, 1.5), M["pierreS"], 0, (rnd.uniform(-0.15, 0.15), rnd.uniform(-0.15, 0.15), rz), (rnd.choice((-1, 1)) * 0.5, 0.5, 0.45))
        jambe.location = (x, y + 0.35, 5.7)
        pierre.append(jambe)
    # herbes au pied du bassin et dans les joints de la margelle
    for k in range(10):
        a = rnd.uniform(0, 2 * math.pi)
        r = rnd.choice((rnd.uniform(11.25, 11.6), rnd.uniform(8.0, 8.5)))
        z = 0.3 if r > 10 else 0.35
        pierre.append(touffe(f"Herbe_{k}", (r * math.cos(a), r * math.sin(a), z), rnd.uniform(0.35, 0.6), M["herbe"], rnd))
    # quatre becs rouillés (la fontaine est à sec)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        c, s = math.cos(a), math.sin(a)
        r_face = 2.9 * math.cos(math.pi / 8)
        pierre.append(tube(f"Bec_{k}", (c * (r_face - 0.1), s * (r_face - 0.1), 3.4), (c * (r_face + 1.2), s * (r_face + 1.2), 3.25), 0.16, M["rouille"], 6))
        pierre.append(tube(f"BecBout_{k}", (c * (r_face + 1.2), s * (r_face + 1.2), 3.3), (c * (r_face + 1.3), s * (r_face + 1.3), 2.95), 0.16, M["rouille"], 6))
    # la faille a fendu le socle : fissures violettes sur 3 faces, qui montent vers le dessus
    r_face = 2.9 * math.cos(math.pi / 8)
    for k, a in enumerate((0.0, 2 * math.pi / 8 * 3, 2 * math.pi / 8 * 6)):
        fissure_verticale(f"FissSocle{k}", r_face, a, 1.1, 4.7, M, rnd, faille)
    # cristal : grand éclat penché, 2 petits éclats accrochés
    o = eclat("Coeur", 22, 3.4, 4.5, M["neon"], rnd)
    o.data.materials[0] = neon("Fon_Cristal", "8A3FFF", 6.0)
    o.location = (0, 0, Y_CRISTAL)
    o.rotation_euler = (0.06, -0.08, 0.4)
    coeur.append(o)
    me = neon("Fon_Eclat", "C04BFF", 7.0)
    for k, (pos, rot, L, r) in enumerate((((3.2, 1.5, Y_CRISTAL - 3), (0.2, 0.5, 0.35), 12, 1.6), ((-3.0, -2.0, Y_CRISTAL - 5), (-0.3, -0.55, 1.0), 9, 1.3))):
        o = eclat(f"Eclat_{k}", L, r, 2.8, me, rnd)
        o.location = pos
        o.rotation_euler = rot
        eclats.append(o)
    # anneaux à plat, centrés à l'origine (Roblox les place et les incline), attaches en métal sur les brèches
    anneaux = []
    for i, (d, couleur) in enumerate(ANNEAUX, start=1):
        mat = neon(f"Fon_Anneau{i}", couleur, 6.0)
        o, breches = anneau_segmente(f"Anneau{i}", d / 2, 0.5, mat)
        o.location = (0, 0, Y_CRISTAL)
        att = []
        for k, ang in enumerate(breches):
            b = boite(f"Attache{i}_{k}", -0.35, 0.35, -0.55, 0.55, -0.45, 0.45, M["metal"], 0)
            b.location = (d / 2 * math.cos(ang), d / 2 * math.sin(ang), Y_CRISTAL)
            b.rotation_euler = (0, 0, ang)
            att.append(b)
        anneaux.append((o, att))
    return pierre, faille, coeur, eclats, anneaux


def regrouper_fontaine():
    c = bpy.data.collections[COLL]
    groupes = {"Fontaine_Pierre": [], "Fontaine_Faille": [], "Cristal_Coeur": [], "Cristal_Eclats": []}
    for i in range(1, 4):
        groupes[f"Anneau{i}"] = []
        groupes[f"Anneau{i}_Attaches"] = []
    for o in c.objects:
        n = o.name
        if n.startswith("FissSocle"):
            groupes["Fontaine_Faille"].append(o)
        elif n.startswith("Coeur"):
            groupes["Cristal_Coeur"].append(o)
        elif n.startswith("Eclat_"):
            groupes["Cristal_Eclats"].append(o)
        elif n.startswith("Attache"):
            groupes[f"Anneau{n[7]}_Attaches"].append(o)
        elif n.startswith("Anneau"):
            groupes[n[:7]].append(o)
        else:
            groupes["Fontaine_Pierre"].append(o)
    return fusionner(groupes)


def fusionner(groupes):
    dg = bpy.context.evaluated_depsgraph_get()
    res = {}
    for nom, objs in groupes.items():
        bm = bmesh.new()
        mats = []
        for o in objs:
            ev = o.evaluated_get(dg)
            me = ev.to_mesh()
            me.transform(o.matrix_world)
            idx = {}
            for j, m in enumerate(o.data.materials):
                if m not in mats:
                    mats.append(m)
                idx[j] = mats.index(m)
            off = len(bm.faces)
            bm.from_mesh(me)
            bm.faces.ensure_lookup_table()
            for f in bm.faces[off:]:
                f.material_index = idx.get(f.material_index, 0)
            ev.to_mesh_clear()
        me = bpy.data.meshes.new(nom)
        bm.to_mesh(me)
        bm.free()
        for m in mats:
            me.materials.append(m)
        res[nom] = bpy.data.objects.new(nom, me)
    ce = bpy.data.collections.get("Export") or bpy.data.collections.new("Export")
    if ce.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(ce)
    for o in list(ce.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for o in res.values():
        ce.objects.link(o)
    tot = 0
    for nom, o in res.items():
        t = sum(len(p.vertices) - 2 for p in o.data.polygons)
        tot += t
        print(nom, t, "triangles")
    print("total", tot)
    return res


def exporter_fontaine(res):
    import os, json
    centres = {}
    for nom, o in res.items():
        bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo = [min(v[i] for v in bb) for i in range(3)]
        hi = [max(v[i] for v in bb) for i in range(3)]
        centres[nom] = {"centre": [(lo[i] + hi[i]) / 2 for i in range(3)], "taille": [hi[i] - lo[i] for i in range(3)],
                        "triangles": sum(len(p.vertices) - 2 for p in o.data.polygons)}
    bpy.ops.object.select_all(action="DESELECT")
    for o in res.values():
        o.select_set(True)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, "fontaine.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, use_mesh_modifiers=True, mesh_smooth_type="FACE",
                             path_mode="COPY", embed_textures=True, axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, "fontaine.json"), "w", encoding="utf-8") as f:
        json.dump(centres, f, indent=1)
    print(chemin, os.path.getsize(chemin))
    return centres
