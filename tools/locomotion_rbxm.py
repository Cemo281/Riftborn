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
def walk(p):
    s=math.sin(p)
    return dict(lean=3,roll=4*s,yaw=5*s,bob=0.08*math.cos(2*p),forward=0,headUp=0,headYaw=-2.5*s,
        rightArm=limb(-18*s,4),leftArm=limb(18*s,4),rightLeg=limb(28*s,-3),leftLeg=limb(-28*s,-3))
RL=45
SHARP=1.3
ARM_LAG=0.3
SINK=0.7
def stride(p):
    return math.tanh(SHARP*math.sin(p))/math.tanh(SHARP),(p%math.pi)/math.pi
def held(w,d,b0,b1,f0,f1):
    b=b0+(b1-b0)*d; fr=f0+(f1-f0)*d
    return b+(fr-b)*w
def run(p):
    f,d=stride(p); fa,da=stride(p-ARM_LAG)
    rL=(f+1)/2; lL=1-rL; lA=(fa+1)/2; rA=1-lA; hold=abs(f)
    lean=RL-4*(1-hold)
    def shifted(sw,inw,wf,wu,out):
        a=math.radians(lean)
        return limb(sw,inw,wf*math.cos(a)-wu*math.sin(a),wf*math.sin(a)+wu*math.cos(a),out)
    def leg(fr):
        bk=1-fr
        l=shifted(RL+held(fr,d,-65,-98,22,54),0,0.35*fr-0.7*bk,-0.15*fr+0.35*bk,0)
        l['up']+=SINK
        return l
    def arm(fr):
        bk=1-fr
        return shifted(RL+held(fr,da,-95,-112,86,104),30*fr-5,0.6*fr-0.3*bk,-0.5*fr+0.95*bk,-0.45*fr+0.1*bk)
    return dict(lean=lean,roll=4*f,yaw=8*fa,bob=-0.2+0.25*hold-SINK*math.cos(math.radians(lean)),forward=0.15-SINK*math.sin(math.radians(lean)),headUp=RL+3,headYaw=-4*fa,
      rightArm=arm(rA),leftArm=arm(lA),rightLeg=leg(rL),leftLeg=leg(lL))
CYCLES={"walk":(1.0,walk),"run":(0.6,run)}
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
