// Cầu Sắt (C1). Theo GD (D15 mục 10): cầu thép lớn qua sông, nguyên vẹn, chỉ cũ, rêu và cỏ. Trái hẹp có vật che và khúc cua, phải rộng.
// Khớp với `RaidField.bridge` trong RaidLogic.swift: x = (sân.x - 195) / 22, z = (sân.y - 420) / 22.
import * as T from 'three';
import { Clay, ball, tube, ring, box, detail } from './ink.js';
export const SX = x => (x - 195) / 22, SZ = y => (y - 420) / 22;
const ss = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
/** Lòng sông và hai bờ; cùng công thức ở TownLand.bed và shader bedY. */
export const bed = (x, z) => { const w = .9 * Math.sin(x * .21) + .5 * Math.sin(x * .57 + 1), a = ss(-5.2 + w, -1.4 + w, z), b = 1 - ss(21 + w, 25.5 + w, z); return -6 * a * b + 4.5 * ss(-22, -48, z) * 1 + 3.5 * ss(18, 42, Math.abs(x)) * (1 - a * b); };
/** Mặt để đi: trên cầu thì phẳng. */
export const walk = (x, z) => Math.abs(x) < 9 && z > -7 && z < 30 ? 0 : bed(x, z);
const STEEL = '#8a5a4a', STEEL2 = '#74493c', RUST = '#a8684a', MOSS = ['#7c9a4e', '#8aa656', '#6c8a45'], WOOD = '#9c7650';

export function extra(t) {
  detail.k = .6; const mk = (n, f) => { const c = new Clay(); f(c); t[n] = c.geometry(); };
  mk('tent', c => { c.add(new T.CylinderGeometry(.06, 1.75, 1.9, 4, 1).rotateY(Math.PI / 4), '#ff00ff', { at: [0, .95, 0], size: [1, 1, 1.15] }).add(box(.8, 1.1, .1, .03), '#3b3a3e', { at: [0, .5, 1.02], rot: [-.42, 0, 0], line: .6 }); for (const k of [-1, 1]) c.add(tube(.04, .04, 2.1, 6), WOOD, { at: [k * .06, 1.02, 0], rot: [0, 0, k * .04], line: .5 }); });
  mk('crate', c => { c.add(box(.95, .8, .95, .03), '#ff00ff', { at: [0, .4, 0] }); for (const y of [.1, .7]) c.add(box(1, .1, 1, .02), '#7a5636', { at: [0, y, 0], line: .6 }); });
  mk('drum', c => { c.add(tube(.36, .36, .95, 14), '#ff00ff', { at: [0, .48, 0] }); for (const y of [.15, .48, .8]) c.add(ring(.36, .03), '#5d5650', { at: [0, y, 0], rot: [Math.PI / 2, 0, 0], line: .4 }); });
  mk('tire', c => c.add(ring(.34, .15), '#3a3b40', { at: [0, .16, 0], rot: [Math.PI / 2, 0, 0] }));
  mk('bag', c => { for (let j = 0; j < 2; j++) for (let i = 0; i < 4 - j; i++) c.add(ball(10, 7), (i + j) % 2 ? '#cdb88a' : '#bda877', { at: [(i - (3 - j) / 2) * .62, .17 + j * .28, 0], size: [.36, .19, .26] }); });
  mk('reed', c => { for (let i = 0; i < 9; i++) c.add(new T.ConeGeometry(.045, 1.5 + (i % 3) * .3, 4), i % 2 ? '#7f9f52' : '#93b062', { at: [Math.cos(i * 2.1) * .3, .7, Math.sin(i * 2.1) * .3], rot: [Math.sin(i) * .25, 0, Math.cos(i * 1.7) * .25], line: .5 }); });
  detail.k = 1; return t;
}

export function make() {
  let s = 2027; const r = () => (s = s * 16807 % 2147483647) / 2147483647, ra = (a, b) => a + r() * (b - a), pick = a => a[r() * a.length | 0];
  const out = { boxes: [], props: [], signs: [], solids: [], lamps: [], spots: [], tall: [], fire: [0, SZ(170)], start: [0, SZ(760)] };
  const B = (w, h, d, col, x, y, z, o = {}) => out.boxes.push({ w, h, d, col, x, y: y + h / 2, z, rx: 0, ry: 0, rz: 0, line: 1, kind: 0, ...o });
  const put = (n, x, z, ry = 0, s = 1, tint = '#fff', y = walk(x, z)) => out.props.push({ n, x, y, z, ry, s: Array.isArray(s) ? s : [s, s, s], tint });
  /** Thanh thép nối hai điểm trong mặt phẳng dọc cầu. */
  const beam = (x, y0, z0, y1, z1, w, col, o = {}) => { const dz = z1 - z0, dy = y1 - y0, l = Math.hypot(dz, dy); B(w, w, l, col, x, (y0 + y1) / 2 - w / 2, (z0 + z1) / 2, { rx: -Math.atan2(dy, dz), ...o }); };
  const Z0 = -5, Z1 = 30;
  // Mặt cầu: ván ngang trên dầm thép, vài tấm ngả màu, vệt bánh xe dọc ba làn
  let i = 0; for (let z = Z0; z < Z1; z += .74, i++) B(17.6, .22, .7, ['#a58a66', '#b0946e', '#9b815f', '#a88c69'][(i * 7 + (i >> 2)) % 4], 0, -.2, z + .35, { line: .55 });
  for (const x of [SX(80), SX(225), SX(322)]) for (const k of [-.85, .85]) for (let z = Z0; z < (x < -3 ? SZ(330) : Z1); z += 3) B(.46, .05, 2.94, '#877052', x + k, .0, z + 1.5, { line: .25 });
  for (const x of [-8.6, 8.6]) B(.5, 1.2, Z1 - Z0, STEEL2, x, -1.3, (Z0 + Z1) / 2); for (const x of [-4, 0, 4]) B(.4, .8, Z1 - Z0, STEEL2, x, -1.1, (Z0 + Z1) / 2);
  // Hai giàn thép bên: đỉnh cong, thanh đứng, thanh chéo chữ X
  const top = z => 2.3 + 4 * Math.sin(Math.PI * Math.min(1, Math.max(0, (z - Z0) / (Z1 - Z0)))), N = 9, dz = (Z1 - Z0) / N;
  for (const k of [-1, 1]) { const x = k * 9.15; B(.46, .5, Z1 - Z0, STEEL, x, -.1, (Z0 + Z1) / 2);
    for (let n = 0; n <= N; n++) { const z = Z0 + n * dz, h = top(z); B(.42, h, .42, STEEL, x, 0, z); B(.62, .5, .62, STEEL2, x, h - .3, z, { line: .8 }); B(.56, .36, .56, STEEL2, x, 0.3, z, { line: .6 }); for (const q of [-.15, .15]) B(.66, .1, .1, '#5b382e', x, h - .1, z + q, { line: 0 });
      if (n < N) { const z2 = z + dz, h2 = top(z2); beam(x, h, z, h2, z2, .44, STEEL); beam(x, .3, z, h2 - .2, z2, .2, RUST, { line: .7 }); beam(x + .01, h - .2, z, .3, z2, .2, RUST, { line: .7 }); for (const y of [.62, 1.12]) B(.1, .1, dz, '#6a7f86', x - k * .42, y, z + dz / 2, { line: .5 }); }
      if (r() < .8) for (let q = 0; q < 4; q++) B(.5, ra(.5, 1.5), ra(.2, .4), pick(MOSS), x - k * .04, ra(.2, h * .6), z + ra(-.35, .35), { line: .5 }); } }
  // Trụ giữa: chân bê tông, thành thép đặc, không nhìn xuyên được
  { const x = SX(150), z = (SZ(330) + SZ(610)) / 2, d = SZ(610) - SZ(330), w = 2; B(w, .6, d, '#a7a196', x, 0, z); B(w - .3, 2, d - .3, STEEL, x, .6, z); B(w - .05, .26, d - .05, STEEL2, x, 2.5, z); B(w - .5, .1, d - .4, '#7f8f58', x, 2.72, z, { line: .4 });
    for (let n = 0; n <= 6; n++) { const q = z - d / 2 + .3 + n * (d - .6) / 6; for (const k of [-1, 1]) B(.14, 2, .24, STEEL2, x + k * (w / 2 - .12), .6, q, { line: .6 }); } for (let n = 0; n < 6; n++) { const q = z - d / 2 + .3 + n * (d - .6) / 6, l = (d - .6) / 6; for (const k of [-1, 1]) { beam(x + k * (w / 2 - .12), .75, q, 2.4, q + l, .13, RUST, { line: .5 }); beam(x + k * (w / 2 - .12), 2.4, q, .75, q + l, .13, RUST, { line: .5 }); } }
    for (const q of [z - d / 2 + .45, z + d / 2 - .45]) { B(.7, 4.4, .7, STEEL, x, .6, q); B(.95, .3, .95, STEEL2, x, 4.9, q); } out.lamps.push([x, 5.5, z - d / 2 + .45, 9], [x, 5.5, z + d / 2 - .45, 9]); for (const q of [z - d / 2 + .45, z + d / 2 - .45]) B(.42, .42, .42, '#ffd27a', x, 5.2, q, { kind: 7, line: .7 });
    for (let n = 0; n < 9; n++) put('tuft', x + pick([-1, 1]) * (w / 2 + .18), z + ra(-d / 2, d / 2), r() * 6, ra(.6, .9)); for (let n = 0; n < 5; n++) put(pick(['fern', 'bush']), x + ra(-.4, .4), z + ra(-d / 2 + 1, d / 2 - 1), r() * 6, ra(.35, .55), '#fff', 2.78);
    out.signs.push([x, 1.62, z + d / 2 - .1, 1.66, .8, 0, 0]); out.solids.push([x, z, w / 2, d / 2, 0]); }
  // Thùng xe cũ bên trái làm khúc cua
  { const x = (SX(-10) + SX(62)) / 2, w = SX(62) - SX(-10), z = (SZ(480) + SZ(530)) / 2, d = SZ(530) - SZ(480); B(w - .1, 2, d, '#5f8a86', x, .5, z); for (let n = 0; n < 7; n++) B(.12, 1.8, d + .08, '#4b716e', x - w / 2 + .3 + n * (w - .6) / 6, .6, z, { line: .5 }); B(w, .16, d + .12, '#4b716e', x, 2.5, z); for (const k of [-1, 1]) B(.3, .7, .7, '#3a3b40', x + k * (w / 2 - .5), 0, z + d / 2 - .1, { line: .8 }); B(w * .6, .1, d * .7, '#8aa656', x - .2, 2.64, z, { line: .4 }); put('fern', x - .3, z, 1, .6, '#fff', 2.7); out.signs.push([x, 1.6, z + d / 2 + .06, 2.3, .6, 0, 1]); out.solids.push([x, z, w / 2, d / 2, 0]); }
  // Trại máy bên kia cầu: lửa, lều, chòi lợp tôn, đèn, thùng gỗ. Nhỏ và gọn để không che người đánh
  { const [fx, fz] = out.fire; put('ring', fx, fz, 0, .8); for (const [x, z, a, c] of [[-7.2, -15.6, .5, '#c9a35c'], [7.4, -16.4, -.45, '#a7bb8a'], [-3.4, -19.4, .15, '#c98a6a']]) put('tent', x, z, a, 1.25, c);
    { const x = 4.2, z = -20.4; B(4.2, 2.5, 3.4, '#b98a5e', x, 0, z); for (let y = .4; y < 2.4; y += .42) B(4.24, .035, 3.44, '#5d4230', x, y, z, { line: 0 }); B(5, .14, 4.4, '#6f8f8a', x, 2.62, z, { rx: .1 }); for (let n = 0; n < 9; n++) B(.07, .07, 4.4, '#587570', x - 2.3 + n * .575, 2.76, z, { rx: .1, line: .3 }); B(.95, 1.8, .1, '#8a5a3a', x - .9, 0, z + 1.74, { line: .7 }); B(1.1, .8, .1, '#ffc46a', x + .9, 1, z + 1.74, { kind: 7, line: .7 }); out.signs.push([x, 2.28, z + 1.8, 2.6, .5, 0, 2]); out.lamps.push([x + .9, 1.5, z + 2.4, 7]); }
    for (const [x, z] of [[-8.4, -9.5], [8.4, -9.5], [-5, -21.5]]) { put('lamp', x, z, x > 0 ? Math.PI : 0, .8); out.lamps.push([x + (x > 0 ? -.62 : .62), 3.1, z, 8]); }
    for (const [x, z, n, c, k] of [[8.2, -12.8, 'crate', '#b98a5e', 1], [8.3, -13.9, 'crate', '#a87b52', .8], [-8.3, -12.4, 'drum', '#c8603c', 1], [-8.5, -13.3, 'drum', '#5f8a86', 1], [7.9, -6.6, 'tire', '#fff', 1], [7.9, -6.55, 'tire', '#fff', .95], [-8.1, -6.8, 'bag', '#fff', .9], [5.6, -14.8, 'logs', '#fff', .8], [-5.6, -14.2, 'logs', '#fff', .8]]) put(n, x, z, ra(-.3, .3), k, c);
    for (const k of [-1, 1]) for (let n = 0; n < 7; n++) { const x = k * (9.6 + n * .9), z = -6.8 + Math.sin(n) * .3, y = bed(x, z); B(.8, 1.5 + r() * .25, .16, n % 2 ? WOOD : '#b07d4d', x, y - .2, z, { ry: k * .12, line: .8 }); } }
  // Đầu cầu phía mình: biển tên cầu dựng bên lề, đèn, xe đạp cũ dựng gọn
  put('bike', 7.7, 24, .25, 1, '#3f7f8f'); put('crate', -7.7, 23, .2, .9, '#b98a5e'); put('tire', 7.8, 11, 0, 1); put('bag', 7.6, 15.4, 1.5, .8);
  for (let n = 0; n < 46; n++) { const k = pick([-1, 1]); put('tuft', k * ra(7.9, 8.6), ra(Z0, Z1), r() * 6, ra(.6, 1)); } for (let n = 0; n < 90; n++) B(ra(.14, .34), .02, ra(.06, .12), pick(['#a8803f', '#b98f4a', '#7c9a4e', '#c9a25a']), ra(-8.3, 8.3), 0, ra(Z0, 26), { ry: r() * 6, line: .2 });
  for (let n = 0; n < 16; n++) B(ra(.5, 1.5), .02, ra(.4, .9), pick(MOSS), pick([-1, 1]) * ra(6.6, 8.3), .005, ra(Z0, 26), { ry: r(), line: .15 });
  // Chân cầu dưới sông, đá, lau sậy
  for (const z of [3.5, 15.5]) { B(15, 5.4, 1.5, '#9c968b', 0, -6.6, z); B(16, .5, 2, '#87817a', 0, -1.5, z); }
  for (let n = 0; n < 46; n++) { const x = pick([-1, 1]) * ra(10.5, 34), z = ra(0, 21); put('rock', x, z, r() * 6, ra(.8, 2), '#fff', -6.1); } for (let n = 0; n < 60; n++) { const x = pick([-1, 1]) * ra(10, 34), z = pick([ra(-2.4, .2), ra(20, 23)]); put('reed', x, z, r() * 6, ra(.8, 1.3), '#fff', Math.max(-6, bed(x, z)) - .1); }
  // Rừng thông hai bờ
  const pines = []; for (let n = 0; n < 2500 && pines.length < 95; n++) { const x = ra(-42, 42), z = pick([ra(-46, -8), ra(-46, -8), ra(28, 46)]); if (Math.abs(x) < 10.8 && z > -24) continue; if (Math.abs(x) < 4 && z > -28) continue; if (z > 20 && Math.abs(x) < 13) continue; if (pines.some(p => Math.hypot(p[0] - x, p[1] - z) < 3)) continue; pines.push([x, z]); const k = ra(.95, 1.5); put('pine', x, z, r() * 6, k); }
  for (let n = 0; n < 90; n++) { const x = ra(-36, 36), z = ra(-34, -7.4); if (Math.abs(x) < 9.5 && z > -23) continue; put(pick(['bush', 'fern', 'fern', 'rock']), x, z, r() * 6, ra(.7, 1.2)); } for (let n = 0; n < 60; n++) { const x = ra(-9, 9), z = ra(-24, -7); if (Math.hypot(x, z - out.fire[1]) < 2.4) continue; put('tuft', x, z, r() * 6, ra(.6, 1)); }
  return out;
}
