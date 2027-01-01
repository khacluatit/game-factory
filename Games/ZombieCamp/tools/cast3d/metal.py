"""Chuyển glsl.js (bàn thử) sang Sources/Ink3DShaders.swift."""
import re, os
D = os.path.dirname(os.path.abspath(__file__))
src = open(D + '/glsl.js').read()
def part(name):
    m = re.search(r'(?:export )?const ' + name + r' = (?:HEAD|LIT|[^`]*?)?`(.*?)`;', src, re.S); return m.group(1)
def main(name):
    b = part(name); i = b.index('void main(){') + len('void main(){'); return b[i:b.rindex('}')]
def conv(s):
    s = re.sub(r'//.*', '', s)
    s = re.sub(r'\bivec2\b', 'int2', s); s = re.sub(r'\bvec([234])\b', r'float\1', s)
    s = s.replace('smoothstep(', 'ss(').replace('mod(', 'fmod(').replace('gl_FrontFacing', 'front').replace('discard;', 'discard_fragment();')
    s = re.sub(r'\batan\((?=[^()]*(?:\([^()]*\))?[^()]*,)', 'atan2(', s)
    s = re.sub(r'texture\((\w+),', r'\1.sample(sm,', s)
    s = re.sub(r'\.sample\(sm,uv,2\.6\)', '.sample(sm,uv,bias(2.6))', s)
    s = re.sub(r'\b(lit|lamps|ground|project)\(', r'\1(u,', s)
    return s
def fns(s):
    s = conv(s)
    s = re.sub(r'\n(float\d? \w+\()', r'\nstatic \1', s)
    return re.sub(r'static (float\d?) (lit|lamps|ground|project)\(u,', r'static \1 \2(constant Uni& u,', s)
head = part('HEAD'); head = head[head.index('vec3 unsrgb'):]
lit = part('LIT'); melt = part('MELT'); gr = re.search(r'const GROUND = LIT \+ `(.*?)`;', src, re.S).group(1)
SM = 'sampler sm [[sampler(0)]]'
pf = main('paintF').replace('if(!gl_FrontFacing) n=-n;', 'if(!front) { n=-n; }')
sv = main('sparkV'); sf = main('sparkF')
n2 = 'static float n2(float2 p,float z){ return noise3(float3(p,z)); }'
gf = main('groundF').replace('unsrgb(mix(texture(t,uv,2.6).rgb,texture(t,uv).rgb,.42))', 'mix(texture(t,uv,2.6).rgb,texture(t,uv).rgb,.42)')
cf = main('pictureF').replace('unsrgb(c.rgb/max(c.a,.01))', '(c.rgb/max(c.a,.01))')
post = main('postF').replace('O=vec4(pow(max(c,0.),vec3(1./2.2)),1.);', 'O=vec4(max(c,0.),1.);')
OUT = lambda b: 'float4 O; ' + conv(b) + ' return O; }'
m = '''#include <metal_stdlib>
using namespace metal;
struct Vtx { packed_float3 p; packed_float3 n; packed_float3 r; uchar4 c; uchar4 k; };
struct Uni { float4x4 vp_; float4 cam_; float4 fire_; float4 shake_; float4 misc_; float4 lp_[4]; float4 lc_[4]; };
struct Ins { float4x4 j[10]; float4 fx; float4 mood; float4 fy; };
#define vp u.vp_
#define cam u.cam_
#define fire u.fire_
#define shake u.shake_
#define misc u.misc_
#define lp u.lp_
#define lc u.lc_
static float ss(float a,float b,float x){ float t=clamp((x-a)/(b-a),0.0f,1.0f); return t*t*(3.0f-2.0f*t); }
static ''' + fns('\n' + head).strip().removeprefix('static ') + fns(lit) + fns(melt) + n2 + fns(gr) + '''
struct PV { float4 pos [[position]]; float3 vc, vn, vw, vl, vln; float vk; float4 fx [[flat]]; float4 mood [[flat]]; float4 fy [[flat]]; };
#define VTX uint vid [[vertex_id]], uint iid [[instance_id]], const device Vtx* v [[buffer(0)]], const device Ins* s [[buffer(1)]], constant Uni& u [[buffer(2)]]
vertex PV paintV(VTX) { const device Vtx& e=v[vid]; const device Ins& i=s[iid]; float4x4 m=i.j[e.k.z]; float kk=float(e.k.y); float3 p=float3(e.p),n=float3(e.n); float3 q=sway(p,kk,i.fx.x,misc.x,m[3].xyz); float4 w=m*float4(q,1.0f);
  PV o; o.pos=project(u,w.xyz); o.vc=unsrgb(float3(e.c.rgb)/255.0f); o.vn=(m*float4(n,0.0f)).xyz; o.vw=w.xyz; o.vl=p; o.vln=n; o.vk=kk; o.fx=i.fx; o.mood=i.mood; o.fy=i.fy; return o; }
fragment float4 paintF(PV in [[stage_in]], bool front [[front_facing]], constant Uni& u [[buffer(2)]], texture2d<float> hatch [[texture(0)]], ''' + SM + ''') {
  float3 vc=in.vc,vn=in.vn,vw=in.vw,vl=in.vl,vln=in.vln; float vk=in.vk; float4 fx=in.fx,mood=in.mood,fy=in.fy; ''' + OUT(pf) + '''
struct IV { float4 pos [[position]]; float3 vw; float4 fx [[flat]]; float4 fy [[flat]]; };
vertex IV inkV(VTX) { const device Vtx& e=v[vid]; const device Ins& i=s[iid]; IV o; o.fx=i.fx; o.fy=i.fy; float line=float(e.k.x)/200.0f; if(line<0.01f){ o.pos=float4(2.0f,2.0f,2.0f,1.0f); o.vw=float3(0.0f); return o; }
  float4x4 m=i.j[e.k.z]; float3 p=float3(e.p); float wide=line*misc.w*(1.0f+0.12f*sin(p.x*13.0f+p.y*17.0f+p.z*11.0f)); float3 w=(m*float4(sway(p,float(e.k.y),i.fx.x,misc.x,m[3].xyz),1.0f)).xyz, q=(m*float4(float3(e.r),0.0f)).xyz; w+=q/max(length(q),1e-4f)*wide; o.pos=project(u,w); o.vw=w; return o; }
fragment float4 inkF(IV in [[stage_in]], constant Uni& u [[buffer(2)]]) { float3 vw=in.vw; float4 fx=in.fx,fy=in.fy; ''' + OUT(main('inkF')) + '''
struct SV { float4 pos [[position]]; float3 vw; float dim; };
vertex SV shadeV(VTX) { const device Vtx& e=v[vid]; const device Ins& i=s[iid]; float4x4 m=i.j[e.k.z]; float3 w=(m*float4(sway(float3(e.p),float(e.k.y),i.fx.x,misc.x,m[3].xyz),1.0f)).xyz; float y=max(w.y,0.0f); float2 d=w.xz-fire.xz; float2 o2=mix(float2(0.45f,-0.5f),d/max(length(d),0.01f)*0.85f,ss(0.35f,0.7f,cam.w));
  SV o; o.vw=float3(w.x+o2.x*y,0.02f,w.z+o2.y*y); o.pos=project(u,o.vw); o.dim=i.fx.z*(1.0f-min(1.0f,i.fy.x*1.3f)); return o; }
fragment float4 shadeF(SV in [[stage_in]], constant Uni& u [[buffer(2)]]) { float a=in.dim*mix(0.5f,0.16f+0.5f*min(1.0f,fire.w)*max(0.0f,1.0f-length(in.vw-fire.xyz)/16.0f),ss(0.35f,0.7f,cam.w)); if(a<0.01f) discard_fragment(); return float4(0.008f,0.01f,0.03f,a); }
struct QIn { packed_float3 p; packed_float2 uv; };
struct QV { float4 pos [[position]]; float4 f0; float3 vw; float2 vu; };
vertex QV quadV(uint vid [[vertex_id]], const device QIn* v [[buffer(0)]], constant Uni& u [[buffer(2)]]) { QV o; float3 w=float3(v[vid].p); o.pos=project(u,w); o.f0=vp*float4(w,1.0f); o.vw=w; o.vu=float2(v[vid].uv); return o; }
fragment float4 groundF(QV in [[stage_in]], constant Uni& u [[buffer(2)]], constant float4& tint [[buffer(3)]], texture2d<float> t [[texture(0)]], sampler sm [[sampler(1)]]) { float4 f0=in.f0; float3 vw=in.vw; ''' + OUT(gf) + '''
fragment float4 pictureF(QV in [[stage_in]], constant Uni& u [[buffer(2)]], constant float4& tint [[buffer(3)]], texture2d<float> t [[texture(0)]], sampler sm [[sampler(1)]]) { float3 vw=in.vw; float2 vu=in.vu; ''' + OUT(cf) + '''
struct Bit { float4 a, b, c, d; };
struct BV { float4 pos [[position]]; float2 vq; float4 vc; float4 vd; float kd; };
vertex BV sparkV(uint vid [[vertex_id]], uint iid [[instance_id]], const device Bit* v [[buffer(0)]], constant Uni& u [[buffer(2)]]) { Bit i=v[iid]; float4 a=i.a,b=i.b,c=i.c,d=i.d; float2 q=float2((vid&1)?1.0f:-1.0f,(vid&2)?1.0f:-1.0f); BV o;
''' + conv(sv).replace('gl_Position=project(u,w); vq=q; vc=c; vd=d; kd=k;', 'o.pos=project(u,w); o.vq=q; o.vc=c; o.vd=d; o.kd=k; return o;') + '''}
fragment float4 sparkF(BV in [[stage_in]], constant Uni& u [[buffer(2)]]) { float2 vq=in.vq; float4 vc=in.vc,vd=in.vd; float kd=in.kd; ''' + OUT(sf) + '''
struct FV { float4 pos [[position]]; float2 uv; };
vertex FV postV(uint vid [[vertex_id]]) { FV o; float2 p=float2(float((vid<<1)&2),float(vid&2)); o.uv=float2(p.x,1.0f-p.y); o.pos=float4(p*2.0f-1.0f,0.0f,1.0f); return o; }
#define FPASS FV in [[stage_in]], constant float2& px [[buffer(3)]], texture2d<float> t [[texture(0)]], sampler sm [[sampler(1)]]
fragment float4 brightF(FPASS) { float2 uv=in.uv; ''' + OUT(main('brightF').replace('vec2(i%2,i/2)', 'vec2(float(i%2),float(i/2))')) + '''
fragment float4 blurF(FPASS) { float2 uv=in.uv; ''' + OUT(main('blurF')) + '''
fragment float4 postF(FV in [[stage_in]], constant float4& mixv [[buffer(3)]], texture2d<float> t [[texture(0)]], texture2d<float> g1 [[texture(1)]], texture2d<float> g2 [[texture(2)]], sampler sm [[sampler(1)]]) { float2 uv=in.uv; ''' + OUT(post) + '\n'
open(D + '/../../Sources/Ink3DShaders.swift', 'w').write('/// Sinh từ tools/cast3d/glsl.js bằng tools/cast3d/metal.py; đừng sửa tay. Biên dịch lúc chạy nên không cần bộ công cụ Metal của Xcode.\nenum Ink3DShaders {\n    static let source = """\n' + m.replace('\\', '\\\\') + '"""\n}\n')
