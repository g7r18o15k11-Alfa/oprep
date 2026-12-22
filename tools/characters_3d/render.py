"""Blender side: turn sculpted parts into a lit, transparent frame."""
import bpy,numpy as np,math,os
from mathutils import Vector,Matrix
MAT={}
def reset(W=512,H=512,samples=40,threads=0):
    bpy.ops.wm.read_factory_settings(use_empty=True); MAT.clear()
    s=bpy.context.scene; s.render.engine='CYCLES'; c=s.cycles; c.device='CPU'; c.samples=samples; c.use_denoising=True; c.denoiser='OPENIMAGEDENOISE'
    c.max_bounces=5; c.diffuse_bounces=2; c.glossy_bounces=2; c.transmission_bounces=4; c.use_adaptive_sampling=True; c.adaptive_threshold=.03; c.caustics_reflective=False; c.caustics_refractive=False
    r=s.render; r.resolution_x=W; r.resolution_y=H; r.film_transparent=True; r.image_settings.file_format='PNG'; r.image_settings.color_mode='RGBA'; r.use_persistent_data=True
    if threads: r.threads_mode='FIXED'; r.threads=threads
    s.view_settings.view_transform='Khronos PBR Neutral'; s.view_settings.exposure=-.35
    w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(.30,.36,.55,1); bg.inputs[1].default_value=.55
    return s
def light(kind,loc,at,col,power,size=1.):
    d=bpy.data.lights.new('l',kind); d.color=col; d.energy=power
    if kind=='AREA': d.size=size
    o=bpy.data.objects.new('l',d); bpy.context.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector(at)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); return o
def camera(loc,at,ortho=None,lens=70):
    c=bpy.data.cameras.new('c'); o=bpy.data.objects.new('c',c); bpy.context.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector(at)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    if ortho: c.type='ORTHO'; c.ortho_scale=ortho
    else: c.lens=lens
    bpy.context.scene.camera=o; return o
def rig(az=35,dist=6,h=1.25,at=(0,0,.95),lens=100,scale=1.):
    a=math.radians(az); at=Vector(at); f=Vector((math.sin(a),-math.cos(a),0)); r=Vector((math.cos(a),math.sin(a),0)); up=Vector((0,0,1)); S=scale
    camera(at+f*dist+up*h*.55,at,lens=lens)
    light('AREA',at+(f*2.6-r*1.3+up*2.4)*S,at,(1,.93,.82),260*S*S,1.6*S)      # key
    light('AREA',at+(f*2.0+r*2.8+up*.3)*S,at,(.62,.75,1),85*S*S,2.*S)         # fill
    light('AREA',at+(-f*2.2-r*2.0+up*1.9)*S,at,(.35,.75,1),330*S*S,1.*S)       # cool rim
    light('AREA',at+(-f*2.2+r*2.1+up*1.7)*S,at,(1,.72,.32),330*S*S,1.*S)       # gold rim
def mat(name,rough=.5,sss=0,metal=0,spec=.5,coat=0,sheen=0,emit=0,bump=None,img=None,base=None,sssr=(1,.35,.2),alpha=1):
    if name in MAT: return MAT[name]
    m=bpy.data.materials.new(name); m.use_nodes=True; n=m.node_tree.nodes; l=m.node_tree.links; b=n['Principled BSDF']
    a=n.new('ShaderNodeAttribute'); a.attribute_name='Col'; col=a.outputs['Color']
    if base is not None: b.inputs['Base Color'].default_value=(*base,1)
    elif img:
        t=n.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(img); t.extension='CLIP'; u=n.new('ShaderNodeAttribute'); u.attribute_name='uvm'; l.new(u.outputs['Vector'],t.inputs['Vector'])
        x=n.new('ShaderNodeMix'); x.data_type='RGBA'; l.new(t.outputs['Alpha'],x.inputs['Factor']); l.new(col,x.inputs[6]); l.new(t.outputs['Color'],x.inputs[7]); l.new(x.outputs[2],b.inputs['Base Color'])
    else: l.new(col,b.inputs['Base Color'])
    b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal; b.inputs['Specular IOR Level'].default_value=spec; b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.12
    b.inputs['Sheen Weight'].default_value=sheen; b.inputs['Subsurface Weight'].default_value=sss; b.inputs['Subsurface Radius'].default_value=sssr; b.inputs['Subsurface Scale'].default_value=.018; b.inputs['Alpha'].default_value=alpha
    if emit:
        (l.new(col,b.inputs['Emission Color']) if base is None else setattr(b.inputs['Emission Color'],'default_value',(*base,1))); b.inputs['Emission Strength'].default_value=emit
    if bump:
        sc,st,asp=bump; g=n.new('ShaderNodeAttribute'); g.attribute_name='loc'; mp=n.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=asp; l.new(g.outputs['Vector'],mp.inputs['Vector'])
        t=n.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=sc; t.inputs['Detail'].default_value=3; l.new(mp.outputs[0],t.inputs['Vector']); bp=n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=st; bp.inputs['Distance'].default_value=.01; l.new(t.outputs[0],bp.inputs['Height']); l.new(bp.outputs[0],b.inputs['Normal'])
    MAT[name]=m; return m
def clear():
    for o in [o for o in bpy.context.collection.objects if o.type=='MESH']:
        d=o.data; bpy.data.objects.remove(o); bpy.data.meshes.remove(d)
def add(m,material,A=None):
    V=m['v'] if A is None else A.pts(m['v']); F=m['f']; me=bpy.data.meshes.new('m'); n=len(V); k=len(F)
    me.vertices.add(n); me.vertices.foreach_set('co',V.astype(np.float32).ravel()); me.loops.add(k*3); me.loops.foreach_set('vertex_index',F.ravel()); me.polygons.add(k); me.polygons.foreach_set('loop_start',np.arange(0,k*3,3,dtype=np.int32)); 
    me.update(calc_edges=True); me.polygons.foreach_set('use_smooth',np.ones(k,bool))
    c=m.get('c'); 
    if c is not None:
        a=me.attributes.new('Col','FLOAT_COLOR','POINT'); a.data.foreach_set('color',np.concatenate([c,np.ones((n,1),np.float32)],1).astype(np.float32).ravel())
    u=m.get('uv')
    if u is not None: a=me.attributes.new('uvm','FLOAT_VECTOR','POINT'); a.data.foreach_set('vector',u.astype(np.float32).ravel())
    a=me.attributes.new('loc','FLOAT_VECTOR','POINT'); a.data.foreach_set('vector',m.get('loc',m['v']).astype(np.float32).ravel())
    me.materials.append(material); o=bpy.data.objects.new('m',me); bpy.context.collection.objects.link(o); return o
def shoot(path): bpy.context.scene.render.filepath=path; bpy.ops.render.render(write_still=True)
