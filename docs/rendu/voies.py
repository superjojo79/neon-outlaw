"""Remplace la voie géante de la gare peinte par un faisceau de voies à l'échelle."""
import sys
import numpy as np
from PIL import Image,ImageFilter
S=3.6;h=262.;cx=205.;F=730.
src=np.asarray(Image.open(sys.argv[1] if len(sys.argv)>1 else 'gare-peinte-hd.webp').convert('RGB'),np.float32)
H,W=src.shape[:2]
raw=src.copy()
def samp(a,x,y):
    x=np.clip(x,0,a.shape[1]-1.01);y=np.clip(y,0,a.shape[0]-1.01);i=x.astype(int);j=y.astype(int);u=(x-i)[...,None];v=(y-j)[...,None]
    return (a[j,i]*(1-u)+a[j,i+1]*u)*(1-v)+(a[j+1,i]*(1-u)+a[j+1,i+1]*u)*v
# painted track, flattened: 220 px per metre
R=220;Ho=.938;Z0,Z1=F*Ho/(432-h),F*Ho/(338-h)
zs=np.arange(Z0,Z1,1/R);xs=np.arange(-1.12,1.12,1/R)
X,Z=np.meshgrid(xs,zs);yo=h+F*Ho/Z;ko=F/Z
track=samp(src,(cx+X*ko)*S,yo*S)
track=np.concatenate([track,track[::-1]])
# even out the painted light along the track
m=track.mean((1,2),keepdims=True);track=track*(m.mean()/np.maximum(m,1))**.8
# gravel from the foreground
g=src[int(596*S):int(634*S),int(70*S):int(330*S)]
g=np.concatenate([g,g[::-1]]);g=np.concatenate([g,g[:,::-1]],1)
def mips(a,n=6):
    out=[a]
    for _ in range(n):
        im=Image.fromarray(out[-1].clip(0,255).astype(np.uint8));out.append(np.asarray(im.resize((max(2,im.width//2),max(2,im.height//2)),4),np.float32))
    return out
def tile(ms,u,v,foot):  # u,v in full texels
    l=np.clip(np.log2(np.maximum(foot,1)),0,len(ms)-1.001);out=np.zeros(u.shape+(3,),np.float32)
    for n in range(len(ms)):
        w=np.clip(1-np.abs(l-n),0,1)
        if w.max()==0: continue
        a=ms[n];s0=a.shape[1]/ms[0].shape[1];s1=a.shape[0]/ms[0].shape[0]
        out+=samp(a,(u*s0)%(a.shape[1]-1),(v*s1)%(a.shape[0]-1))*w[...,None]
    return out
y0=int(264*S);yy,xx=np.mgrid[y0:H,0:W].astype(np.float32);ys=yy/S;Hn=5.85
Zn=F*Hn/(ys-h);k=F/Zn;Xn=(xx/S-cx)/k
foot=R*Zn/F/S*np.sqrt(Zn/Hn)  # texels per pixel, between both axes
tm=mips(track);gm=mips(g)
rng=np.random.default_rng(4);n=np.asarray(Image.fromarray((rng.random((40,40))*255).astype(np.uint8)).resize((512,512),3),np.float32)[...,None]/255
c,e=np.cos(.5),np.sin(.5)
ga=tile(gm,(Xn*c+Zn*e)*75,(Zn*c-Xn*e)*75,foot*.33);gb=tile(gm,(Xn*c-Zn*e)*121+300,(Zn*c+Xn*e)*121+90,foot*.53);av=g.mean((0,1));gr=av+.5*(ga-av)+.6*(gb-av);gr=(gr*.8+gr.mean(2,keepdims=True)*.2)*(.45+.75*samp(n,(Xn*14)%510,(Zn*9)%510))
sp=4.3;q=np.round(Xn/sp);dx=Xn-q*sp
t=tile(tm,(dx+1.12)*R,(Zn+q*1.7)*R,foot)
mask=np.clip((1.10-np.abs(dx))/.07,0,1)*(np.abs(q)<=3)
out=gr*(1-mask[...,None])+t*mask[...,None]
# painted glow of the station on the yard
far=np.exp(-(ys-h)/26)[...,None];side=np.exp(-((xx/S-cx)/120)**2)[...,None]
out=out*(1.15-.25*np.clip((ys-300)/400,0,1)[...,None])+np.array([14,62,66])*far*(.45+.55*side)
warm=np.exp(-((ys-292)/22)**2)[...,None]*(np.exp(-(xx/S/75)**2)+np.exp(-((400-xx/S)/75)**2))[...,None];out+=np.array([20,12,4])*warm
# The painting is 414 x 623. Give it back its proportions about the horizon and
# paint the missing sky with a moonless copy, folded so no building reappears.
Q=700/400/(623/414);TOP=-205;FOLD=84
rows=np.arange(int(TOP*S),H)/S;so=h+(rows-h)*Q
moon=raw.copy();my,mx=np.mgrid[0:int(FOLD*S),0:W]/S
w=np.clip((62-np.hypot(mx-270,(my-49)/Q))/22,0,1)[...,None]
moon[:len(my)]=raw[:len(my)]*(1-w)+np.roll(raw,int(125*S),1)[:len(my)]*w
fold=np.abs((so+FOLD)%(2*FOLD)-FOLD)
gx=np.arange(W)[None]/S*np.ones((len(rows),1))
sky=samp(moon,gx*S,(fold[:,None]*S)*np.ones((1,W)))
sky*=np.clip(1+so/230,.2,1)[:,None,None]
base=samp(raw,gx*S,(np.maximum(so,0)[:,None]*S)*np.ones((1,W)))
b=np.clip(so/10,0,1)[:,None,None];plate=sky*(1-b)+base*b
res=plate[-H:].copy();src=res.copy()
# keep the platforms: their edges run from the horizon to the sides of the picture
lx=np.interp(h+(ys[:,0]-h)*Q,[264,268,275,284,293,300],[165,140,95,45,8,-30]);rx=np.interp(h+(ys[:,0]-h)*Q,[264,268,275,284,293,300],[245,272,315,360,392,430])
a=np.clip((xx/S-lx[:,None])/4,0,1)*np.clip((rx[:,None]-xx/S)/4,0,1)*np.clip((ys-265)/9,0,1);a=a[...,None]
res[y0:]=src[y0:]*(1-a)+out*a
plate[-H:]=res
im=Image.fromarray(plate.clip(0,255).astype(np.uint8));im.save(sys.argv[2] if len(sys.argv)>2 else 'yard.png',quality=93)
