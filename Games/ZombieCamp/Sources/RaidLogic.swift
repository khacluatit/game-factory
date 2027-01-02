import Foundation

// Trận đột kích: luật thuần Swift. Vòng chính: địch báo đòn → né → địch hở sườn → dồn chiêu.
// Mỗi trại có một mối nguy riêng; lúc giữ lửa thì zombie kéo tới dập.

struct RaidUnit {
    let id: Int
    /// 0 đội mình, 1 đội giữ điểm, 2 zombie.
    let side: Int
    /// Tranh: 0…12 đồng đội, −1 Minh, −2 trưởng trại kia, −3 zombie, −4 Tháp, −5 Hàng rào, −6 nồi súp.
    let look: Int
    var role: Role?
    var star = 0
    var pos: Vec
    var home: Vec
    var hp: Double
    var maxHP: Double
    var damage: Double
    var interval = 1.0
    var range: Double
    var speed: Double
    var cooldown = 0.5
    var skillLeft = 0.0
    var stun = 0.0, slow = 0.0, rage = 0.0, haste = 0.0
    /// Hở sườn sau khi đánh hụt: đứng im, trúng đòn nào cũng đau gấp 1,7.
    var open = 0.0
    /// Khiên đỡ thay máu.
    var shield = 0.0
    /// Zombie đã tỉnh giấc vì lửa: đuổi từ xa.
    var awake = false
    /// Người giữ chốt của một đường: không rời chốt, đi đường kia thì không gặp.
    var post = false
    var up: Bool { hp > 0 }
    var walks: Bool { speed > 0 }
}

/// Các đòn có báo trước. Ba cái đầu của trưởng trại và chung; còn lại là mối nguy riêng từng trại.
enum Peril: Int { case slam, dash, snare, gate, fruit, train, log }

/// Một vùng nguy: hình viên thuốc từ a tới b, dày 2r. a trùng b thì là vòng tròn.
struct Danger {
    let id: Int
    let kind: Peril
    /// Ai ra đòn; nil là do sân.
    let by: Int?
    let a, b: Vec
    let r: Double
    /// Giây báo trước, giây chạy từ a tới b (0 là nổ ngay), độ dài thân đang chạy.
    let warn, run, len: Double
    let damage: Double
    /// Đánh cả bên giữ điểm và zombie: dụ được địch vào.
    let all: Bool
    var t = 0.0
    var struck: Set<Int> = []
    var near = false
    /// Minh từng đứng trong vùng lúc báo đòn: có vậy thì né mới tính.
    var aimed = false
    /// Bị ngắt giữa chừng; dọn ở cuối bước, không xóa lúc đang duyệt.
    var off = false
    var live: Bool { t >= warn }
    var done: Bool { off || t >= warn + run + 0.001 }
    /// Đầu đang chạy, 0 tới 1.
    var gone: Double { run <= 0 ? 1 : min(1, max(0, (t - warn) / run)) }
    var head: Vec { Vec(x: a.x + (b.x - a.x) * gone, y: a.y + (b.y - a.y) * gone) }
    static func gap(_ p: Vec, _ a: Vec, _ b: Vec) -> Double {
        let dx = b.x - a.x, dy = b.y - a.y, l = dx * dx + dy * dy
        guard l > 0 else { return p.distance(to: a) }
        let k = min(1, max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l))
        return p.distance(to: Vec(x: a.x + dx * k, y: a.y + dy * k))
    }
    func covers(_ p: Vec, pad: Double = 0) -> Bool { Self.gap(p, a, b) < r + pad }
    /// Phần thân đang đánh lúc này.
    func bites(_ p: Vec) -> Bool {
        guard run > 0 else { return covers(p) }
        let h = head, l = max(1, a.distance(to: b)), k = min(len, a.distance(to: h)) / l
        return Self.gap(p, Vec(x: h.x - (b.x - a.x) * k, y: h.y - (b.y - a.y) * k), h) < r
    }
}

enum RaidEvent {
    case hit(from: Int, to: Int, damage: Int, strong: Bool)
    /// Trúng đòn có báo trước.
    case sting(to: Int, damage: Int, kind: Peril)
    /// Đèn đốt: nhẹ và đều, không phải một cú đánh.
    case burn(to: Int, damage: Int)
    case down(Int)
    case rise(Int)
    case skill(unit: Int, look: Int, star: Int)
    case danger(Danger)
    case strike(Danger)
    /// Né sát nút.
    case dodge
    case opened(Int)
    case burst
    case ambush(Int)
    case gust(Double)
    case brew(Int)
    case horde
    case won, lost
}

/// Địa hình có vật cản: khối chữ nhật không đi qua, không nhìn hay đánh xuyên được. Sân không có khối thì mọi thứ như cũ.
struct RaidField {
    struct Block: Equatable {
        var x0, y0, x1, y1: Double
        func holds(_ p: Vec, _ pad: Double) -> Bool { p.x > x0 - pad && p.x < x1 + pad && p.y > y0 - pad && p.y < y1 + pad }
        /// Đoạn thẳng a-b có cắt khối (nới thêm pad) không.
        func cuts(_ a: Vec, _ b: Vec, _ pad: Double) -> Bool {
            var lo = 0.0, hi = 1.0
            func slab(_ p: Double, _ d: Double, _ u: Double, _ v: Double) -> Bool {
                if abs(d) < 1e-9 { return p > u && p < v }
                let s = (u - p) / d, t = (v - p) / d
                lo = max(lo, min(s, t)); hi = min(hi, max(s, t))
                return lo < hi
            }
            return slab(a.x, b.x - a.x, x0 - pad, x1 + pad) && slab(a.y, b.y - a.y, y0 - pad, y1 + pad)
        }
    }
    /// Nửa bề ngang một người.
    static let body = 11.0
    let blocks: [Block]
    private let corners: [Vec]
    private let links: [[Double]]
    init(_ blocks: [Block] = []) {
        self.blocks = blocks
        let k = Self.body + 1
        let c = blocks.flatMap { b in [Vec(x: b.x0 - k, y: b.y0 - k), Vec(x: b.x1 + k, y: b.y0 - k), Vec(x: b.x0 - k, y: b.y1 + k), Vec(x: b.x1 + k, y: b.y1 + k)] }
            .filter { p in p.x >= 20 && p.x <= 370 && !blocks.contains { $0.holds(p, Self.body) } }
        corners = c
        links = c.map { a in c.map { b in blocks.contains { $0.cuts(a, b, Self.body - 0.5) } ? .infinity : a.distance(to: b) } }
    }
    func sees(_ a: Vec, _ b: Vec) -> Bool { !blocks.contains { $0.cuts(a, b, 0) } }
    func clear(_ a: Vec, _ b: Vec) -> Bool { !blocks.contains { $0.cuts(a, b, Self.body - 0.5) } }
    func free(_ p: Vec) -> Bool { !blocks.contains { $0.holds(p, Self.body - 0.5) } }
    /// Đẩy ra mép gần nhất còn nằm trong sân.
    func push(_ p: Vec) -> Vec {
        var q = p
        for b in blocks where b.holds(q, Self.body) {
            let k = Self.body
            let ways = [Vec(x: b.x0 - k, y: q.y), Vec(x: b.x1 + k, y: q.y), Vec(x: q.x, y: b.y0 - k), Vec(x: q.x, y: b.y1 + k)].filter { $0.x >= 20 && $0.x <= 370 }
            q = ways.min { $0.distance(to: q) < $1.distance(to: q) } ?? q
        }
        return q
    }
    /// Đi thẳng từ a tới b, dừng trước khối đầu tiên.
    func reach(_ a: Vec, _ b: Vec) -> Vec {
        guard !clear(a, b) else { return b }
        let n = max(1, Int(a.distance(to: b) / 6))
        var last = a
        for i in 1...n {
            let k = Double(i) / Double(n), q = Vec(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
            if !free(q) { break }
            last = q
        }
        return last
    }
    /// Chỗ rẽ kế tiếp trên đường ngắn nhất.
    func next(from a: Vec, to b: Vec) -> Vec {
        if clear(a, b) { return b }
        var cost = corners.map { clear($0, b) ? $0.distance(to: b) : .infinity }, open = [Bool](repeating: true, count: corners.count)
        for _ in corners.indices {
            guard let i = corners.indices.filter({ open[$0] && cost[$0] < .infinity }).min(by: { cost[$0] < cost[$1] }) else { break }
            open[i] = false
            for j in corners.indices where open[j] { cost[j] = min(cost[j], cost[i] + links[i][j]) }
        }
        let k = corners.indices.filter { cost[$0] < .infinity && corners[$0].distance(to: a) > 0.5 && clear(a, corners[$0]) }.min { cost[$0] + corners[$0].distance(to: a) < cost[$1] + corners[$1].distance(to: a) }
        return k.map { corners[$0] } ?? b
    }

    /// Cầu Sắt: trụ cầu chia sân làm hai. Trái hẹp, có thùng xe cũ làm khúc cua và hàng rào chặn; phải rộng, có Tháp bắn thẳng.
    static let bridge = RaidField([Block(x0: 128, y0: 330, x1: 172, y1: 610), Block(x0: 0, y0: 480, x1: 62, y1: 530)])
}

/// Số cân bằng của sân hai đường: máu rào, máu và đòn Tháp, sức hai người giữ chốt.
struct RouteTune {
    var fence = 320.0, tower = 150.0, shot = 125.0, left = 1.0, right = 0.66
    /// Sức đánh của người giữ chốt trái, tách khỏi sức bền.
    var leftHit = 1.1
    /// Rào đổ thì bấy nhiêu người trong trại chạy ra chặn ở lối hẹp.
    var alarm = 3
    /// Trưởng trại và đội chính khỏe thêm chừng này, bù việc phải đánh từng chặng.
    var main = 1.08
}

final class RaidGame {
    static let beacon = Vec(x: 195, y: 170)
    static let length = 100.0
    static let zeal = 0.92
    /// Giữ lửa chừng này giây thì cháy đủ.
    static let hold = 10.0
    /// Minh gục thì ngồi thở chừng này giây rồi đứng dậy với nửa máu, để người chơi luôn còn việc làm.
    static let rest = 6.0
    static let rollEvery = 1.9
    static let track = 405.0
    /// Lửa tới các mốc này thì zombie kéo về.
    static let calls = [0.1, 0.4, 0.7]
    let temper: Temper
    private(set) var nap = 0.0
    private(set) var units: [RaidUnit] = []
    private(set) var time = 0.0
    private(set) var flame = 0.0
    private(set) var result: Bool?
    private(set) var events: [RaidEvent] = []
    private(set) var dangers: [Danger] = []
    /// Bùng Lửa: đầy 100 thì bung được. Né sát nút đầy nhanh nhất.
    private(set) var heat = 0.0
    private(set) var rollLeft = 0.0
    private(set) var rolling = 0.0
    private(set) var falls = 0, dodges = 0, hurts = 0
    /// Gió: đang thổi bao nhiêu giây, về phía nào.
    private(set) var wind = 0.0, windWay = 1.0
    /// Bụi cây có zombie nấp, còn nguyên thì chưa bị khuấy.
    private(set) var bushes: [Vec] = []
    /// Hướng ngón tay đang giữ, dài tối đa 1.
    private var stick: Vec?
    private var safe = 0.0
    private var rollWay = Vec(x: 0, y: -1)
    private var target: Vec?
    private var rng: SeededRandom
    private var next = 0, peril = 0
    private var big = 3.0, trick = 2.5, second = 4.0, turn = 0, burn = 0.0
    private var hordes = 0
    private let foe: Double
    private var boss = 4
    private var shot = 0.0, aim = 1.5, alarm = 0
    /// Rào đã đổ, trại đã báo động.
    private(set) var alert = false
    /// Vật cản; rỗng là sân trống như bản 2D.
    let field: RaidField
    var split: Bool { !field.blocks.isEmpty }

    /// `routes`: sân có hai đường (ZC-29 đợt 1). Hiện mới có cho Cầu Sắt.
    init(mine: [Fighter], camp: WorldCamp, station: Int = 0, seed: UInt64, routes: Bool = false, tune: RouteTune = RouteTune()) {
        rng = SeededRandom(seed: seed)
        temper = camp.temper
        field = routes && camp.temper == .iron ? .bridge : RaidField()
        let lead = { (t: [Fighter]) in t.isEmpty ? 1 : t.map { WorldRule.might($0) }.reduce(0, +) / Double(t.count) }
        let extra = pow(1 + 0.01 * Double(station), 0.25) * Self.zeal, k = lead(camp.team)
        foe = k
        add(side: 0, look: -1, at: Vec(x: 195, y: 760), hp: 600, damage: 22, range: 62, speed: 132, k: lead(mine) * extra)
        for (i, f) in mine.enumerated() { add(f, side: 0, at: Vec(x: [130, 260, 195][i % 3], y: 790), k: extra) }
        boss = units.count
        add(side: 1, look: -2, at: Vec(x: 195, y: 215), hp: 1500, damage: 13, range: 66, speed: 92, k: split ? k * tune.main : k)
        for (i, f) in camp.team.enumerated() { add(f, side: 1, at: Vec(x: [115, 275, 195][i % 3], y: i == 2 ? 130 : 245), k: split ? 0.96 * tune.main : 0.96) }
        func wall(_ look: Int, _ x: Double, _ y: Double, _ hp: Double) { add(side: 1, look: look, at: Vec(x: x, y: y), hp: hp, damage: look == -4 ? 10 : 0, range: look == -4 ? 165 : 0, speed: 0, k: k) }
        switch temper {
        case .iron where split:
            wall(-5, 74, 400, tune.fence)
            wall(-4, 322, 470, tune.tower)
            units[units.count - 1].damage = 0   // Tháp ở đây bắn có báo trước, xem schemes
            shot = tune.shot; alarm = tune.alarm
        case .iron: wall(-5, 115, 420, 130); wall(-5, 275, 420, 130)
        case .market: wall(-6, 70, 300, 170); wall(-6, 322, 300, 170)
        case .rail: wall(-4, 115, 300, 220)
        case .forest: bushes = [Vec(x: 82, y: 575), Vec(x: 312, y: 500), Vec(x: 78, y: 395), Vec(x: 318, y: 300)]
        case .wind: break
        case .light: wall(-4, 95, 320, 230); wall(-4, 297, 320, 230)
        }
        for i in 0..<(temper == .forest ? 1 : 3) { zombie(Vec(x: 80 + Double.random(in: 0..<230, using: &rng), y: 530 - Double(i % 3) * 45), awake: false) }
        if split {
            // Trái: phá rào là cả trại ra chặn ở lối hẹp, chốt là một tay Đột kích, nên hợp đội có Phòng thủ. Phải: đánh nhiều chặng ngoài trống, chốt là người Hỗ trợ, nên hợp Đột kích đi cùng Hỗ trợ
            let busy = Set(mine.map { $0.look } + camp.team.map { $0.look }), f = camp.team.first ?? Fighter(look: 9)
            for (looks, p, x) in [([3, 7, 0], Vec(x: 92, y: 368), tune.left), ([6, 2, 4, 11], Vec(x: 235, y: 478), tune.right)] {
                add(Fighter(look: looks.first { !busy.contains($0) } ?? looks[0], level: f.level, star: f.star), side: 1, at: p, k: x)
                units[units.count - 1].post = true
                units[units.count - 1].skillLeft = .infinity   // Người giữ chốt chỉ đánh thường, để ai đứng đó trận cũng công bằng như nhau
                if p.x < 128 { units[units.count - 1].damage *= tune.leftHit / tune.left }
            }
        }
        // Zombie ngủ: một con ở đường trái, hai con ở đường phải
        let sleepers = units.firstIndex { $0.side == 2 } ?? 0
        if split { for i in units.indices where units[i].side == 2 { let n = i - sleepers; units[i].pos = [Vec(x: 95, y: 560), Vec(x: 225, y: 585), Vec(x: 330, y: 560)][n]; units[i].home = units[i].pos } }
    }
    /// Hàng rào còn đứng thì chặn hết lối trái, phá mới qua được. Người giữ trại biết chỗ lách.
    private var gates: [RaidField.Block] { split ? units.filter { $0.look == -5 && $0.up }.map { .init(x0: $0.pos.x - 58, y0: $0.pos.y - 10, x1: $0.pos.x + 54, y1: $0.pos.y + 10) } : [] }
    /// Giữ người đứng ngoài khối; đội mình thêm hàng rào.
    private func settle(_ i: Int, from a: Vec) {
        guard split else { return }
        units[i].pos = field.push(units[i].pos)
        guard units[i].side == 0 else { return }
        for g in gates where g.holds(units[i].pos, RaidField.body) { units[i].pos.y = a.y < g.y0 ? g.y0 - RaidField.body : g.y1 + RaidField.body }
    }
    private func walk(_ i: Int, to p: Vec, step: Double) -> Bool {
        guard split else { return units[i].pos.move(to: p, step: step) }
        let a = units[i].pos, g = field.push(p), n = field.next(from: a, to: g)
        let there = units[i].pos.move(to: n, step: step)
        settle(i, from: a)
        return there && n == g
    }
    func sees(_ a: Vec, _ b: Vec) -> Bool { !split || field.sees(a, b) }

    private func add(side: Int, look: Int, role: Role? = nil, star: Int = 0, at p: Vec, hp: Double, damage: Double, range: Double, speed: Double, k: Double) {
        units.append(RaidUnit(id: next, side: side, look: look, role: role, star: star, pos: p, home: p, hp: hp * k, maxHP: hp * k, damage: damage * k, range: range, speed: speed))
        next += 1
    }
    private func add(_ f: Fighter, side: Int, at p: Vec, k extra: Double = 1) {
        let b: (Double, Double, Double) = f.role == .strike ? (420, 26, 66) : f.role == .guardian ? (500, 17, 66) : (360, 20, 165)
        add(side: side, look: f.look, role: f.role, star: f.star, at: p, hp: b.0, damage: b.1, range: b.2, speed: 98, k: WorldRule.might(f) * extra)
        units[units.count - 1].skillLeft = side == 0 ? 4 : 9
    }
    private func zombie(_ p: Vec, awake: Bool) {
        add(side: 2, look: -3, at: p, hp: awake ? 72 : 80, damage: 7, range: 40, speed: awake ? 66 : 42, k: foe)
        units[units.count - 1].awake = awake
    }

    func drainEvents() -> [RaidEvent] { defer { events.removeAll(keepingCapacity: true) }; return events }
    var minh: RaidUnit { units[0] }
    var captain: RaidUnit { units[boss] }
    var heading: Bool { target != nil }
    /// Sân hai đường xa hơn nên được thêm giờ.
    var span: Double { split ? 120 : Self.length }
    var timeLeft: Double { max(0, span - time) }
    func ready(_ id: Int) -> Bool { units[id].up && units[id].look >= 0 && units[id].skillLeft <= 0 && units[id].stun <= 0 }
    /// Thắng 1 sao; Minh không gục lần nào thêm 1; còn từ 25 giây thêm 1.
    var stars: Int { result == true ? 1 + (falls == 0 ? 1 : 0) + (timeLeft.rounded(.up) >= 25 ? 1 : 0) : 0 }
    /// Đèn của Hải Đăng: góc quét tính từ hướng thẳng xuống, và nửa độ rộng. Đập hết hai tháp thì đèn tắt.
    var beam: (angle: Double, half: Double)? {
        guard temper == .light, result == nil else { return nil }
        let n = units.filter { $0.look == -4 && $0.up }.count
        return n == 0 ? nil : (sin(time * 0.75) * 0.8, 0.07 + 0.06 * Double(n))
    }
    func lit(_ p: Vec) -> Bool {
        guard let b = beam, p.y > Self.beacon.y + 40 else { return false }
        return abs(atan2(p.x - Self.beacon.x, p.y - Self.beacon.y) - b.angle) < b.half
    }

    // MARK: Người chơi

    private static func clamp(_ p: Vec) -> Vec { Vec(x: min(370, max(20, p.x)), y: min(810, max(70, p.y))) }
    func move(to p: Vec) { stick = nil; target = Self.clamp(p) }
    /// Giữ ngón tay như cần điều khiển; nil là buông.
    func steer(_ v: Vec?) { stick = v; if v != nil { target = nil } }

    /// Lăn né: nhanh, không trúng đòn trong 0,36 giây.
    @discardableResult func roll(_ way: Vec? = nil) -> Bool {
        guard result == nil, units[0].up, rollLeft <= 0, units[0].stun <= 0 else { return false }
        let p = units[0].pos
        var d = way ?? stick ?? Vec(x: 0, y: 0)
        if hypot(d.x, d.y) < 0.1, let h = haven(p) { d = Vec(x: h.x - p.x, y: h.y - p.y) }
        if hypot(d.x, d.y) < 0.1, let t = target { d = Vec(x: t.x - p.x, y: t.y - p.y) }
        if hypot(d.x, d.y) < 0.1 { d = Vec(x: 0, y: 1) }
        let l = hypot(d.x, d.y)
        rollWay = Vec(x: d.x / l, y: d.y / l)
        rolling = 0.28; safe = 0.36; rollLeft = Self.rollEvery
        target = nil
        return true
    }

    /// Chỗ an toàn gần nhất nếu đang đứng trong vùng nguy.
    func haven(_ p: Vec) -> Vec? {
        func bad(_ q: Vec) -> Bool { dangers.contains { !$0.done && $0.covers(q, pad: 12) } }
        guard bad(p) else { return nil }
        var best: Vec?, far = Double.infinity
        for i in 0..<16 {
            let a = Double(i) * .pi / 8
            for d in [50.0, 80, 115, 155] {
                let q = Self.clamp(Vec(x: p.x + cos(a) * d, y: p.y + sin(a) * d)), m = q.distance(to: p)
                if split, !field.free(q) || !field.clear(p, q) || gates.contains(where: { $0.cuts(p, q, RaidField.body - 0.5) }) { continue }
                if m < far, m > 20, !bad(q) { far = m; best = q }
            }
        }
        return best
    }

    /// Bùng Lửa: nổ quanh Minh, cả đội hăng lên và hồi sức.
    @discardableResult func burst() -> Bool {
        guard result == nil, units[0].up, heat >= 100 else { return false }
        heat = 0
        events.append(.burst)
        for i in units.indices where units[i].up {
            if units[i].side == 0 { units[i].rage = 6; units[i].haste = 6; units[i].hp = min(units[i].maxHP, units[i].hp + units[i].maxHP * 0.18) }
            else if units[i].pos.distance(to: units[0].pos) < 250, sees(units[i].pos, units[0].pos) { if units[i].walks { units[i].stun = max(units[i].stun, 1.2); breakOff(i) }; hurt(i, by: 0, units[0].damage * 3.5) }
        }
        return true
    }
    /// Người ra đòn bị choáng hoặc gục thì đòn đang báo bị bỏ.
    private func breakOff(_ i: Int) { for n in dangers.indices where dangers[n].by == i && !dangers[n].live { dangers[n].off = true } }
    private func warm(_ x: Double) { heat = min(100, heat + x) }

    // MARK: Chiêu

    /// Chiêu của đồng đội. Sao 1 mạnh hơn, sao 3 thêm một tác dụng mới, sao 5 thành chiêu lớn.
    @discardableResult func useSkill(_ id: Int) -> Bool {
        guard result == nil, ready(id) else { return false }
        let u = units[id], k = u.star >= 1 ? 1.15 : 1, three = u.star >= 3, five = u.star >= 5
        // Trưởng trại đang hở sườn thì chiêu ưu tiên vào đó
        func rank(_ i: Int) -> Double { units[i].pos.distance(to: u.pos) - (units[i].open > 0 ? 500 : 0) }
        let near = units.indices.filter { units[$0].up && units[$0].side != u.side && units[$0].side + u.side != 3 && units[$0].pos.distance(to: u.pos) < 240 && sees(units[$0].pos, u.pos) }.sorted { rank($0) < rank($1) }
        guard !near.isEmpty || u.look == 10 else { return false }
        // Chiêu chỉ để choáng thì không phí vào công trình
        if u.look == 5 || u.look == 11, !near.contains(where: { units[$0].walks }) { return false }
        let own = units.indices.filter { units[$0].up && units[$0].side == u.side }
        events.append(.skill(unit: id, look: u.look, star: u.star))
        func blast(_ n: Int, _ m: Double) { for i in near.prefix(n) { hurt(i, by: id, u.damage * m * k) } }
        func hold(_ n: Int, _ s: Double) { for i in near.filter({ units[$0].walks }).prefix(n) { units[i].stun = max(units[i].stun, s); breakOff(i) } }
        func guardAll(_ x: Double) { for i in own { units[i].shield = max(units[i].shield, units[i].maxHP * x * k) } }
        func mend(_ x: Double) { for i in own { units[i].hp = min(units[i].maxHP, units[i].hp + units[i].maxHP * x * k) } }
        switch u.look {
        case 0: blast(three ? 4 : 2, 2.6); if five { blast(4, 1.4); guardAll(0.10) }                     // Rìu bay, nảy, quay về
        case 1: for i in own { units[i].haste = 6 * k }; if three { blast(2, 1.8) }; if five { mend(0.16) }
        case 2: for i in own { units[i].rage = 6 * k }; if three { mend(0.08) }; if five { for i in own { units[i].haste = 4 } }
        case 3: blast(1, 4.2); if three { blast(2, 1.6) }; if five { hold(2, 1.6) }
        case 4: for i in near { units[i].slow = 5 * k }; blast(3, 1); if three { hold(2, 1.2) }; if five { blast(5, 1.5) }
        case 5: hold(3, 2 * k); if three { blast(3, 1.4) }; if five { guardAll(0.12) }
        case 6: for i in own { units[i].haste = 5 * k; if three { units[i].rage = 3 } }; if five { mend(0.12) }
        case 7: hold(2, 2.4 * k); blast(2, 1.2); if three { blast(2, 1.4) }; if five { hold(4, 2) }
        case 8: blast(3, 2 * k); if three { for i in near.prefix(3) { units[i].slow = 4 } }; if five { blast(4, 1.8) }
        case 9: guardAll(0.12); if three { mend(0.042) }; if five { for i in own { units[i].rage = 4 } }
        case 10: mend(0.20); if three { guardAll(0.08) }; if five { for i in own { units[i].stun = 0; units[i].haste = 4 } }
        case 11: hold(3, 2.2 * k); if three { for i in own { units[i].haste = 3 } }; if five { blast(4, 1.6) }
        default: hold(three ? 3 : 1, 1.44 * k); units[id].shield = u.maxHP * 0.24 * k; if five { guardAll(0.176) }   // Ủng dậm chân
        }
        units[id].skillLeft = Roster.cool[u.look % Roster.count]
        if u.side == 0, units[boss].open > 0 { warm(10) }
        return true
    }

    private func lose(_ i: Int, _ d: Double) {
        let s = min(units[i].shield, d)
        units[i].shield -= s
        units[i].hp -= d - s
        if !units[i].up {
            units[i].hp = 0; units[i].open = 0; units[i].stun = 0
            breakOff(i)
            if i == 0 { falls += 1; rolling = 0 }
            if split, units[i].look == -5 { alert = true }
            events.append(.down(i))
        }
    }

    private func hurt(_ i: Int, by j: Int, _ raw: Double) {
        // Đang lăn hoặc vừa đứng dậy thì không trúng gì
        guard units[i].up, !(i == 0 && safe > 0) else { return }
        var d = raw * Double.random(in: 0.9...1.1, using: &rng), strong = false
        if let a = units[j].role, let b = units[i].role {
            if a.beats(b) { d *= WorldRule.edge; strong = true } else if b.beats(a) { d /= WorldRule.edge }
        }
        if units[j].rage > 0 { d *= 1.35 }
        if units[i].open > 0 { d *= 1.7; strong = true }
        if units[j].side == 0 { warm(j == 0 ? 2 : 0.7) }
        events.append(.hit(from: j, to: i, damage: Int(d.rounded()), strong: strong))
        lose(i, d)
    }

    // MARK: Đòn có báo trước

    private func warnOf(_ kind: Peril, by: Int? = nil, _ a: Vec, _ b: Vec? = nil, r: Double, warn: Double, run: Double = 0, len: Double = 0, damage: Double, all: Bool = false) {
        peril += 1
        let d = Danger(id: peril, kind: kind, by: by, a: a, b: b ?? a, r: r, warn: warn, run: run, len: len, damage: damage * foe, all: all)
        dangers.append(d)
        events.append(.danger(d))
    }

    private func perils(_ dt: Double) {
        for n in dangers.indices where !dangers[n].off {
            let was = dangers[n].live
            dangers[n].t += dt
            let d = dangers[n]
            if !d.live {
                if units[0].up, d.covers(units[0].pos, pad: 6), d.run > 0 || sees(d.a, units[0].pos) { dangers[n].aimed = true; if d.t > d.warn - 0.5 { dangers[n].near = true } }
                continue
            }
            if !was { events.append(.strike(d)); if d.kind == .dash, let c = d.by, units[c].up { units[c].pos = d.b } }
            for i in units.indices where units[i].up && units[i].walks && !d.struck.contains(i) && d.by != i && (units[i].side == 0 || d.all) && d.bites(units[i].pos) && (d.run > 0 || sees(d.a, units[i].pos)) {
                dangers[n].struck.insert(i)
                if i == 0, safe > 0 { dangers[n].near = true; dangers[n].struck.remove(0); continue }
                if i == 0 { hurts += 1 }
                if d.kind == .snare { units[i].stun = max(units[i].stun, 1.1) }
                // Đồng đội và địch tự co người đỡ bớt
                let x = d.damage * (i == 0 ? 1 : units[i].side == 0 ? 0.5 : units[i].side == 2 ? 2 : 0.5)
                events.append(.sting(to: i, damage: Int(x.rounded()), kind: d.kind))
                lose(i, x)
            }
        }
        for d in dangers where d.done && !d.off {
            let clean = units[0].up && !d.struck.contains(0)
            if clean, d.near { dodges += 1; warm(22); events.append(.dodge) }
            if let c = d.by, units[c].up, clean, d.aimed { units[c].open = 2.8; events.append(.opened(c)) }
        }
        dangers.removeAll { $0.done }
    }

    private func schemes(_ dt: Double) {
        let m = units[0]
        // Trưởng trại: gần thì nện đất, xa thì lao tới
        big -= dt
        let c = units[boss]
        if big <= 0, c.up, c.stun <= 0, c.open <= 0, m.up {
            let gap = c.pos.distance(to: m.pos)
            if gap < 98 { warnOf(.slam, by: boss, c.pos, r: 98, warn: 0.95, damage: 130); big = flame > 0 || c.hp < c.maxHP * 0.5 ? 4.6 : 6 }
            else if gap < 330, sees(c.pos, m.pos) {
                let k = (gap + 50) / gap
                let to = Self.clamp(Vec(x: c.pos.x + (m.pos.x - c.pos.x) * k, y: c.pos.y + (m.pos.y - c.pos.y) * k))
                warnOf(.dash, by: boss, c.pos, split ? field.reach(c.pos, to) : to, r: 38, warn: 0.85, damage: 120)
                big = c.hp < c.maxHP * 0.5 ? 4.6 : 6
            }
        }
        if beam != nil {
            burn += dt
            for i in units.indices where units[i].side == 0 && units[i].up && lit(units[i].pos) {
                units[i].slow = max(units[i].slow, 0.25)
                if burn >= 0.5, !(i == 0 && safe > 0) { let x = (i == 0 ? 13.0 : 7) * foe; events.append(.burn(to: i, damage: Int(x.rounded()))); lose(i, x) }
            }
            if burn >= 0.5 { burn = 0 }
        }
        // Tháp của sân hai đường: ngắm người gần nhất nó thấy, vùng đỏ báo trước, né được thì Tháp hở
        if split, let t = units.firstIndex(where: { $0.look == -4 && $0.up }) {
            aim -= dt
            let at = units[t].pos
            if aim <= 0, units[t].stun <= 0, units[t].open <= 0, let v = units.filter({ $0.side == 0 && $0.up && $0.pos.distance(to: at) < 215 && sees($0.pos, at) }).min(by: { ($0.id == 0 ? 0 : 60) + $0.pos.distance(to: at) < ($1.id == 0 ? 0 : 60) + $1.pos.distance(to: at) }) {
                aim = 2.4
                warnOf(.fruit, by: t, v.pos, r: 40, warn: 0.9, damage: shot)
            }
        }
        // Mối nguy riêng của trại, bắt đầu khi đội đã rời chỗ xuất phát
        guard m.pos.y < 690 else { return }
        trick -= dt
        second -= dt
        turn += trick <= 0 ? 1 : 0
        switch temper {
        case .iron where trick <= 0 && split:
            // Xe chạy được hết lòng đường phải; bên trái xe dừng trước hàng rào. Đường phải luôn chừa một làn
            trick = 6.5
            let free = m.pos.x > 172 && m.pos.y > 300 && m.pos.y < 640 ? Int.random(in: 1...2, using: &rng) : Int.random(in: 0...2, using: &rng)
            for i in 0..<3 where i != free { warnOf(.gate, Vec(x: [80, 225, 322][i], y: 50), Vec(x: [80, 225, 322][i], y: i == 0 ? 270 : 830), r: [62, 46, 46][i], warn: 1.3, run: i == 0 ? 0.35 : 0.6, len: 90, damage: 115) }
        case .iron where trick <= 0:
            // Xe tông dọc sân, chừa đúng một lối
            trick = 6.5
            let free = Int.random(in: 0..<3, using: &rng)
            for i in 0..<3 where i != free { warnOf(.gate, Vec(x: [80, 195, 310][i], y: 50), Vec(x: [80, 195, 310][i], y: 830), r: 62, warn: 1.3, run: 0.6, len: 90, damage: 115) }
        case .market where trick <= 0:
            // Ném trái cây: một quả vào Minh, hai quả quanh đó
            trick = 5
            for i in 0..<3 { warnOf(.fruit, Self.clamp(i == 0 ? m.pos : Vec(x: m.pos.x + Double.random(in: 70...130, using: &rng) * (i == 1 ? 1 : -1), y: m.pos.y + Double.random(in: -80...60, using: &rng))), r: 50, warn: 1.05 + 0.2 * Double(i), damage: 90) }
        case .rail where trick <= 0:
            // Tàu chạy ngang, cán cả hai bên: dụ địch vào đường ray
            trick = 7.5
            let y = Self.track, left = turn % 2 == 0
            warnOf(.train, Vec(x: left ? -60 : 450, y: y), Vec(x: left ? 620 : -230, y: y), r: 42, warn: 1.6, run: 0.75, len: 230, damage: 230, all: true)
        case .forest where trick <= 0:
            trick = 4.8
            warnOf(.snare, m.pos, r: 46, warn: 0.9, damage: 45)
        case .wind where trick <= 0:
            // Khúc gỗ lăn từ trên đồi xuống đúng chỗ Minh đứng
            trick = 3.9
            warnOf(.log, Vec(x: m.pos.x, y: 90), Vec(x: m.pos.x, y: 850), r: 33, warn: 0.9, run: 1.15, len: 20, damage: 95)
        default: break
        }
        if trick <= 0 { trick = 5 }
        if temper == .market, second <= 0 {
            second = 4
            for p in units.indices where units[p].look == -6 && units[p].up {
                events.append(.brew(p))
                for i in units.indices where units[i].side == 1 && units[i].up && units[i].walks { units[i].hp = min(units[i].maxHP, units[i].hp + units[i].maxHP * 0.03) }
            }
        }
        if temper == .wind, second <= 0 { second = 7.5; wind = 2.4; windWay = m.pos.x > 195 ? -1 : 1; if turn % 3 == 0 { windWay *= -1 }; events.append(.gust(windWay)) }
        if let n = bushes.firstIndex(where: { $0.distance(to: m.pos) < 105 }) {
            let p = bushes.remove(at: n)
            for s in [-18.0, 18] { zombie(Vec(x: p.x + s, y: p.y), awake: true) }
            events.append(.ambush(n))
        }
    }

    // MARK: Bước thời gian

    func step(_ dt: Double) {
        guard result == nil else { return }
        time += dt
        rollLeft -= dt; safe -= dt; wind -= dt
        if !units[0].up {
            nap += dt
            if nap >= Self.rest { nap = 0; units[0].hp = units[0].maxHP * 0.5; units[0].stun = 0; units[0].slow = 0; target = nil; safe = 1; events.append(.rise(0)) }
        }
        schemes(dt)
        perils(dt)
        let casting = Set(dangers.compactMap { $0.off ? nil : $0.by })
        for i in units.indices where units[i].up {
            units[i].cooldown -= dt * (units[i].haste > 0 ? 1.35 : 1)
            units[i].skillLeft -= dt
            units[i].stun -= dt; units[i].slow -= dt; units[i].rage -= dt; units[i].haste -= dt; units[i].open -= dt
            if wind > 0, units[i].walks, units[i].side == 0 { units[i].pos = Self.clamp(Vec(x: units[i].pos.x + windWay * (i == 0 ? 58 : 40) * dt, y: units[i].pos.y + 12 * dt)) }
            if i == 0, rolling > 0 {
                rolling -= dt
                let was = units[0].pos
                units[0].pos = Self.clamp(Vec(x: units[0].pos.x + rollWay.x * 400 * dt, y: units[0].pos.y + rollWay.y * 400 * dt))
                settle(0, from: was)
                continue
            }
            guard units[i].stun <= 0, units[i].open <= 0, !casting.contains(i) else { continue }
            let u = units[i]
            // Đồng đội thấy vùng đỏ sắp nổ thì nhảy ra
            if u.side == 0, i != 0, let d = dangers.first(where: { !$0.done && $0.warn - $0.t < 0.6 && ($0.run > 0 || !$0.live) && $0.covers(u.pos, pad: 8) }) {
                let l = d.a.distance(to: d.b)
                var side: Vec
                if l < 1 { side = Vec(x: u.pos.x - d.a.x, y: u.pos.y - d.a.y) }
                else {
                    let nx = -(d.b.y - d.a.y) / l, ny = (d.b.x - d.a.x) / l, s = (u.pos.x - d.a.x) * nx + (u.pos.y - d.a.y) * ny
                    side = Vec(x: nx * (s < 0 ? -1 : 1), y: ny * (s < 0 ? -1 : 1))
                }
                // Chỗ thoát bên đó nằm trong tường hay ngoài sân thì né sang bên kia
                if split, l >= 1 {
                    let off = abs((u.pos.x - d.a.x) * side.x + (u.pos.y - d.a.y) * side.y), out = Vec(x: u.pos.x + side.x * (d.r + 10 - off), y: u.pos.y + side.y * (d.r + 10 - off))
                    if !field.free(out) || out != Self.clamp(out) { side = Vec(x: -side.x, y: -side.y) }
                }
                let m = max(1, hypot(side.x, side.y)), fast = u.speed * 1.35 * dt
                units[i].pos = Self.clamp(Vec(x: u.pos.x + (m > 1 || l >= 1 ? side.x / m : 1) * fast, y: u.pos.y + side.y / m * fast))
                settle(i, from: u.pos)
                continue
            }
            var foe = -1, gap = Double.infinity, far = Double.infinity
            for j in units.indices where units[j].up && units[j].side != u.side {
                // Đội giữ điểm và zombie không đuổi nhau: zombie đang ngủ trên đất của họ
                if u.side + units[j].side == 3 { continue }
                // Sân hai đường: đồng đội đi cùng đường với Minh, không tách sang đánh bên kia
                if split, u.side == 0, i != 0, units[0].up, units[j].pos.distance(to: units[0].pos) > 200 || !field.sees(units[0].pos, units[j].pos) { continue }
                // Trưởng trại hở sườn thì cả đội dồn vào
                let d = units[j].pos.distance(to: u.pos) - (units[j].open > 0 && u.side == 0 && i != 0 ? 120 : 0)
                if d < far, !split || field.sees(u.pos, units[j].pos) { far = d; foe = j }
            }
            if foe >= 0 { gap = units[foe].pos.distance(to: u.pos) }
            if foe >= 0, gap <= u.range, u.damage > 0 {
                if u.cooldown <= 0 { units[i].cooldown = u.look == -1 ? 0.8 : u.interval; hurt(foe, by: i, u.damage) }
                if u.look != -1 { continue }
            }
            guard u.walks else { continue }
            let pace = u.speed * dt * (u.slow > 0 ? 0.55 : 1)
            if i == 0 {
                if let s = stick { units[0].pos = Self.clamp(Vec(x: u.pos.x + s.x * pace, y: u.pos.y + s.y * pace)); settle(0, from: u.pos) }
                else if let t = target, walk(0, to: t, step: pace) { target = nil }
            } else if u.side == 0 {
                // Thấy địch thì xông vào, không thì theo Minh; Minh gục thì tự tiến lên đài
                var spot = units[0].up ? Vec(x: units[0].pos.x + [0, -52, 52, 0][min(3, i)], y: units[0].pos.y + (i == 3 ? 58 : 36)) : Self.beacon
                // Chỗ đứng quen nằm bên kia khối thì bám ngay sau lưng Minh
                if split, units[0].up, !field.free(spot) || !field.clear(units[0].pos, spot) { spot = Vec(x: units[0].pos.x, y: units[0].pos.y + 14 * Double(i)); if !field.clear(units[0].pos, spot) { spot = units[0].pos } }
                _ = walk(i, to: foe >= 0 && gap < 215 ? units[foe].pos : spot, step: pace)
            } else if u.awake {
                // Zombie tỉnh giấc đi thẳng tới đống lửa để dập; ai chặn đường thì đánh người đó
                if u.pos.distance(to: Self.beacon) > 30 { _ = walk(i, to: Self.beacon, step: pace) }
            } else if alert, u.side == 1, i > boss, i <= boss + alarm, !u.post, foe < 0 || gap > 170, units[0].pos.y > 300 {
                _ = walk(i, to: units[0].pos, step: pace)
            } else if foe >= 0, !u.post || units[foe].pos.distance(to: u.home) < 110, gap < (u.side == 2 ? 130 : units[boss].hp < units[boss].maxHP * 0.5 ? 420 : split ? 170 : 215) {
                _ = walk(i, to: units[foe].pos, step: pace)
            } else {
                _ = walk(i, to: u.home, step: pace * 0.6)
            }
        }
        for u in units where u.side == 1 && u.look >= 0 && ready(u.id) && units.contains(where: { $0.side == 0 && $0.up && $0.pos.distance(to: u.pos) < 190 }) { useSkill(u.id) }
        // Giữ lửa: lửa gọi zombie tới. Zombie đứng sát củi thì lửa lụi dần
        let mine = units.contains { $0.side == 0 && $0.up && $0.pos.distance(to: Self.beacon) < 85 }
        let theirs = units.contains { $0.side == 1 && $0.up && $0.walks && $0.pos.distance(to: Self.beacon) < 120 }
        let smother = units.contains { $0.side == 2 && $0.up && $0.stun <= 0 && $0.pos.distance(to: Self.beacon) < 48 }
        if smother { flame = max(0, flame - 0.06 * dt) } else if mine, !theirs { flame = min(1, flame + dt / Self.hold) }
        if hordes < 3, flame > Self.calls[hordes] {
            let n = hordes
            hordes += 1
            for i in 0..<(n == 2 ? 4 : 3) {
                let left = (i + n) % 2 == 0
                zombie(Vec(x: left ? 14 : 376, y: 120 + Double(i) * 75), awake: true)
            }
            events.append(.horde)
        }
        if flame >= 1 { result = true; events.append(.won) }
        else if time >= span || !units.contains(where: { $0.side == 0 && $0.up }) { result = false; events.append(.lost) }
    }
}

/// Người máy chơi giúp: nút Tự đánh, các lượt tự kiểm tra và người chơi giả lập dùng chung.
struct RaidPilot {
    private var rng: SeededRandom
    private var wait = 0.0
    private var seen: [Int: Double] = [:]
    /// Giây nhận ra đòn báo trước, phần đòn không kịp để ý, nhịp nghĩ, lệch tay, có bấm chiêu không.
    var eye: Double, miss: Double, react: Double, err: Double, skill: Bool
    /// Sân hai đường: đi bên trái hay bên phải; nil thì tự chọn theo đội.
    var left: Bool?
    init(seed: UInt64, eye: Double = 0.3, miss: Double = 0.1, react: Double = 0.8, err: Double = 10, skill: Bool = true) {
        rng = SeededRandom(seed: seed &* 97 &+ 5)
        self.eye = eye; self.miss = miss; self.react = react; self.err = err; self.skill = skill
    }
    mutating func think(_ g: RaidGame, _ dt: Double) {
        guard g.result == nil else { return }
        let m = g.minh
        for d in g.dangers where seen[d.id] == nil { seen[d.id] = Double.random(in: 0..<1, using: &rng) < miss ? 99 : eye * Double.random(in: 0.7...1.3, using: &rng) }
        if m.up, let d = g.dangers.first(where: { !$0.done && $0.t >= (seen[$0.id] ?? 99) && $0.covers(m.pos, pad: 6) }), let h = g.haven(m.pos) {
            g.move(to: h)
            // Chạy không kịp thì lăn
            if d.warn - d.t < m.pos.distance(to: h) / m.speed { g.roll(Vec(x: h.x - m.pos.x, y: h.y - m.pos.y)) }
            wait = 0.15
            return
        }
        wait -= dt
        guard wait <= 0 else { return }
        wait = react * Double.random(in: 0.6...1.4, using: &rng)
        let foes = g.units.filter { $0.up && $0.side == 1 && !$0.post && ($0.walks || $0.look == -6 || (g.temper == .light && $0.look == -4)) }
        let close = foes.min { $0.pos.distance(to: m.pos) < $1.pos.distance(to: m.pos) }
        let pest = g.units.filter { $0.up && $0.side == 2 && $0.awake && $0.pos.distance(to: RaidGame.beacon) < 120 }.min { $0.pos.distance(to: m.pos) < $1.pos.distance(to: m.pos) }
        var p = close?.pos ?? pest?.pos ?? RaidGame.beacon
        if g.split {
            // Thấy ai hay vật gì chặn trước mặt thì đánh, chưa thì đi tiếp theo đường đã chọn
            let left = self.left ?? (g.units.filter { $0.side == 0 && $0.role == .guardian }.count >= g.units.filter { $0.side == 0 && $0.role == .support }.count)
            let block = g.units.filter { $0.up && ($0.side == 1 || ($0.side == 2 && $0.pos.distance(to: m.pos) < 90)) && $0.pos.distance(to: m.pos) < 170 && g.sees($0.pos, m.pos) }.min { $0.pos.distance(to: m.pos) < $1.pos.distance(to: m.pos) }
            if let b = block { p = b.pos }
            else if m.pos.y > 318 {
                // Đợi đồng đội theo kịp rồi mới đi tiếp
                if g.units.contains(where: { $0.side == 0 && $0.id != 0 && $0.up && $0.pos.distance(to: m.pos) > 120 }) { g.move(to: m.pos); return }
                let side = left ? 95.0 : 250
                let inLane = left ? m.pos.x < 128 : m.pos.x > 172
                let q = m.pos.y > 618 && !(inLane && m.pos.y < 640) ? Vec(x: side, y: 630) : Vec(x: side, y: 310)
                if !g.dangers.contains(where: { $0.covers(q, pad: 8) }) { g.move(to: q) }
                return
            }
        }
        if g.captain.open > 0, g.captain.pos.distance(to: m.pos) < 200 { p = g.captain.pos }
        p = Vec(x: p.x + Double.random(in: -err...err, using: &rng), y: p.y + (close == nil ? 8 : 34))
        // Đừng tự bước vào vùng đỏ
        if !g.dangers.contains(where: { $0.covers(p, pad: 8) }) { g.move(to: p) }
        guard skill else { return }
        let act = close.map { $0.pos.distance(to: m.pos) < 200 } ?? (pest != nil)
        if act { if g.heat >= 100 { g.burst() } else if let id = g.units.first(where: { $0.side == 0 && g.ready($0.id) })?.id { g.useSkill(id) } }
    }
}
