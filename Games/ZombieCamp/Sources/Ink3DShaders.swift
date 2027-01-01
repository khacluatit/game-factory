/// Sinh từ tools/cast3d/glsl.js bằng tools/cast3d/metal.py; đừng sửa tay. Biên dịch lúc chạy nên không cần bộ công cụ Metal của Xcode.
enum Ink3DShaders {
    static let source = """
#include <metal_stdlib>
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
static float3 unsrgb(float3 c){ return pow(max(c,0.),float3(2.2)); }
static float4 project(constant Uni& u,float3 w){ float4 q=vp*float4(w,1.); q.xy=q.xy*shake.xy+shake.zw*q.w; return q; }
static float hash(float3 p){ p=fract(p*float3(.1031,.1030,.0973)); p+=dot(p,p.yxz+33.33); return fract((p.x+p.y)*p.z); }
static float noise3(float3 p){ float3 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(mix(hash(i),hash(i+float3(1,0,0)),f.x),mix(hash(i+float3(0,1,0)),hash(i+float3(1,1,0)),f.x),f.y),mix(mix(hash(i+float3(0,0,1)),hash(i+float3(1,0,1)),f.x),mix(hash(i+float3(0,1,1)),hash(i+float3(1,1,1)),f.x),f.y),f.z); }
static float3 sway(float3 p,float k,float gust,float t,float3 o){
  if(k>2.5&&k<3.5){ float d=max(0.,.5-p.y); p.z-=d*d*(gust*.55+.05*sin(t*5.+p.y*5.+p.x*4.))+d*gust*.1*(1.+sin(t*13.+p.y*6.)); p.x+=d*d*.05*sin(t*3.+p.y*4.); }
  if(k>5.5){ float d=max(0.,p.y); p.x+=d*.09*sin(t*1.7+o.x*.7+o.z*.5+p.x*2.); }
  return p; }
static float3 lamps(constant Uni& u,float3 base,float3 n,float3 p){ float3 o=float3(0.); for(int i=0;i<4;i++){ if(lc[i].w<=0.) continue; float3 t=lp[i].xyz-p; float d=max(length(t),.01),a=max(0.,1.-d/lp[i].w); a*=a; o+=(base+.02)*lc[i].rgb*lc[i].w*a*(.25+.75*ss(-.1,.2,dot(n,t/d))); } return o; }
static float3 lit(constant Uni& u,float3 base,float3 n,float3 p,float h,float hero){
  float k=h-.5,night=cam.w,s=dot(n,normalize(float3(-.45,.8,.5)));
  float3 day=base*mix(float3(.62,.64,.82),float3(1.14,1.1,1.),ss(-.03,.05,s-.14+k*.25));
  day*=1.+.16*ss(.72,.78,s);
  float m=ss(0.,.07,dot(n,normalize(float3(-.5,.8,-.1)))-.35+k*.2);
  float3 dark=base*(float3(.13,.20,.42)*(1.+1.25*hero)+float3(.15,.27,.55)*m*(1.+.3*hero));
  float3 to=fire.xyz-p; float d=max(length(to),.01),a=pow(max(0.,1.-d/19.),1.7)*fire.w;
  dark+=base*float3(1.55,.74,.25)*a*(.10+.95*ss(-.04,.1,dot(n,to/d)+k*.25));
  return mix(day,dark,night)+lamps(u,base,n,p); }

static float melt(float3 w,float d){ return noise3(w*3.3)*.6+noise3(w*8.)*.25+.15*clamp(w.y*.5,0.,1.)-d*1.05; }
static float n2(float2 p,float z){ return noise3(float3(p,z)); }
static float3 ground(constant Uni& u,float3 c,float3 w){ float d=length(w-fire.xyz),a=pow(max(0.,1.-d/13.5),2.1)*fire.w; float q=a*6.; q=(floor(q)+ss(.35,.65,fract(q)))/6.; a=mix(a,q,.45);
  float cloud=noise3(float3(w.x*.16+misc.x*.03,w.z*.16,3.));
  float3 n=c*float3(.085,.15,.31)*(.8+.55*ss(.35,.65,cloud))+c*float3(1.5,.72,.25)*a; n=mix(n,float3(.02,.055,.11),ss(-8.,-24.,w.z-fire.z)*.35);
  return mix(c*(.9+.16*ss(.35,.65,cloud)),n,cam.w)+lamps(u,c,float3(0.,1.,0.),w); }
struct PV { float4 pos [[position]]; float3 vc, vn, vw, vl, vln; float vk; float4 fx [[flat]]; float4 mood [[flat]]; float4 fy [[flat]]; };
#define VTX uint vid [[vertex_id]], uint iid [[instance_id]], const device Vtx* v [[buffer(0)]], const device Ins* s [[buffer(1)]], constant Uni& u [[buffer(2)]]
vertex PV paintV(VTX) { const device Vtx& e=v[vid]; const device Ins& i=s[iid]; float4x4 m=i.j[e.k.z]; float kk=float(e.k.y); float3 p=float3(e.p),n=float3(e.n); float3 q=sway(p,kk,i.fx.x,misc.x,m[3].xyz); float4 w=m*float4(q,1.0f);
  PV o; o.pos=project(u,w.xyz); o.vc=unsrgb(float3(e.c.rgb)/255.0f); o.vn=(m*float4(n,0.0f)).xyz; o.vw=w.xyz; o.vl=p; o.vln=n; o.vk=kk; o.fx=i.fx; o.mood=i.mood; o.fy=i.fy; return o; }
fragment float4 paintF(PV in [[stage_in]], bool front [[front_facing]], constant Uni& u [[buffer(2)]], texture2d<float> hatch [[texture(0)]], sampler sm [[sampler(0)]]) {
  float3 vc=in.vc,vn=in.vn,vw=in.vw,vl=in.vl,vln=in.vln; float vk=in.vk; float4 fx=in.fx,mood=in.mood,fy=in.fy; float4 O; 
  if(vw.y<-.05&&fy.w>.5) discard_fragment(); float gone=1.; if(fy.x>0.){ gone=melt(vw,fy.x); if(gone<0.) discard_fragment(); }
  float3 b=pow(abs(normalize(vln))+.001,float3(6.)); b/=b.x+b.y+b.z; float3 q=vl*.55;
  float h=hatch.sample(sm,q.zy).r*b.x+hatch.sample(sm,q.xz).r*b.y+hatch.sample(sm,q.xy).r*b.z;
  h=mix(h,.5,fy.y*.7); float3 c=vc; float k=vk,night=cam.w;
  if(k>.5&&k<1.5){ float a=floor(atan2(vl.x,vl.z)*5.5),e=floor(vl.y*13.); float m=(a-2.*floor(a/2.))+(e-2.*floor(e/2.)); c=m<.5?float3(.93):m<1.5?float3(.5):float3(.13); }
  if(k>3.5&&k<4.5) c=fract((vl.z+vl.x*.6)*2.6)<.5?float3(.62,.045,.03):float3(.86,.82,.72);
  c=mix(float3(dot(c,float3(.3,.59,.11))),c,1.12);
  c*=1.+(h-.5)*.24;
  float3 n=normalize(vn); if(!front) { n=-n; } float3 v=normalize(cam.xyz-vw);
  float3 o=lit(u,c,n,vw,h,fy.y);
  if(k>4.5&&k<5.5){ float3 l=normalize(mix(float3(-.45,.8,.5),normalize(fire.xyz-vw),night)); float s=pow(max(0.,dot(n,normalize(v+l))),14.); o=mix(o,mix(float3(1.,.97,.85),float3(1.1,.8,.4),night),ss(.45,.52,s)*.85); }
  float edge=1.-max(0.,dot(n,v)),back=dot(n,normalize(float3(-.7,.62,-.35)));
  float rim=ss(.5,.56,edge)*ss(.12,.22,back);
  o+=rim*mix(float3(.16,.15,.1),float3(.22,.42,.78),night)*(.45+.55*fy.y)*(.4+c);
  float warm=ss(.56,.62,edge)*ss(.2,.3,dot(n,normalize(fire.xyz-vw)))*night*max(0.,1.-length(fire.xyz-vw)/15.); o+=warm*float3(.9,.42,.1)*fire.w*(.3+c);
  if(k>1.5&&k<2.5) o=c*mix(1.05,1.6,night);
  if(k>2.5&&k<3.5) o=mix(o,vc*mix(1.2,2.2,night),ss(.10,.30,vc.g)*(.35+.65*night)*(.85+.15*sin(misc.x*7.+vl.x*9.)));
  o*=1.-fx.w; o=mix(o,mood.rgb,mood.a); o=mix(o,float3(1.2,1.08,.84),fx.y*.8);
  if(fy.x>0.) o=mix(o,mix(float3(.25,2.6,1.9),float3(2.6,1.2,.2),step(.5,fy.z)),ss(.16,.02,gone));
  O=float4(o,1.);  return O; }
struct IV { float4 pos [[position]]; float3 vw; float4 fx [[flat]]; float4 fy [[flat]]; };
vertex IV inkV(VTX) { const device Vtx& e=v[vid]; const device Ins& i=s[iid]; IV o; o.fx=i.fx; o.fy=i.fy; float line=float(e.k.x)/200.0f; if(line<0.01f){ o.pos=float4(2.0f,2.0f,2.0f,1.0f); o.vw=float3(0.0f); return o; }
  float4x4 m=i.j[e.k.z]; float3 p=float3(e.p); float wide=line*misc.w*(1.0f+0.12f*sin(p.x*13.0f+p.y*17.0f+p.z*11.0f)); float3 w=(m*float4(sway(p,float(e.k.y),i.fx.x,misc.x,m[3].xyz),1.0f)).xyz, q=(m*float4(float3(e.r),0.0f)).xyz; w+=q/max(length(q),1e-4f)*wide; o.pos=project(u,w); o.vw=w; return o; }
fragment float4 inkF(IV in [[stage_in]], constant Uni& u [[buffer(2)]]) { float3 vw=in.vw; float4 fx=in.fx,fy=in.fy; float4 O;  if(vw.y<-.05&&fy.w>.5) discard_fragment(); float g=1.; if(fy.x>0.){ g=melt(vw,fy.x); if(g<0.) discard_fragment(); } float a=pow(max(0.,1.-length(fire.xyz-vw)/10.),2.)*fire.w*cam.w;
  float3 c=mix(float3(.02,.018,.03),float3(.004,.006,.016),cam.w)+float3(.06,.02,.006)*a; if(fy.x>0.) c=mix(c,mix(float3(.1,1.6,1.1),float3(1.6,.6,.08),step(.5,fy.z)),ss(.14,.02,g)); c=mix(c,float3(1.2,.9,.5),fx.y*.5); O=float4(c,1.);  return O; }
struct SV { float4 pos [[position]]; float3 vw; float dim; };
vertex SV shadeV(VTX) { const device Vtx& e=v[vid]; const device Ins& i=s[iid]; float4x4 m=i.j[e.k.z]; float3 w=(m*float4(sway(float3(e.p),float(e.k.y),i.fx.x,misc.x,m[3].xyz),1.0f)).xyz; float y=max(w.y,0.0f); float2 d=w.xz-fire.xz; float2 o2=mix(float2(0.45f,-0.5f),d/max(length(d),0.01f)*0.85f,ss(0.35f,0.7f,cam.w));
  SV o; o.vw=float3(w.x+o2.x*y,0.02f,w.z+o2.y*y); o.pos=project(u,o.vw); o.dim=i.fx.z*(1.0f-min(1.0f,i.fy.x*1.3f)); return o; }
fragment float4 shadeF(SV in [[stage_in]], constant Uni& u [[buffer(2)]]) { float a=in.dim*mix(0.5f,0.16f+0.5f*min(1.0f,fire.w)*max(0.0f,1.0f-length(in.vw-fire.xyz)/16.0f),ss(0.35f,0.7f,cam.w)); if(a<0.01f) discard_fragment(); return float4(0.008f,0.01f,0.03f,a); }
struct QIn { packed_float3 p; packed_float2 uv; };
struct QV { float4 pos [[position]]; float4 f0; float3 vw; float2 vu; };
vertex QV quadV(uint vid [[vertex_id]], const device QIn* v [[buffer(0)]], constant Uni& u [[buffer(2)]]) { QV o; float3 w=float3(v[vid].p); o.pos=project(u,w); o.f0=vp*float4(w,1.0f); o.vw=w; o.vu=float2(v[vid].uv); return o; }
fragment float4 groundF(QV in [[stage_in]], constant Uni& u [[buffer(2)]], constant float4& tint [[buffer(3)]], texture2d<float> t [[texture(0)]], sampler sm [[sampler(1)]]) { float4 f0=in.f0; float3 vw=in.vw; float4 O;  float2 n=f0.xy/f0.w,uv=float2(n.x*.5+.5,.5-n.y*.5); float3 c=mix(t.sample(sm,uv,bias(2.6)).rgb,t.sample(sm,uv).rgb,.42); c=mix(float3(dot(c,float3(.3,.59,.11))),c,1.25); O=float4(ground(u,c*tint.rgb,vw),1.);  return O; }
fragment float4 pictureF(QV in [[stage_in]], constant Uni& u [[buffer(2)]], constant float4& tint [[buffer(3)]], texture2d<float> t [[texture(0)]], sampler sm [[sampler(1)]]) { float3 vw=in.vw; float2 vu=in.vu; float4 O;  float4 c=t.sample(sm,vu); if(c.a<.35) discard_fragment(); O=float4(ground(u,(c.rgb/max(c.a,.01))*tint.rgb,vw),tint.a);  return O; }
struct Bit { float4 a, b, c, d; };
struct BV { float4 pos [[position]]; float2 vq; float4 vc; float4 vd; float kd; };
vertex BV sparkV(uint vid [[vertex_id]], uint iid [[instance_id]], const device Bit* v [[buffer(0)]], constant Uni& u [[buffer(2)]]) { Bit i=v[iid]; float4 a=i.a,b=i.b,c=i.c,d=i.d; float2 q=float2((vid&1)?1.0f:-1.0f,(vid&2)?1.0f:-1.0f); BV o;
 float k=b.w; float3 eye=normalize(cam.xyz),up=normalize(float3(0.,eye.z,-eye.y)),rt=float3(1.,0.,0.); float3 w;
  if(k>19.5) w=a.xyz+float3(q.x,0.,q.y)*a.w*b.xyz;
  else if(k>9.5){ float3 ax=b.xyz; float len=max(length(ax),1e-4); float3 s=cross(ax/len,eye); s/=max(length(s),.05); w=a.xyz+ax*q.y+s*q.x*a.w; }
  else { if(k>2.5&&k<4.5) w=eye*2.2; else w=float3(0.); float cs=cos(d.x),sn=sin(d.x); float2 e=float2(q.x*b.x,q.y*b.y); e=float2(e.x*cs-e.y*sn,e.x*sn+e.y*cs)*a.w; w+=a.xyz+rt*e.x+up*e.y; }
  o.pos=project(u,w); o.vq=q; o.vc=c; o.vd=d; o.kd=k; return o; }
fragment float4 sparkF(BV in [[stage_in]], constant Uni& u [[buffer(2)]]) { float2 vq=in.vq; float4 vc=in.vc,vd=in.vd; float kd=in.kd; float4 O;  float2 q=vq; float k=kd,t=vd.y,s=vd.z,r=length(q),a=0.,cover=vd.w; float3 c=vc.rgb;
  if(k<.5){ a=max(0.,1.-r); a*=a; }                                   
  else if(k<1.5){                                                      
    float e=atan2(q.y,q.x),R=.84+.13*abs(sin(e*2.5+s*6.))-.05; float d=R-r; float w=ss(.35,1.,t); d-=w*(.35+.6*n2(q*2.2+s*9.,s*5.)); if(d<0.) discard_fragment();
    float sh=ss(-.1,.05,q.y*.8-q.x*.5+.15-r*.25); c*=mix(.58,1.08,sh); c=mix(c*.34,c,ss(.05,.10,d)); a=1.; }
  else if(k<2.5){                                                      
    float2 g=abs(q); float d=max(g.x*.9+g.y*.35,g.y*.95+g.x*.2); if(d>.92) discard_fragment(); c*=q.y+q.x*.4>.1?1.15:.7; c=mix(c,c*.1,step(.68,d)); a=1.; }
  else if(k<3.5){                                                      
    float e=atan2(q.y,q.x)/6.2832*11.,i=floor(e),f=abs(fract(e)-.5)*2.; float l=.5+.5*hash(float3(fmod(i+22.,11.),s*17.,3.)); float R=mix(.3,l,pow(1.-f,1.6))*(1.-t*t*.7); float d=R-r; if(d<0.) discard_fragment();
    float w=r/R; c=w<.5?float3(1.9,1.7,1.05):w<.78?float3(1.7,.85,.12):float3(1.05,.2,.015); a=1.-ss(.6,1.,t); cover*=a; }
  else if(k<4.5){                                                      
    float e=atan2(q.y,q.x); float go=clamp(t*2.6,0.,1.),head=mix(-1.9,1.35,go*(2.-go)); float back=(head-e)/2.9; if(back<0.||back>1.||r>1.) discard_fragment();
    float body=pow(1.-back,.75)*ss(0.,.07,back),thick=.42*body*(1.-ss(.4,1.,t)*.8),in0=.97-thick; float d=(r-in0)/max(thick,.001); if(d<0.||d>1.) discard_fragment();
    float er=n2(float2(e*3.2-t*6.,r*9.),s*7.); if(er<(back*.8+t*.9)-.55) discard_fragment();
    c=mix(float3(1.25,.26,.02),float3(1.7,.82,.1),ss(.22,.34,d)); c=mix(c,float3(2.1,1.9,1.15),ss(.62,.72,d)); c=mix(c,float3(.9,.16,.02),ss(.1,.02,d)); a=min(1.,1.6-t*1.5); cover=.9*a; }
  else if(k<5.5){                                                      
    float y=q.y*.5+.5,tm=misc.x,f=-1.;
    for(int i=0;i<5;i++){ float z=float(i),ph=s*7.+z*2.4,o=i==0?0.:(fmod(z,2.)<.5?-1.:1.)*(.2+.13*floor((z+1.)*.5)),hh=(i==0?.97:.74-.12*floor((z-1.)*.5))*(.9+.1*sin(tm*(5.+z)+ph)),v=y/hh; if(v>1.) continue;
      float w=(i==0?.44:.27)*pow(max(0.,sin(3.1416*pow(clamp(v,0.,1.),.5))),.75)*(1.-.2*v); float x=q.x-o*(1.-.35*v)-sin(tm*4.2+y*5.+ph)*.13*v*v-sin(tm*7.+y*9.+ph)*.05*v; f=max(f,(w-abs(x))*(1.25-.45*v)+(i==0?.0:-.02)); }
    float n=n2(float2(q.x*3.2,y*3.6-tm*2.6),s*5.); f+=(n-.5)*.13*ss(.15,.5,y); if(f<0.) discard_fragment();
    c=float3(.62,.05,.006); c=mix(c,float3(1.15,.20,.012),ss(.018,.03,f)); c=mix(c,float3(1.45,.58,.03),ss(.13,.16,f+(.25-y)*.06)); c=mix(c,float3(1.6,1.12,.20),ss(.25,.285,f+(.2-y)*.16)); a=1.; c*=vc.rgb; }
  else if(k<10.5){ float w=1.-abs(q.x),l=q.y*.5+.5; a=w*w*ss(0.,.9,l)*ss(1.,.93,l)*1.6; c=mix(c,float3(2.6,2.5,2.1),ss(.55,.9,w)*l); } 
  else if(k<11.5){ float l=q.y*.5+.5,w=.95*pow(max(0.,sin(3.1416*pow(l,1.9))),.7); float d=w-abs(q.x+sin(l*5.+s*9.+misc.x*6.)*.18*(1.-l)); if(d<0.) discard_fragment(); c=mix(c,c*.35+float3(1.3,1.5,1.3),ss(.34,.44,d)); a=1.; } 
  else if(k<20.5){ float d=abs(r-.84); float n=n2(float2(atan2(q.y,q.x)*2.,s*5.),t*2.); a=ss(.15*(1.1-t),.0,d-.02*n)*step(t*.75,n+.28); }                  
  else if(k<21.5){ float e=atan2(q.y,q.x),R=.62+.12*n2(float2(e*2.2,s*9.),1.); if(r<R){ c=mix(float3(.012,.008,.015),float3(.10,.06,.04),ss(R-.16,R,r)); c+=float3(.02,.5,.34)*ss(.45,0.,r)*vc.a; a=1.; cover=1.; } else { float w=n2(float2(e*3.5,s*3.),r*2.); if(r>.72+.28*w) discard_fragment(); c=float3(.19,.115,.07)*(q.y<0.?1.25:.75); a=1.; cover=1.; } } 
  else { a=(1.-ss(.2,1.,r))*.9; }                                
  a*=vc.a; if(k>20.5&&k<21.5) a=1.-ss(.75,1.,t); O=float4(c*a,a*cover);  return O; }
struct FV { float4 pos [[position]]; float2 uv; };
vertex FV postV(uint vid [[vertex_id]]) { FV o; float2 p=float2(float((vid<<1)&2),float(vid&2)); o.uv=float2(p.x,1.0f-p.y); o.pos=float4(p*2.0f-1.0f,0.0f,1.0f); return o; }
#define FPASS FV in [[stage_in]], constant float2& px [[buffer(3)]], texture2d<float> t [[texture(0)]], sampler sm [[sampler(1)]]
fragment float4 brightF(FPASS) { float2 uv=in.uv; float4 O;  float3 c=float3(0.); for(int i=0;i<4;i++){ float2 o=float2(float(i%2),float(i/2))*2.-1.; c+=min(t.sample(sm,uv+o*px).rgb,float3(4.)); } c*=.25; float l=max(c.r,max(c.g,c.b)); O=float4(c*ss(.85,1.6,l),1.);  return O; }
fragment float4 blurF(FPASS) { float2 uv=in.uv; float4 O;  float3 c=t.sample(sm,uv).rgb*.227; c+=(t.sample(sm,uv+px*1.385).rgb+t.sample(sm,uv-px*1.385).rgb)*.316; c+=(t.sample(sm,uv+px*3.231).rgb+t.sample(sm,uv-px*3.231).rgb)*.0703; O=float4(c,1.);  return O; }
fragment float4 postF(FV in [[stage_in]], constant float4& mixv [[buffer(3)]], texture2d<float> t [[texture(0)]], texture2d<float> g1 [[texture(1)]], texture2d<float> g2 [[texture(2)]], sampler sm [[sampler(1)]]) { float2 uv=in.uv; float4 O;  float3 c=t.sample(sm,uv).rgb+g1.sample(sm,uv).rgb*.22*mixv.y+g2.sample(sm,uv).rgb*.40*mixv.y;
  float2 d=uv-.5; d.y*=.9; c*=1.-ss(.32,.78,length(d))*mix(.35,.62,mixv.x);
  c=mix(c,c*c*(3.-2.*min(c,1.)),.28); float l=dot(c,float3(.3,.59,.11)); c=mix(float3(l),c,1.1); c+=float3(-.002,.002,.01)*mixv.x;
  float mx=max(c.r,max(c.g,c.b)); float k=mx>.72?(.72+.28*(1.-exp(-(mx-.72)*1.5)))/mx:1.; c*=k; c=mix(c,float3(mx*k),ss(2.2,6.,mx)*.5); O=float4(max(c,0.),1.);  return O; }
"""
}
