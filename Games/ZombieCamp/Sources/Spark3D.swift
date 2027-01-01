import Foundation
import simd

/// Hạt hiệu ứng của trận 3D: tia lửa, bụi, đất đá, vệt chém, đốm hồn. Chỉ lo chuyển động; Ink3D lo vẽ.
/// Đơn vị là đơn vị cảnh (40 điểm), y là chiều cao.
final class Spark3D {
    /// Số khớp với sparkF trong shader.
    enum Look: Float { case glow = 0, puff = 1, chunk = 2, star = 3, slash = 4, flame = 5, streak = 10, wisp = 11, ring = 20, hole = 21, disc = 22 }
    struct Bit {
        var look: Look
        var p: SIMD3<Float>, v = SIMD3<Float>.zero
        var size: Float, grow: Float = 0
        var tint: SIMD4<Float> = SIMD4(1, 1, 1, 1)
        var life: Float, age: Float = 0
        var fall: Float = 0, drag: Float = 0
        var rot: Float = 0, spin: Float = 0
        var seed: Float = .random(in: 0...1), cover: Float = 0
        var shape = SIMD3<Float>(1, 1, 1)
        /// Dài thêm theo hướng bay, cho tia lửa.
        var trail: Float = 0
        var fade = true
    }
    struct Lamp { var p: SIMD3<Float>; var tint: SIMD3<Float>; var reach: Float; var power: Float; var life: Float; var age: Float = 0 }
    /// Bốn vec4 đúng như struct Bit trong shader.
    struct Raw { var a, b, c, d: SIMD4<Float> }

    private(set) var bits: [Bit] = []
    private(set) var lamps: [Lamp] = []
    /// Bụi và quầng sáng nhường chỗ cho vệt chém, đạn và vòng báo đòn.
    private let soft = 430, limit = 640

    static let fire = SIMD4<Float>(2.1, 0.9, 0.14, 1), jade = SIMD4<Float>(0.05, 1.1, 0.78, 1)
    static let dust = SIMD4<Float>(0.66, 0.52, 0.36, 1), soil = SIMD4<Float>(0.24, 0.15, 0.09, 1), wood = SIMD4<Float>(0.62, 0.34, 0.14, 1)

    func clear() { bits = []; lamps = [] }
    func add(_ b: Bit) {
        let minor = b.look == .puff || b.look == .glow || b.look == .chunk || b.look == .wisp
        if bits.count < (minor ? soft : limit) { bits.append(b) }
    }
    func lamp(_ p: SIMD3<Float>, _ c: SIMD3<Float>, _ reach: Float, _ power: Float, _ life: Float) { lamps.append(Lamp(p: p, tint: c, reach: reach, power: power, life: life)) }

    func step(_ dt: Float) {
        guard dt > 0 else { return }
        for i in bits.indices {
            bits[i].age += dt
            guard bits[i].age > 0 else { continue }
            bits[i].v.y -= bits[i].fall * dt
            bits[i].v *= exp(-bits[i].drag * dt)
            bits[i].p += bits[i].v * dt
            bits[i].size += bits[i].grow * dt
            bits[i].rot += bits[i].spin * dt
            // Mảnh vụn chạm đất thì nảy một cái rồi nằm yên
            if bits[i].fall > 0, bits[i].p.y < 0.06 {
                bits[i].p.y = 0.06
                bits[i].v = SIMD3(bits[i].v.x * 0.45, abs(bits[i].v.y) * 0.28, bits[i].v.z * 0.45)
                bits[i].spin *= 0.4
            }
        }
        bits.removeAll { $0.age >= $0.life }
        for i in lamps.indices { lamps[i].age += dt }
        lamps.removeAll { $0.age >= $0.life }
    }

    func raw(ground: Bool) -> [Raw] {
        var out: [Raw] = []
        for b in bits where b.age >= 0 && (b.look.rawValue >= 20) == ground {
            let t: Float = b.age / b.life
            var c = b.tint
            if b.fade, b.look != .star, b.look != .slash, b.look != .hole { c.w *= b.look == .puff ? 1 : min(1, (1 - t) * 2.2) }
            var s = b.shape
            if b.look == .streak { s = b.v * b.trail; let l = simd_length(s); if l < 0.02 { continue } }
            if b.look == .wisp { s = SIMD3(b.v.x * 0.12, 0.22 + b.v.y * 0.05, 0) * (1 - t * 0.5) }
            let size: Float = b.look == .chunk && t > 0.75 ? b.size * (1 - t) * 4 : b.size
            out.append(Raw(a: SIMD4(b.p, size), b: SIMD4(s, b.look.rawValue), c: c, d: SIMD4(b.rot, t, b.seed, b.cover)))
        }
        return out
    }

    /// Bốn đèn mạnh nhất lúc này.
    func lights() -> [(SIMD4<Float>, SIMD4<Float>)] {
        let live = lamps.map { l -> (Lamp, Float) in (l, l.power * (1 - l.age / l.life)) }.sorted { $0.1 > $1.1 }.prefix(4)
        return live.map { (SIMD4($0.0.p, $0.0.reach), SIMD4($0.0.tint, $0.1)) }
    }

    // MARK: - Công thức

    private func r(_ a: Float, _ b: Float) -> Float { .random(in: a...b) }

    func glow(_ p: SIMD3<Float>, _ size: Float, _ c: SIMD4<Float>, life: Float, wait: Float = 0) {
        add(Bit(look: .glow, p: p, size: size, tint: c, life: life, age: -wait))
    }
    func dust(_ p: SIMD3<Float>, _ n: Int, spread: Float, size: Float, tint: SIMD4<Float> = Spark3D.dust, up: Float = 0.5, life: Float = 0.6, wait: Float = 0) {
        for _ in 0..<n {
            let a = r(0, 6.28), k = r(0.3, 1)
            add(Bit(look: .puff, p: p + SIMD3(cos(a) * spread * 0.3, r(0.05, 0.2), sin(a) * spread * 0.2), v: SIMD3(cos(a) * spread * 2.4 * k, up * r(0.5, 1.5), sin(a) * spread * 1.3 * k),
                    size: size * r(0.4, 0.8), grow: size * 0.6, tint: tint, life: life * r(0.7, 1.15), age: -wait, drag: 3.4, rot: r(0, 6), cover: 1))
        }
    }
    func chips(_ p: SIMD3<Float>, _ n: Int, tint: SIMD4<Float>, power: Float, size: Float, long: Float = 1, wait: Float = 0) {
        for _ in 0..<n {
            let a = r(0, 6.28), k = power * r(0.35, 1)
            add(Bit(look: .chunk, p: p + SIMD3(r(-0.25, 0.25), r(0, 0.3), r(-0.1, 0.1)), v: SIMD3(cos(a) * k, r(0.7, 1.25) * power * 1.1, sin(a) * k * 0.7), size: size * r(0.6, 1.2), tint: tint * SIMD4(SIMD3(repeating: r(0.75, 1.2)), 1),
                    life: r(0.7, 1.1), age: -wait, fall: 13, rot: r(0, 6), spin: r(-12, 12), cover: 1, shape: SIMD3(long, 1, 1)))
        }
    }
    func sparks(_ p: SIMD3<Float>, _ n: Int, dir: SIMD2<Float>, wide: Float, power: Float, tint: SIMD4<Float> = Spark3D.fire, wait: Float = 0) {
        let base = atan2(dir.y, dir.x)
        for _ in 0..<n {
            let a = base + r(-wide, wide), k = power * r(0.4, 1.2)
            add(Bit(look: .streak, p: p, v: SIMD3(cos(a) * k, sin(a) * k, r(-0.2, 0.3) * k), size: r(0.045, 0.085), tint: tint, life: r(0.16, 0.38), age: -wait, drag: 4.5, trail: 0.055))
        }
    }
    func embers(_ p: SIMD3<Float>, _ n: Int, spread: Float, rise: Float, tint: SIMD4<Float> = Spark3D.fire, life: Float = 0.9) {
        for _ in 0..<n { add(Bit(look: .glow, p: p + SIMD3(r(-spread, spread), r(-spread, spread) * 0.6, 0), v: SIMD3(r(-1, 1) * spread * 2, rise * r(0.5, 1.3), 0), size: r(0.07, 0.14), tint: tint, life: life * r(0.6, 1.2), drag: 1.2)) }
    }
    func wisps(_ p: SIMD3<Float>, _ n: Int, spread: Float, tint: SIMD4<Float> = Spark3D.jade) {
        for _ in 0..<n { add(Bit(look: .wisp, p: p + SIMD3(r(-spread, spread), r(-0.3, 0.5), 0.2), v: SIMD3(r(-0.5, 0.5), r(1.2, 2.8), 0), size: r(0.07, 0.15), tint: tint, life: r(0.5, 0.95), cover: 0.55)) }
    }
    func ring(_ p: SIMD3<Float>, to radius: Float, _ c: SIMD4<Float>, life: Float, wait: Float = 0, flat: Float = 0) {
        add(Bit(look: .ring, p: SIMD3(p.x, 0.03, p.z), size: radius * 0.2, grow: radius * 0.8 / life, tint: c, life: life, age: -wait, cover: flat))
    }

    /// Vung gậy: vệt lưỡi liềm quét về phía `angle` (góc trên màn hình).
    func swing(_ p: SIMD3<Float>, angle: Float, flip: Bool, size: Float, wait: Float) {
        add(Bit(look: .slash, p: p, size: size * 0.9, grow: size * 0.9, life: 0.26, age: -wait, rot: angle, cover: 0.9, shape: SIMD3(1, flip ? -1 : 1, 1)))
    }
    /// Trúng đòn: chớp, tia lửa theo hướng đánh, bụi dưới chân.
    func hit(_ p: SIMD3<Float>, dir: SIMD2<Float>, k: Float) {
        add(Bit(look: .star, p: p, size: 0.95 * k, grow: 2.2 * k, life: 0.17, rot: r(0, 6), cover: 0.95))
        glow(p, 2.6 * k, SIMD4(1, 0.45, 0.1, 0.32), life: 0.2)
        sparks(p, 12, dir: dir, wide: 0.9, power: 9 * k)
        dust(SIMD3(p.x, 0, p.z), 5, spread: 0.8 * k, size: 0.42 * k)
        chips(SIMD3(p.x, 0.1, p.z), 4, tint: Self.soil, power: 2.8, size: 0.09)
        lamp(p + SIMD3(0, 0.2, 0.8), SIMD3(1.5, 0.75, 0.25), 6.5, 1.1, 0.24)
    }
    /// Hạ gục: nổ to hơn, có vòng sóng.
    func kill(_ p: SIMD3<Float>, k: Float) {
        add(Bit(look: .star, p: p, size: 1.35 * k, grow: 3.4 * k, life: 0.24, rot: r(0, 6), cover: 0.95))
        glow(p, 4 * k, SIMD4(1, 0.45, 0.1, 0.35), life: 0.3)
        sparks(p, 22, dir: SIMD2(0, 1), wide: 3.1, power: 11 * k)
        ring(p, to: 2.3 * k, SIMD4(1.4, 0.7, 0.2, 0.9), life: 0.4)
        dust(SIMD3(p.x, 0, p.z), 9, spread: 1.3 * k, size: 0.55 * k, life: 0.75)
        chips(SIMD3(p.x, 0.1, p.z), 7, tint: Self.soil, power: 3.6, size: 0.11)
        lamp(p + SIMD3(0, 0.3, 1), SIMD3(1.5, 0.75, 0.25), 9, 1.4, 0.35)
    }
    /// Zombie trồi lên: hố đất, đất bắn, ánh xanh dưới hố.
    func rise(_ p: SIMD3<Float>, k: Float) {
        add(Bit(look: .hole, p: SIMD3(p.x, 0.025, p.z), size: 0.25 * k, grow: 0, life: 1.7, cover: 1, shape: SIMD3(4, 1, 3.2)))
        chips(p, 10, tint: Self.soil, power: 3.6 * k, size: 0.12 * k, wait: 0.08)
        chips(p, 6, tint: Self.soil, power: 2.6 * k, size: 0.1 * k, wait: 0.35)
        dust(p, 7, spread: 0.9 * k, size: 0.45 * k, tint: SIMD4(0.42, 0.33, 0.25, 1), wait: 0.06)
        lamp(p + SIMD3(0, 0.5, 0.4), SIMD3(0.1, 1.2, 0.8), 4.5, 0.8, 1.1)
    }
    /// Tên lửa từ tháp: một vệt sáng bay tới đích.
    func bolt(from a: SIMD3<Float>, to b: SIMD3<Float>, time: Float) {
        let d = b - a, v = d / max(0.05, time), n = simd_normalize(d)
        add(Bit(look: .streak, p: a, v: v, size: 0.15, tint: SIMD4(2.1, 1.0, 0.18, 1), life: time, trail: 1.15 / max(1, simd_length(v)), fade: false))
        add(Bit(look: .glow, p: a, v: v, size: 0.6, tint: SIMD4(1.4, 0.7, 0.16, 0.6), life: time, fade: false))
        add(Bit(look: .star, p: a + n * 0.3, size: 0.4, grow: 1.5, life: 0.11, rot: r(0, 6), cover: 0.9))
        lamp(a, SIMD3(1.4, 0.8, 0.3), 3.5, 0.7, 0.16)
        let k = SIMD2<Float>(d.x, d.y - d.z * 0.5)
        add(Bit(look: .star, p: b, size: 0.5, grow: 1.6, life: 0.13, age: -time, rot: r(0, 6), cover: 0.9))
        sparks(b, 6, dir: k, wide: 1.1, power: 6, wait: time)
        for i in 1...4 { add(Bit(look: .glow, p: a + d * (Float(i) / 5), size: 0.16, tint: SIMD4(1.6, 0.7, 0.12, 0.8), life: 0.22, age: -time * Float(i) / 5)) }
    }
    /// Công trình hiện ra hay lên cấp: vòng vàng và bụi sáng bay lên.
    func cheer(_ p: SIMD3<Float>, wait: Float = 0) {
        ring(p, to: 2.4, SIMD4(1.5, 1.05, 0.3, 1), life: 0.5, wait: wait)
        glow(p + SIMD3(0, 1, 0), 4, SIMD4(1, 0.7, 0.2, 0.3), life: 0.5, wait: wait)
        for _ in 0..<16 { add(Bit(look: .glow, p: p + SIMD3(r(-1.1, 1.1), r(0, 1.2), 0.6), v: SIMD3(0, r(1.5, 3.4), 0), size: r(0.09, 0.17), tint: SIMD4(2, 1.4, 0.4, 1), life: r(0.5, 1), age: -wait, drag: 1)) }
    }
    /// Sập: ván gỗ văng, khói cuộn.
    func crash(_ p: SIMD3<Float>) {
        chips(p + SIMD3(0, 0.7, 0), 20, tint: Self.wood, power: 5, size: 0.17, long: 2.6)
        dust(p, 14, spread: 1.9, size: 0.8, tint: SIMD4(0.40, 0.34, 0.31, 1), up: 1.6, life: 1.15)
        sparks(p + SIMD3(0, 0.8, 0.5), 14, dir: SIMD2(0, 1), wide: 1.5, power: 8)
        ring(p, to: 2.8, SIMD4(1.1, 0.6, 0.25, 0.8), life: 0.45)
        lamp(p + SIMD3(0, 1, 1), SIMD3(1.4, 0.6, 0.2), 8, 1.1, 0.4)
    }
    /// Trùm đập đất.
    func slam(_ p: SIMD3<Float>, k: Float) {
        add(Bit(look: .hole, p: SIMD3(p.x, 0.025, p.z), size: 0.28 * k, life: 1.3, cover: 1, shape: SIMD3(4, 1, 3.2)))
        ring(p, to: 4.2 * k, SIMD4(1.5, 0.75, 0.25, 1), life: 0.45)
        ring(p, to: 3.0 * k, SIMD4(1.2, 0.4, 0.1, 0.8), life: 0.5, wait: 0.08)
        add(Bit(look: .star, p: p + SIMD3(0, 0.4, 0.6), size: 1.6 * k, grow: 4, life: 0.24, rot: r(0, 6), cover: 0.95))
        dust(p, 18, spread: 2.9 * k, size: 0.48 * k, up: 0.8, life: 0.85)
        chips(p, 16, tint: Self.soil, power: 5.5, size: 0.17)
        sparks(p + SIMD3(0, 0.3, 0.5), 20, dir: SIMD2(0, 1), wide: 1.6, power: 11)
        lamp(p + SIMD3(0, 0.8, 1), SIMD3(1.5, 0.7, 0.25), 11, 1.6, 0.42)
    }
}
