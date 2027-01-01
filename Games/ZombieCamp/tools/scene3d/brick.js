import * as T from 'three';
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
    M.compose(V.set(x, y, z), Q.setFromEuler(E.set(rx, ry, rz, 'YXZ')), S.set(...(Array.isArray(s) ? s : [s, s, s]))); N3.setFromMatrix4(M);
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

