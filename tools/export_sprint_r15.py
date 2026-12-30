import bpy as b, os
d=b.data
from pathlib import Path
import sys
from mathutils import Matrix, Vector

project = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(project / "tools"))
from r6_vers_r15 import pose_xml, ref

rig = d.objects["__Rig"]
# « Sprint R15 V6 » -> SprintV6 : l'action active du rig donne le nom du fichier
name = "Sprint" + rig.animation_data.action.name.split()[-1]
scene = b.context.scene
basis = Matrix(((1,0,0),(0,0,1),(0,-1,0)))
parts = [p for p in rig.pose.bones if p.name in d.objects]
assert len(parts) == 15
print("Os",len(rig.pose.bones),"Pieces",len(parts))

def export_joint(p):
    # Le repère de repos de chaque os du rig TK-DZ est différent.
    axes = basis @ p.bone.matrix_local.to_3x3()
    local = p.matrix_basis
    children = ''.join(export_joint(child) for child in parts if child.parent == p)
    return pose_xml(p.name, list(axes @ local.translation),
                    axes @ local.to_3x3() @ axes.transposed(), children)

frames = []
for i in range(41):
    scene.frame_set(i+1)
    for p in parts:
        parent = p.parent
        rest = parent.bone.matrix_local.inverted() @ p.bone.matrix_local
        expected = parent.matrix @ rest @ p.matrix_basis
        assert max(abs(v) for row in expected-p.matrix for v in row) < .0001, p.name
    lower = export_joint(rig.pose.bones["LowerTorso"])
    root = pose_xml("HumanoidRootPart", [0,0,0], Matrix.Identity(3), lower)
    assert root.count('class="Pose"') == 16
    ref[0] += 1
    frames.append(f'<Item class="Keyframe" referent="RBX{ref[0]}"><Properties>'
                  f'<float name="Time">{i/60:.8f}</float></Properties>{root}</Item>')

xml = ('<roblox version="4"><Item class="KeyframeSequence" referent="RBX0"><Properties>'
       f'<string name="Name">{name}</string><bool name="Loop">true</bool>'
       '<token name="Priority">1</token></Properties>' + ''.join(frames) + '</Item></roblox>')
Path(os.environ["TEMP"],f"{name}.rbxmx").write_text(xml, encoding="utf-8")
print(len(xml),len(frames))
