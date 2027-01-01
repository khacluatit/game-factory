import Foundation
import simd

/// Một thân hình 3D: nhận tên khung của bản 2D (walk, idle, atk1…) rồi bẻ khớp cho đúng dáng đó. Không biết gì về đồ họa.
final class Body3D {
    enum Kind { case hero, walker, runner, boss, blanket, kid, stilts, rider, market }
    /// Tư thế 9 khớp: hông, thân, đầu, tay trái, cẳng trái, tay phải, cẳng phải, chân trái, chân phải.
    struct Pose {
        var hip = SIMD3<Float>.zero, body = SIMD3<Float>.zero, head = SIMD3<Float>.zero
        var armL = SIMD3<Float>.zero, foreL = SIMD3<Float>.zero, armR = SIMD3<Float>.zero, foreR = SIMD3<Float>.zero
        var legL = SIMD3<Float>.zero, legR = SIMD3<Float>.zero
        var y: Float = 0, pitch: Float = 0, roll: Float = 0
        var list: [SIMD3<Float>] { [hip, body, head, armL, foreL, armR, foreR, legL, legR] }
    }

    let kind: Kind
    var model: String
    let size: Float
    private(set) var yaw: Float
    private var goal: Float
    private(set) var joints = [SIMD3<Float>](repeating: .zero, count: 9)
    private(set) var y: Float = 0, pitch: Float = 0
    private var fresh = true
    private var clock = Float.random(in: 0...6)
    private var last: SIMD2<Float>?
    /// Mức đang bước, 0…1; dùng cho áo choàng bay.
    private(set) var going: Float = 0
    var flash: Float = 0
    /// Thời gian kể từ lúc gục; nil là còn đứng.
    var down: Float?
    var spot = SIMD2<Float>.zero
    /// Hướng thật sự vẽ ra: không bao giờ quay hẳn lưng về máy quay, để luôn thấy mặt.
    private(set) var seen: Float = 0
    private(set) var roll: Float = 0
    /// Đã thắp đèn lúc tan, và số hạt còn nợ.
    var lit = false, ooze: Float = 0

    init(_ kind: Kind, model: String, size: Float, yaw: Float = 0) {
        self.kind = kind
        self.model = model
        self.size = size
        self.yaw = yaw
        goal = yaw
    }

    func look(at p: SIMD2<Float>) { let d = p - spot; if simd_length(d) > 0.05 { goal = atan2(d.x, d.y) } }

    func step(_ dt: Float, at p: SIMD2<Float>, clip: String, phase: Float) {
        spot = p
        clock += dt
        flash = max(0, flash - dt * 6)
        let walking = clip.hasPrefix("walk")
        if let o = last, down == nil {
            let d = p - o
            if walking, simd_length(d) > 0.004 { goal = atan2(d.x, d.y) }
        }
        last = p
        let turn = atan2(sin(goal - yaw), cos(goal - yaw))
        yaw += turn * min(1, dt * (kind == .hero ? 14 : 9))
        let w = atan2(sin(yaw), cos(yaw)), m = abs(w)
        let show: Float = m > 1.25 ? (1.25 + (m - 1.25) * 0.35) * (w < 0 ? -1 : 1) : w
        seen = fresh ? show : seen + (show - seen) * min(1, dt * 16)
        going += ((walking || clip.hasPrefix("atk") ? 1 : 0) - going) * min(1, dt * 7)
        if let t = down { down = t + dt }
        var q: Float = 20
        let want = pose(clip, phase, &q)
        let k = fresh ? 1 : 1 - exp(-dt * q)
        fresh = false
        for (i, a) in want.list.enumerated() { joints[i] += (a - joints[i]) * k }
        y += (want.y - y) * k
        pitch += (want.pitch - pitch) * k
        roll += (want.roll - roll) * k
        if kind == .rider, down == nil { let a = going * clock * 9; joints[7] = SIMD3(a, 0, 0); joints[8] = SIMD3(a, 0, 0) }
    }

    private func v(_ x: Float, _ y: Float, _ z: Float) -> SIMD3<Float> { SIMD3(x, y, z) }

    private func pose(_ clip: String, _ f: Float, _ q: inout Float) -> Pose {
        let w: Float = clip.hasPrefix("walk") ? 1 : 0, s = sin(f), c = abs(cos(f)), t = clock
        var p = Pose()
        if kind == .hero {
            let b = sin(t * 2.2)
            p.hip = v(0, s * 0.12 * w, 0)
            p.body = v(0.12 * w + 0.015 * b, -s * 0.2 * w, 0)
            p.head = v(-0.05 * w + 0.025 * b, s * 0.1 * w + sin(t * 0.7) * 0.18 * (1 - w), 0.03 * b)
            p.armL = v(s * 0.85 * w + 0.04 * b, 0, 0.42 - 0.1 * w); p.foreL = v(-0.35 - 0.55 * w, 0, 0)
            p.armR = v(-s * 0.35 * w - 0.2, 0, -0.42); p.foreR = v(-1.75 + 0.06 * b, 0, 0.1)
            p.legL = v(-s * 0.9 * w, 0, 0.05); p.legR = v(s * 0.9 * w, 0, -0.05)
            p.y = (c * 0.07 - 0.02) * w
            q = 18
            switch clip {
            case "atk1", "atk2":
                q = 38
                p.body = v(-0.22, -0.55, 0); p.armR = v(-2.6, 0, -0.7); p.foreR = v(-0.9, 0, 0); p.armL = v(-0.6, 0, 0.6); p.legL = v(-0.35, 0, 0.05); p.legR = v(0.3, 0, -0.05)
            case "atk3", "atk4":
                q = clip == "atk3" ? 44 : 22
                p.body = v(0.26, 0.5, 0); p.head = v(-0.15, -0.4, 0); p.armR = v(-1.15, 0, 0.05); p.foreR = v(-0.25, 0, 0); p.armL = v(0.7, 0, 0.7)
                p.legL = v(-0.7, 0, 0.05); p.legR = v(0.6, 0, -0.05); p.y = -0.07
            default: break
            }
            return p
        }
        if clip == "rise" {
            // Chống tay trồi lên
            p.body = v(0.15, 0, 0.12 * sin(t * 9)); p.head = v(-0.3, 0.2 * sin(t * 6), 0); p.armL = v(-2.3, 0, 0.9); p.armR = v(-2.3, 0, -0.9); p.foreL = v(-0.6, 0, 0); p.foreR = v(-0.6, 0, 0)
            if kind == .rider || kind == .blanket { p.armL = .zero; p.armR = .zero; p.foreL = .zero; p.foreR = .zero; p.pitch = -0.3 }
            if kind == .market { p.armL = v(-2.75, 0, 0.35); p.armR = v(-2.75, 0, -0.35) }
            return p
        }
        let boss = kind == .boss
        if down != nil, kind == .rider { q = 9; p.roll = 1.3; p.head = v(0, 0.7, 0); return p }
        if down == nil, kind == .rider || kind == .blanket || kind == .kid || kind == .stilts || kind == .market { return odd(clip, f, &q) }
        if down != nil {
            q = 10
            p.pitch = -1.45; p.body = v(-0.05, 0, 0); p.head = v(0.12, 0.35, 0); p.armL = v(-2.4, 0, 0.8); p.armR = v(-0.5, 0, -1.1)
            p.foreL = v(-0.3, 0, 0); p.foreR = v(-0.3, 0, 0); p.legL = v(-0.35, 0, 0.2); p.legR = v(-0.1, 0, -0.2)
            return p
        }
        let b = sin(t * 1.6)
        q = 14
        if kind == .runner {
            p.hip = v(0, s * 0.2 * w, 0)
            p.body = v(0.36 * w + 0.12 + 0.04 * b, -s * 0.3 * w, 0)
            p.head = v(-0.25 * w + 0.03 * b, s * 0.15 * w, 0.08 * sin(t * 3))
            p.armL = v(s * 1.1 * w - 0.2, 0, 0.3); p.foreL = v(-1.5 * w - 0.3, 0, 0)
            p.armR = v(-s * 1.1 * w - 0.2, 0, -0.3); p.foreR = v(-1.5 * w - 0.3, 0, 0)
            p.legL = v(-s * 1.05 * w - 0.1, 0, 0.04); p.legR = v(s * 1.05 * w - 0.1, 0, -0.04)
            p.y = c * 0.12 * w
            q = 22
        } else if boss {
            p.body = v(0.14 + 0.03 * b, s * 0.12 * w, -s * 0.07 * w); p.head = v(-0.06 + 0.04 * b, sin(t * 0.7) * 0.2, 0.05 * b)
            p.armL = v(-0.35 + 0.35 * s * w, 0, 0.38 + 0.03 * b); p.foreL = v(-0.5, 0, 0)
            p.armR = v(-0.55 - 0.15 * s * w, 0, -0.3); p.foreR = v(-1.35 + 0.05 * b, 0, 0.1)
            p.legL = v(-s * 0.45 * w, 0, 0.05); p.legR = v(s * 0.45 * w, 0, -0.05)
            p.y = c * 0.05 * w - 0.02
        } else {
            p.hip = v(0, 0, s * 0.1 * w)
            p.body = v(0.33 + 0.04 * b, s * 0.16 * w, -s * 0.1 * w + 0.03 * b)
            p.head = v(-0.2 + 0.05 * b, sin(t * 0.9) * 0.15, 0.13 * sin(t * 1.1))
            p.armL = v(-1.15 + 0.2 * s * w + 0.06 * b, 0, 0.22); p.foreL = v(-0.45, 0, 0)
            p.armR = v(-0.95 - 0.2 * s * w - 0.06 * b, 0, -0.22); p.foreR = v(-0.55, 0, 0)
            let fore: Float = max(-0.35, s) * 0.62 * w, back: Float = max(-0.35, -s) * 0.62 * w
            p.legL = v(-fore - 0.08, 0, 0.06); p.legR = v(-back + 0.08, 0, -0.06)
            p.y = c * 0.035 * w - 0.02
        }
        switch clip {
        case "atk1", "atk2":
            q = 20
            p.body = v(-0.2, boss ? -0.2 : 0, 0); p.head = v(-0.3, 0, 0)
            p.armL = v(boss ? -2.5 : -2.7, 0, boss ? 0.6 : 0.35); p.armR = v(-2.7, 0, boss ? -0.55 : -0.35)
            p.foreL = v(-0.5, 0, 0); p.foreR = v(boss ? -0.7 : -0.5, 0, 0)
        case "atk3", "atk4":
            q = clip == "atk3" ? 36 : 16
            p.body = v(boss ? 0.5 : 0.62, boss ? 0.2 : 0, 0); p.head = v(-0.3, 0, 0)
            p.armL = v(-1.1, 0, 0.05); p.armR = v(boss ? -0.95 : -1.1, 0, -0.05); p.foreL = v(-0.1, 0, 0); p.foreR = v(boss ? -0.45 : -0.1, 0, 0)
            p.legL = v(-0.45, 0, 0.05); p.legR = v(0.35, 0, -0.05); p.y = -0.05
        case "hurt1":
            q = 34
            p.body = v(-0.45, 0.3, 0.15); p.head = v(-0.3, -0.3, 0.3); p.armL = v(-0.7, 0, 1.2); p.armR = v(-0.4, 0, -1.2); p.legR = v(-0.7, 0, 0)
        default: break
        }
        return p
    }

    /// Dáng riêng của năm loại mới.
    private func odd(_ clip: String, _ f: Float, _ q: inout Float) -> Pose {
        let w: Float = clip.hasPrefix("walk") ? 1 : 0, s = sin(f), c = abs(cos(f)), t = clock, b = sin(t * 1.9)
        let wind = clip == "atk1" || clip == "atk2", blow = clip == "atk3" || clip == "atk4", hurt = clip == "hurt1"
        var p = Pose()
        q = wind ? 20 : blow ? (clip == "atk3" ? 38 : 16) : hurt ? 34 : 15
        switch kind {
        case .blanket:
            p.body = v(0.06 + 0.03 * b, s * 0.14 * w, s * 0.13 * w); p.head = v(0.05 * b, sin(t * 0.8) * 0.2, -s * 0.08 * w)
            p.legL = v(-s * 0.7 * w, 0, 0); p.legR = v(s * 0.7 * w, 0, 0); p.y = c * 0.07 * w
            if wind { p.body = v(-0.35, 0, 0); p.head = v(-0.25, 0, 0); p.y = 0.05 }
            if blow { p.body = v(0.5, 0, 0); p.head = v(0.1, 0, 0); p.y = -0.05 }
            if hurt { p.body = v(-0.4, 0.3, 0.2) }
        case .kid:
            p.body = v(0.14 + 0.03 * b, -s * 0.15 * w, 0); p.head = v(-0.05 + 0.04 * b, sin(t) * 0.16, 0.07 * s * w)
            p.armL = v(-0.75 + 0.1 * b, 0, -0.1); p.foreL = v(-1.35, 0, 0); p.armR = v(-0.7 - 0.1 * b, 0, 0.1); p.foreR = v(-1.3, 0, 0)
            p.legL = v(-s * 0.85 * w, 0, 0.05); p.legR = v(s * 0.85 * w, 0, -0.05); p.y = c * 0.06 * w
            // Hít hơi ngửa cổ rồi hắt xì gập người
            if wind { p.body = v(-0.35, 0, 0); p.head = v(-0.6, 0, 0.1 * sin(t * 30)); p.armL = v(-0.5, 0, 0.5); p.armR = v(-0.5, 0, -0.5) }
            if blow { p.body = v(0.65, 0, 0); p.head = v(0.3, 0, 0); p.armL = v(0.5, 0, 0.6); p.armR = v(0.5, 0, -0.6); p.foreL = v(-0.3, 0, 0); p.foreR = v(-0.3, 0, 0); p.y = -0.04 }
            if hurt { p.body = v(-0.4, 0.3, 0.1); p.head = v(-0.3, 0, 0.3); p.armL = v(-0.6, 0, 1); p.armR = v(-0.6, 0, -1) }
        case .stilts:
            p.hip = v(0, 0, s * 0.07 * w); p.body = v(0.2 + 0.03 * b, s * 0.12 * w, -s * 0.12 * w + 0.03 * b); p.head = v(-0.1, sin(t * 0.9) * 0.15, 0.08 * b)
            p.armL = v(-1.2 + 0.2 * s * w, 0, 0.25); p.foreL = v(-0.3, 0, 0); p.armR = v(-1.0 - 0.2 * s * w, 0, -0.25); p.foreR = v(-0.45, 0, 0)
            p.legL = v(-s * 0.36 * w, 0, 0.09); p.legR = v(s * 0.36 * w, 0, -0.09); p.y = c * 0.05 * w
            if wind { p.body = v(-0.2, 0, 0); p.armL = v(-2.6, 0, 0.4); p.armR = v(-2.6, 0, -0.4); p.legR = v(-0.5, 0, -0.1) }
            if blow { p.body = v(0.6, 0, 0); p.head = v(-0.3, 0, 0); p.armL = v(-0.9, 0, 0.1); p.armR = v(-0.9, 0, -0.1); p.legL = v(-0.3, 0, 0.15); p.legR = v(0.3, 0, -0.15); p.y = -0.05 }
            if hurt { p.body = v(-0.4, 0.3, 0.2); p.armL = v(-0.6, 0, 1.3); p.armR = v(-0.6, 0, -1.3) }
        case .market:
            p.body = v(0.05 + 0.02 * b, s * 0.12 * w, s * 0.09 * w); p.head = v(-0.03 * b, 0, -s * 0.07 * w)
            p.armL = v(-2.75, 0, 0.3 + 0.03 * b); p.armR = v(-2.75, 0, -0.3 - 0.03 * b); p.foreL = v(-0.15, 0, 0); p.foreR = v(-0.15, 0, 0)
            p.legL = v(-s * 0.6 * w, 0, 0.05); p.legR = v(s * 0.6 * w, 0, -0.05); p.y = c * 0.06 * w
            if wind { p.body = v(-0.3, 0, 0); p.head = v(-0.1, 0, 0) }
            if blow { p.body = v(0.45, 0.2, 0); p.armR = v(-1.4, 0, -0.1); p.foreR = v(-0.1, 0, 0) }
        default:
            // Xe Ôm: rung máy, lắc đầu xe, nhấc bánh trước khi lấy đà
            p.body = v(0.02 * sin(t * 26), 0, 0.05 * s * w + 0.015 * sin(t * 31)); p.head = v(0, 0.22 * sin(t * 2.6), 0); p.y = 0.03 * abs(sin(t * 13))
            if wind { p.pitch = -0.38; p.y = 0.1 }
            if blow { p.pitch = 0.2; p.head = v(0.1, 0, 0) }
            if hurt { p.pitch = -0.2; p.roll = 0.25 }
        }
        return p
    }
}
