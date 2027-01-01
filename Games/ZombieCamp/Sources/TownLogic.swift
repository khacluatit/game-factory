import Foundation

/// Địa hình phố núi ải 3. Cùng công thức nằm ở `tools/scene3d/land.js` và `TownShaders`; đổi một chỗ phải đổi cả ba.
enum TownLand {
    static func ease(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
    /// Tim đường uốn nhẹ.
    static func road(_ z: Double) -> Double { 3.6 * sin(z * 0.055) }
    static func height(_ x: Double, _ z: Double) -> Double {
        3.4 * (1 - ease(9, 32, z)) + 4.2 * (1 - ease(-40, -12, z)) + 4.5 * ease(17, 42, abs(x - road(z)))
    }
    /// Chỗ được phép đi: dọc phố, sân giữa và lối rừng bên phải.
    static func open(_ x: Double, _ z: Double) -> Bool {
        z > -49 && z < 42 && (abs(x - road(z)) < 15 || (x > road(0) && abs(z - 1) < 4 && x < road(0) + 27))
    }
}

/// Cảnh đã đóng gói bằng `tools/scene3d/bake.py`.
struct TownData {
    struct Mesh { let name: String, vertices: Data, indices: Data, count: Int }
    struct Prop { let mesh: Int, at: SIMD3<Float>, yaw: Float, size: SIMD3<Float>, tint: SIMD3<Float> }
    struct Sign { let at: SIMD3<Float>, w: Float, h: Float, yaw: Float, text: Int }
    struct Block { let x, z, hw, hd, yaw: Double }
    private(set) var meshes: [Mesh] = []
    /// Hộp, 48 byte mỗi cái, đúng khuôn `BoxI` trong shader.
    private(set) var boxes = Data()
    private(set) var boxCount = 0
    private(set) var props: [Prop] = []
    private(set) var signs: [Sign] = []
    private(set) var blocks: [Block] = []
    /// Nhà và thông: thứ có thể che người trước máy quay.
    private(set) var tall: [TownEye.Wall] = []
    /// Chỗ không đi vào được, gồm cả dưới mái hiên và tán thông, để máy quay không phải chui theo.
    var walls: [Block] { blocks + tall.map { Block(x: $0.x, z: $0.z, hw: $0.hw, hd: $0.hd, yaw: $0.yaw) } }
    /// x, y, z và tầm sáng.
    private(set) var lamps: [SIMD4<Float>] = []
    private(set) var spots: [SIMD2<Double>] = []
    private(set) var fire = SIMD2<Double>.zero, start = SIMD2<Double>.zero

    init?(_ raw: Data) {
        let d = Data(raw)
        var o = 0, bad = false
        func int() -> Int { guard o + 4 <= d.count else { bad = true; return 0 }; let v = d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: Int32.self) }; o += 4; return Int(v) }
        func f() -> Float { guard o + 4 <= d.count else { bad = true; return 0 }; let v = d.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: o, as: Float.self) }; o += 4; return v }
        func take(_ n: Int) -> Data { guard n >= 0, o + n <= d.count else { bad = true; return Data() }; defer { o += n }; return d.subdata(in: o..<(o + n)) }
        func many(_ most: Int = 20000) -> Int { let n = int(); if n < 0 || n > most { bad = true; return 0 }; return n }
        guard int() == 0x49554e50 else { return nil }
        for _ in 0..<many(200) {
            let name = String(decoding: take(16).prefix { $0 != 0 }, as: UTF8.self), nv = many(200_000), ni = many(900_000)
            let v = take(nv * 44), i = take(ni * 4)
            meshes.append(Mesh(name: name, vertices: v, indices: i, count: ni))
        }
        boxCount = many()
        boxes = take(boxCount * 48)
        for _ in 0..<many() {
            let m = Int(f()), at = SIMD3(f(), f(), f()), yaw = f(), size = SIMD3(f(), f(), f()), tint = SIMD3(f(), f(), f())
            if m < 0 || m >= meshes.count { bad = true; break }
            props.append(Prop(mesh: m, at: at, yaw: yaw, size: size, tint: tint))
        }
        for _ in 0..<many() { let at = SIMD3(f(), f(), f()), w = f(), h = f(), a = f(); signs.append(Sign(at: at, w: w, h: h, yaw: a, text: Int(f()))) }
        for _ in 0..<many() { let x = f(), z = f(), hw = f(), hd = f(), a = f(); blocks.append(Block(x: Double(x), z: Double(z), hw: Double(hw), hd: Double(hd), yaw: Double(a))) }
        for _ in 0..<many() { let x = f(), z = f(), hw = f(), hd = f(), a = f(); tall.append(TownEye.Wall(x: Double(x), z: Double(z), hw: Double(hw), hd: Double(hd), yaw: Double(a), top: Double(f()))) }
        for _ in 0..<many() { lamps.append(SIMD4(f(), f(), f(), f())) }
        for _ in 0..<many() { let x = f(), z = f(); spots.append(SIMD2(Double(x), Double(z))) }
        let fx = f(), fz = f(), sx = f(), sz = f()
        fire = SIMD2(Double(fx), Double(fz)); start = SIMD2(Double(sx), Double(sz))
        if bad { return nil }
    }
}

/// Máy quay không để nhà hay thông che người: nâng góc lên, rồi lách sang bên, cùng lắm mới lại gần. Cùng luật với `tools/scene3d/eye.js`.
enum TownEye {
    struct Wall { let x, z, hw, hd, yaw, top: Double }
    static let most = 1.25
    /// Từ người nhìn ra máy quay, chạm vật cao ở quãng nào; không chạm thì trả về `dist`.
    static func sight(_ walls: [Wall], _ f: SIMD3<Double>, yaw: Double, pitch: Double, dist: Double) -> Double {
        let c = cos(pitch), dx = sin(yaw) * c, dy = sin(pitch), dz = cos(yaw) * c
        var best = dist
        for w in walls {
            let q = (w.hw * w.hw + w.hd * w.hd).squareRoot(), ox = w.x - f.x, oz = w.z - f.z
            let m = min(dist, max(0, (ox * dx + oz * dz) / max(1e-6, c * c))), ex = ox - dx * m, ez = oz - dz * m
            if ex * ex + ez * ez > q * q { continue }
            let ca = cos(w.yaw), sa = sin(w.yaw)
            let px = -(ox * ca - oz * sa), pz = -(ox * sa + oz * ca), vx = dx * ca - dz * sa, vz = dx * sa + dz * ca
            var lo = 0.0, hi = best
            func slab(_ p: Double, _ v: Double, _ h: Double) {
                if abs(v) < 1e-6 { if abs(p) > h { hi = -1 }; return }
                let a = (-h - p) / v, b = (h - p) / v
                lo = max(lo, min(a, b)); hi = min(hi, max(a, b))
            }
            slab(px, vx, w.hw); slab(pz, vz, w.hd)
            if dy > 0 { hi = min(hi, (w.top - f.y) / dy) }
            if hi > lo { best = min(best, lo) }
        }
        return best
    }
    static func clear(_ walls: [Wall], _ f: SIMD3<Double>, yaw: Double, pitch: Double, dist: Double) -> (yaw: Double, pitch: Double, dist: Double) {
        var p = pitch
        while p <= most + 0.001 { if sight(walls, f, yaw: yaw, pitch: p, dist: dist) >= dist { return (yaw, p, dist) }; p += 0.05 }
        for o in stride(from: 0.2, to: 1.7, by: 0.2) { for k in [1.0, -1.0] { for q in [0.7, 1, most] where q >= pitch && sight(walls, f, yaw: yaw + o * k, pitch: q, dist: dist) >= dist { return (yaw + o * k, q, dist) } } }
        p = min(most, max(pitch, 0.9))
        return (yaw, p, max(5, sight(walls, f, yaw: yaw, pitch: p, dist: dist) - 0.6))
    }
}

/// Lưới đường đi, ô 0,7.
final class TownNav {
    static let cell = 0.7, half = 54.0
    let n: Int
    private(set) var bad: [Bool]
    private var queue: [Int]

    init(_ blocks: [TownData.Block], pad: Double = 0.42) {
        n = Int((Self.half * 2 / Self.cell).rounded(.up))
        bad = [Bool](repeating: false, count: n * n)
        queue = [Int](repeating: 0, count: n * n)
        for b in blocks {
            let c = cos(b.yaw), s = sin(b.yaw), q = (b.hw * b.hw + b.hd * b.hd).squareRoot() + pad
            for j in max(0, at(b.z - q))...min(n - 1, max(0, at(b.z + q))) {
                for i in max(0, at(b.x - q))...min(n - 1, max(0, at(b.x + q))) {
                    let dx = mid(i) - b.x, dz = mid(j) - b.z
                    if abs(dx * c - dz * s) < b.hw + pad, abs(dx * s + dz * c) < b.hd + pad { bad[j * n + i] = true }
                }
            }
        }
        for j in 0..<n { for i in 0..<n where i == 0 || j == 0 || i == n - 1 || j == n - 1 || !TownLand.open(mid(i), mid(j)) { bad[j * n + i] = true } }
    }
    private func at(_ v: Double) -> Int { Int(((v + Self.half) / Self.cell).rounded(.down)) }
    private func mid(_ i: Int) -> Double { (Double(i) + 0.5) * Self.cell - Self.half }
    func id(_ p: SIMD2<Double>) -> Int? { let i = at(p.x), j = at(p.y); return i < 0 || j < 0 || i >= n || j >= n ? nil : j * n + i }
    func free(_ p: SIMD2<Double>) -> Bool { id(p).map { !bad[$0] } ?? false }
    func center(_ k: Int) -> SIMD2<Double> { SIMD2(mid(k % n), mid(k / n)) }

    /// Ô trống gần nhất.
    func snap(_ p: SIMD2<Double>) -> SIMD2<Double> {
        if free(p) { return p }
        var best = p, far = Double.infinity
        for k in bad.indices where !bad[k] { let c = center(k), d = (c.x - p.x) * (c.x - p.x) + (c.y - p.y) * (c.y - p.y); if d < far { far = d; best = c } }
        return best
    }
    /// Loang từ một điểm: mỗi ô còn cách bao nhiêu bước, -1 là không tới được.
    func flood(_ p: SIMD2<Double>) -> [Int32] {
        var f = [Int32](repeating: -1, count: n * n)
        guard let s = id(snap(p)), !bad[s] else { return f }
        var a = 0, b = 1
        queue[0] = s; f[s] = 0
        while a < b {
            let k = queue[a]; a += 1
            for o in [1, -1, n, -n] where !bad[k + o] && f[k + o] < 0 { f[k + o] = f[k] + 1; queue[b] = k + o; b += 1 }
        }
        return f
    }
    func see(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Bool {
        let d = b - a, m = max(1, Int(((d.x * d.x + d.y * d.y).squareRoot() / 0.3).rounded(.up)))
        for i in 1...m where !free(a + d * (Double(i) / Double(m))) { return false }
        return true
    }
    /// Điểm nên bước tới: điểm xa nhất còn nhìn thẳng thấy, dọc đường xuống dốc của `f`.
    func next(_ f: [Int32], from p: SIMD2<Double>, to g: SIMD2<Double>) -> SIMD2<Double>? {
        if see(p, g) { return g }
        guard var k = id(p) else { return nil }
        if bad[k] || f[k] < 0 { let s = snap(p); return s == p ? nil : s }
        var best: SIMD2<Double>?
        for _ in 0..<16 {
            var m = k
            for o in [1, -1, n, -n] where !bad[k + o] && f[k + o] >= 0 && f[k + o] < f[m] { m = k + o }
            if m == k { break }
            k = m
            if best == nil || see(p, center(k)) { best = center(k) } else { break }
        }
        return best
    }
}

/// Dạo phố sau khi thắng ải: không zombie, chỉ đi và nhặt đồ kỷ niệm (GD duyệt, D15 mục 10).
final class TownWalk {
    static let speed = 4.6, reach = 1.3
    let data: TownData, nav: TownNav
    private(set) var at: SIMD2<Double>
    private(set) var goal: SIMD2<Double>?
    private(set) var found: [Bool]
    /// Món vừa nhặt ở bước này.
    private(set) var picked: Int?
    private(set) var moving = false
    private(set) var phase = 0.0
    /// Đang nhảy mừng, còn bao lâu.
    private(set) var joy = 0.0
    var auto = false
    /// Hướng cần gạt, độ dài tối đa 1; khác không thì bỏ đích đang tới.
    var stick = SIMD2<Double>.zero
    private var field: [Int32] = []
    private var seed: UInt64 = 9
    var count: Int { found.filter { $0 }.count }

    init(_ d: TownData) {
        data = d
        nav = TownNav(d.walls)
        at = nav.snap(d.start)
        found = [Bool](repeating: false, count: d.spots.count)
    }
    @discardableResult func go(to p: SIMD2<Double>) -> Bool {
        let g = nav.snap(p), f = nav.flood(g)
        guard let k = nav.id(nav.snap(at)), f[k] >= 0 else { return false }
        field = f; goal = g
        return true
    }
    func place(_ p: SIMD2<Double>) { at = nav.snap(p); goal = nil }
    func stop() { goal = nil }
    private func roll() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 33) / Double(1 << 31) }

    func step(_ dt: Double) {
        picked = nil; moving = false
        if joy > 0 { joy = max(0, joy - dt); return }
        let push = (stick.x * stick.x + stick.y * stick.y).squareRoot()
        if push > 0.15 {
            goal = nil
            slide(stick * (Self.speed * dt / max(1, push)))
        } else {
            if auto, goal == nil { wander() }
            if let g = goal {
                let d = g - at
                if (d.x * d.x + d.y * d.y).squareRoot() < 0.15 { goal = nil }
                else if let p = nav.next(field, from: at, to: g) {
                    let v = p - at, l = (v.x * v.x + v.y * v.y).squareRoot()
                    if l > 1e-6 { slide(v * (min(l, Self.speed * dt) / l)) }
                } else { goal = nil }
            }
        }
        for (i, s) in data.spots.enumerated() where !found[i] {
            let d = s - at
            if (d.x * d.x + d.y * d.y).squareRoot() < Self.reach { found[i] = true; picked = i; joy = 0.9; goal = nil; break }
        }
    }
    /// Trượt dọc tường chứ không khựng lại.
    private func slide(_ d: SIMD2<Double>) {
        let was = at
        if !nav.free(at) { at += d } else if nav.free(at + d) { at += d } else if nav.free(SIMD2(at.x + d.x, at.y)) { at.x += d.x } else if nav.free(SIMD2(at.x, at.y + d.y)) { at.y += d.y }
        let m = at - was, l = (m.x * m.x + m.y * m.y).squareRoot()
        phase += l * 2.1
        moving = l > 1e-5
    }
    private func wander() {
        let f = nav.flood(at)
        let left = data.spots.indices.filter { !found[$0] }.compactMap { i in nav.id(nav.snap(data.spots[i])).map { (i, f[$0]) } }.filter { $0.1 >= 0 }
        if let b = left.min(by: { $0.1 < $1.1 }) { go(to: data.spots[b.0]); return }
        let z = -44 + roll() * 82
        go(to: SIMD2(TownLand.road(z) + (roll() - 0.5) * 8, z))
    }
}
