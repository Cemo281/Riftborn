# Dessine le tourbillon de vent 2D de la course (RunWind) : python tools/vent_tourbillon.py <sortie.png>
import math, random, sys
from PIL import Image, ImageDraw
random.seed(11)
W=H=512; S=4
img=Image.new("RGBA",(W*S,H*S),(0,0,0,0)); d=ImageDraw.Draw(img)

def arcpt(cx,cy,rx,ry,a,tilt):
    return cx+rx*math.cos(a), cy+ry*math.sin(a)+tilt*rx*math.cos(a)

def stroke(cx,cy,rx,ry,a0,a1,thick,color,tilt=-0.15,teeth=0.5):
    n=50; top=[]; bot=[]
    for i in range(n+1):
        t=i/n; a=math.radians(a0+(a1-a0)*t)
        x,y=arcpt(cx,cy,rx,ry,a,tilt); x2,y2=arcpt(cx,cy,rx,ry,a+0.01,tilt)
        L=math.hypot(x2-x,y2-y) or 1; px,py=-(y2-y)/L,(x2-x)/L
        w=thick*(math.sin(math.pi*t)**0.6)*(1.0-0.5*t)  # épais au début, effilé à la fin
        up=w*(1+random.uniform(-0.15,0.15)); dn=w*(1+random.uniform(-0.15,0.15))
        if random.random()<teeth*t: up*=random.uniform(1.6,2.4)  # mèches qui s'échappent vers la fin
        if random.random()<teeth*t*0.6: dn*=random.uniform(1.4,2.0)
        top.append((x+px*up,y+py*up)); bot.append((x-px*dn,y-py*dn))
    d.polygon([(p[0]*S,p[1]*S) for p in top+bot[::-1]],fill=color)

white=(255,255,255,255); back=(215,225,238,170)
# arc au sol
stroke(256,450,235,38,195,345,6,white,tilt=0,teeth=0.15)
stroke(250,462,190,30,205,320,3,back,tilt=0,teeth=0.1)
rows=[400,350,300,252,205,160]
for k,y in enumerate(rows):
    rx=170-abs(k-2.5)*12; ry=26
    # coups de devant (blancs) : un ou deux segments avec un trou
    start=random.uniform(10,40)
    if k%2==0:
        stroke(256,y,rx,ry,start,start+95,20,white)
        stroke(256,y+4,rx*0.95,ry,start+120,start+175,14,white)
    else:
        stroke(256,y,rx,ry,start+150,start+60,19,white)   # dans l'autre sens
        stroke(256,y-3,rx*0.9,ry,start+20,start-40,13,white)
    # coup de derrière (pâle)
    stroke(256,y-12,rx*0.85,ry*0.8,200+random.uniform(-20,20),320+random.uniform(-20,20),10,back)
img=img.resize((W,H),Image.LANCZOS); img.save(sys.argv[1]); print("ok")
