# Enseignes en tubes néon du konbini 24/7 RIFT-MART (Nexus, boutique), modélisées dans Blender.
# Tracé des lettres : police NÉON (tools/police_neon.py -> neon_glyphes.json, double trait de tube).
#
# En arrière-plan (fichier Riftborn-modeles\nexus\enseignes\enseignes.blend, copie du rig R6) :
#   blender -b --disable-autoexec enseignes.blend --python-expr "exec(open(r'<worktree>\tools\blender_enseignes.py', encoding='utf-8').read()); tout()"
#
# 1 unité = 1 stud. Repère de chaque modèle : pivot en bas, au milieu, devant (y = 0 = avant des tubes) ;
# la face vue regarde -Y dans Blender (-Z dans Roblox, vers la rue). Peu de triangles : tubes à 6 faces
# sans bouchons (les bouts sont cachés par les électrodes), câbles à 4 faces, supports en boîtes.
#
# Modèles (un objet = une MeshPart) :
#   Enseigne_Nom   24/7 RIFT-MART, rose. Lettre_1..13 (Neon), Support (barres de fixation ajourées, poutre,
#                  2 câbles vers le haut, 2 équerres vers le mur en +Y, électrodes)
#   Enseigne_Kana  リフトマート empilé façon motel, cyan. Lettre_1..6 (Neon), Support (caisson étroit,
#                  2 équerres vers le mur côté +X, électrodes)
#   Picto_Ramen    bol de ramen au trait. Neon_1 bol (rose), Neon_2 baguettes et nouilles (ambre),
#                  Neon_3 vapeur (ambre), Support (cadre ajouré, électrodes)
#
# Forge TETSU FORGE (T2c.19) : enseignes_forge(), appelée par tools/blender_forge_machines.py :
#   Enseigne_Nom   TETSU FORGE, orange, trait ambre souligné ; 26 × 3,4 au plus, fixée à plat sur la façade
#                  (équerres jusqu'au mur en y = 1,2)
#   Enseigne_Kana  フォージ empilé, cyan, caisson étroit de 2,4 × 11,4 au plus, équerres jusqu'au mur en y = 1
#
# Déchetterie KUZU YARD (T2c.14) : enseignes_casse(), appelée par tools/blender_dechetterie.py :
#   Enseigne_Nom   KUZU YARD, vert acide, sur un portique autoporté (poteaux au sol), tubes complets
#   Enseigne_Kana  ジャンク empilé, rose, caisson étroit en haut d'un mât planté au sol
import bpy, bmesh, math, json, os
from mathutils import Vector

# GLYPHES_NEON peut être défini avant exec() (forge : glyphes フォージ en plus)
GLYPHES = globals().get("GLYPHES_NEON", r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\enseignes\neon_glyphes.json")
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\enseignes"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\boutique\rendus\N"
COLL = "Enseignes"
DECALE = {"Enseigne_Nom": 0.0, "Enseigne_Kana": 40.0, "Picto_Ramen": 50.0}  # rangés côte à côte en x
ROSE, CYAN, AMBRE, METAL = "FF4FD8", "5CE1FF", "E8A05A", "3B4252"

F = json.load(open(GLYPHES, encoding="utf-8"))


# --- matières (pour les rendus ; dans Roblox : Neon et métal sombre, posés à l'import) ------------------
def _lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (1.0,)


def mat_neon(h):
    m = bpy.data.materials.get("Neon_" + h) or bpy.data.materials.new("Neon_" + h)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = _lin(h)
    em.inputs["Strength"].default_value = 3.0
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m


def mat_metal():
    m = bpy.data.materials.get("Enseigne_Metal") or bpy.data.materials.new("Enseigne_Metal")
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = _lin(METAL)
    b.inputs["Metallic"].default_value = 0.6
    b.inputs["Roughness"].default_value = 0.5
    return m


# --- géométrie -----------------------------------------------------------------------------------------
def tube_plan(bm, pts, y, r, cotes=6, arc=0):
    """Tube à `cotes` faces le long d'une polyligne du plan XZ (à la profondeur y), sans bouchons,
    joints en onglet. pts : liste de (x, z). arc > 0 : seulement la moitié avant du tube (vue de la rue),
    en `arc` faces, pour une enseigne plaquée au mur (moins de triangles)."""
    P = [Vector((x, 0.0, z)) for x, z in pts]
    n_pts = len(P)
    anneaux = []
    for i in range(n_pts):
        ts = []
        if i > 0:
            ts.append((P[i] - P[i - 1]).normalized())
        if i < n_pts - 1:
            ts.append((P[i + 1] - P[i]).normalized())
        ns = [Vector((t.z, 0.0, -t.x)) for t in ts]
        nm = (ns[0] + ns[-1])
        if nm.length < 1e-6:
            nm = ns[0]
        nm.normalize()
        k = 1.0 / max(0.35, nm.dot(ns[0]))
        anneau = []
        angles = [-math.pi + math.pi * j / arc for j in range(arc + 1)] if arc else [2 * math.pi * j / cotes for j in range(cotes)]
        for a in angles:
            v = P[i] + nm * (math.cos(a) * r * k) + Vector((0, math.sin(a) * r, 0))
            v.y += y
            anneau.append(bm.verts.new(v))
        anneaux.append(anneau)
    for i in range(n_pts - 1):
        A, B = anneaux[i], anneaux[i + 1]
        for j in range(arc if arc else cotes):
            j2 = (j + 1) % len(A)
            bm.faces.new((A[j], A[j2], B[j2], B[j]))


def boite(bm, c, s, sans_arriere=False):
    """Boîte de centre c et de taille s (alignée sur les axes)."""
    x0, y0, z0 = (c[i] - s[i] / 2 for i in range(3))
    x1, y1, z1 = (c[i] + s[i] / 2 for i in range(3))
    v = [bm.verts.new(p) for p in ((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                                     (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1))]
    faces = [(0, 1, 5, 4), (1, 2, 6, 5), (3, 0, 4, 7), (4, 5, 6, 7), (0, 3, 2, 1)]
    if not sans_arriere:
        faces.append((2, 3, 7, 6))
    for f in faces:
        bm.faces.new([v[i] for i in f])


def barre(bm, a, b, e, cotes=4):
    """Barre (câble, entretoise) de section carrée e entre deux points 3D."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
    w = d.cross(u)
    ra, rb = [], []
    for j in range(cotes):
        ang = 2 * math.pi * j / cotes + math.pi / 4
        off = (u * math.cos(ang) + w * math.sin(ang)) * e / 2
        ra.append(bm.verts.new(a + off))
        rb.append(bm.verts.new(b + off))
    for j in range(cotes):
        j2 = (j + 1) % cotes
        bm.faces.new((ra[j], ra[j2], rb[j2], rb[j]))


def electrode(bm, p, q, y, r, prof):
    """Boîtier sombre qui couvre une coupure (bouts p et q du tube) et repart vers l'arrière."""
    p, q = Vector((p[0], 0, p[1])), Vector((q[0], 0, q[1]))
    m = (p + q) / 2
    d = q - p
    lon = d.length + 3.2 * r
    horiz = abs(d.x) >= abs(d.z)
    sx = lon if horiz else 2.6 * r
    sz = 2.6 * r if horiz else lon
    if d.length < 1e-6:
        sx = sz = 2.6 * r
    boite(bm, (m.x, y + prof / 2 - 1.1 * r, m.z), (sx, prof, sz), sans_arriere=True)


def objet(nom, bm, mat, coll):
    me = bpy.data.meshes.new(nom)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    o = bpy.data.objects.new(nom, me)
    coll.objects.link(o)
    return o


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


# --- texte ---------------------------------------------------------------------------------------------
def tubes_ligne(texte, s, shear):
    """Tubes d'un texte en ligne, centré en x, base des lettres en z = 0. -> [(caractère, [polylignes])]"""
    G = F["glyphes"]
    larg = sum(F["ESPACE"] if c == " " else G[c]["adv"] + F["GAP"] for c in texte) - F["GAP"]
    x = -larg / 2
    res = []
    for c in texte:
        if c == " ":
            x += F["ESPACE"]
            continue
        polys = [[((x + px + shear * (py - 5)) * s, py * s) for px, py in t] for t in G[c]["tubes"]]
        res.append((c, polys))
        x += G[c]["adv"] + F["GAP"]
    return res, larg * s


def tubes_colonne(texte, s, pas=11.6):
    """Tubes d'un texte vertical (katakana empilés), centré en x, du haut vers le bas, bas en z = 0."""
    G = F["glyphes"]
    n = len(texte)
    res = []
    for i, c in enumerate(texte):
        g = "ー|" if c == "ー" else c
        w = G[g]["adv"]
        base = (n - 1 - i) * pas
        polys = [[((px - w / 2) * s, (base + py) * s) for px, py in t] for t in G[g]["tubes"]]
        res.append((c, polys))
    return res, ((n - 1) * pas + 10) * s


def lettres(modele, groupes, r, mat, coll, ox, oz=0.0, prof_elec=0.3, arc=0):
    """Une MeshPart par lettre ; renvoie les électrodes à ajouter au support."""
    objs = []
    elec = []
    for k, (c, polys) in enumerate(groupes, 1):
        bm = bmesh.new()
        for p in polys:
            pts = [(x + ox, z + oz + r) for x, z in p]
            tube_plan(bm, pts, r, r, arc=arc)
            elec.append((pts[0], pts[-1]))
        o = objet(f"{modele}_Lettre_{k}", bm, mat, coll)
        o["caractere"] = c
        objs.append(o)
    return objs, elec


# --- modèles -------------------------------------------------------------------------------------------
def enseigne_nom(coll, M):
    ox = DECALE["Enseigne_Nom"]
    s, r = 0.232, 0.066
    groupes, larg = tubes_ligne("24/7 RIFT-MART", s, F["SHEAR"])
    objs, elec = lettres("Enseigne_Nom", groupes, r, M["rose"], coll, ox)
    cap = 10 * s + 2 * r  # hauteur des lettres
    bm = bmesh.new()
    for p, q in elec:
        electrode(bm, p, q, r, r, 0.34)
    yb = 0.36  # barres de fixation, juste derrière les électrodes
    x0, x1 = ox - larg / 2 - 0.7, ox + larg / 2 + 0.5
    for z in (cap * 0.22, cap * 0.78):
        boite(bm, ((x0 + x1) / 2, yb, z), (x1 - x0, 0.09, 0.09))
    # montants aux deux bouts et entre les mots, jusqu'à la poutre du haut
    zp = cap + 0.55
    for x in (x0 + 0.05, x1 - 0.05, ox - 3.2, ox + 5.0):
        boite(bm, (x, yb, (cap * 0.22 + zp) / 2), (0.09, 0.09, zp - cap * 0.22))
    # poutre du haut (cornière)
    boite(bm, ((x0 + x1) / 2, yb, zp), (x1 - x0 + 0.3, 0.32, 0.16))
    # 2 câbles de suspension vers le haut (le plafond de la rue, à O de les prolonger s'il faut)
    for x in (ox - larg * 0.33, ox + larg * 0.33):
        barre(bm, (x, yb, zp + 0.08), (x, yb + 0.2, 4.5), 0.05)
    # 2 équerres vers le mur (+Y), avec un tirant en biais
    for x in (x0 + 0.05, x1 - 0.05):
        boite(bm, (x, yb + 0.7, zp), (0.12, 1.4, 0.12))
        boite(bm, (x, yb + 1.42, zp - 0.25), (0.4, 0.06, 0.7))  # platine au mur
        barre(bm, (x, yb + 0.1, zp - 0.05), (x, yb + 1.38, zp - 0.55), 0.06)
    sup = objet("Enseigne_Nom_Support", bm, M["metal"], coll)
    return objs + [sup]


def enseigne_kana(coll, M):
    ox = DECALE["Enseigne_Kana"]
    s, r = 0.172, 0.052
    groupes, haut = tubes_colonne("リフトマート", s)
    marge = 0.32
    objs, elec = lettres("Enseigne_Kana", groupes, r, M["cyan"], coll, ox, oz=marge)
    bm = bmesh.new()
    for p, q in elec:
        electrode(bm, p, q, r, r, 0.12)
    larg, h, prof = 2.5, haut + 2 * marge + 2 * r, 0.5
    y0 = 2 * r + 0.02  # face avant du caisson
    boite(bm, (ox, y0 + prof / 2, h / 2), (larg, prof, h))
    # rebord avant (cadre en saillie)
    e = 0.1
    boite(bm, (ox, y0 - e / 2, h - e / 2), (larg, e, e))
    boite(bm, (ox, y0 - e / 2, e / 2), (larg, e, e))
    boite(bm, (ox - larg / 2 + e / 2, y0 - e / 2, h / 2), (e, e, h - 2 * e))
    boite(bm, (ox + larg / 2 - e / 2, y0 - e / 2, h / 2), (e, e, h - 2 * e))
    # 2 équerres vers le mur, côté +X
    for z in (h * 0.2, h * 0.8):
        boite(bm, (ox + larg / 2 + 0.45, y0 + prof / 2, z), (0.9, 0.12, 0.14))
        boite(bm, (ox + larg / 2 + 0.93, y0 + prof / 2, z), (0.06, 0.45, 0.6))
        barre(bm, (ox + larg / 2, y0 + prof / 2, z - 0.55), (ox + larg / 2 + 0.88, y0 + prof / 2, z - 0.05), 0.06)
    sup = objet("Enseigne_Kana_Support", bm, M["metal"], coll)
    return objs + [sup]


def arc(cx, cz, rx, rz, a0, a1, n):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             cz + rz * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def picto_ramen(coll, M):
    ox = DECALE["Picto_Ramen"]
    r = 0.07
    zb = 0.25
    # bol : bord, coque (demi-ellipse), pied ; coupure du tube à l'arrière du bord, à gauche
    bol = [(-1.15, 1.95), (-1.75, 1.95)] + arc(0, 1.95, 1.75, 1.45, 180, 360, 8) + [(1.75, 1.95), (-0.85, 1.95)]
    pied = [(-0.6, zb + 0.12), (0.6, zb + 0.12)]
    baguettes = [[(0.15, 2.3), (1.85, 3.9)], [(0.55, 2.15), (2.05, 3.62)]]
    nouilles = [[(0.3 + 0.1 * math.sin(i * 1.3), 2.25 - i * 0.16) for i in range(6)],
                [(0.62 + 0.09 * math.sin(i * 1.3 + 2), 2.12 - i * 0.16) for i in range(5)]]
    vapeur = []
    for k, x in enumerate((-1.15, -0.55, 0.05)):
        z0 = 2.35 + 0.08 * k
        vapeur.append([(x + 0.16 * math.sin(i * 0.75 + k * 0.9), z0 + i * 0.17) for i in range(9)])
    parties = [("Neon_1", [bol, pied], M["rose"]),
               ("Neon_2", baguettes + nouilles, M["ambre"]),
               ("Neon_3", vapeur, M["ambre"])]
    objs, ends = [], []
    for nom, polys, mat in parties:
        bm = bmesh.new()
        for p in polys:
            pts = [(x + ox, z) for x, z in p]
            tube_plan(bm, pts, r, r)
            ends.append(pts)
        objs.append(objet("Picto_Ramen_" + nom, bm, mat, coll))
    bm = bmesh.new()
    for pts in ends:
        if pts is ends[0]:
            electrode(bm, pts[0], pts[-1], r, r, 0.25)  # coupure du bol
        else:
            for a, b in ((pts[0], pts[1]), (pts[-1], pts[-2])):
                d = Vector((b[0] - a[0], 0, b[1] - a[1])).normalized() * 0.001
                electrode(bm, a, (a[0] + d.x, a[1] + d.z), r, r, 0.25)
    # cadre ajouré derrière : 2 barres horizontales, 2 montants
    yb = 0.33
    boite(bm, (ox, yb, zb), (4.0, 0.08, 0.08))
    boite(bm, (ox, yb, 3.4), (4.0, 0.08, 0.08))
    for x in (ox - 1.95, ox + 1.95):
        boite(bm, (x, yb, (zb + 3.4) / 2 + 0.3), (0.08, 0.08, 3.15 + 0.6))
    for x in (ox - 1.0, ox + 0.9):
        boite(bm, (x, yb, 1.95), (0.07, 0.07, 0.07 + 3.0))
    sup = objet("Picto_Ramen_Support", bm, M["metal"], coll)
    # pied en z = 0 : bas du cadre
    return objs + [sup]


def construire():
    coll = collection(COLL)
    M = {"rose": mat_neon(ROSE), "cyan": mat_neon(CYAN), "ambre": mat_neon(AMBRE), "metal": mat_metal()}
    res = {"Enseigne_Nom": enseigne_nom(coll, M), "Enseigne_Kana": enseigne_kana(coll, M),
           "Picto_Ramen": picto_ramen(coll, M)}
    # pied en z = 0 pour chaque modèle (bas de sa boîte)
    for modele, objs in res.items():
        zmin = min((o.matrix_world @ Vector(v.co)).z for o in objs for v in o.data.vertices)
        for o in objs:
            o.location.z -= zmin
    for modele, objs in res.items():
        print(modele, {o.name: tri(o) for o in objs}, "total", sum(tri(o) for o in objs))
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
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = _lin("0B0618")
    bg.inputs["Strength"].default_value = 1.0
    # cacher le rig et tout ce qui n'est pas une enseigne
    gardes = {o.name for objs in res.values() for o in objs}
    for o in sc.objects:
        o.hide_render = o.name not in gardes and o.type != "LIGHT"
        if o.type == "LIGHT" and not o.name.startswith("Appoint"):
            o.hide_render = True
    cr = collection("Rendu")
    # n'afficher que les enseignes et le rendu (le rig du fichier est exclu de la vue)
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.exclude = lc.name not in (COLL, "Rendu")
    for o in bpy.context.scene.collection.objects:
        o.hide_render = True
    # éclairage d'appoint pour lire le métal
    ld = bpy.data.lights.new("Appoint", "AREA")
    ld.energy = 600
    ld.size = 30
    lo = bpy.data.objects.new("Appoint", ld)
    cr.objects.link(lo)
    try:
        _glare(sc)
    except Exception as e:  # compositeur absent ou API changée : rendus sans halo
        print("pas de halo :", e)
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    cam_d = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_d)
    cr.objects.link(cam)
    sc.camera = cam
    vues = {
        "Enseigne_Nom": [("face", (0, -46, 0), 1800, 520), ("trois_quarts", (-24, -30, -6), 1600, 800),
                         ("dessous", (8, -14, -9), 1400, 900), ("gros_plan", (-2.5, -9, 0), 1400, 700)],
        "Enseigne_Kana": [("face", (0, -32, 0), 700, 1500), ("trois_quarts", (-14, -22, -3), 900, 1400)],
        "Picto_Ramen": [("face", (0, -13, 0), 900, 900), ("trois_quarts", (-8, -9, -1), 900, 900)],
    }
    for modele, objs in res.items():
        pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
        centre = sum(pts, Vector()) / len(pts)
        for nom, off, rx, ry in vues[modele]:
            sc.render.resolution_x, sc.render.resolution_y = rx, ry
            cam.location = centre + Vector(off)
            cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
            cam_d.lens = 50
            lo.location = centre + Vector((0, -12, 8))
            lo.rotation_euler = (centre - lo.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"{modele}_{nom}_{suffixe}.png")
            bpy.ops.render.render(write_still=True)
            print("rendu", sc.render.filepath)


def _glare(sc):
    """Halo des néons (nœud Glare) dans le compositeur, version Blender 5 ou plus ancienne."""
    if hasattr(sc, "compositing_node_group"):
        ng = bpy.data.node_groups.new("Halo", "CompositorNodeTree")
        sc.compositing_node_group = ng
        rl = ng.nodes.new("CompositorNodeRLayers")
        gl = ng.nodes.new("CompositorNodeGlare")
        out = ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        go = ng.nodes.new("NodeGroupOutput")
        ng.links.new(rl.outputs["Image"], gl.inputs["Image"])
        ng.links.new(gl.outputs["Image"], go.inputs[0])
        for k, v in (("Type", "Bloom"), ("Threshold", 1.0), ("Size", 0.4), ("Strength", 0.35)):
            if k in gl.inputs:
                try:
                    gl.inputs[k].default_value = v
                except Exception:
                    pass
        try:
            gl.glare_type = "BLOOM"
        except Exception:
            pass
    else:
        sc.use_nodes = True
        nt = sc.node_tree
        rl = next(n for n in nt.nodes if n.type == "R_LAYERS")
        comp = next(n for n in nt.nodes if n.type == "COMPOSITE")
        gl = nt.nodes.new("CompositorNodeGlare")
        gl.glare_type = "BLOOM"
        nt.links.new(rl.outputs["Image"], gl.inputs["Image"])
        nt.links.new(gl.outputs["Image"], comp.inputs["Image"])


# --- export --------------------------------------------------------------------------------------------
def exporter(res):
    """Un FBX pour les 3 modèles ; json : centre de la boîte de chaque pièce relatif au pivot de son
    modèle (bas, milieu, devant), taille, triangles."""
    pieces = {}
    for modele, objs in res.items():
        for o in objs:
            bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
            lo = [min(v[i] for v in bb) for i in range(3)]
            hi = [max(v[i] for v in bb) for i in range(3)]
            c = [(lo[i] + hi[i]) / 2 for i in range(3)]
            c[0] -= DECALE[modele]
            pieces[o.name] = {"modele": modele, "nom": o.name[len(modele) + 1:], "centre": c,
                              "taille": [hi[i] - lo[i] for i in range(3)], "triangles": tri(o),
                              "caractere": o.get("caractere", "")}
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for objs in res.values():
        for o in objs:
            o.select_set(True)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, "enseignes.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, "enseignes.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": pieces, "decale": DECALE}, f, indent=1, ensure_ascii=False)
    print(chemin, os.path.getsize(chemin))
    return pieces


def tout(suffixe="v1"):
    res = construire()
    rendre(res, suffixe)
    exporter(res)
    bpy.ops.wm.save_mainfile()


# --- forge TETSU FORGE (T2c.19) -------------------------------------------------------------------------
ORANGE = "FF7A2F"
METAL_USE = "565E70"  # support lisible de nuit


def _props(o, modele, nom, couleur, matiere):
    o["modele"], o["groupe"], o["nom"], o["couleur"], o["matiere"] = modele, "Corps", nom, couleur, matiere


def forge_nom(coll, M, ox):
    """TETSU FORGE en tubes orange, souligné d'un trait ambre, monté à plat sur la façade.
    Pivot : bas, milieu, devant ; le mur est en y = 1,2 (profondeur de la place libre, plus l'écart)."""
    modele = "Enseigne_Nom"
    s, r = 0.25, 0.062
    groupes, larg = tubes_ligne("TETSU FORGE", s, F["SHEAR"])
    oz = 0.5  # place du trait souligné en dessous
    objs, elec = lettres(modele + "_", groupes, r, M["orange"], coll, ox, oz=oz, arc=2)
    for o in objs:
        _props(o, modele, o.name.split("__")[1], ORANGE, "Neon")
    cap = oz + 10 * s + 2 * r  # haut des lettres
    # trait souligné ambre, une coupure au milieu (électrode)
    bm = bmesh.new()
    xa, xb = ox - larg / 2 - 0.2, ox + larg / 2 + 0.3
    tube_plan(bm, [(xa, 0.2), (ox - 0.25, 0.2)], r, r, arc=2)
    tube_plan(bm, [(ox + 0.25, 0.2), (xb, 0.2)], r, r, arc=2)
    sou = objet(modele + "__Souligne", bm, M["ambre"], coll)
    _props(sou, modele, "Souligne", AMBRE, "Neon")
    elec.append(((ox - 0.25, 0.2), (ox + 0.25, 0.2)))
    bm = bmesh.new()
    for p, q in elec:
        electrode(bm, p, q, r, r, 0.34)
    yb = 0.38  # barres de fixation, juste derrière les électrodes
    x0, x1 = ox - larg / 2 - 0.8, ox + larg / 2 + 0.6
    for z in (0.2, oz + 0.6 * (cap - oz)):
        boite(bm, ((x0 + x1) / 2, yb, z), (x1 - x0, 0.09, 0.09))
    zh = cap + 0.08
    # montants aux bouts et entre les lettres, cornière du haut
    for x in (x0 + 0.05, x1 - 0.05, ox - 5.9, ox + 0.0, ox + 5.9):
        boite(bm, (x, yb, zh / 2 + 0.05), (0.1, 0.1, zh - 0.1))
    boite(bm, ((x0 + x1) / 2, yb + 0.05, zh + 0.07), (x1 - x0 + 0.3, 0.32, 0.14))
    # équerres vers le mur (+Y, jusqu'à y = 1,2), en haut et en bas, avec platines
    for x in (x0 + 0.05, ox, x1 - 0.05):
        for z in (0.2, zh):
            boite(bm, (x, (yb + 1.2) / 2, z), (0.12, 1.2 - yb, 0.12))
            boite(bm, (x, 1.17, z), (0.36, 0.06, 0.36))
    # boîtier du transformateur, à droite derrière les lettres, et son câble qui file vers le mur
    boite(bm, (x1 - 1.2, 0.85, 1.2), (0.9, 0.5, 0.7))
    barre(bm, (x1 - 1.2, 0.85, 0.85), (x1 - 0.6, 1.15, 0.1), 0.05)
    sup = objet(modele + "__Support", bm, M["metal"], coll)
    _props(sup, modele, "Support", METAL_USE, "Metal")
    return objs + [sou, sup]


def forge_kana(coll, M, ox):
    """フォージ empilé en tubes cyan, dans un caisson étroit ; équerres vers le mur en y = 1."""
    modele = "Enseigne_Kana"
    s, r = 0.222, 0.052
    groupes, haut = tubes_colonne("フォージ", s)
    marge = 0.3
    objs, elec = lettres(modele + "_", groupes, r, M["cyan"], coll, ox, oz=marge, arc=3)
    for o in objs:
        _props(o, modele, o.name.split("__")[1], CYAN, "Neon")
    bm = bmesh.new()
    for p, q in elec:
        electrode(bm, p, q, r, r, 0.12)
    larg, h, prof = 2.2, haut + 2 * marge + 2 * r, 0.5
    y0 = 2 * r + 0.02
    boite(bm, (ox, y0 + prof / 2, h / 2), (larg, prof, h))
    e = 0.1
    boite(bm, (ox, y0 - e / 2, h - e / 2), (larg, e, e))
    boite(bm, (ox, y0 - e / 2, e / 2), (larg, e, e))
    boite(bm, (ox - larg / 2 + e / 2, y0 - e / 2, h / 2), (e, e, h - 2 * e))
    boite(bm, (ox + larg / 2 - e / 2, y0 - e / 2, h / 2), (e, e, h - 2 * e))
    # chapeau en tôle au-dessus du caisson
    boite(bm, (ox, y0 + prof / 2 - 0.05, h + 0.06), (larg + 0.2, prof + 0.2, 0.12))
    # équerres jusqu'au mur (y = 1), en haut et en bas
    for z in (h * 0.15, h * 0.85):
        for x in (ox - 0.8, ox + 0.8):
            boite(bm, (x, (y0 + prof + 1.0) / 2, z), (0.12, 1.0 - y0 - prof, 0.14))
            boite(bm, (x, 0.97, z), (0.36, 0.06, 0.4))
    sup = objet(modele + "__Support", bm, M["metal"], coll)
    _props(sup, modele, "Support", METAL_USE, "Metal")
    # rouille qui coule sous les équerres (plaques sombres sur le flanc du caisson)
    bm = bmesh.new()
    for x, z, l in ((ox - 0.8, h * 0.15, 1.2), (ox + 0.8, h * 0.85, 1.6)):
        boite(bm, (x, y0 + prof * 0.3, z - l / 2 - 0.1), (0.3, prof * 0.6, l))
    ro = objet(modele + "__Rouille", bm, M["rouille"], coll)
    _props(ro, modele, "Rouille", "6E4A36", "CorrodedMetal")
    return objs + [sup, ro]


def enseignes_forge(coll, ox_nom, ox_kana):
    M = {"orange": mat_neon(ORANGE), "cyan": mat_neon(CYAN), "ambre": mat_neon(AMBRE), "metal": mat_metal()}
    rm = bpy.data.materials.get("Enseigne_Rouille") or bpy.data.materials.new("Enseigne_Rouille")
    rm.use_nodes = True
    b = next(n for n in rm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = _lin("6E4A36")
    M["rouille"] = rm
    res = {"Enseigne_Nom": forge_nom(coll, M, ox_nom), "Enseigne_Kana": forge_kana(coll, M, ox_kana)}
    for objs in res.values():
        zmin = min((o.matrix_world @ Vector(v.co)).z for o in objs for v in o.data.vertices)
        for o in objs:
            o.location.z -= zmin
    return res


# --- déchetterie KUZU YARD (T2c.14) ----------------------------------------------------------------------
VERT = "9BFF3A"


def casse_nom(coll, M, ox):
    """KUZU YARD en tubes vert acide sur un portique autoporté (2 poteaux jusqu'au sol, poutres), vu des deux
    côtés : tubes complets. Pivot au pied, au milieu, devant (y = 0) ; lettres à mi-profondeur du portique."""
    modele = "Enseigne_Nom"
    s, r = 0.24, 0.065
    groupes, larg = tubes_ligne("KUZU YARD", s, F["SHEAR"])
    oz = 11.6  # bas des lettres
    yl = 0.45  # plan des tubes
    objs = []
    elec = []
    for k, (c, polys) in enumerate(groupes, 1):
        bm = bmesh.new()
        for p in polys:
            pts = [(x + ox, z + oz + r) for x, z in p]
            tube_plan(bm, pts, yl, r)
            elec.append((pts[0], pts[-1]))
        o = objet(f"{modele}__Lettre_{k}", bm, M["vert"], coll)
        _props(o, modele, f"Lettre_{k}", VERT, "Neon")
        objs.append(o)
    cap = oz + 10 * s + 2 * r
    bm = bmesh.new()
    for p, q in elec:
        electrode(bm, p, q, yl, r, 0.3)
    xp = larg / 2 + 1.3  # poteaux
    for x in (ox - xp, ox + xp):
        boite(bm, (x, 0.6, 8.4), (0.7, 0.7, 16.8))  # poteau (H en tube carré)
        boite(bm, (x, 0.6, 0.25), (1.4, 1.4, 0.5))  # platine au sol
        barre(bm, (x, 0.6, 2.0), (x + (0.9 if x < ox else -0.9), 0.6, 0.5), 0.14)  # jambe de force
    for z in (oz - 0.45, cap + 0.45):  # poutres haut et bas
        boite(bm, (ox, 0.75, z), (2 * xp + 0.7, 0.5, 0.5))
    for x in (ox - larg / 4, ox, ox + larg / 4):  # montants derrière les lettres
        boite(bm, (x, 0.8, (oz + cap) / 2), (0.14, 0.14, cap - oz + 0.9))
    # boîtier du transformateur sur le poteau droit, câble qui descend
    boite(bm, (ox + xp, 1.25, 9.0), (0.8, 0.6, 1.1))
    barre(bm, (ox + xp + 0.2, 1.3, 8.4), (ox + xp + 0.25, 1.3, 0.6), 0.07)
    sup = objet(modele + "__Support", bm, M["metal"], coll)
    _props(sup, modele, "Support", METAL_USE, "Metal")
    # rayures jaunes et noires au pied des poteaux, rouille qui coule de la poutre basse
    bm = bmesh.new()
    for x in (ox - xp, ox + xp):
        for z in (0.9, 1.9):
            boite(bm, (x, 0.6, z), (0.74, 0.74, 0.45))
    ra = objet(modele + "__Rayures", bm, M["rayures"], coll)
    _props(ra, modele, "Rayures", "E0B020", "SmoothPlastic")
    bm = bmesh.new()
    for x, l in ((ox - 4.2, 0.9), (ox + 2.6, 1.3), (ox + 6.1, 0.7)):
        boite(bm, (x, 0.49, oz - 0.7 - l / 2), (0.5, 0.04, l))
    ro = objet(modele + "__Rouille", bm, M["rouille"], coll)
    _props(ro, modele, "Rouille", "6E4A36", "CorrodedMetal")
    return objs + [sup, ra, ro]


def casse_kana(coll, M, ox):
    """ジャンク empilé en tubes rose dans un caisson étroit, en haut d'un mât planté au sol.
    Pivot au pied du mât, au milieu, devant."""
    modele = "Enseigne_Kana"
    s, r = 0.25, 0.058
    groupes, haut = tubes_colonne("ジャンク", s)
    z0 = 7.0  # bas du caisson
    marge = 0.35
    objs, elec = lettres(modele + "_", groupes, r, M["rose"], coll, ox, oz=z0 + marge)
    for o in objs:
        _props(o, modele, o.name.split("__")[1], ROSE, "Neon")
    bm = bmesh.new()
    for p, q in elec:
        electrode(bm, p, q, r, r, 0.14)
    larg, h, prof = 3.0, haut + 2 * marge + 2 * r, 0.55
    y0 = 2 * r + 0.02
    boite(bm, (ox, y0 + prof / 2, z0 + h / 2), (larg, prof, h))
    e = 0.12
    for z in (z0 + e / 2, z0 + h - e / 2):
        boite(bm, (ox, y0 - e / 2, z), (larg, e, e))
    for x in (ox - larg / 2 + e / 2, ox + larg / 2 - e / 2):
        boite(bm, (x, y0 - e / 2, z0 + h / 2), (e, e, h - 2 * e))
    boite(bm, (ox, y0 + prof / 2, z0 + h + 0.08), (larg + 0.3, prof + 0.3, 0.16))  # chapeau
    # mât derrière le caisson, jusqu'au sol, avec platine et 2 colliers
    ym = y0 + prof + 0.3
    boite(bm, (ox, ym, (z0 + h + 0.6) / 2), (0.5, 0.5, z0 + h + 0.6))
    boite(bm, (ox, ym, 0.2), (1.3, 1.3, 0.4))
    for z in (z0 + 1, z0 + h - 1):
        boite(bm, (ox, (y0 + prof + ym) / 2, z), (0.7, ym - y0 - prof + 0.5, 0.3))
    sup = objet(modele + "__Support", bm, M["metal"], coll)
    _props(sup, modele, "Support", METAL_USE, "Metal")
    bm = bmesh.new()
    for x, z, l in ((ox - 0.9, z0 + 0.1, 1.6), (ox + 0.7, z0 + h * 0.55, 1.1)):
        boite(bm, (x, y0 + prof * 0.4, z - l / 2), (0.35, prof * 0.85, l))
    ro = objet(modele + "__Rouille", bm, M["rouille"], coll)
    _props(ro, modele, "Rouille", "6E4A36", "CorrodedMetal")
    return objs + [sup, ro]


def enseignes_casse(coll, ox_nom, ox_kana):
    M = {"vert": mat_neon(VERT), "rose": mat_neon(ROSE), "metal": mat_metal()}
    for nom, h in (("rouille", "6E4A36"), ("rayures", "E0B020")):
        m = bpy.data.materials.get("Enseigne_" + nom) or bpy.data.materials.new("Enseigne_" + nom)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = _lin(h)
        M[nom] = m
    return {"Enseigne_Nom": casse_nom(coll, M, ox_nom), "Enseigne_Kana": casse_kana(coll, M, ox_kana)}
