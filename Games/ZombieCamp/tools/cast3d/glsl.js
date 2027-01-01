// Bản GLSL của Ink3DShaders.swift. Sửa ở đây trước, xem đẹp rồi chép sang Metal.
export const HEAD = `#version 300 es
precision highp float; precision highp int;
uniform mat4 vp; uniform vec4 cam, fire, shake, misc; uniform vec4 lp[4], lc[4];
vec3 unsrgb(vec3 c){ return pow(max(c,0.),vec3(2.2)); }
vec4 project(vec3 w){ vec4 q=vp*vec4(w,1.); q.xy=q.xy*shake.xy+shake.zw*q.w; return q; }
float hash(vec3 p){ p=fract(p*vec3(.1031,.1030,.0973)); p+=dot(p,p.yxz+33.33); return fract((p.x+p.y)*p.z); }
float noise3(vec3 p){ vec3 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z); }
vec3 sway(vec3 p,float k,float gust,float t,vec3 o){
  if(k>2.5&&k<3.5){ float d=max(0.,.5-p.y); p.z-=d*d*(gust*.55+.05*sin(t*5.+p.y*5.+p.x*4.))+d*gust*.1*(1.+sin(t*13.+p.y*6.)); p.x+=d*d*.05*sin(t*3.+p.y*4.); }
  if(k>5.5){ float d=max(0.,p.y); p.x+=d*.09*sin(t*1.7+o.x*.7+o.z*.5+p.x*2.); }
  return p; }
`;
const LIT = `
vec3 lamps(vec3 base,vec3 n,vec3 p){ vec3 o=vec3(0.); for(int i=0;i<4;i++){ if(lc[i].w<=0.) continue; vec3 t=lp[i].xyz-p; float d=max(length(t),.01),a=max(0.,1.-d/lp[i].w); a*=a; o+=(base+.02)*lc[i].rgb*lc[i].w*a*(.25+.75*smoothstep(-.1,.2,dot(n,t/d))); } return o; }
vec3 lit(vec3 base,vec3 n,vec3 p,float h,float hero){
  float k=h-.5,night=cam.w,s=dot(n,normalize(vec3(-.45,.8,.5)));
  vec3 day=base*mix(vec3(.62,.64,.82),vec3(1.14,1.1,1.),smoothstep(-.03,.05,s-.14+k*.25));
  day*=1.+.16*smoothstep(.72,.78,s);
  float m=smoothstep(0.,.07,dot(n,normalize(vec3(-.5,.8,-.1)))-.35+k*.2);
  vec3 dark=base*(vec3(.13,.20,.42)*(1.+1.25*hero)+vec3(.15,.27,.55)*m*(1.+.3*hero));
  vec3 to=fire.xyz-p; float d=max(length(to),.01),a=pow(max(0.,1.-d/19.),1.7)*fire.w;
  dark+=base*vec3(1.55,.74,.25)*a*(.10+.95*smoothstep(-.04,.1,dot(n,to/d)+k*.25));
  return mix(day,dark,night)+lamps(base,n,p); }
`;
export const paintV = HEAD + `
layout(location=0) in vec3 p; layout(location=1) in vec3 n; layout(location=2) in vec3 r; layout(location=3) in vec4 c; layout(location=4) in vec4 k;
uniform mat4 j[10]; uniform vec4 fx; out vec3 vc,vn,vw,vl,vln; out float vk;
void main(){ mat4 m=j[int(k.z+.5)]; vec3 q=sway(p,k.y,fx.x,misc.x,m[3].xyz); vec4 w=m*vec4(q,1.); gl_Position=project(w.xyz); vc=unsrgb(c.rgb); vn=mat3(m)*n; vw=w.xyz; vl=p; vln=n; vk=k.y; }`;
const MELT = `
float melt(vec3 w,float d){ return noise3(w*3.3)*.6+noise3(w*8.)*.25+.15*clamp(w.y*.5,0.,1.)-d*1.05; }
`;
export const paintF = HEAD + LIT + MELT + `
in vec3 vc,vn,vw,vl,vln; in float vk; uniform vec4 fx,mood,fy; uniform sampler2D hatch; out vec4 O;
void main(){
  if(vw.y<-.05&&fy.w>.5) discard; float gone=1.; if(fy.x>0.){ gone=melt(vw,fy.x); if(gone<0.) discard; }
  vec3 b=pow(abs(normalize(vln))+.001,vec3(6.)); b/=b.x+b.y+b.z; vec3 q=vl*.55;
  float h=texture(hatch,q.zy).r*b.x+texture(hatch,q.xz).r*b.y+texture(hatch,q.xy).r*b.z;
  h=mix(h,.5,fy.y*.7); vec3 c=vc; float k=vk,night=cam.w;
  if(k>.5&&k<1.5){ float a=floor(atan(vl.x,vl.z)*5.5),e=floor(vl.y*13.); float m=(a-2.*floor(a/2.))+(e-2.*floor(e/2.)); c=m<.5?vec3(.93):m<1.5?vec3(.5):vec3(.13); }
  if(k>3.5&&k<4.5) c=fract((vl.z+vl.x*.6)*2.6)<.5?vec3(.62,.045,.03):vec3(.86,.82,.72);
  c=mix(vec3(dot(c,vec3(.3,.59,.11))),c,1.12);
  c*=1.+(h-.5)*.24;
  vec3 n=normalize(vn); if(!gl_FrontFacing) n=-n; vec3 v=normalize(cam.xyz-vw);
  vec3 o=lit(c,n,vw,h,fy.y);
  if(k>4.5&&k<5.5){ vec3 l=normalize(mix(vec3(-.45,.8,.5),normalize(fire.xyz-vw),night)); float s=pow(max(0.,dot(n,normalize(v+l))),14.); o=mix(o,mix(vec3(1.,.97,.85),vec3(1.1,.8,.4),night),smoothstep(.45,.52,s)*.85); }
  float edge=1.-max(0.,dot(n,v)),back=dot(n,normalize(vec3(-.7,.62,-.35)));
  float rim=smoothstep(.5,.56,edge)*smoothstep(.12,.22,back);
  o+=rim*mix(vec3(.16,.15,.1),vec3(.22,.42,.78),night)*(.45+.55*fy.y)*(.4+c);
  float warm=smoothstep(.56,.62,edge)*smoothstep(.2,.3,dot(n,normalize(fire.xyz-vw)))*night*max(0.,1.-length(fire.xyz-vw)/15.); o+=warm*vec3(.9,.42,.1)*fire.w*(.3+c);
  if(k>1.5&&k<2.5) o=c*mix(1.05,1.6,night);
  if(k>2.5&&k<3.5) o=mix(o,vc*mix(1.2,2.2,night),smoothstep(.10,.30,vc.g)*(.35+.65*night)*(.85+.15*sin(misc.x*7.+vl.x*9.)));
  o*=1.-fx.w; o=mix(o,mood.rgb,mood.a); o=mix(o,vec3(1.2,1.08,.84),fx.y*.8);
  if(fy.x>0.) o=mix(o,mix(vec3(.25,2.6,1.9),vec3(2.6,1.2,.2),step(.5,fy.z)),smoothstep(.16,.02,gone));
  O=vec4(o,1.); }`;
export const inkV = HEAD + `
layout(location=0) in vec3 p; layout(location=2) in vec3 r; layout(location=4) in vec4 k; uniform mat4 j[10]; uniform vec4 fx; out vec3 vw;
void main(){ float line=k.x/200.; if(line<.01){ gl_Position=vec4(2.,2.,2.,1.); vw=vec3(0.); return; } mat4 m=j[int(k.z+.5)];
  float wide=line*misc.w*(1.+.12*sin(p.x*13.+p.y*17.+p.z*11.)); vec3 w=(m*vec4(sway(p,k.y,fx.x,misc.x,m[3].xyz),1.)).xyz, q=mat3(m)*r; w+=q/max(length(q),1e-4)*wide; gl_Position=project(w); vw=w; }`;
export const inkF = HEAD + MELT + `
in vec3 vw; uniform vec4 fx,fy; out vec4 O;
void main(){ if(vw.y<-.05&&fy.w>.5) discard; float g=1.; if(fy.x>0.){ g=melt(vw,fy.x); if(g<0.) discard; } float a=pow(max(0.,1.-length(fire.xyz-vw)/10.),2.)*fire.w*cam.w;
  vec3 c=mix(vec3(.02,.018,.03),vec3(.004,.006,.016),cam.w)+vec3(.06,.02,.006)*a; if(fy.x>0.) c=mix(c,mix(vec3(.1,1.6,1.1),vec3(1.6,.6,.08),step(.5,fy.z)),smoothstep(.14,.02,g)); c=mix(c,vec3(1.2,.9,.5),fx.y*.5); O=vec4(c,1.); }`;
export const shadeV = HEAD + `
layout(location=0) in vec3 p; layout(location=4) in vec4 k; uniform mat4 j[10]; uniform vec4 fx,fy; out vec3 vw; out float dim;
void main(){ mat4 m=j[int(k.z+.5)]; vec3 w=(m*vec4(sway(p,k.y,fx.x,misc.x,m[3].xyz),1.)).xyz; float y=max(w.y,0.); vec2 d=w.xz-fire.xz; vec2 o=mix(vec2(.45,-.5),d/max(length(d),.01)*.85,step(.5,cam.w)); vw=vec3(w.x+o.x*y,.02,w.z+o.y*y); gl_Position=project(vw); dim=fx.z*(1.-min(1.,fy.x*1.3)); }`;
export const shadeF = HEAD + `
in vec3 vw; in float dim; out vec4 O; void main(){ float a=.5*dim; if(cam.w>.5) a=dim*(.16+.5*min(1.,fire.w)*max(0.,1.-length(vw-fire.xyz)/16.)); if(a<.01) discard; O=vec4(.008,.01,.03,a); }`;
export const quadV = HEAD + `
layout(location=0) in vec3 p; layout(location=1) in vec2 uv; out vec4 f0; out vec3 vw; out vec2 vu; void main(){ gl_Position=project(p); f0=vp*vec4(p,1.); vw=p; vu=uv; }`;
const GROUND = LIT + `
vec3 ground(vec3 c,vec3 w){ float d=length(w-fire.xyz),a=pow(max(0.,1.-d/13.5),2.1)*fire.w; float q=a*6.; q=(floor(q)+smoothstep(.35,.65,fract(q)))/6.; a=mix(a,q,.45);
  float cloud=noise3(vec3(w.x*.16+misc.x*.03,w.z*.16,3.));
  vec3 n=c*vec3(.085,.15,.31)*(.8+.55*smoothstep(.35,.65,cloud))+c*vec3(1.5,.72,.25)*a; n=mix(n,vec3(.02,.055,.11),smoothstep(-8.,-24.,w.z-fire.z)*.35);
  return mix(c*(.9+.16*smoothstep(.35,.65,cloud)),n,cam.w)+lamps(c,vec3(0.,1.,0.),w); }`;
export const groundF = HEAD + GROUND + `
in vec4 f0; in vec3 vw; in vec2 vu; uniform vec4 tint; uniform sampler2D t; out vec4 O;
void main(){ vec2 n=f0.xy/f0.w,uv=vec2(n.x*.5+.5,.5-n.y*.5); vec3 c=unsrgb(mix(texture(t,uv,2.6).rgb,texture(t,uv).rgb,.42)); c=mix(vec3(dot(c,vec3(.3,.59,.11))),c,1.25); O=vec4(ground(c*tint.rgb,vw),1.); }`;
export const pictureF = HEAD + GROUND + `
in vec4 f0; in vec3 vw; in vec2 vu; uniform vec4 tint; uniform sampler2D t; out vec4 O;
void main(){ vec4 c=texture(t,vu); if(c.a<.35) discard; O=vec4(ground(unsrgb(c.rgb/max(c.a,.01))*tint.rgb,vw),tint.a); }`;
/* Hạt: một khung vuông mỗi hạt. a=(chỗ, cỡ) b=(trục, loại) c=(màu) d=(xoay, tuổi 0..1, hạt giống, che nền) */
export const sparkV = HEAD + `
layout(location=0) in vec2 q; layout(location=1) in vec4 a; layout(location=2) in vec4 b; layout(location=3) in vec4 c; layout(location=4) in vec4 d;
out vec2 vq; out vec4 vc,vd; out float kd;
void main(){ float k=b.w; vec3 eye=normalize(cam.xyz),up=normalize(vec3(0.,eye.z,-eye.y)),rt=vec3(1.,0.,0.); vec3 w;
  if(k>19.5) w=a.xyz+vec3(q.x,0.,q.y)*a.w*b.xyz;
  else if(k>9.5){ vec3 ax=b.xyz; float len=max(length(ax),1e-4); vec3 s=cross(ax/len,eye); s/=max(length(s),.05); w=a.xyz+ax*q.y+s*q.x*a.w; }
  else { if(k>2.5&&k<4.5) w=eye*2.2; else w=vec3(0.); float cs=cos(d.x),sn=sin(d.x); vec2 e=vec2(q.x*b.x,q.y*b.y); e=vec2(e.x*cs-e.y*sn,e.x*sn+e.y*cs)*a.w; w+=a.xyz+rt*e.x+up*e.y; }
  gl_Position=project(w); vq=q; vc=c; vd=d; kd=k; }`;
export const sparkF = HEAD + `
in vec2 vq; in vec4 vc,vd; in float kd; out vec4 O;
float n2(vec2 p,float z){ return noise3(vec3(p,z)); }
void main(){ vec2 q=vq; float k=kd,t=vd.y,s=vd.z,r=length(q),a=0.,cover=vd.w; vec3 c=vc.rgb;
  if(k<.5){ a=max(0.,1.-r); a*=a; }                                   // 0 quầng sáng
  else if(k<1.5){                                                      // 1 cụm khói bụi
    float e=atan(q.y,q.x),R=.84+.13*abs(sin(e*2.5+s*6.))-.05; float d=R-r; float w=smoothstep(.35,1.,t); d-=w*(.35+.6*n2(q*2.2+s*9.,s*5.)); if(d<0.) discard;
    float sh=smoothstep(-.1,.05,q.y*.8-q.x*.5+.15-r*.25); c*=mix(.58,1.08,sh); c=mix(c*.34,c,smoothstep(.05,.10,d)); a=1.; }
  else if(k<2.5){                                                      // 2 mảnh đất, gỗ
    vec2 g=abs(q); float d=max(g.x*.9+g.y*.35,g.y*.95+g.x*.2); if(d>.92) discard; c*=q.y+q.x*.4>.1?1.15:.7; c=mix(c,c*.1,step(.68,d)); a=1.; }
  else if(k<3.5){                                                      // 3 chớp va chạm
    float e=atan(q.y,q.x)/6.2832*11.,i=floor(e),f=abs(fract(e)-.5)*2.; float l=.5+.5*hash(vec3(mod(i+22.,11.),s*17.,3.)); float R=mix(.3,l,pow(1.-f,1.6))*(1.-t*t*.7); float d=R-r; if(d<0.) discard;
    float w=r/R; c=w<.5?vec3(1.9,1.7,1.05):w<.78?vec3(1.7,.85,.12):vec3(1.05,.2,.015); a=1.-smoothstep(.6,1.,t); cover*=a; }
  else if(k<4.5){                                                      // 4 vệt chém
    float e=atan(q.y,q.x); float go=clamp(t*2.6,0.,1.),head=mix(-1.9,1.35,go*(2.-go)); float back=(head-e)/2.9; if(back<0.||back>1.||r>1.) discard;
    float body=pow(1.-back,.75)*smoothstep(0.,.07,back),thick=.42*body*(1.-smoothstep(.4,1.,t)*.8),in0=.97-thick; float d=(r-in0)/max(thick,.001); if(d<0.||d>1.) discard;
    float er=n2(vec2(e*3.2-t*6.,r*9.),s*7.); if(er<(back*.8+t*.9)-.55) discard;
    c=mix(vec3(1.25,.26,.02),vec3(1.7,.82,.1),smoothstep(.22,.34,d)); c=mix(c,vec3(2.1,1.9,1.15),smoothstep(.62,.72,d)); c=mix(c,vec3(.9,.16,.02),smoothstep(.1,.02,d)); a=min(1.,1.6-t*1.5); cover=.9*a; }
  else if(k<5.5){                                                      // 5 lửa trại
    float y=q.y*.5+.5,tm=misc.x,f=-1.;
    for(int i=0;i<5;i++){ float z=float(i),ph=s*7.+z*2.4,o=i==0?0.:(mod(z,2.)<.5?-1.:1.)*(.2+.13*floor((z+1.)*.5)),hh=(i==0?.97:.74-.12*floor((z-1.)*.5))*(.9+.1*sin(tm*(5.+z)+ph)),v=y/hh; if(v>1.) continue;
      float w=(i==0?.44:.27)*pow(max(0.,sin(3.1416*pow(clamp(v,0.,1.),.5))),.75)*(1.-.2*v); float x=q.x-o*(1.-.35*v)-sin(tm*4.2+y*5.+ph)*.13*v*v-sin(tm*7.+y*9.+ph)*.05*v; f=max(f,(w-abs(x))*(1.25-.45*v)+(i==0?.0:-.02)); }
    float n=n2(vec2(q.x*3.2,y*3.6-tm*2.6),s*5.); f+=(n-.5)*.13*smoothstep(.15,.5,y); if(f<0.) discard;
    c=vec3(.62,.05,.006); c=mix(c,vec3(1.15,.20,.012),smoothstep(.018,.03,f)); c=mix(c,vec3(1.45,.58,.03),smoothstep(.13,.16,f+(.25-y)*.06)); c=mix(c,vec3(1.6,1.12,.20),smoothstep(.25,.285,f+(.2-y)*.16)); a=1.; c*=vc.rgb; }
  else if(k<10.5){ float w=1.-abs(q.x),l=q.y*.5+.5; a=w*w*smoothstep(0.,.9,l)*smoothstep(1.,.93,l)*1.6; c=mix(c,vec3(2.6,2.5,2.1),smoothstep(.55,.9,w)*l); } // 10 tia lửa
  else if(k<11.5){ float l=q.y*.5+.5,w=.95*pow(max(0.,sin(3.1416*pow(l,1.9))),.7); float d=w-abs(q.x+sin(l*5.+s*9.+misc.x*6.)*.18*(1.-l)); if(d<0.) discard; c=mix(c,c*.35+vec3(1.3,1.5,1.3),smoothstep(.34,.44,d)); a=1.; } // 11 đốm hồn
  else if(k<20.5){ float d=abs(r-.84); float n=n2(vec2(atan(q.y,q.x)*2.,s*5.),t*2.); a=smoothstep(.15*(1.1-t),.0,d-.02*n)*step(t*.75,n+.28); }                  // 20 vòng sóng đất
  else if(k<21.5){ float e=atan(q.y,q.x),R=.62+.12*n2(vec2(e*2.2,s*9.),1.); if(r<R){ c=mix(vec3(.012,.008,.015),vec3(.10,.06,.04),smoothstep(R-.16,R,r)); c+=vec3(.02,.5,.34)*smoothstep(.45,0.,r)*vc.a; a=1.; cover=1.; } else { float w=n2(vec2(e*3.5,s*3.),r*2.); if(r>.72+.28*w) discard; c=vec3(.19,.115,.07)*(q.y<0.?1.25:.75); a=1.; cover=1.; } } // 21 hố đất
  else { a=(1.-smoothstep(.2,1.,r))*.9; }                                // 22 bóng tròn
  a*=vc.a; if(k>20.5&&k<21.5) a=1.-smoothstep(.75,1.,t); O=vec4(c*a,a*cover); }`;
export const postV = `#version 300 es
out vec2 uv; void main(){ vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2); uv=p; gl_Position=vec4(p*2.-1.,0.,1.); }`;
export const brightF = `#version 300 es
precision highp float; in vec2 uv; uniform sampler2D t; uniform vec2 px; out vec4 O;
void main(){ vec3 c=vec3(0.); for(int i=0;i<4;i++){ vec2 o=vec2(i%2,i/2)*2.-1.; c+=min(texture(t,uv+o*px).rgb,vec3(4.)); } c*=.25; float l=max(c.r,max(c.g,c.b)); O=vec4(c*smoothstep(.85,1.6,l),1.); }`;
export const blurF = `#version 300 es
precision highp float; in vec2 uv; uniform sampler2D t; uniform vec2 px; out vec4 O;
void main(){ vec3 c=texture(t,uv).rgb*.227; c+=(texture(t,uv+px*1.385).rgb+texture(t,uv-px*1.385).rgb)*.316; c+=(texture(t,uv+px*3.231).rgb+texture(t,uv-px*3.231).rgb)*.0703; O=vec4(c,1.); }`;
export const postF = `#version 300 es
precision highp float; in vec2 uv; uniform sampler2D t,g1,g2; uniform vec4 mixv; out vec4 O; // (đêm, sức quầng, -, -)
void main(){ vec3 c=texture(t,uv).rgb+texture(g1,uv).rgb*.22*mixv.y+texture(g2,uv).rgb*.40*mixv.y;
  vec2 d=uv-.5; d.y*=.9; c*=1.-smoothstep(.32,.78,length(d))*mix(.35,.62,mixv.x);
  c=mix(c,c*c*(3.-2.*min(c,1.)),.28); float l=dot(c,vec3(.3,.59,.11)); c=mix(vec3(l),c,1.1); c+=vec3(-.002,.002,.01)*mixv.x;
  float mx=max(c.r,max(c.g,c.b)); float k=mx>.72?(.72+.28*(1.-exp(-(mx-.72)*1.5)))/mx:1.; c*=k; c=mix(c,vec3(mx*k),smoothstep(2.2,6.,mx)*.5); O=vec4(pow(max(c,0.),vec3(1./2.2)),1.); }`;
