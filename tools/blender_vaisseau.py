"""Vaisseau de transport militaire (T3.9), modélisé dans Blender.

    ns = {}; exec(compile(open(chemin, encoding="utf-8").read(), chemin, "exec"), ns)
    ns["construire"]()     scène « Vaisseau », les autres scènes restent intactes
    ns["exporter"]()       FBX + json (centres et tailles) dans Riftborn-uploads/modeles/vaisseau

1 unité = 1 stud. Origine au milieu du plancher de la soute, nez vers -Y, rampe vers +Y, même gabarit que la version
test (soute 12,4 x 13 x 7,6 ; charnière de rampe en y 7). Une pièce par groupe et par matière :
Murs et Toit s'effacent quand le joueur est dedans, Nez et Ailes restent, Rampe tourne autour de sa charnière.
Le ventre descend sous le plancher : caché par le quai au sol, visible en vol. Flammes et lampes : dans Roblox.
"""
import json
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

SORTIE = r"C:\Users\alice\Documents\Roblox\Riftborn-uploads\modeles\vaisseau"
MATIERES = {  # couleur, matière Roblox
    "Coque": ("59624F", "Metal"), "Plaque": ("727B66", "Metal"), "Sombre": ("2B303A", "Metal"),
    "Acier": ("7D8794", "Metal"), "Verre": ("1D4F6E", "Glass"), "Jaune": ("D9A327", "SmoothPlastic"),
    "Blanc": ("C9CEC4", "SmoothPlastic"), "Bleu": ("5CE1FF", "Neon"), "Ambre": ("FF9A3C", "Neon"),
}
# demi-coupe de la coque (x, z), du ventre au faîte
COUPE = [(0, -1.3), (4.6, -1.3), (7.0, .3), (7.4, 3.6), (7.0, 7.2), (5.6, 9.2), (0, 9.6)]


def lin(h):
    return tuple((v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4) for v in (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))) + (1,)


def materiau(nom):
    h, genre = MATIERES[nom]
    m = bpy.data.materials.get("Vaisseau_" + nom) or bpy.data.materials.new("Vaisseau_" + nom)
    m.use_nodes = True; m.diffuse_color = lin(h)
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = lin(h)
    b.inputs["Metallic"].default_value = .35 if genre == "Metal" else 0
    b.inputs["Roughness"].default_value = .12 if genre == "Glass" else .55
    if genre == "Neon":
        b.inputs["Emission Color"].default_value = lin(h); b.inputs["Emission Strength"].default_value = 4
    return m


class Pieces:
    def __init__(self):
        self.bm = {}

    def _bm(self, g, m):
        return self.bm.setdefault((g, m), bmesh.new())

    def solide(self, g, m, pts, faces, M=None):
        """Volume convexe ou non ; les normales sont recalculées vers l'extérieur."""
        t = bmesh.new(); v = [t.verts.new((M @ Vector(p)) if M else Vector(p)) for p in pts]
        for f in faces:
            t.faces.new([v[i] for i in f])
        bmesh.ops.recalc_face_normals(t, faces=t.faces)
        me = bpy.data.meshes.new("tmp"); t.to_mesh(me); t.free(); self._bm(g, m).from_mesh(me); bpy.data.meshes.remove(me)

    def boite(self, g, m, c, t, M=None, fx=1, fy=1):
        """Boîte de centre c et taille t ; fx, fy : rétrécissement du dessus."""
        x, y, z = (v / 2 for v in t); cx, cy, cz = c
        p = [(cx + sx * x * (fx if sz > 0 else 1), cy + sy * y * (fy if sz > 0 else 1), cz + sz * z) for sz in (-1, 1) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.solide(g, m, p, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], M)

    def tour(self, g, m, profil, c, n=10, M=None, ferme=False):
        """Révolution autour de Z : profil = [(rayon, z)] ; ferme relie la fin au début."""
        p = [(c[0] + r * math.cos(2 * math.pi * (i + .5) / n), c[1] + r * math.sin(2 * math.pi * (i + .5) / n), c[2] + z) for r, z in profil for i in range(n)]
        k = len(profil); f = [(a * n + i, a * n + (i + 1) % n, ((a + 1) % k) * n + (i + 1) % n, ((a + 1) % k) * n + i) for a in range(k if ferme else k - 1) for i in range(n)]
        if not ferme:
            f += [tuple(range(n)), tuple(range((k - 1) * n, k * n))]
        self.solide(g, m, p, f, M)

    def plaque(self, g, m, quad, ep, biseau=.18):
        """Plaque de blindage posée sur un quadrilatère, bords en biseau."""
        q = [Vector(p) for p in quad]; n = (q[1] - q[0]).cross(q[3] - q[0]).normalized(); c = sum(q, Vector()) / 4
        if n.x * c.x + n.z * (c.z - 3.5) < 0 and abs(n.y) < .8:
            n = -n
        if abs(n.y) >= .8 and n.y * c.y < 0:
            n = -n
        h = [p + (c - p).normalized() * biseau + n * ep for p in q]; q = [p - n * .05 for p in q]
        self.solide(g, m, q + h, [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])


def anneau(y, sx=1., bas=0., haut=1., zc=0.):
    """Coupe entière à la position y : sx largeur, haut = facteur de hauteur, zc décalage."""
    d = [(x * sx, zc + bas + z * haut) for x, z in COUPE]
    return [Vector((x, y, z)) for x, z in d] + [Vector((-x, y, z)) for x, z in d[-2:0:-1]]


def coque(P):
    arr, av = anneau(7), anneau(-7.2); n = len(arr)
    for i in range(n):
        j = (i + 1) % n; z = (arr[i].z + arr[j].z) / 2
        g = "Toit" if z > 7 else ("Murs" if z > .2 else "Nez"); bm = P._bm(g, "Coque" if z > .2 else "Sombre")
        f = bm.faces.new([bm.verts.new(p) for p in (arr[i], arr[j], av[j], av[i])]); f.normal_update()
        if f.normal.x * f.calc_center_median().x + f.normal.z * (f.calc_center_median().z - 3.5) < 0: f.normal_flip()
    # soute : plancher, parois, plafond, cloison avant
    P.boite("Nez", "Acier", (0, 0, 0), (12.6, 14, .3))
    for s in (-1, 1):
        P.boite("Murs", "Sombre", (6.4 * s, 0, 3.8), (.4, 14, 7.3))
        for y in (-5, -1.7, 1.7, 5):
            P.boite("Murs", "Acier", (6.1 * s, y, 3.8), (.35, .5, 7.3))
        P.boite("Murs", "Sombre", (5.55 * s, -.6, 1.5), (1.1, 11.6, .25)); P.boite("Murs", "Jaune", (5.02 * s, -.6, 1.5), (.08, 11.6, .28))
        P.boite("Murs", "Bleu", (6.12 * s, 0, 6.9), (.1, 13, .14))
    P.boite("Toit", "Sombre", (0, 0, 7.55), (12.5, 14, .2)); P.boite("Toit", "Ambre", (0, 0, 7.4), (1, 9, .12))
    for y in (-4.6, 0, 4.6): P.boite("Toit", "Acier", (0, y, 7.38), (12, .5, .22))
    P.boite("Murs", "Sombre", (0, -6.9, 3.8), (12.6, .4, 7.5)); P.boite("Murs", "Acier", (0, -6.66, 3.2), (3.4, .2, 6)); P.boite("Murs", "Ambre", (0, -6.54, 6.5), (2.6, .1, .2))
    # cadre arrière autour de la rampe
    for s in (-1, 1):
        P.boite("Murs", "Acier", (6.75 * s, 7.15, 3.6), (1.1, .9, 7.8)); P.boite("Murs", "Ambre", (6.75 * s, 7.63, 7), (.5, .1, .7))
        for k in range(4): P.boite("Murs", "Jaune", (6.75 * s, 7.62, .9 + 1.3 * k), (1, .06, .5), None)
    P.boite("Toit", "Acier", (0, 7.15, 8.5), (12.6, .9, 1.9), None, .86)
    # blindage des flancs et du toit
    for s in (-1, 1):
        for y0, y1 in ((-6.9, -3.4), (-3.1, 2.1), (2.4, 6.5)):
            P.plaque("Murs", "Plaque", [(7.03 * s, y0, .6), (7.03 * s, y1, .6), (7.36 * s, y1, 3.3), (7.36 * s, y0, 3.3)], .22)
            P.plaque("Murs", "Coque" if y0 == -3.1 else "Plaque", [(7.38 * s, y0, 3.8), (7.38 * s, y1, 3.8), (7.03 * s, y1, 6.95), (7.03 * s, y0, 6.95)], .22)
            P.plaque("Toit", "Plaque", [(6.83 * s, y0, 7.45), (6.83 * s, y1, 7.45), (5.76 * s, y1, 8.97), (5.76 * s, y0, 8.97)], .2)
        P.boite("Toit", "Sombre", (3.3 * s, 2.2, 9.65), (2.2, 6.5, .9), None, .75, .9)
        for k in range(5): P.boite("Toit", "Acier", (3.3 * s, -.2 + 1.2 * k, 10.12), (1.5, .35, .2))
    P.boite("Toit", "Plaque", (0, .3, 9.85), (3, 12.6, .9), None, .7, .94); P.boite("Toit", "Ambre", (0, 5.6, 10.45), (.5, .5, .35))
    # numéro de coque « 07 », pochoir en barres
    for s in (-1, 1):
        for bars in ([(0, 0, .8, .18), (0, 1.3, .8, .18), (-.31, .65, .18, 1.3), (.31, .65, .18, 1.3)], [(1.2, 1.3, .8, .18), (1.51, .65, .18, 1.3)]):
            for bx, bz, l, h in bars: P.boite("Murs", "Blanc", (7.45 * s, -.6 + s * bx, 1.25 + bz), (.14, l, h), Matrix.Translation((.28 * s, 0, 0)))


def nez(P):
    A = [anneau(-7.2), anneau(-9.6, .92, .05, .95), anneau(-12.6, .74, -.1, .72), anneau(-16.2, .42, -.1, .34)]
    n = len(A[0])
    for a in range(3):
        for i in range(n):
            j = (i + 1) % n; z = (COUPE[min(i, n - i)][1] + COUPE[min(j, n - j) if j else 0][1]) / 2
            bm = P._bm("Nez", "Sombre" if z < .2 else "Coque"); f = bm.faces.new([bm.verts.new(p) for p in (A[a][i], A[a][j], A[a + 1][j], A[a + 1][i])]); f.normal_update()
            c = f.calc_center_median()
            if f.normal.x * c.x + f.normal.z * (c.z - 2.5) - f.normal.y * .6 < 0: f.normal_flip()
    f = P._bm("Nez", "Sombre"); g = f.faces.new([f.verts.new(p) for p in A[3]]); g.normal_update()
    if g.normal.y > 0: g.normal_flip()

    def sur(a, i, j, u0, u1, v0, v1):  # quadrilatère sur la facette i-j du tronçon a
        p, q, r, t = A[a][i], A[a][j], A[a + 1][j], A[a + 1][i]
        pt = lambda u, v: p.lerp(q, u).lerp(t.lerp(r, u), v)
        return [pt(u0, v0), pt(u1, v0), pt(u1, v1), pt(u0, v1)]
    for i, j in ((5, 6), (6, 7)):  # pare-brise blindé, trois bandes de verre
        P.plaque("Nez", "Verre", sur(1, i, j, .08, .92, .18, .86), .14, .1)
    for i, j in ((4, 5), (8, 7)):
        P.plaque("Nez", "Verre", sur(1, i, j, .12, .9, .12, .84), .14, .1); P.plaque("Nez", "Plaque", sur(2, i, j, .1, .9, .08, .8), .16)
    for i, j in ((5, 6), (7, 6)): P.plaque("Nez", "Plaque", sur(2, i, j, .05, .93, .08, .85), .16)
    for i, j in ((2, 3), (10, 9), (3, 4), (9, 8)):
        P.plaque("Nez", "Plaque", sur(0, i, j, .1, .9, .1, .95), .2); P.plaque("Nez", "Plaque", sur(1, i, j, .1, .9, .1, .92), .2)
    for i, j in ((5, 6), (7, 6)): P.plaque("Nez", "Plaque", sur(0, i, j, .05, .95, .1, .9), .18)
    for s in (-1, 1):  # phares et feux
        P.boite("Nez", "Bleu", (1.9 * s, -16.25, 1.25), (1.3, .2, .28)); P.boite("Nez", "Sombre", (1.9 * s, -16.1, 1.25), (1.7, .4, .6))
        P.boite("Nez", "Jaune", (1.9 * s, -16.05, .2), (1.6, .25, .2))
    # tourelle de menton
    P.tour("Nez", "Acier", [(1.3, .2), (1.3, -.5), (.8, -1.1)], (0, -12.6, -1.1), 8)
    for s in (-1, 1): P.tour("Nez", "Sombre", [(.16, 0), (.16, 3.6)], (0, 0, 0), 6, Matrix.Translation((.38 * s, -13, -1.75)) @ Matrix.Rotation(math.radians(90), 4, "X"))


def ailes(P):
    for s in (-1, 1):
        for y in (-5.2, 5.2):
            x = 10.9 * s
            P.boite("Ailes", "Coque", (8.4 * s, y, 6.2), (3.4, 2.6, 1.1)); P.boite("Ailes", "Jaune", (8.15 * s, y, 6.78), (.5, 2.2, .1))
            P.boite("Ailes", "Acier", (8.3 * s, y, 5.35), (2.6, .5, .6))
            # nacelle : carter blindé, lèvre, tuyère, turbine au fond
            P.tour("Ailes", "Coque", [(2.0, -2.3), (2.45, -1.5), (2.45, 1.3), (2.15, 2.1), (1.7, 2.1), (1.7, -2.3)], (x, y, 6.2), 10, None, True)
            P.tour("Ailes", "Acier", [(2.56, .5), (2.56, .95), (2.3, .95), (2.3, .5)], (x, y, 6.2), 10, None, True)
            P.tour("Ailes", "Sombre", [(1.95, -2.25), (1.65, -3.1), (1.35, -3.1), (1.5, -2.25)], (x, y, 6.2), 10, None, True)
            P.tour("Ailes", "Sombre", [(1.72, .9), (1.72, 1.1)], (x, y, 6.2), 10); P.tour("Ailes", "Acier", [(.55, 1.1), (.2, 1.8)], (x, y, 6.2), 8)
            for k in range(3): P.boite("Ailes", "Acier", (0, 0, 1.3), (3.3, .35, .12), Matrix.Translation((x, y, 6.2)) @ Matrix.Rotation(math.radians(60 * k), 4, "Z"))
            P.boite("Ailes", "Plaque", (x + 2.35 * s, y, 6.0), (.5, 2.1, 2.5), None, 1, .8); P.boite("Ailes", "Bleu", (x + 2.63 * s, y, 6.4), (.08, 1.2, .18))
        # dérive arrière inclinée
        M = Matrix.Translation((5.0 * s, 4.4, 9.1)) @ Matrix.Rotation(math.radians(20 * s), 4, "Y")
        prof = [(-2.6, 0), (2.4, 0), (3.6, 4.4), (1.7, 4.4)]
        P.solide("Toit", "Coque", [(e, a, b) for e in (-.22, .22) for a, b in prof], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], M)
        P.solide("Toit", "Jaune", [(e, a, b) for e in (-.26, .26) for a, b in [(2.05, 3.3), (3.3, 3.3), (3.45, 3.8), (1.9 - .45 + .3, 3.8)]], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], M)


def rampe(P):  # charnière à l'origine, posée à plat vers +Y
    P.boite("Rampe", "Coque", (0, 4.7, -.1), (12, 9.4, .4))
    for k in range(8): P.boite("Rampe", "Acier", (0, 1 + 1.05 * k, .14), (9.6, .22, .12))
    for s in (-1, 1): P.boite("Rampe", "Jaune", (5.6 * s, 4.7, .13), (.45, 9, .08)); P.boite("Rampe", "Plaque", (2.9 * s, 4.6, -.4), (5, 8.2, .3), None, 1, 1)
    P.boite("Rampe", "Ambre", (0, 9.3, -.05), (8, .12, .16))


def construire():
    s = bpy.data.scenes.get("Vaisseau") or bpy.data.scenes.new("Vaisseau")
    for o in list(s.objects):
        if o.name.startswith("V_"):
            me = o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(me)
    P = Pieces(); coque(P); nez(P); ailes(P); rampe(P); total = 0
    for (g, m), bm in sorted(P.bm.items()):
        me = bpy.data.meshes.new(f"V_{g}_{m}"); bm.to_mesh(me); bm.free(); me.materials.append(materiau(m))
        o = bpy.data.objects.new(me.name, me); s.collection.objects.link(o)
        if g == "Rampe": o.matrix_world = Matrix.Translation((0, 7, 0)) @ Matrix.Rotation(math.radians(-34), 4, "X")
        me.calc_loop_triangles(); total += len(me.loop_triangles)
    for w in bpy.context.window_manager.windows:
        w.scene = s
        for a in w.screen.areas:
            if a.type == "VIEW_3D":
                sp = a.spaces.active; sp.shading.type = "SOLID"; sp.shading.color_type = "MATERIAL"; sp.shading.show_cavity = True
                sp.region_3d.view_perspective = "PERSP"; sp.region_3d.view_location = (0, -2, 3); sp.region_3d.view_distance = 48
                sp.region_3d.view_rotation = Vector((-.65, -.9, .45)).to_track_quat("Z", "Y")
    print("pièces", len(P.bm), "triangles", total)


def exporter():
    s = bpy.data.scenes["Vaisseau"]; os.makedirs(SORTIE, exist_ok=True); infos = {}
    obs = [o for o in s.objects if o.name.startswith("V_")]; garde = {o: o.matrix_world.copy() for o in obs}
    for o in s.objects: o.select_set(False)
    for o in obs:
        o.matrix_world = Matrix(); o.select_set(True); cs = [Vector(c) for c in o.bound_box]
        mi, ma = (Vector(f(c[i] for c in cs) for i in range(3)) for f in (min, max)); h, genre = MATIERES[o.name.split("_")[2]]
        infos[o.name] = dict(centre=list((mi + ma) / 2), taille=list(ma - mi), couleur=h, matiere=genre)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.fbx(filepath=os.path.join(SORTIE, "vaisseau.fbx"), use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE", axis_forward="-Z", axis_up="Y", object_types={"MESH"}, mesh_smooth_type="FACE", bake_anim=False)
    json.dump(infos, open(os.path.join(SORTIE, "vaisseau.json"), "w"), indent=1)
    for o, m in garde.items(): o.matrix_world = m
    print("exporté", len(obs))
