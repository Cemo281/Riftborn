"""Plan manuel. python tools/map/plan_nexus.py (Pillow)."""
from pathlib import Path
from math import dist
from random import Random
import json
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).parent
DOC = HERE.parents[1] / 'docs'
colors = dict(Sol='78828E', Trottoir='ADB7BF', Route='364454', Passage='76C3BF',
              Habitat='526E89', Commerce='D89557', Industrie='985D51', Station='F1C641',
              Gare='705D98', Portail='C08AFB', Place='CEC4AB', Spawn='39F5BF',
              Repere='FAF3DD', Metal='324055', Marque='DEDCCB')
parts = []


def box(k, x, z, X, Z, h, y=0, name='', face=''):
    assert X > x and Z > z and h > 0
    parts.append([k, x, z, X, Z, h, y, name or k, face])


box('Sol', -300, -300, 300, 300, 2, -2)
# axe, début, fin, largeur roulable, trottoir
vertical = [(-10,-86,300,34,6), (-122,-300,148,20,5), (-218,-194,300,14,4),
            (100,-74,148,20,5), (213,-300,239,16,5),
            (-97,148,300,12,4), (173,148,300,12,4), (110,-300,-74,14,4)]
horizontal = [(51,-300,300,20,5), (-74,-218,300,16,4), (-194,-300,-122,18,5),
              (-226,-122,213,14,4), (148,-300,213,16,4), (239,-218,300,14,4)]
# Découper les bordures aux intersections.
for flip, roads, cross in [(False,vertical,horizontal),(True,horizontal,vertical)]:
    for a,b,c,w,t in roads:
        def strip(l,r,u,v,k,h=.12):
            if v > u:
                box(k, *((u,l,v,r) if flip else (l,u,r,v)), h)
        gaps = sorted((i-j/2,i+j/2) for i,s,e,j,_ in cross if s <= a <= e and b <= i <= c)
        lo,hi = a-w/2,a+w/2
        strip(lo,hi,b,c,'Route',.06 if flip else .05)
        last = b
        for start,end in gaps+[(c,c)]:
            for l,r in [(lo-t,lo),(hi,hi+t)]:
                strip(l,r,last,start,'Trottoir',.36)
            if w >= 18:
                for p in range(int(last)+10,int(start)-10,15):
                    strip(a-.22,a+.22,p,p+6,'Marque')
                if start < c and start-last > 35:
                    for p in range(int(lo)+1,int(hi)-1,3):
                        strip(p,p+1.6,start-7,start-2,'Marque')
            last = max(b,end)

# Passage des bains, traverse des ateliers, venelles des cours.
for rect in [(13,17,85,26),(-159,-11,-137,-3),(-107,-11,-33,-3),(115,87,200,95),
             (73,66,81,136),(-176,66,-168,136),(64,160,72,228),
             (13,188,71,196),(143,-194,151,-86),(-207,-136,-137,-128),
             (226,116,300,124),(-207,201,-107,209)]:
    box('Passage',*rect,.09)
box('Place',13,-4,54,36,.18)
box('Place',54,12,65,36,.18)
box('Place',77,166,135,224,.2,0,'Cour')
box('Place',-205,69,-141,123,.2,0,'Kuzu')
box('Place',-206,-35,-138,32,.16,0,'Quai')
box('Spawn',27,19,33,25,.25,0,'PlayerSpawn')
box('Repere',34,0,50,12,1,0,'Fontaine')
box('Repere',39,4,44,9,13,1,'Fondateur')
box('Repere',39,4,42,7,3,14)
box('Station',126,0,144,36,32,0,'Boutique','O')
box('Station',-201,-29,-167,15,19,0,'Forge','E')
box('Industrie',-189,-19,-183,-13,70,19,'Cheminee')
box('Industrie',-198,-19,-192,-13,56,19,'Cheminee')
box('Station',-163,82,-145,95,10,0,'Dechetterie','N')
box('Industrie',-204,91,-182,121,13)
box('Industrie',-163,102,-142,122,8)
box('Station',-167,-12,-164,-2,3.4,0,'GuichetForge')
box('Station',123,12,126,22,3.4,0,'GuichetBoutique')
for x in [94,102,110,118,106]:
    z = 195 if x == 106 else 179
    box('Station',x-1,z-1,x+1,z+1,5,0,'Mannequin')

# Hall ferroviaire, quatre travées, accès latéraux et grand escalier à palier.
box('Gare',-105,-212,85,-131,6)
box('Gare',-105,-212,85,-179,36,6)
box('Gare',-105,-179,85,-133,3,42)
for x in [-102,-56,-12,32,78]:
    box('Gare',x,-140,x+4,-134,36,6)
for x,id in zip([-76,-32,12,56],['TempleGele','VilleEnvahie','NeoShibuya','CoeurDeLaFaille']):
    box('Portail',x-10,-162,x+10,-159,21,6,id,'S')
    box('Portail',x-8,-156,x+8,-140,.18,6,'Zone'+id)
for x,w in [(-25,30),(-96,12),(62,12)]:
    for i in range(12):
        z = -86-i*2.2-(18.6 if i >= 6 else 0)
        box('Gare',x,z-2.2,x+w,z,(i+1)/2)
    box('Gare',x,-117.8,x+w,-99.2,3)

# Alignements manuels. Les largeurs sont mesurées depuis le premier pignon.
# Un espace négatif réserve une venelle. N/S = façade parallèle à X.
def row(face,x,z,depth,heights,kind='Habitat'):
    for width,h in heights:
        dx,dz = (abs(width),depth) if face in 'NS' else (depth,abs(width))
        if width > 0:
            box(kind,x,z,x+dx,z+dz,h,0,'',face)
        if face in 'NS':
            x += dx
        else:
            z += dz


def front(face,x,z,d,s,k='Habitat'):
    row(face,x,z,d,[tuple(map(int,p.split('/'))) for p in s.split()],k)


# Vieux centre et marché. Décrochement volontaire derrière la fontaine.
front('N',15,-61,24,'28/44 21/32 -9/0 18/52')
front('O',16,-36,20,'26/28')
front('E',66,-31,18,'22/47 25/32','Commerce')
front('S',66,27,12,'18/20','Commerce')
front('N',117,-60,26,'35/31 -8/0 38/54')
front('O',116,-26,24,'18/44')
front('E',177,-32,22,'28/46 22/55 -8/0 12/24')
front('S',144,10,26,'24/43','Commerce')
front('N',14,68,31,'23/30 34/46','Commerce')
front('O',15,107,27,'26/51')
front('S',42,109,26,'26/39')
front('E',81,68,6,'32/15 -9/0 24/19','Commerce')
front('N',116,67,18,'28/29 21/48 -8/0 25/36','Commerce')
front('S',117,97,37,'26/42 32/62 20/37')
front('N',228,68,37,'36/40 32/56')
front('S',228,126,33,'29/42 37/34')
front('S',227,9,26,'25/40 24/24 20/38','Commerce')
front('N',228,-60,38,'32/53 -8/0 28/33')
# Logements ouvriers et docks
front('N',-105,-60,35,'35/33 26/45','Industrie')
front('S',-104,0,36,'22/48 28/30 19/39')
front('N',-105,68,27,'25/45 -8/0 37/32','Commerce')
front('S',-104,104,30,'36/33 34/51')
front('N',-206,-61,23,'39/22 27/30','Industrie')
front('S',-205,19,16,'28/17','Industrie')
front('S',-205,125,10,'26/22 -12/0 26/21','Industrie')
front('O',-205,-178,32,'41/20','Industrie')
front('E',-164,-177,25,'40/36')
front('S',-205,-125,37,'30/26 36/18','Industrie')
front('E',-296,-177,55,'38/23 40/18 -9/0 48/26','Industrie')
front('E',-296,-32,61,'28/23 40/17','Industrie')
front('N',-295,69,55,'34/23 30/41','Industrie')
# Arrière-gare et emprises du viaduc
front('N',-77,-128,30,'23/22 19/32','Commerce')
front('S',12,-124,33,'22/27 21/40')
front('O',123,-211,19,'44/42 36/57 32/35')
front('E',153,-210,45,'37/32 -8/0 44/28 31/40')
front('O',228,-295,64,'47/65 36/43 -10/0 55/48 52/60')
front('S',-296,-293,82,'56/41 43/28 -10/0 45/38','Industrie')
front('S',-105,-296,56,'40/47 39/60 -9/0 52/55 43/37 -9/0 46/54 42/34 32/44')
# Bas-fonds
front('N',16,162,20,'21/29 -9/0 17/37')
front('S',16,205,20,'29/22 18/48')
front('O',16,253,21,'19/46 22/35')
front('N',78,161,5,'20/13 -14/0 22/15','Industrie')
front('O',137,161,22,'28/49 -8/0 28/34')
front('N',186,163,28,'29/42 22/55 -8/0 24/33 22/51')
front('S',186,199,26,'20/46 31/34 30/52 27/38')
front('N',-85,162,23,'21/41 30/58')
front('S',-85,192,33,'28/53 22/42')
front('N',-206,162,37,'26/51 20/36 -8/0 30/29 14/48')
front('S',-206,210,16,'22/39 24/47 26/52 22/33')
front('E',-296,163,57,'44/39 -9/0 32/50 46/37')
front('N',-206,253,42,'24/43 24/51 -8/0 21/40 25/30')
front('N',-85,252,44,'20/43 31/32')
front('N',46,253,43,'22/41 29/57 -8/0 22/37 30/32')
front('N',186,253,42,'24/37 25/58 29/39 28/43')
# Passerelles, surélévations et escalier de la cour
box('Metal',63,177,76,182,1,12)
box('Metal',152,184,158,201,1,17)
box('Habitat',47,166,61,180,8,37)
box('Habitat',141,166,155,183,10,49)
for i in range(24):
    box('Metal',72,201-i,76,202-i,(i+1)*.5)

# Quatre rues transversales raccordées aux angles, puis trois rangs de bâti.
rng = Random(11)
colors.update(Faubourg='506780', Tours='425976', Horizon='71849D')
parts[0][1:5] = [-560,-560,560,560]
for side in range(4):
    def edge(k,a,b,c,d,h,y=0):
        for _ in range(side):
            a,b,c,d = -d,a,-b,c
        box(k,a,b,c,d,h,y)

    edge('Route',-300,300,318,318,.05)
    edge('Trottoir',-318,318,325,325,.36)
    for layer,(inner,outer,low,high,k) in enumerate([
            (325,358,24,61,'Faubourg'), (368,415,59,114,'Tours'),
            (436,509,94,171,'Horizon')]):
        a = -inner
        while a < outer:
            c = a + rng.randint(21+10*layer,39+12*layer)
            if c > outer-20:
                c = outer
            h = rng.randint(low,high)
            if side == 2:
                h *= .72  # Vue au-dessus de la gare
            b = inner+rng.randint(0,5+layer*6)
            edge(k,a,b,c,outer,h)
            if rng.random() < .38:
                edge(k,a+4,b+5,c-4,outer-3,rng.randint(5,20),h)
            a = c if not layer else c+rng.randint(3,10)

for k,x,z,X,Z,h,y,*_ in parts.copy():
    if k == 'Habitat' and not y and min(X-x,Z-z)>14 and rng.random()<.42:
        box(k,x+3,z+3,X-3,Z-3,rng.randint(9,32),h)


def coord(v):
    return round(v*.72,4)


for lot in parts:
    lot[1:5] = list(map(coord,lot[1:5]))

# Contrôle des emprises et itinéraires balisés (marge de 2 studs).
walls = [p for p in parts if p[6] < 5 and p[5] > 1 and p[0] in
         ('Habitat','Commerce','Industrie','Station','Repere','Faubourg','Tours','Horizon')]
for i,(_,a,b,c,d,*_) in enumerate(walls):
    for _,e,f,g,j,*_ in walls[:i]:
        assert max(a,e)>=min(c,g) or max(b,f)>=min(d,j), (a,b,e,f)
paths = {
    'RIFT-MART': [(96,22),(119,17)],
    'VilleEnvahie': [(10,-5),(-10,-86),(-20,-131),(-32,-148)],
    'TETSU FORGE': [(0,-6),(-159,-7)],
    'Cour': [(60,22),(60,42),(77,51),(77,154),(105,157),(106,171),(106,188)],
    'KUZU': [(0,51),(-174,51),(-174,77),(-154,77)]
}
for name,route in paths.items():
    u,v = coord(30),coord(22)
    total = 0
    for x,z in route:
        x,z = coord(x),coord(z)
        n = dist((x,z),(u,v))
        total += n
        for i in range(int(n)+1):
            X,Z = u+(x-u)*i/n,v+(z-v)*i/n
            for _,a,b,c,d,*_ in walls:
                assert not (a-2<X<c+2 and b-2<Z<d+2), (name,X,Z,a,b)
        u,v = x,z
    print(name,round(total),round(total/16,1),round(total/24,1))

# Le fichier Luau reste autonome dans la barre de commande.
target = HERE / 'nexus_blockout.luau'
source = target.read_text(encoding='utf8')
start,end = source.split('-- PLAN')[0],source.split('-- FIN PLAN')[-1]
data = json.dumps([colors,parts],separators=(',',':')).replace('],[','],\n[')
target.write_text(start+'-- PLAN\nlocal donnees = [=['+data+']=]\n-- FIN PLAN'+end,encoding='utf8')
print(len(parts),'volumes')

# Plan imprimable. Le nord correspond à -Z.
img = Image.new('RGB',(1690,1420),'#101C29')
draw = ImageDraw.Draw(img)


def label(x,y,s,size=19,color='E9F1F4',anchor='lm',outline=0):
    font = ImageFont.truetype('arialbd.ttf',size)
    draw.text((x,y),s,font=font,fill='#'+color,anchor=anchor,
              stroke_width=outline,stroke_fill='#132130')


def xy(x,z):
    return 665+2*x,765+2*z


label(65,49,'NEXUS   /   VILLE BASSE',36)
label(1265,49,'RIFTBORN     •     ÉTUDE  03',19,'72DFD1','rm')
for a in range(-300,301,50):
    label(665+2*a,142,str(a),15,'A9BBC9','mm')
    label(52,765+2*a,str(a),15,'A9BBC9','rm')
for k,x,z,X,Z,h,y,name,face in parts:
    if k == 'Sol':
        x,z,X,Z = -300,-300,300,300
    if k == 'Horizon' or y >= 35 or (k == 'Metal' and h < 12):
        continue
    border = '#1D3043' if k in ['Habitat','Commerce','Industrie','Station','Repere','Portail'] else None
    draw.rectangle((*xy(x,z),*xy(X,Z)),fill='#'+colors[k],outline=border,width=2)
    if face:
        a,b = (x+X)/2,(z+Z)/2
        u,v = dict(N=(0,-1),S=(0,1),O=(-1,0),E=(1,0))[face]
        r,t = xy(a+u*((X-x)/2-2),b+v*((Z-z)/2-2))
        draw.line((r-7*v,t-7*u,r+7*v,t+7*u),fill='white',width=3)
for x,z,name in [(0,-190,'TERMINAL DES FAILLES'),(-239,-101,'INDUSTRIE'),
                 (42,-46,'VIEUX CENTRE'),(213,-42,'MARCHÉ'),(104,278,'BAS-FONDS')]:
    label(*xy(coord(x),coord(z)),name,19,'FFFFFF','mm',3)
points = [(30,22,'Départ'),(42,6,'Fontaine + statue'),(135,18,'24/7 RIFT-MART'),
          (-32,-148,'VilleEnvahie'),(-183,-7,'TETSU FORGE'),(-154,88,'Déchetterie'),
          (106,195,'Cour d’entraînement')]
for i,(x,z,name) in enumerate(points,1):
    x,z = coord(x),coord(z)
    r,t = xy(x,z)
    draw.ellipse((r-14,t-14,r+14,t+14),'#102130','#FFFFFF',2)
    label(r,t,str(i),17,'FFFFFF','mm')
    y = 257+i*54
    label(1310,y,str(i),20,'76E2CC')
    label(1344,y,name,18)
    label(1344,y+21,f'X {x:+.1f}    Z {z:+.1f}',15,'9CB4CB')
label(1310,166,'N  ↑     −Z      /      +X  →  E',21)
label(1310,207,'468 × 468 studs',25,'76E2CC')
label(1310,729,'OCCUPATION DU SOL',19,'76E2CC')
for i,(k,title) in enumerate(zip(['Habitat','Commerce','Industrie','Station','Gare','Portail',
                                  'Route','Trottoir','Passage','Place','Metal'],
                                 ['Habitat','Commerces','Ateliers / entrepôts','Services / mannequins',
                                  'Gare / escaliers','Portails et zones','Chaussée','Trottoirs',
                                  'Raccourcis','Places et cours','Passerelles'])):
    y = 776+i*39
    draw.rectangle((1310,y-10,1340,y+10),'#'+colors[k])
    label(1356,y,title,18)
label(1310,1231,'Trait blanc = façade principale',17)
draw.line((1310,1310,1510,1310),'white',4)
for x in [1310,1410,1510]:
    draw.line((x,1300,x,1320),'white',3)
label(1310,1346,'0               50             100 studs',16)
img.save(DOC/'NEXUS_PLAN.png')
