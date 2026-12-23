"""Cumulus volumétriques, rendu gris par Blender (Cycles, module bpy). La couleur vient ensuite de nuages.py.
usage : python nuages_blender.py sortie.png graine largeur echantillons lx ly lz champs(json)
lx, ly : direction de l'astre à l'écran ; lz : contre-jour ; champs : [[centre x, base y, longueur, hauteur], ...] en pixels du ciel
Exemple (premier plan de la nuit) : python nuages_blender.py nuages/nuit-2.png 12 1080 32 .4 .3 .28 "[[90,430,860,330],[1040,290,780,270],[500,110,760,170]]"
"""
import bpy,sys,json,math,random,time,bmesh
from mathutils import Vector,noise
out,gr,LG,ech,lx,ly,lz,ch=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4]),*map(float,sys.argv[5:8]),json.loads(sys.argv[8])
r=random.Random(gr); bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene; W,H=10.8,12.25
bm=bmesh.new()
def boule(x,y,z,q): bmesh.ops.create_icosphere(bm,subdivisions=2,radius=q,matrix=__import__('mathutils').Matrix.Translation((x,z,y)))
for cx,cy,L,T in ch:   # pixels du ciel, y vers le bas ; ici 1 unité = 100 px
    cx,cy,L,T=cx/100-W/2,H/2-cy/100,L/100,T/100; n=max(7,int(L/T*4.2)); ph=r.uniform(0,6)
    for i in range(n):
        t=(i+r.uniform(.2,.8))/n*2-1; prof=(1-abs(t)**1.8)*(.5+.5*abs(math.sin(ph+t*3.6))); q=T*(.17+.22*prof)*r.uniform(.8,1.2); x=cx+t*L/2; z=r.uniform(-.25,.25)*T; y=cy+q*.45; boule(x,y,z,q)
        while y+q<cy+T*prof: q*=r.uniform(.78,.95); y+=q*.75; x+=r.uniform(-.55,.55)*q; boule(x,y,z+r.uniform(-.3,.2)*T*.5,q)
        for _ in range(5): a=r.uniform(-.2,math.pi+.2); p=q*r.uniform(.35,.6); boule(x+math.cos(a)*q,y+math.sin(a)*q*.9,z-q*r.uniform(0,.8),p)
me=bpy.data.meshes.new('m'); bm.to_mesh(me); ob=bpy.data.objects.new('m',me); S.collection.objects.link(ob); ob.hide_render=True
T0=min(c[3] for c in ch)/100
vo=bpy.data.objects.new('v',bpy.data.volumes.new('v')); S.collection.objects.link(vo); m=vo.modifiers.new('m','MESH_TO_VOLUME'); m.object=ob; m.resolution_mode='VOXEL_SIZE'; m.voxel_size=.035; m.interior_band_width=T0*.3; m.density=1
mt=bpy.data.materials.new('n'); mt.use_nodes=True; N=mt.node_tree; N.nodes.clear(); A=N.nodes.new; K=N.links.new
o=A('ShaderNodeOutputMaterial'); v=A('ShaderNodeVolumePrincipled'); v.inputs['Color'].default_value=(.96,.96,.96,1); v.inputs['Anisotropy'].default_value=.35; v.inputs['Density Attribute'].default_value=''
at=A('ShaderNodeAttribute'); at.attribute_name='density'; tc=A('ShaderNodeNewGeometry'); s=None
for ec,fo,de in((1.1/T0,.55,5),(4.6/T0,.35,6)):
    b=A('ShaderNodeTexNoise'); b.inputs['Scale'].default_value=ec; b.inputs['Detail'].default_value=de; b.inputs['Roughness'].default_value=.6; K(tc.outputs['Position'],b.inputs['Vector']); mu=A('ShaderNodeMath'); mu.operation='MULTIPLY'; mu.inputs[1].default_value=fo; K(b.outputs[0],mu.inputs[0])
    if s: ad=A('ShaderNodeMath'); K(s,ad.inputs[0]); K(mu.outputs[0],ad.inputs[1]); s=ad.outputs[0]
    else: s=mu.outputs[0]
su=A('ShaderNodeMath'); su.operation='SUBTRACT'; K(at.outputs['Fac'],su.inputs[0]); K(s,su.inputs[1])
mp=A('ShaderNodeMapRange'); mp.inputs['From Min'].default_value=-.38; mp.inputs['From Max'].default_value=.02; mp.inputs['To Max'].default_value=14/T0**.5; K(su.outputs[0],mp.inputs['Value'])
bo=A('ShaderNodeMath'); bo.operation='MULTIPLY'; gt=A('ShaderNodeMath'); gt.operation='GREATER_THAN'; gt.inputs[1].default_value=.001; K(at.outputs['Fac'],gt.inputs[0]); K(gt.outputs[0],bo.inputs[0]); K(mp.outputs[0],bo.inputs[1]); K(bo.outputs[0],v.inputs['Density']); K(v.outputs[0],o.inputs['Volume']); vo.data.materials.append(mt)
c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=H; co=bpy.data.objects.new('c',c); co.location=(0,-20,0); co.rotation_euler=(math.pi/2,0,0); S.collection.objects.link(co); S.camera=co
l=bpy.data.lights.new('l','SUN'); l.energy=5.5; l.angle=.05; lo=bpy.data.objects.new('l',l); lo.rotation_euler=Vector((-lx,-lz,-ly)).to_track_quat('-Z','Y').to_euler(); S.collection.objects.link(lo)
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.3,.3,.3,1)
S.render.engine='CYCLES'; C=S.cycles; C.samples=ech; C.use_denoising=True; C.volume_bounces=4; C.max_bounces=6; C.use_adaptive_sampling=True
for k,x in(('volume_step_rate',2.),('volume_max_steps',256)):
    try: setattr(C,k,x)
    except Exception as e: print(e)
S.render.film_transparent=True; S.render.resolution_x=LG; S.render.resolution_y=round(LG*H/W); S.render.image_settings.file_format='PNG'; S.render.image_settings.color_mode='RGBA'; S.render.image_settings.color_depth='16'; S.view_settings.view_transform='Standard'; S.render.filepath=out
t=time.time(); bpy.ops.render.render(write_still=True); print('RENDU',round(time.time()-t),'s')
