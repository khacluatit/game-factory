/// Shader của cảnh phố 3D, nối ngay sau `Ink3DShaders.source` nên dùng lại được lit, ground, project…
enum TownShaders {
    static let source = """
struct TownU { float4 who; float4 sky; float4 rt; float4 up; };
struct BoxI { packed_float3 size; packed_float3 at; packed_float4 q; uchar4 c; uchar4 k; };
struct PropI { float4x4 m; float4 tint; };
struct TV { float4 pos [[position]]; float3 vc, vn, vw, vl, vln; float vk; };
struct TI { float4 pos [[position]]; float3 vw; };
struct TS { float4 pos [[position]]; float3 vw; };
static float roadX(float z){ return 3.6f*sin(z*.055f); }
static float landY(float2 p){ return 3.4f*(1.f-ss(9.f,32.f,p.y))+4.2f*(1.f-ss(-40.f,-12.f,p.y))+4.5f*ss(17.f,42.f,abs(p.x-roadX(p.y))); }
static float3 spin(float4 q,float3 v){ return v+2.f*cross(q.xyz,cross(q.xyz,v)+q.w*v); }
/* Tường đứng giữa máy quay và người thì khoét một lỗ tròn, mép nét chì. */
static float hole(constant Uni& u,constant TownU& t,float3 p,float h){ if(t.who.w<.01f||p.y<t.who.y-2.f) return 1.f; float3 a=t.who.xyz-cam.xyz; float k=dot(p-cam.xyz,a)/dot(a,a); if(k>.93f||k<.02f) return 1.f; return length(p-cam.xyz-a*k)/k-3.9f*t.who.w-(h-.5f)*.8f; }
static float3 mist(constant Uni& u,constant TownU& t,float3 c,float3 p){ return mix(c,t.sky.rgb,ss(t.sky.w*.5f,t.sky.w,length(p-cam.xyz))); }
static float3 cube(uint v,thread float3& n){ const float2 k[6]={float2(-1,-1),float2(1,-1),float2(1,1),float2(-1,-1),float2(1,1),float2(-1,1)}; uint f=v/6; float s=(f&1)?1.f:-1.f; float2 a=k[v%6]; a.x*=s; uint x=f/2; n=x==0?float3(s,0,0):x==1?float3(0,s,0):float3(0,0,s); return x==0?float3(s,a.x,a.y):x==1?float3(a.y,s,a.x):float3(a.x,a.y,s); }
static float wideAt(constant Uni& u,float3 w){ return .04f*clamp(length(w-cam.xyz)/11.f,.55f,3.2f); }
vertex TV boxV(uint vid [[vertex_id]],uint iid [[instance_id]],const device BoxI* b [[buffer(0)]],constant Uni& u [[buffer(2)]]){ const device BoxI& e=b[iid]; float3 n; float3 c=cube(vid,n)*.5f*float3(e.size); float4 q=float4(e.q); TV o; o.vw=float3(e.at)+spin(q,c); o.pos=project(u,o.vw); o.vc=unsrgb(float3(e.c.rgb)/255.f); o.vn=spin(q,n); o.vl=o.vw; o.vln=o.vn; o.vk=float(e.k.y); return o; }
vertex TI boxInkV(uint vid [[vertex_id]],uint iid [[instance_id]],const device BoxI* b [[buffer(0)]],constant Uni& u [[buffer(2)]]){ const device BoxI& e=b[iid]; float3 n; float3 k=cube(vid,n); float4 q=float4(e.q); float3 w=float3(e.at)+spin(q,k*.5f*float3(e.size)); float l=float(e.k.x)/200.f; TI o; o.vw=w; w+=spin(q,k)*.577f*l*wideAt(u,w)*(1.f+.2f*sin(w.x*13.f+w.y*17.f+w.z*11.f)); o.pos=project(u,w); return o; }
vertex TV propV(uint vid [[vertex_id]],uint iid [[instance_id]],const device Vtx* v [[buffer(0)]],const device PropI* s [[buffer(1)]],constant Uni& u [[buffer(2)]]){ const device Vtx& e=v[vid]; const device PropI& i=s[iid]; float4 w=i.m*float4(float3(e.p),1.f); TV o; o.vw=w.xyz; o.pos=project(u,w.xyz); float3 c=float3(e.c.rgb)/255.f; if(c.r>.95f&&c.b>.95f&&c.g<.1f) c=i.tint.rgb; o.vc=unsrgb(c); o.vn=(i.m*float4(float3(e.n),0.f)).xyz; o.vl=float3(e.p)*length(i.m[1].xyz); o.vln=float3(e.n); o.vk=float(e.k.y); return o; }
vertex TI propInkV(uint vid [[vertex_id]],uint iid [[instance_id]],const device Vtx* v [[buffer(0)]],const device PropI* s [[buffer(1)]],constant Uni& u [[buffer(2)]]){ const device Vtx& e=v[vid]; const device PropI& i=s[iid]; TI o; float l=float(e.k.x)/200.f; float3 w=(i.m*float4(float3(e.p),1.f)).xyz; o.vw=w; if(l<.01f){ o.pos=float4(2.f,2.f,2.f,1.f); return o; } float3 q=(i.m*float4(float3(e.r),0.f)).xyz; w+=q/max(length(q),1e-4f)*l*wideAt(u,w)*(1.f+.15f*sin(w.x*13.f+w.y*17.f+w.z*11.f)); o.pos=project(u,w); return o; }
fragment float4 townF(TV in [[stage_in]],bool front [[front_facing]],constant Uni& u [[buffer(2)]],constant TownU& t [[buffer(4)]],texture2d<float> hatch [[texture(0)]],sampler sm [[sampler(0)]]){
  float3 b=pow(abs(normalize(in.vln))+.001f,float3(6.f)); b/=b.x+b.y+b.z; float3 q=in.vl*.55f; float h=hatch.sample(sm,q.zy).r*b.x+hatch.sample(sm,q.xz).r*b.y+hatch.sample(sm,q.xy).r*b.z;
  float cut=hole(u,t,in.vw,h); if(cut<0.f) discard_fragment(); float3 c=in.vc; float k=in.vk,night=cam.w;
  if(k>3.5f&&k<4.5f) c=fract((in.vl.z+in.vl.x*.6f)*2.6f)<.5f?float3(.62f,.045f,.03f):float3(.86f,.82f,.72f);
  c*=1.f+(h-.5f)*.34f; c+=max(0.f,h-.62f)*.12f; float3 n=normalize(in.vn); if(!front) n=-n; float3 o=lit(u,c,n,in.vw,h,.35f);
  if(k>1.5f&&k<2.5f) o=c*mix(1.05f,1.7f,night);
  if(k>6.5f) o=mix(c*.8f,in.vc*(1.5f+(h-.5f)*.5f),max(.35f,night));
  if(cut<.14f) o=float3(.018f,.016f,.022f); return float4(mist(u,t,o,in.vw),1.f); }
fragment float4 townInkF(TI in [[stage_in]],constant Uni& u [[buffer(2)]],constant TownU& t [[buffer(4)]]){ if(hole(u,t,in.vw,.5f)<0.f) discard_fragment(); return float4(mist(u,t,mix(float3(.02f,.018f,.03f),float3(.006f,.008f,.02f),cam.w),in.vw),1.f); }
static float3 flatTo(constant Uni& u,float3 w){ float y=clamp(w.y-landY(w.xz),0.f,7.f); float2 d=w.xz-fire.xz; float2 o=mix(float2(.45f,-.5f),d/max(length(d),.01f)*.7f,ss(.35f,.7f,cam.w)); float2 p=w.xz+o*y; return float3(p.x,landY(p)+.05f,p.y); }
vertex TS boxShadeV(uint vid [[vertex_id]],uint iid [[instance_id]],const device BoxI* b [[buffer(0)]],constant Uni& u [[buffer(2)]]){ const device BoxI& e=b[iid]; float3 n; TS o; o.vw=flatTo(u,float3(e.at)+spin(float4(e.q),cube(vid,n)*.5f*float3(e.size))); o.pos=project(u,o.vw); return o; }
vertex TS propShadeV(uint vid [[vertex_id]],uint iid [[instance_id]],const device Vtx* v [[buffer(0)]],const device PropI* s [[buffer(1)]],constant Uni& u [[buffer(2)]]){ TS o; o.vw=flatTo(u,(s[iid].m*float4(float3(v[vid].p),1.f)).xyz); o.pos=project(u,o.vw); return o; }
vertex TS bodyShadeV(uint vid [[vertex_id]],uint iid [[instance_id]],const device Vtx* v [[buffer(0)]],const device Ins* s [[buffer(1)]],constant Uni& u [[buffer(2)]]){ const device Vtx& e=v[vid]; TS o; o.vw=flatTo(u,(s[iid].j[e.k.z]*float4(float3(e.p),1.f)).xyz); o.pos=project(u,o.vw); return o; }
fragment float4 townShadeF(TS in [[stage_in]],constant Uni& u [[buffer(2)]],constant TownU& t [[buffer(4)]]){ float a=mix(.42f,.12f+.4f*max(0.f,1.f-length(in.vw-fire.xyz)/18.f),ss(.35f,.7f,cam.w))*(1.f-ss(t.sky.w*.4f,t.sky.w*.85f,length(in.vw-cam.xyz))); if(a<.01f) discard_fragment(); return float4(.008f,.01f,.03f,a); }
vertex TS soilV(uint vid [[vertex_id]],const device packed_float3* v [[buffer(0)]],constant Uni& u [[buffer(2)]]){ TS o; o.vw=float3(v[vid]); o.pos=project(u,o.vw); return o; }
static float lineAt(float d,float w,float a){ return 1.f-ss(w-a,w+a,abs(d)); }
static float saw(float x){ return x-2.f*floor(x/2.f); }
fragment float4 soilF(TS in [[stage_in]],constant Uni& u [[buffer(2)]],constant TownU& t [[buffer(4)]],texture2d<float> hatch [[texture(0)]],sampler sm [[sampler(0)]]){
  float2 p=in.vw.xz; float h=hatch.sample(sm,p*.3f).r,h2=hatch.sample(sm,p*.07f+.3f).r,k=h-.5f,e=.14f*sin(p.y*1.3f)+.07f*sin(p.y*3.7f+1.f);
  float x=p.x-roadX(p.y),st=abs(x)-3.5f+e; float2 yc=(p-float2(roadX(-1.f)-1.5f,-.6f))/10.f; float yd=(length(yc)-1.f)*10.f+e*2.f,ln=max(abs(p.y-1.f)-2.1f+e*1.6f+.25f*sin(p.x*.6f),-x);
  float3 grass=mix(float3(.24f,.35f,.10f),float3(.36f,.44f,.15f),h2)*(1.f+k*.5f); float3 stone=float3(.47f,.44f,.37f)*(1.f+k*.28f+(h2-.5f)*.2f);
  float2 b=float2(p.x,p.y*.9f+.45f*saw(floor(p.x/1.1f)))/1.1f; float2 fb=fract(b)-.5f; float aa=fwidth(p.x)+fwidth(p.y); float j=max(lineAt(fb.x,.02f,aa*.5f+.004f),lineAt(fb.y,.02f,aa*.5f+.004f)); stone*=1.f-.28f*j*step(.34f,h); stone=mix(stone,grass,.55f*ss(.56f,.66f,h2+.12f*j));
  float3 dirt=float3(.55f,.38f,.20f)*(1.f+k*.35f+(h2-.5f)*.25f); float d=min(st,yd),w1=fwidth(d)+.01f,w2=fwidth(ln)+.01f; float3 c=mix(grass,dirt,ss(.06f,-.06f,ln)); c=mix(c,mix(stone,dirt,.35f*ss(1.f,-1.f,yd)*ss(-.5f,.5f,st)),ss(.05f,-.05f,d));
  c=mix(c,float3(.05f,.045f,.04f),max(.9f*lineAt(d+k*.05f,.045f,w1),.7f*lineAt(ln+k*.06f,.035f,w2)*ss(-.1f,.1f,d)));
  return float4(mist(u,t,ground(u,c,in.vw),in.vw),1.f); }
struct SignV { packed_float3 p; packed_float3 n; packed_float2 uv; };
struct GV { float4 pos [[position]]; float3 vw, vn; float2 uv; };
vertex GV signV(uint vid [[vertex_id]],const device SignV* v [[buffer(0)]],constant Uni& u [[buffer(2)]]){ GV o; o.vw=float3(v[vid].p); o.vn=float3(v[vid].n); o.uv=float2(v[vid].uv); o.pos=project(u,o.vw); return o; }
fragment float4 signF(GV in [[stage_in]],constant Uni& u [[buffer(2)]],constant TownU& t [[buffer(4)]],texture2d<float> hatch [[texture(0)]],texture2d<float> map [[texture(1)]],sampler sm [[sampler(0)]],sampler ed [[sampler(1)]]){ float h=hatch.sample(sm,in.vw.xy*.5f+in.vw.zy*.5f).r; if(hole(u,t,in.vw,h)<0.f) discard_fragment(); float3 c=map.sample(ed,in.uv).rgb*(1.f+(h-.5f)*.3f); return float4(mist(u,t,lit(u,c,in.vn,in.vw,h,.35f)+c*cam.w*.14f,in.vw),1.f); }
vertex BV flareV(uint vid [[vertex_id]],uint iid [[instance_id]],const device Bit* v [[buffer(0)]],constant Uni& u [[buffer(2)]],constant TownU& t [[buffer(4)]]){ Bit i=v[iid]; float2 q=float2((vid&1)?1.f:-1.f,(vid&2)?1.f:-1.f); BV o; float3 w=i.b.w>19.5f?i.a.xyz+float3(q.x,0.f,q.y)*i.a.w*i.b.xyz:i.a.xyz+t.rt.xyz*q.x*i.b.x*i.a.w+(i.b.w>4.5f?float3(0.f,1.f,0.f):t.up.xyz)*q.y*i.b.y*i.a.w; o.pos=project(u,w); o.vq=q; o.vc=i.c; o.vd=i.d; o.kd=i.b.w; return o; }

"""
}
