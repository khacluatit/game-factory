// Phố núi, ải 3, sau khi thắng. Theo GD (D15 mục 10): phố dốc, mái tôn, thông, sương mỏng, ban công, cửa tiệm đóng.
// Cấm: nhà sập, vách đứng, nhà ống đồng bằng, tháp Ru. Mọi thứ nguyên vẹn, chỉ cũ và vắng.
import * as T from 'three';
import { Clay, ball, tube, ring, box, torn, detail } from './ink.js';
import { land, road } from './land.js';

const ANY = '#ff00ff', INK = '#26272c', WOOD = '#9c6b41';
/** Mẫu đồ vật; chỗ màu hồng tím sẽ được tô theo từng món. */
export function templates() {
  const t = {}; detail.k = .6; const mk = (n, f) => { const c = new Clay(); f(c); t[n] = c.geometry(); };
  mk('pine', c => { c.add(tube(.2, .34, 2.2, 8), '#80583f', { at: [0, 1, 0] }); for (const [y, r, h, col, s] of [[2.3, 1.75, 1.7, '#5f7f55', 1], [3.4, 1.45, 1.6, '#6c8d5c', 2], [4.45, 1.12, 1.5, '#7a9a63', 3], [5.4, .78, 1.5, '#88a76c', 4]]) c.add(torn(.02, r, h, 8, .5, s, 1), col, { at: [0, y, 0] }).add(new T.ConeGeometry(r * .8, h * .5, 9), '#465e45', { at: [0, y - h * .2, 0], line: 0 }); });
  mk('bush', c => { for (const [x, y, z, r, k] of [[0, .4, 0, .62, 0], [.55, .3, .1, .45, 1], [-.5, .32, .15, .48, 2], [.1, .3, .5, .42, 1]]) c.add(ball(10, 7), ['#8aa656', '#7c9a4e', '#9db565'][k], { at: [x, y, z], size: [r, r * .85, r] }); });
  mk('fern', c => { for (let i = 0; i < 7; i++) { const a = i * .9; c.add(new T.ConeGeometry(.13, 1, 4), i % 2 ? '#7f9f52' : '#93b062', { at: [Math.cos(a) * .32, .34, Math.sin(a) * .32], rot: [Math.sin(a) * .9, 0, -Math.cos(a) * .9], size: [1, 1, .4], line: .7 }); } });
  mk('tuft', c => { for (let i = 0; i < 4; i++) c.add(new T.ConeGeometry(.06, .5, 3), i % 2 ? '#8fab57' : '#a5bb68', { at: [(i - 1.5) * .11, .2, (i % 2) * .08], rot: [0, 0, (1.5 - i) * .28], line: .5 }); });
  mk('rock', c => c.add(new T.DodecahedronGeometry(.5, 0), '#a9a59b', { at: [0, .25, 0], size: [1.1, .75, .9] }));
  mk('bike', c => { for (const x of [.62, -.62]) c.add(ring(.3, .075), INK, { at: [x, .36, 0] }).add(tube(.07, .07, .14, 8), '#aaa', { at: [x, .36, 0], rot: [Math.PI / 2, 0, 0], line: 0 });
    c.add(box(.62, .34, .24, .08), ANY, { at: [-.28, .62, 0] }).add(box(.68, .12, .28, .05), INK, { at: [-.3, .86, 0], line: .6 }).add(box(.14, .72, .34, .06), ANY, { at: [.4, .66, 0], rot: [0, 0, .35] }).add(tube(.03, .03, .68, 6), '#70737a', { at: [.36, 1.1, 0], rot: [Math.PI / 2, 0, 0], line: .5 }).add(ball(8, 6), '#f4e6ae', { at: [.5, .98, 0], size: .1, line: .5 }).add(box(.5, .1, .12, .03), '#777', { at: [.1, .36, 0], line: .5 }); });
  mk('pot', c => { c.add(tube(.24, .17, .34, 8), '#b8683f', { at: [0, .17, 0], line: .7 }); for (const [x, y, z, k] of [[0, .55, 0, 0], [.14, .45, .08, 1], [-.14, .46, -.05, 1]]) c.add(ball(7, 5), k ? '#8aa656' : ANY, { at: [x, y, z], size: .17, line: .6 }); });
  mk('bench', c => { c.add(box(1.9, .13, .55, .03), WOOD, { at: [0, .48, 0] }).add(box(1.9, .4, .1, .03), WOOD, { at: [0, .84, -.27] }); for (const x of [-.75, .75]) c.add(box(.14, .48, .5, .03), '#77706a', { at: [x, .24, 0], line: .6 }); });
  mk('lamp', c => c.add(tube(.07, .11, 4.3, 8), '#5b6268', { at: [0, 2.15, 0] }).add(box(.9, .08, .08, .02), '#5b6268', { at: [.4, 4.25, 0], line: .7 }).add(new T.ConeGeometry(.34, .28, 8), '#4f6a60', { at: [.78, 4.12, 0] }).add(ball(8, 6), '#ffd27a', { at: [.78, 3.94, 0], size: .16, line: .4, kind: 7 }));
  mk('tank', c => { c.add(tube(.5, .5, 1.1, 10), '#c9cdce', { at: [0, .75, 0] }); for (const a of [.8, 2.4, 3.9, 5.5]) c.add(tube(.05, .05, .5, 5), '#7b6a58', { at: [Math.cos(a) * .36, .12, Math.sin(a) * .36], line: .5 }); });
  mk('logs', c => { for (let j = 0; j < 3; j++) for (let i = 0; i < 5 - j; i++) c.add(tube(.15, .15, 1.15, 7), (i + j) % 2 ? '#a8744a' : '#96633c', { at: [0, .16 + j * .26, (i - (4 - j) / 2) * .31], rot: [0, 0, Math.PI / 2], line: .7 }); });
  mk('gable', c => { const s = new T.Shape([new T.Vector2(-.5, 0), new T.Vector2(.5, 0), new T.Vector2(0, 1)]); const g = new T.ExtrudeGeometry(s, { depth: 1, bevelEnabled: false }); g.translate(0, 0, -.5); c.add(g, ANY); });
  mk('ring', c => { for (let i = 0; i < 9; i++) { const a = i / 9 * 6.283; c.add(ball(9, 7), i % 3 ? '#b3aeb0' : '#a39fa4', { at: [Math.cos(a) * 1.1, .15, Math.sin(a) * 1.1], rot: [0, -a, 0], size: [.3, .24, .36] }); } for (let i = 0; i < 6; i++) { const a = i / 6 * 6.283 + .3; c.add(tube(.08, .11, .95, 7), i % 2 ? '#8b4c22' : '#9c5a2b', { at: [Math.cos(a) * .4, .27, Math.sin(a) * .4], rot: [0, -a, .98] }); } });
  mk('booth', c => { // quầy phát Vòng Ru, màn hình chỉ có mắt khép sáng ngọc
    c.add(box(2.3, 1, .9, .08), '#e9e2d0', { at: [0, .5, 0] }).add(box(2.4, .1, 1, .03), '#23675f', { at: [0, 1.04, 0] }); for (const x of [-1.08, 1.08]) c.add(tube(.05, .05, 1.6, 6), '#8d98a0', { at: [x, 1.85, -.3], line: .7 });
    c.add(box(2.5, .1, 1.3, .03), '#dcd0b4', { at: [0, 2.68, 0], rot: [.1, 0, 0], kind: 4 }).add(box(.95, .7, .1, .06), '#3b4650', { at: [-.5, 1.5, -.1] }).add(box(.82, .57, .06, .04), '#1d4f49', { at: [-.5, 1.5, -.04], line: 0 });
    for (const k of [-1, 1]) c.add(ring(.11, .026, Math.PI), '#4fe3c0', { at: [-.5 + k * .19, 1.53, 0], rot: [0, 0, Math.PI], line: 0, kind: 2 });
    for (let i = 0; i < 3; i++) c.add(ring(.1, .03), '#4fe3c0', { at: [.25 + i * .3, 1.13, .15], rot: [Math.PI / 2, 0, 0], line: .4, kind: 2 }); });
  mk('slippers', c => { for (const k of [-1, 1]) c.add(new T.BoxGeometry(.13, .05, .32), ANY, { at: [k * .1, .03, 0], line: .5 }).add(box(.14, .05, .08, .02), INK, { at: [k * .1, .08, .05], line: .3 }); });
  // đồ kỷ niệm nhặt được
  mk('i_needle', c => { for (let i = 0; i < 6; i++) c.add(new T.ConeGeometry(.03, .7, 4), '#7c9a4e', { at: [Math.cos(i) * .1, .3, Math.sin(i * 2) * .1], rot: [Math.sin(i * 1.7) * .5, 0, Math.cos(i * 2.1) * .6], line: .4 }); });
  mk('i_wood', c => { for (let i = 0; i < 3; i++) c.add(tube(.07, .08, .8, 7), '#a8744a', { at: [0, .1 + (i === 2 ? .14 : 0), (i % 2 ? .1 : -.1) * (i < 2 ? 1 : 0)], rot: [0, i * .25, Math.PI / 2], line: .7 }); });
  mk('i_seed', c => c.add(box(.42, .56, .1, .03), '#f1e3bd', { at: [0, .3, 0] }).add(ball(8, 6), '#c8402c', { at: [0, .34, .07], size: [.1, .1, .03], line: .4 }).add(box(.14, .05, .03, .01), '#7c9a4e', { at: [0, .2, .07], line: 0 }));
  mk('i_photo', c => c.add(box(.6, .5, .04, .02), '#fdf6e3', { at: [0, .3, 0], rot: [-.2, 0, 0] }).add(box(.48, .32, .03, .01), '#8fa9ba', { at: [0, .33, .03], rot: [-.2, 0, 0], line: .3 }).add(ball(7, 5), '#e3a48d', { at: [0, .32, .06], size: [.08, .1, .02], line: 0 }));
  mk('i_card', c => c.add(box(.7, .44, .04, .02), '#eadcb8', { at: [0, .28, 0], rot: [-.25, 0, .08] }).add(box(.13, .13, .03, .01), '#c8402c', { at: [.22, .38, .01], rot: [-.25, 0, .08], line: .3 }).add(box(.3, .025, .03, .01), '#6d7075', { at: [-.12, .28, .03], rot: [-.25, 0, .08], line: 0 }));
  mk('i_tin', c => { c.add(tube(.2, .2, .42, 12), '#c9cdce', { at: [0, .22, 0] }); for (const y of [.1, .22, .34]) c.add(ring(.2, .012), '#8d9598', { at: [0, y, 0], rot: [Math.PI / 2, 0, 0], line: 0 }); });
  detail.k = 1; return t;
}
export const ITEMS = ['i_needle', 'i_wood', 'i_seed', 'i_photo', 'i_card', 'i_tin'];
export const SIGNS = [['TẠP HÓA', '#4f7a42', '#fdf6e3'], ['PHỞ NÚI', '#c8402c', '#fdf0c8'], ['SỬA XE', '#e9b93c', '#26272c'], ['MAY ĐO', '#d98c9a', '#3a2230'], ['BÁNH MÌ', '#e0762c', '#fff3cf'], ['NHÀ THUỐC', '#f3ecd8', '#2f7d54'], ['RAU CỦ', '#7c9a4e', '#fdf6e3'], ['CẮT TÓC', '#3f7f8f', '#fdf6e3'], ['NHÀ NGHỈ', '#2d3a5c', '#ffd98a'], ['CHĂN LEN', '#7a5c99', '#fdf6e3'], ['VÒNG RU', '#23675f', '#8ff0da'], ['TUẦN NGỦ BÙ', '#e9e2d0', '#23675f'], ['TIỆM GIÀY', '#8a5a3a', '#fdf0c8'], ['ĐÈN PIN', '#f1cf5b', '#26272c'], ['HẠT GIỐNG', '#5b7a3c', '#fdf6e3'], ['TIỆM ẢNH', '#5b7486', '#fdf6e3']];

/** Cảnh gồm: hộp, đồ vật, tấm chữ, vật cản, đèn, chỗ để đồ kỷ niệm. */
export function make() {
  let s = 4711; const r = () => (s = s * 16807 % 2147483647) / 2147483647, ra = (a, b) => a + r() * (b - a), pick = a => a[r() * a.length | 0];
  const out = { boxes: [], props: [], signs: [], solids: [], lamps: [], spots: [], tall: [], fire: [road(-1) - .4, -1.5], start: [road(9) + 1, 9] };
  const bx = (w, h, d, col, p, o = {}) => out.boxes.push({ w, h, d, col, x: p[0], y: p[1] + h / 2, z: p[2], rx: 0, ry: 0, rz: 0, line: 1, kind: 0, ...o });
  const put = (n, x, z, ry = 0, s = 1, tint = '#fff', dy = 0) => out.props.push({ n, x, y: land(x, z) + dy, z, ry, s: Array.isArray(s) ? s : [s, s, s], tint });
  const solid = (x, z, hw, hd, a = 0) => out.solids.push([x, z, hw, hd, a]);

  /** Nhà phố núi: một hoặc hai tầng, vách gỗ hoặc vữa, mái tôn hai dốc, cửa gỗ xếp đóng kín. */
  function house(x, z, a, w, d, fl, o) {
    const c = Math.cos(a), sn = Math.sin(a), at = (lx, lz) => [x + lx * c + lz * sn, z - lx * sn + lz * c], fx = at(0, .8), base = land(...fx) + .12, L = (lx, y, lz) => { const p = at(lx, lz); return [p[0], base + y, p[1]]; };
    const B = (w, h, d, col, lx, y, lz, q = {}) => bx(w, h, d, col, L(lx, y, lz), { ...q, ry: a + (q.ry || 0) }), P = (n, lx, y, lz, ry = 0, s = 1, tint = '#fff') => { const p = L(lx, y, lz); out.props.push({ n, x: p[0], y: p[1], z: p[2], ry: a + ry, s: Array.isArray(s) ? s : [s, s, s], tint }); };
    const col = o.col, trim = o.trim, roof = o.roof, H = fl * 2.75 + .15, wood = o.wood, dz = -d / 2, ctr = at(0, dz); solid(ctr[0], ctr[1], w / 2 + .05, d / 2 + .05, a);
    B(w + .5, 4, d + .5, '#a8a092', 0, -3.95, dz); for (let i = 0; i < 7; i++) B(ra(.5, .9), .26, .06, i % 2 ? '#bdb5a6' : '#968f83', ra(-w / 2, w / 2), -.34, .27, { line: .5 });
    B(w, H, d, col, 0, 0, dz); if (wood) for (let y = .45; y < H - .1; y += .45) { B(w + .02, .035, d + .02, '#5d4230', 0, y, dz, { line: 0 }); } else B(w + .05, .5, d + .05, trim, 0, 0, dz, { line: .7 });
    for (const k of [-1, 1]) for (const q of [0, -d]) B(.2, H, .2, trim, k * (w / 2), 0, q, { line: .7 });
    // mái tôn: hai tấm nghiêng có gân, diềm gỗ
    const rise = o.rise, over = .65, tallAt = out.tall.push([ctr[0], ctr[1], w / 2 + .75, d / 2 + .75, a, base + H + rise + .2]), half = (o.front ? w : d) / 2 + over, len = Math.hypot(half, rise * half / (half - over)), ang = Math.atan2(rise, half - over), run = (o.front ? d : w) + 1.3, tip = H + rise;
    if (o.front) P('gable', 0, H, dz, 0, [w, rise, d], col); else P('gable', 0, H, dz, Math.PI / 2, [d, rise, w], col);
    for (const k of [-1, 1]) { const my = tip - Math.sin(ang) * len / 2 + .02, mo = Math.cos(ang) * len / 2;
      const slab = (wd, h, dp, cl, along, up, q) => o.front ? B(dp, h, wd, cl, k * mo + up * Math.sin(ang) * k, my + up, dz + along, { ...q, rz: -k * ang }) : B(wd, h, dp, cl, along, my + up, dz + k * mo + up * Math.sin(ang) * k, { ...q, rx: k * ang });
      slab(run, .1, len, roof, 0, 0, {}); const n = Math.round(run / .55); for (let i = 0; i <= n; i++) slab(.07, .07, len, o.rib, (i / n - .5) * (run - .1), .07, { line: .35 }); const m0 = ra(-run / 3, run / 3); for (let i = 0; i < 5; i++) slab(.4, .05, ra(.25, .7), i % 2 ? '#8aa062' : '#9bb06c', m0 + (i - 2) * .42, .07, { line: .25 }); }
    o.front ? B(.34, .14, run + .05, o.rib, 0, tip - .02, dz) : B(run + .05, .14, .34, o.rib, 0, tip - .02, dz);
    // tầng trệt: cửa gỗ xếp đóng, một ngọn đèn quán
    const dw = Math.min(w - 1.6, 3.4), n = Math.round(dw / .55), dx = o.shop ? 0 : -w * .18; B(dw + .25, 2.35, .1, trim, dx, 0, .04, { line: .8 }); for (let i = 0; i < n; i++) B(dw / n - .05, 2.15, .12, i % 2 ? o.door : o.door2, dx + (i - (n - 1) / 2) * dw / n, .05, .07, { line: .6 }); B(.1, .16, .1, '#d9b75a', dx, 1.05, .16, { line: .4 });
    if (!o.shop) { B(1.1, 1.1, .1, trim, w * .3, 1, .04, { line: .7 }); for (const k of [-1, 1]) B(.46, .95, .1, o.door, w * .3 + k * .25, 1.07, .08, { line: .6 }); }
    if (o.lit) { B(.42, .3, .34, '#ffd27a', dx + dw / 2 + .32, 2, .2, { kind: 7, line: .7 }); B(.5, .08, .42, '#4f6a60', dx + dw / 2 + .32, 2.3, .2, { line: .7 }); const p = L(dx + dw / 2 + .32, 2, .7); out.lamps.push([p[0], p[1], p[2], 7]); }
    if (o.shop) { B(w - .6, .78, .1, '#5b5148', 0, 2.16, 1.42); const p = L(0, 2.55, 1.485); out.signs.push([p[0], p[1], p[2], Math.min(w - .8, 4.2), .66, a, o.sign]); }
    B(w - .1, .07, 1.25, roof, 0, 2.36, .75, { rx: .17, line: .8 }); for (const k of [-1, 1]) B(.09, 2.3, .09, WOOD, k * (w / 2 - .3), 0, 1.25, { line: .6 });
    P('slippers', dx + .6, 0, .55, ra(-.1, .1), 1, pick(['#c8402c', '#3f7f8f', '#e9b93c'])); if (r() < .7) P('pot', -w / 2 + .5, 0, .6, 0, 1, pick(['#e36f6f', '#f0c04a', '#f3ecd8'])); if (r() < .6) P('pot', w / 2 - .5, 0, .6, 0, 1.1, pick(['#e36f6f', '#f0c04a', '#b58fd0']));
    // tầng hai: ban công gỗ, cửa sổ chớp
    if (fl > 1) { const y = 2.95; B(w - .2, .13, 1.15, WOOD, 0, y - .1, .55); for (const q of [.55, .9]) B(w - .2, .08, .08, trim, 0, y + q, 1.08, { line: .6 }); const m = Math.round(w / .5); for (let i = 0; i <= m; i++) B(.07, .9, .07, trim, (i / m - .5) * (w - .3), y, 1.08, { line: .4 }); for (const k of [-1, 1]) B(.07, .08, 1.05, trim, k * (w / 2 - .14), y + .9, .55, { line: .5 });
      const g = r() < .3 ? 7 : 0; for (const k of [-1, 1]) { B(1.05, 1.35, .1, trim, k * w * .24, y + .35, .04, { line: .7 }); B(.85, 1.15, .13, g ? '#ffc46a' : '#4d5f6a', k * w * .24, y + .45, .04, { line: .5, kind: g }); B(.05, 1.15, .18, trim, k * w * .24, y + .45, .04, { line: 0 }); for (const q of [-1, 1]) B(.4, 1.25, .07, o.door, k * w * .24 + q * .74, y + .4, .1, { ry: -q * .35, line: .6 }); }
      for (let i = 0; i < 3; i++) P('pot', ra(-w / 2 + .5, w / 2 - .5), y + .03, .85, 0, .8, pick(['#e36f6f', '#f0c04a', '#f3ecd8'])); if (r() < .5) { B(w * .5, .03, .03, INK, 0, y + 1.75, .8, { line: 0 }); for (let i = 0; i < 3; i++) B(.5, ra(.5, .75), .05, pick(['#e3a48d', '#fdf6e3', '#99b6cd', '#e9c56b']), (i - 1) * .62, y + 1.05, .8, { line: .6 }); } }
    for (const k of [-1, 1]) { const g = r() < .25 ? 7 : 0; B(.1, 1.05, 1.1, trim, k * (w / 2), 1.05, dz - .2, { line: .7 }); B(.14, .85, .9, g ? '#ffc46a' : '#4d5f6a', k * (w / 2), 1.15, dz - .2, { line: .5, kind: g }); }
    if (r() < .6) { const k = pick([-1, 1]); P('logs', k * (w / 2 + .5), 0, dz + 1, Math.PI / 2, 1); } if (r() < .5) P('tank', w * .3, 0, -d - 1, 0, 1); if (o.pipe) { B(.2, 1.3, .2, '#8a8580', w * .28, tip - .7, dz - d * .2, { line: .7 }); B(.34, .09, .34, '#6d6862', w * .28, tip + .6, dz - d * .2, { line: .6 }); }
    if (r() < .6) { const x0 = pick([-1, 1]) * (w / 2 - .5); for (let i = 0; i < 4; i++) B(ra(.35, .6), ra(.7, 1.9), .12, pick(['#7c9a4e', '#8aa656', '#6c8a45']), x0 + (i - 1.5) * .3 * -Math.sign(x0), H - ra(1.4, 2.1), .1, { line: .6 }); }
  }
  // Hai dãy nhà men theo phố, chừa sân giữa và lối rừng bên phải
  const walls = [['#e6cf96', '#8b5e3c', 0], ['#a87b52', '#5d4230', 1], ['#9fc0b4', '#f3ead2', 0], ['#dba58c', '#f3ead2', 0], ['#8c9fae', '#f3ead2', 1], ['#e9e0c6', '#4f7a6a', 0], ['#b98a5e', '#f3ead2', 1]], roofs = [['#a9553c', '#8a4330'], ['#6f8f8a', '#587570'], ['#8a97a3', '#6e7b87'], ['#b8863f', '#96692d'], ['#7d8a5c', '#647046']];
  const plan = [ // bên, z, rộng, sâu, tầng, đầu hồi ra phố
    [-1, 35, 6.4, 6, 1, 1], [-1, 26.5, 7, 6.4, 2, 0], [-1, 18, 6, 6, 1, 0], [-1, -17.5, 6.6, 6.4, 2, 1], [-1, -26, 7, 6, 1, 0], [-1, -35, 6.4, 6.4, 2, 0], [-1, -44, 6.6, 6, 1, 1],
    [1, 38, 6.6, 6, 2, 0], [1, 29.5, 6.2, 6, 1, 1], [1, 21, 7.2, 6.4, 2, 0], [1, 13, 5.8, 6, 1, 1], [1, -15.5, 7, 6.2, 1, 0], [1, -24, 6.4, 6.4, 2, 1], [1, -32.5, 6.6, 6, 1, 0], [1, -41.5, 7, 6.2, 2, 0]];
  plan.forEach(([k, z, w, d, fl, front], i) => { const [col, trim, wood] = walls[i * 3 % 7], [roof, rib] = roofs[i * 2 % 5], slope = Math.cos(z * .055) * .198; const x = road(z) + k * 6.1; house(x, z, -k * Math.PI / 2 + Math.atan(slope), w, d, fl, { col, trim, wood, roof, rib, rise: front ? 1.9 : 1.6, front, shop: i % 4 !== 2, lit: i % 2 === 0 || Math.abs(z) < 22, sign: [0, 1, 0, 2, 3, 4, 0, 5, 6, 7, 0, 12, 13, 14, 0][i], door: ['#8a5a3a', '#4f7a6a', '#a3634c', '#5b7486'][i % 4], door2: ['#9c6b47', '#5d8a79', '#b47259', '#6b8596'][i % 4], pipe: i % 3 === 0 }); });
  // Dãy nhà nhỏ trông ra sân, phía trái
  house(road(-1) - 13.4, 4.2, Math.PI / 2, 6.4, 6, 2, { col: '#e9e0c6', trim: '#8b5e3c', wood: 0, roof: '#a9553c', rib: '#8a4330', rise: 1.6, front: 0, shop: 1, lit: 1, sign: 8, door: '#4f7a6a', door2: '#5d8a79', pipe: 1 });
  house(road(-1) - 13.4, -5.2, Math.PI / 2, 7, 6, 1, { col: '#a87b52', trim: '#5d4230', wood: 1, roof: '#6f8f8a', rib: '#587570', rise: 1.9, front: 1, shop: 1, lit: 1, sign: 15, door: '#a3634c', door2: '#b47259', pipe: 0 });
  // Sân: lửa đã nhóm, ghế, quầy Vòng Ru, băng rôn Tuần Ngủ Bù
  const [fx, fz] = out.fire; put('ring', fx, fz, 0, 1.1); solid(fx, fz, 1.15, 1.15); for (const [a, q] of [[.4, 3.6], [2.6, 3.7], [4.4, 3.5]]) { const x = fx + Math.cos(a) * q, z = fz + Math.sin(a) * q; put('bench', x, z, -a - Math.PI / 2, 1); solid(x, z, .95, .35, -a - Math.PI / 2); }
  { const x = road(-9) + 5.4, z = -8.4; put('booth', x, z, -.5, 1.05); solid(x, z, 1.3, .6, -.5); const a = -.5; out.signs.push([x + Math.sin(a) * .62, land(x, z) + .55, z + Math.cos(a) * .62, 1.9, .5, a, 10]); }
  for (const k of [-1, 1]) { const z = 11.2, x = road(z) + k * 4.5; bx(.2, 6.2, .2, '#8a6a4a', [x, land(x, z) - .3, z]); solid(x, z, .15, .15); } { const z = 11.2, x = road(z), y = land(x, z) + 4.9; bx(8.8, 1.25, .06, '#e9e2d0', [x, y - .62, z]); out.signs.push([x, y, z + .05, 8, 1.1, 0, 11], [x, y, z - .05, 8, 1.1, Math.PI, 11]); }
  // Cột điện thẳng hàng một bên, dây chùng nhẹ
  let prev = null; for (let z = 40; z > -52; z -= 15) { const x = road(z) - 4.7, y = land(x, z), zz = Math.abs(z + 5) < 3 ? z - 4 : z; const X = Math.abs(zz) < 12 ? road(zz) - 9.3 : x, Y = land(X, zz); bx(.24, 7.4, .24, '#8a6a4a', [X, Y - .2, zz]); bx(1.5, .12, .12, '#77583c', [X, Y + 6.5, zz]); solid(X, zz, .2, .2); if (prev) for (let w = 0; w < 3; w++) for (let q = 0; q < 6; q++) { const f = t => [prev[0] + (X - prev[0]) * t + (w - 1) * .6, prev[1] + (Y - prev[1]) * t + 6.62 - 3 * t * (1 - t), prev[2] + (zz - prev[2]) * t], A = f(q / 6), C = f((q + 1) / 6), dx = C[0] - A[0], dy = C[1] - A[1], dz = C[2] - A[2], l = Math.hypot(dx, dy, dz); bx(.025, .025, l, INK, [(A[0] + C[0]) / 2, (A[1] + C[1]) / 2 - .0125, (A[2] + C[2]) / 2], { ry: Math.atan2(dx, dz), rx: -Math.asin(dy / l), line: .08 }); } prev = [X, Y, zz]; }
  for (const [z, k] of [[31, 1], [15.5, -1], [-12.2, 1], [-21, -1], [-37, 1]]) { const x = road(z) + k * 4.35; put('lamp', x, z, k > 0 ? Math.PI : 0, 1); solid(x, z, .15, .15); const p = x - k * .78; out.lamps.push([p, land(x, z) + 3.7, z, 9]); }
  // Xe máy dựng ngay ngắn
  for (const [z, k, n] of [[23.5, -1, 2], [34, 1, 2], [-21.5, 1, 3], [-30, -1, 2], [6.5, -2.55, 3]]) for (let i = 0; i < n; i++) { const zz = z + i * .95, x = road(zz) + k * 4.1; put('bike', x, zz, .15 + (k < 0 ? Math.PI : 0), 1, pick(['#c8402c', '#3f7f8f', '#e9e0cc', '#4f7a42'])); solid(x, zz, .8, .32, .15); }
  // Lối rừng bên phải: hàng rào gỗ hai bên
  for (const k of [-1, 1]) for (let i = 0; i < 9; i++) { const x = road(0) + 10.5 + i * 2.3, z = 1 + k * 3.1 + Math.sin(i * .7) * .3, y = land(x, z); bx(.16, 1.15, .16, WOOD, [x, y - .15, z], { rz: ra(-.05, .05) }); if (i < 8) for (const h of [.4, .8]) { const y2 = land(x + 2.3, 1 + k * 3.1 + Math.sin((i + 1) * .7) * .3); bx(2.3, .1, .07, '#b07d4d', [x + 1.15, (y + y2) / 2 + h, z], { rz: Math.atan2(y2 - y, 2.3), line: .7 }); } solid(x + 1.15, z, 1.2, .12); }
  // Thông, bụi, cỏ: rừng phủ hai sườn, cỏ mọc kẽ đường
  const free = (x, z, q) => out.solids.every(([a, b, hw, hd, t]) => { const dx = x - a, dz = z - b, c = Math.cos(t), n = Math.sin(t); return Math.abs(dx * c - dz * n) > hw + q || Math.abs(dx * n + dz * c) > hd + q; }), lane = (x, z) => x > road(0) && Math.abs(z - 1) < 2.9 && x < road(0) + 40, yard = (x, z) => Math.hypot((x - road(-1) + 1.5) / 10.2, (z + .6) / 10.2) < 1;
  const pines = []; for (let i = 0; i < 1500 && pines.length < 120; i++) { const x = ra(-44, 44), z = ra(-50, 44), q = Math.abs(x - road(z)); if (q < 9 || lane(x, z) || yard(x, z) || !free(x, z, 1.5) || pines.some(p => Math.hypot(p[0] - x, p[1] - z) < (q > 24 ? 2.9 : 3.6))) continue; pines.push([x, z]); const k = ra(1, 1.55); put('pine', x, z, r() * 6, k); solid(x, z, .35, .35); out.tall.push([x, z, k, k, 0, land(x, z) + 6.1 * k]); }
  for (let i = 0, n = 0; i < 900 && n < 110; i++) { const x = ra(-40, 40), z = ra(-48, 42), q = Math.abs(x - road(z)); if (q < 4.9 || lane(x, z) || (yard(x, z) && q < 9) || !free(x, z, .7)) continue; n++; put(pick(['bush', 'fern', 'fern', 'rock']), x, z, r() * 6, ra(.7, 1.2)); }
  for (let i = 0, n = 0; i < 900 && n < 170; i++) { const z = ra(-48, 42), x = road(z) + ra(-11, 11); if (!free(x, z, .15)) continue; const q = Math.abs(x - road(z)); if (q < 2.9 && r() < .75) continue; n++; put('tuft', x, z, r() * 6, ra(.7, 1.2)); }
  for (let i = 0; i < 240; i++) { const z = ra(-48, 42), x = road(z) + ra(-9, 9); if (free(x, z, .1)) bx(ra(.12, .3), .025, ra(.05, .1), pick(['#a8803f', '#b98f4a', '#8a6a3a', '#c9a25a']), [x, land(x, z) + .02, z], { ry: r() * 6, line: .25 }); } // lá thông khô
  // Sáu món kỷ niệm, mỗi món ở nơi hợp chuyện
  const near = (x, z) => { for (let q = 0; q < 4; q += .3) for (let a = 0; a < 6.3; a += .5) if (free(x + Math.cos(a) * q, z + Math.sin(a) * q, .75)) return [x + Math.cos(a) * q, z + Math.sin(a) * q]; return [x, z]; };
  [[road(0) + 24, 1], [road(-26) - 3.2, -30], [road(21) + 3, 24.6], [road(0) - 8.6, -.4], [road(37) - 2.6, 38.6], [road(-45) + 2.4, -45.5]].forEach(p => out.spots.push(near(...p)));
  return out;
}
