"""Outils du rig R6 du projet (blender/rig_r6.blend), à lancer DANS Blender.

Toute animation et toute modélisation partent d'une copie de ce rig (tools/nouveau_blend.ps1).
Garder l'exécution automatique des scripts désactivée : le rig s'anime sans ses 5 scripts
(ils ne servent qu'à son panneau d'apparence).

Le rig (deux armatures) :
- __PrimaryArmature : les contrôles qu'on anime. Avant du personnage = +Y.
    Torse (penché, rebond) : LowerTorso-FK    Bras (FK) : LeftUpperArm / RightUpperArm
    Pieds (IK) : LeftLeg-IK / RightLeg-IK      Corps entier : MasterControl (les pieds le suivent)
    Regard : LookToPoint                       Mains en IK : Left/RightArm_GrabPoint (IK des bras à 0 par défaut)
- InternalArmature : une pièce R6 par os (HumanoidRootPart, Torso, Head, Left/Right Arm, Left/Right Leg),
  qui suit les contrôles par contraintes. C'est elle qu'on exporte vers Roblox.

Export d'une animation vers Roblox :
  1. Dans Blender : exec(open(r"<projet>/tools/blender_r6.py", encoding="utf-8").read())
                    exporter_poses(r"<dossier>/marche.json")          # images de la scène, ou debut=/fin=
  2. python tools/blender_r6_rbxmx.py <dossier>/marche.json <dossier> Marche --loop --priority 1
  3. Publier le .rbxmx par Open Cloud (voir le skill riftborn-dev).
Pour une boucle, garder la dernière image (identique à la première) : Roblox repart à 0 juste après
la dernière clé, sans transition. Sans elle, le passage de 59 à 0 donne un à-coup à chaque cycle.
"""
import json
from pathlib import Path

import bpy

RIG = Path(__file__).resolve().parents[1] / "blender" / "rig_r6.blend" if "__file__" in globals() \
    else Path(r"C:\Users\alice\Documents\Roblox\Riftborn\blender\rig_r6.blend")
PIECES = ("HumanoidRootPart", "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg")


def armatures(scene=None):
    """(contrôles, pièces) : __PrimaryArmature et InternalArmature de la scène (suffixes .001 acceptés)."""
    scene = scene or bpy.context.scene
    arms = [o for o in scene.objects if o.type == "ARMATURE"]
    prim = next(o for o in arms if o.name.startswith("__PrimaryArmature"))
    interne = next(o for o in arms if o.name.startswith("InternalArmature"))
    return prim, interne


def _matrices(interne):
    return {p: [list(r) for r in (interne.matrix_world @ interne.pose.bones[p].matrix)] for p in PIECES}


def exporter_poses(chemin, debut=None, fin=None, scene=None):
    """Écrit le JSON attendu par tools/blender_r6_rbxmx.py : fps, pose de repos, une matrice par pièce et par image."""
    scene = scene or bpy.context.scene
    prim, interne = armatures(scene)
    debut = scene.frame_start if debut is None else debut
    fin = scene.frame_end if fin is None else fin
    courant, mode = scene.frame_current, prim.data.pose_position
    try:
        prim.data.pose_position = "REST"          # contrôles au repos : les pièces suivent
        bpy.context.view_layer.update()
        repos = _matrices(interne)
        prim.data.pose_position = mode
        images = {}
        for f in range(debut, fin + 1):
            scene.frame_set(f)
            images[str(f)] = _matrices(interne)
    finally:
        prim.data.pose_position = mode
        scene.frame_set(courant)
    fps = scene.render.fps / scene.render.fps_base
    Path(chemin).parent.mkdir(parents=True, exist_ok=True)
    Path(chemin).write_text(json.dumps({"fps": fps, "rest": repos, "frames": images}), encoding="utf-8")
    print(f"{chemin} : images {debut} à {fin}, {fps:g} i/s")
    return chemin
