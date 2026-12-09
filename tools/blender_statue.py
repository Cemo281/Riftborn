# Centre de la place du Nexus : vieille fontaine à sec et statue brisée du fondateur de la ville basse (2026-12-09,
# choix du développeur : remplace le cristal lumineux et ses anneaux, « trop lumineux, pas très beau »).
# A lancer dans Blender (fichier Riftborn-modeles\nexus\fontaine\fontaine.blend, copie du rig R6) :
#   exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn-nexus-blender\tools\blender_statue.py", encoding="utf-8").read())
#   res = construire_statue(); cuire(res); exporter_statue(res)
#
# La statue est le corps R6 du rig du projet (pièces « MBlocky »), posé avec les contrôles du rig puis figé en pierre :
# bras droit levé vers le ciel, rouleau de plans dans la main gauche, long manteau. La tête est tombée dans le bassin.
# Un petit éclat de faille violet sort d'une fente du socle (seule lumière propre : discrète).
# Repère : origine = centre de la place au sol, Blender Z = hauteur, statue tournée vers +Y (Roblox +Z : le sud, l'arrivée).
#
# Objets exportés (un MeshPart chacun) :
#   Fontaine_Pierre  bassin, margelle, socle, becs, blocs tombés (texture cuite)
#   Statue           corps, manteau, rouleau, socle des pieds, tête tombée (texture cuite)
#   Faille_Eclat     éclat violet du socle (Neon)
import bpy, bmesh, math, random
from mathutils import Vector, Matrix

exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn-nexus-blender\tools\blender_fontaine.py", encoding="utf-8").read())
exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn\tools\blender_r6.py", encoding="utf-8").read())
COLL = "Fontaine"
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\statue"
TEXTURES = ("Fontaine_Pierre", "Statue")
ECHELLE = 2.8  # corps R6 de 5 de haut -> statue de 14
Z_SOCLE = 5.2  # dessus du chapiteau du socle
PIECES_CORPS = ("Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg")


def _trouver(lc, nom):
    if lc.name == nom:
        return lc
    for c in lc.children:
        r = _trouver(c, nom)
        if r:
            return r


def poser_rig():
    """Pose du fondateur avec les contrôles du rig : bras droit levé vers le ciel (un peu en avant et en dehors),
    bras gauche le long du corps, un peu en avant (il tient le rouleau)."""
    prim, interne = armatures()
    for nom in ("BodyTypes", "Masculine", "MBlocky"):
        l = _trouver(bpy.context.view_layer.layer_collection, nom)
        if l:
            l.exclude = False
            l.hide_viewport = False
    for nom, rot in (("RightUpperArm", (155, 0, -14)), ("LeftUpperArm", (28, 0, 6))):
        b = prim.pose.bones[nom]
        b.rotation_mode = "XYZ"
        b.rotation_euler = tuple(math.radians(a) for a in rot)
    bpy.context.view_layer.update()


def copie_monde(src, nom, mat, transfo):
    """Copie figée d'une pièce du rig (maillage évalué, en coordonnées monde), puis transfo (échelle, position)."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = src.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev)
    me.transform(src.matrix_world)
    me.transform(transfo)
    me.materials.clear()
    me.materials.append(mat)
    o = bpy.data.objects.new(nom, me)
    collection().objects.link(o)
    return o


def manteau(nom, mat):
    """Long manteau : tronc de pyramide des épaules aux genoux (le haut est un peu plus étroit), fendu derrière."""
    bm = bmesh.new()
    s = ECHELLE
    haut = [(-1.08, -0.56), (1.08, -0.56), (1.08, 0.56), (-1.08, 0.56)]
    bas = [(-1.35, -0.72), (1.35, -0.72), (1.35, 0.82), (-1.35, 0.82)]
    zh, zb = Z_SOCLE + 3.95 * s, Z_SOCLE + 0.75 * s
    vh = [bm.verts.new((x * s, y * s, zh)) for x, y in haut]
    vb = [bm.verts.new((x * s, y * s, zb)) for x, y in bas]
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((vb[i], vb[j], vh[j], vh[i]))
    bm.faces.new(list(reversed(vb)))
    bm.faces.new(vh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return objet(nom, bm, mat)


def construire_statue(graine=11):
    rnd = random.Random(graine)
    # anciens objets d'export du même nom (sinon les nouveaux prennent un suffixe .001)
    for o in list(bpy.data.objects):
        if o.name.split(".")[0] in ("Fontaine_Pierre", "Fontaine_Faille", "Cristal_Coeur", "Cristal_Eclats", "Statue", "Faille_Eclat") or o.name.startswith("Anneau"):
            bpy.data.objects.remove(o, do_unlink=True)
    # la fontaine (bassin, socle, becs...) sans le cristal, les anneaux, les pieds de l'ancienne statue ni les fissures
    construire_fontaine()
    for o in list(bpy.data.collections[COLL].objects):
        if o.name.startswith(("Coeur", "Eclat_", "Anneau", "Attache", "Pied_", "Jambe_", "FissSocle")):
            bpy.data.objects.remove(o, do_unlink=True)
    pierre = [o for o in bpy.data.collections[COLL].objects]
    statue = []
    M = {"statue": matiere("Sta_Pierre", "9AA79A", "5C6A62", echelle=2.0),
         "socle": matiere("Sta_Socle", "8E887E", "5F5A53", echelle=2.0),
         "faille": neon("Sta_Faille", "C04BFF", 5.0)}
    poser_rig()
    s = ECHELLE
    transfo = Matrix.Translation((0, 0, Z_SOCLE + 0.5)) @ Matrix.Scale(s, 4)
    for p in PIECES_CORPS:
        statue.append(copie_monde(bpy.data.objects[p + "_MBlocky"], "Sta_" + p, M["statue"], transfo))
    statue.append(manteau("Sta_Manteau", M["statue"]))
    # col cassé net : moignon ébréché sur le haut du torse
    z_epaules = Z_SOCLE + 0.5 + 4 * s
    statue.append(boite("Sta_Cou", -0.55 * s, 0.55 * s, -0.4 * s, 0.4 * s, z_epaules, z_epaules + 0.35 * s, M["statue"], 0, None, (0.35 * s, 0.4 * s, 0.25 * s)))
    # rouleau de plans dans la main gauche (bout du bras gauche)
    bras_g = bpy.data.objects["Sta_Left Arm"]
    pts = [bras_g.matrix_world @ v.co for v in bras_g.data.vertices]
    bas = min(pts, key=lambda v: v.z)
    main = Vector((sum(v.x for v in pts) / len(pts), sum(v.y for v in pts) / len(pts), bas.z + 0.3 * s))
    statue.append(tube("Sta_Rouleau", main + Vector((0, -0.9 * s, 0.15 * s)), main + Vector((0, 0.9 * s, -0.15 * s)), 0.32 * s, M["statue"], 8))
    # dalle sous les pieds, posée sur le chapiteau
    statue.append(colonne("Sta_Dalle", 8, 3.25, Z_SOCLE, Z_SOCLE + 0.5, M["socle"], math.pi / 8))
    # la tête est tombée dans le bassin à sec, sur le côté, face contre le fond
    tete = copie_monde(bpy.data.objects["Head_MBlocky"], "Sta_Tete", M["statue"], Matrix.Identity(4))
    me = tete.data
    c = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
    me.transform(Matrix.Translation(-c))
    me.transform(Matrix.Scale(s, 4))
    tete.location = (4.6, 3.4, 0.35 + 0.6 * s * 0.85)
    tete.rotation_euler = (math.radians(-62), math.radians(18), math.radians(35))
    statue.append(tete)
    # éclats de pierre tombés avec la tête
    for k in range(3):
        b = boite(f"Sta_Debris{k}", -0.35, 0.35, -0.3, 0.3, -0.25, 0.25, M["statue"], 0, (rnd.uniform(0, 3), rnd.uniform(0, 3), rnd.uniform(0, 3)))
        b.location = (4.6 + rnd.uniform(-1.6, 1.6), 3.4 + rnd.uniform(-1.6, 1.6), 0.55)
        statue.append(b)
    # un seul éclat de faille, sorti d'une fente du socle, côté ouest
    r_face = 2.9 * math.cos(math.pi / 8)
    ec = eclat("Sta_Eclat", 2.6, 0.4, 0.7, M["faille"], rnd)
    ec.location = (-r_face - 0.15, 0.6, 2.4)
    ec.rotation_euler = (0.2, math.radians(-58), 0.3)
    bpy.context.view_layer.update()
    return fusionner({"Fontaine_Pierre": pierre, "Statue": statue, "Faille_Eclat": [ec]})


def exporter_statue(res):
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
    chemin = os.path.join(DOSSIER_EXPORT, "statue.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, use_mesh_modifiers=True, mesh_smooth_type="FACE",
                             path_mode="COPY", embed_textures=True, axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, "statue.json"), "w", encoding="utf-8") as f:
        json.dump(centres, f, indent=1)
    print(chemin, os.path.getsize(chemin))
    return centres
