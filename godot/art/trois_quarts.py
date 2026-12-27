"""Essai, images fixes : Vesper à la carabine, tout le corps tourné, d'après ses pièces peintes.

    python art/trois_quarts.py <sortie.png> [angles en degrés]
"""
import json, os, sys, numpy as np
from PIL import Image
from scipy import ndimage
NEW=os.environ.get('VESPER')=='vesper2'     # le nouveau dessin, voir art/vesper2.py
D='personnages/vesper2/' if NEW else 'personnages/vesper/'
meta=json.load(open(D+'pieces.json'))['pieces']; sheet=np.asarray(Image.open(D+'pieces.webp').convert('RGBA')).astype(np.float32)
M=60; H=640; W=700    # toile, 1 px = 2 unités, marge à gauche
def piece(n):
    x,y,w,h=meta[n]['region']; cx,cy=meta[n]['corner']
    c=np.zeros((H,W,4),np.float32); X,Y=int(round(cx/2)),int(round(cy/2))+10
    c[Y:Y+h,X:X+w]=sheet[y:y+h,x:x+w]; c[...,:3]*=c[...,3:]/255
    return c
def P(u): return np.array([u[0]/2,u[1]/2+10],float)
def warp(c,A,o):     # sortie -> entrée : e = A*s+o  (x,y)
    m=np.array([[A[1][1],A[1][0]],[A[0][1],A[0][0]]]); off=[o[1],o[0]]
    return np.stack([ndimage.affine_transform(c[...,i],m,off,order=1) for i in range(4)],-1)
def limb(n,a,b,qa,qb,wide=1.0,flip=False,src=None):
    """Pièce dont l'axe a->b va de qa à qb."""
    a,b=P(a),P(b); qa,qb=np.array(qa,float),np.array(qb,float)
    u=(b-a); L=np.hypot(*u); u/=L; v=np.array([-u[1],u[0]])
    q=(qb-qa); Q=np.hypot(*q); q/=Q; r=np.array([-q[1],q[0]])*(-1 if flip else 1)
    # s = qa + q*(e·u)*Q/L + r*(e·v)*wide
    F=np.outer(q,u)*Q/L+np.outer(r,v)*wide
    A=np.linalg.inv(F); return warp(piece(n) if src is None else src,A,a-A@qa)
def cyl(c,axis,yaw,depth=.62,smooth=14,to=None,edge=.86,plain=None):
    edge=.985-(.985-edge)*min(1,abs(np.degrees(yaw))/25)
    """Tourne une pièce comme un volume à section elliptique autour de x=axis."""
    al=c[...,3]>60; out=np.zeros_like(c); xs=np.arange(W)
    rows=np.where(al.any(1))[0]
    l=np.array([np.where(al[y])[0][0] for y in rows],float); r=np.array([np.where(al[y])[0][-1] for y in rows],float)
    l,r=ndimage.gaussian_filter1d(ndimage.minimum_filter1d(l,9),smooth),ndimage.gaussian_filter1d(ndimage.maximum_filter1d(r,9),smooth)
    to=axis if to is None else to
    for y,a0,a1 in zip(rows,l,r):
        mid=(a0+a1)/2; a=max(4,(a1-a0)/2); b=a*depth
        R=np.hypot(a*np.cos(yaw),b*np.sin(yaw)); d=np.arctan2(b*np.sin(yaw),a*np.cos(yaw))
        ctr=to+(mid-axis)*np.cos(yaw)
        s=(xs-ctr)/R; ok=np.abs(s)<1
        t=np.arcsin(np.clip(s,-1,1))+d
        # Au-delà du bord dessiné, le tissu continue en miroir, à pas constant.
        lim=np.arcsin(edge); e=np.abs(t)
        p=np.where(e<lim,np.sin(np.minimum(e,lim)),edge-(e-lim)*.6)
        src=mid+a*np.sign(t)*p
        mix=np.clip((e-lim+.12)/.24,0,1); mix=mix*mix*(3-2*mix)
        lit=np.where(e>lim,1-.30*np.clip((e-lim)/.5,0,1),1)
        for i in range(4): out[y,:,i]=np.where(ok,np.interp(src,xs,c[y,:,i])*(1 if plain is None else 1-mix)+(0 if plain is None else mix*np.interp(src,xs,plain[y,:,i])),0)*(lit if i<3 else 1)
    # ombre du flanc découvert
    return out
def clean(n,a,b,r):
    c=piece(n); a,b=P(a),P(b); y,x=np.mgrid[0:H,0:W]; d=b-a; t=np.clip(((x-a[0])*d[0]+(y-a[1])*d[1])/(d@d),0,1)
    return c*np.clip(r+.5-np.hypot(x-a[0]-t*d[0],y-a[1]-t*d[1]),0,1)[...,None]
SLEEVE=None
def trim(c,r=4):
    a=ndimage.grey_opening(c[...,3],(2*r+1,2*r+1)); return c*(np.minimum(a,c[...,3])/np.maximum(c[...,3],1))[...,None]
def halo(c):
    a=np.clip(ndimage.gaussian_filter(c[...,3]/255,2.2)*1.5,0,1)*.42; return np.concatenate([np.array([70,150,140])*a[...,None],a[...,None]*255],-1)
def outline(c):
    """Liseré du dessin d'origine : trait sombre, filet orangé, halo turquoise."""
    al=c[...,3]/255; ins=ndimage.gaussian_filter(ndimage.minimum_filter(al,5),.7); k=np.clip(al-ins,0,1)[...,None]
    c=c.copy(); c[...,:3]=c[...,:3]*(1-.75*k)+np.array([150,72,30])*k*.75*al[...,None]; return c
def over(b,t): return t+b*(1-t[...,3:]/255)
def shade(c,k): c=c.copy(); c[...,:3]*=k; return c
def ik(a,b,l1,l2,s):
    a,b=np.array(a,float),np.array(b,float); d=b-a; D=np.hypot(*d); D2=min(max(D,abs(l1-l2)+1),l1+l2-1); d/=D
    x=(l1*l1+D2*D2-l2*l2)/(2*D2); h=np.sqrt(max(0,l1*l1-x*x)); return a+d*x+np.array([-d[1],d[0]])*h*s
AX=327.; GA=(722,276); GT=(1016,107)
def gun(stock,tip,flip=False): return limb('carb_gun',GA,GT,stock,tip,flip=flip)
def body(yaw):
    c=np.zeros((H,W,4),np.float32); right=yaw>0; big=abs(np.degrees(yaw))>25
    cs,sn=np.cos(yaw),np.sin(yaw)
    turn=lambda n,ax=AX,**k: cyl(piece(n),ax,yaw,**k)
    # jambes : écart tourné sur le sol
    hip=AX; L=[]
    for leg,sx in (('l',-1),('r',1)):
        f='foot_r' if (right and big) else 'foot_l' if big else 'foot_'+leg
        src='l' if f=='foot_l' else 'r'
        base={'l':(490,1095),'r':(805,1095)}[src]; knee={'l':(510,890),'r':(775,890)}[src]; top={'l':(560,640),'r':(735,640)}[src]
        x=AX-8+sx*79*cs*(1 if not big else .95)-0; dep=-sx*sn*(1)      # le pied du côté du but avance
        y=P(base)[1]-dep*9
        hipx=AX+sx*42*cs; ank=np.array([x,y]); kn=np.array([(hipx+x)/2+ (6*np.sign(yaw) if big else sx*3),P(knee)[1]-dep*5])
        L.append((-dep if True else 0,[limb('thigh_'+src,top,knee,(hipx,P(top)[1]),kn),limb('shin_'+src,knee,base,kn,ank),limb(f,base,(base[0],1180),ank,ank+[0,42.5])],dep))
    for _,ps,dep in sorted(L,key=lambda q:q[0]):
        for p in ps: c=over(c,shade(p,.8 if dep>.3 else 1))
    coat=np.zeros_like(c)
    for n in ('lining','coat_l','coat_r'): coat=over(coat,piece(n))
    coat=outline(trim(cyl(coat,AX,yaw,depth=.72))) if big else cyl(coat,AX,yaw,depth=.72)
    torso,plain=cloth(); torso=cyl(torso,AX-8,yaw,depth=.66,to=AX,plain=plain)
    if big: torso=outline(torso)
    head=over(piece('head'),piece('hat')*0); head=head
    hat=piece('hat')
    scarf=piece('scarf')
    sh=P((0,352))[1]
    sR=np.array([AX+66*cs,sh+4*max(0,sn)]); sL=np.array([AX-68*cs,sh+4*max(0,-sn)])
    return c,coat,torso,head,hat,scarf,sR,sL
def cloth():
    """Buste, et le même en drap uni : sans cartouchière, ni la zone jamais dessinée sous l'écharpe."""
    t=piece('carb_body'); y,x=np.mgrid[0:H,0:W]
    x0,x1,y0,y1=352,384,222,268       # drap propre, à droite de la cartouchière
    u=(x*1.0+y*.35)%(2*(x1-x0)); v=(y+x*.2)%(2*(y1-y0)); u=np.where(u<x1-x0,u,2*(x1-x0)-u); v=np.where(v<y1-y0,v,2*(y1-y0)-v)
    tile=np.stack([ndimage.map_coordinates(t[...,i],[y0+v,x0+u],order=1) for i in range(3)],-1)
    a=t[...,3:]/255; sh=(.80+.20*np.cos((x-AX)/70.))[...,None]
    w=ndimage.gaussian_filter(((y<292)).astype(np.float32),2)[...,None]
    plain=np.concatenate([t[...,:3]*(1-w)+tile*sh*a*w,t[...,3:]],-1)
    q=np.zeros((H,W),np.float32)      # sous l'écharpe
    from PIL import ImageDraw
    im=Image.new('L',(W,H)); ImageDraw.Draw(im).polygon([tuple(P(k)) for k in SCARF_ZONE],fill=255); q=ndimage.gaussian_filter(np.asarray(im)/255.,1.2)[...,None]
    return (t if NEW else t*(1-q)+plain*q),plain   # le nouveau buste est peint jusque sous l'écharpe
SCARF_ZONE=[(384,272),(484,300),(534,283),(644,268),(752,285),(746,303),(694,338),(624,374),(574,405),(484,400),(384,400)]
def sleeve(a,b,flip=False,wide=1.0):
    global SLEEVE
    if SLEEVE is None: SLEEVE=clean('arm_l',(478,410),(452,540),25)
    return limb('arm_l',(482,392),(448,556),a,b,flip=flip,src=SLEEVE,wide=wide)
def fore(e,h,flip=False,wide=1.0): return limb('fore_l',(452,548),(420,715),e,h,flip=flip,wide=wide)
def pose(deg,cap=None):
    yaw=np.radians(deg); c,coat,torso,head,hat,scarf,sR,sL=body(yaw); hx=14*np.sin(yaw)
    cap=np.radians(deg*1.1 if cap is None else cap); d=np.array([np.sin(cap),-np.cos(cap)]); k=min(1,abs(np.sin(cap))/.88)
    size=626.; feet=np.array([313.,600.])
    x=.150+(.095-.150)*k; y=-.715-.025*k; L=.24*(.62+.38*k)*size
    if deg<-25: x=.046-x
    tip=feet+np.array([x,y])*size+d*L; full=170*(.62+.38*k); st=tip-d*full
    mv=lambda p,x,y=0: ndimage.shift(p,(y,x,0),order=1)
    top=lambda c: over(over(over(c,mv(head,hx)),mv(hat,hx)),mv(scarf,hx*.4))
    hold=st+d*full*.46+[2,8]
    if deg>25:
        far=np.array([AX+20,sL[1]+22]); e=np.array([hold[0]-14,hold[1]+62])
        c=over(c,shade(sleeve(far,e),.75)); c=over(c,shade(fore(e,hold+[2,6]),.85))
        c=over(over(over(c,halo(over(coat,torso))),coat),torso); c=top(c); c=over(c,gun(st,tip))
        grip=st+d*full*.20+[0,8]; e=sR+[34,40]
        c=over(c,sleeve(sR+[-16,-2],e,flip=True,wide=1.15)); c=over(c,fore(e,grip,flip=True))
    elif deg<-25:
        e=sR+[34,18]; c=over(c,shade(sleeve(sR+[-4,6],e,flip=True),.75)); 
        c=over(c,gun(st,tip,flip=True))
        # La main droite, au pontet, se voit devant le menton.
        g=st+d*full*.30+[0,8]; c=over(c,shade(fore(g+[30,34],g,flip=True),.8))
        c=over(over(over(c,halo(over(coat,torso))),coat),torso)
        hold=st+d*full*.62+[2,6]; s=sL+[12,-4]; e=np.array([(s[0]+hold[0])/2-10,s[1]+26])
        c=over(c,sleeve(s,e,wide=1.35)); c=top(c); c=over(c,fore(e+[3,2],hold,wide=.95))
    else:
        e=sL+[-26,46]; c=over(c,fore(e,e+[34,-50])); c=over(c,sleeve(sL+[6,4],e))
        c=over(c,gun(st,tip)); c=over(over(over(c,halo(over(coat,torso))),coat),torso); c=top(c)
        grip=st+[2,2]; e=sR+[36,40]
        c=over(c,sleeve(sR+[-6,2],e,flip=True,wide=1.1)); c=over(c,fore(e,grip,flip=True))
    return c
if __name__=='__main__':
    ds=[float(v) for v in sys.argv[2:]] or [-55,8,55]; np.savez_compressed(sys.argv[1]+'.npz',*[pose(d) for d in ds])
    z=np.load(sys.argv[1]+'.npz'); ims=[]
    for k in z.files:
        c=z[k]; ims.append((c[...,:3]*1.15+np.array([44,40,60],np.float32)*(1-c[...,3:]/255))[30:625,40:640])
    Image.fromarray(np.concatenate(ims,1).clip(0,255).astype('uint8')).save(sys.argv[1])
