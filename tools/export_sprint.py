import bpy as b, os
d=b.data
from pathlib import Path
import sys
from mathutils import Matrix, Vector

name = Path(d.filepath).stem.replace("_", "")
assert name in ("SprintV2", "SprintV3")
project = Path(d.filepath).parent.parent
sys.path.insert(0, str(project / "tools"))
from r6_vers_r15 import pose_xml, ref

rig = d.objects["Hybride R6 R15"]
scene = b.context.scene
basis = Matrix(((1,0,0),(0,0,1),(0,-1,0)))
identity = Matrix.Identity(3)
zero = Vector((0,0,0))

def joint(name, children="", rot=identity, pos=zero):
    return pose_xml(name, list(basis @ pos), basis @ rot @ basis.transposed(), children)

def rotation(name):
    return rig.pose.bones[name].matrix_basis.to_3x3()

frames = []
for i in range(41):
    scene.frame_set(i+1)
    torso = rotation("Torso")
    arms = ""
    legs = ""
    for side in ("Left","Right"):
        arm = side+"Arm"
        arms += joint(side+"UpperArm", joint(side+"LowerArm", joint(side+"Hand")),
                      rotation(arm), rig.pose.bones[arm].location)
        # Compenser la rotation du bassin R15 pour conserver les appuis du rig hybride.
        hip = Vector((-.5 if side=="Left" else .5,0,0))
        foot = joint(side+"Foot", rot=rotation(side+"Foot"))
        knee = joint(side+"LowerLeg", foot, rotation(side+"LowerLeg"))
        legs += joint(side+"UpperLeg", knee, torso.transposed() @ rotation(side+"UpperLeg"),
                      torso.transposed() @ (hip + rig.pose.bones[side+"UpperLeg"].location) - hip)
    chest = joint("UpperTorso", joint("Head", rot=rotation("Head")) + arms)
    lower = joint("LowerTorso", chest+legs, torso, rig.pose.bones["Pelvis"].location)
    root = joint("HumanoidRootPart",lower)
    ref[0] += 1
    frames.append(f'<Item class="Keyframe" referent="RBX{ref[0]}"><Properties>'
                  f'<float name="Time">{i/60:.8f}</float></Properties>{root}</Item>')

xml = ('<roblox version="4"><Item class="KeyframeSequence" referent="RBX0"><Properties>'
       f'<string name="Name">{name}</string><bool name="Loop">true</bool>'
       '<token name="Priority">1</token></Properties>' + ''.join(frames) + '</Item></roblox>')
Path(os.environ["TEMP"],f"{name}.rbxmx").write_text(xml, encoding="utf-8")
print(len(xml),len(frames))
