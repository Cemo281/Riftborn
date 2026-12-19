"""Exporter le repos hybride vers une KeyframeSequence R15 dans le dossier temporaire."""
import os
import sys
from pathlib import Path

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(bpy.data.filepath).parent.parent / "tools"))
from r6_vers_r15 import pose_xml, ref

scene = bpy.context.scene
bones = bpy.data.objects["Hybride R6 R15"].pose.bones
basis = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
identity = Matrix.Identity(3)


def joint(name, source=None, children=""):
    if source is None:
        return pose_xml(name, [0, 0, 0], identity, children)
    pose = bones[source].matrix_basis
    offset = basis @ pose.translation
    if source == "Torso":
        # Le haut du corps R15 ne possède pas le recouvrement du torse hybride.
        offset.y -= .12
    return pose_xml(name, list(offset),
                    basis @ pose.to_3x3() @ basis.transposed(), children)


frames = []
fps = scene.render.fps / scene.render.fps_base
for i in range(scene.frame_end - scene.frame_start + 2):
    scene.frame_set(scene.frame_start + i)
    upper = joint("Head", "Head")
    legs = ""
    for side in ("Left", "Right"):
        forearm = joint(side+"LowerArm", children=joint(side+"Hand"))
        upper += joint(side+"UpperArm", side+"Arm", forearm)
        foot = joint(side+"Foot", side+"Foot")
        knee = joint(side+"LowerLeg", side+"LowerLeg", foot)
        legs += joint(side+"UpperLeg", side+"UpperLeg", knee)
    torso = joint("UpperTorso", "Torso", upper)
    pelvis = joint("LowerTorso", "Pelvis", torso+legs)
    root = joint("HumanoidRootPart", children=pelvis)
    assert root.count('class="Pose"') == 16
    ref[0] += 1
    frames.append(f'<Item class="Keyframe" referent="RBX{ref[0]}"><Properties>'
                  f'<float name="Time">{i/fps:.8f}</float></Properties>{root}</Item>')

xml = ('<roblox version="4"><Item class="KeyframeSequence" referent="RBX0"><Properties>'
       '<string name="Name">ReposHybride</string><bool name="Loop">true</bool>'
       '<token name="Priority">0</token></Properties>' + ''.join(frames) + '</Item></roblox>')
Path(os.environ["TEMP"], "ReposHybride.rbxmx").write_text(xml, encoding="utf-8")
print(len(frames), (len(frames)-1)/fps)
