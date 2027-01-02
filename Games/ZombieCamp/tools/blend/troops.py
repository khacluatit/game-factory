"""Lính và xe 3D dựng bằng mã trong Blender (pip: bpy), kết xuất thành hình phẳng có nét mực.
Chạy: python3 troops.py <thư mục ra> [lọc]. Mỗi tên: u<binh chủng><phe>_<khung>, t<binh chủng>_<hướng>."""
import bpy,sys,math,os
from mathutils import Vector,Matrix,Euler
OUT=sys.argv[1];ONLY=sys.argv[2] if len(sys.argv)>2 else ''
S=bpy.context.scene
INK=(0.055,0.05,0.10)
L=Vector((-.45,-.55,.85)).normalized()
def lin(c):return tuple(((v+.055)/1.055)**2.4 if v>.04045 else v/12.92 for v in c)
_m={}
def mat(c,flat=False):
    """Tô ba mảng sáng tối theo hướng mặt, không cần đèn."""
    k=(c,flat)
    if k in _m:return _m[k]
    m=bpy.data.materials.new(str(len(_m)));m.use_nodes=True;n=m.node_tree.nodes;l=m.node_tree.links;n.clear()
    o=n.new('ShaderNodeOutputMaterial');e=n.new('ShaderNodeEmission');l.new(e.outputs[0],o.inputs[0])
    b=lin(c)
    if flat:e.inputs[0].default_value=(*b,1)
    else:
        g=n.new('ShaderNodeNewGeometry');d=n.new('ShaderNodeVectorMath');d.operation='DOT_PRODUCT';d.inputs[1].default_value=L;l.new(g.outputs['Normal'],d.inputs[0])
        r=n.new('ShaderNodeValToRGB');r.color_ramp.interpolation='CONSTANT';el=r.color_ramp.elements
        dark=tuple(lin(tuple(v*.66+w*.04 for v,w in zip(c,(.5,.3,1)))));hi=tuple(lin(tuple(min(1,v*1.06+.1) for v in c)))
        el[0].position=0;el[0].color=(*dark,1);el[1].position=.22;el[1].color=(*b,1);x=el.new(.86);x.color=(*hi,1)
        l.new(d.outputs['Value'],r.inputs[0]);l.new(r.outputs[0],e.inputs[0])
    _m[k]=m;return m
def ink():
    if 'ink' in _m:return _m['ink']
    m=bpy.data.materials.new('ink');m.use_nodes=True;n=m.node_tree.nodes;l=m.node_tree.links;n.clear()
    o=n.new('ShaderNodeOutputMaterial');mx=n.new('ShaderNodeMixShader');g=n.new('ShaderNodeNewGeometry');t=n.new('ShaderNodeBsdfTransparent');e=n.new('ShaderNodeEmission');e.inputs[0].default_value=(*lin(INK),1)
    l.new(g.outputs['Backfacing'],mx.inputs[0]);l.new(e.outputs[0],mx.inputs[1]);l.new(t.outputs[0],mx.inputs[2]);l.new(mx.outputs[0],o.inputs[0]);_m['ink']=m;return m
LINE=.035
def done(o,c,line=None,flat=False,smooth=True):
    o.data.materials.clear();o.data.materials.append(mat(c,flat));w=LINE if line is None else line
    if smooth:
        for p in o.data.polygons:p.use_smooth=True
    if w>0:
        o.data.materials.append(ink());s=o.modifiers.new('o','SOLIDIFY');s.thickness=w;s.offset=1;s.use_flip_normals=True;s.material_offset=1;s.use_rim=False
    return o
def box(x,y,z,sx,sy,sz,c,r=.06,rot=(0,0,0),**k):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z),rotation=rot);o=bpy.context.object;o.scale=(sx,sy,sz);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    b=o.modifiers.new('b','BEVEL');b.width=min(r,min(sx,sy,sz)*.49);b.segments=4;bpy.ops.object.modifier_apply(modifier='b')
    for p in o.data.polygons:p.use_smooth=False
    return done(o,c,smooth=False,**k)
def ball(x,y,z,r,c,s=(1,1,1),**k):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32,ring_count=18,radius=r,location=(x,y,z));o=bpy.context.object;o.scale=s;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);return done(o,c,**k)
def tube(a,b,r,c,**k):
    a,b=Vector(a),Vector(b);d=b-a;bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=r,depth=d.length,location=(a+b)/2);o=bpy.context.object;o.rotation_euler=d.to_track_quat('Z','Y').to_euler()
    v=o.modifiers.new('b','BEVEL');v.width=min(r,d.length)*.3;v.segments=3;bpy.ops.object.modifier_apply(modifier='b')
    return done(o,c,**k)
def torus(x,y,z,R,r,c,rot=(0,0,0),**k):
    bpy.ops.mesh.primitive_torus_add(major_radius=R,minor_radius=r,location=(x,y,z),rotation=rot,major_segments=36,minor_segments=10);return done(bpy.context.object,c,**k)
def clear():
    for o in list(bpy.data.objects):
        if o.type!='CAMERA':bpy.data.objects.remove(o,do_unlink=True)
    for m in list(bpy.data.meshes):
        if not m.users:bpy.data.meshes.remove(m)
def turn(fn,M):
    """Dựng một cụm rồi xoay cả cụm."""
    had=set(bpy.data.objects);fn()
    bpy.context.view_layer.update()
    for o in set(bpy.data.objects)-had:o.matrix_world=M@o.matrix_world
def about(p,rot):p=Vector(p);return Matrix.Translation(p)@Euler(rot).to_matrix().to_4x4()@Matrix.Translation(-p)
RED,BLUE,GREEN=(.90,.36,.24),(.25,.56,.86),(.45,.72,.28)
SKIN,STEEL,WOOD,BOOT,DARK=(.99,.82,.64),(.78,.80,.84),(.58,.37,.20),(.33,.26,.24),(.20,.19,.24)
TEAM=[RED,BLUE,GREEN];FOE=(.56,.38,.66);FOESKIN=(.95,.78,.62)
def face(z,y=-.33):
    for x in(-.13,.13):ball(x,y,z,.055,INK,(1,.6,1.35),line=0,flat=True)
    for x in(-.24,.24):ball(x,y+.05,z-.11,.05,(1,.6,.5),(1,.5,.7),line=0,flat=True)
def soldier(arm,foe,f):
    """f: 0 đứng, 1..4 bước, 5 lấy đà, 6 đánh, 7 thu về. Mặt quay về -Y."""
    c=FOE if foe else TEAM[arm];sk=FOESKIN if foe else SKIN
    step={1:.75,2:0,3:-.75,4:0}.get(f,0);up={2:.09,4:.09,6:.04,8:.22}.get(f,0);lean={5:-.22,6:.34,7:.1}.get(f,0)+(.08 if 1<=f<=4 else 0)
    def legs():
        for s in(-1,1):
            turn(lambda:(tube((.13*s,0,.34),(.13*s,0,.12),.085,DARK),ball(.13*s,-.05,.08,.12,BOOT,(1,1.35,.75))),about((.13*s,0,.36),(step*s,0,0)))
    def body():
        ball(0,0,.52,.27,c,(1,.85,1.05))
        torus(0,0,.43,.235,.035,BOOT,line=.02)
        torus(0,0,.68,.15,.06,(.98,.88,.5) if not foe else (.3,.25,.35),line=.02)
        ball(0,-.01,1.0,.37,sk,(1,.94,.92));face(.99,-.335)
        if arm==0:
            # Nồi úp đầu, quai hai bên, vung làm khiên, chày trong tay
            tube((0,0,1.08),(0,0,1.42),.385,STEEL);torus(0,0,1.09,.39,.045,STEEL,line=.025)
            for s in(-1,1):torus(.43*s,0,1.28,.07,.03,DARK,(math.pi/2,0,0),line=.02)
            arm_({5:-2.5,6:-.1,7:-.5,8:-2.6}.get(f,-.25-step),.34,lambda:tube((.36,-.04,.36),(.36,-.72,.46),.085,WOOD))
            arm_({5:-.5,6:-.9,7:-.8,8:-2.3}.get(f,-.7),-.34,lambda:(tube((-.34,-.36,.47),(-.34,-.42,.47),.29,STEEL),ball(-.34,-.45,.47,.075,DARK)))
        elif arm==1:
            # Mũ xe đạp có kính, xe đạp dưới người
            ball(0,.02,1.13,.385,c,(1,1.05,.72));box(0,-.02,1.33,.1,.6,.09,(1,.93,.55) if not foe else DARK,.04)
            arm_({5:-2.5,6:-.1,7:-.6,8:-2.6}.get(f,-.7),.34,lambda:tube((.35,-.05,.38),(.35,-.78,.46),.075,STEEL));arm_(-2.4 if f==8 else -.85,-.34,lambda:None)
        else:
            torus(0,0,1.16,.355,.05,c,(.12,0,0),line=.025);ball(0,.05,1.2,.36,(.36,.24,.18),(1,1,.6));box(.14,.38,1.1,.1,.22,.08,c,.03,(.5,0,.3))
            def sling():
                tube((-.34,-.4,.36),(-.34,-.4,.62),.05,WOOD)
                for s in(-1,1):tube((-.34,-.4,.6),(-.34+.15*s,-.4,.82),.042,WOOD)
                if f in(5,7,0,1,2,3,4):
                    y=.02 if f==5 else -.34
                    for s in(-1,1):tube((-.34+.15*s,-.4,.8),(-.34,y,.76),.018,(.85,.25,.2),line=.012)
            arm_(-1.0,-.34,lambda:None);sling();arm_({5:-.9,6:-1.7,7:-1.2,8:-2.7}.get(f,-.3+step),.34,lambda:None)
    def arm_(a,x,held):turn(lambda:(tube((x*.9,0,.62),(x,-.02,.42),.08,c),ball(x,-.03,.38,.1,sk),held()),about((x*.85,0,.62),(a,0,0)))
    lift=.3 if arm==1 else 0
    if arm==1:
        for y in(-.42,.42):torus(0,y,.25,.215,.05,DARK,(0,math.pi/2,0),line=.025);ball(0,y,.25,.06,STEEL)
        tube((0,-.42,.25),(0,-.34,.66),.035,c);tube((0,.42,.25),(0,.1,.55),.035,c);tube((0,-.36,.56),(0,.1,.3),.04,c);tube((-.2,-.34,.68),(.2,-.34,.68),.035,DARK)
        for s in(-1,1):turn(lambda:tube((.12*s,0,.62),(.15*s,-.14,.28),.085,DARK),about((.12*s,0,.6),(step*.7*s,0,0)))
    turn(lambda:((None if arm==1 else legs()),body()),Matrix.Translation((0,.1 if arm==1 else 0,lift+up))@about((0,0,.3),(lean,0,0)))
def truck(arm):
    c=TEAM[arm];cream=(1,.94,.78)
    box(0,.1,.42,.98,2.1,.2,DARK,.05)
    box(0,-.72,.78,1.06,.72,.62,c,.16);box(0,-.62,1.16,.96,.56,.3,c,.12)
    box(0,-.9,1.12,.8,.1,.26,(.72,.91,.98),.04,(.25,0,0));
    for s in(-1,1):box(.5*s,-.6,1.1,.06,.32,.22,(.72,.91,.98),.03)
    box(0,-1.1,.5,1.1,.14,.16,STEEL,.05);box(0,-1.1,.72,.5,.05,.16,DARK,.02)
    for s in(-1,1):ball(.36*s,-1.09,.76,.11,(1,.92,.5),(1,.5,1))
    box(0,.56,.62,1.1,1.25,.14,WOOD,.03)
    for s in(-1,1):box(.53*s,.56,.84,.07,1.25,.34,WOOD,.03)
    box(0,1.16,.84,1.1,.07,.34,WOOD,.03);box(0,-.04,.9,1.1,.07,.46,WOOD,.03)
    for s in(-1,1):
        for y in(-.68,.66):tube((.46*s,y,.3),(.64*s,y,.3),.3,DARK);tube((.63*s,y,.3),(.67*s,y,.3),.14,cream,line=.02)
    # Nồi áp suất trên thùng và lửa
    tube((0,.62,.7),(0,.62,1.12),.37,STEEL);ball(0,.62,1.14,.36,STEEL,(1,1,.42));tube((0,.62,1.26),(0,.62,1.4),.06,DARK);ball(0,.62,1.42,.09,c)
    for s in(-1,1):box(.42*s,.62,1.02,.16,.14,.08,DARK,.03)
    for x,y,r in((-.34,.2,.13),(.34,.2,.11),(.33,1.02,.12),(-.34,1.02,.1)):ball(x,y,.78,r,(1,.55,.16),(1,1,1.5));ball(x,y-.03,.8,r*.55,(1,.88,.4),(1,1,1.5),line=0,flat=True)
    box(0,.1,1.5,.03,.03,1.1,WOOD,.01);box(.24,.1,1.9,.46,.03,.3,c,.01)
# Máy quay: nhìn xuống 48 độ, không phối cảnh
cam=bpy.data.cameras.new('c');cam.type='ORTHO';co=bpy.data.objects.new('c',cam);S.collection.objects.link(co);S.camera=co
S.render.engine='CYCLES';S.cycles.device='CPU';S.cycles.samples=24;S.cycles.use_denoising=False;S.cycles.max_bounces=0;S.cycles.transparent_max_bounces=12;S.render.film_transparent=True;S.view_settings.view_transform='Standard';S.render.image_settings.color_mode='RGBA';S.cycles.pixel_filter_type='BLACKMAN_HARRIS'
def shoot(name,tilt,mid,wide,px,py):
    d=Vector((0,-math.cos(tilt),math.sin(tilt)));co.location=Vector(mid)+d*12;co.rotation_euler=(math.pi/2-tilt,0,0);cam.ortho_scale=wide;cam.sensor_fit='HORIZONTAL';S.render.resolution_x=px;S.render.resolution_y=py;S.render.filepath=f'{OUT}/{name}.png';bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(bpy.data.objects['Cube'],do_unlink=True) if 'Cube' in bpy.data.objects else None
T_=math.radians(38)
for a in range(3):
    for foe in(0,1):
        for f in range(8):
            n=f'u{a}{foe}_{f}'
            if ONLY and not any(n.startswith(q) for q in ONLY.split(',')):continue
            # Quân mình nhìn lên trại địch (xoay lưng chéo), quân địch nhìn xuống (mặt chéo)
            clear();turn(lambda:soldier(a,foe,f),Matrix.Rotation(math.radians(38 if foe else 180-42),4,'Z'));shoot(n,T_,(0,0,.72),2.3,128,128)
# Nhìn thẳng mặt: lính trong doanh trại (bước, reo) và hình nhỏ trên nút
for a in range(3):
    for f in(0,1,2,3,4,8):
        n=f'f{a}_{f}'
        if ONLY and not any(n.startswith(q) for q in ONLY.split(',')):continue
        clear();turn(lambda:soldier(a,0,f),Matrix.Rotation(math.radians(-32),4,'Z'));shoot(n,math.radians(24),(0,0,.82),2.3,128,128)
    for foe in(0,1):
        n=f'p{a}{foe}'
        if ONLY and not any(n.startswith(q) for q in ONLY.split(',')):continue
        clear();turn(lambda:soldier(a,foe,0),Matrix.Rotation(math.radians(-25),4,'Z'));shoot(n,math.radians(16),(0,0,.84),2.1,160,160)
if not ONLY or 'pot' in ONLY:
    # Nồi áp suất bay
    LINE=.05;clear();tube((0,0,.1),(0,0,.72),.5,STEEL);ball(0,0,.74,.48,STEEL,(1,1,.42));tube((0,0,.9),(0,0,1.06),.08,DARK);ball(0,0,1.1,.13,RED)
    for s in(-1,1):box(.56*s,0,.6,.22,.2,.11,DARK,.04)
    shoot('pot',math.radians(30),(0,0,.58),1.9,112,112)
LINE=.045
for a in range(3):
    for k in range(16):
        n=f't{a}_{k}'
        if ONLY and not any(n.startswith(q) for q in ONLY.split(',')):continue
        clear();turn(lambda:truck(a),Matrix.Rotation(math.pi+k*math.pi/8,4,'Z'));shoot(n,math.radians(50),(0,0,.75),3.5,160,160)
