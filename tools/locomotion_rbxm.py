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
def limb(swing,inward=0,forward=0,up=0,out=0):return dict(swing=swing,inward=inward,forward=forward,up=up,out=out)
def walk(p):
    s=math.sin(p)
    return dict(lean=3,roll=4*s,yaw=5*s,bob=0.08*math.cos(2*p),forward=0,headUp=0,headYaw=-2.5*s,
        rightArm=limb(-18*s,4),leftArm=limb(18*s,4),rightLeg=limb(28*s,-3),leftLeg=limb(-28*s,-3))
FR=9
LEAN=[32,40,45,47,50,50,48,45,38]
BOB=[0.1,0,-0.1,-0.15,-0.2,-0.2,-0.15,-0.05,0.05]
LF=[-10,10,25,38,50,60,56,45,20]
LB=[-15,-40,-85,-98,-88,-80,-75,-72,-65]
AF=[10,80,90,92,92,92,90,85,55]
AB=[-15,-100,-112,-116,-118,-116,-112,-108,-80]
SINK=0.4
CYC=dict(lean=LEAN+LEAN,bob=BOB+BOB,rightLeg=LF+LB,leftLeg=LB+LF,rightArm=AB+AF,leftArm=AF+AB)
def smooth(keys,u):
    n=len(keys); i=math.floor(u); t=u-i
    k=lambda j:keys[j%n]
    p0,p1,p2,p3=k(i-1),k(i),k(i+1),k(i+2)
    return 0.5*(2*p1+(p2-p0)*t+(2*p0-5*p1+4*p2-p3)*t*t+(3*p1-p0-3*p2+p3)*t*t*t)
def clamp(x):return max(0,min(1,x))
def run(p):
    u=p/(2*math.pi)*2*FR
    lean=smooth(CYC["lean"],u)
    def shifted(sw,inw,wf,wu,out):
        a=math.radians(lean)
        return limb(sw,inw,wf*math.cos(a)-wu*math.sin(a),wf*math.sin(a)+wu*math.cos(a),out)
    def leg(keys):
        a=smooth(keys,u); fr=clamp((a+70)/120); bk=1-fr
        l=shifted(lean+a,0,0.5*fr-0.6*bk,-0.15*fr+0.1*bk,0)
        l['up']+=SINK
        return l
    def arm(keys):
        a=smooth(keys,u); fr=clamp((a+110)/200); bk=1-fr
        return shifted(lean+a,30*fr-5,0.55*fr-0.7*bk,0.05*fr+0.75*bk,-0.45*fr+0.1*bk)
    return dict(lean=lean,roll=0,yaw=0,bob=smooth(CYC["bob"],u)-SINK*math.cos(math.radians(lean)),forward=0.15-SINK*math.sin(math.radians(lean)),headUp=lean+3,headYaw=0,
      rightArm=arm(CYC["rightArm"]),leftArm=arm(CYC["leftArm"]),rightLeg=leg(CYC["rightLeg"]),leftLeg=leg(CYC["leftLeg"]))
CYCLES={"walk":(1.0,walk,24),"run":(0.6,run,36)}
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
for name,(dur,fn,SAMPLES) in CYCLES.items():
    kfs=[]
    for i in range(SAMPLES+1):
        t=i/SAMPLES; j=joints(fn(t*2*math.pi))
        torso=pose("Torso",j["Torso"],[pose(n,j[n]) for n in ["Head","Right Arm","Left Arm","Right Leg","Left Leg"]])
        kfs.append({"Name":"Keyframe","ClassName":"Keyframe","Properties":{"Time":{"Float32":t*dur}},"Children":[pose("HumanoidRootPart",cf([0,0,0],[[1,0,0],[0,1,0],[0,0,1]]),[torso])]})
    json.dump({"ClassName":"KeyframeSequence","Properties":{"Loop":True,"Priority":{"Enum":1}},"Children":kfs},open(os.path.join(OUT,f"Riftborn_{name}.model.json"),"w"))
    json.dump({"name":f"Riftborn_{name}","tree":{"$path":f"Riftborn_{name}.model.json"}},open(os.path.join(OUT,f"{name}.project.json"),"w"))
    print(name,len(kfs))
