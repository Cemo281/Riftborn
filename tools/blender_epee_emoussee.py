"""Épée émoussée (première arme) : vieille lame large, fil ébréché, pointe cassée, garde tordue, poignée bandée.

Dans Blender : construit l'objet « Epee_Emoussee » (parent vide à l'emplacement de la main, pointe vers +Y,
plat de la lame vers X) et ses 4 pièces. 1 unité = 1 stud. exporter(dossier) écrit le FBX et les cotes.
"""
import json
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

NOM = "Epee_Emoussee"
COULEURS = {"Lame": (.09, .10, .135), "Fil": (.50, .53, .58), "Fer": (.24, .13, .085), "Bande": (.46, .40, .31)}


def objet(nom, v, f, parent, scene):
    m = bpy.data.meshes.new(nom); m.from_pydata(v, [], f); m.validate(); m.update()
    import bmesh
    b = bmesh.new(); b.from_mesh(m); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.to_mesh(m); b.free()
    c = COULEURS[nom.split("_")[-1]]
    mat = bpy.data.materials.get(nom) or bpy.data.materials.new(nom); mat.diffuse_color = (*c, 1); m.materials.append(mat)
    o = bpy.data.objects.new(nom, m); o.color = (*[x ** .55 for x in c], 1); o.parent = parent; scene.collection.objects.link(o)
    return o


def loft(anneaux):
    v = [p for a in anneaux for p in a]; n = len(anneaux[0]); f = []
    for i in range(len(anneaux) - 1):
        for k in range(n):
            a, b = i * n + k, i * n + (k + 1) % n; f.append((a, b, b + n, a + n))
    f += [tuple(range(n))[::-1], tuple(range(len(v) - n, len(v)))]
    return v, f


def tube(pts, r, cotes=6, sx=1.0):
    """Tube à section constante le long de Y (poignée, bandes) ; pts = [(y, rayon, décalage x, décalage z)]."""
    from math import cos, sin, tau
    return loft([[(dx + sx * k * r * cos(tau * i / cotes), y, dz + k * r * sin(tau * i / cotes)) for i in range(cotes)]
                 for y, k, dx, dz in pts])


def boite(cx, cy, cz, x, y, z, M=None):
    v = [Vector((sx * x / 2, sy * y / 2, sz * z / 2)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    v = [tuple((M @ p if M else p) + Vector((cx, cy, cz))) for p in v]
    return v, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]


def reunir(*morceaux):
    V, F = [], []
    for v, f in morceaux:
        n = len(V); V += list(v); F += [tuple(n + i for i in q) for q in f]
    return V, F


def construire(scene):
    for o in [o for o in bpy.data.objects if o.name.startswith(NOM)]: bpy.data.objects.remove(o)
    p = bpy.data.objects.new(NOM, None); p.empty_display_size = .2; scene.collection.objects.link(p)
    # contour : (y, bord tranchant -Z, bord dos +Z) ; les creux sont les ébréchures
    B = [(.50, .30, .30), (.95, .31, .30), (1.12, .31, .29), (1.20, .20, .29), (1.30, .31, .30), (1.78, .32, .30), (1.86, .32, .22), (1.98, .33, .31),
         (2.30, .33, .31), (2.42, .17, .31), (2.50, .27, .31), (2.62, .33, .32), (2.95, .34, .32), (3.02, .24, .32), (3.12, .34, .31),
         (3.34, .31, .29), (3.54, .24, .23), (3.68, .12, .11)]
    coeur, fil = [], []
    for y, a, b in B:
        ep = .085 if y < 3.3 else .085 - .03 * (y - 3.3) / .4
        ai, bi = max(a - .11, .03), max(b - .09, .03)
        coeur.append([(-ep, y, -ai), (ep, y, -ai), (ep, y, bi), (-ep, y, bi)])
        fil.append((y, a, b, ai, bi, ep))
    bas = loft([[(-e, y, -ai + .01), (-.032, y, -a), (.032, y, -a), (e, y, -ai + .01)] for y, a, b, ai, bi, e in fil])
    haut = loft([[(e, y, bi - .01), (.032, y, b), (-.032, y, b), (-e, y, bi - .01)] for y, a, b, ai, bi, e in fil])
    objet(NOM + "_Lame", *loft(coeur), p, scene)
    objet(NOM + "_Fil", *reunir(bas, haut), p, scene)
    # garde : barre de fer tordue + collier + pommeau + plaques de rouille sur la lame
    g1 = boite(0, .43, -.36, .20, .15, .50, Matrix.Rotation(.20, 3, "X")); g2 = boite(0, .42, .36, .20, .15, .50, Matrix.Rotation(.10, 3, "X"))
    col = boite(0, .44, 0, .27, .22, .36)
    pom = tube([(-.70, .7, 0, 0), (-.64, 1.1, 0, 0), (-.52, 1.1, 0, 0), (-.46, .7, 0, 0)], .15)
    r1 = boite(0, .72, .03, .186, .30, .22, Matrix.Rotation(.3, 3, "X")); r2 = boite(0, 2.05, -.05, .182, .20, .16, Matrix.Rotation(-.5, 3, "X"))
    objet(NOM + "_Fer", *reunir(g1, g2, col, pom, r1, r2), p, scene)
    # bandage : tours irréguliers et un bout qui pend
    ys = [(-.48, .92), (-.36, 1.12), (-.34, .95), (-.20, 1.10), (-.18, .93), (-.03, 1.14), (-.01, .96), (.13, 1.10), (.15, .94), (.30, 1.12), (.34, .9)]
    b1 = tube([(y, k, 0, 0) for y, k in ys], .105)
    b2 = boite(.10, -.52, .13, .03, .34, .11, Matrix.Rotation(.45, 3, "X")); b3 = boite(.10, -.76, .27, .03, .26, .09, Matrix.Rotation(.75, 3, "X"))
    objet(NOM + "_Bande", *reunir(b1, b2, b3), p, scene)
    for o in p.children: print(o.name, sum(len(q.vertices) - 2 for q in o.data.polygons), "triangles")
    return p


def exporter(dossier):
    d = Path(dossier); d.mkdir(parents=True, exist_ok=True); p = bpy.data.objects[NOM]
    garde = p.matrix_basis.copy(); act = p.animation_data.action if p.animation_data else None
    if act: p.animation_data.action = None
    p.matrix_basis = Matrix(); bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT"); cotes = {}
    for o in p.children:
        o.select_set(True); c = [Vector(x) for x in o.bound_box]
        lo = [min(v[i] for v in c) for i in range(3)]; hi = [max(v[i] for v in c) for i in range(3)]
        cotes[o.name] = dict(centre=[(a + b) / 2 for a, b in zip(lo, hi)], taille=[b - a for a, b in zip(lo, hi)])
    bpy.ops.export_scene.fbx(filepath=str(d / f"{NOM}.fbx"), use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_NONE",
                             axis_forward="-Z", axis_up="Y", object_types={"MESH"}, bake_anim=False)
    (d / f"{NOM}.json").write_text(json.dumps(cotes, indent=1), encoding="utf-8")
    p.matrix_basis = garde
    if act: p.animation_data.action = act
