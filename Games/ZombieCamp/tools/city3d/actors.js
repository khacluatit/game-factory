// Nhân vật: khớp, tư thế, động tác. Lấy từ mẫu trại 3D.
import * as T from 'three';
export const solid = new T.Group();
const { sin, cos, abs, max, min } = Math;
const NAMES = ['hip', 'body', 'head', 'armL', 'armR', 'foreL', 'foreR', 'legL', 'legR'];
export class Actor {
  constructor(J) { this.J = J; this.root = J.root; this.rest = {}; for (const n of NAMES) this.rest[n] = J[n].position.clone(); this.x = this.z = 0; this.yaw = 0; this.phase = 0; this.act = ''; this.t = 0; this.go = 0; this.cur = {}; this.y = 0; this.pitch = 0; solid.add(this.root); }
  play(a) { this.act = a; this.t = 0; }
  face(x, z, dt, k = 9) { const a = Math.atan2(x - this.x, z - this.z); let d = a - this.yaw; d = Math.atan2(Math.sin(d), Math.cos(d)); this.yaw += d * Math.min(1, dt * k); }
  walk(x, z, v, dt) { const d = Math.hypot(x - this.x, z - this.z), s = Math.min(d, v * dt); if (d > 1e-3) { this.x += (x - this.x) / d * s; this.z += (z - this.z) / d * s; } this.face(x, z, dt); this.phase += s * this.stride; return d - s; }
  /** Đưa khớp về tư thế `p`; `q` càng lớn càng dứt khoát. */
  pose(p, dt, q) {
    const k = 1 - Math.exp(-dt * q);
    for (const n of NAMES) { const a = p[n] || [0, 0, 0], c = this.cur[n] ||= [...a]; for (let i = 0; i < 3; i++) c[i] += (a[i] - c[i]) * k; this.J[n].rotation.set(...c, 'YXZ'); }
    this.y += ((p.y || 0) - this.y) * k; this.pitch += ((p.pitch || 0) - this.pitch) * k; const s = (1 + (p.squash || 0)) * (this.size || 1), wide = this.size || 1;
    this.J.hip.position.y = this.rest.hip.y + this.y; this.root.position.set(this.x, 0, this.z); this.root.rotation.set(this.pitch, this.yaw, 0, 'YXZ'); this.root.scale.set(wide / Math.sqrt(s / wide), s, wide / Math.sqrt(s / wide));
  }
}
export function heroPose(a, dt, t) {
  const w = a.go, s = sin(a.phase), c = cos(a.phase * 2), b = sin(t * 2.2), p = {
    hip: [0, s * .12 * w, 0], body: [.1 * w + .015 * b, -s * .2 * w, 0], head: [-.04 * w + .025 * b, s * .1 * w + sin(t * .7) * .18 * (1 - w), .03 * b],
    armL: [s * .85 * w + .04 * b, 0, .42 - .1 * w], foreL: [-.35 - .55 * w, 0, 0], armR: [-s * .35 * w - .2, 0, -.42], foreR: [-1.75 + .06 * b, 0, .1],
    legL: [-s * .85 * w, 0, .05], legR: [s * .85 * w, 0, -.05], y: (abs(c) * .07 - .02) * w, squash: .012 * b * (1 - w) };
  let q = 16;
  if (a.act === 'hit') { // vung gậy: lấy đà, quật, thu về
    q = 34; if (a.t < .16) Object.assign(p, { body: [-.22, -.55, 0], armR: [-2.6, 0, -.7], foreR: [-.9, 0, 0], armL: [-.6, 0, .6], legL: [-.35, 0, .05], legR: [.3, 0, -.05] });
    else if (a.t < .36) Object.assign(p, { body: [.26, .5, 0], head: [-.15, -.4, 0], armR: [-1.15, 0, .05], foreR: [-.25, 0, 0], armL: [.7, 0, .7], legL: [-.7, 0, .05], legR: [.6, 0, -.05], y: -.07 });
    else q = 12; if (a.t > .56) a.act = '';
  } else if (a.act === 'hurt') { q = 26; Object.assign(p, { body: [-.4, .3, .1], head: [.3, 0, .2], armL: [-1.2, 0, .9], armR: [-1, 0, -.9], legL: [-.7, 0, 0] }); if (a.t > .32) a.act = ''; }
  else if (a.act === 'joy') { const j = abs(sin(a.t * 7)); Object.assign(p, { armR: [-2.9, 0, -.8], foreR: [-.2, 0, .3], armL: [-2.8, 0, .8], foreL: [-.4, 0, 0], head: [-.2, 0, 0], y: j * .3, squash: j * .06 - .03 }); if (a.t > 1.3) a.act = ''; }
  a.pose(p, dt, q);
}

export function ludePose(a, dt, t) {
  const w = a.go, s = sin(a.phase), b = sin(t * 1.6 + a.id * 2), p = {
    hip: [0, 0, s * .1 * w], body: [.33 + .04 * b, s * .16 * w, -s * .1 * w + .03 * b], head: [-.2 + .05 * b, sin(t * .9 + a.id) * .15, .13 * sin(t * 1.1 + a.id * 3)],
    armL: [-1.15 + .2 * s * w + .06 * b, 0, .22], foreL: [-.45, 0, 0], armR: [-.95 - .2 * s * w - .06 * b, 0, -.22], foreR: [-.55, 0, 0],
    legL: [-max(-.35, s) * .62 * w - .08, 0, .06], legR: [max(-.35, -s) * -.62 * w + .08, 0, -.06], y: abs(cos(a.phase)) * .035 * w - .02 };
  let q = 11;
  if (a.boss) { Object.assign(p, { body: [.14 + .03 * b, s * .12 * w, -s * .07 * w], head: [-.06 + .04 * b, sin(t * .7) * .2, .05 * b], armL: [-.35 + .35 * s * w, 0, .38 + .03 * b], foreL: [-.5, 0, 0], armR: [-.55 - .15 * s * w, 0, -.3], foreR: [-1.35 + .05 * b, 0, .1], legL: [-s * .45 * w, 0, .05], legR: [s * .45 * w, 0, -.05], y: abs(cos(a.phase)) * .05 * w - .02 }); q = 9; }
  if (a.act === 'bite' && a.boss) { q = 16; if (a.t < .75) Object.assign(p, { body: [-.25, -.2, 0], head: [-.25, 0, 0], armR: [-2.75, 0, -.55], foreR: [-.7, 0, 0], armL: [-2.5, 0, .6], foreL: [-.8, 0, 0], legR: [.25, 0, -.1] }); else if (a.t < 1.25) { q = 30; Object.assign(p, { body: [.5, .2, 0], head: [-.3, 0, 0], armR: [-.95, 0, .1], foreR: [-.45, 0, 0], armL: [-1.1, 0, -.1], foreL: [-.5, 0, 0], legL: [-.5, 0, .05], legR: [.35, 0, -.05], y: -.05 }); } if (a.t > 1.7) a.act = ''; }
  else if (a.act === 'bite') { q = 20; if (a.t < .4) Object.assign(p, { body: [-.15, 0, 0], head: [-.35, 0, 0], armL: [-2.7, 0, .35], armR: [-2.7, 0, -.35], foreL: [-.5, 0, 0], foreR: [-.5, 0, 0] }); else if (a.t < .65) Object.assign(p, { body: [.65, 0, 0], armL: [-1.1, 0, .05], armR: [-1.1, 0, -.05], foreL: [-.1, 0, 0], foreR: [-.1, 0, 0] }); if (a.t > .9) a.act = ''; }
  else if (a.act === 'ouch') { q = 30; Object.assign(p, { body: [-.45, .3, .15], head: [-.3, -.3, .3], armL: [-.7, 0, 1.2], armR: [-.4, 0, -1.2], legR: [-.7, 0, 0] }); if (a.t > .3) a.act = ''; }
  else if (a.act === 'down') { q = 9; Object.assign(p, { pitch: -1.45, body: [-.05, 0, 0], head: [.12, .35, 0], armL: [-2.4, 0, .8], armR: [-.5, 0, -1.1], foreL: [-.3, 0, 0], foreR: [-.3, 0, 0], legL: [-.35, 0, .2], legR: [-.1, 0, -.2], y: 0 }); }
  a.pose(p, dt, q); if (a.act === 'down') a.root.position.y = (a.boss ? .75 : .4) * min(1, a.t * 4) - max(0, a.t - 1.9) * .8;
}

