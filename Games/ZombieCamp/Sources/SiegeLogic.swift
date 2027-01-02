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
    static let flare = 6.0, foeFlareBlow = 24.0
    /// Nồi áp suất đầy sau chừng này nhịp; bắn ngay sau khi mình bùng lửa thì đau gấp rưỡi.
    static let charge = 6
    static let shot = 2.5, shotEdge = 1.5
    static let limit = 40
    /// Thương binh Trạm Xá chữa được giữa hai chuyến.
    static let heal = 60
    static let least = 80
    /// Phần thương nặng trong số người ngã: đòn thường ít, ở lại ăn đòn lớn thì nhiều. Thương nặng không chữa kịp trong trận (GD duyệt 01/01/2027).
    static let graveClash = 0.05, graveFlare = 0.5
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
    /// Người thương nặng trong chuyến, và các con số cho báo cáo trận.
    private(set) var grave = 0.0
    private(set) var tally = SiegeTally()
    /// Đã bắn trúng lúc hở sườn trong lượt bùng lửa này chưa.
    private var used = false
    /// Nồi đã bắn phí trước lúc hở sườn, nên tới lúc cần thì chưa đầy lại.
    private var early = false
    private var rng: SeededRandom

    /// Nồi của xe mạnh gấp mấy bản gốc.
    private let pot: Double
    /// Chiêu của tướng làm đòn bùng lửa mạnh thêm.
    private let flare: Double

    init(mine: Troop, foes: [Troop], pot: Double = 1, flare: Double = 1, seed: UInt64) {
        self.mine = mine
        self.pot = pot
        self.flare = flare
        self.foes = foes
        squad = foes.firstIndex { $0.alive } ?? 0
        rng = SeededRandom(seed: seed)
    }

    func drain() -> [SiegeEvent] { defer { events.removeAll(keepingCapacity: true) }; return events }
    var foe: Troop { foes[squad] }
    var loaded: Bool { charge >= SiegeRule.charge }
    /// Bên kia hở sườn: hai nhịp ngay sau khi mình bùng lửa.
    var open: Bool { beat > 10 && (beat % 10 == SiegeRule.myFlare || beat % 10 == SiegeRule.myFlare + 1) }
    /// Lúc nên rút: từ khi mình bùng lửa tới ngay trước đòn lớn của họ.
    var exit: Bool { beat > 10 && (SiegeRule.myFlare..<SiegeRule.foeFlare).contains(beat % 10) }
    /// Còn mấy nhịp tới lúc mình và bên kia bùng lửa.
    func wait(_ at: Int) -> Int { let n = beat < 11 ? 10 + at : beat - beat % 10 + at; return n >= beat ? n - beat : n + 10 - beat }

    /// Nồi nổ ngay lúc bấm, tính hở sườn theo đúng nhịp đang thấy.
    func shoot() {
        guard loaded, end == nil, foe.alive else { return }
        let sharp = open
        charge = 0
        let d = strike(SiegeRule.shot * pot * (sharp ? SiegeRule.shotEdge : 1))
        if sharp { used = true; tally.sharp += d * (1 - 1 / SiegeRule.shotEdge) } else { early = true }
        events.append(.shot(Int(d.rounded()), sharp: sharp))
        next()
    }
    /// Rút là đi ngay, không phải chịu thêm nhịp nào.
    func retreat() {
        guard end == nil else { return }
        if exit {
            tally.dodged += guess(foe, mine, SiegeRule.foeFlareBlow)
            if open, loaded || early, !used { skip() }
        }
        end = .left
        events.append(.left)
    }
    /// Lỡ một phát nồi trúng lúc hở sườn.
    private func skip() { tally.missed += guess(mine, foe, SiegeRule.shot * pot * SiegeRule.shotEdge) }
    /// Đội bên kia gục thì đội kế ra, hết đội là hạ trại.
    private func next() {
        guard !foe.alive else { return }
        foes[squad].count = 0
        events.append(.fell(squad: squad))
        if let n = foes.firstIndex(where: { $0.alive }) { squad = n; beat = 0 } else { end = .fallen; events.append(.fallen) }
    }

    /// Số người ngã dự tính, chưa tính may rủi.
    private func guess(_ a: Troop, _ b: Troop, _ k: Double) -> Double { min(b.count, blow(a, b, k) / b.health) }
    private func blow(_ a: Troop, _ b: Troop, _ k: Double) -> Double {
        let e = a.arm.prey == b.arm ? SiegeRule.edge : b.arm.prey == a.arm ? 1 / SiegeRule.edge : 1
        return SiegeRule.blow * a.attack * pow(max(0, a.count), SiegeRule.front) * e * k
    }
    private func hit(_ a: Troop, _ b: inout Troop, _ k: Double) -> Double {
        let d = blow(a, b, k) * Double.random(in: 0.93...1.07, using: &rng)
        let lost = min(b.count, d / b.health)
        b.count -= lost
        return lost
    }
    private func strike(_ k: Double) -> Double {
        let m = mine, d = hit(m, &foes[squad], k)
        dealt += d
        if m.arm.prey == foe.arm { tally.gain += d * (1 - 1 / SiegeRule.edge) } else if foe.arm.prey == m.arm { tally.cost += d * (SiegeRule.edge - 1) }
        return d
    }
    private func suffer(_ k: Double, grave part: Double) -> Double {
        let f = foes[squad], d = hit(f, &mine, k)
        grave += d * part
        if f.arm.prey == mine.arm { tally.cost += d * (1 - 1 / SiegeRule.edge) } else if mine.arm.prey == f.arm { tally.gain += d * (SiegeRule.edge - 1) }
        return d
    }

    /// Một nhịp: mình đánh, họ trả; họ đánh, mình trả; rồi tới nồi áp suất và bùng lửa.
    func step() {
        guard end == nil else { return }
        // Qua hai nhịp hở sườn mà nồi đầy vẫn chưa bắn, hoặc đã bắn phí từ trước
        if beat > 10, beat % 10 == SiegeRule.myFlare + 1, loaded || early, !used { skip() }
        beat += 1
        charge += 1
        if beat % 10 == SiegeRule.myFlare { used = false } else if beat % 10 == SiegeRule.myFlare + 2 { early = false }
        var a = strike(1), b = suffer(0.5, grave: SiegeRule.graveClash)
        if foe.alive { b += suffer(1, grave: SiegeRule.graveClash); a += strike(0.5) }
        events.append(.clash(mine: Int(b.rounded()), theirs: Int(a.rounded())))
        if beat > 10, beat % 10 == SiegeRule.myFlare, foe.alive { events.append(.flare(Int(strike(SiegeRule.flare * flare).rounded()))) }
        if beat > 10, beat % 10 == SiegeRule.foeFlare, foe.alive {
            let d = suffer(SiegeRule.foeFlareBlow, grave: SiegeRule.graveFlare)
            tally.burned += d
            events.append(.foeFlare(Int(d.rounded())))
        }
        next()
        if end != nil { return }
        if !mine.alive { mine.count = 0; end = .routed; events.append(.routed) } else if beat >= SiegeRule.limit { end = .left; events.append(.left) }
    }
}

// MARK: - Báo cáo trận

/// Mỗi việc đáng giá bao nhiêu người, đo ngay trong trận. Lý do thắng thua lấy từ đây, không đoán.
struct SiegeTally: Equatable {
    /// Được nhờ khắc chế (hạ thêm và đỡ ngã); thiệt vì bị khắc chế; ngã vì ở lại ăn đòn lớn; né được nhờ rút; hạ thêm nhờ bắn trúng hở sườn; lỡ vì không bắn.
    var gain = 0.0, cost = 0.0, burned = 0.0, dodged = 0.0, sharp = 0.0, missed = 0.0
    mutating func add(_ t: SiegeTally) { gain += t.gain; cost += t.cost; burned += t.burned; dodged += t.dodged; sharp += t.sharp; missed += t.missed }
}

/// Tám lý do GD viết, cộng `light` cho trận thắng dễ mà chưa làm gì đáng khen. Chỉ hiện một.
enum SiegeWhy: Int, CaseIterable { case countered, burned, dull, crowded, edge, dodge, pot, together, light }

struct SiegeReport: Equatable {
    /// Một dấu trên dòng thời gian.
    struct Mark: Equatable {
        enum Kind: Equatable { case flare, sharp, blunt, burned, dodged, fell, routed }
        var time: Double, arm: Arm, kind: Kind, count: Int
    }
    var marks: [Mark] = []
    var tally = SiegeTally()
    /// Mỗi binh chủng hạ được bao nhiêu người bên kia.
    var felled = [0.0, 0.0, 0.0]
    var lost = 0.0, grave = 0.0
    /// Số chuyến gửi đi lúc mình khắc chế, và lúc bị khắc chế.
    var strong = 0, weak = 0

    /// Lý do nặng nhất. `left` là số người giữ trại còn lại.
    func why(won: Bool, left: Double) -> SiegeWhy {
        guard won else {
            let a = [weak > strong ? tally.cost : 0, tally.burned, tally.missed]
            let k = a.indices.max { a[$0] < a[$1] }!
            let names: [SiegeWhy] = [.countered, .burned, .dull]
            return a[k] < 0.25 * left ? .crowded : names[k]
        }
        // Né đòn luôn cứu nhiều người hơn hẳn hai việc kia, nên quy về cùng thang trước khi so
        let a = [strong > weak ? max(0, tally.gain - tally.cost) : 0, tally.burned > tally.dodged ? 0 : tally.dodged * 0.12, tally.sharp * 2.5]
        let k = a.indices.max { a[$0] < a[$1] }!, s = a.sorted(), all = felled.reduce(0, +)
        if s[2] < 16 { return .light }
        // Chỉ khen phối hợp khi cả ba đội cùng góp và ít phải ăn đòn lớn
        let share = felled.allSatisfy { $0 >= 0.2 * all } && tally.burned < tally.dodged / 4
        let names: [SiegeWhy] = [.edge, .dodge, .pot]
        return share && s[2] < 1.15 * s[1] ? .together : names[k]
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

// MARK: - Cả trận vây trên bản đồ, chạy theo thời gian

/// Một đội: một xe, một tướng dẫn, một binh chủng.
struct Convoy: Equatable {
    enum Phase: Equatable { case home, going, waiting, fighting, back }
    let arm: Arm
    /// Tướng dẫn đội, theo thứ tự tranh cũ.
    let lead: Int
    var phase = Phase.home
    var ready: Double
    var hurt = 0.0
    /// Thương nặng: vào Cấp Cứu, nghỉ tới hết trận. Không ai chết.
    var grave = 0.0
    /// Lính đang đi theo xe.
    var aboard = 0.0
    /// Giây đã đi và tổng giây của chặng.
    var clock = 0.0, span = 1.0
    var part: Double { min(1, clock / max(0.01, span)) }
}

enum WarEvent: Equatable {
    case set(Int), arrived(Int), home(Int, hurt: Int)
    case beat(Int, SiegeEvent)
    /// Trại bạn góp tay chữa thương binh.
    case aid(Int)
    case moved
    case won, lost
}

/// Sức của một binh chủng khi ra trận: số người, bậc lính, cấp xe và tướng dẫn.
struct ArmKit: Equatable {
    var ready = 300.0
    var tier = 1, car = 1
    var power = 1.0
    /// Đòn lúc bùng lửa mạnh gấp mấy nhờ chiêu của tướng.
    var flare = 1.0
}

final class SiegeWar {
    static let length = 210.0
    /// Nhịp thường, và nhịp chậm lại lúc hai bên bùng lửa để kịp quyết.
    static let pace = 0.5, slowPace = 0.85
    static let mend = 5.0, regrow = 4.0, aidEvery = 7.0, aid = 20.0
    /// Giây đi mỗi 100 đơn vị bản đồ.
    static let road = 2.0
    /// Dời trại gần nhất tới mức này, chừa chỗ cho hai bên đánh nhau.
    static let closest = 295.0
    let foeSpot: Vec
    private(set) var home: Vec
    private(set) var convoys: [Convoy]
    private(set) var foes: [Troop]
    private(set) var time = 0.0
    private(set) var trip: SiegeTrip?
    /// Đội đang đánh.
    private(set) var front: Int?
    private(set) var result: Bool?
    private(set) var trips = 0
    private(set) var events: [WarEvent] = []
    private(set) var report = SiegeReport()
    private var tick = 0.0, helper = 0.0
    /// Còn bao lâu mới được dời trại lần nữa.
    private(set) var moveWait = 0.0
    private var seed: UInt64
    /// Đồ mang theo: trống thì là bản gốc, mọi thứ cấp 1.
    private let kits: [ArmKit]
    private let pot: Double, pace: Double
    /// Quân đông hay ít so với bản gốc 300 người: số chữa, số gọi dậy và mức tối thiểu đi theo.
    private let scale: Double, swell: Double
    /// Ít nhất chừng này lính khỏe mới được gửi đi.
    var least: Double { Double(SiegeRule.least) * scale }

    init(grit: Double, leads: [Int] = [1, 0, 2], squads: [Arm] = [.pot, .bike, .sling], each: Double = 250, ready: Double = 300, home: Vec = Vec(x: 195, y: 640), foe: Vec = Vec(x: 195, y: 190), kits: [ArmKit]? = nil, pot: Double = 1, pace: Double = 1, seed: UInt64) {
        let own = kits ?? Arm.allCases.map { _ in ArmKit(ready: ready) }
        self.kits = own
        self.pot = pot
        self.pace = pace
        let most = own.map { $0.ready }.max() ?? 300
        scale = most / 300
        swell = each / 250
        foeSpot = foe
        self.home = home
        self.seed = seed
        convoys = Arm.allCases.map { Convoy(arm: $0, lead: leads[$0.rawValue], ready: own[$0.rawValue].ready) }
        foes = squads.map { Troop($0, each, grit: grit) }
    }

    func drain() -> [WarEvent] { defer { events.removeAll(keepingCapacity: true) }; return events }
    var foe: Troop? { trip.map { $0.foe } ?? foes.first { $0.alive } }
    /// Phần quân bên kia còn lại, cũng là thanh độ bền của trại.
    var hold: Double { let now = trip?.foes ?? foes; return now.reduce(0) { $0 + $1.count } / now.reduce(0) { $0 + $1.full } }
    var left: Double { max(0, Self.length - time) }
    var march: Double { max(1.4, home.distance(to: foeSpot) / 100 * Self.road / pace) }
    var canMove: Bool { result == nil && moveWait <= 0 && convoys.allSatisfy { $0.phase == .home } }

    func canSend(_ i: Int) -> Bool { result == nil && convoys[i].phase == .home && convoys[i].ready >= max(1, least) }
    @discardableResult func send(_ i: Int) -> Bool {
        guard canSend(i) else { return false }
        // Tính theo đội giữ trại lúc bấm gửi, đúng với chữ khắc chế người chơi đang thấy
        if let f = foe?.arm { if convoys[i].arm.prey == f { report.strong += 1 } else if f.prey == convoys[i].arm { report.weak += 1 } }
        convoys[i].aboard = convoys[i].ready
        convoys[i].ready = 0
        go(i, .going)
        trips += 1
        events.append(.set(i))
        return true
    }
    /// Dời trại sát địch: chuyến đi ngắn lại. Chỉ dời khi mọi đội đang ở nhà.
    @discardableResult func move(to p: Vec) -> Bool {
        guard canMove, p.distance(to: foeSpot) >= Self.closest else { return false }
        home = p
        moveWait = 20
        events.append(.moved)
        return true
    }
    func shoot() { guard result == nil, let t = trip, let f = front else { return }; t.shoot(); settle(t, f) }
    func retreat() { guard result == nil, let t = trip, let f = front else { return }; t.retreat(); settle(t, f) }
    /// Gọi đội đang đi hoặc đang chờ quay về.
    func recall(_ i: Int) {
        guard result == nil else { return }
        if convoys[i].phase == .waiting { go(i, .back) }
    }

    private func go(_ i: Int, _ p: Convoy.Phase) { convoys[i].phase = p; convoys[i].clock = 0; convoys[i].span = march }

    func step(_ dt: Double) {
        guard result == nil else { return }
        time += dt
        moveWait -= dt
        for i in convoys.indices {
            convoys[i].clock += dt
            guard convoys[i].clock >= convoys[i].span else { continue }
            if convoys[i].phase == .going { convoys[i].phase = .waiting; events.append(.arrived(i)) }
            else if convoys[i].phase == .back {
                convoys[i].phase = .home
                convoys[i].ready += convoys[i].aboard
                convoys[i].aboard = 0
                events.append(.home(i, hurt: Int(convoys[i].hurt.rounded())))
            }
        }
        // Trạm Xá chữa cho đội đông thương binh nhất đang ở nhà
        helper += dt
        // Đầu máy khỏe thì Trạm Xá cũng chạy nhanh hơn; bản gốc pace = 1 nên không đổi
        var cure = Self.mend * dt * pace * scale
        if helper >= Self.aidEvery, case let down = convoys.filter({ $0.phase == .home }).reduce(0, { $0 + $1.hurt }), down >= 1 {
            helper = 0
            cure += Self.aid * scale
            events.append(.aid(Int(min(Self.aid * scale, down).rounded())))
        }
        for i in convoys.indices.sorted(by: { convoys[$0].hurt > convoys[$1].hurt }) where convoys[i].phase == .home && cure > 0 {
            let n = min(cure, convoys[i].hurt)
            convoys[i].hurt -= n; convoys[i].ready += n; cure -= n
        }
        if let t = trip, let f = front { fight(t, f, dt) }
        else if let i = convoys.indices.filter({ convoys[$0].phase == .waiting }).max(by: { convoys[$0].clock < convoys[$1].clock }) {
            // Mỗi lúc một đội vào đánh, đội tới sau chờ ngoài vòng
            seed = seed &* 6_364_136_223_846_793_005 &+ 1
            let k = kits[i]
            trip = SiegeTrip(mine: Troop(convoys[i].arm, convoys[i].aboard, tier: k.tier, car: k.car, grit: k.power), foes: foes, pot: pot, flare: k.flare, seed: seed)
            front = i
            convoys[i].phase = .fighting
            tick = 0
        } else if let k = foes.firstIndex(where: { $0.alive }) {
            // Không ai đánh thì bên kia dập lửa, gọi người dậy
            foes[k].count = min(foes[k].full, foes[k].count + Self.regrow * swell * dt)
        }
        // Hết giờ, hoặc cả ba đội không gom nổi một chuyến nào nữa
        let spent = convoys.allSatisfy { $0.phase == .home && $0.ready + $0.hurt < max(1, least) }
        if result == nil, time >= Self.length || spent {
            // Hết giờ giữa chừng: chuyến đang đánh vẫn phải tính vào báo cáo
            if let t = trip, let f = front { close(t, f) }
            result = false
            events.append(.lost)
        }
    }

    private func fight(_ t: SiegeTrip, _ f: Int, _ dt: Double) {
        tick += dt
        let near = t.beat % 10
        let gap = t.beat >= 11 && near >= 1 && near < 4 ? Self.slowPace : Self.pace
        guard tick >= gap else { return }
        tick -= gap
        t.step()
        settle(t, f)
    }

    private func mark(_ f: Int, _ k: SiegeReport.Mark.Kind, _ n: Int) { report.marks.append(.init(time: time, arm: convoys[f].arm, kind: k, count: n)) }
    /// Chuyển sự kiện của chuyến ra ngoài, xong chuyến thì cho xe quay về.
    private func settle(_ t: SiegeTrip, _ f: Int) {
        for e in t.drain() {
            events.append(.beat(f, e))
            switch e {
            case .flare(let n): mark(f, .flare, n)
            case .shot(let n, let sharp): mark(f, sharp ? .sharp : .blunt, n)
            case .foeFlare(let n): mark(f, .burned, n)
            case .fell: mark(f, .fell, 0)
            case .routed: mark(f, .routed, 0)
            case .left: if t.exit { mark(f, .dodged, 0) }
            default: break
            }
        }
        guard let end = t.end else { return }
        close(t, f)
        if end == .fallen { result = true; events.append(.won) }
    }
    /// Bỏ trận: chuyến đang đánh dở cũng phải tính người ngã.
    func abandon() { if let t = trip, let f = front { close(t, f) } }
    /// Ghi lại chuyến vừa xong và cho xe quay về.
    private func close(_ t: SiegeTrip, _ f: Int) {
        foes = t.foes
        let down = convoys[f].aboard - t.mine.count
        convoys[f].hurt += down - t.grave
        convoys[f].grave += t.grave
        report.lost += down
        report.grave += t.grave
        report.felled[convoys[f].arm.rawValue] += t.dealt
        report.tally.add(t.tally)
        convoys[f].aboard = t.mine.count
        go(f, .back)
        trip = nil
        front = nil
    }
}

extension SiegeWar {
    /// Lý do chính của trận vừa xong.
    var why: SiegeWhy { report.why(won: result == true, left: foes.reduce(0) { $0 + $1.count }) }
}

/// Người máy chơi giúp: dùng cho nút Tự đánh và các lượt tự kiểm tra.
struct WarPilot {
    var smart = true, out = true, shot = true, near = true
    /// Phần trăm lúc cần bắn hay rút mà máy lỡ nhịp.
    var miss = 0.0
    private var wait = 0.0
    private var rng: SeededRandom
    init(seed: UInt64) { rng = SeededRandom(seed: seed &* 13 &+ 3) }
    mutating func think(_ w: SiegeWar, _ dt: Double) {
        wait -= dt
        guard wait <= 0, w.result == nil else { return }
        wait = Double.random(in: 0.25...0.5, using: &rng)
        if near, w.time < 1, w.canMove { w.move(to: Vec(x: 195, y: w.foeSpot.y + 300)) }
        if let t = w.trip {
            if miss > 0, t.exit, Double.random(in: 0..<1, using: &rng) < miss { wait = 2.2; return }
            if shot, t.loaded, t.open { w.shoot() }
            if out, w.trip === t, t.exit, !shot || t.charge < SiegeRule.charge { w.retreat() }
        }
        // Một đội đánh, một đội đón sẵn ngoài vòng
        let busy = w.convoys.filter { $0.phase == .going || $0.phase == .waiting }.count
        guard busy == 0 else { return }
        let can = w.convoys.indices.filter { w.canSend($0) && (!smart || w.convoys[$0].ready >= min(200 * w.least / 80, 0.67 * (w.convoys[$0].ready + w.convoys[$0].hurt))) }
        guard !can.isEmpty else { return }
        let best = w.foe?.arm.hunter
        if smart { w.send(can.max { score(w, $0, best) < score(w, $1, best) }!) } else { w.send(can[Int.random(in: 0..<can.count, using: &rng)]) }
    }
    private func score(_ w: SiegeWar, _ i: Int, _ best: Arm?) -> Double { w.convoys[i].ready * (w.convoys[i].arm == best ? 1.4 : w.convoys[i].arm.prey == best ? 1 : 0.8) }
}
