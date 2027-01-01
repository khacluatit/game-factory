// Máy quay không bao giờ để nhà hay thông che người: nâng góc lên, rồi lách sang bên, cùng lắm mới lại gần. Cùng luật với TownEye trong TownLogic.swift.
const TOP = 1.25;
/** Từ người nhìn ra máy quay, chạm vật cao ở quãng nào; không chạm thì trả về dist. */
export function sight(tall, f, yaw, pitch, dist) {
  const c = Math.cos(pitch), dx = Math.sin(yaw) * c, dy = Math.sin(pitch), dz = Math.cos(yaw) * c; let best = dist;
  for (const [x, z, hw, hd, a, top] of tall) {
    const q = Math.hypot(hw, hd), ox = x - f.x, oz = z - f.z, t = (ox * dx + oz * dz) / (c * c || 1), m = Math.min(dist, Math.max(0, t)); if (Math.hypot(ox - dx * m, oz - dz * m) > q) continue;
    const ca = Math.cos(a), sa = Math.sin(a), px = -(ox * ca - oz * sa), pz = -(ox * sa + oz * ca), vx = dx * ca - dz * sa, vz = dx * sa + dz * ca; let lo = 0, hi = best;
    for (const [p, v, h] of [[px, vx, hw], [pz, vz, hd]]) { if (Math.abs(v) < 1e-6) { if (Math.abs(p) > h) hi = -1; } else { const a1 = (-h - p) / v, a2 = (h - p) / v; lo = Math.max(lo, Math.min(a1, a2)); hi = Math.min(hi, Math.max(a1, a2)); } }
    if (dy > 0) hi = Math.min(hi, (top - f.y) / dy); if (hi > lo) best = Math.min(best, lo);
  }
  return best;
}
export function clear(tall, f, want) { for (let p = want.pitch; p <= TOP + .001; p += .05) if (sight(tall, f, want.yaw, p, want.dist) >= want.dist) return { yaw: want.yaw, pitch: p, dist: want.dist };
  for (let o = .2; o < 1.7; o += .2) for (const k of [1, -1]) for (const p of [.7, 1, TOP]) if (p >= want.pitch && sight(tall, f, want.yaw + o * k, p, want.dist) >= want.dist) return { yaw: want.yaw + o * k, pitch: p, dist: want.dist };
  const p = Math.min(TOP, Math.max(want.pitch, .9)); return { yaw: want.yaw, pitch: p, dist: Math.max(5, sight(tall, f, want.yaw, p, want.dist) - .6) }; }
