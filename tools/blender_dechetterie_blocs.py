# Déchetterie du Nexus (casse KUZU YARD) : maquette en blocs pour juger la composition de nuit (T2c.14, étape 1).
# Rien n'est exporté : c'est un rendu d'ensemble avant le détail (docs/NEXUS.md § 5.5).
#
# En arrière-plan, sans fichier :
#   blender.exe -b --factory-startup --python tools\blender_dechetterie_blocs.py -- v1
#
# Coordonnées écrites dans le repère Roblox relatif au centre C du Nexus (x est, y haut, z sud), comme
# tools/map/nexus.luau. Blender = (x, -z, y) (sans miroir). La cour couvre x 58..122, z 58..112 ; le
# Comptoir (repère fixe) est en (66, 1.7, 64), tourné vers la place (nord-ouest).
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Euler

DOSSIER_RENDUS = r"C:\Users\alice\Documents\Roblox\Riftborn-references\visuels\dechetterie\rendus"
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SUFFIXE = ARGS[0] if ARGS else "v1"
RAPIDE = "rapide" in ARGS  # une vue, petite, pour régler
BRUME = 0.004 if "brume" in ARGS else 0.0  # le volume du monde noircit le ciel et coupe l ambiance dans EEVEE
rng = random.Random(14)

COUL = {
    "beton": "3A3A36", "asphalte": "1C1D23", "dallage": "2A2C34", "metal": "3B4252", "metalUse": "565E70",
    "rouille": "6E4A34", "tole": "5A4A3E", "sarcelle": "2F5552", "orangeP": "7A4A2A", "jaune": "C8A020",
    "immeuble": "2E3038", "verre": "1E2A30",
    "vert": "9BFF3A", "mercure": "B4FF8C", "rose": "FF4FD8", "cyan": "5CE1FF", "faille": "8A3FFF",
    "ambre": "E8A05A", "fenetre": "B8C8FF",
}


def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92 for v in c) + (1.0,)


_mats = {}


def mat(nom, emission=0.0, alpha=1.0, rough=0.8, metal=0.3):
    cle = (nom, emission, alpha, rough)
    if cle in _mats:
        return _mats[cle]
    m = bpy.data.materials.new(f"{nom}_{emission}_{alpha}")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    if emission > 0:
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = lin(COUL[nom])
        em.inputs["Strength"].default_value = emission
        nt.links.new(em.outputs[0], out.inputs["Surface"])
    else:
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        b.inputs["Base Color"].default_value = lin(COUL[nom])
        b.inputs["Roughness"].default_value = rough
        b.inputs["Metallic"].default_value = metal
        if alpha < 1:
            b.inputs["Alpha"].default_value = alpha
            try:
                m.surface_render_method = "BLENDED"
            except Exception:
                pass
        nt.links.new(b.outputs[0], out.inputs["Surface"])
    _mats[cle] = m
    return m


def R(x, y, z):
    return Vector((x, -z, y))


def boite(pos, taille, couleur, emission=0.0, yaw=0.0, rot=(0, 0, 0), alpha=1.0, rough=0.8):
    """pos = centre (repère Roblox), taille = (x, y, z) Roblox, yaw en degrés autour de l'axe vertical."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=R(*pos))
    o = bpy.context.active_object
    o.scale = (taille[0], taille[2], taille[1])
    o.rotation_euler = Euler((math.radians(rot[0]), math.radians(rot[2]), math.radians(yaw + rot[1])), "XYZ")
    o.data.materials.append(mat(couleur, emission, alpha, rough))
    return o


def cylindre(pos, rayon, hauteur, couleur, emission=0.0, axe="Y", yaw=0.0, faces=8, rot=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=faces, radius=rayon, depth=hauteur, location=R(*pos))
    o = bpy.context.active_object
    if rot is not None:
        o.rotation_euler = Euler(rot, "XYZ")
    elif axe == "X":
        o.rotation_euler = Euler((0, math.radians(90), math.radians(yaw)), "XYZ")
    elif axe == "Z":
        o.rotation_euler = Euler((math.radians(90), 0, math.radians(yaw + 180)), "XYZ")  # face avant vers la place
    o.data.materials.append(mat(couleur, emission))
    return o


def cone(pos, rayon, hauteur, couleur, faces=7, ecrase=(1, 1)):
    bpy.ops.mesh.primitive_cone_add(vertices=faces, radius1=rayon, radius2=rayon * 0.15, depth=hauteur,
                                    location=R(pos[0], pos[1] + hauteur / 2, pos[2]))
    o = bpy.context.active_object
    o.scale = (ecrase[0], ecrase[1], 1)
    o.rotation_euler = (0, 0, rng.uniform(0, 6))
    o.data.materials.append(mat(couleur))
    return o


def lampe(nom, typ, pos, couleur, energie, cible=None, taille=4, angle=70):
    ld = bpy.data.lights.new(nom, typ)
    ld.energy = energie
    ld.color = lin(COUL[couleur])[:3]
    if typ == "AREA":
        ld.size = taille
    if typ == "SPOT":
        ld.spot_size = math.radians(angle)
        ld.spot_blend = 0.6
    o = bpy.data.objects.new(nom, ld)
    o.location = R(*pos)
    if cible is not None:
        o.rotation_euler = (R(*cible) - R(*pos)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)
    return o


def texte(chaine, pos, taille, couleur, emission, yaw, vertical=False, police=None):
    cu = bpy.data.curves.new("T", "FONT")
    cu.body = chaine
    cu.size = taille
    cu.extrude = 0.12
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    if police:
        try:
            cu.font = bpy.data.fonts.load(police)
        except Exception as e:
            print("police", e)
    o = bpy.data.objects.new("T", cu)
    bpy.context.scene.collection.objects.link(o)
    o.location = R(*pos)
    # texte à plat dans le plan XY de Blender : on le dresse, face vers -Y local, puis on le tourne
    o.rotation_euler = Euler((math.radians(90), 0, math.radians(yaw + 180)), "XYZ")  # face avant vers la place
    o.data.materials.append(mat(couleur, emission))
    return o


# --- la ville autour (repères lus dans la place : immeubles de la section 8) ----------------------------------
IMMEUBLES = [  # centre x, z, taille x, hauteur, taille z
    (33, 67, 13, 31, 11), (33, 87, 14, 42, 13), (34, 102, 13, 45, 13), (33, 118, 14, 22, 13), (33, 136, 20, 78, 14),
    (52, 137, 14, 89, 12), (68, 137, 13, 44, 14), (84, 137, 25, 58, 18), (103, 136, 14, 45, 14), (119, 136, 12, 44, 13),
    (142, 48, 23, 45, 14), (134, 63, 13, 43, 21), (133, 83, 14, 54, 13), (135, 97, 13, 57, 21), (135, 120, 11, 31, 12),
    (135, 137, 14, 81, 14), (152, 101, 13, 101, 14), (154, 69, 21, 92, 18), (52, 152, 25, 107, 14), (85, 152, 14, 69, 12),
    (120, 154, 13, 74, 12), (152, 27, 20, 54, 20),
]


def ville():
    boite((80, -0.6, 70), (320, 1, 320), "dallage", rough=0.35)
    for (x, z, sx, h, sz) in IMMEUBLES:
        boite((x, h / 2, z), (sx, h, sz), "immeuble")
        # fenêtres allumées sur les faces nord et ouest (vers la cour et la place)
        for etage in range(1, int(h // 5)):
            for face in ("n", "w", "e"):
                if rng.random() < 0.55:
                    continue
                y = etage * 5 + 1.5
                coul = rng.choice(["fenetre", "fenetre", "fenetre", "rose", "cyan", "ambre"])
                if face == "n":
                    for k in range(int(sx // 4)):
                        if rng.random() < 0.6:
                            boite((x - sx / 2 + 2 + k * 4, y, z - sz / 2 - 0.05), (1.6, 2.2, 0.1), coul, 2.0)
                elif face == "w":
                    for k in range(int(sz // 4)):
                        if rng.random() < 0.6:
                            boite((x - sx / 2 - 0.05, y, z - sz / 2 + 2 + k * 4), (0.1, 2.2, 1.6), coul, 2.0)
                else:
                    for k in range(int(sz // 4)):
                        if rng.random() < 0.6:
                            boite((x + sx / 2 + 0.05, y, z - sz / 2 + 2 + k * 4), (0.1, 2.2, 1.6), coul, 2.0)
    # l'avenue sud-est qui arrive de la place (rues de la section 2)
    d = Vector((90, 85)).normalized()
    a, b = d * 44, d * 86
    m = (a + b) / 2
    boite((m.x, -0.05, m.y), (20, 0.1, (b - a).length), "asphalte", yaw=-math.degrees(math.atan2(d.x, d.y)), rough=0.3)
    # bord de la place
    cylindre((0, -0.05, 0), 45, 0.1, "dallage", faces=48)


# --- la casse ----------------------------------------------------------------------------------------------------
FACE_YAW = math.degrees(math.atan2(-0.718, -0.696))  # pour info : la face avant regarde la place (nord-ouest)


def le_long(a, b, pas, f):
    a, b = Vector(a), Vector(b)
    n = max(1, int((b - a).length // pas))
    for i in range(n):
        f(a.lerp(b, (i + 0.5) / n), (b - a).normalized(), (b - a).length / n)


def yaw_de(d):
    # yaw Roblox (degrés) qui aligne l'axe X local sur la direction d = (dx, dz)
    return math.degrees(math.atan2(-d.y, d.x))


def cloture():
    # sol de la cour : béton taché, flaques
    boite((90, 0.05, 85), (64, 0.1, 54), "beton", rough=0.6)
    for (x, z, r) in ((78, 74, 3.5), (100, 70, 2.5), (72, 96, 2.8), (104, 92, 2)):
        cylindre((x, 0.12, z), r, 0.02, "asphalte", faces=10).data.materials[0] = mat("asphalte", rough=0.05)
    # nord (z 58, côté boutique) : grillage sur poteaux, barbelés, quelques tôles rapiécées
    def grillage(p, d, L):
        boite((p.x, 3.5, p.y), (L, 7, 0.1), "metalUse", yaw=yaw_de(d), alpha=0.12)
        boite((p.x - d.x * L / 2, 3.8, p.y - d.y * L / 2), (0.5, 7.6, 0.5), "metal")
        boite((p.x, 7.4, p.y), (L, 0.6, 0.6), "metalUse", yaw=yaw_de(d), alpha=0.6)  # barbelés
    le_long((74, 58), (122, 58), 6, grillage)
    for x in (86, 104):
        boite((x, 2.5, 58.2), (5, 5, 0.15), "tole", yaw=rng.uniform(-4, 4), rot=(rng.uniform(-6, 6), 0, 0))

    # ouest, sud et est : tôles ondulées de couleurs passées, de travers
    def toles(p, d, L):
        h = rng.uniform(6, 8.5)
        boite((p.x, h / 2, p.y), (L + 0.3, h, 0.25), rng.choice(["tole", "rouille", "sarcelle", "tole", "orangeP"]),
              yaw=yaw_de(d), rot=(0, 0, rng.uniform(-3, 3)))
    le_long((58, 72), (58, 112), 4.5, toles)
    le_long((58, 112), (122, 112), 4.5, toles)
    le_long((122, 112), (122, 58), 4.5, toles)
    # conteneurs empilés contre le sud
    for (x, y, z, c) in ((70, 2.6, 108, "sarcelle"), (83, 2.6, 108, "orangeP"), (76, 7.8, 108.5, "rouille"), (118, 2.6, 100, "metalUse")):
        boite((x, y, z), (12, 5.2, 5.2) if x < 110 else (5.2, 5.2, 12), c, yaw=rng.uniform(-3, 3))

    # avant (pan coupé, face à l'avenue) : guérite de pesée au milieu, portail coulissant entrouvert côté nord-est
    a, b = Vector((58, 72)), Vector((74, 58))
    d = (b - a).normalized()
    n = Vector((-d.y, d.x))  # normale vers... on choisit celle qui pointe vers la place
    if n.dot(Vector((-1, -1))) < 0:
        n = -n
    yaw = yaw_de(d)
    centre = Vector((66, 64))
    # guérite : cabine de tôle sur socle, auvent, fenêtre de pesée éclairée en cyan, balance holographique
    g = centre - n * 3.2
    boite((g.x, 4, g.y), (10, 8, 5.5), "sarcelle", yaw=yaw)
    boite((g.x, 8.3, g.y), (12, 0.5, 7.5), "metalUse", yaw=yaw, rot=(4, 0, 0))  # toit
    f = centre - n * 0.4
    boite((f.x, 4.6, f.y), (6, 2.6, 0.1), "cyan", 1.5, yaw=yaw)  # fenêtre de pesée
    boite((centre.x, 1.6, centre.y), (10, 0.4, 2.4), "metal", yaw=yaw)  # tablette du comptoir
    p = centre + n * 0.2 - d * 2.5
    cylindre((p.x, 2.2, p.y), 1.4, 0.12, "cyan", 3.0, faces=16)  # plateau de la balance
    boite((p.x, 3.4, p.y), (2.2, 1.0, 0.05), "cyan", 2.0, yaw=yaw, alpha=0.5)  # écran holo
    lampe("Guerite", "POINT", (f.x + n.x * 2, 5, f.y + n.y * 2), "cyan", 600)
    # enseigne verticale ジャンク : caisson sur un mât à l'angle de la guérite
    k = centre - d * 6.5 - n * 1
    boite((k.x, 9, k.y), (0.5, 18, 0.5), "metal")
    boite((k.x, 12.5, k.y), (2.8, 11, 1.0), "metal", yaw=yaw)
    kana = texte("ジ\nャ\nン\nク", (k.x + n.x * 0.6, 12.5, k.y + n.y * 0.6), 2.4, "rose", 6, yaw, police=r"C:\Windows\Fonts\YuGothB.ttc")
    kana.data.space_line = 0.85
    lampe("Kana", "POINT", (k.x + n.x * 3, 12, k.y + n.y * 3), "rose", 400)
    # portique au-dessus de la guérite et du portail : KUZU YARD en tubes vert acide
    for s in (-8, 8):
        q = centre + d * s - n * 1
        boite((q.x, 8, q.y), (0.7, 16, 0.7), "metal")
    q = centre - n * 1 + d * 0
    boite((q.x, 15.2, q.y), (17, 0.5, 0.5), "metal", yaw=yaw)
    boite((q.x, 11.2, q.y), (17, 0.5, 0.5), "metal", yaw=yaw)
    texte("KUZU YARD", (q.x + n.x * 0.4, 13.2, q.y + n.y * 0.4), 3.4, "vert", 7, yaw, police=r"C:\Windows\Fonts\bahnschrift.ttf")
    lampe("Enseigne", "AREA", (q.x + n.x * 4, 12, q.y + n.y * 4), "vert", 1500, cible=(q.x + n.x * 30, 0, q.y + n.y * 30), taille=12)
    # portail coulissant côté nord-est, entrouvert, barré par une barrière rayée jaune et noir
    pg = centre + d * 5.5
    boite((pg.x, 3.5, pg.y), (6, 7, 0.15), "metalUse", yaw=yaw, alpha=0.4)
    pg2 = centre + d * 9.5 + n * 0.4
    boite((pg2.x, 3.5, pg2.y), (6, 7, 0.15), "metalUse", yaw=yaw, alpha=0.4)
    pb = centre + d * 5 + n * 1.5
    boite((pb.x, 1.2, pb.y), (6, 0.35, 0.35), "jaune", yaw=yaw)
    # pan coupé ouest : grillage
    le_long((58, 72), (centre - d * 5).to_tuple(), 5, grillage)


def tas():
    # tas de ferraille : cônes bas, débris en vrac, néons cassés qui clignotent (rose, cyan)
    for (x, z, r, h, n) in ((94, 86, 13, 15, 70), (80, 99, 8, 6.5, 30), (111, 77, 6, 5, 22)):
        cone((x, 0, z), r, h, "rouille", ecrase=(1, 0.8))
        cone((x + 2, 0, z - 1), r * 0.8, h * 0.8, "metal", ecrase=(0.9, 1))
        for _ in range(n):
            t = rng.random()
            rr = r * (1 - t) * 0.9
            ang = rng.uniform(0, 6.28)
            px, pz = x + math.cos(ang) * rr, z + math.sin(ang) * rr
            py = h * t * 0.9 + 0.5
            if rng.random() < 0.3:
                cylindre((px, py, pz), rng.uniform(0.3, 0.7), rng.uniform(2, 6), rng.choice(["metalUse", "rouille"]),
                         rot=(rng.uniform(0, 3), rng.uniform(0, 3), rng.uniform(0, 3)))
            else:
                boite((px, py, pz), (rng.uniform(1, 3.5), rng.uniform(0.3, 1.5), rng.uniform(1, 3.5)),
                      rng.choice(["metal", "metalUse", "rouille", "sarcelle", "tole"]),
                      rot=(rng.uniform(-40, 40), rng.uniform(0, 360), rng.uniform(-40, 40)))
        for _ in range(4):
            ang = rng.uniform(0, 6.28)
            rr = r * rng.uniform(0.2, 0.7)
            px, pz = x + math.cos(ang) * rr, z + math.sin(ang) * rr
            c = rng.choice(["rose", "cyan", "rose"])
            boite((px, h * (1 - rr / r) * 0.8 + 0.6, pz), (rng.uniform(1.5, 3), 0.25, 0.25), c, 8,
                  rot=(rng.uniform(-30, 30), rng.uniform(0, 360), rng.uniform(-30, 30)))
    # carcasse de voiture volante sur le grand tas (capot ouvert, réacteurs latéraux)
    boite((91, 12.2, 84), (8, 2.2, 4), "sarcelle", rot=(8, 30, -14))
    boite((90.5, 13.6, 84), (4, 1.4, 3.4), "verre", rot=(8, 30, -14))
    for s in (-1, 1):
        cylindre((91 + s * 1.2, 12.5, 84 + s * 2.6), 0.8, 2.6, "metal", axe="X", yaw=30)
    # carcasse de mécha de combat affalée contre la clôture est (débris de la faille)
    boite((116, 3.5, 96), (6, 7, 4.5), "metalUse", rot=(0, 0, 12))
    boite((115, 8, 95), (3, 2.4, 3), "metal", rot=(0, 20, 25))
    boite((114.2, 8.1, 93.4), (1.6, 0.35, 0.1), "cyan", 1.5, rot=(0, 20, 25))  # visière morte
    cylindre((111, 2, 93), 0.9, 8, "metal", rot=(0.3, 1.2, 0.6))
    # balles de ferraille compressée, empilées le long de la clôture ouest
    for i in range(5):
        for j in range(1 + (i % 3 != 2) + (i == 1)):
            boite((63, 1.6 + j * 3.2, 78 + i * 4), (3.2, 3.2, 3.2), rng.choice(["rouille", "sarcelle", "metalUse", "orangeP", "tole"]),
                  yaw=rng.uniform(-8, 8))


def machines():
    # broyeur (coin sud-est) : corps, trémie, trappe d'inspection ouverte vers l'allée, 2 rouleaux, fente violette
    bx, bz = 108, 101
    boite((bx, 4, bz), (12, 8, 9), "metal")
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=7, radius2=10.5, depth=5, location=R(bx, 10.5, bz))
    o = bpy.context.active_object
    o.rotation_euler = (0, 0, math.radians(45))
    o.data.materials.append(mat("metalUse"))
    boite((bx - 6.05, 4.5, bz), (0.1, 3, 7), "faille", 5)  # trappe ouverte côté ouest, lueur
    for s in (-1, 1):
        cylindre((bx - 5.2, 4.5, bz + s * 1.6), 1.3, 7, "metalUse", axe="Z", faces=8)
    for (y, h) in ((1, 1.2), (7, 0.6)):
        boite((bx, y, bz - 4.55), (12, h, 0.1), "jaune")  # rayures
    lampe("Faille", "POINT", (bx - 8, 4.5, bz), "faille", 900)
    boite((bx - 7, 1.5, bz + 3), (3, 3, 3), "metal")  # goulotte de sortie
    # tapis roulant : du pied du tas moyen jusqu'à la trémie, en montée
    a, b = Vector((84, 103)), Vector((102, 101))
    d = (b - a)
    L = d.length
    m = (a + b) / 2
    pente = math.degrees(math.atan2(9, L))
    boite((m.x, 6, m.y), (L + 2, 0.6, 3), "metal", yaw=yaw_de(d.normalized()), rot=(0, 0, pente))
    for t in (0.1, 0.5, 0.9):
        p = a.lerp(b, t)
        boite((p.x, (1.5 + 9 * t) / 2, p.y), (0.5, 1.5 + 9 * t, 2.6), "metal", yaw=yaw_de(d.normalized()))
    for t in (0.2, 0.45, 0.7):
        p = a.lerp(b, t)
        boite((p.x, 7.4 + 9 * (t - 0.5), p.y), (1.8, 1.3, 1.8), rng.choice(["rouille", "sarcelle", "tole"]), yaw=rng.uniform(0, 90))
    # grue magnétique (coin nord-est) : tour en treillis, flèche qui pivote vers le grand tas, aimant
    gx, gz = 112, 66
    boite((gx, 12, gz), (3, 24, 3), "jaune", alpha=0.75)
    boite((gx, 24.6, gz), (4, 1.2, 4), "metal")
    cible = Vector((92, 84))
    d = (cible - Vector((gx, gz))).normalized()
    L = 26
    m = Vector((gx, gz)) + d * (L / 2 - 3)
    boite((m.x, 25.6, m.y), (L, 1.4, 1.4), "jaune", yaw=yaw_de(d), alpha=0.8)
    cb = Vector((gx, gz)) - d * 5
    boite((cb.x, 25.4, cb.y), (6, 2, 2.5), "metal", yaw=yaw_de(d))  # contrepoids
    bout = Vector((gx, gz)) + d * (L - 4)
    boite((bout.x, 19.5, bout.y), (0.12, 12, 0.12), "metal")
    cylindre((bout.x, 13, bout.y), 2.4, 1.2, "metal", faces=12)
    boite((gx + 1.8, 23, gz), (1.6, 1.6, 1.6), "metalUse")  # cabine
    boite((gx, 25.4, gz), (0.6, 0.6, 0.6), "vert", 10)  # feu de grue
    lampe("Grue", "SPOT", (bout.x, 12.1, bout.y), "mercure", 8000, cible=(bout.x, 0, bout.y), angle=60)
    # projecteurs à vapeur de mercure (lumière vert pâle sur la ferraille)
    for (x, z, c) in ((60, 110, (90, 88)), (120, 110, (96, 88)), (120, 60, (96, 86))):
        boite((x, 8, z), (0.6, 16, 0.6), "metal")
        v = (Vector(c) - Vector((x, z))).normalized() * 1.6  # la tête dépasse du mât, vers la cour
        boite((x + v.x, 16.2, z + v.y), (2.4, 0.8, 1.2), "mercure", 6, yaw=yaw_de(v))
        lampe("Proj", "SPOT", (x + v.x * 1.6, 15.4, z + v.y * 1.6), "mercure", 60000, cible=(c[0], 0, c[1]), angle=75)


def rendre():
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE"
    w = sc.world or bpy.data.worlds.new("Monde")
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = lin("3A2E6E")  # OutdoorAmbient du Nexus
    bg.inputs["Strength"].default_value = 1.6
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Punchy"
    except Exception:
        pass
    # brume légère
    try:
        if BRUME <= 0:
            raise RuntimeError("sans brume")
        vol = w.node_tree.nodes.new("ShaderNodeVolumePrincipled")
        vol.inputs["Density"].default_value = BRUME
        vol.inputs["Color"].default_value = lin("3C3CB8")
        out = next(n for n in w.node_tree.nodes if n.type == "OUTPUT_WORLD")
        w.node_tree.links.new(vol.outputs[0], out.inputs["Volume"])
    except Exception as e:
        print("brume", e)
    lampe("Lune", "SUN", (0, 80, 0), "fenetre", 0.6).rotation_euler = (0.6, 0.2, -0.7)
    # halo des néons (Bloom de Roblox) : glare du compositeur si dispo
    try:
        sc.render.use_compositing = True
        ng = bpy.data.node_groups.new("Halo", "CompositorNodeTree")
        sc.compositing_node_group = ng
        i = ng.nodes.new("CompositorNodeRLayers")
        gl = ng.nodes.new("CompositorNodeGlare")
        o = ng.nodes.new("NodeGroupOutput")
        ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
        for k, v in (("Glare Type", "Bloom"), ("Type", "Bloom")):
            try:
                gl.inputs[k].default_value = v
            except Exception:
                pass
        try:
            gl.glare_type = "BLOOM"
        except Exception:
            pass
        ng.links.new(i.outputs["Image"], gl.inputs["Image"])
        ng.links.new(gl.outputs["Image"], o.inputs[0])
    except Exception as e:
        print("halo", e)
    os.makedirs(DOSSIER_RENDUS, exist_ok=True)
    cam_d = bpy.data.cameras.new("Cam")
    cam = bpy.data.objects.new("Cam", cam_d)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
    vues = [("avenue", (36, 10, 32), (92, 7, 88), 24), ("aerien", (22, 62, 18), (92, 0, 88), 26),
            ("nord", (96, 7, 34), (98, 6, 90), 24), ("guerite", (54, 4.5, 50), (70, 7, 68), 22)]
    if RAPIDE:
        vues = vues[1:2]
        sc.render.resolution_x, sc.render.resolution_y = 800, 500
    for nom, pos, cible, lens in vues:
        cam_d.lens = lens
        cam.location = R(*pos)
        cam.rotation_euler = (R(*cible) - R(*pos)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(DOSSIER_RENDUS, f"blocs_{nom}_{SUFFIXE}.png")
        bpy.ops.render.render(write_still=True)


bpy.ops.wm.read_factory_settings(use_empty=True)
ville()
cloture()
tas()
machines()
rendre()
