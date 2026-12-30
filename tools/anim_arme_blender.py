"""Aperçu d'un combo d'arme dans le Blender ouvert, sur le rig R15 « __Rig » de marche-epee.blend.

Crée une scène à part (rig copié, scènes existantes intactes) et y joue l'enchaînement complet :
    ns = {"__file__": chemin}; exec(compile(open(chemin, encoding="utf-8").read(), chemin, "exec"), ns)
    ns["apercu"]("Combo Epee", "combo_epee_r15", arme="Epee_Emoussee")
"""
import importlib
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import anim_arme_r15 as moteur


def scene_apercu(nom):
    s = bpy.data.scenes.get(nom)
    if s:
        return s, s["rig"]
    s = bpy.data.scenes.new(nom)
    src = bpy.data.objects["__Rig"]; rig = src.copy(); rig.animation_data_clear(); rig.name = nom + " Rig"
    s.collection.objects.link(rig)
    for p in moteur.PARTS:
        o = bpy.data.objects[p].copy(); o.name = f"{nom} {p}"; o.animation_data_clear(); s.collection.objects.link(o)
        for c in o.constraints:
            if c.target == src: c.target = rig
    for b in rig.pose.bones:
        for c in b.constraints: c.mute = True
        b.matrix_basis = Matrix()
    rig.hide_viewport = False; rig.hide_render = True
    m = bpy.data.meshes.new(nom + " Sol"); v = []; f = []
    for i in range(-8, 14):  # bandes : on voit si un pied glisse
        n = len(v); v += [(-7, i, 0), (7, i, 0), (7, i + .06, 0), (-7, i + .06, 0)]; f.append((n, n + 1, n + 2, n + 3))
    m.from_pydata(v, [], f); sol = bpy.data.objects.new(nom + " Sol", m); s.collection.objects.link(sol)
    mat = bpy.data.materials.new(nom + " Sol"); mat.diffuse_color = (.25, .2, .45, 1); m.materials.append(mat)
    for n, pos, cib in (("Devant", (6.5, 13, 5), (0, 2.6, 2.6)), ("Profil", (15, 3, 3.6), (0, 3, 2.7)), ("Joueur", (2, -9.5, 7), (0, 4.5, 2.4))):
        cam = bpy.data.objects.new(f"{nom} {n}", bpy.data.cameras.new(f"{nom} {n}")); cam.location = pos
        cam.rotation_euler = (Vector(cib) - Vector(pos)).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = 42
        suit = cam.constraints.new("COPY_LOCATION"); suit.target = rig; suit.use_x = suit.use_z = False; suit.use_offset = True  # suit l'avancée
        s.collection.objects.link(cam)
    s.camera = bpy.data.objects[nom + " Devant"]
    s.render.engine = "BLENDER_WORKBENCH"; s.render.fps = 60; s.render.resolution_x = s.render.resolution_y = 720
    sh = s.display.shading; sh.light = "STUDIO"; sh.color_type = "MATERIAL"; sh.show_shadows = True; sh.show_cavity = True
    sh.background_type = "VIEWPORT"; sh.background_color = (.07, .06, .12)
    s["rig"] = rig
    return s, rig


def apercu(nom, module, arme=None):
    importlib.reload(moteur); C = importlib.import_module(module); importlib.reload(C)
    s, rig = scene_apercu(nom)
    bpy.context.window.scene = s
    a = bpy.data.actions.get(nom)
    if a: bpy.data.actions.remove(a)
    rig.animation_data_create(); rig.animation_data.action = bpy.data.actions.new(nom); rig.animation_data.action.use_fake_user = True
    base = bpy.data.objects["__Rig"].location.copy()
    ax = {p: np.array(rig.pose.bones[p].bone.matrix_local.to_3x3()) for p in moteur.PARTS}
    f, sol, prec, reperes = 1, 0.0, {}, []
    coups = C.tout(); s.timeline_markers.clear(); pointes = {}
    for n, (titre, poses, elan, traine) in enumerate(coups):
        fin = getattr(C, "LIENS", {}).get(titre, C.LIEN) if n < len(coups) - 1 else len(poses) - 1
        s.timeline_markers.new(f"coup {n + 1}", frame=f)
        for i in range(fin if n < len(coups) - 1 else fin + 1):
            o = poses[i]; L = moteur.locales(o)
            for p, (R, d) in L.items():
                b = rig.pose.bones[p]; b.rotation_mode = "QUATERNION"
                q = Matrix((ax[p].T @ R @ ax[p]).tolist()).to_quaternion()
                if p in prec: q.make_compatible(prec[p])
                prec[p] = q; b.rotation_quaternion = q
                par = moteur.PARTS[p]
                b.location = Vector(ax[p].T @ d)
                b.keyframe_insert("rotation_quaternion", frame=f); b.keyframe_insert("location", frame=f)
            rig.location = base + Vector((0, sol + o["_av"], 0)); rig.keyframe_insert("location", frame=f)
            if arme and arme in bpy.data.objects:
                ob = bpy.data.objects[arme]
                if ob.name not in s.objects: s.collection.objects.link(ob)
                ob.rotation_mode = "QUATERNION"; bpy.context.view_layer.update()
                h = rig.matrix_world @ rig.pose.bones["RightHand"].matrix
                M = np.array(h.to_3x3()) @ ax["RightHand"].T  # orientation de la main dans le monde
                ob.location = h.translation + Vector(M @ np.array([0, 0, -.27])); ob.rotation_quaternion = Matrix(M.tolist()).to_quaternion()
                ob.keyframe_insert("location", frame=f); ob.keyframe_insert("rotation_quaternion", frame=f)
            f += 1
        sol += elan[0]
    s.frame_start, s.frame_end = 1, f - 1
    print("images", f - 1)
