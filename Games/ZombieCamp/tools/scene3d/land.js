// Địa hình phố núi ải 3. Cùng công thức nằm ở Swift (TownLogic) và shader; đổi một chỗ phải đổi cả ba.
const ss = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
export const road = z => 3.6 * Math.sin(z * .055); // tim đường uốn nhẹ
/** Dốc dưới, sân phẳng ở giữa, dốc trên; hai bên lưng nhà là sườn đồi. */
export const land = (x, z) => 3.4 * ss(32, 9, z) + 4.2 * ss(-12, -40, z) + 4.5 * ss(17, 42, Math.abs(x - road(z)));
export const landGLSL = `float roadX(float z){ return 3.6*sin(z*.055); }
float land(vec2 p){ return 3.4*(1.-smoothstep(9.,32.,p.y))+4.2*(1.-smoothstep(-40.,-12.,p.y))+4.5*smoothstep(17.,42.,abs(p.x-roadX(p.y))); }`;
export const X = 46, Z0 = -52, Z1 = 46;
