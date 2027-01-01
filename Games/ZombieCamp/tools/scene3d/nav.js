// Lưới đường đi: ô .7, ô nào chạm vật cản thì chặn.
const CELL = .7;
export class Nav {
  constructor(solids, half, pad = .42, edge = null) {
    this.h = half; this.n = Math.ceil(half * 2 / CELL); const n = this.n; this.bad = new Uint8Array(n * n); this.q = new Int32Array(n * n);
    for (const [x, z, hw, hd, t] of solids) { const c = Math.cos(t), s = Math.sin(t), q = Math.hypot(hw, hd) + pad; for (let j = this.c(z - q); j <= this.c(z + q); j++) for (let i = this.c(x - q); i <= this.c(x + q); i++) { if (i < 0 || j < 0 || i >= n || j >= n) continue; const dx = this.w(i) - x, dz = this.w(j) - z; if (Math.abs(dx * c - dz * s) < hw + pad && Math.abs(dx * s + dz * c) < hd + pad) this.bad[j * n + i] = 1; } }
    if (edge) for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) if (!edge(this.w(i), this.w(j))) this.bad[j * n + i] = 1;
    for (let i = 0; i < n; i++) this.bad[i] = this.bad[(n - 1) * n + i] = this.bad[i * n] = this.bad[i * n + n - 1] = 1;
    this.hero = new Int16Array(n * n); this.goal = new Int16Array(n * n);
  }
  c(v) { return Math.floor((v + this.h) / CELL); } w(i) { return (i + .5) * CELL - this.h; }
  id(x, z) { const i = this.c(x), j = this.c(z); return i < 0 || j < 0 || i >= this.n || j >= this.n ? -1 : j * this.n + i; }
  free(x, z) { const k = this.id(x, z); return k >= 0 && !this.bad[k]; }
  /** Ô trống gần nhất. */
  snap(x, z) { if (this.free(x, z)) return [x, z]; const i0 = this.c(x), j0 = this.c(z); for (let r = 1; r < 24; r++) { let best = null, bd = 1e9; for (let a = -r; a <= r; a++) for (const [i, j] of [[i0 + a, j0 - r], [i0 + a, j0 + r], [i0 - r, j0 + a], [i0 + r, j0 + a]]) if (i >= 0 && j >= 0 && i < this.n && j < this.n && !this.bad[j * this.n + i]) { const d = Math.hypot(this.w(i) - x, this.w(j) - z); if (d < bd) { bd = d; best = [this.w(i), this.w(j)]; } } if (best) return best; } return [x, z]; }
  /** Loang từ một điểm: mỗi ô biết còn cách bao nhiêu bước. */
  flood(f, x, z, far = 9999) {
    f.fill(-1); const n = this.n, q = this.q, s = this.id(...this.snap(x, z)); let a = 0, b = 0; if (s < 0) return f; f[s] = 0; q[b++] = s;
    while (a < b) { const k = q[a++], d = f[k] + 1; if (d > far) break; for (const o of [1, -1, n, -n]) { const m = k + o; if (!this.bad[m] && f[m] < 0) { f[m] = d; q[b++] = m; } } } return f;
  }
  see(x0, z0, x1, z1) { const l = Math.hypot(x1 - x0, z1 - z0), m = Math.ceil(l / .3); for (let i = 1; i <= m; i++) if (!this.free(x0 + (x1 - x0) * i / m, z0 + (z1 - z0) * i / m)) return false; return true; }
  /** Điểm nên bước tới: nhìn thẳng xa nhất dọc theo đường xuống dốc. */
  next(f, x, z, tx, tz, look = 14) {
    if (this.see(x, z, tx, tz)) return [tx, tz]; let k = this.id(x, z); const n = this.n; let best = null;
    if (k < 0 || this.bad[k] || f[k] < 0) { const s = this.snap(x, z); if (f[this.id(...s)] < 0) return null; if (s[0] !== x || s[1] !== z) return s; }
    for (let i = 0; i < look; i++) { let m = k, d = f[k]; for (const o of [1, -1, n, -n]) if (!this.bad[k + o] && f[k + o] >= 0 && f[k + o] < d) { d = f[k + o]; m = k + o; } if (m === k) break; k = m; const p = [this.w(k % n), this.w(k / n | 0)]; if (!best || this.see(x, z, ...p)) best = p; else break; }
    return best;
  }
  /** Trượt dọc tường khi đi bằng phím. */
  slide(a, dx, dz) { if (this.free(a.x + dx, a.z + dz)) { a.x += dx; a.z += dz; } else if (this.free(a.x + dx, a.z)) a.x += dx; else if (this.free(a.x, a.z + dz)) a.z += dz; }
}
