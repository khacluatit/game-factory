import Foundation

// Đánh căn cứ: xe, tướng và lính. Luật thuần Swift, không vẽ gì ở đây. Nghiên cứu và số: tài liệu D18.
// Trận tự chạy theo nhịp; người chơi chọn lính trước khi đi, chọn lúc bắn nồi áp suất và lúc rút.

/// Ba binh chủng: Nồi thắng Xe, Xe thắng Ná, Ná thắng Nồi.
enum Arm: Int, Codable, CaseIterable {
    case pot, bike, sling
    var prey: Arm { Arm(rawValue: (rawValue + 1) % 3)! }
    /// Binh chủng khắc chế mình.
    var hunter: Arm { Arm(rawValue: (rawValue + 2) % 3)! }
}

enum SiegeRule {
    /// Mỗi lúc chỉ một phần quân chạm nhau: quân gấp đôi thì mạnh hơn khoảng 1,5 lần chứ không gấp đôi.
    static let front = 0.6
    static let blow = 2.4
    static let edge = 1.18
    /// Nhịp mình bùng lửa (11, 21, 31) và nhịp bên kia bùng lửa (14, 24, 34). Khoảng giữa là lúc nên rút.
    static let myFlare = 1, foeFlare = 4
    static let flare = 6.0, foeFlareBlow = 7.0
    /// Nồi áp suất đầy sau chừng này nhịp; bắn ngay sau khi mình bùng lửa thì đau gấp rưỡi.
    static let charge = 6
    static let shot = 2.5, shotEdge = 1.5
    static let limit = 40
    /// Thương binh Trạm Xá chữa được giữa hai chuyến.
    static let heal = 60
    static let least = 80
    static func attack(tier: Int, car: Int) -> Double { pow(1.08, Double(tier - 1)) * (1 + 0.03 * Double(car - 1)) }
    static func health(tier: Int, car: Int) -> Double { 10 * pow(1.08, Double(tier - 1)) * (1 + 0.02 * Double(car - 1)) }
}

/// Một đội quân: cả đội chung một binh chủng cho dễ đọc thế trận.
struct Troop: Codable, Equatable {
    var arm: Arm
    var count: Double
    var full: Double
    var tier = 1
    var car = 1
    /// Trại mạnh yếu: nhân cả đòn lẫn máu.
    var grit = 1.0
    var alive: Bool { count > 1 }
    var attack: Double { SiegeRule.attack(tier: tier, car: car) * grit }
    var health: Double { SiegeRule.health(tier: tier, car: car) * grit }
    init(_ arm: Arm, _ n: Double, tier: Int = 1, car: Int = 1, grit: Double = 1) { self.arm = arm; count = n; full = n; self.tier = tier; self.car = car; self.grit = grit }
}

enum SiegeEvent: Equatable {
    /// Số lính hai bên ngã trong nhịp.
    case clash(mine: Int, theirs: Int)
    case flare(Int), foeFlare(Int)
    case shot(Int, sharp: Bool)
    /// Hạ xong một đội giữ nhà, đội kế ra.
    case fell(squad: Int)
    case fallen, routed, left
}

/// Một chuyến đánh: từ lúc xe tới tới lúc hạ trại, rút, hoặc hết quân.
final class SiegeTrip {
    enum End: Equatable { case fallen, routed, left }
    private(set) var mine: Troop
    private(set) var foes: [Troop]
    private(set) var squad: Int
    /// Nhịp trong trận với đội đang đánh.
    private(set) var beat = 0
    private(set) var charge = 0
    private(set) var end: End?
    private(set) var events: [SiegeEvent] = []
    private(set) var dealt = 0.0
    private var fire = false, leave = false
    private var rng: SeededRandom

    init(mine: Troop, foes: [Troop], seed: UInt64) {
        self.mine = mine
        self.foes = foes
        squad = foes.firstIndex { $0.alive } ?? 0
        rng = SeededRandom(seed: seed)
    }

    func drain() -> [SiegeEvent] { defer { events.removeAll(keepingCapacity: true) }; return events }
    var foe: Troop { foes[squad] }
    var loaded: Bool { charge >= SiegeRule.charge && !fire }
    /// Bên kia hở sườn: hai nhịp ngay sau khi mình bùng lửa.
    var open: Bool { beat > 10 && (beat % 10 == SiegeRule.myFlare || beat % 10 == SiegeRule.myFlare + 1) }
    /// Còn mấy nhịp tới lúc mình và bên kia bùng lửa.
    func wait(_ at: Int) -> Int { let n = beat < 11 ? 10 + at : beat - beat % 10 + at; return n >= beat ? n - beat : n + 10 - beat }

    func shoot() { if loaded, end == nil { fire = true } }
    func retreat() { if end == nil { leave = true } }

    private func hit(_ a: Troop, _ b: inout Troop, _ k: Double) -> Double {
        let e = a.arm.prey == b.arm ? SiegeRule.edge : b.arm.prey == a.arm ? 1 / SiegeRule.edge : 1
        let d = SiegeRule.blow * a.attack * pow(max(0, a.count), SiegeRule.front) * e * k * Double.random(in: 0.93...1.07, using: &rng)
        let lost = min(b.count, d / b.health)
        b.count -= lost
        return lost
    }
    private func strike(_ k: Double) -> Double { let m = mine, d = hit(m, &foes[squad], k); dealt += d; return d }
    private func suffer(_ k: Double) -> Double { let f = foes[squad]; return hit(f, &mine, k) }

    /// Một nhịp: mình đánh, họ trả; họ đánh, mình trả; rồi tới nồi áp suất và bùng lửa.
    func step() {
        guard end == nil else { return }
        if leave { end = .left; events.append(.left); return }
        beat += 1
        charge += 1
        var a = strike(1), b = suffer(0.5)
        if foe.alive { b += suffer(1); a += strike(0.5) }
        events.append(.clash(mine: Int(b.rounded()), theirs: Int(a.rounded())))
        if beat > 10, beat % 10 == SiegeRule.myFlare, foe.alive { events.append(.flare(Int(strike(SiegeRule.flare).rounded()))) }
        if fire, foe.alive {
            let sharp = open
            fire = false
            charge = 0
            events.append(.shot(Int(strike(SiegeRule.shot * (sharp ? SiegeRule.shotEdge : 1)).rounded()), sharp: sharp))
        }
        if beat > 10, beat % 10 == SiegeRule.foeFlare, foe.alive { events.append(.foeFlare(Int(suffer(SiegeRule.foeFlareBlow).rounded()))) }
        if !foe.alive {
            foes[squad].count = 0
            events.append(.fell(squad: squad))
            if let n = foes.firstIndex(where: { $0.alive }) { squad = n; beat = 0 } else { end = .fallen; events.append(.fallen); return }
        }
        if !mine.alive { mine.count = 0; end = .routed; events.append(.routed) } else if beat >= SiegeRule.limit { end = .left; events.append(.left) }
    }
}

/// Cả cuộc vây: quân của mình, thương binh, và trại đang đánh dở.
struct Siege: Codable, Equatable {
    var ready: [Int]
    var hurt = [0, 0, 0]
    var foes: [Troop]
    var trips = 0
    var carry = 300
    var tier = 1, car = 1
    var won = false

    /// Ba đội giữ nhà mỗi đội một binh chủng; `grit` là trại mạnh gấp mấy mình.
    init(grit: Double, squads: [Arm] = [.pot, .bike, .sling], each: Int = 250, ready: Int = 300) {
        self.ready = [ready, ready, ready]
        foes = squads.map { Troop($0, Double(each), grit: grit) }
    }
    var next: Troop? { foes.first { $0.alive } }
    func can(_ a: Arm) -> Bool { !won && ready[a.rawValue] >= SiegeRule.least }
    var stuck: Bool { !won && !Arm.allCases.contains { can($0) } }

    func set(_ a: Arm, seed: UInt64) -> SiegeTrip {
        SiegeTrip(mine: Troop(a, Double(min(carry, ready[a.rawValue])), tier: tier, car: car), foes: foes, seed: seed)
    }
    /// Xong một chuyến: thương binh vào Trạm Xá, Trạm Xá chữa được một ít, trại kia giữ nguyên chỗ đã mất.
    mutating func finish(_ t: SiegeTrip) -> (hurt: Int, healed: Int) {
        let i = t.mine.arm.rawValue, lost = Int((t.mine.full - t.mine.count).rounded())
        ready[i] -= lost
        hurt[i] += lost
        foes = t.foes
        trips += 1
        won = next == nil
        var h = SiegeRule.heal, healed = 0
        // Chữa binh chủng đang thiếu người nhất trước
        for k in (0..<3).sorted(by: { ready[$0] < ready[$1] }) where h > 0 {
            let n = min(h, hurt[k])
            hurt[k] -= n; ready[k] += n; h -= n; healed += n
        }
        return (lost, healed)
    }
}
