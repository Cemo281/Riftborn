# Supports de panneaux publicitaires du Nexus (cadres, caissons, fixations, structures de toit), modélisés dans Blender.
# A lancer dans Blender (fichier Riftborn-modeles\nexus\pubs\pubs.blend, copie du rig R6) :
#   exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn-nexus-blender\tools\blender_pubs.py", encoding="utf-8").read())
#   res = construire_pubs(); cuire(res); exporter_pubs(res)
#
# L'écran lui-même n'est pas modélisé : c'est une Part Roblox (SurfaceGui de la pub) posée dans l'ouverture du cadre.
# Repère de chaque modèle : ouverture de l'écran centrée en x, plan de l'écran en y = 0, face avant vers −Y.
# 1 unité = 1 stud. Peu de triangles (jeu Roblox) : des boîtes sans biseau, l'usure est cuite dans la texture.
#
# Modèles (ECRANS donne la taille de l'ouverture ; le point de pose est dans pubs.json) :
#   Pub_Facade1   écran 8 × 4,4, un étage ; caisson et 4 bras qui vont au mur (y = 1, devant le mur du kit)
#   Pub_Facade2   écran 8 × 10,2, deux étages ; idem
#   Pub_Banniere  écran 3,6 × 15, trois étages ; idem
#   Pub_Toit      écran 16 × 9 sur une structure en treillis posée sur le toit (pied en z = 0), passerelle,
#                 garde-corps et 3 bras de projecteurs ; Pub_Toit_Lampes = têtes des projecteurs (Neon)
#   Pub_Geant     écran 14 × 24, caisson épais fixé à une tour (y = 1,4 : face de la tour)
import bpy, bmesh, math, random
from mathutils import Vector, Matrix

exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn-nexus-blender\tools\blender_escalier.py", encoding="utf-8").read())
exec(open(r"C:\Users\alice\Documents\Roblox\Riftborn-nexus-blender\tools\blender_fontaine.py", encoding="utf-8").read())
COLL = "Pubs"
DOSSIER_EXPORT = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\nexus\pubs"
TEXTURES = ("Pub_Facade1", "Pub_Facade2", "Pub_Banniere", "Pub_Toit", "Pub_Geant")
ECRANS = {
    "Pub_Facade1": (8.0, 4.4),
    "Pub_Facade2": (8.0, 10.2),
    "Pub_Banniere": (3.6, 15.0),
    "Pub_Toit": (16.0, 9.0),
    "Pub_Geant": (14.0, 24.0),
}
Z_ECRAN_TOIT = 9.0  # centre de l'écran du toit au-dessus du pied
MUR = {}  # distance du plan de l'écran au mur (ou à la face de la tour) que touchent les bras, par modèle
DECALE = {"Pub_Facade1": 0, "Pub_Facade2": 40, "Pub_Banniere": 80, "Pub_Toit": 120, "Pub_Geant": 170}  # rangés côte à côte


def mats_pubs():
    return {
        "metal": matiere("Pub_Metal", "5A606C", "2A2E36", echelle=4.0, rugo=0.5),
        "caisson": matiere("Pub_Caisson", "3A3D46", "1C1E24", echelle=2.5, rugo=0.6),
        "rouille": matiere("Pub_Rouille", "6E5444", "3E302A", echelle=6.0, rugo=0.7),
        "lampe": neon("Pub_Lampe", "FFE2B0", 5.0),
    }


def cadre(nom, W, H, M, liste, ox, oz, prof_caisson=0.45, bord=0.32):
    """Cadre autour de l'ouverture W × H (centre (ox, oz), plan y = 0) et caisson derrière."""
    x0, x1, z0, z1 = ox - W / 2, ox + W / 2, oz - H / 2, oz + H / 2
    b = bord
    liste.append(boite(nom + "_CadreH", x0 - b, x1 + b, -0.22, 0.3, z1, z1 + b, M["metal"], 0))
    liste.append(boite(nom + "_CadreB", x0 - b, x1 + b, -0.22, 0.3, z0 - b, z0, M["metal"], 0))
    liste.append(boite(nom + "_CadreG", x0 - b, x0, -0.22, 0.3, z0, z1, M["metal"], 0))
    liste.append(boite(nom + "_CadreD", x1, x1 + b, -0.22, 0.3, z0, z1, M["metal"], 0))
    liste.append(boite(nom + "_Caisson", x0 - b + 0.05, x1 + b - 0.05, 0.3, 0.3 + prof_caisson, z0 - b + 0.05, z1 + b - 0.05, M["caisson"], 0))
    # visière au-dessus de l'écran
    liste.append(boite(nom + "_Visiere", x0 - b - 0.1, x1 + b + 0.1, -0.55, 0.3, z1 + b, z1 + b + 0.16, M["metal"], 0))
    return 0.3 + prof_caisson


def bras_mur(nom, W, H, M, liste, ox, oz, y0, y_mur, rnd):
    """4 bras du caisson au mur, et une gaine électrique rouillée qui descend vers le mur."""
    for sx in (-1, 1):
        for sz in (-1, 1):
            x = ox + sx * W * 0.32
            z = oz + sz * H * 0.32
            liste.append(boite(f"{nom}_Bras{sx}{sz}", x - 0.14, x + 0.14, y0, y_mur, z - 0.14, z + 0.14, M["metal"], 0))
            liste.append(boite(f"{nom}_Platine{sx}{sz}", x - 0.35, x + 0.35, y_mur - 0.08, y_mur, z - 0.35, z + 0.35, M["rouille"], 0))
    xg = ox + W / 2 * rnd.choice((-0.7, 0.7))
    liste.append(tube(f"{nom}_Gaine", (xg, y0 - 0.1, oz - H / 2 - 0.3), (xg, y_mur - 0.1, oz - H / 2 - 1.2), 0.1, M["rouille"], 4))


def treillis(nom, x, y0, y1, z0, z1, M, liste):
    """Pylône en treillis : 4 montants et des diagonales en croix, section carrée."""
    e = 0.14
    for (yy) in (y0, y1):
        for xx in (x - 0.5, x + 0.5):
            liste.append(boite(f"{nom}_Montant{xx:.1f}{yy:.1f}", xx - e, xx + e, yy - e, yy + e, z0, z1, M["metal"], 0))
    n = max(2, int((z1 - z0) / 2.2))
    pas = (z1 - z0) / n
    for k in range(n):
        za, zb = z0 + k * pas, z0 + (k + 1) * pas
        # croix sur les faces avant et arrière, entretoise horizontale
        for yy in (y0, y1):
            liste.append(tube(f"{nom}_Diag{k}{yy:.1f}", (x - 0.5, yy, za), (x + 0.5, yy, zb), 0.06, M["metal"], 4))
        liste.append(tube(f"{nom}_DiagC{k}", (x - 0.5, y0, zb), (x - 0.5, y1, za), 0.06, M["metal"], 4))
        liste.append(tube(f"{nom}_DiagD{k}", (x + 0.5, y1, zb), (x + 0.5, y0, za), 0.06, M["metal"], 4))
        liste.append(boite(f"{nom}_Entre{k}", x - 0.5, x + 0.5, y0 - 0.06, y1 + 0.06, zb - 0.06, zb + 0.06, M["metal"], 0))


def construire_pubs(graine=3):
    rnd = random.Random(graine)
    vider()
    M = mats_pubs()
    groupes = {n: [] for n in ECRANS}
    groupes["Pub_Toit_Lampes"] = []
    # façades : écran en y = 0, bras jusqu'au mur en y = 1 (la face avant des murs du kit)
    for nom in ("Pub_Facade1", "Pub_Facade2", "Pub_Banniere"):
        W, H = ECRANS[nom]
        ox = DECALE[nom]
        L = groupes[nom]
        y0 = cadre(nom, W, H, M, L, ox, 0)
        MUR[nom] = y0 + 0.3
        bras_mur(nom, W, H, M, L, ox, 0, y0, MUR[nom], rnd)
    # toit : écran 16 × 9, centre à Z_ECRAN_TOIT, deux pylônes derrière, passerelle devant le bas de l'écran
    nom = "Pub_Toit"
    W, H = ECRANS[nom]
    ox = DECALE[nom]
    L = groupes[nom]
    y0 = cadre(nom, W, H, M, L, ox, Z_ECRAN_TOIT, prof_caisson=0.5)
    zb = Z_ECRAN_TOIT - H / 2 - 0.32
    for sx in (-1, 1):
        treillis(f"{nom}_Pylone{sx}", ox + sx * 5.0, y0 + 0.3, y0 + 2.2, 0, Z_ECRAN_TOIT + H / 2, M, L)
        # semelle posée sur le toit
        L.append(boite(f"{nom}_Semelle{sx}", ox + sx * 5.0 - 0.9, ox + sx * 5.0 + 0.9, y0, y0 + 2.5, 0, 0.25, M["rouille"], 0))
    # poutres qui tiennent le caisson aux pylônes
    for z in (zb + 0.6, Z_ECRAN_TOIT + H / 2 - 0.6):
        L.append(boite(f"{nom}_Poutre{z:.1f}", ox - W / 2 + 0.6, ox + W / 2 - 0.6, y0, y0 + 0.4, z - 0.2, z + 0.2, M["metal"], 0))
    # passerelle de service (caillebotis), garde-corps, consoles sous la passerelle
    zp = zb - 0.9
    L.append(boite(f"{nom}_Passerelle", ox - W / 2, ox + W / 2, -1.5, y0, zp - 0.12, zp, M["metal"], 0))
    L.append(boite(f"{nom}_Lisse", ox - W / 2, ox + W / 2, -1.5, -1.38, zp + 1.0, zp + 1.1, M["metal"], 0))
    for k in range(7):
        x = ox - W / 2 + k * W / 6
        L.append(boite(f"{nom}_Poteau{k}", x - 0.06, x + 0.06, -1.5, -1.38, zp, zp + 1.1, M["metal"], 0))
    # consoles sous la passerelle, qui reprennent sur les pylônes
    for sx in (-1, 1):
        for dx in (-0.5, 0.5):
            x = ox + sx * 5.0 + dx
            L.append(tube(f"{nom}_Console{sx}{dx}", (x, -1.4, zp - 0.12), (x, y0 + 0.3, zp - 1.8), 0.07, M["metal"], 4))
    # 3 bras de projecteurs qui éclairent l'écran par le bas
    for k, x in enumerate((ox - W / 3, ox, ox + W / 3)):
        L.append(tube(f"{nom}_BrasProj{k}", (x, -1.4, zp + 0.05), (x, -2.6, zp + 0.9), 0.07, M["metal"], 4))
        L.append(boite(f"{nom}_Proj{k}", x - 0.35, x + 0.35, -2.95, -2.35, zp + 0.75, zp + 1.25, M["caisson"], 0, (0.6, 0, 0)))
        lampe = boite(f"{nom}_Lampe{k}", x - 0.28, x + 0.28, -2.38, -2.3, zp + 0.8, zp + 1.2, M["lampe"], 0, (0.6, 0, 0))
        groupes["Pub_Toit_Lampes"].append(lampe)
    # écran géant des tours : caisson épais, consoles vers la face de la tour (y = y0 + 1)
    nom = "Pub_Geant"
    W, H = ECRANS[nom]
    ox = DECALE[nom]
    L = groupes[nom]
    y0 = cadre(nom, W, H, M, L, ox, 0, prof_caisson=0.8, bord=0.6)
    for k in range(4):
        z = -H / 2 + (k + 0.5) * H / 4
        for sx in (-1, 1):
            x = ox + sx * W * 0.35
            L.append(boite(f"{nom}_Console{k}{sx}", x - 0.3, x + 0.3, y0, y0 + 1.0, z - 0.3, z + 0.3, M["metal"], 0))
    MUR[nom] = y0 + 1.0
    return fusionner(groupes)


def exporter_pubs(res):
    """Export FBX unique ; json : centre de la boîte de chaque pièce, relatif au point de pose de son modèle
    (ouverture de l'écran pour les façades et le géant, pied au milieu pour le toit), et taille."""
    import os, json
    pieces = {}
    for nom, o in res.items():
        modele = "Pub_Toit" if nom.startswith("Pub_Toit") else nom
        bb = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo = [min(v[i] for v in bb) for i in range(3)]
        hi = [max(v[i] for v in bb) for i in range(3)]
        c = [(lo[i] + hi[i]) / 2 for i in range(3)]
        c[0] -= DECALE[modele]
        pieces[nom] = {"modele": modele, "centre": c, "taille": [hi[i] - lo[i] for i in range(3)],
                       "triangles": sum(len(p.vertices) - 2 for p in o.data.polygons)}
    bpy.ops.object.select_all(action="DESELECT")
    for o in res.values():
        o.select_set(True)
    os.makedirs(DOSSIER_EXPORT, exist_ok=True)
    chemin = os.path.join(DOSSIER_EXPORT, "pubs.fbx")
    bpy.ops.export_scene.fbx(filepath=chemin, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             object_types={"MESH"}, use_mesh_modifiers=True, mesh_smooth_type="FACE",
                             path_mode="COPY", embed_textures=True, axis_forward="-Z", axis_up="Y")
    with open(os.path.join(DOSSIER_EXPORT, "pubs.json"), "w", encoding="utf-8") as f:
        json.dump({"pieces": pieces, "ecrans": ECRANS, "mur": MUR, "z_ecran_toit": Z_ECRAN_TOIT}, f, indent=1)
    print(chemin, os.path.getsize(chemin))
    return pieces
