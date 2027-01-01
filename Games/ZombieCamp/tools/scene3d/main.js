import * as T from 'three';
import { U, dressCity, dress, flameMat, groundGLSL } from './ink.js';
import { minh, campfire } from './cast.js';
import { Actor, heroPose, solid } from './actors.js';
import { Brick } from './brick.js';
import { make, templates, ITEMS, SIGNS } from './scene.js';
import { land, road, landGLSL, X, Z0, Z1 } from './land.js';
import { Nav } from './nav.js';
import { clear } from './eye.js';

const calm = matchMedia('(prefers-reduced-motion:reduce)').matches, $ = i => document.getElementById(i), { sin, cos, abs, max, min, hypot, PI } = Math, clamp = (v, a, b) => max(a, min(b, v)), manual = location.hash === '#still';
const canvas = $('stage'), R = new T.WebGLRenderer({ canvas, antialias: true, stencil: true, powerPreference: 'high-performance', preserveDrawingBuffer: manual });
let sharp = min(devicePixelRatio, 2); R.setPixelRatio(sharp);
const scene = new T.Scene(), cam = new T.PerspectiveCamera(36, 1, 1, 400), bg = new T.Color(); scene.background = bg; scene.add(solid);
await Promise.race([document.fonts.load("700 76px 'Baloo 2'", 'PHỞ NÚI'), new Promise(r => setTimeout(r, 2500))]).catch(() => {});
const t0 = performance.now(), TPL = templates(), town = make();

// ---- Cảnh: chia ô 23 x 25 để chỉ vẽ phần nhìn thấy
const cells = new Map(), cell = (x, z) => { const k = `${Math.floor(x / 23)},${Math.floor(z / 25)}`; if (!cells.has(k)) cells.set(k, new Brick()); return cells.get(k); };
for (const b of town.boxes) cell(b.x, b.z).box(b.w, b.h, b.d, b.col, b.x, b.y - b.h / 2, b.z, b);
for (const p of town.props) cell(p.x, p.z).put(TPL[p.n], p.x, p.y, p.z, p.ry, p.s, p.tint);
const city = new T.Group(); for (const b of cells.values()) city.add(dressCity(b.geometry())); scene.add(city);
const atlas = (() => { const c = Object.assign(document.createElement('canvas'), { width: 1024, height: 1024 }), g = c.getContext('2d'); g.textAlign = 'center'; g.textBaseline = 'middle'; SIGNS.forEach(([s, a, f], i) => { const x = i % 2 * 512, y = (i >> 1) * 128; g.fillStyle = a; g.fillRect(x, y, 512, 128); g.strokeStyle = f; g.lineWidth = 5; g.strokeRect(x + 12, y + 12, 488, 104); g.fillStyle = f; g.font = "700 76px 'Baloo 2', system-ui, sans-serif"; g.fillText(s, x + 256, y + 70, 460); }); const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8; return t; })();
{ const P = [], N = [], UV = [], I = []; for (const [x, y, z, w, h, a, i] of town.signs) { const o = P.length / 3, c = cos(a), s = sin(a); for (const [p, q] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) { P.push(x + c * p * w / 2, y + q * h / 2, z - s * p * w / 2); N.push(s, 0, c); UV.push(i % 2 * .5 + (p + 1) * .25, 1 - ((i >> 1) + 1) * .125 + (q + 1) * .0625); } I.push(o, o + 1, o + 2, o, o + 2, o + 3); }
  const G = new T.BufferGeometry(); G.setAttribute('position', new T.Float32BufferAttribute(P, 3)); G.setAttribute('normal', new T.Float32BufferAttribute(N, 3)); G.setAttribute('uv', new T.Float32BufferAttribute(UV, 2)); G.setIndex(I);
  scene.add(new T.Mesh(G, new T.ShaderMaterial({ uniforms: { ...U, map: { value: atlas } }, vertexShader: `varying vec2 vT; varying vec3 vP,vN; varying float vD; void main(){ vT=uv; vP=position; vN=normal; vec4 m=viewMatrix*vec4(position,1.); vD=-m.z; gl_Position=projectionMatrix*m; }`,
    fragmentShader: groundGLSL + `uniform sampler2D map; varying vec2 vT; varying vec3 vP,vN; varying float vD; void main(){ float h=texture2D(hatch,vP.xy*.8+vP.zy*.8).r; if(hole(vP,h)<0.) discard; vec3 c=texture2D(map,vT).rgb*(1.+(h-.5)*.3); gl_FragColor=vec4(mist(lit(c,vN,vP,h)+c*night*.12,vD),1.);
    #include <colorspace_fragment>
    }` }))); }

// ---- Mặt đất theo dốc
const gg = new T.PlaneGeometry(200, 200, 160, 160).rotateX(-PI / 2); { const p = gg.attributes.position; for (let i = 0; i < p.count; i++) p.setY(i, land(p.getX(i), p.getZ(i))); }
scene.add(new T.Mesh(gg, new T.ShaderMaterial({ uniforms: { ...U }, vertexShader: `varying vec3 vP; varying float vD; void main(){ vP=position; vec4 m=viewMatrix*vec4(position,1.); vD=-m.z; gl_Position=projectionMatrix*m; }`,
  fragmentShader: groundGLSL + landGLSL + `varying vec3 vP; varying float vD;
  float ln(float d,float w){ float a=fwidth(d)*.9; return 1.-smoothstep(w-a,w+a,abs(d)); }
  void main(){ vec2 p=vP.xz; float h=texture2D(hatch,p*.3).r, h2=texture2D(hatch,p*.07+.3).r, k=h-.5, e=.14*sin(p.y*1.3)+.07*sin(p.y*3.7+1.);
    float u=p.x-roadX(p.y), st=abs(u)-3.5+e; vec2 yc=(p-vec2(roadX(-1.)-1.5,-.6))/10.; float yd=(length(yc)-1.)*10.+e*2.; float ln0=max(abs(p.y-1.)-2.1+e*1.6+.25*sin(p.x*.6),-u);
    vec3 grass=mix(vec3(.30,.42,.13),vec3(.42,.50,.19),h2)*(1.+k*.6);
    vec3 stone=vec3(.52,.49,.43)*(1.+k*.3+(h2-.5)*.2); vec2 b=vec2(p.x,p.y*.9+.45*mod(floor(p.x/1.1),2.))/1.1; float j=max(ln(fract(b.x)-.5,.02),ln(fract(b.y)-.5,.02)); stone*=1.-.28*j*step(.34,h); stone=mix(stone,grass,.55*smoothstep(.56,.66,h2+.12*j));
    vec3 dirt=vec3(.62,.44,.24)*(1.+k*.4+(h2-.5)*.25);
    float d=min(st,yd); vec3 c=mix(grass,dirt,smoothstep(.06,-.06,ln0)); c=mix(c,mix(stone,dirt,.35*smoothstep(1.,-1.,yd)*smoothstep(-.5,.5,st)),smoothstep(.05,-.05,d));
    c=mix(c,vec3(.05,.045,.04),max(.9*ln(d+k*.05,.045),.7*ln(ln0+k*.06,.035)*smoothstep(-.1,.1,d)));
    vec3 f=fire-vP; float q=length(f), a=pow(max(0.,1.-q/12.),1.7)*power;
    vec3 n=c*vec3(.24,.30,.52)+c*vec3(1.3,.8,.4)*a*(.75+.4*step(.5,h))+c*glowAt(vec3(0.,1.,0.),vP,k);
    gl_FragColor=vec4(mist(mix(c*1.08,n,night),vD),1.);
    #include <colorspace_fragment>
  }` })));

// ---- Lửa, quầng đèn, sương, đồ kỷ niệm
const dot = (a, b, c) => { const e = Object.assign(document.createElement('canvas'), { width: 128, height: 128 }), g = e.getContext('2d'), k = g.createRadialGradient(64, 64, 0, 64, 64, 64); k.addColorStop(0, a); k.addColorStop(.4, b); k.addColorStop(1, c); g.fillStyle = k; g.fillRect(0, 0, 128, 128); return new T.CanvasTexture(e); };
const warm = dot('rgba(255,190,90,.8)', 'rgba(220,100,30,.25)', 'rgba(120,30,0,0)'), pale = dot('rgba(255,255,255,.55)', 'rgba(255,255,255,.25)', 'rgba(255,255,255,0)');
const fy = land(...town.fire), flame = new T.Mesh(campfire().flame.geometry, flameMat); flame.position.set(town.fire[0], fy, town.fire[1]); scene.add(flame);
const glows = [[town.fire[0], fy + 1.4, town.fire[1], 6], ...town.lamps.map(l => [l[0], l[1] + .2, l[2], 2.6])].map(([x, y, z, s]) => { const g = new T.Sprite(new T.SpriteMaterial({ map: warm, blending: T.AdditiveBlending, depthWrite: false, transparent: true })); g.position.set(x, y, z); g.userData.s = s; scene.add(g); return g; });
const fog = Array.from({ length: 16 }, (_, i) => { const g = new T.Sprite(new T.SpriteMaterial({ map: pale, depthWrite: false, transparent: true, opacity: .3 })); g.scale.set(30, 7, 1); g.userData.at = [(i % 4 - 1.5) * 24, -44 + i * 6]; scene.add(g); return g; });
const items = town.spots.map(([x, z], i) => { const m = dress(TPL[ITEMS[i]]); m.scale.setScalar(1.35); m.position.set(x, land(x, z), z); const g = new T.Sprite(new T.SpriteMaterial({ map: warm, blending: T.AdditiveBlending, depthWrite: false, transparent: true, opacity: .8 })); g.scale.setScalar(2.2); g.position.y = .4; m.add(g); scene.add(m); return m; });
const WORDS = ['Nhúm lá thông', 'Bó gỗ khô', 'Gói hạt giống', 'Tấm ảnh cũ', 'Bưu thiếp', 'Lon thiếc sạch'];

const nav = new Nav([...town.solids, ...town.tall.map(t => t.slice(0, 5))], 54, .42, (x, z) => z > -49 && z < 42 && (abs(x - road(z)) < 15 || (x > road(0) && abs(z - 1) < 4 && x < road(0) + 27)));
const hero = new Actor(minh()); hero.stride = 3.4;
const HOME = { yaw: .1, pitch: .46, dist: 27 }, AIR = { yaw: .6, pitch: .62, dist: 118 }, day = new T.Color('#d3dccb'), dusk = new T.Color('#1b2540'), view = { ...HOME, x: 0, y: 1.2, z: 0 }, goal = { ...view };
let got = 0, target = null, air = false, auto = false, night = 0, nightGoal = 0; const keys = new Set(), press = (id, on) => $(id).setAttribute('aria-pressed', !!on);
const tell = s => { $('score').textContent = s || (got === 6 ? 'Đủ sáu món. Phố yên rồi, cứ đi dạo thôi' : `Kỷ niệm ${got}/6`); };
function begin() { [hero.x, hero.z] = nav.snap(...town.start); hero.yaw = .3; hero.act = ''; got = 0; target = null; items.forEach(m => m.visible = true); nav.flood(nav.hero, hero.x, hero.z); tell(); }
const mark = new T.Mesh(new T.RingGeometry(.3, .42, 24).rotateX(-PI / 2), new T.MeshBasicMaterial({ color: '#f28a1d', transparent: true, depthWrite: false })); mark.visible = false; mark.renderOrder = 2; scene.add(mark);
function goTo(x, z) { const p = nav.snap(x, z); nav.flood(nav.hero, hero.x, hero.z); if (nav.hero[nav.id(...p)] < 0) return false; nav.flood(nav.goal, ...p); target = p; mark.position.set(p[0], land(...p) + .12, p[1]); mark.visible = true; return true; }
const ray = new T.Raycaster(), fingers = new Map(); let moved = 0, span = 0;
function tap(e) { const r = canvas.getBoundingClientRect(); ray.setFromCamera(new T.Vector2((e.clientX - r.left) / r.width * 2 - 1, 1 - (e.clientY - r.top) / r.height * 2), cam); setAuto(false); const o = ray.ray.origin, d = ray.ray.direction; for (let t = 2; t < 320; t += .25) { const x = o.x + d.x * t, z = o.z + d.z * t; if (o.y + d.y * t < land(x, z)) { if (air) setAir(false); goTo(x, z); return; } } }
canvas.addEventListener('pointerdown', e => { canvas.setPointerCapture(e.pointerId); fingers.set(e.pointerId, [e.clientX, e.clientY]); moved = fingers.size === 1 ? 0 : 99; span = 0; });
canvas.addEventListener('pointermove', e => { const f = fingers.get(e.pointerId); if (!f) return; const dx = e.clientX - f[0], dy = e.clientY - f[1]; f[0] = e.clientX; f[1] = e.clientY; moved += abs(dx) + abs(dy); if (fingers.size === 1) { if (moved > 8) { goal.yaw -= dx * .008; goal.pitch = clamp(goal.pitch + dy * .005, .22, 1.2); } } else { const [a, b] = [...fingers.values()], s = hypot(a[0] - b[0], a[1] - b[1]); if (span) zoom(span / s); span = s; } });
const up = e => { if (fingers.delete(e.pointerId) && e.type === 'pointerup' && moved <= 8) tap(e); span = 0; }; canvas.addEventListener('pointerup', up); canvas.addEventListener('pointercancel', up);
const zoom = k => { goal.dist = air ? clamp(goal.dist * k, 50, 160) : clamp(goal.dist * k, 9, 40); }; canvas.addEventListener('wheel', e => { e.preventDefault(); zoom(Math.exp(e.deltaY * .001)); }, { passive: false });
addEventListener('keydown', e => { const k = e.key.toLowerCase(); if (/^(arrow|[wasd]$)/.test(k)) { keys.add(k); setAuto(false); e.preventDefault(); } }); addEventListener('keyup', e => keys.delete(e.key.toLowerCase())); addEventListener('blur', () => keys.clear());
function setAir(v) { air = v; press('air', v); Object.assign(goal, v ? AIR : HOME); } function setAuto(v) { auto = v; press('auto', v); if (v) { target = null; if (air) setAir(false); } }
$('night').onclick = () => { nightGoal = nightGoal ? 0 : 1; press('night', nightGoal); }; $('air').onclick = () => setAir(!air); $('auto').onclick = () => setAuto(!auto); $('again').onclick = begin;

function live(dt, t) { hero.t += dt; let g = 0;
  if (auto && !target) { nav.flood(nav.hero, hero.x, hero.z); const l = items.filter(m => m.visible).sort((a, b) => nav.hero[nav.id(a.position.x, a.position.z)] - nav.hero[nav.id(b.position.x, b.position.z)])[0]; if (l) goTo(l.position.x, l.position.z); else goTo((Math.random() - .5) * 20, -45 + Math.random() * 85); }
  const kx = (keys.has('d') || keys.has('arrowright')) - (keys.has('a') || keys.has('arrowleft')), kz = (keys.has('s') || keys.has('arrowdown')) - (keys.has('w') || keys.has('arrowup')), v = 4.6;
  if (hero.act === 'joy') { } else if (kx || kz) { const l = hypot(kx, kz), c = cos(view.yaw), s = sin(view.yaw), dx = (kx * c + kz * s) / l, dz = (-kx * s + kz * c) / l; hero.face(hero.x + dx, hero.z + dz, dt, 12); nav.slide(hero, dx * v * dt, dz * v * dt); hero.phase += v * dt * 2.1; g = 1; target = null; mark.visible = false; }
  else if (target) { const p = nav.next(nav.goal, hero.x, hero.z, ...target); if (!p || hypot(target[0] - hero.x, target[1] - hero.z) < .15) { target = null; mark.visible = false; } else { const x = hero.x, z = hero.z; hero.walk(p[0], p[1], v, dt); const dx = hero.x - x, dz = hero.z - z; hero.x = x; hero.z = z; if (nav.free(x, z)) nav.slide(hero, dx, dz); else { hero.x += dx; hero.z += dz; } g = 1; } }
  hero.go += (g - hero.go) * min(1, dt * 12); heroPose(hero, dt, t); hero.y0 = (hero.y0 ?? 0) + (land(hero.x, hero.z) - (hero.y0 ?? 0)) * min(1, dt * 14); hero.root.position.y = hero.y0;
  items.forEach((m, i) => { if (!m.visible) return; m.rotation.y = t * 1.2; m.position.y = land(m.position.x, m.position.z) + .25 + (calm ? 0 : sin(t * 2.4 + i) * .1); if (hypot(m.position.x - hero.x, m.position.z - hero.z) < 1.3) { m.visible = false; got++; tell(`${WORDS[i]} (${got}/6)`); setTimeout(tell, 2600); hero.play('joy'); target = null; mark.visible = false; } }); }
function frame(dt, t) { night += clamp(nightGoal - night, -dt * .8, dt * .8); const n = night * night * (3 - 2 * night), fl = calm ? 1 : 1 + .07 * sin(t * 9) + .05 * sin(t * 23 + 1); live(dt, t);
  U.night.value = n; U.power.value = fl; U.time.value = calm ? 0 : t; bg.lerpColors(day, dusk, n); U.sky.value.copy(bg); U.fire.value.set(town.fire[0], fy + 1.5, town.fire[1]); U.who.value.set(hero.x, hero.y0 + 1.5, hero.z);
  const lit = town.lamps.map(l => [hypot(l[0] - hero.x, l[2] - hero.z), l]).sort((a, b) => a[0] - b[0]); U.lamps.value.forEach((l, i) => { const f = lit[i]; l.set(f[1][0], f[1][1], f[1][2], .8); });
  for (const g of glows) { const s = g.userData.s * (.55 + .6 * n) * fl; g.scale.set(s, s, 1); g.material.opacity = .15 + .6 * n; } fog.forEach((g, i) => { const [x, z] = g.userData.at, a = x + (calm ? 0 : sin(t * .05 + i) * 8); g.position.set(a, land(a, z) + 2.2, z); g.material.opacity = air ? 0 : .2 - .1 * n; g.material.color.copy(bg); });
  if (air && !calm && !fingers.size) goal.yaw += dt * .05; Object.assign(goal, air ? { x: 0, y: 2, z: -2 } : { x: hero.x, y: hero.y0 + 1.6, z: hero.z }); const k = 1 - Math.exp(-dt * 5); const safe = air ? goal : clear(town.tall, goal, goal); for (const i in goal) view[i] += ((safe[i] ?? goal[i]) - view[i]) * k;
  const tall = cam.aspect < .8 ? 1 + (.8 - cam.aspect) * (air ? 1.4 : .5) : 1, D = view.dist * tall; U.far.value = view.dist > 45 ? D + 60 : D + 26; U.cut.value = 0;
  cam.near = max(1, D * .08); cam.updateProjectionMatrix(); const px = view.x + sin(view.yaw) * cos(view.pitch) * D, pz = view.z + cos(view.yaw) * cos(view.pitch) * D; cam.position.set(px, max(view.y + sin(view.pitch) * D, land(px, pz) + 2), pz); cam.lookAt(view.x, view.y, view.z);
  for (const c of city.children) { const s = c.children[0].geometry.boundingSphere; c.visible = cam.position.distanceTo(s.center) - s.radius < U.far.value * 1.35 + 8; }
  scene.traverse(o => { if (o.userData.shade !== undefined) o.visible = o.userData.shade ? n > .03 && view.dist < 60 : n < .97; }); R.render(scene, cam); }
function size() { const w = innerWidth, h = innerHeight; R.setSize(w, h, false); cam.aspect = w / h; cam.updateProjectionMatrix(); } addEventListener('resize', size); size(); begin(); Object.assign(view, { x: hero.x, z: hero.z, y: land(hero.x, hero.z) }); $('wait').hidden = true;
let last = 0, clock = 0, count = 0, since = 0, slow = 0;
function loop(now) { requestAnimationFrame(loop); const dt = min(.05, (now - last) / 1000 || 0); last = now; clock += dt; frame(dt, clock); count++; if (now - since > 1000) { const f = Math.round(count * 1000 / (now - since)); $('fps').textContent = `${f} hình/giây, ${Math.round(R.info.render.triangles / 1000)} nghìn tam giác`; count = 0; since = now; slow = f < 40 ? slow + 1 : 0; if (slow > 3 && sharp > 1) { sharp = max(1, sharp - .4); R.setPixelRatio(sharp); size(); slow = 0; } } }
if (!manual) requestAnimationFrame(loop);
window.demo = { clear, frame, live, hero, items, town, TPL, view, goal, U, R, nav, goTo, setAir, setAuto, begin, get ms() { return 0; }, get got() { return got; }, set: o => { if ('night' in o) night = nightGoal = o.night; if ('air' in o) setAir(o.air); if (o.at) { [hero.x, hero.z] = nav.snap(...o.at); hero.y0 = land(hero.x, hero.z); } Object.assign(goal, o.view, air ? {} : { x: hero.x, y: land(hero.x, hero.z) + 1.6, z: hero.z }); Object.assign(view, goal); } };

/** Gói cảnh thành tệp cho app iOS (đọc ở TownLogic.swift). */
window.bake = () => { const names = Object.keys(TPL), parts = [], i32 = (...a) => parts.push(new Uint8Array(new Int32Array(a).buffer)), f32 = (...a) => parts.push(new Uint8Array(new Float32Array(a).buffer)), col = new T.Color(), hex = c => { const n = parseInt(c.slice(1).length === 3 ? [...c.slice(1)].map(x => x + x).join('') : c.slice(1), 16); return [n >> 16 & 255, n >> 8 & 255, n & 255]; };
  i32(0x49554e50, names.length);
  for (const n of names) { const g = TPL[n], a = g.attributes, c = a.position.count, id = new Uint8Array(16); [...n].forEach((x, i) => id[i] = x.charCodeAt(0)); parts.push(id); i32(c, g.index.count); const b = new ArrayBuffer(c * 44), v = new DataView(b); for (let i = 0; i < c; i++) { const o = i * 44; for (const [k, at] of [['position', 0], ['normal', 12], ['rim', 24]]) { v.setFloat32(o + at, a[k].getX(i), true); v.setFloat32(o + at + 4, a[k].getY(i), true); v.setFloat32(o + at + 8, a[k].getZ(i), true); } col.setRGB(a.color.getX(i), a.color.getY(i), a.color.getZ(i)).convertLinearToSRGB(); [col.r, col.g, col.b, 1].forEach((x, j) => v.setUint8(o + 36 + j, Math.round(x * 255))); v.setUint8(o + 40, Math.round(a.kind.getX(i) * 200)); v.setUint8(o + 41, a.kind.getY(i)); } parts.push(new Uint8Array(b), new Uint8Array(new Uint32Array(g.index.array).buffer)); }
  i32(town.boxes.length); const q = new T.Quaternion(), e = new T.Euler(); for (const b of town.boxes) { q.setFromEuler(e.set(b.rx, b.ry, b.rz, 'YXZ')); f32(b.w, b.h, b.d, b.x, b.y, b.z, q.x, q.y, q.z, q.w); parts.push(new Uint8Array([...hex(b.col), 255, Math.round(b.line * 200), b.kind, 0, 0])); }
  i32(town.props.length); for (const p of town.props) { const c = hex(p.tint); f32(names.indexOf(p.n), p.x, p.y, p.z, p.ry, ...p.s, ...c.map(x => x / 255)); }
  i32(town.signs.length); for (const s of town.signs) f32(...s); i32(town.solids.length); for (const s of town.solids) f32(...s); i32(town.tall.length); for (const s of town.tall) f32(...s); i32(town.lamps.length); for (const s of town.lamps) f32(...s); i32(town.spots.length); for (const s of town.spots) f32(...s); f32(...town.fire, ...town.start);
  let n = 0; for (const p of parts) n += p.length; const u = new Uint8Array(n); n = 0; for (const p of parts) { u.set(p, n); n += p.length; } let s = ''; for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode(...u.subarray(i, i + 32768)); return btoa(s); };
