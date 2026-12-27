"""Dessine les pièces de la gare en SVG (modifiables dans Inkscape). usage : python dessiner.py <dossier>"""
import random,sys
from math import cos,sin,pi
from pathlib import Path
INK='#04090c'
class Art:
    def __init__(s,w,h,seed): s.w,s.h,s.o,s.r=w,h,[],random.Random(seed)
    def add(s,t): s.o.append(t)
    def poly(s,p,f,o=1,extra=''): s.add(f'<path d="M{" L".join(f"{x:.1f},{y:.1f}" for x,y in p)}Z" fill="{f}"'+(f' opacity="{o:.2f}"' if o<1 else '')+f' {extra}/>')
    def box(s,x,y,w,h,f,o=1): s.poly([(x,y),(x+w,y),(x+w,y+h),(x,y+h)],f,o)
    def ink(s,x0,y0,x1,y1,w=3,f=INK,o=1,sag=1.2):
        "trait de plume : épais au milieu, effilé au bout"
        r=s.r; n=max(2,int((abs(x1-x0)+abs(y1-y0))/70)); L=((x1-x0)**2+(y1-y0)**2)**.5 or 1; nx,ny=-(y1-y0)/L,(x1-x0)/L
        up,dn=[],[]
        for i in range(n+1):
            t=i/n; c=r.uniform(-sag,sag); e=w/2*(.35+.65*min(1,4*min(t,1-t)+.15))*r.uniform(.8,1.2); x,y=x0+(x1-x0)*t+nx*c,y0+(y1-y0)*t+ny*c
            up.append((x+nx*e,y+ny*e)); dn.append((x-nx*e,y-ny*e))
        s.poly(up+dn[::-1],f,o)
    def frame(s,x,y,w,h,t=5):
        for a in ((x,y,x+w,y),(x+w,y,x+w,y+h),(x+w,y+h,x,y+h),(x,y+h,x,y)): s.ink(*a,t)
    def plank(s,x,y,w,h,vert,tones,hi):
        r=s.r; s.box(x,y,w,h,r.choice(tones))
        a,b=(h,w) if vert else (w,h)
        P=(lambda u,v:(x+v,y+u)) if vert else (lambda u,v:(x+u,y+v))
        # ombre portée du joint, puis veines et reflets
        s.poly([P(0,b*.74),P(a*.3,b*.7),P(a*.6,b*.78),P(a,b*.72),P(a,b),P(0,b)],'#050d11',.55)
        for _ in range(int(a/75)+2):
            u=r.uniform(0,a*.9); l=r.uniform(30,150); v=r.uniform(b*.15,b*.85); s.ink(*P(u,v),*P(min(a,u+l),v+r.uniform(-2,2)),r.uniform(1.2,3.2),INK,.8)
        for _ in range(int(a/170)+1):
            u=r.uniform(0,a*.85); l=r.uniform(25,110); s.ink(*P(u,b*.1),*P(min(a,u+l),b*.1),r.uniform(1.5,2.8),hi,.75)
        if r.random()<.35:
            u,v=r.uniform(20,a-20),b*.45; q=P(u,v); s.add(f'<ellipse cx="{q[0]:.0f}" cy="{q[1]:.0f}" rx="{4 if vert else 8}" ry="{8 if vert else 4}" fill="{INK}" opacity=".8"/>')
        s.ink(*P(0,b),*P(a,b),4)
        if r.random()<.5: u=r.uniform(.2,.8)*a; s.ink(*P(u,0),*P(u,b),3)
    def rivet(s,x,y,k=5): s.add(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{k}" fill="{INK}"/><circle cx="{x-1:.0f}" cy="{y-1.5:.0f}" r="{k*.55:.1f}" fill="#3f7c80"/>')
    def beam(s,x,y,w,h,vert):
        s.box(x,y,w,h,'#0f2a30'); 
        if vert: s.box(x+w*.62,y,w*.38,h,'#071519'); s.ink(x+w*.16,y,x+w*.16,y+h,3.5,'#3a8486',.9)
        else: s.box(x,y+h*.62,w,h*.38,'#071519'); s.ink(x,y+h*.16,x+w,y+h*.16,3.5,'#3a8486',.9)
        s.frame(x,y,w,h,6); a=h if vert else w
        for i in range(int(a/58)):
            u=29+i*58; s.rivet(*( (x+w*.42,y+u) if vert else (x+u,y+h*.45)))
    def window(s,x,y,w,h,cols=3,rows=5):
        r=s.r; s.box(x-14,y-14,w+28,h+28,'#0b2024'); s.frame(x-14,y-14,w+28,h+28,6); s.box(x,y,w,h,'#d98a2b')
        cw,rh=w/cols,h/rows
        for i in range(cols):
            for j in range(rows):
                X,Y=x+i*cw,y+j*rh; s.box(X,Y,cw,rh,r.choice(['#f2b24a','#e9a03c','#f7c566','#dd8f30','#f2b24a','#b96a22']))
                if r.random()<.6: s.poly([(X,Y+rh*.7),(X+cw*.6,Y),(X+cw*.85,Y),(X,Y+rh)],'#ffe2a0',.55)
                s.poly([(X,Y),(X+cw,Y),(X+cw,Y+rh*.16),(X,Y+rh*.22)],'#7c3f17',.6)
        s.poly([(x,y+h),(x,y+h*.86),(x+w*.3,y+h*.82),(x+w*.55,y+h*.9),(x+w,y+h*.8),(x+w,y+h)],'#8a4a1c',.55)
        for i in range(1,cols): s.ink(x+i*cw,y,x+i*cw,y+h,7)
        for j in range(1,rows): s.ink(x,y+j*rh,x+w,y+j*rh,6)
        s.frame(x,y,w,h,8); s.box(x-22,y+h+14,w+44,16,'#17393e'); s.ink(x-20,y+h+17,x+w+20,y+h+17,3,'#4fa3a2'); s.frame(x-22,y+h+14,w+44,16,5)
    def save(s,p,bg=''):
        f='<filter id="main" x="-2%" y="-2%" width="104%" height="104%"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="2" seed="4" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="5"/></filter><filter id="halo" x="-20%" y="-900%" width="140%" height="1900%"><feGaussianBlur stdDeviation="16"/></filter><filter id="halo2" x="-100%" y="-100%" width="300%" height="300%"><feGaussianBlur stdDeviation="14"/></filter>'
        Path(p).write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{s.w}" height="{s.h}" viewBox="0 0 {s.w} {s.h}"><defs>{f}</defs>{bg}<g filter="url(#main)">{"".join(s.o)}</g></svg>')
WOOD=['#12333a','#0f2c33','#15393f','#10282f','#183f44']; HI='#3f8f90'
def neon(a,x0,x1,y):
    a.add(f'<rect x="{x0}" y="{y-9}" width="{x1-x0}" height="18" fill="#22e0d4" opacity=".55" filter="url(#halo)"/>'); a.box(x0,y-5,x1-x0,10,'#1fc9c0'); a.ink(x0,y-1,x1,y-1,4,'#d8fffa'); a.ink(x0,y+7,x1,y+7,3)
    for x in range(int(x0)+30,int(x1),190): a.box(x,y-12,12,24,'#0a1a1e'); a.frame(x,y-12,12,24,3)
def atelier(p):
    a=Art(1536,1024,7); y=0
    while y<500: a.plank(0,y,1536,42,False,WOOD,HI); y+=42
    x=0
    while x<1536: a.plank(x,500,48,524,True,WOOD,HI); x+=48
    a.beam(0,0,1536,58,False)
    for i in range(4): a.window(96+i*384,118,192,300)
    for x in (0,363,747,1131,1494): a.beam(x,58,42,966 if x in(0,363,1131,1494) else 442,True)
    a.beam(0,484,1536,44,False); neon(a,60,1476,466)
    # porte de fret
    X,Y,W,H=548,556,440,468; a.box(X-16,Y-16,W+32,H+16,'#081619'); a.frame(X-16,Y-16,W+32,H+20,7)
    for k in range(2):
        x0=X+k*W/2
        for i in range(5): a.plank(x0+i*44,Y,44,H,True,['#1d3a3c','#24403f','#1a3437','#2a4643'],'#6fb0a6')
        for yy in (Y+8,Y+H/2-18,Y+H-50): a.beam(x0+4,yy,W/2-8,36,False)
        s=1 if k==0 else -1; xa,xb=(x0+14,x0+W/2-14)[::s]
        for (u,v) in ((Y+44,Y+H/2-18),(Y+H/2+18,Y+H-50)):
            a.poly([(xa,v),(xa+s*26,v),(xb,u),(xb-s*26,u)],'#17363a'); a.ink(xa,v,xb-s*26,u,5); a.ink(xa+s*26,v,xb,u,5); a.ink(xa+s*7,v,xb-s*19,u,2.5,HI)
        a.frame(x0,Y,W/2,H,7)
    for s in(-1,1): a.box(X+W/2+s*20-5,Y+190,10,64,'#d59a3f'); a.frame(X+W/2+s*20-5,Y+190,10,64,3)
    # porte ordinaire
    X,Y,W,H=160,717,140,307; a.box(X-13,Y-13,W+26,H+13,'#0b2024'); a.frame(X-13,Y-13,W+26,H+16,6)
    for i in range(4): a.plank(X+i*35,Y,35,H,True,['#1f3b3c','#29433f'],'#6fb0a6')
    a.window(X+34,Y+34,72,72,2,2); a.frame(X,Y,W,H,6); a.add(f'<circle cx="{X+W-20}" cy="{Y+175}" r="7" fill="#e0a84b" stroke="{INK}" stroke-width="3"/>')
    # aération et tuyau
    a.box(1240,640,180,130,'#081619')
    for j in range(6): a.box(1246,648+j*20,168,12,'#1d444a'); a.ink(1246,650+j*20,1414,650+j*20,2.5,HI); a.ink(1246,662+j*20,1414,662+j*20,4)
    a.frame(1236,636,188,138,7)
    a.box(1070,528,26,496,'#1b3d42'); a.box(1087,528,9,496,'#081619'); a.ink(1076,528,1076,1024,3,'#5fb0ad'); a.frame(1070,520,26,510,5)
    for yy in(610,780,950): a.box(1062,yy,42,18,'#234c50'); a.frame(1062,yy,42,18,4)
    for (x0,w) in((44,318),(405,140),(1175,318)):
        a.poly([(x0,1024),(x0,985),(x0+w*.3,996),(x0+w*.6,980),(x0+w,992),(x0+w,1024)],'#1d1420',.7)
    a.save(p,'<rect width="100%" height="100%" fill="#0f2c33"/>')
def wagon(p):
    a=Art(1760,1180,11); M=140; R=['#2c2530','#35292f','#261f2b','#3a2d31']; RH='#8c6a62'
    def body(x,w,side):
        y=30; 
        a.poly([(x,y+34),(x,y),(x+w,y),(x+w,y+34)] if side else [(x,y+34),(x,y+10),(x+w*.5,y),(x+w,y+10),(x+w,y+34)],'#143036'); a.ink(x+6,y+14,x+w-6,y+14,4,'#4fa3a2')
        a.box(x,y+34,w,18,'#0a1a1e'); a.frame(x,y+34,w,18,6)
    # côté
    x,w=40,1680; n=int(w/40)
    for i in range(n): a.plank(x+i*40,82,40,330,True,R,RH)
    body(x,w,True)
    for xx in (x,x+w-34,x+w*.36,x+w*.64-34,x+w*.18,x+w*.82-34): a.beam(xx,82,34,330,True)
    a.beam(x,396,w,44,False); neon(a,x+40,x+w-40,372)
    X=x+w*.4; W=w*.2; 
    for i in range(8): a.plank(X+i*W/8,96,W/8,290,True,['#1d3a3c','#24403f','#1a3437'],'#6fb0a6')
    for yy in(104,226,346): a.beam(X,yy,W,32,False)
    a.frame(X,96,W,290,8); a.box(X-60,86,W+120,12,'#24545a'); a.frame(X-60,86,W+120,12,4)
    for k in(.185,.665): batteries(a,x+w*k+44,150,w*.145,180)
    for c in (x+290,x+w-290): a.box(c-200,440,400,26,'#0d2429'); a.frame(c-200,440,400,26,6); patin(a,c-230,460,458,560)
    side=a.o; a.o=[]
    # bout
    x,w=677,406
    for i in range(10): a.plank(x+i*w/10,82,w/10,330,True,R,RH)
    body(x,w,False)
    for xx in(x,x+w-34): a.beam(xx,78,34,334,True)
    a.beam(x,226,w,30,False); a.beam(x,396,w,44,False)
    for xx in(x+70,x+118): a.ink(xx,96,xx,400,8,'#3a8486')
    for yy in range(110,400,42): a.ink(x+70,yy,x+118,yy,7,'#3a8486')
    a.box(x+w-120,120,60,70,'#0b2024'); a.box(x+w-112,128,44,54,'#f2b24a'); a.frame(x+w-120,120,60,70,6)
    a.box(x+w/2-26,436,52,44,'#24545a'); a.frame(x+w/2-26,436,52,44,6)
    for c in(x+102,x+w-102): patin(a,c-72,144,452,560)
    a.o=side+[f'<g transform="translate(0,595)">{"".join(a.o)}</g>']; a.save(p)
def ballast(p):
    a=Art(1024,1024,3); r=a.r; N=1024
    def wrap(f,x,y,m):
        for dx in(-N,0,N):
            for dy in(-N,0,N):
                if -m<x+dx<N+m and -m<y+dy<N+m: f(x+dx,y+dy)
    for _ in range(170):
        x,y,R=r.uniform(0,N),r.uniform(0,N),r.uniform(30,90); pts=[(cos(k*pi/5)*R*r.uniform(.6,1.1),sin(k*pi/5)*R*r.uniform(.5,1)) for k in range(10)]; c=r.choice(['#150d18','#1c1220','#120b14','#1f1523'])
        wrap(lambda X,Y:a.poly([(X+u,Y+v) for u,v in pts],c,.6),x,y,100)
    st=sorted([(r.uniform(0,N),r.uniform(0,N),r.uniform(4,8) if r.random()<.75 else r.uniform(8,13)) for _ in range(2600)],key=lambda t:t[2])
    for x,y,R in st:
        n=r.randint(5,7); t0=r.uniform(0,6); pts=[(cos(t0+k*2*pi/n)*R*r.uniform(.75,1.15),sin(t0+k*2*pi/n)*R*r.uniform(.6,.95)) for k in range(n)]
        c=r.choice(['#241828','#2b1d2d','#1e1522','#302131','#271c2c']); h=r.choice(['#4a3345','#3f2c3e','#4a3345','#2f5f62'])
        def f(X,Y):
            a.poly([(X+u*1.25,Y+v*1.25+1.5) for u,v in pts],'#08050a'); a.poly([(X+u,Y+v) for u,v in pts],c); a.poly([(X+u*.55-R*.15,Y+v*.45-R*.25) for u,v in pts],h,.7)
        wrap(f,x,y,20)
    s='<rect width="100%" height="100%" fill="#130c16"/>'; a.save(p,s); t=Path(p).read_text().replace('<g filter="url(#main)">','<g>'); Path(p).write_text(t)
def voie(p):
    "2,6 m x 2,6 m, vue de dessus : deux poutres de guidage posées sur les anciennes traverses, bobines au centre"
    a=Art(780,780,5); r=a.r
    for i in range(4):
        y=20+i*195; q=[(24+r.uniform(-8,8),y),(756+r.uniform(-8,8),y+r.uniform(-4,4)),(756+r.uniform(-8,8),y+74),(24+r.uniform(-8,8),y+72)]
        a.poly([(u,v+12) for u,v in q],'#07040a',.85); a.poly(q,r.choice(['#33222f','#2c1d2a','#3a2632']))
        for _ in range(11): u=r.uniform(40,600); v=y+r.uniform(10,64); a.ink(u,v,u+r.uniform(40,170),v+r.uniform(-2,2),r.uniform(2,4),r.choice([INK,INK,'#6d4a58']),.8)
        for k in range(4): a.ink(q[k][0],q[k][1],q[(k+1)%4][0],q[(k+1)%4][1],6)
        # bobine de lévitation, entre deux traverses
        Y=y+88; a.box(300,Y,180,92,'#07090d'); a.box(308,Y+6,164,80,'#1a2a30'); a.frame(304,Y+3,172,86,6)
        for k in range(5): a.ink(330,Y+18+k*14,450,Y+18+k*14,5,'#8a5a3a')
        a.box(376,Y+22,28,48,'#0a1216'); a.frame(376,Y+22,28,48,4)
        for x in(174,606): a.box(x-66,y+10,132,54,'#1b2f35'); a.frame(x-66,y+10,132,54,5); a.rivet(x-56,y+37,7); a.rivet(x+56,y+37,7)
    for x in(174,606):
        a.box(x-54,0,108,780,'#050709',.75); a.box(x-46,0,92,780,'#16323a'); a.box(x-46,0,12,780,'#2b5a60'); a.box(x+30,0,16,780,'#0a1a1f'); a.box(x-24,0,48,780,'#04080b')
        for u in(-48,44): a.box(x+u,0,5,780,INK)
        for y in range(97,780,195): a.box(x-46,y,22,6,INK); a.box(x+24,y,22,6,INK)
    a.save(p); t=Path(p).read_text().replace('<g filter="url(#main)">','<g>'); Path(p).write_text(t)
IRIS=['#6a50cc','#3d78d8','#2b88b4','#5aa07a','#c0a052','#9a6f9c','#6a50cc']  # film mince : ni rose (balles ennemies) ni turquoise vif (balles de Vesper)
def voie_reflet(p):
    "calque de lumière seul, 2,6 m x 7,8 m, uniforme dans le sens de la marche : le faire glisser ne déplace que les teintes"
    W,H=390,1170; n=len(IRIS)-1
    def grad(i,dec,clair):
        c=[]
        for k in range(25):
            t=((k/24+dec)%1)*n; j=int(t); f=t-j; u,v=([int(IRIS[m][q:q+2],16) for q in(1,3,5)] for m in(j,j+1)); c.append(f'<stop offset="{k/24:.4f}" stop-color="rgb({",".join(str(int((x+(y-x)*f)*(1-clair)+255*clair)) for x,y in zip(u,v))})"/>')
        return f'<linearGradient id="{i}" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="{H}">{"".join(c)}</linearGradient>'
    o=''
    for x in(87,303):
        for w,op in((74,.07),(52,.09),(34,.13)): o+=f'<rect x="{x-w/2}" width="{w}" height="{H}" fill="url(#a)" opacity="{op}"/>'
        o+=f'<rect x="{x-9}" width="18" height="{H}" fill="url(#a)"/><rect x="{x-7}" width="4" height="{H}" fill="url(#b)"/><rect x="{x+3}" width="5" height="{H}" fill="url(#c)"/>'
    Path(p).write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><defs>{grad("a",0,0)}{grad("b",.14,.42)}{grad("c",.4,.1)}</defs><g opacity=".74">{o}</g></svg>')
LET={'R':[(0,1,0,0),(0,0,.8,0),(.8,0,1,.2),(1,.2,.8,.5),(.8,.5,0,.5),(.45,.5,1,1)],'E':[(1,0,0,0),(0,0,0,1),(0,1,1,1),(0,.5,.8,.5)],'C':[(1,.12,.75,0),(.75,0,.25,0),(.25,0,0,.25),(0,.25,0,.75),(0,.75,.25,1),(.25,1,.75,1),(.75,1,1,.88)],'H':[(0,0,0,1),(1,0,1,1),(0,.5,1,.5)],'D':[(0,0,0,1),(0,0,.65,0),(.65,0,1,.3),(1,.3,1,.7),(1,.7,.65,1),(.65,1,0,1)],'M':[(0,1,0,0),(0,0,.5,.6),(.5,.6,1,0),(1,0,1,1)],'S':[(1,.12,.75,0),(.75,0,.25,0),(.25,0,0,.15),(0,.15,0,.36),(0,.36,1,.62),(1,.62,1,.85),(1,.85,.75,1),(.75,1,.25,1),(.25,1,0,.88)],'A':[(0,1,.5,0),(.5,0,1,1),(.2,.62,.8,.62)],' ':[]}
LET['É']=LET['E']+[(.4,-.16,.75,-.36)]
def mot(a,t,cx,y,h,c,clair,pas=1.0,e=.16):
    w=h*.62; x=cx-(len(t)*w*1.42*pas-w*.42)/2
    for ch in t:
        P=''.join(f'M{x+u*w:.1f},{y+v*h:.1f} L{x+m*w:.1f},{y+n*h:.1f} ' for u,v,m,n in LET[ch])
        if P: a.add(f'<path d="{P}" stroke="{c}" stroke-width="{h*.3:.1f}" stroke-linecap="round" opacity=".6" filter="url(#halo2)"/><path d="{P}" stroke="{c}" stroke-width="{h*e:.1f}" stroke-linecap="round"/><path d="{P}" stroke="{clair}" stroke-width="{h*e*.4:.1f}" stroke-linecap="round"/>')
        x+=w*1.42*pas
def patin(a,x,w,y,bas):
    "patin magnétique : carénage, bobines, lumière qui tombe vers la voie"
    a.poly([(x+10,y+44),(x+w-10,y+44),(x+w+14,bas),(x-14,bas)],'#2fc8d8',.13); a.poly([(x+20,y+44),(x+w-20,y+44),(x+w-4,bas-26),(x+4,bas-26)],'#8ff0ff',.2)
    a.poly([(x,y),(x+w,y),(x+w-16,y+46),(x+16,y+46)],'#17393e'); a.poly([(x,y+24),(x+w,y+24),(x+w-16,y+46),(x+16,y+46)],'#081619'); a.ink(x+6,y+5,x+w-6,y+5,3.5,'#4fa3a2')
    for i in range(int((w-40)/44)): u=x+26+i*44; a.box(u,y+13,28,16,'#8a5a3a'); a.frame(u,y+13,28,16,3)
    a.add(f'<rect x="{x+18}" y="{y+40}" width="{w-36}" height="12" fill="#22e0d4" opacity=".7" filter="url(#halo)"/>'); a.box(x+18,y+42,w-36,9,'#7ff2ee'); a.frame(x,y,w,46,5)
def batteries(a,x,y,w,h):
    "baie de batteries derrière une grille"
    a.box(x,y,w,h,'#060d10'); n=int(w/44); e=w/n
    for i in range(n):
        X=x+i*e+8; c=('#58b07c','#c0a052','#58b07c','#3d9fa8')[i%4]; a.box(X,y+16,e-16,h-32,'#12262b'); a.add(f'<rect x="{X+7:.0f}" y="{y+30}" width="{e-30:.0f}" height="{h-60}" fill="{c}" opacity=".55" filter="url(#halo2)"/>'); k=a.r.uniform(.35,.95); a.box(X+7,y+h-30-(h-60)*k,e-30,(h-60)*k,c); a.box(X+9,y+h-30-(h-60)*k,4,(h-60)*k,'#e2ffe9',.8); a.frame(X,y+16,e-16,h-32,4)
    for yy in(y+h*.36,y+h*.68): a.ink(x,yy,x+w,yy,7,'#0d2429')
    a.frame(x,y,w,h,8)
def motrice(p):
    "3,2 m x 4,2 m, 200 px/m, vue de face ; flotte 0,4 m au-dessus de la voie"
    a=Art(640,840,43); C=320
    a.poly([(70,250),(120,110),(520,110),(570,250),(590,640),(50,640)],'#143036'); a.poly([(430,110),(520,110),(570,250),(590,640),(470,640)],'#081619',.7)
    a.poly([(150,110),(180,54),(460,54),(490,110)],'#17393e'); a.ink(182,56,458,56,5,'#4fa3a2'); a.ink(150,110,180,54,7); a.ink(460,54,490,110,7)
    for x in(240,400): a.box(x-15,14,30,44,'#24545a'); a.frame(x-15,14,30,44,5); a.box(x-10,8,20,8,'#c0a052')
    a.beam(104,104,432,30,False)
    for s in(-1,1):   # pare-brise en amande
        q=[(C+s*24,160),(C+s*184,160),(C+s*206,250),(C+s*24,268)]; a.poly(q,'#e9a03c'); a.poly([(C+s*40,170),(C+s*100,170),(C+s*70,250),(C+s*40,254)],'#ffe2a0',.6); [a.ink(*q[i],*q[(i+1)%4],9) for i in range(4)]
        q=[(C+s*236,280),(C+s*250,300),(C+s*258,600),(C+s*230,560)]; a.poly(q,'#1fc9c0'); a.ink(C+s*243,300,C+s*246,570,4,'#d8fffa'); a.add(f'<path d="M{C+s*243},300 L{C+s*246},580" stroke="#22e0d4" stroke-width="22" opacity=".4" filter="url(#halo2)"/>')
        for i in range(5): a.ink(C+s*150,330+i*24,C+s*214,322+i*24,8,'#050d10'); a.ink(C+s*150,325+i*24,C+s*214,317+i*24,3,'#3a8486')
    a.add(f'<circle cx="{C}" cy="400" r="112" fill="#0c1f24" stroke="{INK}" stroke-width="10"/><circle cx="{C}" cy="400" r="92" fill="#17393e" stroke="#3a8486" stroke-width="4"/><circle cx="{C}" cy="400" r="84" fill="#ffd27a" opacity=".5" filter="url(#halo2)"/><circle cx="{C}" cy="400" r="54" fill="#f7c566" stroke="{INK}" stroke-width="8"/><circle cx="{C}" cy="400" r="34" fill="#fff3cf"/>')
    for k in range(12): t=k*pi/6; a.rivet(C+cos(t)*102,400+sin(t)*102,6)
    a.poly([(70,640),(C,560),(570,640),(530,700),(110,700)],'#24545a')   # étrave, souvenir du chasse-buffle
    for u in range(-220,221,44): a.ink(C+u*.9,696,C+u,560+abs(u)*.31,8,INK)
    a.ink(74,638,C,560,8); a.ink(C,560,566,638,8); a.ink(80,646,C,570,4,'#5fb0ad')
    for s in(-1,1): patin(a,int(C+s*144-84),168,696,836)
    a.save(p)
def avis_holo(p):
    "4 m x 6 m, 120 px/m : avis de recherche projeté, translucide"
    a=Art(480,720,83); V,L='#8a7bff','#d9d2ff'
    a.poly([(16,16),(464,16),(464,640),(16,640)],'#2a2370',.42); a.poly([(190,716),(290,716),(464,640),(16,640)],V,.16)
    mot(a,'RECHERCHÉ',240,84,38,V,L,1.02,.15)
    g=f'<path d="M96,520 C110,430 170,410 200,396 L280,396 C310,410 370,430 384,520 Z"/><path d="M190,300 h100 v60 q-10,46 -50,50 q-40,-4 -50,-50 Z"/><path d="M92,288 Q240,336 388,288 Q356,272 306,268 L292,196 Q240,176 188,196 L174,268 Q124,272 92,288 Z"/>'
    a.add(f'<g fill="{V}" opacity=".75" filter="url(#halo2)">{g}</g><g fill="{V}">{g}</g>'); a.add(f'<path d="M150,398 Q240,444 330,398 L344,424 Q240,476 136,424 Z" fill="#c0a052"/><path d="M184,250 Q240,268 296,250 L299,266 Q240,284 181,266 Z" fill="#2a2370"/>')
    for x in(216,264): a.add(f'<ellipse cx="{x}" cy="330" rx="11" ry="5" fill="{L}"/>')
    for i,w in enumerate((300,210,260)): a.box(240-w/2,546+i*28,w,11,V if i else '#c0a052',.9)
    for y in range(20,640,9): a.box(16,y,448,3,'#0b0830',.38)
    for x,y,s,t in((16,16,1,1),(464,16,-1,1),(16,640,1,-1),(464,640,-1,-1)): a.box(min(x,x+s*64),min(y,y+t*7),64,7,L); a.box(min(x,x+s*7),min(y,y+t*64),7,64,L)
    a.save(p)
def lampe_a(a,x,y,k=1):
    a.add(f'<circle cx="{x}" cy="{y}" r="{46*k}" fill="#ffb050" opacity=".35" filter="url(#halo2)"/>')
    a.poly([(x-15*k,y-20*k),(x+15*k,y-20*k),(x+20*k,y+18*k),(x-20*k,y+18*k)],'#f7c566'); a.poly([(x-7*k,y-14*k),(x+7*k,y-14*k),(x+9*k,y+14*k),(x-9*k,y+14*k)],'#fff0c0')
    a.poly([(x-24*k,y-20*k),(x,y-40*k),(x+24*k,y-20*k)],'#102c31'); a.box(x-22*k,y+17*k,44*k,8*k,'#102c31')
    for u in(-17,0,17): a.ink(x+u*.9*k,y-20*k,x+u*1.1*k,y+18*k,4*k)
def quai(p):
    "module de 5 m x 4,5 m, 200 px/m, vide entre les poteaux"
    a=Art(1000,900,21)
    for i in range(20): a.plank(i*50,740,50,160,True,['#1b2a33','#172530','#1f3038'],'#6f8f92')
    a.beam(0,716,1000,34,False); a.ink(0,714,1000,714,5,'#d59a3f',.8)
    # garde-corps
    for x in range(20,1000,60): a.box(x,560,12,160,'#0d2429'); a.ink(x+3,562,x+3,718,3,'#3a8486')
    a.beam(0,545,1000,26,False)
    for x in(0,500): 
        a.beam(x+4,96,44,630,True)
        for s in(-1,1):
            X=x+26; a.poly([(X+s*18,300),(X+s*150,120),(X+s*180,120),(X+s*24,336)],'#15393f'); a.ink(X+s*18,300,X+s*150,120,6); a.ink(X+s*24,336,X+s*180,120,6)
    a.box(0,0,1000,70,'#143036')
    for i in range(20): a.poly([(i*50,70),(i*50+50,70),(i*50+50,96),(i*50+25,116),(i*50,96)],a.r.choice(['#17383e','#1b4147'])); a.ink(i*50,96,i*50+25,116,5); a.ink(i*50+25,116,i*50+50,96,5); a.ink(i*50,66,i*50,96,3)
    a.beam(0,0,1000,72,False)
    a.ink(276,110,276,168,6); lampe_a(a,276,206,1.25); a.ink(776,110,776,168,6); lampe_a(a,776,206,1.25)
    a.save(p)
def chateau(p):
    "5 m x 12 m, 90 px/m"
    a=Art(520,1080,31); T=['#17393f','#12323a','#1c444a','#102b32']
    for x0,x1 in((70,120),(400,450)): a.poly([(x0+20,470),(x0+48,470),(x0+28 if x0<200 else x0+68,1080),(x0-8 if x0<200 else x0+32,1080)],'#0d2429'); 
    for (x0,x1) in((100,64),(420,456)):
        a.ink(x0-14,470,x1-18,1080,7); a.ink(x0+14,470,x1+18,1080,7); a.ink(x0-6,470,x1-9,1080,4,'#3a8486')
    for y in(640,840): a.beam(66,y,388,24,False)
    for (y0,y1) in((476,640),(664,840),(864,1070)): a.ink(100,y0,420,y1,13,'#12323a'); a.ink(420,y0,100,y1,13,'#12323a'); a.ink(100,y0,420,y1,4); a.ink(420,y0,100,y1,4)
    a.box(246,470,28,610,'#1b3d42'); a.frame(246,470,28,610,6); a.ink(252,470,252,1080,4,'#5fb0ad')
    for i in range(10): a.plank(60+i*40,170,40,290,True,T,HI)
    a.poly([(400,170),(460,170),(460,460),(360,460)],'#040b0e',.45)
    for y in(190,300,420): a.beam(54,y,412,20,False)
    a.window(180,322,52,76,2,2)
    a.poly([(30,176),(260,26),(490,176)],'#143036'); 
    for k in range(9): a.ink(260,26,40+k*55,176,5)
    a.poly([(260,26),(490,176),(330,176)],'#050d11',.5); a.ink(34,170,256,28,5,'#5fb0ad'); a.ink(30,178,490,178,9); a.box(253,2,14,34,'#24545a'); a.frame(253,2,14,34,4)
    a.beam(24,452,472,26,False)
    for x in range(30,496,29): a.box(x,392,7,62,'#17393e'); a.ink(x,392,x,454,3)
    a.ink(24,390,496,390,9,'#24545a'); a.ink(24,394,496,394,4); a.save(p)
def halle(p):
    "34 m x 14 m, 50 px/m"
    a=Art(1700,700,41); W=['#12333a','#0f2c33','#15393f','#10282f']
    for x0 in(0,1240):
        for i in range(9): a.plank(x0,300+i*45,460,45,False,W,HI)
        a.beam(x0,270,460,34,False)
        for i in range(3): a.window(x0+56+i*132,344,84,110,3,3)
        for i in range(3): a.window(x0+56+i*132,544,84,100,2,2)
        for x in(x0,x0+426): a.beam(x,300,34,400,True)
    C,R=850,430; arc=lambda r,y0=620:[(C+cos(pi-t*pi/40)*r,y0-sin(t*pi/40)*r*1.16) for t in range(41)]
    a.poly([(C-R,700)]+arc(R)+[(C+R,700)],'#0b2024'); a.poly([(C-R+44,620)]+arc(R-44)+[(C+R-44,620)],'#e9a03c')
    for t in range(26):
        x=C-R+50+t*30; 
        for j in range(11):
            y=606-j*42; 
            if ((x+15-C)/(R-52))**2+((620-y+20)/((R-52)*1.16))**2<1: a.box(x,y-42,30,42,a.r.choice(['#f2b24a','#e9a03c','#f7c566','#d98a2b','#c5762a']))
    for t in range(1,27):
        x=C-R+50+t*30; h=max(0,1-((x-C)/(R-44))**2)**.5*(R-44)*1.16; a.ink(x,620,x,620-h,5 if t%4 else 12)
    for j in range(1,11):
        h=j*42/1.16; w=max(0,(R-44)**2-h*h)**.5; a.ink(C-w,606-j*42+14,C+w,606-j*42+14,5 if j%4 else 11)
    pr=arc(R);qr=arc(R-22)
    for i in range(40): a.poly([pr[i],pr[i+1],qr[i+1],qr[i]],'#24545a'); a.ink(*pr[i],*pr[i+1],8); a.ink(*qr[i],*qr[i+1],6)
    # passage des trains
    a.box(C-290,440,580,260,'#081619'); a.beam(C-330,420,660,36,False); a.box(C-270,470,540,230,'#0e4a4e'); a.poly([(C-270,700),(C-60,560),(C+60,560),(C+270,700)],'#0a2a2e')
    for s in(-1,1):
        for k in range(5): x=C+s*(262-k*42); a.box(x-5,480+k*14,10,220-k*32,'#081619'); a.add(f'<circle cx="{x-s*16}" cy="{520+k*10}" r="{9-k}" fill="#ffc860"/>')
    for x in(C-330,C+296): a.beam(x,300,34,400,True)
    # motrice en lévitation
    a.add(f'<circle cx="{C}" cy="612" r="70" fill="#ffd27a" opacity=".45" filter="url(#halo2)"/>'); a.poly([(C-66,676),(C-74,590),(C-50,548),(C+50,548),(C+74,590),(C+66,676)],'#143036'); a.ink(C-50,549,C+50,549,5,'#4fa3a2')
    for s in(-1,1): a.poly([(C+s*8,562),(C+s*46,562),(C+s*54,586),(C+s*8,590)],'#e9a03c'); a.ink(C+s*66,596,C+s*61,668,6,'#1fc9c0'); a.box(C+s*36-20,676,40,8,'#7ff2ee')
    a.add(f'<circle cx="{C}" cy="626" r="24" fill="#fff3cf" stroke="{INK}" stroke-width="6"/><ellipse cx="{C}" cy="692" rx="80" ry="9" fill="#22e0d4" opacity=".6" filter="url(#halo2)"/>')
    # néon de l'arche et enseigne
    q=arc(R+12); P='M'+' L'.join(f'{x:.0f},{y:.0f}' for x,y in q)
    a.add(f'<path d="{P}" fill="none" stroke="#7a5cff" stroke-width="26" opacity=".55" filter="url(#halo2)"/><path d="{P}" fill="none" stroke="#8a70ff" stroke-width="9"/><path d="{P}" fill="none" stroke="#e4dcff" stroke-width="3"/>')
    a.box(C-240,372,480,76,'#070d12',.92); a.frame(C-240,372,480,76,6); mot(a,'RED MESA',C,388,44,'#8a70ff','#f0ebff')
    # lanterneau
    a.poly([(C-120,128),(C-96,76),(C+96,76),(C+120,128)],'#143036'); a.window(C-60,88,120,30,5,1); a.poly([(C-130,78),(C,18),(C+130,78)],'#17393e'); a.ink(C-130,78,C,18,8); a.ink(C,18,C+130,78,8); a.ink(C-130,78,C+130,78,8); a.save(p)
def lampadaire(p):
    "1,4 m x 4 m, 200 px/m"
    a=Art(280,800,51); a.beam(128,120,24,660,True); a.box(108,740,64,60,'#102c31'); a.frame(108,740,64,60,6); a.ink(140,130,210,96,10,'#24545a'); a.ink(70,96,210,96,9,'#24545a'); a.ink(70,102,210,102,4)
    for x in(70,210): a.ink(x,96,x,112,6); lampe_a(a,x,152,1.05)
    a.save(p)
def puits(p):
    "Puits scellé de Providence : 3 m x 3 m, 160 px/m"
    a=Art(480,480,91)
    # potence de bois et poulie morte
    for x in(52,400): a.beam(x,40,28,300,True)
    a.beam(30,30,420,30,False); a.ink(240,60,240,150,5,'#24545a'); a.rivet(240,70,16)
    # margelle de pierre
    a.poly([(60,300),(420,300),(408,460),(72,460)],'#4a3a3c')
    for j,y in enumerate((300,353,406)):
        a.ink(62+j*4,y,418-j*4,y,6)
        for x in range(100+40*(j%2),400,86): a.ink(x,y+4,x-4,y+50,5)
    a.ink(72,460,408,460,8); a.ink(60,300,72,460,8); a.ink(420,300,408,460,8)
    # couvercle d'acier boulonné
    a.poly([(40,262),(440,262),(452,306),(28,306)],'#2b4348'); a.poly([(40,262),(440,262),(418,240),(62,240)],'#4f6c70')
    a.ink(40,262,440,262,7); a.ink(28,306,452,306,8); a.ink(62,240,418,240,7); a.ink(40,262,28,306,7); a.ink(440,262,452,306,7); a.ink(62,240,40,262,7); a.ink(418,240,440,262,7)
    for x in range(56,450,64): a.rivet(x,286,8)
    for x0,x1 in((120,196),(290,366)): a.poly([(x0,234),(x1,234),(x1+10,312),(x0+10,312)],'#1c2e33'); a.frame(x0,238,x1-x0,66,5)
    # boîtier de vanne éteint et volant
    a.box(196,330,90,74,'#10202a'); a.frame(196,330,90,74,6); a.box(210,344,62,24,'#05090c'); a.rivet(222,386,7); a.rivet(258,386,7)
    a.ink(286,366,350,372,9,'#24545a'); a.add(f'<circle cx="374" cy="374" r="30" fill="none" stroke="{INK}" stroke-width="17"/><circle cx="374" cy="374" r="30" fill="none" stroke="#8a4a34" stroke-width="8"/>')
    for d in((-30,0),(0,-30)): a.ink(374+d[0],374+d[1],374-d[0],374-d[1],7,'#8a4a34')
    a.save(p)
def caisse(p):
    a=Art(360,360,61)
    for i in range(6): a.plank(0,i*60,360,60,False,['#4a3328','#543a2c','#402c24','#5c4130'],'#b08458')
    a.poly([(30,318),(66,340),(330,42),(294,20)],'#6a4a34'); a.ink(30,318,294,20,7); a.ink(66,340,330,42,7)
    for q in((0,0,360,42),(0,318,360,42)): a.box(*q,'#4a3a30'); a.frame(*q,7); a.ink(q[0]+6,q[1]+7,354,q[1]+7,4,'#c79a68')
    for x in(0,318): a.box(x,0,42,360,'#5a4030'); a.frame(x,0,42,360,7); a.ink(x+7,6,x+7,354,4,'#c79a68')
    for x in(21,339):
        for y in(21,339): a.box(x-21,y-21,42,42,'#24545a'); a.frame(x-21,y-21,42,42,5); a.rivet(x,y,7)
    a.save(p)
def baril(p):
    a=Art(260,340,71); 
    a.poly([(30,10),(230,10),(250,170),(230,330),(30,330),(10,170)],'#4a3328')
    for i in range(7): x=30+i*200/7; b=-20*(1-i/3.5); a.ink(x,10,x+b*.9,170,5); a.ink(x+b*.9,170,x,330,5)
    a.poly([(180,10),(230,10),(250,170),(230,330),(180,330),(200,170)],'#0b0608',.5); a.ink(62,30,48,170,6,'#b08458'); a.ink(48,170,62,310,6,'#b08458')
    for y in(60,250): a.box(16,y,228,24,'#24545a'); a.frame(16,y,228,24,6); a.ink(20,y+5,150,y+5,3,'#5fb0ad')
    a.box(22,148,216,20,'#1fc9c0',.9); a.frame(22,148,216,20,5); a.ink(30,10,230,10,8); a.ink(30,330,230,330,8); a.ink(30,10,10,170,8); a.ink(10,170,30,330,8); a.ink(230,10,250,170,8); a.ink(250,170,230,330,8); a.save(p)
def trou(a,x,y,R,seed):
    "éclat de bois : bord clair, fond noir, fentes"
    import random; r=random.Random(seed); n=11; q=[(x+cos(k*2*pi/n)*R*r.uniform(.55,1.15),y+sin(k*2*pi/n)*R*r.uniform(.45,1)) for k in range(n)]
    a.poly([(x+(u-x)*1.18,y+(v-y)*1.18) for u,v in q],'#c79a68'); a.poly(q,'#0a0608')
    for k in range(0,n,2): u,v=q[k]; a.ink(u,v,x+(u-x)*r.uniform(1.6,2.3),y+(v-y)*r.uniform(1.6,2.3),6)
def caisse_abimee(p):
    caisse(p); a=Art(360,360,62); a.o=[re_corps(p)]
    trou(a,120,120,50,1); trou(a,250,215,40,2); trou(a,95,262,26,3)
    a.poly([(228,-4),(364,-4),(364,64),(318,46),(300,70),(262,40)],'#0a0608'); a.ink(228,2,262,40,7,'#c79a68'); a.ink(262,40,300,70,7,'#c79a68'); a.ink(318,46,362,64,7,'#c79a68')
    a.ink(150,330,210,180,7); a.ink(60,60,40,190,6); a.save(p)
def baril_abime(p):
    baril(p); a=Art(260,340,72); a.o=[re_corps(p)]
    trou(a,95,120,34,4); trou(a,170,215,40,5); a.poly([(60,250),(120,252),(112,274),(64,274)],'#0a0608'); a.ink(58,250,34,290,9,'#24545a'); a.ink(130,20,116,140,7); a.ink(200,250,190,326,7); a.save(p)
def re_corps(p):
    t=Path(p).read_text(); return t[t.index('<g filter="url(#main)">')+23:t.rindex('</g></svg>')]
def debris(p,seed,ton,cercles):
    "1,6 m x 0,55 m, planches au sol"
    a=Art(480,165,seed); r=a.r
    for k in range(13):
        x=240+(k-6)*27+r.uniform(-14,14); y=r.uniform(92,142); L=r.uniform(46,96); t=r.uniform(-.55,.55); h=r.uniform(9,14); c,d=cos(t)*L/2,sin(t)*L/2
        x=max(52,min(428,x)); q=[(x-c,y-d-h),(x+c,y+d-h),(x+c+r.uniform(-9,9),y+d+h*.4),(x-c+r.uniform(-9,9),y-d+h*.4)]
        a.poly([(u,v+7) for u,v in q],'#07040a',.7); a.poly(q,r.choice(ton)); [a.ink(*q[i],*q[(i+1)%4],5) for i in range(4)]; a.ink(q[0][0]+4,q[0][1]+4,q[1][0]-4,q[1][1]+4,3,'#c79a68')
    for x,y in cercles: a.add(f'<path d="M{x-46},{y} a46,17 0 1 1 70,13" fill="none" stroke="{INK}" stroke-width="15"/><path d="M{x-46},{y} a46,17 0 1 1 70,13" fill="none" stroke="#24545a" stroke-width="7"/>')
    a.save(p)
def caisse_debris(p): debris(p,63,['#4a3328','#543a2c','#5c4130','#6a4a34'],[])
def baril_debris(p): debris(p,73,['#4a3328','#402c24','#543a2c'],[(170,96),(330,104)])
CIEL={'nuit-turquoise':dict(haut='#020b11',bas='#1c8a88',astre='#6ff0e6',astre2='#34b8b4',halo='#38d8d0',n=[('#020f14','#06262c','#0c4247'),('#05222a','#0c484c','#1c7a78'),('#0a3a40','#17706f','#3bb3ab')],mesa=['#0b3a40','#07272d'],etoiles=230,ax=760,ay=560,ar=78),
 'aube-orange':dict(haut='#23102c',bas='#ff9a4a',astre='#ffe9a8',astre2='#ffc864',halo='#ffb050',n=[('#2a1232','#4a1f42','#7a3350'),('#5a2444','#94404e','#d8694c'),('#8e3f4c','#d9704c','#ffb468')],mesa=['#8a3f50','#5a2a48'],etoiles=60,ax=330,ay=1070,ar=130)}
def ciel(p,nom):
    c=CIEL[nom]; W,H=1080,1225; nuit=nom.startswith('nuit'); a=Art(W,H,c.get('graine',81 if nuit else 97)); r=a.r; M=(lambda u:u) if nuit else (lambda u:W-u+60); V=0 if nuit else 45
    a.add(f'<rect width="{W}" height="{H}" fill="url(#deg)"/>')
    for _ in range(c['etoiles']): a.add(f'<circle cx="{r.uniform(0,W):.0f}" cy="{r.uniform(0,900):.0f}" r="{r.choice([1,1.3,1.3,2,3])}" fill="{c["astre"]}" opacity="{r.uniform(.4,1):.2f}"/>')
    x,y,R=c['ax'],c['ay'],c['ar']; a.add(f'<circle cx="{x}" cy="{y}" r="{R*1.9}" fill="{c["halo"]}" opacity=".35" filter="url(#flou)"/><circle cx="{x}" cy="{y}" r="{R}" fill="{c["astre"]}"/>')
    import numpy as np, nuages as N
    rng=np.random.default_rng(c.get('graine',81 if nuit else 97)); C=N.rgb; F=c['n']; bas=C(c['bas'])
    if nuit: im,q=N.lune(rng,R,C(c['astre']),C(c['astre2']),C(F[2][1])*.75,C(c['haut']),C('#ffd08a')); a.o[-1]=a.o[-1].split('<circle',2)[0]+'<circle'+a.o[-1].split('<circle',2)[1]; a.add(N.vers_svg(im,x-q,y-q,2*q,2*q))
    a.add(N.vers_svg(N.filaments(rng,W,H,C(F[1][2]),.2),0,0,W,H))
    def rampe(k): t=[C(F[0][0]),C(F[0][1]),C(F[1][0]),C(F[0][2]),C(F[1][1]),C(F[1][2]),C(F[2][1]),C(F[2][2]),C(F[2][2])*.55+C(c['astre'])*.45]; return [t[max(0,min(8,int(u)))]*(1-u%1)+t[max(0,min(8,int(u)+1))]*(u%1) for u in np.linspace(k,min(8,k+6.2),8)]
    src=Path(__file__).parent/'nuages'
    for k in range(3): a.add(N.vers_svg(N.nuage(c.get('src',src)/f"{c.get('nuages','nuit' if nuit else 'jour')}-{k}.png",rampe((1.8,1.0,0)[k]),(bas,(.55,.35,.2)[k]),W,H,c.get('miroir',False)),0,0,W,H))
    for k,(cx,w,h) in enumerate(((70,250,190),(270,120,130),(400,80,90),(880,210,170),(1040,150,220),(700,90,80)) if nuit else ((40,170,120),(170,90,210),(560,140,70),(760,300,150),(960,110,240),(1060,160,130))) if 'mesas' not in c else enumerate(c['mesas']):
        y=H; q=[(cx-w*.95,y),(cx-w*.6,y-h*.45),(cx-w*.5,y-h*.96),(cx-w*.2,y-h),(cx+w*.1,y-h*.94),(cx+w*.42,y-h),(cx+w*.52,y-h*.5),(cx+w*.95,y)]
        a.poly(q,c['mesa'][0]); a.poly([(cx+w*.08,y-h*.94),(cx+w*.42,y-h),(cx+w*.52,y-h*.5),(cx+w*.95,y),(cx+w*.1,y)],c['mesa'][1])
        for i in range(7): u=cx-w*.45+i*w*.14; a.ink(u,y-h*.92,u+r.uniform(-6,6),y-h*r.uniform(.4,.6),4,c['mesa'][1])
        a.ink(*q[2],*q[3],4,c['n'][2][2]); a.ink(*q[4],*q[5],4,c['n'][2][2])
    a.add(f'<rect y="{H-190}" width="{W}" height="190" fill="url(#brume)"/>'); a.save(p)
    t=Path(p).read_text().replace('<g filter="url(#main)">','<g>',1).replace('</defs>',f'<linearGradient id="deg" x2="0" y2="1"><stop offset="0" stop-color="{c["haut"]}"/><stop offset=".45" stop-color="{c["n"][1][0]}"/><stop offset="1" stop-color="{c["bas"]}"/></linearGradient><linearGradient id="brume" x2="0" y2="1"><stop offset="0" stop-color="{c["bas"]}" stop-opacity="0"/><stop offset="1" stop-color="{c["bas"]}" stop-opacity=".75"/></linearGradient><filter id="flou" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="45"/></filter><filter id="volute" x="-15%" y="-60%" width="130%" height="220%"><feTurbulence type="fractalNoise" baseFrequency=".008 .016" numOctaves="3" seed="{c.get('graine',9 if nuit else 23)}" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="70" xChannelSelector="R" yChannelSelector="G"/></filter></defs>'); Path(p).write_text(t)
if __name__=='__main__':
    d=Path(sys.argv[1]); d.mkdir(exist_ok=True)
    for n in 'atelier wagon motrice avis_holo ballast voie voie_reflet quai chateau halle lampadaire puits caisse baril caisse_abimee baril_abime caisse_debris baril_debris'.split(): globals()[n](d/f'{n}.svg')
    for n in CIEL: ciel(d/f'ciel-{n}.svg',n)
