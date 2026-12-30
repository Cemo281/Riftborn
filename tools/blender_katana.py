"""Modélise le katana cyberpunk et son fourreau (T2b.15) dans la scène « KATANA ».

À lancer dans Blender : exec(open(r"...\\tools\\blender_katana.py", encoding="utf-8").read())
Repère : 1 unité = 1 stud ; Z = longueur (pointe en haut), +X = tranchant, Y = épaisseur ;
la main tient le manche à z = -1,5. Un objet par matière : couleurs et néons se règlent dans Roblox.
"""
import math

import bmesh
import bpy

COURBE = 0.0145  # cambrure : la pointe et le bout du manche partent vers le dos
Z0 = -0.6  # départ de la lame


FINESSE = 0.82  # largeur de la lame et du fourreau : arme légère
ALLONGE = 1.26  # étirement de la lame et du fourreau au-dessus de la garde


def cambre(x, z):
    if z > -0.42:
        x *= FINESSE
        z = -0.42 + (z + 0.42) * ALLONGE
    elif z < -0.95:
        # Manche en S : creusé au milieu pour la main, évasé et ramené vers le tranchant au bout.
        t = (-0.95 - z) / 1.6
        x = x * (1 - 0.2 * math.sin(math.pi * min(t, 1)) + 0.16 * t ** 3) - 0.07 * math.sin(math.pi * t) + 0.17 * t ** 2.5
    return x - COURBE * (z - Z0) ** 2, z


class Piece:
    def __init__(self, nom):
        self.nom, self.bm = nom, bmesh.new()

    def point(self, x, y, z):
        x, z = cambre(x, z)
        return self.bm.verts.new((x, y, z))

    def boucles(self, rangs, ferme=True):
        """Relie des sections (listes de points x, y, z) de même taille et bouche les bouts."""
        vs = [[self.point(x, y, z) for x, y, z in r] for r in rangs]
        n = len(vs[0])
        for a, b in zip(vs, vs[1:]):
            for i in range(n):
                j = (i + 1) % n
                self.bm.faces.new((a[i], a[j], b[j], b[i]))
        if ferme:
            self.bm.faces.new(vs[0][::-1])
            self.bm.faces.new(vs[-1])

    def plaque(self, pts, y0, y1):
        """Contour (x, z) extrudé de y0 à y1."""
        self.boucles([[(x, y0, z) for x, z in pts], [(x, y1, z) for x, z in pts]])

    def deux_faces(self, pts, y0, y1):
        self.plaque(pts, y0, y1)
        self.plaque(pts, -y1, -y0)

    def trait(self, pts, larg, y0, y1):
        """Ligne brisée (x, z) de largeur constante, posée sur les deux faces."""
        d = []
        for (xa, za), (xb, zb) in zip(pts, pts[1:]):
            l = math.hypot(xb - xa, zb - za)
            d.append((-(zb - za) / l, (xb - xa) / l))
        norm = [d[0]]
        for a, b in zip(d, d[1:]):
            mx, mz = a[0] + b[0], a[1] + b[1]
            k = 2 / (mx * mx + mz * mz)
            norm.append((mx * k, mz * k))
        norm.append(d[-1])
        h = larg / 2
        for s in (1, -1):
            self.boucles([
                [(x + nx * h, s * y0, z + nz * h), (x + nx * h, s * y1, z + nz * h),
                 (x - nx * h, s * y1, z - nz * h), (x - nx * h, s * y0, z - nz * h)]
                for (x, z), (nx, nz) in zip(pts, norm)])

    def vis(self, x, z, r, y0, y1):
        self.deux_faces([(x + r * math.cos(i * math.pi / 3), z + r * math.sin(i * math.pi / 3)) for i in range(6)], y0, y1)

    def picots(self, pts, r, y0, y1):
        """Petites pyramides de grip sur les deux faces (4 triangles chacune)."""
        for x, z in pts:
            for s in (1, -1):
                b = [self.point(x + dx, s * y0, z + dz) for dx, dz in ((r, 0), (0, r), (-r, 0), (0, -r))]
                h = self.point(x, s * y1, z)
                for i in range(4):
                    self.bm.faces.new((b[i], b[(i + 1) % 4], h) if s < 0 else (b[(i + 1) % 4], b[i], h))

    def finir(self, scene, mat):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.nom)
        self.bm.to_mesh(me)
        self.bm.free()
        me.materials.append(mat)
        ob = bpy.data.objects.new(self.nom, me)
        scene.collection.objects.link(ob)
        return ob


def matiere(nom, couleur, metal=0.0, rug=0.5, lum=0.0, alpha=1.0):
    m = bpy.data.materials.get(nom) or bpy.data.materials.new(nom)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    rgb = [((c / 255 + 0.055) / 1.055) ** 2.4 if c > 10 else c / 255 / 12.92 for c in couleur]
    b.inputs["Base Color"].default_value = (0, 0, 0, 1) if lum else (*rgb, 1)
    b.inputs["Alpha"].default_value = alpha
    m.surface_render_method = "BLENDED" if alpha < 1 else "DITHERED"
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rug
    b.inputs["Emission Color"].default_value = (*rgb, 1)
    b.inputs["Emission Strength"].default_value = lum
    m.diffuse_color = (*rgb, 1)
    return m


def pas(a, b, n):
    return [a + (b - a) * i / n for i in range(n + 1)]


def lame(noir, gris, neon, coeur, halo):
    # Dos noir : section biseautée, bout coupé en biais.
    def dos(z, g, d):
        return [(g, -0.03, z), (g + 0.04, -0.055, z), (d, -0.045, z), (d, 0.045, z), (g + 0.04, 0.055, z), (g, 0.03, z)]
    rangs = [dos(z, -0.215, -0.065) for z in pas(-0.6, 2.5, 7)]
    rangs.append(dos(2.78, -0.215, -0.16))
    noir.boucles(rangs)
    # Crochets qui tiennent le laser, comme sur la référence.
    for z in (0.3, 0.84, 1.38, 1.86, 2.28):
        noir.plaque([(-0.09, z), (0.065, z + 0.02), (0.025, z + 0.07), (0.025, z + 0.1), (0.065, z + 0.16), (-0.09, z + 0.2)], -0.04, 0.04)
    # Plaques de blindage du dos, vissées, avec des aérations rouges.
    for z0, z1 in ((-0.2, 0.42), (0.7, 1.3), (1.58, 2.06)):
        gris.deux_faces([(-0.198, z0 + 0.05), (-0.17, z0), (-0.09, z0), (-0.09, z1 - 0.09), (-0.14, z1), (-0.198, z1)], 0.04, 0.066)
        for z in (z0 + 0.06, z1 - 0.1):
            noir.vis(-0.15, z, 0.017, 0.062, 0.076)
        m = (z0 + z1) / 2
        for d in (-0.07, 0.0, 0.07):
            neon.trait([(-0.175, m + d - 0.02), (-0.11, m + d + 0.03)], 0.017, 0.06, 0.072)
    # Canal d'énergie entre les plaques.
    for z0, z1 in ((0.45, 0.67), (1.33, 1.55), (2.1, 2.46)):
        neon.trait([(-0.15, z0), (-0.15, z1)], 0.02, 0.045, 0.06)
    # Crans du dos, près de la garde.
    for z in pas(-0.12, 0.3, 5):
        gris.plaque([(-0.205, z), (-0.243, z + 0.012), (-0.243, z + 0.036), (-0.205, z + 0.05)], -0.028, 0.028)
    # Renfort en biais au bout du dos.
    gris.deux_faces([(-0.2, 2.42), (-0.1, 2.5), (-0.155, 2.74), (-0.2, 2.74)], 0.035, 0.06)
    # Collier de lame à la garde.
    gris.plaque([(-0.25, -0.5), (0.235, -0.5), (0.235, -0.33), (0.12, -0.24), (-0.16, -0.24), (-0.25, -0.31)], -0.075, 0.075)
    noir.plaque([(-0.09, -0.45), (0.17, -0.45), (0.13, -0.24), (0.04, -0.16), (-0.09, -0.02)], -0.045, 0.045)

    # Laser : bord rouge, coeur presque blanc, halo transparent autour.
    def fil(z, g, d, e=0.032):
        return [(g, -e, z), (d - 0.07, -e, z), (d, 0, z), (d - 0.07, e, z), (g, e, z)]
    bout = ((2.6, 0.0, 0.195), (2.8, -0.12, 0.145), (2.98, -0.19, 0.045))
    neon.boucles([fil(z, 0.04, 0.21) for z in pas(-0.45, 2.42, 7)] + [fil(*b) for b in bout] + [fil(3.16, -0.215, -0.13, 0.02)])

    def bande(z, g, d, e=0.038):
        return [(g, -e, z), (d, -e, z), (d, e, z), (g, e, z)]
    coeur.boucles([bande(z, 0.075, 0.135) for z in pas(-0.44, 2.42, 7)]
                  + [bande(2.6, 0.045, 0.115), bande(2.8, -0.06, 0.05), bande(2.96, -0.14, -0.05), bande(3.08, -0.18, -0.13, 0.03)])

    def aura(z, g, d, e=0.07):
        m = (g + d) / 2
        return [(g, 0, z), (g + 0.05, -e, z), (m + 0.03, -e, z), (d, 0, z), (m + 0.03, e, z), (g + 0.05, e, z)]
    halo.boucles([aura(z, 0.0, 0.262) for z in pas(-0.3, 2.42, 7)]
                 + [aura(2.62, -0.05, 0.25), aura(2.84, -0.17, 0.19), aura(3.04, -0.235, 0.07), aura(3.2, -0.255, -0.1, 0.04)])


def manche(noir, gris, orange, cyan):
    # Bloc de garde, avec une plaque rapportée qui casse les arêtes.
    gris.plaque([(-0.25, -0.98), (0.2, -1.0), (0.27, -0.8), (0.27, -0.56), (0.2, -0.46), (-0.12, -0.46), (-0.25, -0.6)], -0.105, 0.105)
    noir.deux_faces([(-0.22, -0.96), (0.17, -0.97), (0.24, -0.79), (0.24, -0.58), (0.18, -0.49), (-0.1, -0.49), (-0.22, -0.61)], 0.1, 0.12)
    gris.deux_faces([(0.05, -0.52), (0.17, -0.52), (0.215, -0.59), (0.215, -0.77), (0.17, -0.84), (0.05, -0.72)], 0.115, 0.135)
    # Ergot sous la garde, côté tranchant, avec sa nervure.
    gris.plaque([(0.18, -0.7), (0.32, -0.69), (0.43, -0.75), (0.51, -0.86), (0.545, -1.0), (0.535, -1.2), (0.48, -1.07), (0.41, -0.97), (0.32, -0.92), (0.2, -0.93)], -0.05, 0.05)
    noir.deux_faces([(0.25, -0.75), (0.34, -0.75), (0.43, -0.82), (0.485, -0.93), (0.49, -1.01), (0.42, -0.91), (0.34, -0.86), (0.25, -0.86)], 0.045, 0.06)
    # Crans du dos.
    for z in (-0.68, -0.76, -0.84, -0.92, -1.0):
        gris.plaque([(-0.285, z), (-0.2, z + 0.01), (-0.2, z - 0.045), (-0.27, z - 0.045)], -0.06, 0.06)
    # Cadre ajouré court : deux longerons et trois traverses en biais.
    H, B = -0.95, -2.3
    def longeron(piece, g, d, y0, y1):
        piece.boucles([[(g, y0, z), (d, y0, z), (d, y1, z), (g, y1, z)] for z in pas(H, B, 9)])
    for g, d in ((-0.19, -0.1), (0.09, 0.18)):
        longeron(noir, g, d, -0.1, 0.1)
        for f in (1, -1):
            longeron(orange, g + 0.012, d - 0.012, f * 0.095, f * 0.12)
    # Traverses arrondies, en vague.
    for z, sens in ((-1.36, 1), (-1.66, -1), (-1.96, 1)):
        vague = [(-0.11 + 0.21 * u, z + sens * 0.075 * math.cos(math.pi * u)) for u in pas(0, 1, 5)]
        noir.trait(vague, 0.075, 0.0, 0.1)
        orange.trait(vague, 0.06, 0.095, 0.12)
    # Noyau gris visible dans les jours.
    longeron(gris, -0.03, 0.03, -0.035, 0.035)
    # Plaquette en éclair qui remonte sur la garde, avec un voyant cyan.
    orange.deux_faces([(-0.178, -1.12), (-0.178, -0.92), (-0.21, -0.64), (-0.12, -0.57), (-0.04, -0.62), (-0.02, -0.76), (0.15, -0.88), (0.168, -1.12)], 0.115, 0.145)
    noir.deux_faces([(-0.125, -0.99), (-0.075, -1.02), (0.055, -0.93), (0.055, -0.89), (0.02, -0.88), (-0.125, -0.95)], 0.14, 0.15)
    cyan.trait([(-0.095, -0.982), (0.025, -0.905)], 0.02, 0.145, 0.156)
    # Grip : pointes de diamant.
    orange.picots([(x, -1.17 - 0.078 * i) for x in (-0.145, 0.135) for i in range(14)], 0.034, 0.119, 0.137)
    orange.picots([(-0.13 + 0.075 * (i % 4), -1.075) for i in range(4)] + [(-0.15, -0.86), (-0.09, -0.86), (-0.15, -0.78), (-0.09, -0.78), (-0.03, -0.84)], 0.032, 0.144, 0.16)
    for x, z in ((-0.125, -0.67), (0.105, -0.99)):
        noir.vis(x, z, 0.032, 0.14, 0.16)
    for x, z in ((0.14, -0.58), (0.16, -0.74)):
        noir.vis(x, z, 0.03, 0.13, 0.148)
    # Bague puis pommeau biseauté.
    gris.plaque([(-0.215, B + 0.03), (0.205, B + 0.03), (0.205, B - 0.04), (-0.215, B - 0.04)], -0.135, 0.135)
    noir.plaque([(-0.2, B), (0.19, B), (0.2, B - 0.12), (0.16, B - 0.22), (0.07, B - 0.28), (-0.05, B - 0.28), (-0.15, B - 0.22), (-0.2, B - 0.12)], -0.105, 0.105)
    orange.deux_faces([(-0.165, B - 0.06), (0.1, B - 0.06), (0.09, B - 0.14), (0.03, B - 0.21), (-0.06, B - 0.23), (-0.13, B - 0.18), (-0.165, B - 0.11)], 0.1, 0.128)
    noir.vis(-0.05, B - 0.125, 0.032, 0.12, 0.14)


def fourreau(corps, embouts, rouge, cyan):
    def sec(z, l, e, dx=0.0, bg=0.0):
        """Section à 6 pans ; bg décale en hauteur le côté tranchant (coupe en biais)."""
        c = 0.07
        pts = [(-l, -e * 0.45), (-l + c, -e), (l - c, -e), (l, -e * 0.45), (l, e * 0.45), (l - c, e), (-l + c, e), (-l, e * 0.45)]
        return [(x if z + bg > -0.42 else x * FINESSE, y * 0.85, z + bg * (x + l) / (2 * l)) for x, y in pts]
    corps.boucles([sec(z, 0.27, 0.115) for z in pas(-0.3, 3.3, 7)])
    # Embouts coupés en biais, bouche creuse.
    embouts.boucles([sec(-0.41, 0.31, 0.15), sec(-0.1, 0.31, 0.15), sec(0.12, 0.31, 0.15, bg=0.16)])
    embouts.boucles([sec(2.78, 0.31, 0.15, bg=0.2), sec(3.2, 0.31, 0.15), sec(3.34, 0.29, 0.13, bg=0.12)])
    corps.plaque([(-0.2, -0.418), (0.19, -0.418), (0.19, -0.4), (-0.2, -0.4)], -0.06, 0.06)  # fente
    # Circuits en relief léger, sur les deux faces.
    y0, y1 = 0.09, 0.106
    for p in ([(-0.12, 0.2), (-0.12, 0.62), (0.0, 0.8), (0.0, 1.3), (-0.13, 1.5), (-0.13, 2.05), (-0.03, 2.2), (-0.03, 2.85)],
              [(0.13, 0.3), (0.13, 0.68)],
              [(0.07, 1.62), (0.07, 2.02), (0.15, 2.14), (0.15, 2.9)],
              [(-0.17, 0.78), (-0.17, 1.22)]):
        rouge.trait(p, 0.022, y0, y1)
    for p in ([(-0.05, 0.22), (-0.05, 0.56), (0.07, 0.74), (0.07, 1.36), (-0.06, 1.56), (-0.06, 2.0), (0.05, 2.17), (0.05, 2.5)],
              [(0.14, 0.86), (0.14, 1.5)],
              [(-0.17, 1.66), (-0.17, 2.1), (-0.11, 2.2), (-0.11, 2.86)]):
        cyan.trait(p, 0.022, y0, y1)


def construire():
    scene = bpy.data.scenes.get("KATANA") or bpy.data.scenes.new("KATANA")
    for ob in [o for o in scene.objects if o.name.startswith(("Katana_", "Fourreau_"))]:
        me = ob.data
        bpy.data.objects.remove(ob)
        bpy.data.meshes.remove(me)
    mats = {
        "Noir": matiere("KT_noir", (30, 31, 38), 0.8, 0.38),
        "Gris": matiere("KT_gris", (78, 80, 92), 0.9, 0.35),
        "Orange": matiere("KT_orange", (232, 78, 28), 0.1, 0.55),
        "Neon": matiere("KT_neon", (255, 16, 26), 0, 0.4, 3.0),
        "Coeur": matiere("KT_coeur", (255, 205, 195), 0, 0.4, 3.0),
        "Halo": matiere("KT_halo", (255, 20, 30), 0, 1, 1.2, 0.16),
        "Corps": matiere("KT_laque", (14, 14, 20), 0.3, 0.16),
        "Embouts": matiere("KT_embouts", (40, 42, 52), 0.7, 0.4),
        "Rouge": matiere("KT_rouge", (255, 30, 45), 0, 0.4, 2.0),
        "Cyan": matiere("KT_cyan", (92, 225, 255), 0, 0.4, 1.5),
    }
    k = {n: Piece("Katana_" + n) for n in ("Noir", "Gris", "Orange", "Neon", "Coeur", "Halo", "Cyan")}
    f = {n: Piece("Fourreau_" + n) for n in ("Corps", "Embouts", "Rouge", "Cyan")}
    lame(k["Noir"], k["Gris"], k["Neon"], k["Coeur"], k["Halo"])
    manche(k["Noir"], k["Gris"], k["Orange"], k["Cyan"])
    fourreau(f["Corps"], f["Embouts"], f["Rouge"], f["Cyan"])
    obs = [p.finir(scene, mats[n]) for d in (k, f) for n, p in d.items()]
    for ob in obs:
        if ob.name.startswith("Fourreau_"):
            ob.location.x = 1.1  # à côté pour la présentation ; à 0, la lame est rangée dedans
    for ob in obs:
        print(ob.name, len(ob.data.polygons), "triangles")
    print("total", sum(len(o.data.polygons) for o in obs))
    return scene


def eclairage(scene):
    scene.view_settings.view_transform = "Standard"
    if scene.objects.get("KT_cle"):
        return
    monde = bpy.data.worlds.new("KT_monde")
    monde.use_nodes = True
    fond = next(n for n in monde.node_tree.nodes if n.type == "BACKGROUND")
    fond.inputs[0].default_value = (0.012, 0.013, 0.022, 1)
    fond.inputs[1].default_value = 1.0
    scene.world = monde
    for nom, pos, e, t, c in (("KT_cle", (-3, -5, 4), 350, 3, (1, 0.95, 0.9)), ("KT_bord", (4, 4, 2), 400, 3, (0.4, 0.6, 1)), ("KT_face", (3, -5, -2), 150, 3, (0.8, 0.85, 1))):
        l = bpy.data.lights.new(nom, "AREA")
        l.energy, l.size, l.color = e, t, c
        o = bpy.data.objects.new(nom, l)
        o.location = pos
        from mathutils import Vector
        o.rotation_euler = (Vector((0.5, 0, 0.2)) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(o)


def lueur(scene):
    """Lueur des néons au rendu (le Bloom de Roblox s'en charge en jeu)."""
    if bpy.data.node_groups.get("KT_lueur"):
        return
    arbre = bpy.data.node_groups.new("KT_lueur", "CompositorNodeTree")
    arbre.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    entree = arbre.nodes.new("CompositorNodeRLayers")
    entree.scene = scene
    eclat = arbre.nodes.new("CompositorNodeGlare")
    eclat.inputs["Type"].default_value = "Bloom"
    eclat.inputs["Threshold"].default_value = 1.0
    eclat.inputs["Strength"].default_value = 0.6
    eclat.inputs["Size"].default_value = 0.45
    sortie = arbre.nodes.new("NodeGroupOutput")
    arbre.links.new(entree.outputs["Image"], eclat.inputs["Image"])
    arbre.links.new(eclat.outputs["Image"], sortie.inputs[0])
    scene.compositing_node_group = arbre


_scene = construire()
eclairage(_scene)
lueur(_scene)
