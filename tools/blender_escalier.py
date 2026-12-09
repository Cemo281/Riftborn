# Grand escalier des Portes des Failles (Nexus), modélisé dans Blender.
# A lancer dans Blender (fichier Riftborn-modeles\nexus\escalier\escalier.blend, copie du rig R6) :
#   exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn-nexus-blender\tools\blender_escalier.py", encoding="utf-8").read())
#   construire()
#
# 1 unité = 1 stud. Origine = bas de l'escalier, au milieu, sur le bord avant (Roblox : C + (0, 0, -50)).
# Blender +Y = vers le haut de l'escalier (Roblox -Z, vers les portails) ; la face avant regarde -Y (Roblox +Z).
# Cotes de la maquette (tools/map/nexus.luau, section 2) : 30 de large, 12 marches de 0,5, de z -50 à -95, terrasse à +6.
#
# Objets exportés (un MeshPart chacun) :
#   Esc_Marches_A/B/C  dalles de pierre claire + nez de marche en métal (4 marches chacun), texture cuite
#   Esc_Limons         murets de béton, chaperons, poteaux, mains courantes, bornes, herbes ; texture cuite
#   Esc_Neon           bandes néon des marches et des bornes (matériau Neon dans Roblox, pas de texture)
import bpy, bmesh, math, random
from mathutils import Vector, Matrix

LARGEUR = 30.0
N_MARCHES = 12
HAUT = 0.5
LONG = 45.0
PROF = LONG / N_MARCHES  # 3,75
X_LIMON = 15.4  # axe des murets
EP_LIMON = 1.2
COLL = "Escalier"


# --- matières ---------------------------------------------------------------------------------------

def _srgb(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (1.0,)


def matiere(nom, clair, sombre, echelle=3.0, rugo=0.85, usure=True, tache=None):
    """Couleur cuite : bruit fin entre deux teintes, grandes taches sombres, creux plus sombres (AO),
    arêtes plus claires (Bevel), comme le kit d'immeubles."""
    m = bpy.data.materials.get(nom) or bpy.data.materials.new(nom)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    L = nt.links
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = rugo
    L.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    tc = nt.nodes.new("ShaderNodeTexCoord")
    bruit = nt.nodes.new("ShaderNodeTexNoise")
    bruit.inputs["Scale"].default_value = echelle
    bruit.inputs["Detail"].default_value = 8.0
    L.new(tc.outputs["Object"], bruit.inputs["Vector"])
    rampe = nt.nodes.new("ShaderNodeValToRGB")
    rampe.color_ramp.elements[0].position = 0.35
    rampe.color_ramp.elements[0].color = _srgb(sombre)
    rampe.color_ramp.elements[1].position = 0.7
    rampe.color_ramp.elements[1].color = _srgb(clair)
    L.new(bruit.outputs["Fac"], rampe.inputs["Fac"])
    couleur = rampe.outputs["Color"]
    # grandes taches de crasse
    gb = nt.nodes.new("ShaderNodeTexNoise")
    gb.inputs["Scale"].default_value = 0.35
    gb.inputs["Detail"].default_value = 3.0
    L.new(tc.outputs["Object"], gb.inputs["Vector"])
    gr = nt.nodes.new("ShaderNodeValToRGB")
    gr.color_ramp.elements[0].position = 0.45
    gr.color_ramp.elements[0].color = (1, 1, 1, 1)
    gr.color_ramp.elements[1].position = 0.75
    gr.color_ramp.elements[1].color = (0.62, 0.6, 0.62, 1)
    L.new(gb.outputs["Fac"], gr.inputs["Fac"])
    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.inputs["Factor"].default_value = 1.0
    L.new(couleur, mul.inputs["A"])
    L.new(gr.outputs["Color"], mul.inputs["B"])
    couleur = mul.outputs["Result"]
    if usure:
        # creux plus sombres
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = 0.6
        ao.samples = 16
        aor = nt.nodes.new("ShaderNodeValToRGB")
        aor.color_ramp.elements[0].position = 0.2
        aor.color_ramp.elements[0].color = (0.35, 0.33, 0.38, 1)
        aor.color_ramp.elements[1].position = 0.9
        aor.color_ramp.elements[1].color = (1, 1, 1, 1)
        L.new(ao.outputs["AO"], aor.inputs["Fac"])
        m2 = nt.nodes.new("ShaderNodeMix")
        m2.data_type = "RGBA"
        m2.blend_type = "MULTIPLY"
        m2.inputs["Factor"].default_value = 1.0
        L.new(couleur, m2.inputs["A"])
        L.new(aor.outputs["Color"], m2.inputs["B"])
        couleur = m2.outputs["Result"]
        # arêtes plus claires : écart entre la normale biseautée et la vraie normale
        bev = nt.nodes.new("ShaderNodeBevel")
        bev.inputs["Radius"].default_value = 0.08
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        dot = nt.nodes.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        L.new(bev.outputs["Normal"], dot.inputs[0])
        L.new(geo.outputs["Normal"], dot.inputs[1])
        er = nt.nodes.new("ShaderNodeValToRGB")
        er.color_ramp.elements[0].position = 0.9
        er.color_ramp.elements[0].color = (1, 1, 1, 1)
        er.color_ramp.elements[1].position = 0.995
        er.color_ramp.elements[1].color = (0, 0, 0, 1)
        L.new(dot.outputs["Value"], er.inputs["Fac"])
        m3 = nt.nodes.new("ShaderNodeMix")
        m3.data_type = "RGBA"
        m3.blend_type = "SCREEN"
        L.new(er.outputs["Color"], m3.inputs["Factor"])
        m3.inputs["Factor"].default_value = 0.0
        L.new(couleur, m3.inputs["A"])
        m3.inputs["B"].default_value = (0.35, 0.34, 0.36, 1)
        couleur = m3.outputs["Result"]
    L.new(couleur, bsdf.inputs["Base Color"])
    return m


def neon(nom, h, force=6.0):
    m = bpy.data.materials.get(nom) or bpy.data.materials.new(nom)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = _srgb(h)
    em.inputs["Strength"].default_value = force
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m


def matieres():
    return {
        "pierre": matiere("Esc_Pierre", "D2CCBF", "9C978E", echelle=2.2),
        "pierre2": matiere("Esc_PierreUsee", "BDB6A8", "8D877D", echelle=2.6),
        "beton": matiere("Esc_Beton", "4A4E58", "2C2E35", echelle=1.6),
        "chaperon": matiere("Esc_Chaperon", "B5B0A6", "7E7A73", echelle=3.0),
        "metal": matiere("Esc_Metal", "6A7282", "3B4252", echelle=5.0, rugo=0.5),
        "rouille": matiere("Esc_Rouille", "6E5444", "3E302A", echelle=6.0, rugo=0.7),
        "herbe": matiere("Esc_Herbe", "6F9E4E", "3E6430", echelle=8.0, usure=False),
        "neon": neon("Esc_NeonBleu", "2E8BFF"),
        "lampe": neon("Esc_Lampe", "E8A05A", 4.0),
    }


# --- formes ------------------------------------------------------------------------------------------

def collection():
    c = bpy.data.collections.get(COLL)
    if not c:
        c = bpy.data.collections.new(COLL)
        bpy.context.scene.collection.children.link(c)
    return c


def objet(nom, bm, mat):
    me = bpy.data.meshes.new(nom)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(nom, me)
    me.materials.append(mat)
    collection().objects.link(o)
    return o


BISEAU_GEO = False  # Roblox : pas de biseaux en géométrie (x3,7 triangles par boîte) ; l'éclat des arêtes est cuit dans la texture (nœud Bevel)


def biseau(o, largeur=0.06, segments=1):
    if not BISEAU_GEO:
        return o
    b = o.modifiers.new("Biseau", "BEVEL")
    b.width = largeur
    b.segments = segments
    b.limit_method = "ANGLE"
    return o


def boite(nom, x0, x1, y0, y1, z0, z1, mat, bis=0.06, rot=None, coin=None):
    """Boîte de x0..x1, y0..y1, z0..z1. coin = (dx, dy, dz) : coin avant-haut ébréché (côté x1 si dx > 0, x0 sinon)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector(((v.co.x + 0.5) * (x1 - x0) + x0, (v.co.y + 0.5) * (y1 - y0) + y0, (v.co.z + 0.5) * (z1 - z0) + z0))
    if coin:
        dx, dy, dz = coin
        cx = x1 if dx > 0 else x0
        # coupe en biais du coin avant-haut
        pt = Vector((cx - math.copysign(abs(dx), dx), y0, z1))  # plan qui passe par les 3 points de coupe
        n = Vector((math.copysign(1 / abs(dx), dx), -1 / dy, 1 / dz)).normalized()
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=pt, plane_no=n, clear_outer=True)
        bmesh.ops.contextual_create(bm, geom=[e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)])
    o = objet(nom, bm, mat)
    if rot:
        centre = Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
        o.data.transform(Matrix.Translation(-centre))
        o.location = centre
        o.rotation_euler = rot
    if bis:
        biseau(o, bis)
    return o


def prisme_yz(nom, profil, x0, x1, mat, bis=0.06):
    """Prisme : polygone (y, z) extrudé de x0 à x1."""
    bm = bmesh.new()
    a = [bm.verts.new((x0, y, z)) for y, z in profil]
    b = [bm.verts.new((x1, y, z)) for y, z in profil]
    n = len(profil)
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    o = objet(nom, bm, mat)
    if bis:
        biseau(o, bis)
    return o


def tube(nom, a, b, r, mat, n=6):
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r, depth=d.length)
    o = objet(nom, bm, mat)
    o.location = (a + b) / 2
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def touffe(nom, pos, h, mat, rnd):
    """Petite touffe d'herbe : 3 lames croisées."""
    bm = bmesh.new()
    for k in range(3):
        ang = k * math.pi / 3 + rnd.uniform(0, 0.5)
        c, s = math.cos(ang), math.sin(ang)
        w = rnd.uniform(0.25, 0.4)
        v = [bm.verts.new((-c * w, -s * w, 0)), bm.verts.new((c * w, s * w, 0)),
             bm.verts.new((c * w * 0.3 + rnd.uniform(-.1, .1), s * w * 0.3, h)), bm.verts.new((-c * w * 0.3, -s * w * 0.3, h * 0.8))]
        bm.faces.new(v)
    for f in list(bm.faces):
        bm.faces.new([bm.verts.new(v.co) for v in reversed(f.verts)])  # visible des deux côtés sans épaisseur
    o = objet(nom, bm, mat)
    o.location = pos
    return o


# --- construction ----------------------------------------------------------------------------------

def vider():
    c = bpy.data.collections.get(COLL)
    if c:
        for o in list(c.objects):
            bpy.data.objects.remove(o, do_unlink=True)


PROF_V = 2.2  # profondeur d'une marche des volées
PALIER = (13.2, 31.8)  # palier à mi-hauteur (z = 3)


def profil_marches():
    """(y0, profondeur, z du dessus) de chaque marche : 6 marches, palier, 6 marches."""
    res = []
    for k in range(6):
        res.append((k * PROF_V, PROF_V, (k + 1) * HAUT))
    for k in range(6):
        res.append((PALIER[1] + k * PROF_V, PROF_V, 3 + (k + 1) * HAUT))
    return res


def sol_z(y):
    """Hauteur du nez des marches (ligne de pente) le long de l'escalier."""
    if y <= 0:
        return HAUT
    if y < PALIER[0]:
        return HAUT + (3 - HAUT) * y / (PALIER[0] - PROF_V) if y < PALIER[0] - PROF_V else 3
    if y <= PALIER[1]:
        return 3
    return min(6, 3 + HAUT + (3 - HAUT) * (y - PALIER[1]) / (LONG - PROF_V - PALIER[1]))


def dalles(nom, y0, y1, z1, zbas, M, rnd, liste, xin, larg=(7.0, 12.0), long_max=None, prolonge=0.35):
    """Rangée(s) de dalles de pierre de y0 à y1, dessus en z1."""
    ys = [y0]
    if long_max:
        while ys[-1] + long_max < y1 - 1:
            ys.append(ys[-1] + rnd.uniform(long_max * 0.6, long_max))
    ys.append(y1)
    for r in range(len(ys) - 1):
        coupes = [-xin]
        x = -xin + (rnd.uniform(0, 3) if r % 2 else 0)
        while True:
            x += rnd.uniform(*larg)  # dalles larges : moins de pièces, moins de triangles
            if x > xin - 3:
                break
            coupes.append(x)
        coupes.append(xin)
        for k in range(len(coupes) - 1):
            a, b = coupes[k] + 0.05, coupes[k + 1] - 0.05
            dz = rnd.uniform(-0.06, 0.02)
            mat = M["pierre"] if rnd.random() < 0.7 else M["pierre2"]
            coin = None
            if r == 0 and rnd.random() < 0.2:
                coin = (rnd.choice((-1, 1)) * rnd.uniform(0.5, 1.2), rnd.uniform(0.4, 0.8), rnd.uniform(0.15, 0.3))
            rot = (rnd.uniform(-0.008, 0.008), rnd.uniform(-0.006, 0.006), 0) if rnd.random() < 0.4 else None
            liste.append(boite(f"{nom}_{r}_{k}", a, b, ys[r] + 0.05, ys[r + 1] - 0.05 + (prolonge if r == len(ys) - 2 else 0), zbas, z1 + dz, mat, 0.08, rot, coin))


def fissure_faille(nom, centre, M, rnd, neons, n=7):
    """Fissure violette en étoile, à plat sur le sol (lignes brisées)."""
    cx, cy, cz = centre
    for b in range(n):
        ang = b * 2 * math.pi / n + rnd.uniform(-0.3, 0.3)
        p = Vector((cx, cy, cz))
        L = rnd.uniform(2.5, 5.5)
        larg = 0.34
        while L > 0:
            seg = rnd.uniform(0.8, 1.6)
            ang += rnd.uniform(-0.6, 0.6)
            q = p + Vector((math.cos(ang), math.sin(ang), 0)) * seg
            d = q - p
            nrm = Vector((-d.y, d.x, 0)).normalized() * larg / 2
            bm = bmesh.new()
            v = [bm.verts.new(p - nrm), bm.verts.new(q - nrm * 0.7), bm.verts.new(q + nrm * 0.7), bm.verts.new(p + nrm)]
            v2 = [bm.verts.new(x.co + Vector((0, 0, 0.05))) for x in v]
            bm.faces.new(v2)
            for i in range(4):
                j = (i + 1) % 4
                bm.faces.new((v[i], v[j], v2[j], v2[i]))
            neons.append(objet(f"{nom}_{b}_{L:.1f}", bm, M["faille"]))
            p = q
            larg *= 0.75
            L -= seg


def lampadaire(nom, pos, M, liste, neons, h=8.5, s=1):
    x, y, z = pos
    liste.append(boite(f"{nom}_Pied", x - 0.5, x + 0.5, y - 0.5, y + 0.5, z, z + 0.8, M["beton"], 0.08))
    liste.append(tube(f"{nom}_Mat", (x, y, z + 0.7), (x, y, z + h), 0.16, M["metal"], 6))
    # potence vers l'escalier, tête de lampe
    liste.append(tube(f"{nom}_Potence", (x, y, z + h - 0.1), (x - s * 1.8, y, z + h + 0.35), 0.1, M["metal"], 6))
    liste.append(boite(f"{nom}_Tete", x - s * 1.8 - 0.55, x - s * 1.8 + 0.55, y - 0.4, y + 0.4, z + h + 0.1, z + h + 0.6, M["metal"], 0.04))
    neons.append(boite(f"{nom}_Lampe", x - s * 1.8 - 0.45, x - s * 1.8 + 0.45, y - 0.3, y + 0.3, z + h - 0.02, z + h + 0.12, M["lampe"], 0))


def construire(graine=7):
    rnd = random.Random(graine)
    vider()
    M = matieres()
    M["faille"] = neon("Esc_Faille", "8A3FFF", 8.0)
    xin = X_LIMON - EP_LIMON / 2  # bord intérieur des murets (14,8)
    marches, limons, neons = [], [], []
    pm = profil_marches()
    for i, (y0, prof, z1) in enumerate(pm, start=1):
        # la dernière marche de chaque volée ne passe pas sous le palier ou la terrasse (même hauteur : scintillement)
        dalles(f"Dalle_{i}", y0, y0 + prof, z1, z1 - HAUT - 0.6, M, rnd, marches, xin, prolonge=0.0 if i in (6, 12) else 0.35)
        # nez de marche : cornière de métal (arrachée par endroits)
        xa = -xin + 0.3
        while xa < xin - 0.3:
            xb = min(xin - 0.3, xa + rnd.uniform(9, 16))
            if rnd.random() > 0.12:
                marches.append(boite(f"Nez_{i}_{xa:.0f}", xa, xb, y0 - 0.04, y0 + 0.22, z1 - 0.14, z1 + 0.07, M["metal"], 0.02))  # nettement au-dessus des dalles (qui montent de 0,02 au plus)
            xa = xb + rnd.uniform(0.2, 0.6)
        if i in (1, 6, 7, 12):
            neons.append(boite(f"NeonMarche_{i}", -xin + 0.6, xin - 0.6, y0 - 0.07, y0 - 0.02, z1 - 0.34, z1 - 0.22, M["neon"], 0))
    # palier (z = 3) : grandes dalles, une dalle centrale fendue par la faille
    palier = []
    dalles("Palier", PALIER[0], PALIER[1], 3.0, 2.2, M, rnd, palier, xin, larg=(7, 10), long_max=7.5)

    marches += palier
    # (fissure de faille sur le palier retirée à la demande du développeur, 2026-12-09)
    # seuil en bas
    marches.append(boite("Seuil", -xin, xin, -1.2, 0.02, -0.6, 0.06, M["pierre2"], 0.07))

    # murets : profil en escalier de la ligne de pente, piliers aux cassures
    h = 1.3
    ycass = [-1.2, PALIER[0] - PROF_V + 0.3, PALIER[1] + 0.3, LONG + 0.5]
    pts = [(-1.2, HAUT + h), (PALIER[0] - PROF_V + 0.3, 3 + h), (PALIER[1] + 0.3, 3 + h), (LONG + 0.5, 6 + h)]
    def zm(y):
        for k in range(len(pts) - 1):
            (ya, za), (yb, zb) = pts[k], pts[k + 1]
            if ya <= y <= yb:
                return za + (zb - za) * (y - ya) / (yb - ya)
        return pts[-1][1]
    for s in (-1, 1):
        xc = s * X_LIMON
        x0, x1 = xc - EP_LIMON / 2, xc + EP_LIMON / 2
        prof = [(-1.2, -0.6), (LONG + 0.5, -0.6)] + [(y, z) for y, z in reversed(pts)]
        limons.append(prisme_yz(f"Muret_{s}", prof, x0, x1, M["beton"], 0.05))
        # chaperons par tronçon (cassé à gauche sur la 2e volée)
        for k in range(len(pts) - 1):
            (ya, za), (yb, zb) = pts[k], pts[k + 1]
            morceaux = [(ya, yb)]
            if s < 0 and k == 2:
                yc = (ya + yb) / 2
                morceaux = [(ya, yc - 1.2), (yc + 1.0, yb)]
                for f in range(4):
                    yy = yc - 0.9 + f * 0.6
                    zz = zm(yy)
                    limons.append(tube(f"Fer_{f}", (xc + rnd.uniform(-0.3, 0.3), yy, zz - 0.5), (xc + rnd.uniform(-0.4, 0.4), yy + rnd.uniform(-0.3, 0.3), zz + rnd.uniform(0.2, 0.6)), 0.05, M["rouille"], 6))
                limons.append(boite("Chaperon_tombe", -xin + 0.3, -xin + 2.5, yc - 0.6, yc + 0.2, zm(yc) - h - 0.05 + 0.0, zm(yc) - h + 0.27, M["chaperon"], 0.04, (0.05, 0.1, 0.7)))
            for m_, (a, b) in enumerate(morceaux):
                pr = [(a, zm(a) - 0.02), (b, zm(b) - 0.02), (b, zm(b) + 0.28), (a, zm(a) + 0.28)]
                limons.append(prisme_yz(f"Chaperon_{s}_{k}_{m_}", pr, x0 - 0.15, x1 + 0.15, M["chaperon"], 0.04))
        # piliers aux cassures (un peu plus larges et hauts que le muret, chapeau, petite lampe néon)
        for k, y in enumerate(ycass):
            yy = min(max(y, -0.6), LONG - 0.2)
            ztop = max(zm(min(y + 0.6, LONG + 0.5)), zm(max(y - 0.6, -1.2))) + 0.9
            limons.append(boite(f"Pilier_{s}_{k}", xc - 0.95, xc + 0.95, yy - 0.95, yy + 0.95, -0.6, ztop, M["beton"], 0.07))
            limons.append(boite(f"PilierChap_{s}_{k}", xc - 1.15, xc + 1.15, yy - 1.15, yy + 1.15, ztop, ztop + 0.35, M["chaperon"], 0.05))
            neons.append(boite(f"PilierNeon_{s}_{k}", xc - s * 0.96 - 0.03, xc - s * 0.96 + 0.03, yy - 0.5, yy + 0.5, ztop - 0.6, ztop - 0.45, M["neon"], 0))
        # poteaux et main courante (une section tordue à droite)
        ys = [1.5, 6.0, 10.5, 15.0, 20.0, 25.0, 29.5, 34.5, 38.5, 43.0]
        hp = []
        for y in ys:
            if s < 0 and abs(y - (PALIER[1] + 0.3 + LONG + 0.5) / 2) < 1.6:
                continue
            z = zm(y) + 0.28
            limons.append(tube(f"Poteau_{s}_{y:.0f}", (xc, y, z - 0.05), (xc, y, z + 1.5), 0.08, M["metal"], 6))
            hp.append(Vector((xc, y, z + 1.5)))
        for k in range(len(hp) - 1):
            a, b = hp[k], hp[k + 1]
            if s > 0 and k == 3:
                m = (a + b) / 2 + Vector((0.3, 0, -0.6))
                limons.append(tube(f"Rampe_{s}_{k}a", a, m, 0.07, M["rouille"]))
                limons.append(tube(f"Rampe_{s}_{k}b", m, b, 0.07, M["rouille"]))
            else:
                limons.append(tube(f"Rampe_{s}_{k}", a, b, 0.07, M["metal"]))
        # néon sous le chaperon, côté marches, qui suit le profil
        xn = xc - s * (EP_LIMON / 2 + 0.03)
        for k in range(len(pts) - 1):
            a, b = pts[k][0] + 1.3, pts[k + 1][0] - 1.3
            if s < 0 and k == 2:
                continue  # éteint sous la brèche
            pr = [(a, zm(a) - 0.75), (b, zm(b) - 0.75), (b, zm(b) - 0.65), (a, zm(a) - 0.65)]
            neons.append(prisme_yz(f"MuretNeon_{s}_{k}", pr, xn - 0.03, xn + 0.03, M["neon"], 0))
        # lampadaires sur le palier
        lampadaire(f"Lampadaire_{s}", (xc, (PALIER[0] + PALIER[1]) / 2, 3 + h + 0.28), M, limons, neons, 8.0, s)
    # herbes dans les joints des marches et du palier
    for k in range(18):
        y0, prof, z1 = pm[rnd.randrange(len(pm))]
        x = rnd.choice((-1, 1)) * rnd.uniform(10, 14.3) if rnd.random() < 0.7 else rnd.uniform(-12, 12)
        limons.append(touffe(f"Herbe_{k}", (x, y0 + prof + 0.25, z1 - 0.02), rnd.uniform(0.3, 0.55), M["herbe"], rnd))
    for k in range(6):
        limons.append(touffe(f"HerbeP_{k}", (rnd.uniform(-14, 14), rnd.uniform(*PALIER), 2.98), rnd.uniform(0.3, 0.6), M["herbe"], rnd))
    return marches, limons, neons


def regrouper():
    """Fusionne en 5 objets d'export (appliquer les modificateurs d'abord)."""
    c = bpy.data.collections[COLL]
    dg = bpy.context.evaluated_depsgraph_get()
    groupes = {"Esc_Marches_A": [], "Esc_Marches_B": [], "Esc_Marches_C": [], "Esc_Limons": [], "Esc_Neon": [], "Esc_Lampes": []}
    for o in c.objects:
        n = o.name
        if o.active_material and o.active_material.name == "Esc_NeonBleu":
            groupes["Esc_Neon"].append(o)
        elif o.active_material and o.active_material.name == "Esc_Lampe":
            groupes["Esc_Lampes"].append(o)
        elif n.startswith(("Dalle", "Nez")):
            i = int(n.split("_")[1])
            groupes["Esc_Marches_" + "ABC"[(i - 1) // 4]].append(o)
        elif n.startswith("Palier"):
            groupes["Esc_Marches_B"].append(o)
        elif n.startswith("Seuil"):
            groupes["Esc_Marches_A"].append(o)
        else:
            groupes["Esc_Limons"].append(o)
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
        o = bpy.data.objects.new(nom, me)
        res[nom] = o
    ce = bpy.data.collections.get("Export") or bpy.data.collections.new("Export")
    if ce.name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(ce)
    for o in list(ce.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for o in res.values():
        ce.objects.link(o)
    for nom, o in res.items():
        print(nom, len(o.data.polygons), "faces,", sum(len(p.vertices) - 2 for p in o.data.polygons), "triangles")
    return res


# --- export vers Roblox -----------------------------------------------------------------------------
# Comme le kit d'immeubles : couleur cuite dans une texture par pièce (1024), FBX avec textures intégrées,
# centres des boîtes notés en JSON (le pivot d'un MeshPart importé est le centre de sa boîte).
# Les néons (Esc_Neon, Esc_Lampes) partent sans texture : matériau Neon et couleur réglés dans Roblox.
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\escalier"
TEXTURES = ("Esc_Marches_A", "Esc_Marches_B", "Esc_Marches_C", "Esc_Limons")


def cuire(res, taille=1024):
    import os
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 64
    sc.render.bake.use_pass_direct = False
    sc.render.bake.use_pass_indirect = False
    sc.render.bake.margin = 4
    for nom in TEXTURES:
        o = res[nom]
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004, scale_to_bounds=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        img = bpy.data.images.get("T_" + nom) or bpy.data.images.new("T_" + nom, taille, taille)
        img.scale(taille, taille)
        for m in o.data.materials:
            nt = m.node_tree
            for n in [n for n in nt.nodes if n.name == "CibleCuisson"]:
                nt.nodes.remove(n)
            ni = nt.nodes.new("ShaderNodeTexImage")
            ni.name = "CibleCuisson"
            ni.image = img
            nt.nodes.active = ni
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, use_clear=True)
        img.filepath_raw = os.path.join(DOSSIER_EXPORT, "T_" + nom + ".png")
        img.file_format = "PNG"
        img.save()
        for m in o.data.materials:
            nt = m.node_tree
            for n in [n for n in nt.nodes if n.name == "CibleCuisson"]:
                nt.nodes.remove(n)
        # une seule matière d'export qui lit la texture cuite
        me = bpy.data.materials.get("Exp_" + nom) or bpy.data.materials.new("Exp_" + nom)
        me.use_nodes = True
        nt = me.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        ni = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
        ni.image = img
        nt.links.new(ni.outputs["Color"], bsdf.inputs["Base Color"])
        o.data.materials.clear()
        o.data.materials.append(me)
        for p in o.data.polygons:
            p.material_index = 0
        print("cuit", nom)


def exporter(res):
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
    chemin = os.path.join(DOSSIER_EXPORT, "escalier.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, use_mesh_modifiers=True, mesh_smooth_type="FACE",
                             path_mode="COPY", embed_textures=True, axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, "escalier.json"), "w", encoding="utf-8") as f:
        json.dump(centres, f, indent=1)
    print(chemin, os.path.getsize(chemin))
    return centres
