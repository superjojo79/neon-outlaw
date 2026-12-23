"""Pièces du saloon, avec les outils de dessin de la gare. usage : python dessiner.py <dossier>"""
import colorsys,re,sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent.parent/'kit-gare')); sys.dont_write_bytecode=True
import dessiner as g
from dessiner import Art,INK,lampe_a
from math import cos,sin,pi
BOIS={'brun':(['#4a2622','#3f201f','#542c25','#452321','#5c3228'],'#c97a4c'),'gris':(['#43303a','#3a2932','#4b3640','#352530'],'#a97a78'),'ocre':(['#6a3f26','#5e3622','#75482b','#553020'],'#e0a05c')}
VIOLET={'#7a5cff','#8a70ff','#8a7bff','#d9d2ff','#e4dcff','#f0ebff','#2a2370','#0b0830'}  # néons du quartier, hors recoloration
def chaud(p):
    "ferrures et néons froids de la gare vers les tons chauds du saloon"
    def f(m):
        r,v,b=(int(m[0][i:i+2],16) for i in(1,3,5)); l=(.3*r+.59*v+.11*b)/255
        if m[0] in('#d8fffa',): return '#fff0e4'
        if m[0] in('#1fc9c0','#22e0d4'): return '#ff3a2c'
        if (v+b)/2-r<8 or m[0]==INK or m[0] in VIOLET: return m[0]
        q=colorsys.hsv_to_rgb(.025+.03*l,.42,min(1,l*1.25+.02)); return '#%02x%02x%02x'%tuple(int(c*255) for c in q)
    p=Path(p); p.write_text(re.sub(r'#[0-9a-f]{6}',f,p.read_text()))
LET={'É':[(1,0,0,0),(0,0,0,1),(0,1,1,1),(0,.5,.8,.5),(.4,-.16,.75,-.36)],'S':[(1,.12,.75,0),(.75,0,.25,0),(.25,0,0,.15),(0,.15,0,.36),(0,.36,1,.62),(1,.62,1,.85),(1,.85,.75,1),(.75,1,.25,1),(.25,1,0,.88)],'A':[(0,1,.5,0),(.5,0,1,1),(.2,.62,.8,.62)],'L':[(0,0,0,1),(0,1,.95,1)],'O':[(.25,0,.75,0),(.75,0,1,.25),(1,.25,1,.75),(1,.75,.75,1),(.75,1,.25,1),(.25,1,0,.75),(0,.75,0,.25),(0,.25,.25,0)],'N':[(0,1,0,0),(0,0,1,1),(1,1,1,0)],'M':[(0,1,0,0),(0,0,.5,.6),(.5,.6,1,0),(1,0,1,1)],'G':[(1,.15,.75,0),(.75,0,.25,0),(.25,0,0,.25),(0,.25,0,.75),(0,.75,.25,1),(.25,1,.75,1),(.75,1,1,.8),(1,.8,1,.55),(1,.55,.55,.55)],'I':[(.5,0,.5,1)],'H':[(0,0,0,1),(1,0,1,1),(0,.5,1,.5)],'E':[(1,0,0,0),(0,0,0,1),(0,1,1,1),(0,.5,.8,.5)],'R':[(0,1,0,0),(0,0,.8,0),(.8,0,1,.2),(1,.2,.8,.5),(.8,.5,0,.5),(.45,.5,1,1)],'B':[(0,0,0,1),(0,0,.75,0),(.75,0,.95,.2),(.95,.2,.7,.48),(.7,.48,0,.48),(.7,.48,1,.75),(1,.75,.8,1),(.8,1,0,1)],'F':[(1,0,0,0),(0,0,0,1),(0,.5,.8,.5)]}
def enseigne(a,mot,cx,y,h,pas=1.0,c='#1fc9c0'):
    w=h*.62; tot=len(mot)*w*1.42*pas-w*.42; x=cx-tot/2
    for ch in mot:
        S=[(x+u*w,y+v*h,x+s*w,y+t*h) for u,v,s,t in LET[ch]]
        a.add('<g filter="url(#halo2)" opacity=".7">'+''.join(f'<path d="M{p:.0f},{q:.0f} L{r:.0f},{s:.0f}" stroke="{c if c!="#1fc9c0" else "#22e0d4"}" stroke-width="{h*.2:.0f}" stroke-linecap="round"/>' for p,q,r,s in S)+'</g>')
        for e,f in((h*.2,INK),(h*.13,c),(h*.045,'#d8fffa')): a.add(''.join(f'<path d="M{p:.0f},{q:.0f} L{r:.0f},{s:.0f}" stroke="{f}" stroke-width="{e:.0f}" stroke-linecap="round"/>' for p,q,r,s in S))
        x+=w*1.42*pas
def tube(a,pts,c='#8a70ff',e=9):
    "néon continu, avec halo"
    P='M'+' L'.join(f'{x:.0f},{y:.0f}' for x,y in pts); a.add(f'<path d="{P}" fill="none" stroke="{c}" stroke-width="{e*3}" opacity=".5" filter="url(#halo2)"/><path d="{P}" fill="none" stroke="{INK}" stroke-width="{e*1.7:.0f}"/><path d="{P}" fill="none" stroke="{c}" stroke-width="{e}"/><path d="{P}" fill="none" stroke="#e4dcff" stroke-width="{e*.35:.1f}"/>')
def cable(a,x0,y0,x1,y1,fl,e=7):
    P=f'M{x0},{y0} Q{(x0+x1)/2},{(y0+y1)/2+fl} {x1},{y1}'; a.add(f'<path d="{P}" fill="none" stroke="{INK}" stroke-width="{e}"/><path d="{P}" fill="none" stroke="#4b3640" stroke-width="{e*.4:.1f}" transform="translate(0,-1)"/>')
def boitier(a,x,y,w,h):
    "coffret électrique : grille, voyants"
    a.box(x,y,w,h,'#43303a'); a.box(x,y+h*.75,w,h*.25,'#1d0e10'); a.ink(x+4,y+5,x+w-4,y+5,3,'#a97a78')
    for i in range(3): a.ink(x+w*.12,y+h*(.4+i*.13),x+w*.6,y+h*(.4+i*.13),4)
    for i,c in enumerate(('#f0b050','#8a70ff','#58b07c')): a.box(x+w*.72,y+h*(.2+i*.18),w*.14,h*.1,c)
    a.frame(x,y,w,h,5)
def ecran(a,x,y,w,h,mode=0):
    "écran mural violet"
    a.box(x-10,y-10,w+20,h+20,'#1d0e10'); a.frame(x-10,y-10,w+20,h+20,6); a.box(x,y,w,h,'#2a2370'); a.add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="#8a7bff" opacity=".35" filter="url(#halo2)"/>')
    if mode==0:
        for i in range(5): a.box(x+w*.1,y+h*(.12+i*.17),w*a.r.uniform(.35,.8),h*.07,'#8a7bff' if i else '#f0b050')
    else: a.add(f'<path d="M{x+w*.5},{y+h*.14} C{x+w*.95},{y+h*.5} {x+w*.8},{y+h*.78} {x+w*.55},{y+h*.62} L{x+w*.64},{y+h*.86} H{x+w*.36} L{x+w*.45},{y+h*.62} C{x+w*.2},{y+h*.78} {x+w*.05},{y+h*.5} {x+w*.5},{y+h*.14}Z" fill="#8a7bff"/>')
    for j in range(int(h/9)): a.box(x,y+j*9,w,3,'#0b0830',.35)
def mur(a,x,y,w,h,b,vert=False,pas=40):
    T,H=BOIS[b]
    if vert:
        n=round(w/pas); [a.plank(x+i*w/n,y,w/n,h,True,T,H) for i in range(n)]
    else:
        n=round(h/pas); [a.plank(x,y+i*h/n,w,h/n,False,T,H) for i in range(n)]
def corniche(a,x,y,w,h=34):
    a.box(x,y,w,h,'#5a2f26'); a.box(x,y+h*.6,w,h*.4,'#2a1416'); a.ink(x,y+5,x+w,y+5,4,'#e08a55'); a.frame(x,y,w,h,6)
    for i in range(int(w/46)): u=x+23+i*46; a.box(u-7,y+h,14,20,'#3f201f'); a.frame(u-7,y+h,14,20,4)
def porte(a,x,y,w,h,b='ocre'):
    a.box(x-12,y-12,w+24,h+12,'#1d0e10'); a.frame(x-12,y-12,w+24,h+16,6); mur(a,x,y,w,h,b,True,34)
    a.window(x+w*.2,y+h*.1,w*.6,h*.34,2,2); a.frame(x+w*.16,y+h*.6,w*.68,h*.3,5); a.frame(x,y,w,h,6); a.add(f'<circle cx="{x+w*.86:.0f}" cy="{y+h*.55:.0f}" r="6" fill="#e0a84b" stroke="{INK}" stroke-width="3"/>')
def poteaux(a,W,H,y=0):
    for x in(0,W-34): a.box(x,y,34,H-y,'#4b2823'); a.box(x+21,y,13,H-y,'#241113'); a.ink(x+6,y,x+6,H,4,'#d08050'); a.frame(x,y,34,H-y,6)
def saloon(p):
    "10 m x 8,5 m, 130 px/m, fronton découpé"
    a=Art(1300,1105,101); mur(a,0,150,1300,955,'brun')
    a.poly([(230,160),(230,70),(330,70),(330,20),(970,20),(970,70),(1070,70),(1070,160)],'#3f201f'); mur(a,336,30,628,130,'gris'); mur(a,236,78,94,82,'gris'); mur(a,970,78,94,82,'gris')
    corniche(a,320,0,660,30); corniche(a,220,56,110,26); corniche(a,970,56,110,26); corniche(a,0,140,1300,36)
    enseigne(a,'SALOON',650,62,72)
    for i in range(5): a.window(100+i*250,250,110,240,2,4)
    a.beam(0,560,1300,36,False)   # caché en partie par la galerie
    for i in(0,1,3,4): a.window(90+i*250+(20 if i>1 else 0),690,150,210,3,3)
    # portes battantes
    a.box(548,664,204,441,'#1d0e10'); a.box(560,676,180,429,'#f0a040'); a.poly([(560,676),(740,676),(740,760),(560,800)],'#ffd27a',.7); a.box(610,850,26,255,'#5a2414',.8); a.add('<circle cx="623" cy="835" r="24" fill="#5a2414" opacity=".8"/>')
    for x in(560,652): mur(a,x,790,88,200,'ocre',True,30); a.frame(x,790,88,200,6); [a.ink(x+10,820+j*24,x+78,820+j*24,5) for j in range(6)]
    a.frame(548,664,204,445,8); poteaux(a,1300,1105,176); tube(a,[(40,190),(1260,190)]); tube(a,[(536,1100),(536,650),(764,650),(764,1100)],e=8)
    boitier(a,470,240,52,80); boitier(a,975,430,52,80); cable(a,496,320,1000,430,90); cable(a,60,520,470,300,60); ecran(a,1140,930,90,120,1); a.save(p); chaud(p)
def magasin(p):
    "7,5 m x 6,5 m"
    a=Art(975,845,111); mur(a,0,110,975,735,'ocre'); a.poly([(150,120),(150,60),(300,14),(675,14),(825,60),(825,120)],'#4b3640'); corniche(a,290,0,395,28); a.ink(150,60,300,16,12); a.ink(675,16,825,60,12); corniche(a,0,104,975,32)
    enseigne(a,'MAGASIN',487,46,46,c='#f0b050')
    for i in range(3): a.window(120+i*300,190,120,160,2,3)
    a.beam(0,400,975,30,False)
    for x in(80,650): a.window(x,520,240,190,4,2); a.box(x-10,726,260,119,'#3a2026'); a.frame(x-10,726,260,119,5); [a.box(x+14+k*56,640+(k%2)*16,34,70-(k%2)*16,'#5a2414',.75) for k in range(4)]
    porte(a,405,545,165,300,'brun'); poteaux(a,975,845,136); tube(a,[(44,152),(931,152)],'#f0b050',7); ecran(a,590,560,48,150); boitier(a,300,210,70,96); boitier(a,570,210,70,96); cable(a,370,250,570,250,60); cable(a,335,306,60,390,40); a.save(p); chaud(p)
def sherif(p):
    "7,5 m x 5,4 m, pierre et barreaux"
    a=Art(975,702,121); r=a.r; a.box(0,90,975,612,'#3a2932')
    for j in range(13):
        x=-r.uniform(0,60)
        while x<975: w=r.uniform(60,120); a.box(x+3,92+j*47,w-5,42,r.choice(['#5a414a','#4f3841','#654a50','#48333d'])); a.ink(x+8,97+j*47,x+w-14,97+j*47,3,'#a97a78'); a.ink(x+6,132+j*47,x+w-6,132+j*47,5); x+=w
    a.poly([(200,100),(200,30),(775,30),(775,100)],'#3f201f'); mur(a,206,34,564,66,'brun'); corniche(a,190,8,595,28); corniche(a,0,84,975,30); enseigne(a,'SHÉRIF',487,50,36,c='#f0b050')
    for x in(110,690):
        a.window(x,330,170,170,3,3)
        for k in range(6): a.ink(x+14+k*28,322,x+14+k*28,508,11); a.ink(x+12+k*28,322,x+12+k*28,508,3,'#8c6a62')
    porte(a,400,400,175,302,'brun'); q=[(487+cos(-pi/2+k*pi/5)*(34 if k%2==0 else 15),340+sin(-pi/2+k*pi/5)*(34 if k%2==0 else 15)) for k in range(10)]; a.poly(q,'#f0b050'); [a.ink(*q[k],*q[(k+1)%10],5) for k in range(10)]
    tube(a,[(40,128),(935,128)],e=7); ecran(a,610,430,60,190); ecran(a,305,430,60,190); boitier(a,20,560,60,90); cable(a,50,560,110,330,30); a.save(p); chaud(p)
def pignon(p):
    "mur de côté, 8 m x 7 m"
    a=Art(800,700,191); mur(a,0,0,800,700,'brun'); corniche(a,0,0,800,24); a.window(170,130,100,150,2,3); a.window(530,130,100,150,2,3); a.beam(0,360,800,26,False); a.window(350,450,100,130,2,2)
    tube(a,[(50,44),(750,44)],e=9); ecran(a,110,430,150,210,1); boitier(a,560,420,90,120); cable(a,600,420,690,40,30); cable(a,440,70,600,420,-40)
    for x in(0,766): a.box(x,24,34,676,'#4b2823'); a.box(x+21,24,13,676,'#241113'); a.ink(x+6,24,x+6,700,4,'#d08050'); a.frame(x,24,34,676,6)
    a.save(p); chaud(p)
def galerie(p):
    "module de 2,5 m x 3,5 m, 200 px/m, vide entre les poteaux"
    a=Art(500,700,131); mur(a,0,630,500,70,'gris',True,50); a.ink(0,628,500,628,8,'#d08050')
    a.box(0,560,500,16,'#4b2823'); a.ink(0,563,500,563,3,'#d08050'); a.frame(0,560,500,16,4)
    for x in range(50,500,50): a.box(x,480,14,84,'#4b2823'); a.ink(x+3,482,x+3,560,3,'#d08050'); a.frame(x,480,14,84,3)
    a.box(0,468,500,18,'#5a2f26'); a.ink(0,472,500,472,3,'#e08a55'); a.frame(0,468,500,18,5)
    a.box(0,70,34,564,'#5a2f26'); a.box(21,70,13,564,'#2a1416'); a.ink(6,70,6,630,4,'#e08a55'); a.frame(0,70,34,564,6)
    a.poly([(34,210),(140,84),(170,84),(34,246)],'#4b2823'); a.ink(34,210,140,84,6); a.ink(34,246,170,84,6); a.poly([(500,246),(370,84),(400,84),(500,206)],'#4b2823'); a.ink(500,246,370,84,6); a.ink(500,206,400,84,6)
    corniche(a,0,0,500,58); tube(a,[(-10,88),(510,88)],e=9); a.ink(250,78,250,130,6); lampe_a(a,250,168,1.25); a.save(p); chaud(p)
def eglise(p):
    "9 m x 17 m, 60 px/m"
    a=Art(540,1020,141); mur(a,60,560,420,460,'gris',False,30); a.poly([(30,570),(270,360),(510,570)],'#4b3640'); mur(a,190,250,160,330,'gris',False,30)
    a.poly([(30,570),(270,360),(510,570),(480,576),(270,394),(60,576)],'#2a1a20'); a.ink(30,570,270,360,8); a.ink(270,360,510,570,8); a.ink(40,562,262,368,4,'#e08a55')
    mur(a,190,250,160,250,'gris',False,30); a.frame(190,250,160,330,7); a.box(225,300,90,130,'#1d0e10'); a.poly([(236,400),(240,340),(262,316),(278,316),(300,340),(304,400)],'#d59a3f'); a.frame(225,300,90,130,6)
    a.poly([(170,256),(270,70),(370,256)],'#3a2029'); a.poly([(270,70),(370,256),(290,256)],'#1d0e10',.6); a.ink(170,256,270,70,8); a.ink(270,70,370,256,8); a.ink(178,250,266,84,4,'#e08a55'); a.box(264,6,12,72,'#e0a84b'); a.box(246,24,48,11,'#e0a84b')
    for x in(100,370): a.window(x,660,70,160,2,4)
    tube(a,[(34,556),(190,414)],e=7); tube(a,[(350,414),(506,556)],e=7); tube(a,[(182,246),(270,84),(358,246)],e=6); tube(a,[(270,4),(270,74)],e=8); tube(a,[(244,28),(296,28)],e=8)
    porte(a,215,780,110,240,'brun'); a.add(f'<circle cx="270" cy="660" r="48" fill="#f2b24a" stroke="{INK}" stroke-width="10"/>'); [a.ink(270-cos(k*pi/4)*46,660-sin(k*pi/4)*46,270+cos(k*pi/4)*46,660+sin(k*pi/4)*46,6) for k in range(4)]
    a.save(p); chaud(p)
def eolienne(p):
    "4,2 m x 11 m, 80 px/m"
    a=Art(336,880,151)
    for x0,x1 in((128,40),(208,296)): a.ink(x0,170,x1,880,20,'#4b2823'); a.ink(x0-5,170,x1-5,880,4,'#d08050')
    for y0,y1 in((300,470),(470,660),(660,870)):
        w=lambda y:40+(y-170)/710*88; a.ink(168-w(y0),y0,168+w(y1),y1,9,'#4b2823'); a.ink(168+w(y0),y0,168-w(y1),y1,9,'#4b2823'); a.ink(168-w(y0),y0,168+w(y0),y0,11,'#5a2f26')
    for k in range(14):
        t=k*2*pi/14; c=lambda d,e:(168+cos(t+e)*d,150+sin(t+e)*d); q=[c(46,-.1),c(140,-.17),c(146,.1),c(48,.1)]; a.poly(q,'#6b4038' if k%2 else '#7d4c40'); [a.ink(*q[i],*q[(i+1)%4],5) for i in range(4)]; a.ink(*c(56,-.06),*c(134,-.1),3,'#e08a55')
    a.add(f'<circle cx="168" cy="150" r="22" fill="#5a2f26" stroke="{INK}" stroke-width="7"/>'); a.add('<circle cx="168" cy="150" r="54" fill="none" stroke="#8a70ff" stroke-width="16" opacity=".5" filter="url(#halo2)"/><circle cx="168" cy="150" r="54" fill="none" stroke="#8a70ff" stroke-width="6"/>')
    for k in range(0,14,2): t=k*2*pi/14; a.add(f'<circle cx="{168+cos(t)*138:.0f}" cy="{150+sin(t)*138:.0f}" r="6" fill="#d9d2ff"/>')
    boitier(a,132,600,72,100); a.save(p); chaud(p)
def antenne(p):
    "2 m x 3 m, 130 px/m, à poser sur un toit"
    a=Art(260,390,211); a.ink(120,30,120,390,13,'#4b2823'); a.ink(116,30,116,390,3,'#d08050')
    for y,w in((60,60),(96,84),(132,60)): a.ink(120-w,y,120+w,y,8,'#5a2f26')
    a.ink(120,300,40,390,6,'#4b2823'); a.ink(120,300,200,390,6,'#4b2823'); a.add(f'<ellipse cx="182" cy="226" rx="56" ry="66" transform="rotate(24 182 226)" fill="#5a414a" stroke="{INK}" stroke-width="8"/><ellipse cx="190" cy="222" rx="38" ry="50" transform="rotate(24 190 222)" fill="#3a2932"/>'); a.ink(190,222,238,190,7); a.add('<circle cx="238" cy="190" r="9" fill="#8a70ff"/><circle cx="120" cy="28" r="22" fill="#ff5a30" opacity=".5" filter="url(#halo2)"/><circle cx="120" cy="28" r="9" fill="#ffb080"/>'); a.save(p); chaud(p)
def carte_holo(p):
    "3,4 m x 5 m, 120 px/m : carte à jouer projetée au-dessus du saloon, translucide"
    a=Art(408,600,231); V,L='#8a7bff','#d9d2ff'; a.poly([(164,596),(244,596),(390,520),(18,520)],V,.16)
    a.add(f'<rect x="20" y="16" width="368" height="504" rx="34" fill="#2a2370" opacity=".45"/><rect x="20" y="16" width="368" height="504" rx="34" fill="none" stroke="{V}" stroke-width="20" opacity=".5" filter="url(#halo2)"/><rect x="20" y="16" width="368" height="504" rx="34" fill="none" stroke="{L}" stroke-width="6"/>')
    pique=lambda x,y,k,f:f'<path transform="translate({x},{y}) scale({k})" d="M0,-100 C70,-30 100,10 78,48 C60,78 22,72 10,46 L26,100 H-26 L-10,46 C-22,72 -60,78 -78,48 C-100,10 -70,-30 0,-100Z" fill="{f}"/>'
    a.add(f'<g opacity=".6" filter="url(#halo2)">{pique(204,276,1.35,V)}</g>'+pique(204,276,1.35,V)+pique(70,150,.24,V)+f'<g transform="rotate(180 338 386)">{pique(338,386,.24,V)}</g>')
    a.add(f'<path d="M104,262 Q204,304 304,262 Q276,248 244,246 L234,196 Q204,184 174,196 L164,246 Q132,248 104,262Z" fill="#f0b050"/>')
    for u,v,k in((70,66,1),(338,470,-1)): a.add(f'<path d="M{u-20},{v+k*44} L{u},{v-k*10} L{u+20},{v+k*44} M{u-12},{v+k*24} H{u+12}" fill="none" stroke="{L}" stroke-width="7" stroke-linecap="round"/>')
    for y in range(24,516,9): a.box(22,y,364,3,'#0b0830',.36)
    a.save(p)
def enseigne_saloon(p):
    "2,6 m x 1,1 m, en saillie au-dessus de la galerie, face au joueur"
    a=Art(520,220,181); mur(a,6,46,508,168,'gris'); a.frame(6,46,508,168,9); a.box(0,14,520,16,'#5a2f26'); a.frame(0,14,520,16,5)
    for x in(80,440): a.ink(x,28,x,50,8)
    enseigne(a,'SALOON',260,82,96); a.save(p); chaud(p)
def panneau(p,mot,h,c,pas):
    a=Art(520,220,183); mur(a,6,46,508,168,'gris'); a.frame(6,46,508,168,9); a.box(0,14,520,16,'#5a2f26'); a.frame(0,14,520,16,5); tube(a,[(26,64),(494,64),(494,196),(26,196),(26,64)],c,5)
    for x in(80,440): a.ink(x,28,x,50,8)
    enseigne(a,mot,260,130-h/2,h,pas,c); a.save(p); chaud(p)
def enseigne_bar(p): panneau(p,'BAR',84,'#8a70ff',1.25)
def enseigne_magasin(p): panneau(p,'MAGASIN',62,'#f0b050',1.0)
def abreuvoir(p):
    "2,4 m x 0,8 m"
    a=Art(480,160,161); mur(a,0,14,480,146,'gris',False,48); a.box(0,0,480,18,'#5a2f26'); a.ink(0,5,480,5,4,'#e08a55'); a.frame(0,0,480,18,5)
    for x in(20,220,424): a.box(x,0,36,160,'#4b2823'); a.frame(x,0,36,160,6)
    a.save(p); chaud(p)
def terre(p):
    "4 m x 4 m, raccordable"
    a=Art(1024,1024,171); r=a.r; N=1024
    def wrap(f,x,y,m): [f(x+i,y+j) for i in(-N,0,N) for j in(-N,0,N) if -m<x+i<N+m and -m<y+j<N+m]
    for _ in range(260):
        x,y,L,h=r.uniform(0,N),r.uniform(0,N),r.uniform(40,150),r.uniform(8,34); q=[(cos(k*pi/6)*L*r.uniform(.7,1.1),sin(k*pi/6)*h*r.uniform(.6,1.1)) for k in range(12)]; c=r.choice(['#3a1a22','#341720','#42202a','#2f141d','#472329']); wrap(lambda X,Y:a.poly([(X+v,Y+u) for u,v in q],c,.6),x,y,170)
    for _ in range(420):
        x,y,L=r.uniform(0,N),r.uniform(0,N),r.uniform(12,60); s=r.uniform(-4,4); w,c=r.uniform(1.5,3.5),r.choice(['#1d0b12','#1d0b12','#6e3636','#7d4038']); wrap(lambda X,Y:a.poly([(X,Y),(X+s-w/2,Y+L/2),(X+s,Y+L),(X+s+w/2,Y+L/2)],c,.7),x,y,70)
    for _ in range(300):
        x,y,R=r.uniform(0,N),r.uniform(0,N),r.uniform(3,8); n=6; q=[(cos(k*pi/3)*R*r.uniform(.7,1.1),sin(k*pi/3)*R*r.uniform(.6,.9)) for k in range(n)]; c=r.choice(['#4a2630','#54303a','#5f3438'])
        def f(X,Y): a.poly([(X+u*1.25,Y+v*1.25+2) for u,v in q],'#17080e'); a.poly([(X+u,Y+v) for u,v in q],c); a.poly([(X+u*.5-1,Y+v*.4-1.5) for u,v in q],'#9a5648',.6)
        wrap(f,x,y,20)
    a.save(p); t=Path(p).read_text().replace('<g filter="url(#main)">','<rect width="100%" height="100%" fill="#371923"/><g>'); Path(p).write_text(t)
SRC=Path(__file__).parent/'nuages'
g.CIEL.update({'crepuscule-rouge':dict(haut='#3a0f2c',bas='#ff8436',astre='#ffd65c',astre2='#ffb040',halo='#ff9a30',n=[('#4a1430','#7a1f3a','#b3363c'),('#7a2038','#c23f3a','#f46a34'),('#a8323a','#ee6a34','#ffb050')],mesa=['#8e2f42','#5c1f3a'],etoiles=0,ax=540,ay=1070,ar=175,graine=33,src=SRC,nuages='crepuscule',mesas=((120,260,200),(330,110,120),(770,120,150),(960,280,215))),
 'nuit-violette':dict(haut='#0c0720',bas='#7a4ab0',astre='#f2e6ff',astre2='#c0a6e8',halo='#a070e8',n=[('#110a2a','#23164a','#3a2670'),('#1f1444','#412a7c','#6a4ab0'),('#33226a','#6040a4','#a884e6')],mesa=['#33225e','#1f1442'],etoiles=260,ax=250,ay=470,ar=70,graine=58,src=SRC,nuages='violette',mesas=((60,180,170),(300,330,95),(640,120,150),(990,260,190)))})
if __name__=='__main__':
    d=Path(sys.argv[1]); d.mkdir(exist_ok=True)
    for n in 'pignon saloon magasin sherif galerie eglise eolienne abreuvoir terre enseigne_saloon enseigne_bar enseigne_magasin antenne carte_holo'.split(): globals()[n](d/f'{n}.svg')
    for n in('lampadaire','caisse','baril','caisse_abimee','baril_abime','caisse_debris','baril_debris'): getattr(g,n)(d/f'{n}.svg'); chaud(d/f'{n}.svg')
    g.avis_holo(d/'avis_holo.svg')
    for n in('crepuscule-rouge','nuit-violette'): g.ciel(d/f'ciel-{n}.svg',n)
