// Diễn viên và đồ vật, đo theo bảng xoay 8 góc của GD. Một đơn vị = 100 điểm trên bảng.
import * as T from 'three';
import { Clay, ball, pill, tube, ring, box, torn, lock, wire, cloth, plate, flameMat } from './ink.js';

/** Khung xương: gốc → hông → thân → đầu, hai tay hai đốt, hai chân. L là bên +x. */
export function skeleton(o) {
  const J = {}, mk = (n, p, x, y, z = 0) => { const g = new T.Group(); g.position.set(x, y, z); (p ? J[p] : null)?.add(g); J[n] = g; };
  mk('root', null, 0, 0); mk('hip', 'root', 0, o.hip); mk('body', 'hip', 0, o.body - o.hip); mk('head', 'body', 0, o.neck - o.body, o.neckZ || 0);
  for (const [s, k] of [['L', 1], ['R', -1]]) { mk('arm' + s, 'body', k * o.shoulder[0], o.shoulder[1] - o.body); mk('fore' + s, 'arm' + s, 0, -o.elbow); mk('leg' + s, 'hip', k * o.leg, 0); }
  return J;
}
/** Dán chi tiết phẳng lên mặt bầu dục. */
export function sticker(clay, c, r, x, y, rx, ry, color, o = {}) {
  const z = r[2] * Math.sqrt(Math.max(.02, 1 - (x / r[0]) ** 2 - (y / r[1]) ** 2)), n = new T.Vector3(x / r[0] ** 2, y / r[1] ** 2, z / r[2] ** 2).normalize();
  const e = new T.Euler().setFromQuaternion(new T.Quaternion().setFromUnitVectors(new T.Vector3(0, 0, 1), n).multiply(new T.Quaternion().setFromEuler(new T.Euler(0, 0, o.turn || 0))));
  clay.add(o.geo || ball(18, 10), color, { at: [c[0] + x + n.x * (o.up || 0), c[1] + y + n.y * (o.up || 0), c[2] + z + n.z * (o.up || 0)], rot: [e.x, e.y, e.z], size: o.geo ? 1 : [rx, ry, .022], line: 0 });
}
export const INK = '#17181b';

function minhHead(skin, hair) {
  const c = [0, .43, 0], r = [.53, .46, .47], h = new Clay().add(ball(28, 20), skin, { at: c, size: r });
  for (const k of [1, -1]) h.add(ball(), skin, { at: [k * .53, .31, -.02], size: [.085, .125, .1] }).add(ball(), '#d88f52', { at: [k * .585, .31, .03], size: [.035, .06, .045], line: 0 });
  // Mặt
  for (const k of [1, -1]) {
    sticker(h, c, r, k * .18, -.07, .052, .1, INK, { up: .004 });
    sticker(h, c, r, k * .19, .075, 0, 0, INK, { geo: box(.2, .05, .03, .015), turn: k * .42, up: .012 });
  }
  sticker(h, c, r, .02, -.25, 0, 0, '#8a4a22', { geo: ring(.1, .013, Math.PI * .8).rotateZ(Math.PI * 1.1).translate(0, .07, 0), up: 0 });
  // Tóc
  h.add(ball(24, 16), hair, { at: [0, .56, -.1], size: [.56, .43, .485] });
  const L = (...a) => h.add(lock(...a), hair);
  for (const [x, l, b] of [[-.4, .3, .5], [-.24, .27, .4], [-.06, .25, .5], [.12, .25, -.4], [.28, .27, -.3], [.42, .3, -.5]]) L([x, .69, .37 - Math.abs(x) * .42], [x * .5, -1, .2], l, .125, [b * .5, 0, 0]);
  for (const k of [1, -1]) { L([k * .47, .58, .1], [k * .5, -1, .15], .25, .11); L([k * .46, .66, -.02], [k, .28, -.25], .32, .15, [0, .35, -.2]); L([k * .47, .5, -.14], [k, -.12, -.35], .32, .15, [0, .35, -.2]); L([k * .4, .34, -.28], [k * .8, -.45, -.6], .3, .15, [0, .3, 0]); L([k * .36, .84, -.05], [k * .8, .75, -.3], .33, .15, [k * .2, -.2, -.3]); }
  for (const [x, y, z, l] of [[0, .92, .08, .33], [-.2, .9, .05, .33], [.2, .9, 0, .31], [0, .9, -.18, .36], [-.17, .84, -.34, .36], [.19, .82, -.34, .34]]) L([x, y, z], [x * 1.3 - .12, .8, z * 1.1 - .35], l, .16, [-.15, -.15, -.45]);
  for (const [x, y, l] of [[-.3, .66, .38], [0, .7, .42], [.3, .66, .38], [-.17, .47, .37], [.17, .47, .37], [-.32, .36, .28], [0, .3, .3], [.32, .36, .28]]) L([x, y, -.42], [x * .9, (y - .5) * .9 - .1, -.8], l, .17, [0, .35, 0]);
  // Kính đeo trán
  h.add(ring(.535, .052), '#9a9da3', { at: [0, .66, -.055], rot: [Math.PI / 2 - .2, 0, 0], size: [1.055, .97, 1.1] });
  for (const k of [1, -1]) {
    const at = [k * .185, .77, .42], rot = [-.42, k * .3, 0];
    h.add(tube(.165, .175, .12, 22).rotateX(Math.PI / 2), '#5b5e66', { at, rot }).add(tube(.128, .128, .13, 22).rotateX(Math.PI / 2), '#a9d6f2', { at, rot, line: 0 })
      .add(box(.035, .15, .02, .012).rotateZ(-.6).translate(-.035, .01, .068), '#ffffff', { at, rot, line: 0 }).add(box(.02, .1, .02, .008).rotateZ(-.6).translate(.03, -.01, .068), '#ffffff', { at, rot, line: 0 });
  }
  h.add(box(.09, .06, .06, .02), '#5b5e66', { at: [0, .77, .5], rot: [-.42, 0, 0] });
  return h;
}
export function minh() {
  const J = skeleton({ hip: .52, body: .7, neck: 1.27, shoulder: [.33, 1.13], elbow: .29, leg: .2 });
  const skin = '#f6bf78', cloth = '#7f8c4a', dark = '#626f38', bag = '#969b58', hair = '#3d3e44';
  const put = (j, c) => J[j].add(c.node());

  put('hip', new Clay().add(ball(), cloth, { at: [0, .06, 0], size: [.37, .2, .3] }));
  for (const [s, k] of [['L', 1], ['R', -1]]) {
    put('leg' + s, new Clay()
      .add(tube(.12, .125, .26), skin, { at: [k * .02, -.32, 0] })
      .add(tube(.19, .225, .3), cloth, { at: [k * .02, -.12, 0] })
      .add(ball(), skin, { at: [k * .04, -.42, .07], size: [.135, .09, .2] })
      .add(ball(10, 8), skin, { at: [k * .04 - k * .06, -.445, .25], size: .055 }).add(ball(10, 8), skin, { at: [k * .04 + k * .03, -.45, .255], size: .045 }).add(ball(10, 8), skin, { at: [k * .04 + k * .095, -.455, .22], size: .038 })
      .add(tube(.18, .18, .06, 20), '#34353a', { at: [k * .04, -.49, .07], size: [1, 1, 1.5] })
      .add(ring(.125, .024, Math.PI), '#26272b', { at: [k * .04, -.45, .14], rot: [.35, 0, 0], size: [1.12, .95, 1], line: .3 }));
  }
  const body = new Clay()
    .add(new T.LatheGeometry([[0, -.04], [.35, -.04], [.355, .05], [.33, .25], [.30, .42], [.2, .54], [0, .56]].map(p => new T.Vector2(...p)), 24), cloth, { size: [1, 1, .82] })
    .add(tube(.365, .365, .085, 24), '#7a4a24', { at: [0, .03, 0], size: [1, 1, .83] })
    .add(box(.17, .14, .05, .025), '#c9ccd0', { at: [0, .03, .31] }).add(box(.085, .06, .05, .01), '#4a4035', { at: [0, .03, .325], line: 0 })
    // Khăn rằn
    .add(ring(.235, .1), '#fff', { at: [0, .53, .02], rot: [Math.PI / 2 + .12, 0, 0], size: [1.12, 1, 1], kind: 1 })
    .add(new T.ConeGeometry(.2, .3, 4), '#fff', { at: [0, .43, .24], rot: [Math.PI - .15, .78, 0], size: [1, 1, .6], kind: 1 })
    .add(box(.13, .34, .05, .02), '#fff', { at: [.12, .3, .315], rot: [-.1, 0, .06], kind: 1 });
  for (const k of [1, -1]) body.add(wire([[k * .2, .5, -.2], [k * .235, .56, 0], [k * .245, .42, .23], [k * .26, .18, .27], [k * .3, .04, .12]], .036), dark, { line: .7 });
  // Ba lô con cóc
  body.add(box(.56, .54, .28, .11), bag, { at: [0, .25, -.42] }).add(box(.53, .25, .31, .09), '#a3a862', { at: [0, .41, -.43] })
    .add(box(.33, .2, .1, .05), bag, { at: [0, .14, -.58] }).add(box(.11, .11, .05, .02), '#c9ccd0', { at: [0, .3, -.605] })
    .add(pill(.09, .2), bag, { at: [.31, .16, -.41] }).add(pill(.09, .2), bag, { at: [-.31, .16, -.41] })
    .add(ring(.07, .022, Math.PI), dark, { at: [0, .53, -.43], line: .5 });
  // Túi sao vàng
  const star = new T.Shape(); for (let i = 0; i < 10; i++) { const a = Math.PI / 2 + i * Math.PI / 5, r = i % 2 ? .036 : .08; star[i ? 'lineTo' : 'moveTo'](Math.cos(a) * r, Math.sin(a) * r); }
  body.add(box(.28, .23, .13, .045), '#d2571f', { at: [-.29, -.05, .27], rot: [0, -.55, .08] })
    .add(new T.ExtrudeGeometry(star, { depth: .02, bevelEnabled: false }), '#ffd21f', { at: [-.325, -.055, .327], rot: [0, -.55, .08], line: 0 });
  put('body', body);

  for (const [s, k] of [['L', 1], ['R', -1]]) {
    put('arm' + s, new Clay().add(pill(.135, .16), cloth, { at: [0, -.12, 0] }).add(tube(.15, .165, .1), dark, { at: [0, -.25, 0], line: .8 }));
    const f = new Clay().add(tube(.095, .1, .24), skin, { at: [0, -.08, 0] }).add(ball(), skin, { at: [0, -.27, 0], size: [.13, .145, .14] }).add(pill(.042, .07), skin, { at: [-k * .1, -.24, .08], rot: [.5, 0, -k * .5], line: .7 });
    if (k < 0) f.add(new T.LatheGeometry([[0, -.2], [.055, -.2], [.06, -.16], [.04, -.13], [.045, .15], [.1, .55], [.11, .72], [.075, .82], [0, .84]].map(p => new T.Vector2(...p)), 14), '#c98238', { at: [0, -.29, .02], rot: [Math.PI / 2, 0, 0] });
    put('fore' + s, f);
  }

  put('head', minhHead(skin, hair));
  return J;
}

/** Ghim chi tiết lên thân: góc quanh trục đứng (0 là trước mặt), độ cao, bán kính tại đó. */
export function pin(clay, rad, flat, ang, y, geo, color, o = {}) {
  const n = new T.Vector3(Math.sin(ang), 0, Math.cos(ang) / flat).normalize();
  clay.add(geo, color, { at: [Math.sin(ang) * rad + n.x * (o.up || 0), y, Math.cos(ang) * rad * flat + n.z * (o.up || 0)], rot: [o.lean || 0, Math.atan2(n.x, n.z), o.turn || 0], line: o.line ?? .6, kind: o.kind || 0, size: o.size || 1 });
}
export const rip = (r, seed) => plate(Array.from({ length: 10 }, (_, i) => { const a = i * Math.PI / 5, k = r * (i % 2 ? .5 : .85 + .3 * Math.sin(i * 3.7 + seed)); return [Math.cos(a) * k, Math.sin(a) * k * 1.25]; }), .012);
const FLAME = [[0, -.5], [.3, -.42], [.43, -.12], [.36, .12], [.27, .3], [.24, .08], [.14, .22], [.1, .42], [-.02, .62], [-.05, .36], [-.18, .12], [-.24, .3], [-.38, .1], [-.42, -.14], [-.3, -.42]];
export const flameSign = (s, d = .015) => plate(FLAME.map(p => [p[0] * s, p[1] * s]), d);

/** Skin VIP "Người Giữ Lửa". */
export function minhVip() {
  const J = skeleton({ hip: .52, body: .7, neck: 1.27, shoulder: [.35, 1.12], elbow: .29, leg: .2 });
  const skin = '#f6bf78', coat = '#46454b', gold = '#e8a82e', lace = '#f4bd3c', wine = '#a83226', hide = '#7b4a2b', put = (j, c) => J[j].add(c.node());
  put('hip', new Clay().add(ball(), '#3a3940', { at: [0, .06, 0], size: [.34, .19, .27] }));
  // Vạt áo khoác dài, hở trước, nẹp vàng
  const skirt = (v0, v1, out) => cloth(30, 5, (u, v) => { const w = v0 + (v1 - v0) * v, a = .28 + u * (Math.PI * 2 - .56), r = .345 + .17 * w + .012 * Math.sin(a * 7) * w + out; return [Math.sin(a) * r, .2 - .5 * w, Math.cos(a) * r * .84]; });
  const tail = new Clay().add(skirt(0, 1, 0), coat).add(skirt(.84, 1.02, .016), lace, { line: .4 });
  for (const k of [1, -1]) tail.add(cloth(1, 5, (u, v) => { const a = k * (.27 + u * .13), r = .365 + .17 * v; return [Math.sin(a) * r, .2 - .5 * v, Math.cos(a) * r * .84 + .012]; }), lace, { line: .4 });
  pin(tail, .475, .84, -.72, -.1, flameSign(.2), '#ff9a1f', { up: .008, line: .5, kind: 2, lean: -.25 }); pin(tail, .475, .84, .95, -.13, flameSign(.17), '#ff9a1f', { up: .008, line: .5, kind: 2, lean: -.25 });
  put('hip', tail);
  for (const [s, k] of [['L', 1], ['R', -1]]) put('leg' + s, new Clay().add(tube(.16, .15, .3), '#3a3940', { at: [k * .02, -.14, 0] })
    .add(tube(.165, .15, .24), hide, { at: [k * .03, -.34, 0] }).add(ball(), hide, { at: [k * .04, -.42, .08], size: [.165, .11, .24] }).add(tube(.185, .185, .06, 20), '#4a2c1c', { at: [k * .04, -.49, .07], size: [1, 1, 1.45] })
    .add(tube(.175, .175, .05), '#5c3520', { at: [k * .03, -.24, 0], line: .8 }).add(box(.09, .07, .04, .015), gold, { at: [k * .03, -.36, .2], rot: [-.5, 0, 0], line: .6, kind: 5 }));
  const body = new Clay().add(new T.LatheGeometry([[0, -.06], [.345, -.06], [.35, .06], [.34, .25], [.32, .42], [.2, .54], [0, .56]].map(p => new T.Vector2(...p)), 24), coat, { size: [1, 1, .84] })
    .add(plate([[-.13, .5], [.13, .5], [.05, .08], [-.05, .08]], .02), '#cfcac0', { at: [0, 0, .262], rot: [.02, 0, 0], line: .5 })
    .add(tube(.365, .365, .09, 24), hide, { at: [0, .02, 0], size: [1, 1, .85] }).add(box(.17, .14, .05, .025), gold, { at: [0, .02, .315], kind: 5 }).add(box(.08, .06, .05, .01), '#4a2c1c', { at: [0, .02, .328], line: 0 })
    .add(ring(.235, .1), '#fff', { at: [0, .53, .02], rot: [Math.PI / 2 + .12, 0, 0], size: [1.12, 1, 1], kind: 1 });
  for (const k of [1, -1]) { body.add(plate([[k * .04, .1], [k * .1, .46], [k * .24, .42], [k * .2, .27]].sort(() => 0), .035), wine, { at: [0, 0, .262], rot: [.02, 0, 0], line: .8 });
    pin(body, .345, .84, k * .5, .18, ball(12, 8), gold, { size: [.03, .03, .02], kind: 5 }); pin(body, .325, .84, k * .62, .36, box(.13, .035, .025, .01), lace, { turn: k * .3, line: .4, kind: 5 }); }
  // Áo choàng: đỏ sẫm, mép cháy
  const c0 = new T.Color('#8e2118'), c1 = new T.Color('#c8371a'), c2 = new T.Color('#ff7a12'), c3 = new T.Color('#ffd23a'), ember = (x, y) => { const v = (.5 - y) / 1.1 + .05 * Math.sin(x * 21); return v < .5 ? c0.clone().lerp(c1, v / .5) : v < .78 ? c1.clone().lerp(c2, (v - .5) / .28) : c2.clone().lerp(c3, Math.min(1, (v - .78) / .2)); };
  body.add(cloth(36, 12, (u, v) => { const q = u * 2 - 1, w = .37 + .4 * v, t = Math.abs(((u * 6.5 + .25) % 1) * 2 - 1), hem = 1 + (t - .5) * .3 * (.7 + .3 * Math.sin(u * 17)), a = q * (1.15 - .15 * v); return [Math.sin(a) * w, .5 - 1.0 * v * (v > .82 ? 1 + (hem - 1) * (v - .82) / .18 : 1), -Math.cos(a) * w * .78 - .03 - .1 * v + .025 * Math.sin(u * 26) * v]; }), '#8e2118', { kind: 3, tint: ember });
  body.add(flameSign(.44, .02), '#ffc02e', { at: [0, .1, -.488], rot: [.39, Math.PI, 0], line: .7, kind: 3 }).add(flameSign(.2, .02), '#ff7a12', { at: [0, .03, -.53], rot: [.39, Math.PI, 0], line: 0, kind: 3 });
  // Đèn lồng bên hông
  body.add(ring(.06, .016), gold, { at: [.33, -.02, .27], line: .4, kind: 5 }).add(tube(.05, .1, .06, 10), '#b9791c', { at: [.34, -.1, .3], kind: 5 }).add(tube(.078, .078, .16, 10), '#ffe884', { at: [.34, -.2, .3], kind: 2, line: .8 }).add(tube(.1, .1, .045, 10), '#b9791c', { at: [.34, -.3, .3], kind: 5 });
  for (let i = 0; i < 4; i++) { const a = i * Math.PI / 2 + .5; body.add(tube(.012, .012, .17, 5), '#8a5a16', { at: [.34 + Math.sin(a) * .088, -.2, .3 + Math.cos(a) * .088], line: .3 }); }
  put('body', body);
  J.lamp = new T.Group(); J.lamp.position.set(.34, -.2, .36); J.body.add(J.lamp);
  for (const [s, k] of [['L', 1], ['R', -1]]) {
    const up = new Clay().add(pill(.135, .16), coat, { at: [0, -.12, 0] });
    for (let i = 0; i < 3; i++) up.add(new T.SphereGeometry(1, 18, 8, 0, 7, 0, 1.45), i % 2 ? '#c98a22' : gold, { at: [k * (.02 + .035 * i), .05 - .075 * i, 0], rot: [0, 0, -k * (.35 + .2 * i)], size: [.235 - .012 * i, .15, .225 - .01 * i], kind: 5 });
    up.add(tube(.15, .155, .05), lace, { at: [0, -.26, 0], line: .6, kind: 5 }); put('arm' + s, up);
    const f = new Clay().add(tube(.095, .1, .16), skin, { at: [0, -.05, 0] }).add(tube(.135, .115, .1), hide, { at: [0, -.15, 0] }).add(tube(.14, .14, .03), '#5c3520', { at: [0, -.11, 0], line: .6 }).add(ball(), hide, { at: [0, -.27, 0], size: [.14, .15, .145] }).add(pill(.045, .07), hide, { at: [-k * .1, -.24, .08], rot: [.5, 0, -k * .5], line: .7 });
    if (k < 0) { const o = { at: [0, -.29, .02], rot: [Math.PI / 2, 0, 0] }, L = p => new T.LatheGeometry(p.map(q => new T.Vector2(...q)), 14);
      f.add(L([[0, -.22], [.065, -.21], [.07, -.16], [.04, -.13], [.045, .15], [.1, .5], [.125, .74], [.09, .86], [0, .88]]), '#3d2a22', o).add(L([[.055, -.18], [.08, -.18], [.08, -.14], [.055, -.14]]), gold, { ...o, kind: 5 }).add(L([[.09, .4], [.112, .4], [.122, .47], [.1, .47]]), gold, { ...o, kind: 5 }).add(L([[.118, .62], [.137, .62], [.142, .69], [.12, .69]]), gold, { ...o, kind: 5 });
      for (let i = 0; i < 5; i++) { const a = i * 1.26; f.add(ball(8, 6), '#ff8a1c', { at: [Math.sin(a) * .1, -.29 + Math.cos(a) * .1, .02 + .56], size: [.028, .028, .07], line: 0, kind: 2 }); }
      J.torch = new T.Group(); J.torch.position.set(0, -.29, .8); }
    put('fore' + s, f); if (k < 0) J['fore' + s].add(J.torch);
  }
  const fl = new Clay(); for (const [h, r, x, z, id] of [[.62, .16, 0, 0, .15], [.4, .11, .1, .03, .5], [.38, .11, -.09, -.03, .8]]) fl.add(teardrop(h, r), new T.Color(id, 0, 0), { at: [x, -.1, z] });
  J.torch.add(new T.Mesh(fl.geometry(), flameMat));
  put('head', minhHead(skin, '#3d3e44'));
  return J;
}
const teardrop = (h, r) => { const p = []; for (let i = 0; i <= 12; i++) { const t = i / 12; p.push(new T.Vector2(r * Math.pow(Math.sin(Math.PI * Math.pow(t, .62)), .9) + .001, t * h)); } return new T.LatheGeometry(p, 12); };

/** Mắt lồi, mí sụp: `lid` 0 mở to, 1 nhắm. */
export function sleepyEye(h, c, r, x, y, s, lid, skin, o = {}) {
  const z = r[2] * Math.sqrt(1 - (x / r[0]) ** 2 - (y / r[1]) ** 2), at = [c[0] + x, c[1] + y, c[2] + z - s * .45], yaw = Math.atan2(x / r[0], 1.5);
  h.add(ball(20, 14), o.white || '#f7f3de', { at, rot: [0, yaw, 0], size: [s * 1.12, s, s * .85], line: .8 });
  h.add(ball(10, 8), INK, { at: [at[0] + Math.sin(yaw) * s * .82 + (o.look || 0) * s, at[1] - s * .2, at[2] + Math.cos(yaw) * s * .84], size: [s * .21, s * .21, s * .07], line: 0 });
  h.add(new T.SphereGeometry(1, 20, 8, 0, 7, 0, .55 + lid * 1.1), skin, { at, rot: [.62, yaw, o.tilt || 0], size: [s * 1.2, s * 1.1, s * .97], line: .8 });
  h.add(ring(s * 1.02, s * .17, Math.PI * .86).rotateZ(Math.PI * 1.07), o.bag, { at: [at[0], at[1] - s * .12, at[2] + s * .28], rot: [.15, yaw, 0], size: [1.08, 1, 1], line: .5 });
}
export const maw = (w, up, dn) => { const s = new T.Shape(); s.moveTo(-w, -dn * .4); s.quadraticCurveTo(-w * .8, up, 0, up); s.quadraticCurveTo(w * .8, up * .9, w, -dn * .5); s.quadraticCurveTo(w * .5, -dn, 0, -dn * .85); s.quadraticCurveTo(-w * .6, -dn, -w, -dn * .4); return new T.ExtrudeGeometry(s, { depth: .02, bevelEnabled: true, bevelSize: .012, bevelThickness: .008, bevelSegments: 1, curveSegments: 8 }); };
/** Tua cà vạt sọc. */
function tie(b, x, y, z, len, col, dark, lean, p = -.06) {
  b.add(box(.12, .1, .07, .03), col, { at: [x, y, z], rot: [0, 0, lean] }).add(plate([[-.045, 0], [.045, 0], [.095, -len * .82], [0, -len], [-.095, -len * .82]], .03, .01), col, { at: [x, y - .04, z], rot: [p, 0, lean] });
  for (let i = 0; i < 4; i++) { const t = .2 + i * .19, w = .045 + .05 * t; b.add(plate([[-w, 0], [w, .05], [w, .085], [-w, .035]], .012), dark, { at: [x + Math.sin(lean) * len * t, y - .04 - len * t, z + .042 - Math.sin(p) * t * len], rot: [p, 0, lean], line: 0 }); }
}
export const JADE = '#4fe3c0';

/** Lừ Đừ tan ca: người đi làm về ngủ gục. `v` đổi áo, cà vạt, dáng mặt. */
export function lude(v = 0) {
  const J = skeleton({ hip: .5, body: .66, neck: 1.17, neckZ: .17, shoulder: [.4, 1.03], elbow: .35, leg: .21 });
  const skin = v ? '#a9b37b' : '#b9ba6c', shade = v ? '#89945e' : '#969850', shirt = v ? '#a9bccb' : '#d9d2c3', pants = v ? '#6b5a4c' : '#5d5c62', put = (j, c) => J[j].add(c.node());
  put('hip', new Clay().add(ball(), pants, { at: [0, .1, 0], size: [.37, .22, .3] }).add(tube(.375, .375, .085, 22), '#7a4a2a', { at: [0, .2, 0], size: [1, 1, .82] }).add(box(.13, .12, .05, .02), '#b9bcc0', { at: [.03, .2, .3], kind: 5 }));
  for (const [s, k] of [['L', 1], ['R', -1]]) {
    const f = new Clay().add(tube(.12, .13, .3), skin, { at: [k * .02, -.32, 0] }).add(torn(.19, .235, .4, 7, .14, k + 2 + v), pants, { at: [k * .02, -.1, 0] });
    pin(f, .225, 1, k * .35, -.13, rip(.085, k), skin, { up: .004 });
    if (k < 0) f.add(ball(), '#7d4f30', { at: [-.05, -.42, .09], size: [.17, .115, .26] }).add(tube(.18, .18, .055, 20), '#4b2f1e', { at: [-.05, -.48, .08], size: [1, 1, 1.5] }).add(tube(.14, .15, .08), '#8f5f3c', { at: [-.03, -.33, 0] }).add(box(.13, .025, .03, .01), '#e6d9bd', { at: [-.05, -.335, .2], rot: [.6, 0, .1], line: 0 }).add(box(.13, .025, .03, .01), '#e6d9bd', { at: [-.05, -.36, .245], rot: [.6, 0, -.1], line: 0 });
    else { f.add(ball(), skin, { at: [.05, -.43, .08], size: [.15, .085, .24] }).add(tube(.18, .18, .055, 20), '#4a6f98', { at: [.05, -.485, .09], size: [1, 1, 1.55] }).add(ring(.15, .035, Math.PI), '#6d95bd', { at: [.05, -.46, .13], rot: [.2, 0, 0], size: [1, .82, 1.4] }); for (const x of [-.09, -.02, .05, .11]) f.add(ball(8, 6), skin, { at: [.05 + x, -.44, .32 - Math.abs(x) * .3], size: .045, line: .7 }); }
    put('leg' + s, f);
    const a = new Clay().add(tube(.12, .115, .3), skin, { at: [0, -.17, 0] }).add(ball(), shirt, { at: [0, .03, 0], size: [.18, .15, .18] }).add(torn(.16, .235, .3, 6, .17, k + 4 + v), shirt, { at: [0, -.07, 0] });
    pin(a, .115, 1, k * 1.2, -.27, ball(10, 8), shade, { size: [.04, .055, .012], line: 0 }); put('arm' + s, a);
    const h = new Clay().add(tube(.115, .165, .3), skin, { at: [0, -.11, 0] }).add(tube(.178, .182, .085, 20), JADE, { at: [0, -.2, 0], kind: 2 }).add(ball(10, 8), '#eafff6', { at: [k * .14, -.2, .12], size: .035, line: .5, kind: 2 })
      .add(ball(), skin, { at: [0, -.36, .01], size: [.185, .17, .16] });
    for (const x of [-.11, -.037, .037, .11]) h.add(pill(.047, .1), skin, { at: [x, -.51, .035 - Math.abs(x) * .2], rot: [-.35, 0, x * 1.6], line: .8 }).add(ball(8, 6), '#d9d6a4', { at: [x * 1.12, -.575, .085 - Math.abs(x) * .2], size: [.026, .032, .014], line: 0 });
    h.add(pill(.05, .09), skin, { at: [-k * .175, -.36, .09], rot: [-.5, 0, -k * .55], line: .8 }); pin(h, .14, 1, k * .8, -.08, ball(10, 8), shade, { size: [.045, .03, .012], line: 0 }); put('fore' + s, h);
  }
  const b = new Clay().add(new T.LatheGeometry([[0, 0], [.33, 0], [.35, .2], [.33, .38], [.2, .52], [0, .56]].map(p => new T.Vector2(...p)), 22), skin, { size: [1, 1, .84], line: 0 })
    .add(torn(.3, .43, .56, 12, .17, 1 + v), shirt, { at: [0, .23, 0], size: [1, 1, .84] }).add(ball(24, 14), shirt, { at: [0, .43, -.06], size: [.42, .17, .31] })
    .add(plate([[-.1, .17], [.1, .17], [.02, -.17], [-.03, -.17]], .02), skin, { at: [0, .33, .285], rot: [-.22, 0, 0], line: .7 }).add(tube(.13, .16, .16), skin, { at: [0, .53, .08], rot: [.4, 0, 0] });
  for (const k of [1, -1]) b.add(plate([[0, .1], [k * .17, .06], [k * .13, -.07], [k * .02, -.04]], .035, .008), v ? '#c3d2de' : '#eee8da', { at: [k * .03, .47, .265], rot: [-.35, k * .25, 0], line: .8 });
  pin(b, .4, .84, -.75, .14, rip(.085, 3), skin, { up: .012, lean: -.2 }); pin(b, .4, .84, 2.5, .2, rip(.11, 5), skin, { up: .012, lean: .2 }); pin(b, .39, .84, -2.4, .3, rip(.075, 8), skin, { up: .014, lean: .2 });
  for (const y of [.1, .22]) pin(b, .41 - y * .15, .84, .2, y, ball(8, 6), '#8d8577', { size: [.022, .022, .015], line: .3 });
  tie(b, -.01, .4, .325, .5, v ? '#3f7d6e' : '#c23a2c', v ? '#2b594e' : '#8c231b', v ? .22 : -.16);
  // Thẻ nhân viên
  b.add(wire([[.14, .44, .3], [.21, .36, .345], [.235, .29, .345]], .012), '#3b6ea5', { line: .2 }).add(box(.2, .24, .025, .02), '#fbf8ee', { at: [.245, .17, .355], rot: [-.12, .35, -.1] }).add(box(.09, .1, .02, .01), '#b9ba6c', { at: [.228, .19, .377], rot: [-.12, .35, -.1], line: .3 }).add(box(.15, .022, .02, .005), '#3b6ea5', { at: [.255, .095, .372], rot: [-.12, .35, -.1], line: 0 }).add(box(.03, .07, .02, .005), '#8a8577', { at: [.3, .19, .352], rot: [-.12, .35, -.1], line: 0 });
  put('body', b);

  const c = [0, .4, .05], r = [.46, .43, .43], h = new Clay().add(ball(30, 22), skin, { at: c, size: r }).add(ball(24, 16), skin, { at: [.02, .2, .13], size: [.375, .235, .355] });
  for (const k of [1, -1]) h.add(ball(), skin, { at: [k * .47, .36, .02], size: [.07, .115, .085] }).add(ball(10, 8), shade, { at: [k * .505, .36, .055], size: [.03, .06, .035], line: 0 });
  sleepyEye(h, c, r, -.18, .06, v ? .14 : .165, v ? .34 : .14, shade, { bag: shade, look: .15, tilt: -.12 }); sleepyEye(h, c, r, .19, .09, v ? .165 : .145, v ? .12 : .36, shade, { bag: shade, white: '#c9f2dc', look: -.1, tilt: .16 });
  h.add(pill(.032, .16).rotateZ(Math.PI / 2), INK, { at: [-.19, .69, .4], rot: [-.5, -.4, .28], line: .2 }).add(pill(.03, .13).rotateZ(Math.PI / 2), INK, { at: [.2, .7, .39], rot: [-.5, .4, .12], line: .2 })
    .add(ball(), skin, { at: [.01, .33, .49], size: [.075, .06, .07], line: .8 });
  h.add(maw(.2, .075, .11), INK, { at: [.02, .155, .462], rot: [.12, 0, v ? .12 : -.1], line: 0 }).add(maw(.155, .045, .075), '#9c3a28', { at: [.02, .155, .474], rot: [.12, 0, v ? .12 : -.1], line: 0 }).add(ball(), '#d97862', { at: [.03, .1, .49], size: [.08, .03, .02], line: 0 });
  for (const [x, y, w, t] of [[-.07, .2, .055, .06], [.1, .195, .05, .045], [.03, .083, .05, .05], [-.09, .1, .04, .035]]) h.add(box(w, t, .03, .01), '#f3ecc9', { at: [x, y, .497], rot: [.1, 0, x], line: .35 });
  for (const [x, y, s] of [[-.33, .2, .045], [.3, -.17, .05], [.06, .33, .055], [-.12, .36, .035], [.37, .13, .035]]) sticker(h, c, r, x, y, s, s * .75, shade, { up: 0 });
  for (const [a, e] of [[2.6, .3], [3.5, .1], [-2.3, .5], [3.1, .55]]) h.add(ball(10, 8), shade, { at: [c[0] + Math.sin(a) * Math.cos(e) * r[0], c[1] + Math.sin(e) * r[1], c[2] + Math.cos(a) * Math.cos(e) * r[2]], rot: [0, a, 0], size: [.07, .05, .014], line: 0 });
  for (const [x, z, l, q] of [[-.05, .12, .24, -.1], [.08, .06, .2, .12], [-.2, 0, .22, -.16], [.22, -.02, .2, .16], [-.36, -.06, .2, -.16], [.37, -.08, .19, .17], [0, -.22, .2, .08], [-.16, -.26, .2, -.12], [.18, -.26, .18, .13]]) { const y = c[1] + r[1] * Math.sqrt(Math.max(.05, 1 - (x / r[0]) ** 2 - (z / r[2]) ** 2)) - .03; h.add(wire([[x, y, c[2] + z], [x * 1.1, y + l * .6, c[2] + z - .02], [x * 1.12 + q, y + l * .85, c[2] + z + .03]], .021), INK, { line: .3 }); }
  put('head', h); J.jade = [J.foreL, J.foreR]; return J;
}

/** Trùm Ông Gác Cổng: bảo vệ thức trắng 30 năm. */
export function gatekeeper() {
  const J = skeleton({ hip: .46, body: .62, neck: 1.33, neckZ: .13, shoulder: [.62, 1.2], elbow: .33, leg: .27 });
  const skin = '#aeb161', shade = '#8b8f48', navy = '#5b6b88', deep = '#46536e', pants = '#4a4a50', gold = '#e8a82e', put = (j, c) => J[j].add(c.node());
  put('hip', new Clay().add(ball(28, 16), pants, { at: [0, .1, .02], size: [.6, .27, .47] }));
  for (const [s, k] of [['L', 1], ['R', -1]]) {
    const f = new Clay().add(tube(.17, .185, .26), skin, { at: [k * .02, -.28, 0] }).add(torn(.3, .285, .4, 8, .12, k + 6), pants, { at: [k * .02, -.07, 0] }), sole = k > 0 ? ['#4a6f98', '#6d95bd'] : ['#6b4128', '#8f5a38'];
    pin(f, .295, 1, k * .3, -.08, rip(.1, k + 3), skin, { up: .004 });
    f.add(ball(), skin, { at: [k * .05, -.375, .1], size: [.215, .1, .3] }).add(tube(.235, .235, .06, 22), sole[0], { at: [k * .05, -.44, .1], size: [1, 1, 1.5] }).add(ring(.21, .05, Math.PI), sole[1], { at: [k * .05, -.41, .15], rot: [.15, 0, 0], size: [1, .72, 1.6] });
    for (const x of [-.12, -.04, .04, .12]) f.add(ball(8, 6), skin, { at: [k * .05 + x, -.385, .4 - Math.abs(x) * .35], size: .056, line: .7 }); put('leg' + s, f);
    const a = new Clay().add(ball(22, 16), navy, { at: [0, -.03, 0], size: [.25, .24, .24] }).add(tube(.235, .235, .2), navy, { at: [0, -.13, 0] }).add(torn(.24, .27, .13, 7, .05, k), '#e4ddcd', { at: [0, -.24, 0] }).add(tube(.262, .262, .055), '#cfc7b4', { at: [0, -.2, 0], line: .8 }).add(tube(.19, .2, .22), skin, { at: [0, -.3, 0] })
      .add(box(.26, .05, .19, .02), gold, { at: [-k * .06, .2, 0], rot: [0, 0, -k * .3], kind: 5 }).add(ball(8, 6), '#fff0b0', { at: [-k * .1, .245, .03], size: .025, line: .3 });
    pin(a, .245, 1, k * 1.9, -.07, rip(.07, k + 9), skin, { up: .012 }); put('arm' + s, a);
    const h = new Clay().add(tube(.2, .225, .3), skin, { at: [0, -.1, 0] }).add(ball(), skin, { at: [k * .04, -.09, 0], size: [.225, .19, .21], line: .6 }).add(tube(.237, .24, .09, 22), JADE, { at: [0, -.2, 0], kind: 2 }).add(ball(10, 8), '#eafff6', { at: [k * .17, -.2, .17], size: .045, line: .5, kind: 2 }).add(ball(), skin, { at: [0, -.37, .01], size: [.235, .2, .21] });
    for (const x of [-.13, -.045, .045, .13]) h.add(pill(.062, .09), skin, { at: [x, -.52, .06 - Math.abs(x) * .2], rot: [-.55, 0, x * 1.3], line: .8 });
    h.add(pill(.065, .09), skin, { at: [-k * .21, -.36, .11], rot: [-.5, 0, -k * .5], line: .8 }); pin(h, .2, 1, k * .7, -.02, ball(10, 8), shade, { size: [.055, .04, .014], line: 0 });
    // Thanh chắn cổng sọc đỏ trắng
    if (k < 0) h.add(box(.2, .2, 1.75, .04), '#fff', { at: [0, -.45, .55], kind: 4 }).add(box(.23, .23, .1, .03), '#6d7078', { at: [0, -.45, -.3], kind: 5 }).add(box(.23, .23, .08, .03), '#6d7078', { at: [0, -.45, 1.42], kind: 5 });
    put('fore' + s, h);
  }
  const R = y => .635 * Math.sqrt(Math.max(.1, 1 - ((y - .24) / .62) ** 2)), prof = []; for (let i = 0; i <= 14; i++) { const y = -.02 + i * .055; prof.push(new T.Vector2(R(y) * (y > .5 ? 1.06 : 1), y)); } prof.unshift(new T.Vector2(0, -.02)); prof.push(new T.Vector2(0, .78));
  const b = new Clay().add(new T.LatheGeometry(prof, 30), navy, { size: [1, 1, .84] }).add(ball(26, 14), navy, { at: [0, .58, -.05], size: [.66, .23, .42] })
    .add(tube(.6, .585, .11, 30), '#7a4a2a', { at: [0, 0, 0], size: [1, 1, .86] }).add(box(.23, .19, .06, .035), '#c9ccd0', { at: [0, 0, .52], kind: 5 }).add(box(.12, .09, .06, .015), '#3b2a20', { at: [0, 0, .535], line: 0 }).add(tube(.2, .26, .16), skin, { at: [0, .7, .1], rot: [.3, 0, 0] });
  for (const k of [1, -1]) { b.add(plate([[0, .12], [k * .24, .07], [k * .17, -.11], [k * .03, -.05]], .04, .01), '#6f80a0', { at: [k * .04, .62, .4], rot: [-.55, k * .2, 0] });
    pin(b, R(.38), .84, k * .68, .38, box(.24, .2, .03, .02), deep, { up: .01, lean: -.15 }); pin(b, R(.46), .84, k * .68, .46, box(.26, .075, .04, .02), navy, { up: .02, lean: -.2 }); }
  tie(b, .02, .57, .475, .52, '#c23a2c', '#8c231b', .1, -.2);
  pin(b, R(.53), .84, .62, .57, plate([[0, .14], [.1, .1], [.1, -.02], [0, -.13], [-.1, -.02], [-.1, .1]], .03, .012), gold, { up: .035, lean: -.4, line: .8, kind: 5 }); pin(b, R(.53), .84, .62, .58, plate([[0, .06], [.045, .03], [.03, -.05], [-.03, -.05], [-.045, .03]], .02), '#fff0b0', { up: .085, lean: -.4, line: 0 });
  for (const [a, y, s] of [[-.5, .16, 2], [2.6, .3, 4], [-2.5, .42, 7], [3.3, .14, 1]]) pin(b, R(y), .84, a, y, rip(.12, s), skin, { up: .012, lean: Math.cos(a) * -.15 });
  for (const y of [.12, .26]) pin(b, R(y), .84, .13, y, ball(8, 6), '#c9ccd0', { size: [.028, .028, .02], up: .01, line: .3 });
  // Chùm chìa khóa
  b.add(ring(.13, .026), gold, { at: [-.42, -.1, .47], rot: [0, -.6, 0], kind: 5 });
  for (const [x, t] of [[-.12, -.35], [0, 0], [.12, .32]]) b.add(ring(.05, .022), gold, { at: [-.42 + x * .8, -.27 + Math.abs(x) * .3, .49 + x * .45], rot: [0, -.6, 0], line: .7, kind: 5 }).add(box(.036, .2, .03, .01), gold, { at: [-.42 + x * 1.3, -.4 + Math.abs(x) * .3, .5 + x * .6], rot: [0, -.6, t], line: .7, kind: 5 }).add(box(.08, .035, .03, .008), gold, { at: [-.39 + x * 1.45, -.47 + Math.abs(x) * .35, .51 + x * .6], rot: [0, -.6, t], line: .6, kind: 5 });
  put('body', b);

  const c = [0, .3, .05], r = [.42, .36, .38], h = new Clay().add(ball(28, 20), skin, { at: c, size: r }).add(ball(24, 14), skin, { at: [0, .13, .1], size: [.41, .22, .35] });
  for (const k of [1, -1]) h.add(ball(), skin, { at: [k * .44, .26, .02], size: [.08, .12, .09] }).add(ball(10, 8), shade, { at: [k * .48, .26, .06], size: [.035, .06, .04], line: 0 });
  sleepyEye(h, c, r, -.15, .06, .1, .35, shade, { bag: shade, white: '#d5f5e2', tilt: -.3, look: .2 }); sleepyEye(h, c, r, .16, .06, .105, .45, shade, { bag: shade, white: '#d5f5e2', tilt: .3, look: -.2 });
  for (const k of [1, -1]) h.add(pill(.045, .14).rotateZ(Math.PI / 2), '#e6e2d8', { at: [k * .17, .425, .42], rot: [-.1, k * .4, k * .35], line: .8 })
    // Ria bạc
    .add(ball(16, 10), '#ece8de', { at: [k * .12, .19, .47], rot: [0, k * .35, -k * .35], size: [.16, .075, .075] }).add(lock([k * .2, .16, .43], [k, -.35, -.25], .24, .072, [0, .5, 0]), '#ece8de').add(lock([k * .12, .15, .5], [k * .45, -1, .1], .13, .06), '#ddd8cc', { line: .7 });
  h.add(ball(), skin, { at: [0, .27, .47], size: [.1, .085, .1] }).add(maw(.17, .04, .13), INK, { at: [0, .1, .447], rot: [.2, 0, 0], line: 0 }).add(maw(.125, .02, .095), '#a83a2a', { at: [0, .1, .46], rot: [.2, 0, 0], line: 0 });
  for (const [x, t] of [[-.07, .05], [.06, .04]]) h.add(box(.05, t, .03, .01), '#f3ecc9', { at: [x, .02, .468], rot: [.2, 0, x], line: .3 });
  // Mũ bảo vệ
  h.add(tube(.43, .425, .13, 26), deep, { at: [0, .53, .02], rot: [-.1, 0, 0], size: [1, 1, .95] }).add(ball(28, 14), navy, { at: [0, .66, -.02], rot: [-.14, 0, 0], size: [.54, .15, .5] }).add(tube(.435, .435, .035, 26), gold, { at: [0, .485, .025], rot: [-.1, 0, 0], size: [1, 1, .95], line: .5, kind: 5 })
    .add(cloth(18, 4, (u, w) => { const a = (u * 2 - 1) * 1.15, q = .42 + .2 * w * Math.cos(a * .9); return [Math.sin(a) * q, .475 - .06 * w - .05 * a * a * .3, Math.cos(a) * q * .97 + .03]; }, .035), '#2c3342')
    .add(plate([[0, .11], [.085, .08], [.085, -.02], [0, -.1], [-.085, -.02], [-.085, .08]], .03, .012), gold, { at: [0, .575, .425], rot: [-.15, 0, 0], kind: 5, line: .8 }).add(plate([[0, .045], [.035, .02], [.02, -.04], [-.02, -.04], [-.035, .02]], .02), '#fff0b0', { at: [0, .575, .475], rot: [-.15, 0, 0], line: 0 });
  put('head', h); J.jade = [J.foreL, J.foreR]; return J;
}

export function campfire() {
  const g = new T.Group(), c = new Clay();
  for (let i = 0; i < 10; i++) { const a = i / 10 * Math.PI * 2 + .1, w = .9 + .14 * Math.sin(i * 4.3); c.add(ball(16, 12), i % 3 ? '#b3aeb0' : '#a39fa4', { at: [Math.cos(a) * 1.12, .17, Math.sin(a) * 1.12], rot: [.1 * Math.sin(i * 7), -a, 0], size: [.29 * w, .25 * w, .36] }); }
  for (let i = 0; i < 7; i++) { const a = i / 7 * Math.PI * 2 + .3, o = { at: [Math.cos(a) * .42, .27, Math.sin(a) * .42], rot: [0, -a, .98] }; c.add(tube(.085, .11, .95, 9), i % 2 ? '#8b4c22' : '#9c5a2b', o); }
  c.add(ball(), '#e2491a', { at: [0, .02, 0], size: [.7, .12, .7], line: 0, kind: 2 });
  g.add(c.node());
  const f = new Clay(), tongue = (h, r, x, z, lean, id) => {
    const p = []; for (let i = 0; i <= 16; i++) { const t = i / 16; p.push(new T.Vector2(r * Math.pow(Math.sin(Math.PI * Math.pow(t, .62)), .9) * (1 - t * .25) + .001, t * h)); }
    const G = new T.LatheGeometry(p, 18), q = G.attributes.position; for (let i = 0; i < q.count; i++) { const k = q.getY(i) / h; q.setX(i, q.getX(i) + lean * k * k + Math.sin(k * 5) * .07 * h * k * .5); } G.computeVertexNormals();
    f.add(G, new T.Color(id, 0, 0), { at: [x, .28, z] });
  };
  tongue(2.1, .56, 0, 0, .12, .1); tongue(1.35, .36, .38, .08, .22, .35); tongue(1.25, .34, -.36, .1, -.24, .6); tongue(1.1, .32, .05, -.36, .1, .8); tongue(1, .32, -.02, .38, -.08, .5);
  const flame = new T.Mesh(f.geometry(), flameMat); g.add(flame);
  return { group: g, flame };
}

export function treeGeo() {
  const c = new Clay().add(tube(.2, .3, .9, 10), '#8a5a3c', { at: [0, .4, 0] });
  for (const [y, r, h, col, s] of [[1.15, 1.35, 1.25, '#7c9a5c', 1], [1.95, 1.08, 1.2, '#8aa868', 2], [2.75, .78, 1.25, '#9bb673', 3]]) c.add(torn(.02, r, h, 9, .42, s), col, { at: [0, y, 0] }).add(new T.ConeGeometry(r * .8, h * .5, 14), '#5a7549', { at: [0, y - h * .18, 0], line: 0 });
  return c.geometry();
}
export function fenceGeo() {
  const c = new Clay();
  for (let i = 0; i < 4; i++) { const x = (i - 1.5) * .52; c.add(box(.42, 1.1, .16, .03), i % 2 ? '#b98149' : '#c68d52', { at: [x, .55, 0], rot: [0, 0, .02 * Math.sin(i * 5)] }).add(new T.ConeGeometry(.295, .34, 4, 1).rotateY(Math.PI / 4), '#ecc286', { at: [x, 1.27, 0], size: [1, 1, .38] }); }
  c.add(box(2.25, .24, .12, .03), '#cf9a5e', { at: [0, .82, .14] }); for (let i = 0; i < 4; i++) c.add(ball(10, 8), '#777a80', { at: [(i - 1.5) * .52, .82, .21], size: [.05, .05, .03], line: .5 });
  for (const k of [1, -1]) c.add(box(.17, .85, .14, .03), '#95602f', { at: [k * 1.08, .36, .1], rot: [0, 0, k * .35] });
  return c.geometry();
}

/** Hớt Hải: hành khách sợ lỡ chuyến, ngủ vẫn chạy. */
export function runner() {
  const J = skeleton({ hip: .62, body: .78, neck: 1.22, neckZ: .1, shoulder: [.29, 1.1], elbow: .29, leg: .15 });
  const skin = '#c3c273', shade = '#9c9b52', top = '#dcd6cc', pants = '#4f4e57', hair = '#4a3c3a', put = (j, c) => J[j].add(c.node());
  put('hip', new Clay().add(ball(), pants, { at: [0, .06, 0], size: [.29, .19, .24] }).add(tube(.285, .285, .06, 20), '#8a5a34', { at: [0, .15, 0], size: [1, 1, .84] }));
  for (const [s, k] of [['L', 1], ['R', -1]]) {
    const f = new Clay().add(tube(.085, .095, .46), skin, { at: [0, -.3, 0] }).add(torn(.155, .2, .3, 6, .13, k + 8), pants, { at: [0, -.06, 0] }).add(ball(), skin, { at: [k * .02, -.55, .08], size: [.125, .075, .22] });
    for (const x of [-.07, 0, .07]) f.add(ball(8, 6), skin, { at: [k * .02 + x, -.565, .28 - Math.abs(x) * .4], size: .042, line: .7 });
    if (k > 0) f.add(tube(.105, .1, .1), '#efe9dc', { at: [0, -.3, 0], line: .8 }); put('leg' + s, f);
    put('arm' + s, new Clay().add(tube(.09, .085, .28), skin, { at: [0, -.14, 0] }).add(ball(), skin, { at: [0, 0, 0], size: [.13, .125, .125] }));
    const h = new Clay().add(tube(.085, .115, .25), skin, { at: [0, -.1, 0] }).add(tube(.13, .134, .07, 18), JADE, { at: [0, -.17, 0], kind: 2 }).add(ball(), skin, { at: [0, -.31, .01], size: [.145, .14, .13] });
    for (const x of [-.085, -.028, .028, .085]) h.add(pill(.036, .11), skin, { at: [x, -.44, .035], rot: [-.35, 0, x * 2], line: .8 });
    h.add(pill(.038, .07), skin, { at: [-k * .14, -.31, .07], rot: [-.5, 0, -k * .6], line: .8 }); put('fore' + s, h);
  }
  const b = new Clay().add(new T.LatheGeometry([[0, -.02], [.23, -.02], [.27, .16], [.27, .32], [.13, .44], [0, .46]].map(p => new T.Vector2(...p)), 20), skin, { size: [1, 1, .8], line: 0 }).add(torn(.25, .31, .44, 10, .16, 4), top, { at: [0, .17, 0], size: [1, 1, .82] })
    .add(plate([[-.1, .1], [.1, .1], [0, -.08]], .02), skin, { at: [0, .34, .212], rot: [-.2, 0, 0], line: .7 }).add(tube(.095, .115, .16), skin, { at: [0, .43, .05], rot: [.4, 0, 0] });
  for (const k of [1, -1]) b.add(wire([[k * .15, .3, .2], [k * .19, .44, .02], [k * .15, .32, -.2]], .045), top, { line: .7 });
  pin(b, .29, .82, .5, .1, rip(.07, 2), skin, { up: .012 }); pin(b, .29, .82, 2.8, .16, rip(.09, 6), skin, { up: .012 });
  // Vé xe còn kẹp ở lưng quần
  b.add(box(.12, .17, .02, .01), '#f2c14a', { at: [-.17, .02, .235], rot: [0, -.4, .25], line: .7 }).add(box(.08, .02, .02, .005), '#8a5a1c', { at: [-.172, .04, .25], rot: [0, -.4, .25], line: 0 });
  put('body', b);
  const c = [0, .36, .04], r = [.4, .37, .38], h = new Clay().add(ball(26, 18), skin, { at: c, size: r }).add(ball(20, 14), skin, { at: [0, .19, .1], size: [.3, .19, .31] });
  for (const k of [1, -1]) h.add(ball(), skin, { at: [k * .41, .32, .02], size: [.06, .1, .075] }).add(ball(8, 6), shade, { at: [k * .44, .32, .05], size: [.026, .05, .03], line: 0 });
  sleepyEye(h, c, r, -.16, .04, .135, .12, shade, { bag: shade, tilt: -.38, look: .1 }); sleepyEye(h, c, r, .16, .05, .12, .16, shade, { bag: shade, white: '#d5f5e2', tilt: .38, look: -.1 });
  for (const k of [1, -1]) h.add(box(.2, .05, .05, .02), hair, { at: [k * .15, .54, .4], rot: [-.3, k * .35, k * .5], line: .3 });
  h.add(ball(), skin, { at: [0, .3, .43], size: [.06, .05, .06], line: .8 }).add(maw(.15, .06, .11), INK, { at: [0, .155, .412], rot: [.1, 0, 0], line: 0 }).add(maw(.11, .035, .075), '#d9502f', { at: [0, .155, .424], rot: [.1, 0, 0], line: 0 });
  for (const [x, y, w] of [[-.05, .19, .045], [.05, .19, .04], [0, .09, .045]]) h.add(box(w, .04, .03, .008), '#f3ecc9', { at: [x, y, .445], line: .3 });
  h.add(ball(20, 14), hair, { at: [0, .5, -.07], size: [.42, .3, .39] });
  const L = (...a) => h.add(lock(...a), hair);
  for (const [x, y, z, dx, dy, dz, l] of [[0, .68, .12, 0, .8, .35, .3], [-.18, .66, .1, -.5, .8, .3, .3], [.18, .66, .1, .5, .8, .3, .28], [-.32, .58, 0, -1, .5, 0, .32], [.32, .58, 0, 1, .5, 0, .32], [-.36, .42, -.06, -1, 0, -.3, .3], [.36, .42, -.06, 1, 0, -.3, .3], [0, .72, -.12, 0, 1, -.4, .34], [-.2, .68, -.2, -.5, .8, -.6, .34], [.2, .68, -.2, .5, .8, -.6, .34], [0, .52, -.36, 0, .2, -1, .34], [-.22, .44, -.32, -.6, 0, -1, .32], [.22, .44, -.32, .6, 0, -1, .32]]) L([x, y, z], [dx, dy, dz], l, .12, [0, .25, -.3]);
  put('head', h); J.jade = [J.foreL, J.foreR]; return J;
}

/** Tháp gác. */
export function towerGeo() {
  const c = new Clay(), w = ['#c68d52', '#b98149', '#d39f64'];
  for (const x of [-1, 1]) for (const z of [-1, 1]) c.add(box(.24, 1.5, .24, .03), w[0], { at: [x * .82, .72, z * .62], rot: [z * .13, 0, -x * .13] });
  for (const z of [1, -1]) c.add(box(.13, 1.75, .1, .02), w[1], { at: [0, .72, z * .7], rot: [z * .1, 0, .95] }).add(box(.13, 1.75, .1, .02), w[2], { at: [0, .72, z * .74], rot: [z * .1, 0, -.95] });
  for (const x of [1, -1]) c.add(box(.1, 1.4, .13, .02), w[1], { at: [x * .84, .72, 0], rot: [.85, 0, 0] });
  c.add(box(1.75, .14, 1.4, .03), w[1], { at: [0, 1.42, 0] });
  for (let i = 0; i < 2; i++) { const y = 1.6 + i * .25; for (const z of [1, -1]) c.add(box(1.86, .23, .1, .025), w[(i * 2) % 3], { at: [0, y, z * .7], rot: [0, 0, .015 * z * (i * 2 - 1)] }); for (const x of [1, -1]) c.add(box(.1, .23, 1.36, .025), w[1 + i], { at: [x * .88, y, 0] }); }
  for (const x of [-1, 1]) for (const z of [-1, 1]) c.add(box(.15, .8, .15, .02), w[2], { at: [x * .74, 2.2, z * .56] });
  // Mái ngói đỏ xếp ba lớp
  for (let i = 0; i < 3; i++) c.add(new T.CylinderGeometry(1.42 - .44 * i - .5, 1.42 - .44 * i, .3, 4, 1).rotateY(Math.PI / 4), i % 2 ? '#c4604a' : '#d0705a', { at: [0, 2.68 + i * .24, 0], size: [1, 1, .8] });
  for (let i = 0; i < 9; i++) { const k = i % 3, x = (i / 8 - .5) * (1.5 - k * .35); c.add(box(.24, .035, .05, .01), '#a84a38', { at: [x, 2.72 + k * .24, .77 - k * .25], rot: [-.85, 0, 0], line: 0 }); }
  c.add(plate([[-.3, .36], [.3, .36], [.3, -.3], [0, -.5], [-.3, -.3]], .03, .01), '#a8322a', { at: [0, 1.02, .84], rot: [-.08, 0, 0] }).add(flameSign(.42, .02), '#ff9a1f', { at: [0, 1.06, .885], rot: [-.08, 0, 0], line: 0, kind: 2 }).add(flameSign(.22, .02), '#ffe066', { at: [0, 1.0, .905], rot: [-.08, 0, 0], line: 0, kind: 2 });
  c.add(box(1.3, .5, .05, .02), '#ffb84a', { at: [0, 2.22, -.42], line: 0, kind: 2 });
  c.add(ball(12, 8), '#d0705a', { at: [0, 3.36, 0], size: [.13, .1, .11] });
  // Thang
  for (const z of [-.2, .2]) c.add(box(.08, 1.65, .08, .02), w[2], { at: [1.18, .74, .25 + z], rot: [0, 0, .24] }); for (let i = 0; i < 4; i++) c.add(box(.07, .07, .48, .015), w[0], { at: [1.34 - i * .1, .25 + i * .36, .25], line: .8 });
  // Nỏ gỗ và đèn canh
  c.add(box(.14, .14, .85, .03), '#7b4a2b', { at: [0, 2.03, .45] }).add(wire([[-.45, 2.03, .55], [-.2, 2.05, .8], [0, 2.05, .86], [.2, 2.05, .8], [.45, 2.03, .55]], .05), '#8f5a34').add(ball(10, 8), '#ffc93a', { at: [.62, 2.42, .62], size: .1, kind: 2 });
  return c.geometry();
}
export function rubbleGeo() {
  const c = new Clay(), w = ['#a26a3c', '#8b5830', '#b67c4a'];
  for (let i = 0; i < 13; i++) { const a = i * 2.4, r = .15 + .065 * i; c.add(box(.95 - (i % 4) * .13, .16, .13, .02), w[i % 3], { at: [Math.cos(a) * r, .1 + (13 - i) * .025, Math.sin(a) * r * .55], rot: [.25 * Math.sin(i * 5), a * 1.7, .3 * Math.sin(i * 3)] }); }
  c.add(tube(.11, .12, .6, 9), w[2], { at: [.1, .42, .05], rot: [.5, 0, .7] }); return c.geometry();
}
export function woodGeo() {
  const c = new Clay();
  for (const [y, z, x] of [[.25, .28, 0], [.25, -.28, .06], [.7, 0, -.05]]) {
    c.add(tube(.26, .27, 1.55, 16).rotateZ(Math.PI / 2), y > .5 ? '#b5713c' : '#a5632f', { at: [x, y, z] });
    for (const k of [1, -1]) c.add(tube(.225, .225, .03, 16).rotateZ(Math.PI / 2), '#f0cf96', { at: [x + k * .785, y, z], line: .4 }).add(ring(.13, .014).rotateY(Math.PI / 2), '#b98246', { at: [x + k * .805, y, z], line: 0 }).add(ball(8, 6), '#b98246', { at: [x + k * .8, y, z], size: [.015, .04, .04], line: 0 });
    for (let i = 0; i < 4; i++) c.add(box(.4, .02, .02, .005), '#7a4520', { at: [x - .5 + i * .33, y + .255, z + .04 * (i % 2 ? 1 : -1)], line: 0 });
  }
  return c.geometry();
}
export function wreckGeo() {
  const c = new Clay(), p = '#c9ccc4', rust = '#d9793c';
  const side = [[-1.3, .3], [-1.33, .62], [-1.2, .74], [-.62, .8], [-.36, 1.22], [.55, 1.25], [.88, .82], [1.25, .76], [1.32, .55], [1.3, .3]], g = plate(side, 1.0, .05); g.translate(0, 0, -.5);
  c.add(g, p).add(box(.78, .3, 1.13, .05), '#dfeaf0', { at: [.12, 1.02, 0], line: .5 });
  const ws = plate([[-.42, 0], [.42, 0], [.36, .4], [-.36, .4]], .03); c.add(ws, '#dfeaf0', { at: [-.6, .83, 0], rot: [0, -Math.PI / 2, 0].map((v, i) => i === 0 ? 0 : v), line: .6 });
  c.add(box(.1, .42, 1.15, .02), p, { at: [.12, 1.02, 0], line: .4 }).add(wire([[-.66, 1.12, .1], [-.7, 1.02, 0], [-.68, .98, .12], [-.72, .88, .04]], .014), INK, { line: 0 });
  for (const x of [-.82, .82]) for (const z of [-.55, .55]) c.add(tube(.27, .27, .2, 16).rotateX(Math.PI / 2), '#3c3e44', { at: [x, .27, z], rot: [0, 0, 0] }).add(tube(.14, .14, .22, 12).rotateX(Math.PI / 2), '#8f939a', { at: [x, .27, z], line: .5 });
  for (const z of [-.36, .36]) c.add(ball(12, 8), '#ffe08a', { at: [-1.34, .56, z], size: [.06, .12, .12] });
  c.add(box(.08, .16, .42, .02), '#4b4e55', { at: [-1.36, .54, 0], line: .5 }).add(box(.14, .15, 1.16, .04), '#b98e76', { at: [-1.36, .33, 0] }).add(box(.14, .15, 1.16, .04), '#b98e76', { at: [1.33, .33, 0] });
  for (const [x, y, z, s, t] of [[-.35, .55, .56, .16, 1], [.75, .62, .56, .2, 3], [-1, .6, -.56, .18, 5], [.2, .5, -.56, .2, 2]]) c.add(rip(s, t), rust, { at: [x, y, z], rot: [0, z > 0 ? 0 : Math.PI, 0], line: 0 });
  c.add(rip(.2, 4), rust, { at: [-.95, .785, .1], rot: [-Math.PI / 2, 0, 0], line: 0 }).add(rip(.17, 7), rust, { at: [.1, 1.305, -.15], rot: [-Math.PI / 2, 0, 0], line: 0 });
  return c.geometry();
}
