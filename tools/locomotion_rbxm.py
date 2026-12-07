"""
Construit les animations de marche et de course (T2b.10) en .rbxm, pour les publier par Open Cloud.

Copie en Python des poses de src/client/Controllers/LocomotionAnimations.luau :
toute modification des poses doit être faite AUX DEUX ENDROITS.
Après publication, comparer dans Studio l'animation publiée à LocomotionAnimations.build(nom).

Usage (depuis le dossier Riftborn, pour que rokit trouve rojo) :
    python tools/locomotion_rbxm.py <dossier de sortie>
puis, pour chaque nom (walk, run) :
    rojo build <dossier>/<nom>.project.json -o C:/Users/alice/Documents/Roblox/Riftborn-animations/Riftborn_<nom>_vN.rbxm
"""
import math, json, sys, os
SAMPLES=24
def limb(swing,inward=0,forward=0,up=0,out=0):return dict(swing=swing,inward=inward,forward=forward,up=up,out=out)
def snap(x,p):return math.copysign(abs(x)**p,x) if x!=0 else 0.0
def walk(p):
    s=math.sin(p)
    return dict(lean=3,roll=4*s,yaw=5*s,bob=0.08*math.cos(2*p),forward=0,headUp=0,headYaw=-2.5*s,
        rightArm=limb(-18*s,4),leftArm=limb(18*s,4),rightLeg=limb(28*s,-3),leftLeg=limb(-28*s,-3))
RL=40
def run(p):
    s=math.sin(p); f=snap(s,0.6); rF=max(f,0); lF=max(-f,0); spread=abs(f)
    a=snap(math.sin(p-0.35),0.6); rA=max(-a,0); lA=max(a,0)
    lc=-25+RL; ac=5+RL
    return dict(lean=RL+4*math.cos(2*p),roll=5*s,yaw=-16*a,bob=-0.15+0.05*spread,forward=0.15,headUp=RL+2,headYaw=8*a,
      rightArm=limb(ac-88*a,30*rA-5,0.35*rA-0.2*lA,0.25*rA+0.15*lA,-0.45*rA),
      leftArm=limb(ac+88*a,30*lA-5,0.35*lA-0.2*rA,0.25*lA+0.15*rA,-0.45*lA),
      rightLeg=limb(lc+55*f,0,0.3*rF-0.15*lF+0.15,0.45*rF,0),
      leftLeg=limb(lc-55*f,0,0.3*lF-0.15*rF+0.15,0.45*lF,0))
CYCLES={"walk":(1.0,walk),"run":(0.5,run)}
def rx(a):c,s=math.cos(a),math.sin(a);return [[1,0,0],[0,c,-s],[0,s,c]]
def ry(a):c,s=math.cos(a),math.sin(a);return [[c,0,s],[0,1,0],[-s,0,c]]
def rz(a):c,s=math.cos(a),math.sin(a);return [[c,-s,0],[s,c,0],[0,0,1]]
def mul(A,B):return [[sum(A[i][k]*B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
def ang(x,y,z):return mul(mul(rx(x),ry(y)),rz(z))
r=math.radians
def cf(pos,R):return {"CFrame":{"position":pos,"orientation":R}}
def limbcf(l,right):
    side=1 if right else -1
    R=mul(ry(r(side*l["inward"])),ang(r(l["inward"]),0,r(side*l["swing"])))
    return cf([side*l["forward"],l["up"],l["out"]],R)
def joints(b):
    return {"Torso":cf([0,-b["forward"],b["bob"]],ang(r(b["lean"]),r(b["roll"]),r(b["yaw"]))),
      "Head":cf([0,0,0],ang(r(-b["headUp"]),0,r(b["headYaw"]))),
      "Right Arm":limbcf(b["rightArm"],True),"Left Arm":limbcf(b["leftArm"],False),
      "Right Leg":limbcf(b["rightLeg"],True),"Left Leg":limbcf(b["leftLeg"],False)}
def pose(n,c,ch=None):
    d={"Name":n,"ClassName":"Pose","Properties":{"CFrame":c,"EasingStyle":{"Enum":0},"EasingDirection":{"Enum":0}}}
    if ch:d["Children"]=ch
    return d
OUT=sys.argv[1]
os.makedirs(OUT,exist_ok=True)
for name,(dur,fn) in CYCLES.items():
    kfs=[]
    for i in range(SAMPLES+1):
        t=i/SAMPLES; j=joints(fn(t*2*math.pi))
        torso=pose("Torso",j["Torso"],[pose(n,j[n]) for n in ["Head","Right Arm","Left Arm","Right Leg","Left Leg"]])
        kfs.append({"Name":"Keyframe","ClassName":"Keyframe","Properties":{"Time":{"Float32":t*dur}},"Children":[pose("HumanoidRootPart",cf([0,0,0],[[1,0,0],[0,1,0],[0,0,1]]),[torso])]})
    json.dump({"ClassName":"KeyframeSequence","Properties":{"Loop":True,"Priority":{"Enum":1}},"Children":kfs},open(os.path.join(OUT,f"Riftborn_{name}.model.json"),"w"))
    json.dump({"name":f"Riftborn_{name}","tree":{"$path":f"Riftborn_{name}.model.json"}},open(os.path.join(OUT,f"{name}.project.json"),"w"))
    print(name,len(kfs))
