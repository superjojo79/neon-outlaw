"""Lune, voiles et mise en couleur des nuages rendus par nuages_blender.py. Renvoie des images RGBA, incrustées dans le SVG du ciel."""
import base64,io
import numpy as np
from PIL import Image
def rgb(h): return np.array([int(h[i:i+2],16) for i in(1,3,5)],np.float32)
def bruit(rng,h,w,taille,octaves=4):
    "bruit fractal centré, amplitude voisine de 1 ; taille = (x, y) en pixels"
    o=np.zeros((h,w),np.float32); amp=1.
    for k in range(octaves):
        a,b=max(2,int(h/taille[1]*2**k)+3),max(2,int(w/taille[0]*2**k)+3); g=Image.fromarray(rng.uniform(-1,1,(a,b)).astype(np.float32)); o+=amp*np.asarray(g.resize((w,h),3)); amp*=.5
    return o
def aplats(v,rampe):
    "v de 0 à 1, coupé en tons nets"
    n=len(rampe); return np.array(rampe)[np.clip((v*n).astype(int),0,n-1)]
def vers_svg(im,x,y,w,h):
    b=io.BytesIO(); im.save(b,'PNG'); return f'<image x="{x:.1f}" y="{y:.1f}" width="{w}" height="{h}" href="data:image/png;base64,{base64.b64encode(b.getvalue()).decode()}"/>'
def kuwahara(a,r):
    "lissage de peintre : garde les bords, regroupe les tons"
    def moy(q,sy,sx):
        c=np.pad(np.pad(q,r,mode='edge').cumsum(0).cumsum(1),((1,0),(1,0))); h,w=q.shape; y,x=(r if sy>0 else 0),(r if sx>0 else 0); n=r+1
        return (c[y+n:y+n+h,x+n:x+n+w]-c[y:y+h,x+n:x+n+w]-c[y+n:y+n+h,x:x+w]+c[y:y+h,x:x+w])/n/n
    a=a.astype(np.float64); M=[moy(a,y,x) for y in(-1,1) for x in(-1,1)]; V=[moy(a*a,y,x) for y in(-1,1) for x in(-1,1)]; V=np.array(V)-np.array(M)**2; return np.take_along_axis(np.array(M),V.argmin(0)[None],0)[0].astype(np.float32)
def nuage(gris,rampe,brume,W,H,miroir=False):
    "rendu gris de Blender -> aplats de la palette du ciel, bords légèrement fondus"
    im=Image.open(gris).convert('RGBA').resize((W,H),3); im=im.transpose(0) if miroir else im
    a=np.asarray(im,np.float32)/255; al=a[...,3]; l=kuwahara(a[...,:3].mean(-1),5); p=l[al>.6]; lo,hi=np.percentile(p,2),np.percentile(p,98); v=(.1+.9*np.clip((l-lo)/(hi-lo),0,1)**.85)*.98
    n=len(rampe); u=v*(n-1); i=np.floor(u).astype(int).clip(0,n-2); f=np.clip((u-i-.5)*3.2+.5,0,1)[...,None]; R=np.array(rampe); c=R[i]*(1-f)+R[i+1]*f
    y=(np.linspace(0,1,H)**2*brume[1])[:,None,None]; c=c*(1-y)+brume[0]*y; return Image.fromarray(np.dstack([c,np.clip((al-.12)/.62,0,1)*255]).clip(0,255).astype(np.uint8))
def filaments(rng,W,H,coul,force=.5):
    "cirrus : voiles étirés, derrière les cumulus"
    w,h=W,H; b=bruit(rng,h,w,(420,26),5); m=bruit(rng,h,w,(380,170),2); yy=np.mgrid[0:h,0:w][0]/h; a=np.clip((b*.7+m*.7-.42)*3,0,1); a=np.floor(a*3)/3*force*np.clip(1.15-yy,0,1); return Image.fromarray(np.dstack([np.full((h,w,3),coul,np.float32),a*255]).astype(np.uint8))
def lune(rng,R,clair,moyen,sombre,fond,neon):
    "lune gibbeuse : mers, cratères à rayons, terminateur, lumières de colonies dans l'ombre"
    k=4; n=int(2*(R+4)*k); yy,xx=np.mgrid[0:n,0:n].astype(np.float32); c=n/2; u,v=(xx-c)/(R*k),(yy-c)/(R*k); q=u*u+v*v; z=np.sqrt(np.clip(1-q,0,1)); d=q<1
    lon,lat=np.arctan2(u,z),np.arcsin(np.clip(v,-1,1)); px,py=(lon/np.pi+.5)*(n-1),(lat/np.pi+.5)*(n-1); I,J=px.astype(int).clip(0,n-1),py.astype(int).clip(0,n-1)
    mers=bruit(rng,n,n,(n*.3,n*.3),5)[J,I]; grain=bruit(rng,n,n,(n*.07,n*.07),4)[J,I]
    H=mers*0; t=.74-.2*(mers>.18)-.13*(mers>.5)+.05*grain; relief=np.zeros_like(t)
    for i in range(46):
        a=rng.uniform(0,2*np.pi); e=np.sqrt(rng.uniform(0,.9)); cu,cv=np.cos(a)*e,np.sin(a)*e; cz=np.sqrt(max(1-cu*cu-cv*cv,.05)); r=rng.uniform(.018,.05) if i>9 else rng.uniform(.06,.13)
        dist=np.arccos(np.clip(u*cu+v*cv+z*cz,-1,1))/r*(1+.06*grain); w=((u-cu)*-.75+(v-cv)*-.55)/r
        t=np.where(dist<.82,t-.1,t); anneau=np.exp(-((dist-.95)/.17)**2); relief+=anneau*w*.2*np.where(dist<.95,-1,1); 
        if i in(1,4):
            ang=np.arctan2(v-cv,u-cu); ray=np.clip(np.sin(ang*9+rng.uniform(0,6))*.6+np.sin(ang*17)*.5-.25,0,1)*np.exp(-dist/3.4)*(dist>1); t+=ray*.3
    jour=np.clip((u*-.62+v*-.42+z*.62)*2.1+.42,0,1); s=np.clip((t+relief)*(.3+.7*jour)*(.82+.18*z),0,.999)*(jour>.03)
    ramp=[fond*.6+sombre*.4,sombre*.8+fond*.2,sombre,sombre*.45+moyen*.55,moyen,moyen*.5+clair*.5,clair,clair*.6+255*.4]; col=aplats(np.clip(s*1.12,0,.999),ramp)
    nuit=(jour<.16)&(q<.93); semis=np.zeros((n,n),np.float32); P=np.argwhere(nuit)
    for _ in range(11):
        y,x=P[rng.integers(len(P))]
        for _ in range(9): a,b=(np.array([y,x])+rng.normal(0,R*k*.045,2)).astype(int); r=int(rng.choice([2,2,3])); semis[max(a-r,0):a+r,max(b-r,0):b+r]=1
    semis*=nuit; col=col*(1-semis[...,None])+neon*semis[...,None]
    bord=(q>.955)&d; col[bord]=col[bord]*.55+fond*.45; lis=(q>.93)&(q<=.955)&(jour>.5); col[lis]=clair*.4+255*.6
    return Image.fromarray(np.dstack([col,np.clip((1-np.sqrt(q))*R*k,0,1)*255]).clip(0,255).astype(np.uint8)).resize((n//2,n//2),1),R+4
