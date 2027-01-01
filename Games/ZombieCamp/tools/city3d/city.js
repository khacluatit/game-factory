// Máy dựng phố: một con số (seed) cho ra một khu phố. Mọi thứ ghép từ khối hộp và vài mẫu đồ vật.
import * as T from 'three';
import { Clay, ball, tube, ring, box, detail } from './ink.js';

export const BLOCKS = 4, PITCH = 35, HALF = BLOCKS * PITCH / 2 + 5; // 4 x 4 khối phố, tim đường cách nhau 35
const unit = new T.BoxGeometry(1, 1, 1), M = new T.Matrix4(), N3 = new T.Matrix3(), V = new T.Vector3(), Q = new T.Quaternion(), E = new T.Euler(), S = new T.Vector3(), tmpC = new T.Color(), cache = new Map();
const rgb = c => { let v = cache.get(c); if (!v) { tmpC.set(c); cache.set(c, v = [tmpC.r, tmpC.g, tmpC.b]); } return v; };

/** Gộp thật nhiều khối vào một lưới, nhanh hơn Clay vì không dò điểm trùng. */
export class Brick {
  constructor() { this.P = []; this.N = []; this.R = []; this.C = []; this.K = []; this.I = []; this.n = 0; }
  /** Hộp w*h*d, đáy ở y. */
  box(w, h, d, col, x, y, z, { rx = 0, ry = 0, rz = 0, line = 1, kind = 0 } = {}) {
    const p = unit.attributes.position.array, n = unit.attributes.normal.array, c = rgb(col), o = this.n;
    M.compose(V.set(x, y + h / 2, z), Q.setFromEuler(E.set(rx, ry, rz, 'YXZ')), S.set(1, 1, 1)); const e = M.elements;
    for (let i = 0; i < 24; i++) {
      const a = p[i * 3], b = p[i * 3 + 1], q = p[i * 3 + 2], X = a * w, Y = b * h, Z = q * d, nx = n[i * 3], ny = n[i * 3 + 1], nz = n[i * 3 + 2], k = 1.1547;
      this.P.push(e[0] * X + e[4] * Y + e[8] * Z + e[12], e[1] * X + e[5] * Y + e[9] * Z + e[13], e[2] * X + e[6] * Y + e[10] * Z + e[14]);
      this.N.push(e[0] * nx + e[4] * ny + e[8] * nz, e[1] * nx + e[5] * ny + e[9] * nz, e[2] * nx + e[6] * ny + e[10] * nz);
      this.R.push((e[0] * a + e[4] * b + e[8] * q) * k, (e[1] * a + e[5] * b + e[9] * q) * k, (e[2] * a + e[6] * b + e[10] * q) * k);
      this.C.push(c[0], c[1], c[2]); this.K.push(line, kind);
    }
    for (const i of unit.index.array) this.I.push(i + o); this.n += 24; return this;
  }
  /** Chép một mẫu đồ vật vào. */
  put(g, x, y, z, ry = 0, s = 1, tint = null, rx = 0, rz = 0) {
    const a = g.attributes, m = a.position.count, o = this.n, c = tint && rgb(tint);
    M.compose(V.set(x, y, z), Q.setFromEuler(E.set(rx, ry, rz, 'YXZ')), S.set(s, s, s)); N3.setFromMatrix4(M);
    for (let i = 0; i < m; i++) {
      V.fromBufferAttribute(a.position, i).applyMatrix4(M); this.P.push(V.x, V.y, V.z);
      V.fromBufferAttribute(a.normal, i).applyMatrix3(N3).normalize(); this.N.push(V.x, V.y, V.z);
      V.fromBufferAttribute(a.rim, i).applyMatrix3(N3).normalize(); this.R.push(V.x, V.y, V.z);
      const t = c && a.color.getX(i) > .9 && a.color.getZ(i) > .9 && a.color.getY(i) < .1; // màu hồng tím là chỗ chờ tô
      if (t) this.C.push(c[0], c[1], c[2]); else this.C.push(a.color.getX(i), a.color.getY(i), a.color.getZ(i));
      this.K.push(a.kind.getX(i), a.kind.getY(i));
    }
    for (const i of g.index.array) this.I.push(i + o); this.n += m; return this;
  }
  geometry() {
    const G = new T.BufferGeometry(), a = (k, v, n) => G.setAttribute(k, new T.BufferAttribute(new Float32Array(v), n));
    a('position', this.P, 3); a('normal', this.N, 3); a('rim', this.R, 3); a('color', this.C, 3); a('kind', this.K, 2); G.setIndex(new T.BufferAttribute(new Uint32Array(this.I), 1));
    G.computeBoundingSphere(); G.boundingSphere.radius += 7; return G;
  }
}

// ---- Mẫu đồ vật, dựng một lần rồi chép đi khắp phố
const ANY = '#ff00ff', INK = '#26272c';
function templates() {
  const t = {};
  { const c = new Clay(); // ô tô chết máy, đầu xe về +x
    c.add(box(4.1, .72, 1.8, .2), ANY, { at: [0, .74, 0] }).add(box(1.75, .14, 1.45, .06), ANY, { at: [-.35, 1.78, 0] }).add(box(2.15, .6, 1.5, .1), '#4a6068', { at: [-.3, 1.4, 0], line: .8 });
    for (const x of [-1.3, -.35, .66]) c.add(box(.12, .68, 1.56, .03), ANY, { at: [x, 1.4, 0], rot: [0, 0, x > .5 ? .22 : x < -1 ? -.2 : 0], line: .3 }); // khung kính
    c.add(box(1, .03, .1, .01), '#dfe9ea', { at: [.79, 1.42, .2], rot: [0, 0, -1.2], line: 0 }).add(box(.03, .04, 1.5, .01), INK, { at: [1.5, 1.11, 0], line: .2 });
    c.add(box(.2, .22, 1.6, .05), '#8b8c8f', { at: [2.06, .5, 0], line: .5 }).add(box(.2, .22, 1.6, .05), '#8b8c8f', { at: [-2.06, .5, 0], line: .5 });
    for (const x of [1.25, -1.3]) for (const z of [.86, -.86]) c.add(tube(.4, .4, .24, 14), INK, { at: [x, .4, z], rot: [Math.PI / 2, 0, 0] }).add(tube(.19, .19, .27, 10), '#a9a9a6', { at: [x, .4, z], rot: [Math.PI / 2, 0, 0], line: 0 });
    for (const z of [.6, -.6]) c.add(ball(8, 6), '#f4e6ae', { at: [2.05, .84, z], size: [.06, .13, .2], line: .4 });
    c.add(box(.5, .05, .7, .02), '#8a4f33', { at: [.9, 1.17, .3], line: 0 }); t.car = c.geometry(); }
  { const c = new Clay(); // xe máy
    for (const x of [.62, -.62]) c.add(ring(.3, .075), INK, { at: [x, .36, 0] }).add(tube(.07, .07, .14, 8), '#aaa', { at: [x, .36, 0], rot: [Math.PI / 2, 0, 0], line: 0 });
    c.add(box(.62, .34, .24, .08), ANY, { at: [-.28, .62, 0] }).add(box(.68, .12, .28, .05), INK, { at: [-.3, .86, 0], line: .6 }).add(box(.14, .72, .34, .06), ANY, { at: [.4, .66, 0], rot: [0, 0, .35] }).add(tube(.03, .03, .68, 6), '#70737a', { at: [.36, 1.1, 0], rot: [Math.PI / 2, 0, 0], line: .5 }).add(ball(8, 6), '#f4e6ae', { at: [.5, .98, 0], size: .1, line: .5 }).add(box(.5, .1, .12, .03), '#777', { at: [.1, .36, 0], line: .5 }); t.bike = c.geometry(); }
  { const c = new Clay(); c.add(tube(.42, .4, 1.05, 12), '#a5522f', { at: [0, .53, 0] }); for (const y of [.3, .72]) c.add(ring(.42, .035), '#7c3a20', { at: [0, y, 0], rot: [Math.PI / 2, 0, 0], line: .4 }); c.add(ball(10, 6), '#ff8a1c', { at: [0, 1.04, 0], size: [.36, .1, .36], line: 0, kind: 2 }); t.barrel = c.geometry(); }
  { const c = new Clay(); // cây phố
    c.add(tube(.17, .28, 2.6, 8), '#8a5f43', { at: [0, 1.3, 0] }).add(tube(.07, .12, 1.3, 6), '#8a5f43', { at: [.4, 2.5, 0], rot: [0, 0, -.75] });
    for (const [x, y, z, r, k] of [[0, 3.7, 0, 1.35, 0], [1, 3.2, .3, .95, 1], [-.95, 3.25, -.2, 1, 2], [.1, 3.1, .95, .85, 1], [0, 3.3, -.95, .85, 2]]) c.add(ball(10, 7), ['#9db565', '#8aa656', '#7c9a4e'][k], { at: [x, y, z], size: [r, r * .8, r] }); t.tree = c.geometry(); }
  { const c = new Clay(); c.add(tube(.14, .26, 3, 7), '#7d6350', { at: [0, 1.5, 0] }); for (let i = 0; i < 6; i++) { const a = i * 1.15, l = 1.2 + (i % 3) * .4; c.add(tube(.03, .1, l, 5), '#7d6350', { at: [Math.cos(a) * l * .33, 2.5 + i * .16 + l * .3, Math.sin(a) * l * .33], rot: [Math.sin(a) * .8, 0, -Math.cos(a) * .8], line: .8 }); } t.dead = c.geometry(); }
  { const c = new Clay(); c.add(tube(.62, .62, 1.5, 12), '#c9cdce', { at: [0, 0, 0], rot: [0, 0, Math.PI / 2] }); for (const x of [.5, 0, -.5]) c.add(ring(.63, .03), '#9ca3a6', { at: [x, 0, 0], rot: [0, Math.PI / 2, 0], line: 0 }); for (const x of [.5, -.5]) c.add(box(.1, .7, 1, .03), '#7b6a58', { at: [x, -.72, 0], line: .6 }); t.tank = c.geometry(); }
  { const c = new Clay(); for (let j = 0; j < 3; j++) for (let i = 0; i < 4 - j; i++) c.add(ball(9, 6), (i + j) % 2 ? '#c9b083' : '#b99e70', { at: [(i - (3 - j) / 2) * .72, .17 + j * .29, 0], size: [.4, .18, .3] }); t.bags = c.geometry(); }
  { const c = new Clay(); c.add(box(1, .85, .85, .05), '#d8953f', { at: [0, .43, 0] }); for (const x of [-.34, .34]) c.add(box(.13, .9, .9, .02), '#a8652a', { at: [x, .44, 0], line: .4 }); c.add(box(.34, .26, .06, .03), '#fdf6e3', { at: [0, .48, .45], line: .5 }); t.crate = c.geometry(); }
  { const c = new Clay(); // sạp chợ
    for (const x of [-1.2, 1.2]) for (const z of [-.8, .8]) c.add(tube(.05, .05, 2.3, 6), '#8a5a3c', { at: [x, 1.15, z], line: .7 });
    c.add(box(2.9, .1, 2.1, .03), '#dcd0b4', { at: [0, 2.35, 0], rot: [.16, 0, 0], kind: 4 }).add(box(2.5, .12, 1.3, .03), '#b98149', { at: [0, .85, .1] }).add(box(2.4, .75, .1, .03), '#95602f', { at: [0, .45, .65], line: .5 });
    for (let i = 0; i < 5; i++) c.add(ball(8, 6), ['#d2562f', '#e0b040', '#7c9a4e'][i % 3], { at: [-.9 + i * .45, 1.0, .1 + (i % 2) * .25], size: [.2, .15, .2], line: .5 }); t.stall = c.geometry(); }
  { const c = new Clay(); // xe buýt
    c.add(box(8.4, 2.3, 2.3, .22), ANY, { at: [0, 1.62, 0] }).add(box(8.44, .8, 2.36, .08), '#52666f', { at: [0, 2.05, 0], line: 0 }).add(box(8.46, .16, 2.38, .05), '#f2e6c8', { at: [0, 1.25, 0], line: 0 });
    for (let i = 0; i < 7; i++) c.add(box(.14, .84, 2.4, .02), ANY, { at: [-3.3 + i * 1.1, 2.05, 0], line: 0 });
    for (const x of [2.7, -2.6]) for (const z of [1.1, -1.1]) c.add(tube(.5, .5, .3, 14), INK, { at: [x, .5, z], rot: [Math.PI / 2, 0, 0] }); t.bus = c.geometry(); }
  { const c = new Clay(); // ghế đá
    c.add(box(1.9, .16, .6, .04), '#cfc7b6', { at: [0, .5, 0] }).add(box(1.9, .5, .12, .04), '#cfc7b6', { at: [0, .85, -.28] }); for (const x of [-.7, .7]) c.add(box(.2, .45, .5, .03), '#aaa294', { at: [x, .22, 0], line: .6 }); t.bench = c.geometry(); }
  return t;
}
detail.k = .6; export const TPL = templates(); detail.k = 1;

// ---- Biển hiệu: một tấm ảnh chung, vẽ bằng chữ viết tay
const SIGNS = [['PHỞ ĐÊM', '#c8402c', '#fdf0c8'], ['SỬA XE', '#e9b93c', '#26272c'], ['CẮT TÓC', '#3f7f8f', '#fdf6e3'], ['TẠP HÓA', '#4f7a42', '#fdf6e3'], ['CÀ PHÊ', '#6b4128', '#f5d99a'], ['CHĂN GA GỐI', '#7a5c99', '#fdf6e3'], ['NHÀ THUỐC', '#f3ecd8', '#2f7d54'], ['BÁNH MÌ', '#e0762c', '#fff3cf'], ['VÒNG RU 0Đ', '#23675f', '#8ff0da'], ['KHÁCH SẠN', '#a83226', '#ffe2a0'], ['IN ẤN PHOTO', '#f3ecd8', '#26488c'], ['ĐIỆN NƯỚC', '#35578c', '#ffe27a'], ['CƠM TẤM', '#f1cf5b', '#a83226'], ['MAY ĐO', '#d98c9a', '#3a2230'], ['NHÀ NGHỈ', '#2d3a5c', '#ffd98a'], ['ĐÃ NGỦ', '#f3ecd8', '#26272c']];
function signAtlas() {
  const c = Object.assign(document.createElement('canvas'), { width: 1024, height: 1024 }), g = c.getContext('2d'); g.textAlign = 'center'; g.textBaseline = 'middle';
  SIGNS.forEach(([s, bg, fg], i) => { const x = i % 2 * 512, y = (i >> 1) * 128; g.fillStyle = bg; g.fillRect(x, y, 512, 128); g.strokeStyle = fg; g.lineWidth = 5; g.strokeRect(x + 12, y + 12, 488, 104); g.fillStyle = fg; g.font = "700 76px 'Baloo 2', system-ui, sans-serif"; g.fillText(s, x + 256, y + 70, 460); });
  const t = new T.CanvasTexture(c); t.colorSpace = T.SRGBColorSpace; t.anisotropy = 8; return t;
}

const SKINS = {
  ngu: { walls: ['#e9c56b', '#96c4b4', '#e3a48d', '#eee0bb', '#99b6cd', '#d3c6ad', '#d98e6b', '#c3cf9a'], ruin: .26, vine: .18, snow: 0, tree: .8 },
  reu: { walls: ['#c9bd80', '#8fae93', '#c49a7f', '#cfc9a0', '#8ea59f', '#b5ad8e', '#a9b87f'], ruin: .42, vine: .85, snow: 0, tree: 1 },
  tuyet: { walls: ['#b9a79c', '#8fa9ba', '#c08a7c', '#cdd0cc', '#7f97ae', '#a8a7b0', '#caa86f'], ruin: .36, vine: 0, snow: 1, tree: .1 },
};
const SHUT = ['#7d8f99', '#5f8a7c', '#9a7560', '#8a8580', '#4f7390', '#a3634c'], CARS = ['#d2562f', '#e6b53f', '#5f93a8', '#e9e0cc', '#6f8a52', '#8b6f9a', '#98948c'];

/** Dựng một khu phố. Trả về các khối lưới, vật cản, chỗ đốt lửa, chỗ để thùng đồ. */
export function build(seed, skinName = 'ngu') {
  const K = SKINS[skinName]; let s = (seed * 7919 + 13) % 2147483647 || 1; const r = () => (s = s * 16807 % 2147483647) / 2147483647, pick = a => a[r() * a.length | 0], ra = (a, b) => a + r() * (b - a);
  const solids = [], fires = [], crates = [], lots = [], signs = { P: [], N: [], UV: [], I: [] }; let houses = 0;
  const wall = (x0, z0, x1, z1) => solids.push([x0, z0, x1, z1]), disc = (x, z, q) => solids.push([x - q, z - q, x + q, z + q]);
  function sign(x, y, z, w, h, dir, i, side = 0) { // tấm chữ hướng ra phố
    const o = signs.P.length / 3, u = i % 2 * .5, v = 1 - ((i >> 1) + 1) * .125, ax = side ? 0 : dir, az = side ? -dir : 0;
    for (const [a, b] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) { signs.P.push(x + ax * a * w / 2, y + b * h / 2, z + az * a * w / 2); signs.N.push(side ? dir : 0, 0, side ? 0 : dir); signs.UV.push(u + (a + 1) * .25, v + (b + 1) * .0625); }
    signs.I.push(o, o + 1, o + 2, o, o + 2, o + 3);
  }
  const snow = (b, w, d, x, y, z) => K.snow && b.box(w + .15, .26, d + .15, '#f4f7fb', x, y, z, { line: .7 });
  const vines = (b, w, H, L, lz) => { if (r() > K.vine) return; const n = 3 + r() * 7 | 0, x0 = ra(-w / 2, w / 2 - 1); for (let i = 0; i < n; i++) { const l = ra(.8, H * .6); b.box(ra(.4, .8), l, .14, pick(['#7c9a4e', '#8aa656', '#6c8a45']), ...L(Math.min(w / 2 - .3, x0 + i * .45), H - l + .1, lz + .07), { line: .7 }); } };
  const rubble = (b, x, z, q, n, cols) => { for (let i = 0; i < n; i++) { const a = r() * 6.28, d = q * Math.sqrt(r()), h = Math.max(0, (1 - d / q)) * q * .32; b.box(ra(.4, 1.3), ra(.2, .5), ra(.4, 1), pick(cols), x + Math.cos(a) * d, h * r(), z + Math.sin(a) * d, { rx: ra(-.5, .5), ry: r() * 3, rz: ra(-.5, .5) }); } };

  /** Nhà ống: mặt tiền ở z, ăn sâu vào trong theo -dir. */
  function house(b, x, z, w, d, dir, endSide) {
    houses++; const L = (lx, y, lz) => [x + dir * lx, y, z + dir * lz], col = pick(K.walls), dark = '#39404a', trim = pick(['#f3ead2', '#fdf6e3', '#d8c9a8', '#8b6f55']), dead = r() < K.ruin, fl = dead ? 2 + (r() * 2 | 0) : 2 + (r() * 3.4 | 0), fh = 3, H = .5 + fl * fh, sg = r() * 15 | 0;
    wall(x - w / 2, Math.min(z, z - dir * d), x + w / 2, Math.max(z, z - dir * d));
    if (dead) { // tầng dưới còn, tầng trên đổ: tường răng cưa, lộ sàn và cốt thép
      const h0 = .5 + (fl - 1) * fh, brick = ['#b5654a', '#c27a58', col];
      b.box(w - .06, h0, d, col, ...L(0, 0, -d / 2)); b.box(w - .3, .12, d - .3, '#c7b394', ...L(0, h0, -d / 2), { line: .5 });
      const cols = Math.round(d / .8); for (const k of [-1, 1]) for (let i = 0; i < cols; i++) { const f = i / cols, h = Math.max(.25, fh * (.15 + f * 1.1) + ra(-.7, .5)); b.box(.24, h, d / cols + .01, r() < .3 ? brick[0] : col, ...L(k * (w / 2 - .15), h0, -d / cols * (i + .5)), { line: .8 }); }
      for (let i = 0; i < 5; i++) { const h = fh + ra(-.5, 1); b.box(w / 5 + .01, h, .24, i === 2 ? brick[1] : col, ...L((i - 2) * w / 5, h0, -d + .15), { line: .8 }); }
      b.box(w * .7, .2, d * .36, '#d8c9a8', ...L(w * .1, h0 + fh - .2, -d * .8), { rz: ra(-.07, .07) }); for (let i = 0; i < 4; i++) b.box(.05, ra(.7, 1.4), .05, '#8a4a30', ...L(ra(-w / 2 + .3, w / 2 - .3), h0 + .1, -ra(.2, .7)), { rx: ra(-.4, .4), rz: ra(-.4, .4), line: .4 });
      for (let i = 0; i < 9; i++) b.box(ra(.4, 1.1), ra(.2, .4), ra(.4, .9), pick(brick), ...L(ra(-w / 2 + .5, w / 2 - .5), h0 + ra(.05, .5), -ra(1, d - 1)), { rx: ra(-.4, .4), ry: r() * 3, rz: ra(-.4, .4), line: .8 });
      for (let i = 0; i < 6; i++) b.box(ra(.3, .8), ra(.15, .35), ra(.3, .7), pick(brick), ...L(ra(-w / 2, w / 2), 0, ra(.1, .55)), { ry: r() * 3, rx: ra(-.3, .3), line: .8 });
      snow(b, w - .7, d - .8, ...L(0, h0 + .05, -d / 2));
    } else {
      b.box(w - .06, H, d, col, ...L(0, 0, -d / 2)); const pa = .55; b.box(w, pa, .2, trim, ...L(0, H, -.1)); b.box(w, pa, .2, col, ...L(0, H, -d + .1)); for (const k of [-1, 1]) b.box(.2, pa, d, col, ...L(k * (w / 2 - .1), H, -d / 2)); b.box(w - .3, .06, d - .3, '#bfb199', ...L(0, H, -d / 2), { line: 0 });
      const top = r(); if (top < .4) b.put(TPL.tank, ...L(ra(-.5, .5), H + 1.1, -d * .6), r() * 3); else if (top < .7) { b.box(w * .6, 2.3, d * .35, col, ...L(w * .15, H, -d * .75)); b.box(w * .7, .14, d * .42, '#a3634c', ...L(w * .15, H + 2.3, -d * .75), { rx: .08 * dir }); snow(b, w * .7, d * .42, ...L(w * .15, H + 2.42, -d * .75)); } else if (top < .88) { for (const k of [-1, 1]) b.box(.07, 1.7, .07, '#77706a', ...L(k * w * .35, H, -2.5), { line: .5 }); b.box(w * .7, .04, .04, INK, ...L(0, H + 1.6, -2.5), { line: 0 }); for (let i = 0; i < 4; i++) b.box(.5, ra(.5, .9), .05, pick(['#e3a48d', '#fdf6e3', '#99b6cd', '#e9c56b']), ...L((i - 1.5) * .68, H + .75, -2.5), { line: .6 }); }
      if (r() < .5) { b.box(.06, 2.4, .06, '#6d7075', ...L(-w * .3, H, -d * .85), { line: .4 }); for (let i = 0; i < 3; i++) b.box(1.1 - i * .25, .05, .05, '#6d7075', ...L(-w * .3, H + 1.6 + i * .3, -d * .85), { line: .3 }); }
      snow(b, w - .4, d - .4, ...L(0, H + .05, -d / 2));
    }
    // tầng trệt: cửa cuốn, biển, mái hiên
    const sc = pick(SHUT), open = r() < .3, sh = open ? 1 : 2.5; if (open) { b.box(w - 1, 2.5, .1, '#2c3038', ...L(0, 0, .03), { line: .6 }); b.box(w - 1, sh, .16, sc, ...L(0, 2.5 - sh, .05)); if (r() < .6) b.box(1.3, .9, .12, '#ffb64a', ...L(.3, .3, .05), { kind: 6, line: 0 }); } else { b.box(w - 1, 2.5, .14, sc, ...L(0, 0, .04)); for (let i = 1; i < 6; i++) b.box(w - 1, .05, .06, '#3b4148', ...L(0, i * .42, .11), { line: 0 }); }
    for (const k of [-1, 1]) b.box(.36, 3.1, .22, trim, ...L(k * (w / 2 - .25), 0, .06));
    if (r() < .75) { b.box(w - .3, 1, .16, '#5b5148', ...L(0, 2.65, .14), {}); sign(...L(0, 3.15, .235), w - .5, .86, dir, r() < .12 ? 15 : sg); }
    if (r() < .55) { b.box(w - .2, .09, 1.5, '#dcd0b4', ...L(0, 2.5, .8), { rx: .2 * dir, kind: r() < .5 ? 4 : 0 }); snow(b, w - .3, 1.3, ...L(0, 2.58, .8)); }
    // tầng trên: ban công hoặc cửa sổ
    const up = dead ? fl - 1 : fl; for (let i = 1; i < up; i++) {
      const y = .5 + i * fh + .25; b.box(w, .18, .16, trim, ...L(0, y - .42, .06), { line: .6 }); const lit = () => r() < .2 ? { kind: 6 } : { kind: 0 }, glass = o => o.kind ? pick(['#ffb64a', '#ffd07a', '#63e6c8']) : '#4a5a66';
      if (r() < .5) { const o = lit(); b.box(1.3, 2.05, .12, trim, ...L(-.3, y - .1, .03), { line: .7 }); b.box(1, 1.8, .16, glass(o), ...L(-.3, y - .1, .04), { line: .5, ...o }); b.box(w - .2, .15, 1, '#d8c9a8', ...L(0, y - .3, .5)); b.box(w - .2, .08, .08, sc, ...L(0, y + .65, .95), { line: .6 }); for (let k = 0; k <= 6; k++) b.box(.06, .85, .06, sc, ...L((k / 6 - .5) * (w - .35), y - .15, .95), { line: .4 }); if (r() < .6) for (let k = 0; k < 3; k++) b.box(.4, .45, .35, pick(['#7c9a4e', '#9db565', '#c4683e']), ...L(ra(-w / 2 + .5, w / 2 - .5), y - .15, .68), { ry: r(), line: .6 }); }
      else { const n = w > 4.6 ? 2 : 1; for (let k = 0; k < n; k++) { const X = n > 1 ? (k - .5) * w * .46 : -.3, o = lit(); b.box(1.25, 1.55, .1, trim, ...L(X, y + .1, .03), { line: .7 }); b.box(.95, 1.25, .15, glass(o), ...L(X, y + .25, .03), { line: .5, ...o }); b.box(.06, 1.25, .2, trim, ...L(X, y + .25, .03), { line: 0 }); if (r() < .6) for (const q of [-1, 1]) b.box(.45, 1.4, .07, sc, ...L(X + q * .86, y + .17, .12), { ry: -q * .5 * dir, line: .6 }); if (r() < .3) b.box(1.5, .12, .3, '#5f6a70', ...L(X, y + .2, .1), { rz: ra(-.5, .5), line: .5 }); } if (n < 2) b.box(.9, .55, .4, '#e7e6df', ...L(1.1, y + .2, .2), { line: .7 }), b.box(.5, .36, .06, '#8d9192', ...L(1.05, y + .3, .41), { line: 0 }); }
    }
    for (let i = 0; i < 4; i++) { const k = r() < .5 ? -1 : 1, Y = ra(1, H - 3), Z = -ra(1, d - 1); for (let q = 0; q < 3; q++) b.box(.05, .2, .5, '#b5654a', ...L(k * (w / 2 - .03), Y + q * .24, Z + (q % 2) * .25), { line: 0 }); }
    if (endSide) { const k = endSide * dir; for (let i = 1; i < up; i++) for (const Z of [-d * .3, -d * .7]) { const o = r() < .15 ? { kind: 6 } : {}; b.box(.1, 1.5, 1.2, trim, ...L(k * (w / 2 - .01), .5 + i * fh + .3, Z), { line: .7 }); b.box(.14, 1.2, .9, o.kind ? '#ffb64a' : '#4a5a66', ...L(k * (w / 2), .5 + i * fh + .45, Z), { line: .4, ...o }); } if (r() < .6) { const q = L(k * (w / 2 + .09), 2.3, -d * .5); b.box(.12, 1.5, 5, '#5b5148', ...L(k * (w / 2 + .01), 1.55, -d * .5)); sign(q[0], q[1], q[2], 4.8, 1.3, endSide, sg, 1); } }
    vines(b, w, dead ? 3.4 : H, L, .1); if (!dead && r() < K.vine * .4) vines(b, w, H * .7, L, .2);
  }

  /** Khu tập thể: dãy căn hộ cùng khuôn, góc trên sập. */
  function flats(b, x, z, w, d, dir, endSide) {
    houses += 1; const L = (lx, y, lz) => [x + dir * lx, y, z + dir * lz], col = pick(K.walls), n = 6, bw = w / n, hs = []; let h = 5; const from = r() * 4 | 0; for (let i = 0; i < n; i++) { if (i > from && r() < .7) h = Math.max(2, h - (1 + r() * 1.6 | 0)); hs.push(h); } if (r() < .5) hs.reverse();
    wall(x - w / 2, Math.min(z, z - dir * d), x + w / 2, Math.max(z, z - dir * d));
    hs.forEach((m, i) => { const X = -w / 2 + bw * (i + .5), H = m * 3 + .3, cut = m < 5; b.box(bw + .01, H, d, i % 2 ? col : '#e6d9b8', ...L(X, 0, -d / 2), { line: cut ? 1 : .8 });
      if (cut) { b.box(bw, .2, ra(1, 2.4), '#cbb995', ...L(X, H, ra(-.5, .6)), { rx: ra(.1, .3) * dir }); for (let q = 0; q < 4; q++) { const t = ra(.4, 2.2); b.box(bw / 4, t, .25, q % 2 ? '#b5654a' : col, ...L(X + (q - 1.5) * bw / 4, H, -d + .2)); b.box(ra(.5, 1), .35, ra(.5, 1), pick(['#b5654a', '#cbb995']), ...L(X + ra(-1, 1), H + .05, -ra(1, d - 1)), { ry: r() * 3, rz: ra(-.3, .3) }); } for (let q = 0; q < 3; q++) b.box(.05, 1.1, .05, '#8a4a30', ...L(X + ra(-1.4, 1.4), H, -ra(.3, 2)), { rz: ra(-.5, .5), line: .4 }); }
      else b.box(bw + .1, .35, d + .3, '#b9aa8c', ...L(X, H, -d / 2)); snow(b, bw - .2, d - .4, ...L(X, H + .2, -d / 2));
      for (let f = 0; f < m; f++) { const y = f * 3 + .3, c = pick(['#7d8f99', '#5f8a7c', '#a3634c', '#8a8580']); if (!f) { b.box(1.3, 2.3, .14, c, ...L(X - .6, 0, .05)); b.box(1.1, 1, .12, '#4a5a66', ...L(X + .9, 1, .05), { line: .6 }); continue; }
        const o = r() < .2 ? { kind: 6 } : {}; b.box(bw - .7, 1.7, .1, o.kind ? pick(['#ffb64a', '#63e6c8']) : '#4a5a66', ...L(X, y + .5, .04), { line: .6, ...o });
        if (r() < .7) { b.box(bw - .5, .12, .9, '#b9aa8c', ...L(X, y + .25, .45)); b.box(bw - .5, .1, .9, c, ...L(X, y + 2.2, .45), { line: .7 }); for (let q = 0; q <= 5; q++) b.box(.06, 1.9, .06, c, ...L(X + (q / 5 - .5) * (bw - .6), y + .35, .85), { line: .35 }); b.box(bw - .5, .07, .07, c, ...L(X, y + 1.2, .86), { line: .35 }); if (r() < .5) b.box(.9, .7, .1, pick(['#e3a48d', '#fdf6e3', '#e9c56b', '#99b6cd']), ...L(X + ra(-.7, .7), y + .6, .95), { line: .6 }); } }
    });
    b.box(1.5, 1.2, .2, '#5b5148', ...L(0, 3.2, .1)); sign(...L(0, 3.8, .22), 3.6, .9, dir, 15); vines(b, w, 7, L, .15);
  }

  function market(b, X, Z) { for (let i = 0; i < 4; i++) for (let j = 0; j < 3; j++) { if (r() < .15) continue; const x = X - 8 + i * 5.3 + ra(-.5, .5), z = Z - 7.5 + j * 7 + ra(-.5, .5); b.put(TPL.stall, x, 0, z, ra(-.12, .12) + (j === 2 ? 0 : 0), 1); wall(x - 1.5, z - .9, x + 1.5, z + 1); } const q = [X + 10.3, Z + 10.3]; for (const a of [-1, 1]) for (const c of [-1, 1]) { b.put(r() < K.tree ? TPL.tree : TPL.dead, X + a * 10.3, 0, Z + c * 10.3, r() * 6, 1); disc(X + a * 10.3, Z + c * 10.3, .35); } lots.push([X - 2.7 + 2.65, Z - 4]); fires.push([X + 2.65 - 2.7 + 5.2, Z + 3.2]); }

  /** Quảng trường có cột phát Ru: máy ru ngủ, mắt khép, đèn ngọc. */
  function tower(b, X, Z) {
    const c = new Clay(), lean = .07;
    c.add(tube(4.4, 4.9, .7, 8), '#b9b3a8', { at: [0, .35, 0] }).add(tube(3.3, 3.7, .7, 8), '#cdc7ba', { at: [0, .95, 0] });
    c.add(tube(1.3, 2.3, 9, 8), '#8d98a0', { at: [0, 5.6, 0] }).add(tube(1.05, 1.3, 6, 8), '#a5b0b6', { at: [.1, 13, 0], rot: [0, 0, -lean] });
    for (const y of [3, 6, 9]) c.add(ring(2.15 - y * .1, .16), '#4fe3c0', { at: [0, y, 0], rot: [Math.PI / 2, 0, 0], line: .6, kind: 2 });
    c.add(ball(24, 16), '#e9e2d0', { at: [.5, 18.3, 0], size: [3.9, 3.5, 3] }).add(ball(20, 12), '#cfe9df', { at: [.5, 18.4, .85], size: [3, 2.5, 2.35], line: .6 });
    for (const k of [-1, 1]) { c.add(ring(.8, .13, Math.PI), '#23675f', { at: [.5 + k * 1.35, 18.9, 3], rot: [0, 0, Math.PI], line: .3 }); for (let i = 0; i < 3; i++) c.add(box(.1, .4, .1, .03), '#23675f', { at: [.5 + k * 1.35 + (i - 1) * .5, 17.95 + Math.abs(i - 1) * .12, 3], rot: [0, 0, (i - 1) * .45], line: 0 }); }
    c.add(ring(.34, .1, Math.PI), '#23675f', { at: [.5, 17.35, 3.05], line: .3 }); for (const k of [-1, 1]) c.add(ball(14, 10), '#8d98a0', { at: [.5 + k * 3.9, 18.3, 0], size: [.75, 1.5, 1.5] }).add(ball(10, 8), '#4fe3c0', { at: [.5 + k * 4.5, 18.3, 0], size: [.3, .8, .8], line: .6, kind: 2 });
    c.add(tube(.09, .12, 3.4, 6), '#6d7075', { at: [1.2, 23, 0], rot: [0, 0, -.25] }).add(ball(10, 8), '#4fe3c0', { at: [1.66, 24.7, 0], size: .36, kind: 2 });
    b.put(c.geometry(), X, 0, Z); disc(X, Z, 4.2);
    for (const [a, q] of [[.5, 9.3], [2.1, 9.8], [3.6, 9.4], [5.2, 9.8]]) { const x = X + Math.cos(a) * q, z = Z + Math.sin(a) * q; b.put(TPL.bench, x, 0, z, Math.PI / 2 - a + Math.PI); disc(x, z, .8); } for (const a of [-1, 1]) for (const c2 of [-1, 1]) { const x = X + a * 10.4, z = Z + c2 * 10.4; b.put(r() < K.tree ? TPL.tree : TPL.dead, x, 0, z, r() * 6, 1.2); disc(x, z, .35); } rubble(b, X + 6.5, Z + 3, 1.7, 14, ['#8d98a0', '#cdc7ba', '#a5b0b6']); disc(X + 6.5, Z + 3, 1.3); lots.push([X - 7, Z + 2]); fires.push([X - 2, Z + 8]);
  }
  function park(b, X, Z) { for (let i = 0; i < 15; i++) { const x = X + ra(-10.5, 10.5), z = Z + ra(-10.5, 10.5); if (Math.hypot(x - X, z - Z) < 4) continue; b.put(r() < K.tree ? TPL.tree : TPL.dead, x, 0, z, r() * 6, ra(.9, 1.35)); disc(x, z, .35); } for (const k of [-1, 1]) { b.put(TPL.bench, X + k * 3, 0, Z, k > 0 ? -Math.PI / 2 : Math.PI / 2); disc(X + k * 3, Z, .8); } fires.push([X, Z]); lots.push([X, Z + 3]); }

  // ---- Xếp khu: mỗi khối phố là một lưới riêng để chỉ vẽ phần nhìn thấy
  const geos = [], kinds = Array.from({ length: 16 }, () => r() < .2 ? 'flats' : 'row'); const order = [5, 6, 9, 10].sort(() => r() - .5); kinds[order[0]] = 'tower'; kinds[order[1]] = 'market'; kinds[(r() * 4 | 0)] = 'park'; kinds[12 + (r() * 4 | 0)] = 'park';
  const bricks = Array.from({ length: 16 }, () => new Brick());
  for (let n = 0; n < 16; n++) {
    const b = bricks[n], X = (n % 4 - 1.5) * PITCH, Z = ((n >> 2) - 1.5) * PITCH, k = kinds[n], F = 12;
    if (k === 'tower') tower(b, X, Z); else if (k === 'market') market(b, X, Z); else if (k === 'park') park(b, X, Z);
    else for (const dir of [1, -1]) {
      if (k === 'flats' && dir === 1) { flats(b, X, Z + dir * F, 23.4, 8.2, dir, 0); continue; }
      let x = -F; const gap = r() < .55 ? 1 + (r() * 3 | 0) : -1; let i = 0; while (x < F - 3) { let w = ra(4, 5.6); if (F - x - w < 3.6) w = F - x; if (i === gap && w < 6) { const gx = X + x + w / 2, gz = Z + dir * 8; if (r() < .5) { rubble(b, gx, gz, 2, 26, ['#b5654a', '#c27a58', '#d8c9a8', '#cbb995']); disc(gx, gz, 1.5); } else lots.push([gx, gz]); } else house(b, X + x + w / 2, Z + dir * (F - r() * .25), w, ra(7.4, 8.4), dir, i === 0 ? -1 : F - x - w < .1 ? 1 : 0); x += w; i++; }
    }
    if (k === 'row' || k === 'flats') { const q = ra(-8, 8); lots.push([X + q, Z]); if (r() < .6) { b.put(r() < K.tree ? TPL.tree : TPL.dead, X - q, 0, Z + .8, r() * 6, .9); disc(X - q, Z + .8, .35); } for (let i = 0; i < 3; i++) { const x = X + ra(-11, 11), z = Z + (r() < .5 ? -2.9 : 2.9); b.box(ra(.6, 1), ra(.5, 1), .7, pick(['#b98149', '#8a8580', '#5f8a7c']), x, 0, z, { ry: r() }); disc(x, z, .5); } }
  }
  const near = (x, z) => bricks[Math.min(3, Math.max(0, Math.floor(x / PITCH + 2))) + 4 * Math.min(3, Math.max(0, Math.floor(z / PITCH + 2)))];
  const clear = (x, z, q) => !solids.some(a => x > a[0] - q && x < a[2] + q && z > a[1] - q && z < a[3] + q) && !fires.some(f => Math.hypot(f[0] - x, f[1] - z) < q + 1.2);
  // cột điện và mớ dây, dọc các phố ngang
  for (let j = -2; j <= 2; j++) { const z = j * PITCH + 4.5; let prev = null; for (let i = -4; i < 4; i++) { const x = (i + .5) * PITCH / 2 + 2.2, b = near(x, z), lean = r() < .18 ? ra(-.16, .16) : 0; b.box(.3, 8, .3, '#a9a296', x, 0, z, { rz: lean }); b.box(1.9, .16, .16, '#8a6a4a', x - lean * 7, 7.1, z, { ry: 1.57 }); b.box(.7, .9, .6, '#8d9192', x - lean * 5, 5.4, z + .35, { line: .8 }); for (let q = 0; q < 3; q++) b.put(coil, x, 5 - q * .3, z, q * 2, 1); disc(x, z, .25);
      if (prev !== null) for (let w = 0; w < 4; w++) { const n = 6, sag = .7 + w * .25 + r() * .5; for (let q = 0; q < n; q++) { const at = t => [prev + (x - prev) * t, 7.1 - w * .22 - sag * 4 * t * (1 - t)], A = at(q / n), B = at((q + 1) / n), l = Math.hypot(B[0] - A[0], B[1] - A[1]); b.box(l, .02, .02, INK, (A[0] + B[0]) / 2, (A[1] + B[1]) / 2, z + (w - 1.5) * .45, { rz: Math.atan2(B[1] - A[1], B[0] - A[0]), line: .07 }); } } prev = x; } }
  // cây vỉa hè, xe chết máy, xe máy, bao cát, thùng phi lửa
  for (let i = 0; i < 60; i++) { const along = ra(-HALF + 6, HALF - 6), st = ((r() * 5 | 0) - 2) * PITCH, side = r() < .5 ? -1 : 1, v = r() < .5, off = st + side * 4.5, x = v ? off : along, z = v ? along : off, m = Math.abs(((along / PITCH % 1) + 1) % 1); if (m < .17 || m > .83 || !clear(x, z, .7)) continue; const t = r(); if (t < .5) { near(x, z).put(r() < K.tree ? TPL.tree : TPL.dead, x, 0, z, r() * 6, ra(.75, 1)); disc(x, z, .3); } else { const f = r() < .35; near(x, z).put(TPL.bike, x, f ? .2 : 0, z, r() * 6, 1, pick(CARS), f ? 1.4 : 0); disc(x, z, .55); } }
  for (let i = 0, got = 0; i < 90 && got < 24; i++) { const st = ((r() * 5 | 0) - 2) * PITCH, along = ra(-HALF + 8, HALF - 8), v = r() < .5, lane = (r() < .5 ? -1 : 1) * 1.9, x = v ? st + lane : along, z = v ? along : st + lane; if (!clear(x, z, 2.6)) continue; got++; const a = (v ? Math.PI / 2 : 0) + ra(-.3, .3) + (r() < .5 ? Math.PI : 0), flip = r() < .1, c = pick(CARS), b = near(x, z); b.put(TPL.car, x, flip ? 1.75 : 0, z, a, 1, c, flip ? Math.PI : 0); if (K.snow && !flip) b.box(1.9, .18, 1.4, '#f4f7fb', x - .2, 1.74, z, { ry: a }); if (v) wall(x - 1.15, z - 2.2, x + 1.15, z + 2.2); else wall(x - 2.2, z - 1.15, x + 2.2, z + 1.15); }
  for (let i = 0, got = 0; i < 40 && got < 2; i++) { const st = pick([-1, 0, 1]) * PITCH, along = ra(-45, 45), x = along, z = st - 1.4, m = ((along / PITCH % 1) + 1) % 1; if (m < .25 || m > .75 || !clear(x, z, 4.5)) continue; got++; near(x, z).put(TPL.bus, x, 0, z, ra(-.15, .15), 1, pick(['#d2562f', '#5f93a8', '#e6b53f'])); wall(x - 4.5, z - 1.7, x + 4.5, z + 1.7); }
  for (let i = 0, got = 0; i < 60 && got < 12; i++) { const gx = ((r() * 5 | 0) - 2) * PITCH, gz = ((r() * 5 | 0) - 2) * PITCH, x = gx + pick([-1, 1]) * ra(4.2, 6), z = gz + pick([-1, 1]) * ra(2.5, 4); if (Math.abs(x) > HALF - 3 || Math.abs(z) > HALF - 3 || !clear(x, z, 1)) continue; got++; if (got % 2) fires.push([x, z]); else { near(x, z).put(TPL.bags, x, 0, z, r() * 6); disc(x, z, 1.1); } }
  for (const [x, z] of fires) { near(x, z).put(TPL.barrel, x, 0, z, r() * 6); disc(x, z, .5); }
  // giấy rác, gạch vụn thấp trên đường, đi qua được
  for (let i = 0; i < 260; i++) { const x = ra(-HALF, HALF), z = ra(-HALF, HALF); if (!clear(x, z, .4)) continue; near(x, z).box(ra(.2, .6), ra(.03, .14), ra(.2, .5), pick(['#b5654a', '#fdf6e3', '#cbb995', '#8d9192', '#e6d9b8']), x, 0, z, { ry: r() * 6, line: .6 }); }
  for (const b of bricks) if (b.n) geos.push(b.geometry());
  // vành ngoài: nhà mờ xa, chặn tầm mắt
  const out = new Brick(); for (let i = 0; i < 96; i++) { const side = i % 4, a = (Math.floor(i / 4) / 23 - .5) * (HALF * 2 + 26), q = HALF + 6 + (i % 3) * 3.5, h = ra(5, 17), x = side < 2 ? a : (side < 3 ? -q : q), z = side < 2 ? (side ? q : -q) : a; out.box(ra(5.5, 7.5), h, ra(5.5, 7.5), pick(K.walls), x, 0, z); for (let f = 1; f < h / 3 - .5; f++) out.box(6, .9, 6.9, '#6d7b85', x, f * 3, z, { line: 0 }); snow(out, 6, 6, x, h, z); } geos.push(out.geometry());
  const G = new T.BufferGeometry(); G.setAttribute('position', new T.Float32BufferAttribute(signs.P, 3)); G.setAttribute('normal', new T.Float32BufferAttribute(signs.N, 3)); G.setAttribute('uv', new T.Float32BufferAttribute(signs.UV, 2)); G.setIndex(signs.I);
  return { geos, signs: G, solids, fires, lots, houses, rnd: r };
}
const coil = (() => { const c = new Clay(); c.add(ring(.34, .05), INK, { at: [0, 0, .25], rot: [.3, .4, 0], line: .3 }); return c.geometry(); })();
export const makeSignTexture = signAtlas;
