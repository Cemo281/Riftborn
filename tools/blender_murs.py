# Murs du Nexus : nouvelle texture « béton cyberpunk » des modules du kit d'immeubles (Mur_Etage, Mur_Rdc, Mur_Corniche).
# Remplace la texture d'origine (bruit étiré 4 fois en hauteur, qui donnait des traînées façon planches de bois).
# A lancer en arrière-plan sur le fichier du kit, sans l'enregistrer (les UV et les maillages ne changent pas) :
#   blender.exe -b --disable-autoexec <Riftborn-modeles\nexus\kit-immeuble\kit-immeuble.blend> --python tools\blender_murs.py -- cuire rendre
#
# Repère des modules : X = largeur (12, de -6 à 6), Z = hauteur (6), face côté rue vers −Y (y = 0). 1 unité = 1 stud.
# Fenêtres de Mur_Etage : centres x = -4, 0, 4, largeur 2,2, de z = 1,7 à 4,3.
# Style (skill da-riftborn) : béton sombre et usé de la ville basse, jamais propre : grandes dalles (joints aux
# bords du module seulement), grain fin non étiré, fissures, grandes taches d'humidité, traînées de rouille et de
# crasse sous les appuis de fenêtre, suie au-dessus, salissure du bas, affichettes déchirées au rez-de-chaussée.
# Cuite en gris neutre : la teinte de chaque immeuble vient de SurfaceAppearance.Color dans Roblox (multiplication).
import bpy, os, sys

MODULES = {  # nom -> (taille de l'image, force de la salissure du bas, densité des affichettes, fenêtres ?)
    "Mur_Etage": (1024, 0.4, 0.06, True),
    "Mur_Rdc": (1024, 0.8, 0.35, False),
    "Mur_Corniche": (512, 0.3, 0.0, False),
}
DOSSIER = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\murs"
DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\murs"
GRIS = (0.26, 0.26, 0.27)  # béton (linéaire), environ #8B8B8E : 13 % plus sombre que l'ancienne texture (les néons ressortent)
VARIANTES = 3  # textures par module, taches et fissures décalées (répartition au hasard à la pose dans Roblox)
ROUILLE = (0.20, 0.11, 0.06)  # traînées de rouille (restent brunes une fois teintées)


class G:
    """Petit assistant pour écrire un arbre de nœuds sans répéter les liens."""

    def __init__(self, nt):
        self.nt = nt

    def n(self, t, **kw):
        node = self.nt.nodes.new(t)
        for k, v in kw.items():
            setattr(node, k, v)
        return node

    def lie(self, entree, v):
        if isinstance(v, (int, float)):
            entree.default_value = v
        elif isinstance(v, tuple):
            entree.default_value = v
        else:
            self.nt.links.new(v, entree)

    def math(self, op, a, b=0.0, clamp=False):
        m = self.n("ShaderNodeMath", operation=op, use_clamp=clamp)
        self.lie(m.inputs[0], a)
        self.lie(m.inputs[1], b)
        return m.outputs[0]

    def plage(self, v, a, b, c=0.0, d=1.0):
        r = self.n("ShaderNodeMapRange")
        self.lie(r.inputs["Value"], v)
        r.inputs["From Min"].default_value = a
        r.inputs["From Max"].default_value = b
        r.inputs["To Min"].default_value = c
        r.inputs["To Max"].default_value = d
        return r.outputs[0]

    def bruit(self, vec, echelle, detail=6.0, rugosite=0.6, dim="3D"):
        b = self.n("ShaderNodeTexNoise", noise_dimensions=dim)
        b.inputs["Scale"].default_value = echelle
        b.inputs["Detail"].default_value = detail
        b.inputs["Roughness"].default_value = rugosite
        self.lie(b.inputs["Vector"], vec)
        return b.outputs["Fac"]

    def vec(self, x=0.0, y=0.0, z=0.0):
        c = self.n("ShaderNodeCombineXYZ")
        self.lie(c.inputs["X"], x)
        self.lie(c.inputs["Y"], y)
        self.lie(c.inputs["Z"], z)
        return c.outputs[0]

    def melange(self, mode, a, b, f=1.0):
        m = self.n("ShaderNodeMix", data_type="RGBA", blend_type=mode)
        self.lie(m.inputs["Factor"], f)
        self.lie(m.inputs["A"], a)
        self.lie(m.inputs["B"], b)
        return m.outputs["Result"]


def materiau_beton(nom, salete, affiches, fenetres, variante=1):
    """Shader procédural en coordonnées objet, sortie Emission (cuisson EMIT)."""
    m = bpy.data.materials.get(nom) or bpy.data.materials.new(nom)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    g = G(nt)
    tc = g.n("ShaderNodeTexCoord")
    s = g.n("ShaderNodeSeparateXYZ")
    g.lie(s.inputs[0], tc.outputs["Object"])
    X, Y, Z = s.outputs["X"], s.outputs["Y"], s.outputs["Z"]
    sn = g.n("ShaderNodeSeparateXYZ")
    g.lie(sn.inputs[0], tc.outputs["Normal"])
    face = g.plage(g.math("ABSOLUTE", sn.outputs["Y"]), 0.6, 0.8)  # 1 sur la face côté rue, 0 sur les tableaux
    # P : coordonnées décalées selon la variante (taches, fissures, affiches à d'autres endroits) ; X, Y, Z restent
    # les vraies coordonnées pour ce qui dépend de la forme (joints, fenêtres, bas du module)
    dec = g.n("ShaderNodeVectorMath", operation="ADD")
    g.lie(dec.inputs[0], tc.outputs["Object"])
    dec.inputs[1].default_value = (variante * 37.3, variante * 11.9, variante * 23.7)
    P = dec.outputs[0]
    sd = g.n("ShaderNodeSeparateXYZ")
    g.lie(sd.inputs[0], P)
    Xd, Zd = sd.outputs["X"], sd.outputs["Z"]
    f = []  # facteurs multiplicatifs (1 = rien)

    # 1. grain fin, même échelle sur les 3 axes, et ton qui ondule lentement
    f.append(g.plage(g.bruit(P, 11.0, 10.0, 0.7), 0.3, 0.7, 0.84, 1.08))
    f.append(g.plage(g.bruit(P, 0.35, 3.0, 0.5), 0.35, 0.65, 0.8, 1.05))
    # 2. grandes taches d'humidité à bords nets, et une seconde couche plus petite
    f.append(g.plage(g.bruit(P, 0.5, 5.0, 0.62), 0.5, 0.58, 1.0, 0.62))
    f.append(g.plage(g.bruit(P, 1.6, 6.0, 0.6), 0.6, 0.66, 1.0, 0.8))
    # 3. éclats : petites plaques plus claires (béton frais sous la peinture tombée)
    f.append(g.plage(g.bruit(P, 2.2, 8.0, 0.7), 0.68, 0.7, 1.0, 1.25))
    # 4. fissures : arêtes de Voronoï déformées par un bruit (tracés irréguliers, jamais le même motif), épaisseur
    # et présence qui varient ; deux tailles : longues fissures rares et petit faïençage ; bords flous
    def fissures(echelle, deform, epais, seuil, force):
        dv = g.n("ShaderNodeVectorMath", operation="ADD")
        g.lie(dv.inputs[0], P)
        bv = g.n("ShaderNodeTexNoise")
        bv.inputs["Scale"].default_value = echelle * 1.7
        bv.inputs["Detail"].default_value = 4.0
        g.lie(bv.inputs["Vector"], P)
        sc_ = g.n("ShaderNodeVectorMath", operation="SCALE")
        g.lie(sc_.inputs[0], bv.outputs["Color"])
        sc_.inputs["Scale"].default_value = deform
        g.lie(dv.inputs[1], sc_.outputs[0])
        vo = g.n("ShaderNodeTexVoronoi", feature="DISTANCE_TO_EDGE")
        vo.inputs["Scale"].default_value = echelle
        g.lie(vo.inputs["Vector"], dv.outputs[0])
        larg = g.plage(g.bruit(P, echelle * 3.0), 0.3, 0.7, epais * 0.3, epais)  # épaisseur qui varie le long du trait
        trait = g.math("DIVIDE", vo.outputs["Distance"], larg, clamp=True)
        trait = g.plage(trait, 0.0, 1.0, 1.0 - force, 1.0)
        rare = g.plage(g.bruit(P, echelle * 0.7, 3.0), seuil, seuil + 0.06, 1.0, 0.0)  # 1 = pas de fissure ici
        return g.math("MAXIMUM", trait, rare)
    f.append(fissures(0.45, 1.4, 0.035, 0.53, 0.55))  # longues fissures
    f.append(fissures(1.8, 0.5, 0.018, 0.6, 0.4))  # faïençage
    # 5. joints : seulement aux bords du module (dalles de 12 × 6), sur la face côté rue
    jx = g.plage(g.math("SUBTRACT", 6.0, g.math("ABSOLUTE", X)), 0.0, 0.05, 0.0, 1.0)
    jz = g.math("MINIMUM", g.plage(Z, 0.0, 0.05), g.plage(g.math("SUBTRACT", 6.0, Z), 0.0, 0.05))
    joint = g.math("MINIMUM", jx, jz)
    f.append(g.plage(g.math("MAXIMUM", joint, g.math("SUBTRACT", 1.0, face)), 0.0, 1.0, 0.35, 1.0))
    # 6. salissure : du bas (éclaboussures) et du haut (eau qui ruisselle du joint), avec un bord irrégulier
    irr = g.plage(g.bruit(g.vec(g.math("MULTIPLY", X, 3.0), 0.0, 0.0), 1.0, 4.0), 0.3, 0.7, -0.4, 0.4)
    f.append(g.plage(g.math("ADD", Z, irr), 0.0, 1.8, 1.0 - salete, 1.0))
    f.append(g.plage(g.math("SUBTRACT", 6.0, g.math("ADD", Z, irr)), 0.0, 0.9, 0.78, 1.0))
    # 7. coulures : bruit très serré en X, étiré en Z, seulement près des joints du haut (courtes)
    cou = g.bruit(g.vec(g.math("MULTIPLY", X, 9.0), g.math("MULTIPLY", Z, 0.35), Y), 1.0, 3.0, 0.5)
    sous = g.plage(g.math("SUBTRACT", 6.0, Z), 0.0, 1.6, 1.0, 0.0)
    f.append(g.plage(g.math("MULTIPLY", g.plage(cou, 0.56, 0.68), sous), 0.0, 1.0, 1.0, 0.72))

    couleur = g.n("ShaderNodeRGB").outputs[0]
    couleur.default_value = (*GRIS, 1)
    for k in f:
        couleur = g.melange("MULTIPLY", couleur, g.vec(k, k, k))

    # 8. fenêtres (Mur_Etage) : traînées de rouille sous les appuis, suie au-dessus des linteaux
    if fenetres:
        # distance horizontale au centre de la fenêtre la plus proche (centres -4, 0, 4)
        dx = g.math("ABSOLUTE", g.math("SUBTRACT", g.math("MODULO", g.math("ADD", X, 6.0), 4.0), 2.0))
        dans = g.plage(dx, 1.0, 1.3, 1.0, 0.0)
        # traînées : bandes verticales irrégulières qui descendent de l'appui (z = 1,7) et s'effacent
        bandes = g.plage(g.bruit(g.vec(g.math("MULTIPLY", X, 6.0), 0.0, 0.0), 1.0, 2.0, 0.5), 0.42, 0.6)
        longueur = g.plage(g.bruit(g.vec(g.math("MULTIPLY", X, 2.0), 3.0, 0.0), 1.0, 2.0), 0.3, 0.7, 0.5, 1.6)
        sousappui = g.math("SUBTRACT", 1.7, Z)
        fondu = g.math("MULTIPLY", g.plage(sousappui, -0.05, 0.05), g.plage(g.math("DIVIDE", sousappui, longueur), 0.0, 1.0, 1.0, 0.0))
        trainee = g.math("MULTIPLY", g.math("MULTIPLY", dans, bandes), fondu, clamp=True)
        trainee = g.math("MULTIPLY", trainee, face)
        couleur = g.melange("MIX", couleur, (*ROUILLE, 1), g.math("MULTIPLY", trainee, 0.85))
        # suie au-dessus des fenêtres (z 4,3 à 5,4), plus large que la fenêtre
        dans2 = g.plage(dx, 1.0, 1.7, 1.0, 0.0)
        audessus = g.math("MULTIPLY", g.plage(Z, 4.25, 4.35), g.plage(Z, 4.3, 5.5, 1.0, 0.0))
        suie = g.math("MULTIPLY", g.math("MULTIPLY", dans2, audessus), g.plage(g.bruit(P, 3.0), 0.3, 0.7, 0.5, 1.0))
        couleur = g.melange("MULTIPLY", couleur, g.vec(*(g.plage(g.math("MULTIPLY", suie, face), 0.0, 1.0, 1.0, 0.45),) * 3))

    # 9. affichettes déchirées (en bas) et autocollants : cellules de Voronoï, rectangle autour du point de la
    # cellule, bords rongés par le bruit, papier sali ; quelques autocollants rose et cyan (ressortent malgré la teinte)
    if affiches > 0:
        def collages(echelle, proba, demi_l, demi_h, zmin, zmax, couleur_papier, graine):
            va = g.n("ShaderNodeTexVoronoi", feature="F1")
            va.inputs["Randomness"].default_value = 0.8
            va.inputs["Scale"].default_value = echelle
            g.lie(va.inputs["Vector"], g.vec(g.math("ADD", Xd, graine), Zd, 0.0))
            sa = g.n("ShaderNodeSeparateColor")
            g.lie(sa.inputs[0], va.outputs["Color"])
            choisie = g.plage(sa.outputs["Red"], 1.0 - proba, 1.0 - proba + 0.001)
            sp = g.n("ShaderNodeSeparateXYZ")
            g.lie(sp.inputs[0], va.outputs["Position"])
            rx = g.plage(g.math("ABSOLUTE", g.math("SUBTRACT", g.math("ADD", Xd, graine), sp.outputs["X"])), demi_l, demi_l + 0.02, 1.0, 0.0)
            rz = g.plage(g.math("ABSOLUTE", g.math("SUBTRACT", Zd, sp.outputs["Y"])), demi_h, demi_h + 0.02, 1.0, 0.0)
            ronge = g.plage(g.bruit(P, 3.5 / demi_l, 6.0), 0.33, 0.37)
            masque = g.math("MULTIPLY", g.math("MULTIPLY", rx, rz), g.math("MULTIPLY", choisie, ronge), clamp=True)
            hauteur = g.math("MULTIPLY", g.plage(Z, zmin, zmin + 0.1), g.plage(Z, zmax - 0.1, zmax, 1.0, 0.0))
            masque = g.math("MULTIPLY", g.math("MULTIPLY", masque, face), hauteur)
            # papier : couleur tirée de la cellule (blanc cassé, jaune, rose pâle), sali, avec des lignes de texte
            texte = g.plage(g.math("SINE", g.math("MULTIPLY", Z, 38.0)), 0.6, 0.9, 1.0, 0.6)
            sale = g.plage(g.bruit(P, 5.0), 0.3, 0.7, 0.65, 1.0)
            papier = g.melange("MULTIPLY", couleur_papier(sa), g.vec(*(g.math("MULTIPLY", texte, sale),) * 3))
            return masque, papier
        affiche_coul = lambda sa: g.melange("MIX", (0.6, 0.58, 0.5, 1), (0.75, 0.62, 0.3, 1), g.plage(sa.outputs["Green"], 0.6, 0.62))
        m1, p1 = collages(0.6, affiches, 0.5, 0.7, 0.5, 3.6, affiche_coul, 0.0)
        couleur = g.melange("MIX", couleur, p1, m1)
        auto_coul = lambda sa: g.melange("MIX", (0.9, 0.2, 0.7, 1), (0.25, 0.75, 0.95, 1), g.plage(sa.outputs["Green"], 0.5, 0.52))
        m2, p2 = collages(2.2, affiches * 0.6, 0.14, 0.1, 0.8, 3.0, auto_coul, 5.0)
        couleur = g.melange("MIX", couleur, p2, m2)

    em = g.n("ShaderNodeEmission")
    g.lie(em.inputs["Color"], couleur)
    out = g.n("ShaderNodeOutputMaterial")
    g.lie(out.inputs["Surface"], em.outputs[0])
    return m, couleur


def cuire():
    sc = bpy.context.scene
    try:
        sc.render.engine = "CYCLES"
    except TypeError as e:
        print(e)
    sc.cycles.samples = 4
    sc.cycles.bake_type = "EMIT"
    sc.render.bake.margin = 8
    os.makedirs(DOSSIER, exist_ok=True)
    chemins = {}
    for (nom, (taille, salete, affiches, fen)), v in ((it, v) for it in MODULES.items() for v in range(1, VARIANTES + 1)):
        o = bpy.data.objects[nom]
        ancien = o.data.materials[0]
        m, _ = materiau_beton(f"Cuisson_{nom}_{v}", salete, affiches, fen, v)
        img = bpy.data.images.new(f"T3_{nom}_{v}", taille, taille)
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = img
        m.node_tree.nodes.active = tex
        o.data.materials[0] = m
        def inclure(lc):  # la collection Modules est exclue ou cachée dans la vue
            for c in lc.children:
                if c.collection in o.users_collection:
                    c.exclude = False
                    c.hide_viewport = False
                    c.collection.hide_viewport = False
                    c.collection.hide_select = False
                    c.collection.hide_render = False
                    c.holdout = False
                    c.indirect_only = False
                inclure(c)
        inclure(bpy.context.view_layer.layer_collection)
        bpy.ops.object.select_all(action="DESELECT")
        o.hide_viewport = False
        o.hide_set(False)
        o.hide_render = False
        o.hide_select = False
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        print("SEL", o.name, o.select_get(), o.visible_get(), [c.name for c in o.users_collection])
        bpy.ops.object.bake(type="EMIT")
        chemin = os.path.join(DOSSIER, f"T_{nom}_v3_{v}.png")
        img.filepath_raw = chemin
        img.file_format = "PNG"
        img.save()
        chemins[(nom, v)] = chemin
        o.data.materials[0] = ancien  # le fichier n'est pas enregistré, mais on laisse la scène comme avant
        print("CUIT", chemin)
    return chemins


def rendre():
    """Comparaison avant / après : la même façade (rez-de-chaussée, 3 étages, corniche, 3 modules de large) deux
    fois, l'ancienne texture à gauche et la nouvelle à droite, teinte bleu-gris des immeubles, éclairage de nuit
    (lumière bleue d'ambiance, vitrine chaude, enseigne rose et cyan)."""
    sc = bpy.context.scene
    for o in sc.objects:
        o.hide_render = True
    teinte = (0.11, 0.13, 0.18)  # #5D6576 en linéaire, teinte du konbini
    coll = bpy.data.collections.new("Comparaison")
    sc.collection.children.link(coll)

    def mat_image(nom, chemin):
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        nt = m.node_tree
        b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(chemin, check_existing=True)
        mul = nt.nodes.new("ShaderNodeMix")
        mul.data_type = "RGBA"
        mul.blend_type = "MULTIPLY"
        mul.inputs["Factor"].default_value = 1.0
        nt.links.new(t.outputs["Color"], mul.inputs["A"])
        mul.inputs["B"].default_value = (*[c * 3.2 for c in teinte], 1)
        nt.links.new(mul.outputs["Result"], b.inputs["Base Color"])
        b.inputs["Roughness"].default_value = 0.9
        return m

    anciens = r"C:\Users\alice\Documents\Roblox\Riftborn-modeles\nexus\kit-immeuble\textures"
    import random
    rnd = random.Random(3)
    for cote, dx in (("Avant", -20.0), ("Apres", 20.0)):
        if cote == "Avant":
            mats = {(n, v): mat_image(f"Avant_{n}", os.path.join(anciens, f"T_{n}.png")) for n in MODULES for v in (1, 2, 3)}
        else:
            mats = {(n, v): mat_image(f"Apres_{n}_{v}", os.path.join(DOSSIER, f"T_{n}_v3_{v}.png")) for n in MODULES for v in range(1, VARIANTES + 1)}
        for i in range(3):
            x = dx + (i - 1) * 12
            for nom, z in (("Mur_Rdc", 0), ("Mur_Etage", 6), ("Mur_Etage", 12), ("Mur_Etage", 18), ("Mur_Corniche", 24)):
                c = bpy.data.objects[nom].copy()
                c.data = c.data.copy()
                c.data.materials[0] = mats[(nom, rnd.randint(1, 3))]
                c.location = (x, 0, z)
                c.rotation_euler = (0, 0, 0)
                c.hide_render = False
                coll.objects.link(c)
                # détails du kit par-dessus (fenêtres, appuis, climatiseurs, rideau), avec leur texture d'origine
                det = {"Mur_Rdc": "Details_RdcRideau", "Mur_Etage": f"Details_Etage{1 + (i + int(z)) % 4}"}.get(nom)
                if det:
                    d = bpy.data.objects[det].copy()
                    d.location = (x, 0, z)
                    d.rotation_euler = (0, 0, 0)
                    d.hide_render = False
                    coll.objects.link(d)
    # sol
    bpy.ops.mesh.primitive_plane_add(size=120, location=(0, -20, 0))
    sol = bpy.context.object
    ms = bpy.data.materials.new("SolComparaison")
    ms.use_nodes = True
    bs = next(n for n in ms.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bs.inputs["Base Color"].default_value = (0.012, 0.012, 0.016, 1)
    bs.inputs["Roughness"].default_value = 0.25
    sol.data.materials.append(ms)
    # lumières
    def lampe(nom, kind, loc, energie, couleur, taille=2.0, rot=(0, 0, 0)):
        d = bpy.data.lights.new(nom, kind)
        d.energy = energie
        d.color = couleur
        if kind == "AREA":
            d.size = taille
        ob = bpy.data.objects.new(nom, d)
        ob.location = loc
        ob.rotation_euler = rot
        coll.objects.link(ob)
    for dx in (-20.0, 20.0):
        lampe("Ambiance", "AREA", (dx, -30, 30), 9000, (0.45, 0.5, 1.0), 30, (1.0, 0, 0))
        lampe("Vitrine", "AREA", (dx, -2.5, 2.5), 900, (1.0, 0.75, 0.5), 10, (1.5708, 0, 0))
        lampe("Rose", "POINT", (dx - 9, -4, 14), 1800, (1.0, 0.3, 0.85))
        lampe("Cyan", "POINT", (dx + 10, -4, 9), 1400, (0.36, 0.88, 1.0))
    w = sc.world or bpy.data.worlds.new("Monde")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.004, 0.002, 0.012, 1)
    cam_d = bpy.data.cameras.new("CamComparaison")
    cam_d.lens = 32
    cam = bpy.data.objects.new("CamComparaison", cam_d)
    coll.objects.link(cam)
    sc.camera = cam
    try:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        try:
            sc.render.engine = "BLENDER_EEVEE"
        except TypeError as e:
            print(e)
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    import mathutils
    vues = {"ensemble": ((0, -78, 16), (0, 0, 13)), "pres_avant": ((-20, -16, 9), (-20, 0, 9)), "pres_apres": ((20, -16, 9), (20, 0, 9))}
    images = []
    for nom, (pos, cible) in vues.items():
        cam.location = pos
        d = mathutils.Vector(cible) - mathutils.Vector(pos)
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"murs_{nom}_v3.png")
        bpy.ops.render.render(write_still=True)
        images.append(sc.render.filepath)
    print("RENDUS", *images, sep="\n")


if "--" in sys.argv:
    arg = sys.argv[sys.argv.index("--") + 1:]
    if "cuire" in arg:
        cuire()
    if "rendre" in arg:
        rendre()
