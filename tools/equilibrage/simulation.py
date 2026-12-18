# Simulation T2.10 : niveau atteint en enchaînant les vagues 1 à 20, coups pour tuer chaque ennemi, PV totaux d une vague.
# python tools/equilibrage/simulation.py (chiffres recopiés à la main depuis Waves/Enemies : à tenir à jour).
import math,sys
def run(HPW,DMW,E,B,F=2,V=5,label=""):
    def wave(n):
        tot=min(3+(n-1),25); ids=sorted(i for i in E if E[i]['fw']<=n); tw=sum(E[i]['w'] for i in ids)
        c={i:math.floor(tot*E[i]['w']/tw) for i in ids}; c['PirateDeFaille']+=tot-sum(c.values())
        return c,('Brisecoque' if n%10==5 else 'CapitaineVortex' if n%10==0 else None)
    combo=[10,10,12,18]
    def hits(hp,m):
        s=0;k=0
        while s<hp: s+=combo[k%4]*m;k+=1
        return k
    lvl,xp=1,0; xpf=lambda l: round(50*l**1.5)
    print(label)
    for n in range(1,21):
        c,b=wave(n); hm=1+(n-1)*HPW; dm=1+(n-1)*DMW; rm=1+0.05*(n-1)
        g=sum(round(E[i]['xp']*rm)*k for i,k in c.items())+(round(B[b]['xp']*rm) if b else 0)
        pts=3*(lvl-1)  # points au début de la vague
        xp+=g
        while xp>=xpf(lvl): xp-=xpf(lvl); lvl+=1
        if n in (1,5,10,15,20):
            tot=sum(E[i]['hp']*hm*k for i,k in c.items())+(B[b]['hp']*hm if b else 0)
            fm=1+F*pts/100
            row=[f"v{n} pts{pts}"]
            for i in ['PirateDeFaille','MousseDeFaille','BruteDeFaille']+([b] if b else []):
                d=E.get(i) or B[i]
                row.append(f"{i[:5]} {round(d['hp']*hm)}PV {hits(d['hp']*hm,1)}/{hits(d['hp']*hm,fm)}c {d['dmg']*dm:.0f}dg")
            row.append(f"PVtot {tot:.0f} t0={tot/25:.0f}s tF={tot/25/fm:.0f}s")
            print(" | ".join(row))
    print(f"fin: niveau {lvl}, {3*(lvl-1)} pts")
E={'PirateDeFaille':dict(hp=50,xp=10,fw=1,w=3,dmg=8),'MousseDeFaille':dict(hp=25,xp=6,fw=3,w=2,dmg=5),'BruteDeFaille':dict(hp=150,xp=25,fw=6,w=1,dmg=18)}
B={'Brisecoque':dict(hp=400,xp=150,dmg=12),'CapitaineVortex':dict(hp=1200,xp=500,dmg=15)}
run(0.12,0.06,E,B,label="AVANT (coups sans stats / avec toute la Force)")
E2={k:dict(v) for k,v in E.items()}; B2={k:dict(v) for k,v in B.items()}
B2['CapitaineVortex']['hp']=800
run(0.08,0.08,E2,B2,F=3,label="PISTE (PV +8%/v, dégâts +8%/v, Vortex 800, Force 3%/pt)")
