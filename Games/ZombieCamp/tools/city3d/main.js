import * as T from 'three';
import { U, detail, dressCity, flameMat, groundGLSL } from './ink.js';
import { minh, lude, gatekeeper, campfire } from './cast.js';
import { Actor, heroPose, ludePose, solid } from './actors.js';
import { build, makeSignTexture, TPL, HALF, PITCH } from './city.js';
import { dress } from './ink.js';
import { Nav } from './nav.js';

const calm = matchMedia('(prefers-reduced-motion:reduce)').matches, $ = i => document.getElementById(i), { sin, cos, abs, max, min, hypot, PI } = Math, clamp = (v, a, b) => max(a, min(b, v)), manual = location.hash === '#still';
const canvas = $('stage'), R = new T.WebGLRenderer({ canvas, antialias: true, stencil: true, powerPreference: 'high-performance' });
let sharp = min(devicePixelRatio, 2); R.setPixelRatio(sharp);
const scene = new T.Scene(), cam = new T.PerspectiveCamera(36, 1, 1, 520), bg = new T.Color(); scene.background = bg; scene.add(solid);
await Promise.race([document.fonts.load("700 76px 'Baloo 2'", 'PHỞ ĐÊM'), new Promise(r => setTimeout(r, 2500))]).catch(() => {});

// ---- Ba thời kỳ
const ERAS = [
  { id: 'ngu', name: 'Phố Ngủ Quên', day: '#dfe3bd', dusk: '#141b31', road: '#b9b2a6', walk: '#e9cf98', yard: '#c4cf7e' },
  { id: 'reu', name: 'Phố rêu phủ', day: '#c6d3a8', dusk: '#10201f', road: '#9aa083', walk: '#b9c07a', yard: '#9fb85c' },
  { id: 'tuyet', name: 'Phố vành đai lạnh', day: '#dbe6ef', dusk: '#131c36', road: '#c3ccd6', walk: '#eef2f6', yard: '#e3eaf1' },
];
const gU = { road: { value: new T.Color() }, walk: { value: new T.Color() }, yard: { value: new T.Color() } };
const ground = new T.Mesh(new T.PlaneGeometry(HALF * 2 + 240, HALF * 2 + 240).rotateX(-PI / 2), new T.ShaderMaterial({
  uniforms: { ...U, ...gU }, vertexShader: `varying vec3 vP; varying float vD; void main(){ vP=position; vec4 m=viewMatrix*vec4(position,1.); vD=-m.z; gl_Position=projectionMatrix*m; }`,
  fragmentShader: groundGLSL + `uniform vec3 road,walk,yard; varying vec3 vP; varying float vD;
  float ln(float d,float w){ float a=fwidth(d)*.9; return 1.-smoothstep(w-a,w+a,abs(d)); }
  void main(){ vec2 p=vP.xz, q=abs(mod(p+${(PITCH / 2).toFixed(1)},${PITCH.toFixed(1)})-${(PITCH / 2).toFixed(1)}), v=mod(p+${(PITCH / 2).toFixed(1)},${PITCH.toFixed(1)})-${(PITCH / 2).toFixed(1)};
    float h=texture2D(hatch,p*.3).r, h2=texture2D(hatch,p*.07+.3).r, k=h-.5, e=.05*sin(p.x*3.1+p.y*2.3);
    float r=min(q.x,q.y)-3.6+e, big=min(q.x,q.y)-5.3+e; vec3 c=road*(1.+k*.3+(h2-.5)*.12);
    float cross_=step(3.8,max(q.x,q.y));
    float along=q.x<q.y?p.y:p.x, off=min(q.x,q.y); // vạch giữa đường và vạch qua đường
    c=mix(c,vec3(.93,.84,.62),.75*step(.36,h)*cross_*ln(off,.09)*step(.45,fract(along*.28)));
    float far2=max(q.x,q.y); c=mix(c,vec3(.95,.91,.80),.8*step(.38,h)*step(4.2,far2)*step(far2,6.)*step(off,3.2)*step(.5,fract(off*.85+.25)));
    float cr=sin(p.x*.34+1.7*sin(p.y*.23))+sin(p.y*.41+1.3*sin(p.x*.19+2.)); c*=1.-.45*ln(cr+k*.05,.014)*step(.5,sin(p.x*.13+p.y*.21)+.6);
    vec3 w=walk*(1.+k*.4); w*=1.-.28*max(ln(fract(p.x/1.3)-.5,.018),ln(fract(p.y/1.3)-.5,.018));
    vec3 y=yard*(1.+k*.6+(h2-.5)*.35);
    c=mix(c,w,smoothstep(-.02,.02,r)); c=mix(c,y,smoothstep(-.02,.02,big));
    c=mix(c,vec3(.05,.045,.04),max(ln(r+k*.03,.05),.6*ln(big+k*.05,.03)));
    float edge=max(abs(p.x),abs(p.y))-${(HALF - 1).toFixed(1)}; c=mix(c,yard*(.95+k*.5),smoothstep(0.,.5,edge));
    vec3 f=fire-vP; float d=length(f), a=pow(max(0.,1.-d/12.),1.7)*power;
    vec3 n=c*vec3(.24,.30,.52)+c*vec3(1.3,.8,.4)*a*(.75+.4*step(.5,h))+c*glowAt(vec3(0.,1.,0.),vP,k);
    gl_FragColor=vec4(mist(mix(c,n,night),vD),1.);
    #include <colorspace_fragment>
  }` }));
scene.add(ground);
const signMat = new T.ShaderMaterial({ uniforms: { ...U, map: { value: makeSignTexture() } },
  vertexShader: `varying vec2 vT; varying vec3 vP,vN; varying float vD; void main(){ vT=uv; vP=position; vN=normal; vec4 m=viewMatrix*vec4(position,1.); vD=-m.z; gl_Position=projectionMatrix*m; }`,
  fragmentShader: groundGLSL + `uniform sampler2D map; varying vec2 vT; varying vec3 vP,vN; varying float vD; void main(){ float h=texture2D(hatch,vP.xy*.8+vP.zy*.8).r; if(hole(vP,h)<0.) discard; vec3 c=texture2D(map,vT).rgb*(1.+(h-.5)*.3); gl_FragColor=vec4(mist(lit(c,vN,vP,h),vD),1.);
    #include <colorspace_fragment>
  }` });

// ---- Lửa phi, thùng đồ, quầng sáng
const glowTex = (() => { const c = Object.assign(document.createElement('canvas'), { width: 128, height: 128 }), g = c.getContext('2d'), k = g.createRadialGradient(64, 64, 0, 64, 64, 64); k.addColorStop(0, 'rgba(255,190,90,.8)'); k.addColorStop(.35, 'rgba(220,100,30,.3)'); k.addColorStop(1, 'rgba(120,30,0,0)'); g.fillStyle = k; g.fillRect(0, 0, 128, 128); return new T.CanvasTexture(c); })();
const flameGeo = campfire().flame.geometry, flames = Array.from({ length: 12 }, () => { const m = new T.Mesh(flameGeo, flameMat); m.scale.setScalar(.72); m.visible = false; const g = new T.Sprite(new T.SpriteMaterial({ map: glowTex, blending: T.AdditiveBlending, depthWrite: false, transparent: true })); scene.add(m, g); return { m, g }; });
const boxes = Array.from({ length: 6 }, () => { const m = dress(TPL.crate); m.visible = false; const a = new T.Mesh(new T.ConeGeometry(.34, .6, 4), new T.MeshBasicMaterial({ color: '#f28a1d' })); a.rotation.x = PI; a.position.y = 2.2; m.add(a); m.arrow = a; scene.add(m); return m; });

// ---- Diễn viên
const hero = new Actor(minh()); hero.stride = 3.4;
detail.k = .5; const zs = [0, 1, 0, 1, 0, 1, 2].map((v, i) => { const boss = v === 2, a = new Actor(boss ? gatekeeper() : lude(v)); a.id = i; a.boss = boss; a.stride = boss ? 2.1 : 3.3; a.size = boss ? 1.42 : 1; a.wide = boss ? .95 : 0; a.speed = boss ? 1.1 : 1.2 + i * .13; a.phase = i * 2; a.push = [0, 0]; return a; });
detail.k = 1;
const dist = (a, b) => hypot(a.x - b.x, a.z - b.z);
let town = null, nav = null, era = 0, seed = 1, got = 0, slept = 0, heroCell = -2, target = null, prey = null, won = false;
/** Thả zombie ở ô trống đi tới được, cách Minh một quãng. */
function spawn(z, lo = 13, hi = 24) { for (let i = 0; i < 60; i++) { const a = Math.random() * 6.283, d = lo + Math.random() * (hi - lo), x = hero.x + sin(a) * d, y = hero.z + cos(a) * d, k = nav.id(x, y); if (k >= 0 && !nav.bad[k] && nav.hero[k] > 0) { z.x = x; z.z = y; break; } if (i === 59) { z.x = hero.x + 99; z.z = hero.z; } } z.hp = z.boss ? 6 : 3; z.act = ''; z.t = 0; z.cool = 1; z.push = [0, 0]; z.cur = {}; z.pitch = 0; z.yaw = Math.random() * 6; z.root.visible = true; }
let ms = 0;
function load(e, s) {
  const t0 = performance.now(); era = e; seed = s; if (town) { scene.remove(town.group); town.geos.forEach(g => g.dispose()); town.signs.dispose(); }
  town = build(s, ERAS[e].id); town.group = new T.Group(); for (const g of town.geos) town.group.add(dressCity(g)); town.group.add(new T.Mesh(town.signs, signMat)); scene.add(town.group);
  const E = ERAS[e]; gU.road.value.set(E.road); gU.walk.value.set(E.walk); gU.yard.value.set(E.yard); day.set(E.day); dusk.set(E.dusk);
  nav = new Nav(town.solids, HALF - 1.5); const at = nav.snap(0, 3); hero.x = at[0]; hero.z = at[1]; hero.yaw = .3; hero.act = ''; target = prey = null; got = slept = 0; won = false; nav.flood(nav.hero, hero.x, hero.z); heroCell = nav.id(hero.x, hero.z);
  flames.forEach((f, i) => { const p = town.fires[i]; f.m.visible = f.g.visible = !!p; if (p) { f.m.position.set(p[0], .8, p[1]); f.g.position.set(p[0], 1.9, p[1]); } });
  const ok = town.lots.map(p => nav.snap(...p)).filter(p => nav.hero[nav.id(...p)] > 12); while (ok.length < 6) { const p = nav.snap((town.rnd() - .5) * 120, (town.rnd() - .5) * 120); if (nav.hero[nav.id(...p)] > 12) ok.push(p); }
  ok.sort(() => town.rnd() - .5); boxes.forEach((b, i) => { b.position.set(ok[i][0], 0, ok[i][1]); b.rotation.y = i; b.visible = true; });
  zs.forEach((z, i) => spawn(z, i === 6 ? 24 : 9, i === 6 ? 38 : 24)); ms = performance.now() - t0; tell(); $('name').textContent = `${E.name}, số ${s}`; Object.assign(view, { x: hero.x, z: hero.z });
}
const tell = () => { $('score').textContent = won ? 'Đủ 6 thùng! Bấm Khu mới để sang phố khác' : `Thùng đồ ${got}/6, đã dỗ ngủ ${slept}`; };

// ---- Bụi khi đánh
const bitGeo = new T.TetrahedronGeometry(.11), bits = Array.from({ length: 30 }, () => { const m = new T.Mesh(bitGeo, new T.MeshBasicMaterial({ color: '#ffd23c' })); m.visible = false; scene.add(m); return { m, v: new T.Vector3(), t: 9 }; }); let bi = 0, shake = 0, stop = 0;
function burst(x, y, z, n, col) { while (n--) { const b = bits[bi++ % bits.length]; b.m.visible = true; b.t = 0; b.m.material.color.set(col); b.m.position.set(x, y, z); const a = Math.random() * 6.28, s = 1.5 + Math.random() * 2.6; b.v.set(cos(a) * s, 1.8 + Math.random() * 2.6, sin(a) * s); } }

// ---- Điều khiển
const HOME = { yaw: .5, pitch: .68, dist: 27 }, AIR = { yaw: .62, pitch: .6, dist: 165 }, day = new T.Color(), dusk = new T.Color(), view = { ...HOME, x: 0, y: 1.2, z: 0 }, goal = { ...view };
let air = false, auto = false, night = 0, nightGoal = 0, autoT = 0; const keys = new Set();
const mark = new T.Mesh(new T.RingGeometry(.3, .42, 24).rotateX(-PI / 2), new T.MeshBasicMaterial({ color: '#f28a1d', transparent: true, depthWrite: false })); mark.position.y = .06; mark.renderOrder = 2; mark.visible = false; scene.add(mark);
const ray = new T.Raycaster(), floor = new T.Plane(new T.Vector3(0, 1, 0), 0), fingers = new Map(); let moved = 0, span = 0;
function goTo(x, z) { const p = nav.snap(clamp(x, -HALF + 3, HALF - 3), clamp(z, -HALF + 3, HALF - 3)); if (nav.hero[nav.id(...p)] < 0) return false; nav.flood(nav.goal, ...p); target = p; prey = null; mark.position.set(p[0], .06, p[1]); mark.visible = true; mark.scale.setScalar(1.7); return true; }
function tap(e) {
  const r = canvas.getBoundingClientRect(); ray.setFromCamera(new T.Vector2((e.clientX - r.left) / r.width * 2 - 1, 1 - (e.clientY - r.top) / r.height * 2), cam); setAuto(false);
  let best = null, bd = 1; if (!air) for (const z of zs) if (z.act !== 'down') { const d = ray.ray.distanceToPoint(new T.Vector3(z.x, 1.1, z.z)); if (d < bd) { bd = d; best = z; } }
  if (best) { prey = best; target = null; mark.visible = false; return; } const h = ray.ray.intersectPlane(floor, new T.Vector3()); if (!h) return; if (air) setAir(false); goTo(h.x, h.z);
}
canvas.addEventListener('pointerdown', e => { canvas.setPointerCapture(e.pointerId); fingers.set(e.pointerId, [e.clientX, e.clientY]); moved = fingers.size === 1 ? 0 : 99; span = 0; });
canvas.addEventListener('pointermove', e => { const f = fingers.get(e.pointerId); if (!f) return; const dx = e.clientX - f[0], dy = e.clientY - f[1]; f[0] = e.clientX; f[1] = e.clientY; moved += abs(dx) + abs(dy);
  if (fingers.size === 1) { if (moved > 8) { goal.yaw -= dx * .008; goal.pitch = clamp(goal.pitch + dy * .005, .3, 1.3); } } else { const [a, b] = [...fingers.values()], s = hypot(a[0] - b[0], a[1] - b[1]); if (span) zoom(span / s); span = s; } });
const up = e => { if (fingers.delete(e.pointerId) && e.type === 'pointerup' && moved <= 8) tap(e); span = 0; }; canvas.addEventListener('pointerup', up); canvas.addEventListener('pointercancel', up);
const zoom = k => { goal.dist = air ? clamp(goal.dist * k, 60, 230) : clamp(goal.dist * k, 9, 42); }; canvas.addEventListener('wheel', e => { e.preventDefault(); zoom(Math.exp(e.deltaY * .001)); }, { passive: false });
addEventListener('keydown', e => { if (e.target.tagName === 'BUTTON' && e.key === ' ') return; const k = e.key.toLowerCase(); if (/^(arrow|[wasd]$)/.test(k)) { keys.add(k); setAuto(false); e.preventDefault(); } if (k === ' ') { swing(); e.preventDefault(); } }); addEventListener('keyup', e => keys.delete(e.key.toLowerCase())); addEventListener('blur', () => keys.clear());
const press = (id, on) => $(id).setAttribute('aria-pressed', !!on);
function setAir(v) { air = v; press('air', v); Object.assign(goal, v ? AIR : HOME); } function setAuto(v) { auto = v; press('auto', v); if (!v) return; if (air) setAir(false); target = null; }
function swing() { if (hero.act === 'hit') return; const z = zs.filter(z => z.act !== 'down').sort((a, b) => dist(a, hero) - dist(b, hero))[0]; if (z && dist(z, hero) < 9) { prey = z; target = null; mark.visible = false; } else { hero.play('hit'); hero.mark = null; hero.done = true; } }
$('hit').onclick = swing; $('air').onclick = () => setAir(!air); $('auto').onclick = () => setAuto(!auto); $('night').onclick = () => { nightGoal = nightGoal ? 0 : 1; press('night', nightGoal); };
const busy = f => { $('wait').hidden = false; setTimeout(() => { f(); $('wait').hidden = true; }, 40); };
$('fresh').onclick = () => busy(() => load(era, seed + 1)); $('era').onclick = () => busy(() => load((era + 1) % 3, seed));

// ---- Luật nhỏ
/** Máy tự chơi: nhặt thùng gần nhất, gặp zombie sát thì đánh. */
function think(dt) { autoT -= dt; if (prey || (target && autoT > 0)) return; const z = zs.find(z => z.act !== 'down' && dist(z, hero) < 4); if (z) { prey = z; target = null; return; } const b = boxes.filter(b => b.visible).sort((a, c) => nav.hero[nav.id(a.position.x, a.position.z)] - nav.hero[nav.id(c.position.x, c.position.z)])[0]; autoT = 14; if (b) goTo(b.position.x, b.position.z); else for (let i = 0; i < 9 && !goTo((Math.random() - .5) * 140, (Math.random() - .5) * 140); i++); }
function live(dt, t) {
  hero.t += dt; let g = 0; if (auto) think(dt);
  const c = nav.id(hero.x, hero.z); if (c !== heroCell) { heroCell = c; nav.flood(nav.hero, hero.x, hero.z); }
  if (hero.act !== 'hurt' && hero.act !== 'hit') {
    const kx = (keys.has('d') || keys.has('arrowright')) - (keys.has('a') || keys.has('arrowleft')), kz = (keys.has('s') || keys.has('arrowdown')) - (keys.has('w') || keys.has('arrowup'));
    if (kx || kz) { const l = hypot(kx, kz), cy = cos(view.yaw), sy = sin(view.yaw), dx = (kx * cy + kz * sy) / l, dz = (-kx * sy + kz * cy) / l, v = 5.6 * dt; hero.face(hero.x + dx, hero.z + dz, dt, 12); nav.slide(hero, dx * v, dz * v); hero.phase += v * hero.stride * .62; g = 1; target = prey = null; mark.visible = false; }
    else if (prey) { const d = dist(prey, hero); if (prey.act === 'down' || d > 22) prey = null; else if (d > 1.95 + prey.wide) { const p = nav.see(hero.x, hero.z, prey.x, prey.z) ? [prey.x, prey.z] : (nav.flood(nav.goal, prey.x, prey.z), nav.next(nav.goal, hero.x, hero.z, prey.x, prey.z)); if (p) { step(hero, p, 5.6, dt); g = 1; } else prey = null; } else { hero.face(prey.x, prey.z, dt, 30); hero.play('hit'); hero.mark = prey; hero.done = false; } }
    else if (target) { const p = nav.next(nav.goal, hero.x, hero.z, ...target); if (!p || hypot(target[0] - hero.x, target[1] - hero.z) < .15) { target = null; mark.visible = false; } else { step(hero, p, 5.6, dt); g = 1; } }
  }
  if (hero.act === 'hit' && hero.t > .22 && !hero.done) { hero.done = true; const z = hero.mark; hero.mark = null;
    if (z && z.act !== 'down' && dist(z, hero) < 2.7 + z.wide) { z.hp--; const d = dist(z, hero) || 1, f = z.boss ? 1.6 : 5; z.push = [(z.x - hero.x) / d * f, (z.z - hero.z) / d * f]; z.play(z.hp > 0 ? 'ouch' : 'down'); burst(z.x + (hero.x - z.x) * .3, 1.5, z.z + (hero.z - z.z) * .3, 9, '#ffd23c'); shake = calm ? 0 : .14; stop = .06; if (z.hp <= 0) { prey = null; slept++; tell(); } } }
  if (hero.go < .01 && !g) hero.go = 0; hero.go += (g - hero.go) * min(1, dt * 12); heroPose(hero, dt, t);
  for (const b of boxes) if (b.visible) { b.arrow.position.y = 2.1 + (calm ? 0 : sin(t * 4) * .15); b.arrow.rotation.y = t * 2; if (hypot(b.position.x - hero.x, b.position.z - hero.z) < 1.5) { b.visible = false; got++; won = got === 6; burst(b.position.x, .8, b.position.z, 14, '#f28a1d'); tell(); hero.play('joy'); } }
  for (const z of zs) { z.t += dt; let g = 0; nav.slide(z, z.push[0] * dt, z.push[1] * dt); z.push[0] *= Math.exp(-dt * 7); z.push[1] *= Math.exp(-dt * 7); z.cool -= dt; const far = dist(z, hero);
    if (z.act === 'down') { if (z.t > 3.2) spawn(z); } else if (far > 48) spawn(z);
    else if (z.act === '') { if (far < 1.75 + z.wide) { z.face(hero.x, hero.z, dt, 5); if (z.cool < 0) { z.play('bite'); z.cool = z.boss ? 3.6 : 2.6; z.done = false; } } else if (far < 26) { const p = nav.next(nav.hero, z.x, z.z, hero.x, hero.z, 8); if (p) { step(z, p, z.speed, dt); g = 1; } } }
    if (z.act === 'bite' && z.t > (z.boss ? .85 : .45) && !z.done) { z.done = true; if (dist(z, hero) < 2 + z.wide && hero.act !== 'hit') { hero.play('hurt'); shake = calm ? 0 : .09; } }
    for (const o of zs) if (o !== z) { const d = dist(o, z); if (d < 1.5 + z.wide + o.wide && d > .01) nav.slide(z, (z.x - o.x) / d * dt, (z.z - o.z) / d * dt); }
    z.root.visible = far < 46; if (z.root.visible) { z.go += (g - z.go) * min(1, dt * 8); ludePose(z, dt, t); } }
}
const step = (a, p, v, dt) => { const x = a.x, z = a.z; a.walk(p[0], p[1], v, dt); const dx = a.x - x, dz = a.z - z; a.x = x; a.z = z; if (nav.free(x, z)) nav.slide(a, dx, dz); else { a.x += dx; a.z += dz; } };

function frame(dt, t) {
  if (stop > 0) { stop -= dt; dt *= .05; } night += clamp(nightGoal - night, -dt * .9, dt * .9); const n = night * night * (3 - 2 * night), fl = calm ? 1 : 1 + .07 * sin(t * 9) + .05 * sin(t * 23 + 1);
  live(dt, t); U.night.value = n; U.power.value = fl * .85; U.time.value = calm ? 0 : t; bg.lerpColors(day, dusk, n); U.sky.value.copy(bg);
  U.fire.value.set(hero.x + .5, 2.5, hero.z + .9); U.who.value.set(hero.x, 1.5, hero.z);
  const lit = town.fires.map(f => [hypot(f[0] - hero.x, f[1] - hero.z), f]).sort((a, b) => a[0] - b[0]); U.lamps.value.forEach((l, i) => { const f = lit[i]; if (f) l.set(f[1][0], 1.9, f[1][1], fl * 1.15); else l.w = 0; });
  flames.forEach((f, i) => { const s = (2 + 4.5 * n) * fl; f.g.scale.set(s, s, 1); f.g.material.opacity = .1 + .6 * n; });
  for (const b of bits) if (b.t < .7) { b.t += dt; b.v.y -= 11 * dt; b.m.position.addScaledVector(b.v, dt); b.m.rotation.x += dt * 9; b.m.scale.setScalar(max(.01, 1 - b.t / .7)); if (b.t >= .7) b.m.visible = false; }
  if (mark.visible) mark.scale.setScalar(mark.scale.x + (1 - mark.scale.x) * min(1, dt * 10));
  if (air && !calm && !fingers.size) goal.yaw += dt * .05; Object.assign(goal, air ? { x: 0, y: 0, z: 0 } : { x: hero.x, y: 1.2, z: hero.z }); const k = 1 - Math.exp(-dt * 5); for (const i in goal) view[i] += (goal[i] - view[i]) * k;
  shake = max(0, shake - dt * .7); const j = () => (Math.random() - .5) * shake, tall = cam.aspect < .8 ? 1 + (.8 - cam.aspect) * (air ? 1.3 : .45) : 1, D = view.dist * tall; U.far.value = view.dist > 45 ? D + 80 : D + 26; U.cut.value = clamp((60 - view.dist) / 20, 0, 1);
  cam.near = max(1, D * .1); cam.updateProjectionMatrix(); cam.position.set(view.x + sin(view.yaw) * cos(view.pitch) * D + j(), view.y + sin(view.pitch) * D + j(), view.z + cos(view.yaw) * cos(view.pitch) * D); cam.lookAt(view.x, view.y, view.z);
  const see = U.far.value * 1.35 + 8; for (const c of town.group.children) if (c.children.length) { const s = c.children[0].geometry.boundingSphere; c.visible = cam.position.distanceTo(s.center) - s.radius < see; }
  scene.traverse(o => { if (o.userData.shade !== undefined) o.visible = o.userData.shade ? n > .03 && view.dist < 60 : n < .97; }); R.render(scene, cam);
}
function size() { const w = innerWidth, h = innerHeight; R.setSize(w, h, false); cam.aspect = w / h; cam.updateProjectionMatrix(); } addEventListener('resize', size); size();
load(0, 1); $('wait').hidden = true;
let last = 0, clock = 0, count = 0, since = 0, slow = 0;
function loop(now) { requestAnimationFrame(loop); const dt = min(.05, (now - last) / 1000 || 0); last = now; clock += dt; frame(dt, clock); count++;
  if (now - since > 1000) { const f = Math.round(count * 1000 / (now - since)); $('fps').textContent = `${f} hình/giây, ${Math.round(R.info.render.triangles / 1000)} nghìn tam giác, ${town.houses} nhà, dựng trong ${(ms / 1000).toFixed(1)} giây`; count = 0; since = now; slow = f < 40 ? slow + 1 : 0; if (slow > 3 && sharp > 1) { sharp = max(1, sharp - .4); R.setPixelRatio(sharp); size(); slow = 0; } } }
if (!manual) requestAnimationFrame(loop);
window.demo = { frame, load, live, hero, zs, boxes, view, goal, U, R, goTo, setAir, setAuto, get nav() { return nav; }, get town() { return town; }, get ms() { return ms; }, get got() { return got; }, get target() { return target; }, set: o => { if ('night' in o) night = nightGoal = o.night; if ('air' in o) setAir(o.air); Object.assign(goal, o.view); Object.assign(view, goal); } };
