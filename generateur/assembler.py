"""Contrôle un niveau, puis l'assemble avec son kit.
usage : python assembler.py <niveau.json> <sortie.png> [dossier des planches de personnages]
Repère : x en mètres depuis l'axe, z en mètres depuis la caméra, y en hauteur.
"""
import json,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
ICI=Path(__file__).parent; S,TOP,CX=2.7,-188,203.; W,HT=int(400*S),int(888*S); DEMI=2.87
TYPES={'bandit','robot','drone','enforcer','sniper','charger','explosive','rider'}; FORMES={'libre','line','flanks','wedge'}

def controler(n,kit):
    e=[]; P=kit['pieces']; zo=n.get('zone',{}); av,ap=zo.get('avant',10.5),zo.get('apparition',37.8)
    if n.get('format')!=1: e.append('format inconnu')
    for c in('id','titre','acte','description','graine','musique','kit','ambiance','sol','ennemis'):
        if c not in n: e.append(f'champ manquant : {c}')
    if n.get('ambiance') not in kit['ambiances']: e.append(f"ambiance inconnue : {n.get('ambiance')}")
    if n.get('sol',{}).get('matiere') not in kit['sols']: e.append('matière de sol inconnue')
    if n.get('sol',{}).get('voies') and 'voie' not in kit['sols']: e.append('ce kit n\'a pas de voie')
    for d in n.get('decor',[])+n.get('couverts',[]):
        p=P.get(d['piece'])
        if not p: e.append(f"pièce inconnue : {d['piece']}"); continue
        z=d['z']
        if isinstance(z,list):
            m=(z[1]-z[0])/p.get('module',1)
            if p['type']!='volume' or m<.99 or abs(m-round(m))>.01: e.append(f"{d['piece']} : longueur {z} non multiple de {p.get('module')} m")
        if d in n.get('decor',[]):
            if p['type']=='plat': continue
            bord=abs(d['x'])-(p['largeur']/2 if p.get('ancre')!='face' else 0)
            if bord<DEMI and (z[0] if isinstance(z,list) else z)<ap+2: e.append(f"{d['piece']} en x={d['x']} : empiète sur la zone de jeu")
    for c in n.get('couverts',[]):
        p=P.get(c['piece'],{'largeur':0})
        if not (av+3<c['z']<ap-3 and abs(c['x'])+p['largeur']/2<=DEMI+.05): e.append(f"couvert {c['piece']} hors zone : x={c['x']}, z={c['z']}")
        if c.get('contact') not in('caisse','barriere'): e.append(f"couvert {c['piece']} : contact absent ou inconnu")
    cs=n.get('couverts',[])
    for c in cs:  # passage libre : 1,2 m au moins à chaque rangée
        occ=sorted((o['x']-P.get(o['piece'],{}).get('largeur',0)/2,o['x']+P.get(o['piece'],{}).get('largeur',0)/2) for o in cs if abs(o['z']-c['z'])<1.5)
        g,x=0,-DEMI
        for a,b in occ: g=max(g,a-x); x=max(x,b)
        if max(g,DEMI-x)<1.2: e.append(f"passage bloqué vers z={c['z']}"); break
    for i,a in enumerate(cs):  # deux couverts voisins décalés en profondeur forment un recoin où un ennemi se coince
        for b in cs[i+1:]:
            ecart=abs(a['x']-b['x'])-(P.get(a['piece'],{}).get('largeur',0)+P.get(b['piece'],{}).get('largeur',0))/2
            if ecart<.6 and 0<abs(a['z']-b['z'])<1.5: e.append(f"couverts voisins décalés : {a['piece']} z={a['z']} et {b['piece']} z={b['z']}, leur donner le même z")
    if ('vagues' in n)==('tirage' in n): e.append('il faut « vagues » ou « tirage », pas les deux')
    for v in n.get('vagues',[]):
        if set(v['composition'])-TYPES: e.append(f"ennemi inconnu : {set(v['composition'])-TYPES}")
        if v['formation'] not in FORMES or v['cadence']<=0: e.append('formation ou cadence invalide')
    t=n.get('tirage')
    if t:
        if (set(t['types'])|set(t.get('ouverture',[])))-TYPES: e.append('ennemi inconnu dans le tirage')
        if t['formation'] not in FORMES or t['cadence']<=0 or t['total']<1 or t['taille_vague']<1: e.append('tirage invalide')
    mp=n.get('ennemis',{}).get('max_presents',1)
    if not isinstance(mp,int) or mp<1: e.append('max_presents doit être un entier positif')
    if n.get('ennemis',{}).get('dernier') not in(None,'marshal','boss'): e.append('dernier ennemi inconnu')
    return e

class Scene:
    def __init__(s,n,kit,dossier):
        s.n,s.kit,s.d=n,kit,dossier; c=kit['camera']; s.H,s.F,s.HZ=c['hauteur'],c['focale'],c['horizon']; s.am=kit['ambiances'][n['ambiance']]; s.cache={}
        yy,xx=np.mgrid[0:HT,0:W].astype(np.float32); s.X,s.Y=xx/S-CX,yy/S+TOP-s.HZ; s.brume=np.array(s.am['brume'],np.float32)
    def tex(s,ref,teinte=True):
        k=str(ref)
        if k in s.cache: return s.cache[k]
        f,*r=ref if isinstance(ref,list) else [ref]; im=Image.open(s.d/f).convert('RGBA')
        if r: im=im.crop((int(r[0]*im.width),int(r[1]*im.height),int(r[2]*im.width),int(r[3]*im.height)))
        a=np.asarray(im,np.float32); a=s.teinter(a) if teinte else a; m=a[...,3:]/255; a=np.concatenate([a[...,:3]*m,a[...,3:]],2); out=[a]   # alpha prémultiplié
        while min(out[-1].shape[:2])>4:
            q=out[-1]; h,w=q.shape[0]//2*2,q.shape[1]//2*2; q=q[:h,:w]; out.append((q[::2,::2]+q[1::2,::2]+q[::2,1::2]+q[1::2,1::2])/4)
        s.cache[k]=out; return out
    def teinter(s,a):
        "ambiance : les tons froids prennent la teinte, lampes et néons restent"
        f=s.am['force']
        if not f: return a
        a=a.copy(); r,g,b=a[...,0],a[...,1],a[...,2]; l=.3*r+.59*g+.11*b; froid=np.clip((150-l)/60,0,1)*f*(np.clip((165-(a[...,:3].max(-1)-a[...,:3].min(-1)))/40,0,1) if s.am.get('cible')=='tout' else np.clip(((g+b)/2-r+14)/30,0,1))
        for i in range(3): a[...,i]=a[...,i]*(1-froid)+np.minimum(255,l*1.15*s.am['teinte'][i])*froid
        return a
    def lire(s,ms,u,v,foot,wrap=False):
        l=np.clip(np.log2(np.maximum(foot,1)),0,len(ms)-1); out=np.zeros(u.shape+(4,),np.float32)
        for k,a in enumerate(ms):
            w=np.clip(1-np.abs(l-k),0,1); q=w>0
            if not q.any(): continue
            h,wd=a.shape[:2]; x,y=u[q]*wd-.5,v[q]*h-.5; i,j=np.floor(x).astype(int),np.floor(y).astype(int); fx,fy=(x-i)[:,None],(y-j)[:,None]
            g=(lambda dj,di:a[(j+dj)%h,(i+di)%wd]) if wrap else (lambda dj,di:a[(j+dj).clip(0,h-1),(i+di).clip(0,wd-1)])
            out[q]+=w[q][:,None]*((g(0,0)*(1-fx)+g(0,1)*fx)*(1-fy)+(g(1,0)*(1-fx)+g(1,1)*fx)*fy)
        return out
    def poser(s,q,c,z,ombre=1.):
        f=np.clip((z-16)/190,0,.45)[:,None]; a=c[:,3:]/255; s.o[q]=s.o[q]*(1-a)+c[:,:3]*ombre*(1-f)+s.brume*.62*f*a
    def cote(s,ref,x,z0,z1,h,mod):
        with np.errstate(all='ignore'): k=np.where(s.X*np.sign(x)>1,s.X/x,np.nan); z=s.F/k; y=s.H-s.Y/k; q=(z>=z0)&(z<=z1)&(y>=0)&(y<=h)
        if not q.any(): return
        t=s.tex(ref); z,y,kk=z[q],y[q],k[q]; u=((z-z0)/mod)%1; u=1-u if x>0 else u; e=t[0].shape
        foot=np.sqrt((e[0]/h/(kk*S))*(e[1]/mod*z/np.abs(s.X[q])/S)); s.poser(q,s.lire(t,u,1-y/h,foot),z)
    def face(s,ref,x0,x1,z0,h,y0=0,ombre=.82):
        k=s.F/z0; a,b=int((CX+x0*k)*S),int((CX+x1*k)*S)+1; c,d=int((s.HZ+(s.H-h)*k-TOP)*S),int((s.HZ+(s.H-y0)*k-TOP)*S)+1
        x,y=s.X/k,s.H-s.Y/k; q=(x>=x0)&(x<=x1)&(y>=y0)&(y<=h)
        if q.any(): t=s.tex(ref); s.poser(q,s.lire(t,(x[q]-x0)/(x1-x0),1-(y[q]-y0)/(h-y0),np.full(q.sum(),t[0].shape[0]/(h-y0)/(k*S))),np.full(q.sum(),z0),ombre)
    def plan(s,x0,x1,z0,z1,h,coul=None,ref=None):
        if h>=s.H: return
        with np.errstate(all='ignore'): k=np.where(s.Y>.5,s.Y/(s.H-h),np.nan); x,z=s.X/k,s.F/k; q=(x>=x0)&(x<=x1)&(z>=z0)&(z<=z1)
        if not q.any(): return
        if ref: t=s.tex(ref); c=s.lire(t,(x[q]-x0)/(x1-x0),1-(z[q]-z0)/(z1-z0),np.full(q.sum(),t[0].shape[0]*z0/s.F/S*2.))*[1.25,1.25,1.25,1]
        else:
            c=np.zeros((q.sum(),4),np.float32); c[:,:3]=coul; c[:,3]=255; c=s.teinter(c); c[:,:3]*=np.where((z[q]%1.0)<.07,.6,1)[:,None]
        s.poser(q,c,z[q])
    def ombre(s,x0,x1,z0,z1,f=.75,d=.5):
        q=s.Y>2; x,z=s.xs[q],s.zs[q]; g=np.exp(-(np.maximum(0,np.maximum(x0-x,x-x1))/d)**2-(np.maximum(0,np.maximum(z0-z,z-z1))/(d*1.6))**2); s.o[q]*=(1-f*g)[:,None]
    def lueur(s,x,y,z,f=1.):
        k=s.F/z; X,Y=x*k,(s.H-y)*k; r=k*1.1; q=(np.abs(s.X-X)<r)&(np.abs(s.Y-Y)<r); d=((s.X[q]-X)**2+(s.Y[q]-Y)**2)/r**2; s.o[q]+=np.clip(1-d,0,1)[:,None]**2*np.array([120,72,24])*s.am['lampes']*f
    def flaque(s,x,z,r=2.4,c=(52,31,12)):
        q=(s.Y>2)&(np.abs(s.zs-z)<r*3); g=np.exp(-((s.xs[q]-x)**2+(s.zs[q]-z)**2)/(r*r)); s.o[q]+=g[:,None]*np.array(c)*s.am['lampes']
    def rendre(s,acteurs=()):
        n,P=s.n,s.kit['pieces']; hz=int((s.HZ-TOP)*S); sky=Image.open(s.d/s.am['ciel']).convert('RGB'); s.o=np.zeros((HT,W,3),np.float32); a=np.asarray(sky,np.float32); s.o[:hz+2]=a[-(hz+2):]
        k=np.maximum(s.Y,.5)/s.H; s.xs,s.zs=s.X/k,s.F/k; q=s.Y>0; M=s.kit['sols'][n['sol']['matiere']]; t=s.tex(M['image']); f=np.clip((s.zs-16)/150,0,1)[...,None]**.8*.8
        c=s.lire(t,(s.xs/M['metres'])%1,(s.zs/M['metres'])%1,t[0].shape[0]/M['metres']*np.sqrt(s.zs/s.H)/(k*S),True)[...,:3]; loin=s.brume*(.5+.45*np.exp(-np.maximum(s.Y,0)/9))[...,None]; f=np.maximum(f,.95*np.exp(-np.maximum(s.Y,0)/7)[...,None]); s.o[q]=(c*(1-f)+loin*f)[q]
        V=s.kit['sols'].get('voie'); t=s.tex(V['image']) if V else None
        R=V.get('reflet') if V and not n['sol'].get('eteintes') else None; couches=[(t,V['longueur'])]+([(s.tex(R['image'],False),R['longueur'])] if R else []) if V else []
        for v,(t,lg) in[(v,c) for v in n['sol']['voies'] for c in couches]:
            q=(s.Y>5)&(np.abs(s.xs-v)<V['largeur']/2); c=s.lire(t,(s.xs[q]-v)/V['largeur']+.5,(s.zs[q]/lg)%1,t[0].shape[0]/lg*np.sqrt(s.zs[q]/s.H)/(k[q]*S)); al=c[:,3:]/255; g=f[q]; s.o[q]=s.o[q]*(1-al*(1-g*.7))+c[:,:3]*(1-g)
        L=[]
        for d in n['decor']+n['couverts']:
            p=P[d['piece']]; z=d['z']; w=p['largeur']
            if p['type']=='volume':
                z0,z1=z if isinstance(z,list) else (z,z+p['module']); x0,x1=(d['x'],d['x']+w) if p['ancre']=='face' and d['x']>0 else (d['x']-w,d['x']) if p['ancre']=='face' else (d['x']-w/2,d['x']+w/2)
            else: z0=z1=z; x0,x1=d['x']-w/2,d['x']+w/2
            if p['type']=='plat': s.plan(x0,x1,z0,z0+p['profondeur'],0,ref=p['image']); continue
            L.append((z0,d,p,x0,x1,z1))
        for z0,d,p,x0,x1,z1 in L:
            if z0<80 and not p.get('base'): s.ombre(x0,x1,z0,max(z1,z0+.15),.75,.28 if x1-x0<1.5 else .55)
            face=x1 if x1<0 else x0
            if 'lueur' in p:
                q=(s.Y>2)&(s.zs>z0-3)&(s.zs<z1+3); g=np.exp(-np.maximum(0,(s.xs[q]-face)*np.sign(-face))/1.8)*np.clip((s.zs[q]-z0+1.5)/3,0,1)*np.clip((z1+1.5-s.zs[q])/3,0,1); s.o[q]+=g[:,None]*np.array(p['lueur'])*s.am['lampes']
            for lx,ly in p.get('lampes',[]):
                if p['type']=='dresse': s.flaque(d['x']+lx,z0,1.9)
        for x,z,*_ in acteurs: s.ombre(x-.35,x+.35,z-.1,z+.1,.8,.25)
        for z0,d,p,x0,x1,z1 in sorted(L+[(a[1],a,None,0,0,0) for a in acteurs],key=lambda t:(-t[0],-min(abs(t[3]),abs(t[4])))):
            if p is None: s.acteur(*d); continue
            if p['type']=='dresse': s.face(p['image'],x0,x1,z0,p.get('base',0)+p['hauteur'],p.get('base',0),1.)
            else:
                if 'plancher' in p: s.plan(x0,x1,z0,z1,p['plancher'][0],p['plancher'][1:])
                if 'dessus' in p: s.plan(x0,x1,z0,z1,p['hauteur'],ref=p['dessus'])
                if 'toit' in p: s.plan(x0,x1,z0,z1,p['hauteur'],p['toit'])
                if x1<=0: s.cote(p['cote'],x1,z0,z1,p['hauteur'],p['module'])
                elif x0>=0: s.cote(p['cote'],x0,z0,z1,p['hauteur'],p['module'])
                if 'bout' in p: s.face(p['bout'],x0,x1,z0,p.get('hauteur_bout',p['hauteur']))
            for lx,ly in p.get('lampes',[]):
                if p['type']=='dresse': s.lueur(d['x']+lx,ly,z0)
                else:
                    m=p['module']; face_=x1 if x1<=0 else x0
                    for i in range(round((z1-z0)/m)): s.lueur(x1 if x1<=0 else x0,ly,z0+i*m+(lx if x1<=0 else m-lx),min(1,.75*abs(face_)*2.5/(1.1*(z0+i*m))))
        return Image.fromarray(s.o.clip(0,255).astype(np.uint8))
    def acteur(s,x,z,h,im):
        t=im.crop(im.getchannel('A').point(lambda v:255*(v>90)).getbbox()); k=s.F/z; g=k*S*h/t.height; t=np.asarray(t.resize((int(t.width*g),int(t.height*g)),1),np.float32); X,Y=int((CX+x*k)*S-t.shape[1]/2),int((s.HZ+s.H*k-TOP)*S-t.shape[0])
        a0,b0=max(0,X),min(W,X+t.shape[1]); t=t[:,a0-X:b0-X]; a=t[...,3:]/255; r=s.o[Y:Y+t.shape[0],a0:b0]; r[:]=r*(1-a)+t[...,:3]*a

def charger(p):
    n=json.loads(Path(p).read_text()); d=ICI/f"kit-{n.get('kit')}"
    if not (d/'kit.json').exists(): return n,None,d,[f"kit inconnu : {n.get('kit')}"]
    kit=json.loads((d/'kit.json').read_text()); return n,kit,d,controler(n,kit)
if __name__=='__main__':
    n,kit,d,err=charger(sys.argv[1])
    if err: print('\n'.join('ERREUR '+e for e in err)); sys.exit(1)
    A=[]
    if len(sys.argv)>3:
        def pl(f,c): i=Image.open(Path(sys.argv[3])/f'{f}.webp').convert('RGBA'); w=i.width//4; return i.crop((c*w,0,c*w+w,w))
        A=[(.3,35,2.2,pl('syndicate',1)),(1.9,29,1.8,pl('syndicate',0)),(-1.7,25,1.8,pl('syndicate',0)),(.7,12.5,1.8,pl('outlaw',0))]
    Scene(n,kit,d).rendre(A).save(sys.argv[2]); print('OK',n['titre'])
