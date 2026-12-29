"""Convertit un .rbxanim R15 (export Blender) en KeyframeSequence .rbxmx publiable, priorité Action.

	python tools/rbxanim_rbxmx.py <entrée.rbxanim> <sortie.rbxmx> <nom> [<suite.rbxanim>]

La suite est collée à la fin (ex. retour en garde) : sa 1re image doit être la dernière de l'entrée.
"""
import json
import sys
import zlib
from xml.sax.saxutils import escape

TREE = {"HumanoidRootPart": ["LowerTorso"], "LowerTorso": ["UpperTorso", "LeftUpperLeg", "RightUpperLeg"],
        "UpperTorso": ["Head", "LeftUpperArm", "RightUpperArm"]}
for side in ("Left", "Right"):
    TREE |= {f"{side}UpperLeg": [f"{side}LowerLeg"], f"{side}LowerLeg": [f"{side}Foot"],
             f"{side}UpperArm": [f"{side}LowerArm"], f"{side}LowerArm": [f"{side}Hand"]}
FIELDS = ["X", "Y", "Z"] + [f"R{r}{c}" for r in range(3) for c in range(3)]
IDENTITY = [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]
refs = iter(range(10**9))


def item(cls, props, children=""):
    return f'<Item class="{cls}" referent="RBX{next(refs)}"><Properties>{props}</Properties>{children}</Item>'


def pose(part, frame):
    values = frame[part][0] if part in frame else IDENTITY
    assert len(values) == 12, part
    cf = "".join(f"<{n}>{v:.6f}</{n}>" for n, v in zip(FIELDS, values))
    return item("Pose", f'<string name="Name">{part}</string><CoordinateFrame name="CFrame">{cf}</CoordinateFrame>'
                '<token name="EasingStyle">0</token><token name="EasingDirection">0</token><float name="Weight">1</float>',
                "".join(pose(child, frame) for child in TREE.get(part, [])))


def load(path):
    return json.loads(zlib.decompress(open(path, "rb").read()))


def main(source, target, name, tail=None):
    data = load(source)
    if tail:
        more, end = load(tail), data["kfs"][-1]
        first = more["kfs"][0]["kf"]
        gap = max(abs(a - b) for part in end["kf"] for a, b in zip(end["kf"][part][0], first[part][0]))
        assert gap < 0.02, f"raccord : écart de {gap:.3f}"
        data["kfs"] += [{"t": end["t"] + k["t"], "kf": k["kf"]} for k in more["kfs"][1:]]
        data["t"] += more["t"]
    known = set(TREE) | {c for children in TREE.values() for c in children}
    for k in data["kfs"]:
        assert set(k["kf"]) <= known, set(k["kf"]) - known
    keys = "".join(item("Keyframe", f'<string name="Name">Keyframe</string><float name="Time">{k["t"]:.6f}</float>',
                        pose("HumanoidRootPart", k["kf"])) for k in data["kfs"])
    root = item("KeyframeSequence", f'<string name="Name">{escape(name)}</string><bool name="Loop">false</bool><token name="Priority">2</token>', keys)
    open(target, "w", encoding="utf-8").write(f'<roblox version="4">{root}</roblox>')
    print(name, len(data["kfs"]), "images", round(data["t"], 3), "s")


main(*sys.argv[1:5])
