"""Modélise le katana cyberpunk et son fourreau (T2b.15) dans la scène « KATANA ».

À lancer dans Blender : exec(open(r"...\\tools\\blender_katana.py", encoding="utf-8").read())
Repère : 1 unité = 1 stud ; Z = longueur (pointe en haut), +X = tranchant, Y = épaisseur ;
la main tient le manche à z = -1,5. Un objet par matière : couleurs et néons se règlent dans Roblox.
"""
import math

import bmesh
import bpy

COURBE = 0.018  # cambrure : la pointe et le bout du manche partent vers le dos
Z0 = -0.6  # départ de la lame


FINESSE = 0.78  # largeur de la lame et du fourreau : arme légère


def cambre(x, z):
    if z > -0.42:
        x *= FINESSE
    return x - COURBE * (z - Z0) ** 2


class Piece:
    def __init__(self, nom):
        self.nom, self.bm = nom, bmesh.new()

    def boucles(self, rangs, ferme=True):
        """Relie des sections (listes de points x, y, z) de même taille et bouche les bouts."""
        vs = [[self.bm.verts.new((cambre(x, z), y, z)) for x, y, z in r] for r in rangs]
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


def matiere(nom, couleur, metal=0.0, rug=0.5, lum=0.0):
    m = bpy.data.materials.get(nom) or bpy.data.materials.new(nom)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    rgb = [((c / 255 + 0.055) / 1.055) ** 2.4 if c > 10 else c / 255 / 12.92 for c in couleur]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rug
    b.inputs["Emission Color"].default_value = (*rgb, 1)
    b.inputs["Emission Strength"].default_value = lum
    m.diffuse_color = (*rgb, 1)
    return m


def pas(a, b, n):
    return [a + (b - a) * i / n for i in range(n + 1)]


def lame(noir, neon):
    # Dos noir : section biseautée, bout coupé en biais.
    def dos(z, g, d):
        return [(g, -0.03, z), (g + 0.04, -0.055, z), (d, -0.045, z), (d, 0.045, z), (g + 0.04, 0.055, z), (g, 0.03, z)]
    rangs = [dos(z, -0.215, -0.075) for z in pas(-0.6, 2.5, 7)]
    rangs.append(dos(2.78, -0.215, -0.16))
    noir.boucles(rangs)
    # Crochets du dos vers le tranchant, comme sur la référence.
    for z in (0.35, 1.45, 2.3):
        noir.plaque([(-0.09, z), (0.07, z + 0.03), (0.02, z + 0.1), (0.02, z + 0.15), (0.07, z + 0.24), (-0.09, z + 0.3)], -0.038, 0.038)
    # Talon plein à la garde.
    noir.plaque([(-0.09, -0.6), (0.17, -0.6), (0.13, -0.42), (0.04, -0.3), (-0.09, -0.12)], -0.045, 0.045)
    # Tranchant lumineux : il remonte et forme toute la pointe.
    def fil(z, g, d, e=0.032):
        return [(g, -e, z), (d - 0.07, -e, z), (d, 0, z), (d - 0.07, e, z), (g, e, z)]
    rangs = [fil(z, 0.045, 0.205) for z in pas(-0.6, 2.42, 7)]
    rangs += [fil(2.6, 0.0, 0.19), fil(2.8, -0.12, 0.14), fil(2.98, -0.19, 0.04), fil(3.16, -0.215, -0.13, 0.02)]
    neon.boucles(rangs)


def manche(noir, gris, orange):
    # Bloc de garde.
    gris.plaque([(-0.25, -0.98), (0.2, -1.0), (0.27, -0.8), (0.27, -0.52), (0.2, -0.42), (-0.12, -0.42), (-0.25, -0.56)], -0.12, 0.12)
    # Ergot sous la garde, côté tranchant.
    gris.plaque([(0.18, -0.74), (0.3, -0.72), (0.36, -0.84), (0.56, -1.16), (0.5, -1.2), (0.42, -1.18), (0.2, -0.98)], -0.055, 0.055)
    # Crans du dos.
    for z in (-1.0, -1.07, -1.14):
        gris.plaque([(-0.27, z), (-0.17, z), (-0.17, z - 0.035), (-0.25, z - 0.035)], -0.06, 0.06)
    # Cadre ajouré : deux longerons et des traverses en biais ; plaquettes orange sur les deux faces.
    H, B = -0.95, -2.62
    cadre = [
        [(-0.19, H), (-0.1, H), (-0.1, B), (-0.19, B)],
        [(0.09, H), (0.18, H), (0.18, B), (0.09, B)],
    ]
    for z, biais in ((-1.36, 0.05), (-1.68, -0.05), (-2.0, 0.05), (-2.3, -0.05)):
        cadre.append([(-0.11, z + biais), (0.1, z - biais), (0.1, z - biais - 0.075), (-0.11, z + biais - 0.075)])
    for c in cadre:
        noir.plaque(c, -0.1, 0.1)
        cx = sum(p[0] for p in c) / 4
        fin = 0.012 if abs(cx) > 0.05 else 0
        orange.deux_faces([(x + (fin if x < cx else -fin), z) for x, z in c], 0.095, 0.125)
    # Plaquette en éclair qui remonte sur la garde.
    orange.deux_faces([(-0.178, -1.12), (-0.178, -0.92), (-0.21, -0.62), (-0.12, -0.55), (-0.04, -0.6), (-0.02, -0.76), (0.15, -0.88), (0.168, -1.12)], 0.115, 0.14)
    for x, z in ((-0.13, -0.64), (0.08, -0.96)):
        noir.vis(x, z, 0.03, 0.135, 0.15)
    for x, z in ((0.16, -0.52), (0.19, -0.74)):
        noir.vis(x, z, 0.035, 0.115, 0.135)
    # Pommeau biseauté.
    noir.plaque([(-0.2, B + 0.06), (0.19, B + 0.06), (0.19, -2.78), (0.08, -2.93), (-0.12, -2.93), (-0.2, -2.82)], -0.105, 0.105)
    orange.deux_faces([(-0.17, B + 0.04), (0.1, B + 0.04), (0.04, -2.8), (-0.1, -2.88), (-0.17, -2.8)], 0.1, 0.128)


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
              [(0.13, 0.3), (0.13, 0.5), (0.07, 0.6), (0.07, 0.98)],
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
        "Neon": matiere("KT_neon", (255, 22, 30), 0, 0.4, 1.0),
        "Corps": matiere("KT_laque", (14, 14, 20), 0.3, 0.16),
        "Embouts": matiere("KT_embouts", (40, 42, 52), 0.7, 0.4),
        "Rouge": matiere("KT_rouge", (255, 30, 45), 0, 0.4, 1.0),
        "Cyan": matiere("KT_cyan", (92, 225, 255), 0, 0.4, 1.0),
    }
    k = {n: Piece("Katana_" + n) for n in ("Noir", "Gris", "Orange", "Neon")}
    f = {n: Piece("Fourreau_" + n) for n in ("Corps", "Embouts", "Rouge", "Cyan")}
    lame(k["Noir"], k["Neon"])
    manche(k["Noir"], k["Gris"], k["Orange"])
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


_scene = construire()
eclairage(_scene)
