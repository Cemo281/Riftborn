# Murs v5 : immeuble témoin « cyberpunk » (le développeur a refusé la v4 : « style peinture », pas assez de détails).
# Trois changements par rapport à la v3 :
#   1. vraie matière : textures photo de béton CC0, cuites avec relief (NormalMap) et brillance (RoughnessMap) ;
#      bandes mouillées et coulures très peu rugueuses, pour que les néons rose et cyan s'y reflètent ;
#   2. fouillis de façade : petit kit de pièces légères (tuyaux, câbles, climatiseurs, grilles, boîtiers,
#      enseignes et affiches à katakana, parabole), moins de 300 triangles par pièce ;
#   3. contraste : salissures à bords nets (coulures sous les appuis, suie au-dessus des fenêtres).
#
# Sources des textures (licence CC0, domaine public, https://polyhaven.com/license), téléchargées en 2K dans
# Riftborn-modeles/textures/polyhaven/ :
#   - Concrete Wall 008, https://polyhaven.com/a/concrete_wall_008 (photo Charlotte Baglioni, traitement
#     Dario Barresi) : béton banché, joints et trous de tirants. Base des murs.
#   - Concrete Wall 006, https://polyhaven.com/a/concrete_wall_006 : béton sombre et taché, mélangé par zones.
# Images des enseignes et affiches : tools/textures_facade.py (marques inventées).
#
# A lancer en arrière-plan sur le fichier du kit, sans l'enregistrer :
#   blender.exe -b --disable-autoexec <Riftborn-modeles\nexus\kit-immeuble\kit-immeuble.blend> --python tools\blender_temoin.py -- cuire rendre
import math
import os
import random
import sys

import bmesh
import bpy
import mathutils

RACINE = r"C:\Users\alice\Documents\Roblox"
PH = os.path.join(RACINE, "Riftborn-modeles", "textures", "polyhaven")
DOSSIER = os.path.join(RACINE, "Riftborn-uploads", "nexus", "murs")
FACADE = os.path.join(RACINE, "Riftborn-uploads", "nexus", "facade")
RENDUS = os.path.join(RACINE, "Riftborn-references", "visuels", "murs")
VERSION = "v6"  # cartes du béton : v6 = retouche de la v5 (coulures irrégulières, taches sombres à bord adouci)
RENDU = "v7"  # v7 = béton v6 + plaques de brique redessinées (tools/retouche_briques.py, T_Details_EtageN_v7.png)
MODULES = {"Mur_Etage": (1024, 3), "Mur_Rdc": (1024, 3), "Mur_Corniche": (512, 3)}  # taille, versions
TEINTE = (0.11, 0.13, 0.18)  # teinte bleu-gris des immeubles (comme le konbini), en linéaire


# ---------------------------------------------------------------- petits outils de nœuds
class G:
    def __init__(self, nt):
        self.nt = nt

    def n(self, t, **kw):
        nd = self.nt.nodes.new(t)
        for k, v in kw.items():
            setattr(nd, k, v)
        return nd

    def lie(self, entree, x):
        if isinstance(x, (int, float)):
            entree.default_value = x
        elif isinstance(x, tuple):
            entree.default_value = x
        else:
            self.nt.links.new(x, entree)

    def m(self, op, a, b=0.0, clamp=False):
        nd = self.n("ShaderNodeMath", operation=op, use_clamp=clamp)
        self.lie(nd.inputs[0], a)
        self.lie(nd.inputs[1], b)
        return nd.outputs[0]

    def plus_que(self, a, seuil):  # bord net
        return self.m("GREATER_THAN", a, seuil)

    def moins_que(self, a, seuil):
        return self.m("LESS_THAN", a, seuil)

    def et(self, *masques):
        r = masques[0]
        for k in masques[1:]:
            r = self.m("MULTIPLY", r, k)
        return r

    def bruit(self, vec, echelle, detail=2.0, rugo=0.5):
        nd = self.n("ShaderNodeTexNoise")
        nd.inputs["Scale"].default_value = echelle
        nd.inputs["Detail"].default_value = detail
        nd.inputs["Roughness"].default_value = rugo
        self.lie(nd.inputs["Vector"], vec)
        return nd.outputs["Fac"]

    def vec(self, x, y, z):
        nd = self.n("ShaderNodeCombineXYZ")
        self.lie(nd.inputs[0], x)
        self.lie(nd.inputs[1], y)
        self.lie(nd.inputs[2], z)
        return nd.outputs[0]

    def plage(self, x, a, b):
        """x ramené de [a, b] à [0, 1], borné."""
        nd = self.n("ShaderNodeMapRange", clamp=True)
        self.lie(nd.inputs["Value"], x)
        nd.inputs["From Min"].default_value = a
        nd.inputs["From Max"].default_value = b
        return nd.outputs["Result"]

    def mix(self, a, b, fac, mode="MIX"):
        nd = self.n("ShaderNodeMix", data_type="RGBA", blend_type=mode)
        self.lie(nd.inputs["Factor"], fac)
        self.lie(nd.inputs["A"], a)
        self.lie(nd.inputs["B"], b)
        return nd.outputs["Result"]

    def mixf(self, a, b, fac):
        nd = self.n("ShaderNodeMix", data_type="FLOAT")
        self.lie(nd.inputs["Factor"], fac)
        self.lie(nd.inputs["A"], a)
        self.lie(nd.inputs["B"], b)
        return nd.outputs["Result"]

    def image(self, chemin, vec, non_couleur=False, boite=True):
        nd = self.n("ShaderNodeTexImage")
        nd.image = bpy.data.images.load(chemin, check_existing=True)
        if non_couleur:
            nd.image.colorspace_settings.name = "Non-Color"
        if boite:
            nd.projection = "BOX"
            nd.projection_blend = 0.15
        self.lie(nd.inputs["Vector"], vec)
        return nd


def colonnes(g, X, largeur, graine, proba):
    """Masque de colonnes verticales à bords nets : 1 sur une colonne choisie (au hasard stable), 0 ailleurs."""
    idx = g.m("FLOOR", g.m("DIVIDE", X, largeur))
    h = g.bruit(g.vec(g.m("MULTIPLY", idx, 0.731), graine, 0.0), 1.0, 0.0)
    return g.plus_que(h, 1.0 - proba), idx


def trainees(g, X, Z, z0, lmin, lmax, densite, graine):
    """Coulures qui pendent sous la hauteur z0 : bandes de largeur variable qui ondulent un peu avec la hauteur,
    longueur qui varie en continu le long du mur, plus claires vers le bas, force variable. Bord net en largeur
    (contraste), mais plus de rectangles réguliers (v5 : effet « code-barres »)."""
    ondule = g.m("MULTIPLY", g.m("SUBTRACT", g.bruit(g.vec(g.m("MULTIPLY", X, 1.5), g.m("MULTIPLY", Z, 0.8), graine), 1.0, 2.0), 0.5), 0.25)
    xd = g.m("ADD", X, ondule)
    bande = g.plus_que(g.bruit(g.vec(g.m("MULTIPLY", xd, densite), graine, 0.0), 1.0, 2.0, 0.5), 0.49)
    l = g.m("ADD", lmin, g.m("MULTIPLY", g.plage(g.bruit(g.vec(g.m("MULTIPLY", xd, 0.9), graine + 7.0, 0.0), 1.0, 1.0), 0.3, 0.7), lmax - lmin))
    d = g.m("SUBTRACT", z0, Z)
    dedans = g.et(g.plus_que(d, 0.0), g.moins_que(d, l))
    fondu = g.m("SUBTRACT", 1.0, g.plage(g.m("DIVIDE", d, l), 0.65, 1.0))
    force = g.m("ADD", 0.55, g.m("MULTIPLY", g.plage(g.bruit(g.vec(g.m("MULTIPLY", xd, 3.0), graine + 3.0, 0.0), 1.0, 2.0), 0.3, 0.7), 0.45))
    return g.et(bande, dedans, fondu, force)


def longueur(g, idx, graine, mini, maxi):
    h = g.bruit(g.vec(g.m("MULTIPLY", idx, 1.37), graine + 3.0, 1.0), 1.0, 0.0)
    return g.m("ADD", mini, g.m("MULTIPLY", g.m("MULTIPLY", g.m("SUBTRACT", h, 0.3), 2.5, clamp=True), maxi - mini))


# ---------------------------------------------------------------- matière des murs (pour la cuisson)
def materiau_mur(nom, module, variante):
    m = bpy.data.materials.get(nom) or bpy.data.materials.new(nom)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    g = G(nt)
    tc = g.n("ShaderNodeTexCoord")
    sp = g.n("ShaderNodeSeparateXYZ")
    g.lie(sp.inputs[0], tc.outputs["Object"])
    X, Z = sp.outputs["X"], sp.outputs["Z"]
    sn = g.n("ShaderNodeSeparateXYZ")
    g.lie(sn.inputs[0], tc.outputs["Normal"])
    face = g.plus_que(g.m("ABSOLUTE", sn.outputs["Y"]), 0.7)  # face côté rue (pas les tableaux des fenêtres)

    def carte(echelle, dx, dz):
        mp = g.n("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (1 / echelle,) * 3
        mp.inputs["Location"].default_value = (dx, 0.0, dz)
        g.lie(mp.inputs["Vector"], tc.outputs["Object"])
        return mp.outputs[0]

    # 008 : une image = 12 studs (dalles de 3 × 6, trous de tirants) ; 006 : taches, 10 studs
    v8 = carte(12.0, 0.37 * variante, 0.5 + 0.21 * variante)
    v6 = carte(10.0, 0.61 * variante, 0.13 * variante)
    c8 = g.image(os.path.join(PH, "concrete_wall_008_diff_2k.jpg"), v8)
    r8 = g.image(os.path.join(PH, "concrete_wall_008_rough_2k.jpg"), v8, True)
    c6 = g.image(os.path.join(PH, "concrete_wall_006_diff_2k.jpg"), v6)
    P = g.vec(g.m("ADD", X, variante * 17.3), sp.outputs["Y"], g.m("ADD", Z, variante * 5.1))
    # zones sombres : bord progressif et déchiqueté par le détail du bruit (v5 : bord net, effet « camouflage »)
    zone6 = g.plage(g.bruit(P, 0.18, 7.0, 0.68), 0.46, 0.58)
    couleur = g.mix(c8.outputs["Color"], c6.outputs["Color"], g.m("MULTIPLY", zone6, 0.9))
    hs = g.n("ShaderNodeHueSaturation")
    hs.inputs["Saturation"].default_value = 0.35  # presque gris : la teinte vient de l'immeuble dans Roblox
    hs.inputs["Value"].default_value = 0.72
    g.lie(hs.inputs["Color"], couleur)
    couleur = hs.outputs[0]
    rugo = g.m("ADD", 0.55, g.m("MULTIPLY", r8.outputs["Color"], 0.4))

    sale = (0.045, 0.04, 0.035, 1)
    rouille = (0.09, 0.05, 0.025, 1)
    # bandes mouillées : colonnes de 0,6 à 1,5 stud, très peu rugueuses (reflets des néons), un peu plus sombres
    col, idx = colonnes(g, g.m("ADD", X, variante * 3.3), 0.9, 11.0 + variante, 0.22)
    debut = longueur(g, idx, 21.0 + variante, 0.0, 4.5)
    mouille = g.et(col, g.moins_que(Z, g.m("SUBTRACT", 6.0, debut)), face)  # du bas jusqu'à une hauteur au hasard
    mouille = g.m("MAXIMUM", mouille, g.et(g.moins_que(Z, g.m("ADD", 0.5, g.m("MULTIPLY", g.bruit(P, 3.0), 0.6))), face)) if module == "Mur_Rdc" else mouille
    couleur = g.mix(couleur, (0.0, 0.0, 0.0, 1), g.m("MULTIPLY", mouille, 0.3))
    rugo = g.mixf(rugo, 0.1, mouille)

    # coulures nettes qui pendent du haut du module (sous la dalle d'étage)
    coul = g.et(trainees(g, g.m("ADD", X, variante * 1.9), Z, 6.0, 0.2, 1.5, 4.0, 31.0 + variante), face)
    couleur = g.mix(couleur, sale, g.m("MULTIPLY", coul, 0.65))
    rugo = g.mixf(rugo, 0.25, coul)

    if module == "Mur_Etage":
        # fenêtres centrées en x = -4, 0, 4, appuis à z 1,55, linteaux à z 4,4
        dx = g.m("ABSOLUTE", g.m("SUBTRACT", g.m("MODULO", g.m("ADD", X, 6.0), 4.0), 2.0))
        sous = g.moins_que(dx, 1.35)
        coulure = g.et(sous, trainees(g, X, Z, 1.56, 0.3, 1.5, 6.0, 51.0 + variante), face)
        couleur = g.mix(couleur, rouille, g.m("MULTIPLY", coulure, 0.8))
        rugo = g.mixf(rugo, 0.2, coulure)
        # suie au-dessus des fenêtres : bloc à bord dentelé net
        haut = g.m("ADD", 4.75, g.m("MULTIPLY", g.bruit(g.vec(g.m("MULTIPLY", X, 3.0), variante, 0.0), 1.0, 3.0), 1.2))
        suie = g.et(g.moins_que(dx, 1.5), g.plus_que(Z, 4.38), g.moins_que(Z, haut), face)
        couleur = g.mix(couleur, sale, g.m("MULTIPLY", suie, 0.7))
    if module == "Mur_Rdc":
        # éclaboussures du trottoir : bas du mur sombre, bord dentelé net
        bas = g.moins_que(Z, g.m("ADD", 0.7, g.m("MULTIPLY", g.bruit(g.vec(g.m("MULTIPLY", X, 4.0), 0.0, 0.0), 1.0, 4.0), 0.8)))
        couleur = g.mix(couleur, sale, g.m("MULTIPLY", g.et(bas, face), 0.55))

    bsdf = g.n("ShaderNodeBsdfPrincipled")
    g.lie(bsdf.inputs["Base Color"], couleur)
    g.lie(bsdf.inputs["Roughness"], rugo)
    # relief : hauteur = clarté du béton 008 (joints, trous de tirants, pores en creux) ; les coulures sont plates
    gris = g.n("ShaderNodeRGBToBW")
    g.lie(gris.inputs[0], c8.outputs["Color"])
    bump = g.n("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.9
    bump.inputs["Distance"].default_value = 0.04
    g.lie(bump.inputs["Height"], gris.outputs[0])
    g.lie(bsdf.inputs["Normal"], bump.outputs["Normal"])
    out = g.n("ShaderNodeOutputMaterial")
    g.lie(out.inputs["Surface"], bsdf.outputs[0])
    return m


def inclure(o):
    def rec(lc):
        for c in lc.children:
            if c.collection in o.users_collection:
                c.exclude = False
                c.hide_viewport = False
                c.collection.hide_viewport = False
                c.collection.hide_select = False
                c.collection.hide_render = False
                c.holdout = False
                c.indirect_only = False
            rec(c)
    rec(bpy.context.view_layer.layer_collection)
    o.hide_viewport = False
    o.hide_set(False)
    o.hide_render = False
    o.hide_select = False


def cuire():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 4
    sc.render.bake.margin = 8
    os.makedirs(DOSSIER, exist_ok=True)
    for nom, (taille, nv) in MODULES.items():
        o = bpy.data.objects[nom]
        inclure(o)
        ancien = o.data.materials[0]
        for v in range(1, nv + 1):
            m = materiau_mur(f"Cuisson5_{nom}_{v}", nom, v)
            o.data.materials[0] = m
            for carte, type_, nc in (("Couleur", "DIFFUSE", False), ("Rugosite", "ROUGHNESS", True), ("Normale", "NORMAL", True)):
                img = bpy.data.images.new(f"T5_{nom}_{v}_{carte}", taille, taille)
                if nc:
                    img.colorspace_settings.name = "Non-Color"
                tex = m.node_tree.nodes.new("ShaderNodeTexImage")
                tex.image = img
                m.node_tree.nodes.active = tex
                bpy.ops.object.select_all(action="DESELECT")
                o.select_set(True)
                bpy.context.view_layer.objects.active = o
                if type_ == "DIFFUSE":
                    bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"})
                elif type_ == "NORMAL":
                    bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
                else:
                    bpy.ops.object.bake(type="ROUGHNESS")
                chemin = os.path.join(DOSSIER, f"T_{nom}_{VERSION}_{v}_{carte}.png")
                img.filepath_raw = chemin
                img.file_format = "PNG"
                img.save()
                m.node_tree.nodes.remove(tex)
                print("CUIT", chemin)
        o.data.materials[0] = ancien


# ---------------------------------------------------------------- kit de fouillis de façade
def mat_simple(nom, couleur, rugo=0.6, metal=0.0, emission=None, image=None, alpha=False, force=3.0):
    m = bpy.data.materials.get(nom)
    if m:
        return m
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*couleur, 1)
    b.inputs["Roughness"].default_value = rugo
    b.inputs["Metallic"].default_value = metal
    if image:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(image, check_existing=True)
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
        if alpha:
            nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
            try:
                m.blend_method = "CLIP"
            except Exception:
                pass
        if emission:
            nt.links.new(t.outputs["Color"], b.inputs["Emission Color"])
            b.inputs["Emission Strength"].default_value = force
    elif emission:
        b.inputs["Emission Color"].default_value = (*emission, 1)
        b.inputs["Emission Strength"].default_value = force
    return m


def nouvel_objet(nom, bm, mats):
    me = bpy.data.meshes.new(nom)
    bm.to_mesh(me)
    bm.free()
    for mt in mats:
        me.materials.append(mt)
    o = bpy.data.objects.new(nom, me)
    return o


def boite(bm, centre, taille, mat=0):
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]:
        v.co = mathutils.Vector((v.co.x * taille[0] + centre[0], v.co.y * taille[1] + centre[1], v.co.z * taille[2] + centre[2]))
    for f in {f for v in r["verts"] for f in v.link_faces}:
        f.material_index = mat
    return r


def cylindre(bm, centre, rayon, haut, cotes=6, mat=0, axe="Z"):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=cotes, radius1=rayon, radius2=rayon, depth=haut)
    rot = {"Z": mathutils.Matrix.Identity(3), "X": mathutils.Matrix.Rotation(math.pi / 2, 3, "Y"), "Y": mathutils.Matrix.Rotation(math.pi / 2, 3, "X")}[axe]
    for v in r["verts"]:
        v.co = rot @ v.co + mathutils.Vector(centre)
    for f in {f for v in r["verts"] for f in v.link_faces}:
        f.material_index = mat
    return r


def kit():
    """Pièces du fouillis, chacune à l'origine, façade = plan y = 0, côté rue = -Y."""
    metal = mat_simple("F_Metal", (0.05, 0.055, 0.065), 0.45, 0.6)
    rouille = mat_simple("F_Rouille", (0.09, 0.05, 0.03), 0.8, 0.2)
    plastique = mat_simple("F_Plastique", (0.12, 0.12, 0.11), 0.55)
    cable = mat_simple("F_Cable", (0.012, 0.012, 0.014), 0.35)
    fond = mat_simple("F_Fond", (0.02, 0.02, 0.025), 0.4)
    pieces = {}

    bm = bmesh.new()  # tuyau de descente, un étage (6 studs), avec 2 colliers
    cylindre(bm, (0, -0.3, 3.0), 0.17, 6.0, 6, 0)
    for z in (0.8, 4.6):
        cylindre(bm, (0, -0.3, z), 0.23, 0.14, 6, 1)
        boite(bm, (0, -0.1, z), (0.08, 0.3, 0.1), 1)
    pieces["Tuyau"] = nouvel_objet("F_Tuyau", bm, [metal, rouille])

    bm = bmesh.new()  # climatiseur avec ventilateur et pattes
    boite(bm, (0, -0.45, 0), (1.5, 0.75, 1.0), 0)
    cylindre(bm, (0.2, -0.83, 0), 0.36, 0.03, 8, 1, "Y")
    boite(bm, (-0.5, -0.83, 0), (0.25, 0.03, 0.7), 1)
    for x in (-0.6, 0.6):
        boite(bm, (x, -0.4, -0.55), (0.06, 0.8, 0.06), 2)
    pieces["Clim"] = nouvel_objet("F_Clim", bm, [plastique, fond, metal])

    bm = bmesh.new()  # grille d'aération à lames
    boite(bm, (0, -0.06, 0), (1.2, 0.12, 0.8), 0)
    for k in range(4):
        boite(bm, (0, -0.15, -0.27 + k * 0.18), (1.05, 0.06, 0.05), 1)
    pieces["Grille"] = nouvel_objet("F_Grille", bm, [metal, fond])

    bm = bmesh.new()  # boîtier électrique et sa gaine qui descend
    boite(bm, (0, -0.15, 0), (0.7, 0.3, 0.95), 0)
    boite(bm, (0.12, -0.31, 0.05), (0.18, 0.02, 0.12), 1)
    cylindre(bm, (-0.2, -0.12, -1.3), 0.06, 1.7, 4, 2)
    pieces["Boitier"] = nouvel_objet("F_Boitier", bm, [plastique, mat_simple("F_Voyant", (0.02, 0.1, 0.12), 0.3, 0, (0.36, 0.88, 1.0), force=8.0), cable])

    bm = bmesh.new()  # parabole sur un mât
    r = bmesh.ops.create_cone(bm, cap_ends=False, segments=8, radius1=0.75, radius2=0.12, depth=0.3)
    rot = mathutils.Matrix.Rotation(math.radians(-70), 3, "X")
    for v in r["verts"]:
        v.co = rot @ v.co + mathutils.Vector((0, -0.4, 1.4))
    cylindre(bm, (0, 0, 0.6), 0.05, 1.4, 4, 0)
    pieces["Parabole"] = nouvel_objet("F_Parabole", bm, [mat_simple("F_Blanc", (0.35, 0.35, 0.34), 0.5)])

    for nom in ("Ramen", "Kairo", "Zen"):  # enseigne verticale lumineuse, 1 × 3, deux faces
        bm = bmesh.new()
        boite(bm, (0, 0, 0), (0.32, 1.0, 3.0), 0) if nom == "Kairo" else boite(bm, (0, -0.16, 0), (1.0, 0.32, 3.0), 0)
        if nom == "Kairo":  # enseigne en drapeau, perpendiculaire au mur, faces vers ±X
            for sx in (-1, 1):
                f = bm.faces.new([bm.verts.new(c) for c in (
                    (sx * 0.17, -0.5 * sx, -1.5), (sx * 0.17, 0.5 * sx, -1.5), (sx * 0.17, 0.5 * sx, 1.5), (sx * 0.17, -0.5 * sx, 1.5))])
                f.material_index = 1
            boite(bm, (0, 0.75, 1.2), (0.06, 0.6, 0.06), 2)
            boite(bm, (0, 0.75, -1.2), (0.06, 0.6, 0.06), 2)
        else:
            f = bm.faces.new([bm.verts.new(c) for c in ((-0.48, -0.33, -1.48), (0.48, -0.33, -1.48), (0.48, -0.33, 1.48), (-0.48, -0.33, 1.48))])
            f.material_index = 1
        uv = bm.loops.layers.uv.new()
        for f in bm.faces:
            if f.material_index == 1:
                for l, c in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
                    l[uv].uv = c
        pieces["Enseigne_" + nom] = nouvel_objet("F_Enseigne_" + nom, bm, [fond, mat_simple(
            "F_Ecran_" + nom, (0, 0, 0), 0.3, 0, True, os.path.join(FACADE, f"Enseigne_{nom}.png"), force=4.0), metal])

    for nom in ("Soma", "Neuro", "Zen"):  # affiche collée, 2 × 3
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new(c) for c in ((-1, -0.03, -1.5), (1, -0.03, -1.5), (1, -0.03, 1.5), (-1, -0.03, 1.5))])
        uv = bm.loops.layers.uv.new()
        for l, c in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            l[uv].uv = c
        pieces["Affiche_" + nom] = nouvel_objet("F_Affiche_" + nom, bm, [mat_simple(
            "F_Papier_" + nom, (1, 1, 1), 0.85, 0, None, os.path.join(FACADE, f"Affiche_{nom}.png"), True)])
    return pieces


def cables(nom, points, sag=0.9, n=3):
    """Faisceau de n câbles qui pendent entre deux points (courbe convertie en maillage à 4 côtés)."""
    cu = bpy.data.curves.new(nom, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = 0.035
    cu.bevel_resolution = 0
    cu.resolution_u = 1
    a, b = mathutils.Vector(points[0]), mathutils.Vector(points[1])
    for k in range(n):
        sp = cu.splines.new("POLY")
        seg = 9
        sp.points.add(seg)
        dec = mathutils.Vector((0, -0.25 - 0.08 * k, -0.12 * k))
        for i in range(seg + 1):
            t = i / seg
            p = a.lerp(b, t) + dec
            p.z -= (sag + 0.25 * k) * 4 * t * (1 - t)
            sp.points[i].co = (*p, 1)
    o = bpy.data.objects.new(nom, cu)
    o.data.materials.append(bpy.data.materials["F_Cable"])
    return o


def triangles(o):
    dg = bpy.context.evaluated_depsgraph_get()
    me = o.evaluated_get(dg).to_mesh()
    t = sum(len(p.vertices) - 2 for p in me.polygons)
    o.evaluated_get(dg).to_mesh_clear()
    return t


# ---------------------------------------------------------------- rendu de comparaison
def rendre():
    sc = bpy.context.scene
    for o in sc.objects:
        o.hide_render = True
    coll = bpy.data.collections.new("Temoin")
    sc.collection.children.link(coll)

    def mat_cuite(nom, module, v, version):
        m = bpy.data.materials.new(nom)
        m.use_nodes = True
        nt = m.node_tree
        b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        teinte = nt.nodes.new("ShaderNodeMix")
        teinte.data_type = "RGBA"
        teinte.blend_type = "MULTIPLY"
        teinte.inputs["Factor"].default_value = 1.0
        teinte.inputs["B"].default_value = (*[c * 3.2 for c in TEINTE], 1)
        if version == "v3":
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(os.path.join(DOSSIER, f"T_{module}_v3_{v}.png"), check_existing=True)
            nt.links.new(t.outputs["Color"], teinte.inputs["A"])
            b.inputs["Roughness"].default_value = 0.9
        else:
            base = os.path.join(DOSSIER, f"T_{module}_{version}_{v}_")
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(base + "Couleur.png", check_existing=True)
            nt.links.new(t.outputs["Color"], teinte.inputs["A"])
            r = nt.nodes.new("ShaderNodeTexImage")
            r.image = bpy.data.images.load(base + "Rugosite.png", check_existing=True)
            r.image.colorspace_settings.name = "Non-Color"
            nt.links.new(r.outputs["Color"], b.inputs["Roughness"])
            nn = nt.nodes.new("ShaderNodeTexImage")
            nn.image = bpy.data.images.load(base + "Normale.png", check_existing=True)
            nn.image.colorspace_settings.name = "Non-Color"
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(nn.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
        nt.links.new(teinte.outputs["Result"], b.inputs["Base Color"])
        return m

    def poser(o, loc, rot_z=0.0):
        c = o.copy()
        c.location = loc
        c.rotation_euler = (0, 0, math.radians(rot_z))
        c.hide_render = False
        coll.objects.link(c)
        return c

    def immeuble(dx, version):
        objets = []
        mats = {}
        for nom, (_, nv) in MODULES.items():
            for v in range(1, 3):
                vv = 1 + (v - 1) % (3 if version == "v3" else nv)
                mats[(nom, v)] = mat_cuite(f"{version}_{nom}_{v}", nom, vv, version)
        for i in range(3):
            x = dx + (i - 1) * 12
            for etage, (nom, z) in enumerate((("Mur_Rdc", 0), ("Mur_Etage", 6), ("Mur_Etage", 12), ("Mur_Etage", 18), ("Mur_Corniche", 24))):
                c = bpy.data.objects[nom].copy()
                c.data = c.data.copy()
                c.data.materials[0] = mats[(nom, 1 + (i + etage) % 2)]
                c.location = (x, 0, z)
                c.rotation_euler = (0, 0, 0)
                c.hide_render = False
                coll.objects.link(c)
                objets.append(c)
                det = {"Mur_Rdc": "Details_RdcRideau" if i != 1 else "Details_RdcEchoppe", "Mur_Etage": f"Details_Etage{1 + (i + int(z)) % 4}"}.get(nom)
                if det:
                    d = bpy.data.objects[det].copy()
                    if version != "v5" and os.path.exists(os.path.join(DOSSIER, f"T_{det}_{RENDU}.png")):  # étages 1 et 3 : sans plaque
                        d.data = d.data.copy()
                        img = os.path.join(DOSSIER, f"T_{det}_{RENDU}.png")
                        for k, mt in enumerate(d.data.materials):
                            mt = mt.copy()
                            for nd in mt.node_tree.nodes:
                                if nd.type == "TEX_IMAGE" and nd.image and "Details_Etage" in nd.image.name:
                                    nd.image = bpy.data.images.load(img, check_existing=True)
                            d.data.materials[k] = mt
                    d.location = (x, 0, z)
                    d.rotation_euler = (0, 0, 0)
                    d.hide_render = False
                    coll.objects.link(d)
                    objets.append(d)
        return objets

    avant = immeuble(-48.0, "v5")  # version en jeu
    v5 = immeuble(0.0, VERSION)

    # fouillis sur le témoin seulement (x de -18 à 18 ; fenêtres en x = -16,-12,-8 / -4,0,4 / 8,12,16, largeur 2,4)
    P = kit()
    fouillis = []
    _poser = poser

    def poser(o, loc, rot_z=0.0):  # même fouillis sur les deux immeubles ; on ne compte que celui de droite
        _poser(o, (loc[0] - 48.0, loc[1], loc[2]), rot_z)
        return _poser(o, loc, rot_z)

    for z in (0, 6, 12, 18):
        fouillis.append(poser(P["Tuyau"], (-6.0, 0, z)))
        fouillis.append(poser(P["Tuyau"], (14.0, 0, z)))
    fouillis.append(poser(P["Clim"], (-10.0, 0, 12.6)))
    fouillis.append(poser(P["Clim"], (10.0, 0, 18.6)))
    fouillis.append(poser(P["Clim"], (-14.0, 0, 18.6)))
    fouillis.append(poser(P["Grille"], (-14.0, 0, 5.2)))
    fouillis.append(poser(P["Grille"], (6.0, 0, 23.0)))
    fouillis.append(poser(P["Boitier"], (-6.9, 0, 2.6)))
    fouillis.append(poser(P["Boitier"], (16.8, 0, 2.4)))
    fouillis.append(poser(P["Parabole"], (-10.0, 0.2, 25.5)))
    fouillis.append(poser(P["Parabole"], (9.0, 0.2, 25.5), 25))
    fouillis.append(poser(P["Enseigne_Ramen"], (-14.0, 0, 8.9)))
    fouillis.append(poser(P["Enseigne_Zen"], (10.0, 0, 20.9)))
    fouillis.append(poser(P["Enseigne_Kairo"], (18.25, -1.0, 14.9)))
    fouillis.append(poser(P["Affiche_Soma"], (-17.0, 0, 2.3), 0))
    fouillis.append(poser(P["Affiche_Neuro"], (-6.6, -0.05, 2.0), 0))
    fouillis.append(poser(P["Affiche_Zen"], (6.9, 0, 2.2), 0))
    for k, (z, sag) in enumerate(((11.9, 0.9), (17.9, 0.7), (5.7, 0.5))):
        coll.objects.link(cables(f"CablesG_{k}", ((-66.0, 0, z), (-30.0, 0, z)), sag))
        c = cables(f"Cables_{k}", ((-18.0, 0, z), (18.0, 0, z)), sag)
        coll.objects.link(c)
        fouillis.append(c)
    c = cables("Cables_rue", ((-6.0, -0.4, 11.0), (-2.0, -14.0, 9.0)), 1.2, 2)  # câbles qui traversent la rue
    coll.objects.link(c)
    fouillis.append(c)

    # comptes de triangles
    tri_kit = {k: triangles(o) for k, o in P.items()}
    tri_v5 = sum(triangles(o) for o in v5)
    tri_f = sum(triangles(o) for o in fouillis)
    print("TRIS pièces", tri_kit)
    print("TRIS immeuble sans fouillis", tri_v5, "fouillis", tri_f, "total", tri_v5 + tri_f)

    # sol mouillé, néons proches (rose et cyan) devant chaque immeuble, ambiance nuit
    bpy.ops.mesh.primitive_plane_add(size=300, location=(0, -40, 0))
    sol = bpy.context.object
    ms = bpy.data.materials.new("SolMouille")
    ms.use_nodes = True
    bs = next(n for n in ms.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bs.inputs["Base Color"].default_value = (0.01, 0.01, 0.013, 1)
    bs.inputs["Roughness"].default_value = 0.12
    sol.data.materials.append(ms)
    neon_r = mat_simple("NeonRose", (0, 0, 0), 0.3, 0, (1.0, 0.31, 0.85), force=25.0)
    neon_c = mat_simple("NeonCyan", (0, 0, 0), 0.3, 0, (0.36, 0.88, 1.0), force=25.0)

    def lampe(nom, kind, loc, energie, couleur, taille=1.0, rot=(0, 0, 0)):
        d = bpy.data.lights.new(nom, kind)
        d.energy = energie
        d.color = couleur
        if kind == "AREA":
            d.size = taille
        else:
            d.shadow_soft_size = taille
        ob = bpy.data.objects.new(nom, d)
        ob.location = loc
        ob.rotation_euler = rot
        coll.objects.link(ob)

    for dx in (-48.0, 0.0):
        lampe("Ciel", "AREA", (dx, -40, 40), 5000, (0.4, 0.45, 1.0), 40, (0.9, 0, 0))
        # tube rose horizontal au-dessus du rez-de-chaussée, tube cyan vertical sur la droite
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.08, depth=7, location=(dx - 9, -1.6, 6.3), rotation=(0, math.pi / 2, 0))
        bpy.context.object.data.materials.append(neon_r)
        lampe("Rose", "POINT", (dx - 9, -2.2, 6.3), 1500, (1.0, 0.31, 0.85), 0.5)
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.08, depth=6, location=(dx + 6.5, -1.8, 11.5))
        bpy.context.object.data.materials.append(neon_c)
        lampe("Cyan", "POINT", (dx + 6.5, -2.4, 11.5), 1200, (0.36, 0.88, 1.0), 0.5)
        lampe("Vitrine", "AREA", (dx, -2.5, 2.5), 500, (1.0, 0.75, 0.5), 8, (1.5708, 0, 0))
    w = sc.world or bpy.data.worlds.new("Monde")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.004, 0.002, 0.012, 1)

    cam_d = bpy.data.cameras.new("CamTemoin")
    cam = bpy.data.objects.new("CamTemoin", cam_d)
    coll.objects.link(cam)
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 96
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    sc.view_settings.look = "AgX - Medium High Contrast" if "AgX - Medium High Contrast" in [i.identifier for i in bpy.types.ColorManagedViewSettings.bl_rna.properties["look"].enum_items] else sc.view_settings.look
    os.makedirs(RENDUS, exist_ok=True)
    vues = {
        "loin": (((-24, -95, 14), (-24, 0, 13)), 35),
        "pres": (((-2, -15, 8), (-2, 0, 9)), 28),
        "rasant": (((12, -9, 3), (-6, 0, 10)), 24),
        "pres_avant": (((-50, -15, 8), (-50, 0, 9)), 28),
    }
    choix = [a for a in sys.argv if a in vues]  # « -- rendre pres rasant » : seulement ces vues (toutes par défaut)
    for nom, ((pos, cible), lens) in vues.items():
        if choix and nom not in choix:
            continue
        cam_d.lens = lens
        cam.location = pos
        cam.rotation_euler = (mathutils.Vector(cible) - mathutils.Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(RENDUS, f"murs_{RENDU}_{nom}.png")
        bpy.ops.render.render(write_still=True)
        print("RENDU", sc.render.filepath)


# ---------------------------------------------------------------- export du fouillis vers Roblox
EXPORT = os.path.join(RACINE, "Riftborn-uploads", "nexus", "facade")
A_EXPORTER = ("Tuyau", "Clim", "Grille", "Boitier", "Parabole")  # enseignes et affiches : Parts + images dans Roblox
ROBLOX = {  # matière Blender -> (Material Roblox, couleur sRGB)
    "F_Metal": ("Metal", "2A2E36"), "F_Rouille": ("CorrodedMetal", "5A3420"), "F_Plastique": ("SmoothPlastic", "5E5E5A"),
    "F_Fond": ("SmoothPlastic", "1A1A1E"), "F_Cable": ("SmoothPlastic", "101012"), "F_Blanc": ("SmoothPlastic", "9A9A96"),
    "F_Voyant": ("Neon", "5CE1FF"),
}


def exporter():
    """Une pièce = un objet par matière (Roblox : un MeshPart par matière). Les pièces sont posées côte à côte
    (décalage noté dans le json et retiré des centres) : centre = position par rapport à l'origine de la pièce."""
    import json
    P = kit()
    objets, pieces = [], {}
    sc = bpy.context.scene
    for i, nom in enumerate(A_EXPORTER):
        src = P[nom]
        dec = i * 4.0
        for k, mt in enumerate(src.data.materials):
            bm = bmesh.new()
            bm.from_mesh(src.data)
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index != k], context="FACES")
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
            if not bm.faces:
                bm.free()
                continue
            for f in bm.faces:
                f.material_index = 0
            me = bpy.data.meshes.new(f"{nom}_{mt.name[2:]}")
            bm.to_mesh(me)
            bm.free()
            me.materials.append(mt)
            o = bpy.data.objects.new(me.name, me)
            o.location = (dec, 0, 0)
            sc.collection.objects.link(o)
            objets.append(o)
            bb = [o.matrix_world @ mathutils.Vector(c) for c in o.bound_box]
            lo = [min(v[j] for v in bb) for j in range(3)]
            hi = [max(v[j] for v in bb) for j in range(3)]
            c = [(lo[j] + hi[j]) / 2 for j in range(3)]
            c[0] -= dec
            mat, couleur = ROBLOX[mt.name]
            pieces[o.name] = {"piece": nom, "centre": c, "taille": [hi[j] - lo[j] for j in range(3)],
                              "triangles": sum(len(p.vertices) - 2 for p in me.polygons), "material": mat, "couleur": couleur}
    bpy.ops.object.select_all(action="DESELECT")
    for o in objets:
        o.select_set(True)
    os.makedirs(EXPORT, exist_ok=True)
    chemin = os.path.join(EXPORT, "facade_fouillis.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, mesh_smooth_type="FACE", axis_forward="-Z", axis_up="Y")
    with open(os.path.join(EXPORT, "facade_fouillis.json"), "w", encoding="utf-8") as f:
        json.dump(pieces, f, indent=1)
    print("EXPORT", chemin, os.path.getsize(chemin), sum(p["triangles"] for p in pieces.values()), "triangles")


if "--" in sys.argv:
    arg = sys.argv[sys.argv.index("--") + 1:]
    if "cuire" in arg:
        cuire()
    if "rendre" in arg:
        rendre()
    if "exporter" in arg:
        exporter()
