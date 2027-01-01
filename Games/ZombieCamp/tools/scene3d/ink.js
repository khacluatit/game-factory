// Bút chì: ghép khối, tô gạch chéo, viền đậm, bóng gạch.
import * as T from 'three';
import { landGLSL } from './land.js';

export const U = { // dùng chung cho mọi vật liệu
  night: { value: 0 }, fire: { value: new T.Vector3(0, 1.3, 0) }, power: { value: 1 },
  sky: { value: new T.Color() }, hatch: { value: null }, step: { value: 0 }, far: { value: 24 }, gust: { value: 0 }, time: { value: 0 },
  lamps: { value: Array.from({ length: 5 }, () => new T.Vector4(0, -99, 0, 0)) }, who: { value: new T.Vector3() }, cut: { value: 0 }, // đèn phụ, chỗ cần khoét tường
};

/** Mảng nét chì chéo, lặp liền mép. */
function hatchTexture() {
  const n = 512, c = Object.assign(document.createElement('canvas'), { width: n, height: n }), g = c.getContext('2d');
  let s = 7; const r = () => (s = (s * 16807) % 2147483647) / 2147483647;
  g.fillStyle = '#808080'; g.fillRect(0, 0, n, n); g.lineCap = 'round';
  for (let i = 0; i < 1500; i++) {
    const x = r() * n, y = r() * n, l = 25 + r() * 75, a = -0.95 + (r() - .5) * .22, w = r() < .55;
    g.strokeStyle = w ? `rgba(255,255,255,${.25 + r() * .55})` : `rgba(0,0,0,${.15 + r() * .4})`;
    g.lineWidth = 1 + r() * 2.6;
    for (const dx of [-n, 0, n]) for (const dy of [-n, 0, n]) {
      const X = x + dx, Y = y + dy; if (X < -110 || X > n + 110 || Y < -110 || Y > n + 110) continue;
      g.beginPath(); g.moveTo(X, Y); g.quadraticCurveTo(X + Math.cos(a) * l / 2 + 2, Y + Math.sin(a) * l / 2, X + Math.cos(a) * l, Y + Math.sin(a) * l); g.stroke();
    }
  }
  const t = new T.CanvasTexture(c); t.wrapS = t.wrapT = T.RepeatWrapping; t.anisotropy = 4; return t;
}
U.hatch.value = hatchTexture();

const common = `uniform float night,power,far,time,cut; uniform vec3 fire,sky,who; uniform vec4 lamps[5]; uniform sampler2D hatch;
/* Tường đứng giữa máy quay và Minh thì khoét một lỗ tròn, mép nét chì. */
float hole(vec3 p,float h){ vec3 a=who-cameraPosition; float t=dot(p-cameraPosition,a)/dot(a,a); if(cut<.01||t>.93||t<0.||p.y<who.y-.5) return 1.; return length(p-cameraPosition-a*t)/t-3.9*cut-(h-.5)*.7; }
vec3 glowAt(vec3 n,vec3 p,float k){ vec3 s=vec3(0.); for(int i=0;i<5;i++){ vec3 v=lamps[i].xyz-p; float d=length(v), a=pow(max(0.,1.-d/11.),1.7)*lamps[i].w; s+=vec3(1.35,.80,.38)*a*(smoothstep(-.05,.18,dot(n,v/d)+k*.6)*.95+.12); } return s; }
vec3 lit(vec3 base, vec3 n, vec3 p, float h){
  float k=(h-.5);
  float sun=smoothstep(-.08,.1,dot(n,normalize(vec3(-.45,.8,.5)))-.12+k*.55);
  vec3 day=base*mix(vec3(.74,.75,.82),vec3(1.12,1.10,1.04),sun);
  vec3 toF=fire-p; float d=length(toF), a=pow(max(0.,1.-d/12.),1.7)*power;
  float f=smoothstep(-.05,.18,dot(n,toF/d)+k*.6);
  vec3 dark=base*vec3(.34,.40,.62)*(.85+.35*smoothstep(0.,.2,n.y+k*.5));
  dark+=base*vec3(1.35,.86,.46)*a*(f*.95+.12); dark+=base*glowAt(n,p,k);
  return mix(day,dark,night);
}
vec3 mist(vec3 c, float d){ return mix(c,sky,smoothstep(far,far*1.35+8.,d)); }`;

const swayGL = `uniform float gust; uniform highp float time; vec3 sway(vec3 p,float k){ if(k>2.5&&k<3.5){ float d=max(0.,.5-p.y); p.z-=d*d*(gust*.55+.05*sin(time*5.+p.y*5.+p.x*4.))+d*gust*.1*(1.+sin(time*13.+p.y*6.)); p.x+=d*d*.05*sin(time*3.+p.y*4.); } return p; }`;
const shared = u => ({ ...U, ...u });

const mkPaint = city => new T.ShaderMaterial({ defines: city ? { CITY: 1 } : {},
  uniforms: shared({}), side: T.DoubleSide,
  vertexShader: swayGL + `attribute vec3 color; attribute vec2 kind; varying vec3 vC,vN,vP,vL,vLN; varying float vK,vD;
  void main(){ vC=color; vK=kind.y; vL=position; vLN=normal; vN=mat3(modelMatrix)*normal; vec4 w=modelMatrix*vec4(sway(position,kind.y),1.); vP=w.xyz; vec4 m=viewMatrix*w; vD=-m.z; gl_Position=projectionMatrix*m; }`,
  fragmentShader: common + `varying vec3 vC,vN,vP,vL,vLN; varying float vK,vD; uniform float step;
  void main(){
    vec3 b=pow(abs(normalize(vLN)),vec3(6.)); b/=b.x+b.y+b.z; vec3 q=vL*.85+step*vec3(.37,.61,.23);
    float h=texture2D(hatch,q.zy).r*b.x+texture2D(hatch,q.xz).r*b.y+texture2D(hatch,q.xy).r*b.z;
    float rim=1.;
    #ifdef CITY
    rim=hole(vP,h); if(rim<0.) discard;
    #endif
    vec3 c=vC;
    if(vK>.5&&vK<1.5){ vec3 g=floor(vec3(atan(vL.x,vL.z)*5.5,vL.y*13.,0.)); float m=mod(g.x,2.)+mod(g.y,2.); c=m<.5?vec3(.93):m<1.5?vec3(.50):vec3(.13); }
    if(vK>3.5&&vK<4.5) c=fract((vL.z+vL.x*.6)*2.6)<.5?vec3(.62,.045,.03):vec3(.86,.82,.72);
    c=c*(1.+(h-.5)*.55)+max(0.,h-.62)*.32;
    vec3 n=normalize(vN); if(!gl_FrontFacing) n=-n;
    vec3 o=vK>1.5&&vK<2.5? c*mix(1.,.62+.5*power*.6,night): lit(c,n,vP,h);
    if(vK>2.5&&vK<3.5) o=mix(o,vC*1.25,smoothstep(.10,.30,vC.g)*(.35+.65*night)*(.85+.15*sin(time*7.+vL.x*9.)));
    if(vK>4.5&&vK<5.5){ vec3 v=normalize(cameraPosition-vP), l=normalize(mix(vec3(-.45,.8,.5),normalize(fire-vP),night)); float s=pow(max(0.,dot(n,normalize(v+l))),14.); o=mix(o,vec3(1.,.93,.62),smoothstep(.42,.55,s+(h-.5)*.5)*.9); o*=mix(.72,1.,smoothstep(-.35,.15,n.y+(h-.5)*.4)); }
    if(vK>5.5){ float g=smoothstep(.25,.75,fract(vP.y*.21+vP.x*.13)); o=mix(mix(vec3(.10,.15,.19),vec3(.34,.44,.47),g+(h-.5)*.5),vC*(1.05+(h-.5)*.4),night); }
    if(rim<.16) o=vec3(.02,.02,.025);
    gl_FragColor=vec4(mist(o,vD),1.);
    #include <colorspace_fragment>
  }` });
export const paint = mkPaint(false), paintCity = mkPaint(true);

const mkInk = city => new T.ShaderMaterial({ defines: city ? { CITY: 1 } : {},
  uniforms: shared({}), side: T.BackSide,
  vertexShader: swayGL + `attribute vec3 rim; attribute vec2 kind; varying float vD; varying vec3 vP;
  void main(){ float w=kind.x*(.04+.011*sin(position.x*23.+position.y*31.+position.z*19.)); vec4 g=modelMatrix*vec4(sway(position,kind.y),1.); vP=g.xyz; vec4 m=viewMatrix*g;
    w*=clamp(-m.z/11.,.55,3.2); if(kind.x<.01) m.z=1e5; else m.xyz+=normalize(normalMatrix*rim)*w; vD=-m.z; gl_Position=projectionMatrix*m; }`,
  fragmentShader: common + `varying float vD; varying vec3 vP; void main(){
    #ifdef CITY
    if(hole(vP,.5)<0.) discard;
    #endif
    float a=pow(max(0.,1.-length(fire-vP)/9.),2.)*power*night;
    gl_FragColor=vec4(mist(mix(vec3(.018,.02,.026),vec3(.004,.006,.014),night)+vec3(.05,.022,.008)*a,vD),1.);
    #include <colorspace_fragment>
  }` });
export const ink = mkInk(false), inkCity = mkInk(true);

/** Bóng là chính khối đó ép xuống đất; ban ngày theo nắng, ban đêm tỏa ra từ lửa. */
const shadowAt = (n, city) => new T.ShaderMaterial({
  uniforms: shared({}), transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2,
  stencilWrite: true, stencilRef: 1, stencilFunc: T.NotEqualStencilFunc, stencilZPass: T.ReplaceStencilOp,
  vertexShader: swayGL + landGLSL + `attribute vec2 kind; uniform vec3 fire; varying vec3 vP; varying float vD; void main(){ vec3 p=(modelMatrix*vec4(sway(position,kind.y),1.)).xyz; float y=max(p.y-land(p.xz),0.);
    ${n ? 'vec2 d=p.xz-fire.xz; p.xz+=normalize(d+1e-4)*y*.95;' : 'p.xz+=vec2(.56,-.62)*'+(city?'min(y,7.)':'y')+'*.8;'} p.y=land(p.xz)+.05; vP=p; vec4 m=viewMatrix*vec4(p,1.); vD=-m.z; gl_Position=projectionMatrix*m; }`,
  fragmentShader: `uniform sampler2D hatch; uniform float night,power,far; uniform vec3 fire; varying vec3 vP; varying float vD; void main(){
    float h=texture2D(hatch,vP.xz*.5).r; float a=${n ? 'night*min(1.,power)*max(0.,1.-length(vP-fire)/10.)' : '(1.-night)'}*.36*(1.-smoothstep(.5,.95,h))*(1.-smoothstep(far,far*1.35+8.,vD));
    if(a<.01) discard; gl_FragColor=vec4(.03,.03,.045,a);
    #include <colorspace_fragment>
  }` });
const dayShade = shadowAt(false), nightShade = shadowAt(true), dayCity = shadowAt(false, true), nightCity = shadowAt(true, true);

export const flameMat = new T.ShaderMaterial({
  uniforms: shared({}), side: T.DoubleSide,
  vertexShader: `attribute vec3 color; uniform float time,power; varying vec3 vN,vV,vL; varying float vD;
  void main(){ vec3 p=position; float k=max(0.,p.y); float s=color.r*9.; p.x+=sin(time*6.+k*3.4+s)*.09*k*k*.55; p.z+=cos(time*5.+k*3.+s*2.)*.07*k*k*.5; p.y*=1.+.09*sin(time*8.+s);
    p*=mix(.55,1.,clamp(power,0.,1.)); vL=p; vN=normalMatrix*normal; vec4 m=modelViewMatrix*vec4(p,1.); vV=-m.xyz; vD=-m.z; gl_Position=projectionMatrix*m; }`,
  fragmentShader: `uniform sampler2D hatch; varying vec3 vN,vV,vL; varying float vD; void main(){
    float f=abs(dot(normalize(vN),normalize(vV))), h=texture2D(hatch,vL.xy*.8+vL.zy*.3).r; float e=f+(h-.5)*.16-vL.y*.16;
    vec3 c=e>.74?vec3(1.,.88,.10):e>.36?vec3(1.,.50,.05):vec3(.93,.16,.015);
    gl_FragColor=vec4(c*(1.+(h-.5)*.35),1.);
    #include <colorspace_fragment>
  }` });

/** Gom nhiều khối nhỏ thành một lưới. */
export class Clay {
  constructor() { this.list = []; }
  add(g, color, { at = [0, 0, 0], rot = [0, 0, 0], size = 1, line = 1, kind = 0, tint = null } = {}) {
    const s = Array.isArray(size) ? size : [size, size, size];
    g = g.clone().applyMatrix4(new T.Matrix4().compose(new T.Vector3(...at), new T.Quaternion().setFromEuler(new T.Euler(...rot)), new T.Vector3(...s)));
    this.list.push([g, new T.Color(color), line, kind, tint]); return this;
  }
  geometry() {
    const P = [], N = [], R = [], C = [], K = [], I = []; let o = 0;
    for (const [g, c0, line, kind, tint] of this.list) {
      const p = g.attributes.position, n = g.attributes.normal, sum = new Map(), key = i => `${p.getX(i).toFixed(3)},${p.getY(i).toFixed(3)},${p.getZ(i).toFixed(3)}`;
      for (let i = 0; i < p.count; i++) { const k = key(i), v = sum.get(k) || [0, 0, 0]; v[0] += n.getX(i); v[1] += n.getY(i); v[2] += n.getZ(i); sum.set(k, v); }
      for (let i = 0; i < p.count; i++) {
        const own = g.attributes.rim, v = own ? [own.getX(i), own.getY(i), own.getZ(i)] : sum.get(key(i)), l = Math.hypot(...v) || 1, c = tint ? tint(p.getX(i), p.getY(i), p.getZ(i)) : c0;
        P.push(p.getX(i), p.getY(i), p.getZ(i)); N.push(n.getX(i), n.getY(i), n.getZ(i)); R.push(v[0] / l, v[1] / l, v[2] / l); C.push(c.r, c.g, c.b); K.push(line, kind);
      }
      if (g.index) for (const i of g.index.array) I.push(i + o); else for (let i = 0; i < p.count; i++) I.push(i + o);
      o += p.count;
    }
    const G = new T.BufferGeometry(); const a = (k, v, n) => G.setAttribute(k, new T.Float32BufferAttribute(v, n));
    a('position', P, 3); a('normal', N, 3); a('rim', R, 3); a('color', C, 3); a('kind', K, 2); G.setIndex(I); return G;
  }
  /** Lưới tô màu, viền và hai lớp bóng. */
  node(shadow = true) { return dress(this.geometry(), shadow); }
}
/** Một khối phố đã gộp: tô màu, viền, bóng. */
export function dressCity(g) {
  const n = new T.Group(); n.add(new T.Mesh(g, paintCity), new T.Mesh(g, inkCity));
  for (const m of [dayCity, nightCity]) { const s = new T.Mesh(g, m); s.renderOrder = 1; s.userData.shade = m === dayCity ? 0 : 1; n.add(s); }
  return n;
}
export const groundGLSL = common;
export function dress(g, shadow = true) {
  const n = new T.Group(); n.add(new T.Mesh(g, paint), new T.Mesh(g, ink));
  if (shadow) for (const m of [dayShade, nightShade]) { const s = new T.Mesh(g, m); s.renderOrder = 1; s.frustumCulled = false; s.userData.shade = m === dayShade ? 0 : 1; n.add(s); }
  return n;
}

// Khối cơ bản; detail.k < 1 thì ít mặt hơn, dùng cho nhân vật đứng xa và đồ vật
export const detail = { k: 1 }; const dk = (n, lo) => Math.max(lo, Math.round(n * detail.k));
export const ball = (w = 20, h = 14) => new T.SphereGeometry(1, dk(w, 7), dk(h, 5));
export const pill = (r, l) => new T.CapsuleGeometry(r, l, dk(5, 2), dk(14, 7));
export const tube = (r1, r2, h, n = 16) => new T.CylinderGeometry(r1, r2, h, n > 8 ? dk(n, 8) : n);
export const ring = (r, t, arc = 7) => new T.TorusGeometry(r, t, dk(8, 4), dk(28, 12), Math.min(arc, Math.PI * 2));
export function box(w, h, d, r = .05) {
  const s = new T.Shape(), x = w / 2 - r, y = h / 2 - r;
  s.absarc(x, y, r, 0, Math.PI / 2); s.absarc(-x, y, r, Math.PI / 2, Math.PI); s.absarc(-x, -y, r, Math.PI, Math.PI * 1.5); s.absarc(x, -y, r, Math.PI * 1.5, Math.PI * 2);
  const b = Math.min(r, d / 3), g = new T.ExtrudeGeometry(s, { depth: d - 2 * b, bevelEnabled: true, bevelSize: b * .5, bevelThickness: b, bevelSegments: detail.k < 1 ? 1 : 2, curveSegments: dk(4, 1) }); g.translate(0, 0, -d / 2 + b); return g;
}
/** Vải rách: ống loe, mép dưới răng cưa. */
export function torn(r1, r2, h, teeth, deep, seed = 1, rows = 4) {
  const n = teeth * 4, m = rows, g = new T.CylinderGeometry(r1, r2, h, n, m, true), p = g.attributes.position;
  for (let i = 0; i <= n; i++) { const j = m * (n + 1) + i, k = i % 4, big = .55 + .45 * Math.abs(Math.sin((Math.floor(i / 4) % teeth) * 2.3 + seed)); p.setY(j, p.getY(j) + (k === 0 ? deep : k === 2 ? 0 : deep * .5) * big - deep * .5); }
  g.computeVertexNormals(); const N = g.attributes.normal;
  for (let j = 0; j <= m; j++) { const a = j * (n + 1), b = a + n; for (const f of ['X', 'Y', 'Z']) { const v = (N['get' + f](a) + N['get' + f](b)) / 2; N['set' + f](a, v); N['set' + f](b, v); } }
  return g;
}
/** Lọn tóc: chóp cong, gốc ở `at`, hướng `dir`, uốn về `bend`. */
export function lock(at, dir, len, r, bend = [0, 0, 0]) {
  const g = new T.ConeGeometry(r, len, 9, 5); g.translate(0, len / 2, 0);
  g.applyQuaternion(new T.Quaternion().setFromUnitVectors(new T.Vector3(0, 1, 0), new T.Vector3(...dir).normalize()));
  const p = g.attributes.position, d = new T.Vector3(...dir).normalize();
  for (let i = 0; i < p.count; i++) { const v = new T.Vector3().fromBufferAttribute(p, i), k = Math.max(0, v.dot(d)) / len, e = k * k * len; p.setXYZ(i, v.x + bend[0] * e + at[0], v.y + bend[1] * e + at[1], v.z + bend[2] * e + at[2]); }
  g.computeVertexNormals(); return g;
}
export const wire = (pts, r) => new T.TubeGeometry(new T.CatmullRomCurve3(pts.map(p => new T.Vector3(...p))), 10, r, 6);

/** Tấm vải hai mặt có viền: f(u,v) cho điểm, u ngang 0..1, v từ trên xuống 0..1. */
export function cloth(nu, nv, f, thick = .025) {
  const P = [], N = [], R = [], I = [], V = (u, v) => new T.Vector3(...f(u, v)), e = 1e-3, row = nu + 1, half = row * (nv + 1);
  for (const side of [1, -1]) for (let j = 0; j <= nv; j++) for (let i = 0; i <= nu; i++) {
    const u = i / nu, v = j / nv, p = V(u, v), a = V(Math.min(1, u + e), v).sub(V(Math.max(0, u - e), v)).normalize(), b = V(u, Math.min(1, v + e)).sub(V(u, Math.max(0, v - e))).normalize(), n = b.clone().cross(a).normalize().multiplyScalar(side);
    const r = n.clone().multiplyScalar(.5); if (i === 0) r.sub(a.clone().multiplyScalar(1.2)); if (i === nu) r.add(a.clone().multiplyScalar(1.2)); if (j === 0) r.sub(b.clone().multiplyScalar(.8)); if (j === nv) r.add(b.clone().multiplyScalar(1.2));
    p.addScaledVector(n, thick / 2); P.push(...p); N.push(...n); R.push(...r);
  }
  for (const s of [0, 1]) for (let j = 0; j < nv; j++) for (let i = 0; i < nu; i++) { const a = s * half + j * row + i, b = a + 1, c = a + row, d = c + 1; I.push(...(s ? [a, b, c, b, d, c] : [a, c, b, b, c, d])); }
  const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(P, 3)); g.setAttribute('normal', new T.Float32BufferAttribute(N, 3)); g.setAttribute('rim', new T.Float32BufferAttribute(R, 3)); g.setIndex(I); return g;
}
/** Miếng phẳng từ các điểm. */
export function plate(pts, d = .02, bevel = 0) { const s = new T.Shape(pts.map(p => new T.Vector2(...p))); return new T.ExtrudeGeometry(s, { depth: d, bevelEnabled: bevel > 0, bevelSize: bevel, bevelThickness: bevel, bevelSegments: 2, curveSegments: 6 }); }
