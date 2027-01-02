import Foundation

// Vòng lõi: đánh căn cứ, nhận thưởng, nâng tướng, lính, xe, rồi đánh trại khó hơn. Luật thuần Swift, không vẽ gì ở đây.
// Bản thử của bước 1.2: lưu riêng, không đụng bản lưu của trại. Số và lý do: tài liệu D21.

/// Ba món của Xe Lửa, mỗi món đổi một cách chơi.
enum CarPart: Int, Codable, CaseIterable {
    /// Nồi áp suất: phát bắn đau hơn. Đầu máy: đi nhanh hơn, và Trạm Xá ở trại chữa nhanh hơn. Thùng xe: chở thêm lính.
    case pot, engine, bed
}

/// Mọi con số cân bằng của vòng lõi để một chỗ.
enum WarTune {
    // Trại máy: trại đầu ngang sức mình, mỗi trại sau mạnh thêm 10%. Bản thử dừng ở trại 23, vừa tầm người đã nâng hết
    static let camps = 23
    static let campBase = 1.03, campGrow = 1.1
    static let guards: [[Arm]] = [[.sling, .pot, .bike], [.pot, .bike, .sling], [.bike, .sling, .pot], [.sling, .bike, .pot], [.pot, .sling, .bike], [.bike, .pot, .sling]]
    // Thưởng trận thắng đầu ở một trại; đánh lại trại cũ và thua thì nhận một phần
    static let supplyBase = 45.0, supplyGrow = 1.12, scrapBase = 28.0, scrapGrow = 1.15
    static let badge = 3, again = 0.6, lossMost = 0.45, lossLeast = 0.1
    // Lính: 10 bậc, mỗi bậc +8% (SiegeRule). Xe: cấp 1 đến 30, mỗi cấp +3% công, +2% máu (SiegeRule)
    static let tierMax = 10, tierCost = 45.0, tierCostGrow = 1.47
    static let carMax = 30, carCost = 30.0, carCostGrow = 1.12
    static let partMax = 10, partCost = 12.0, partCostGrow = 1.28
    /// Cứ hai cấp xe thì mỗi món được thêm một nấc.
    static let partStep = 2
    static let potGain = 0.2, engineGain = 0.05, bedGain = 0.03
    static let heroMax = 20
    /// Nồi và Đầu máy tính vào số Sức bao nhiêu phần (đo bằng giả lập: đủ cả hai món thì hơn khoảng 13%).
    static let potWorth = 0.04, paceWorth = 0.1
    static let men = 300.0
    // Thương nặng vào Cấp Cứu sau trận: hồi theo thời gian, hoặc trả Tiếp Tế để hồi ngay
    static let graveKeep = 0.8, gravePerMinute = 6.0, graveLimit = 0.25, mendPer = 10.0
    /// Vết nứt (GD duyệt 01/01/2027): mỗi lần thua, trại đang đánh yếu đi một chút; hạ được thì về 0.
    static let crack = 0.03, crackMax = 5
    /// Mấy trại đầu không ai phải nằm Cấp Cứu.
    static let gentle = 3
}

/// Phần thưởng một trận.
struct WarPrize: Codable, Equatable {
    var supply = 0, scrap = 0, badge = 0
    /// Thương nặng còn phải nằm lại sau trận.
    var laid = 0
}

/// Một món nâng được, để giao diện và người giả lập cùng đọc.
enum WarItem: Equatable, Hashable {
    case level(Int), star(Int), tier(Arm), car, part(CarPart)
}

enum WarBlock: Equatable {
    /// Đã tới mức cao nhất; thiếu đồ; xe chưa đủ cấp cho món này.
    case full, short, needCar(Int)
}

struct WarSave: Codable, Equatable {
    var supply = 0, scrap = 0
    var badges: [Int: Int] = [:]
    var heroes: [Int: Fighter] = [:]
    /// Tướng dẫn từng binh chủng: Nina, Bác Anton, Chú Karim.
    var leads = [1, 0, 2]
    var tiers = [1, 1, 1]
    var car = 1
    var parts = [0, 0, 0]
    /// Số trại đã hạ. Trại kế tiếp mang đúng số này.
    var beaten = 0
    /// Người nằm Cấp Cứu của từng binh chủng, và lúc tính lần cuối.
    var laid = [0.0, 0.0, 0.0]
    var clock = 0.0
    var fights = 0
    /// Số lần thua ở trại kế tiếp, tính vào Vết nứt.
    var cracks = 0

    init() {}
    /// Trường nào thiếu thì lấy giá trị đầu, để bản sau thêm trường mà bản lưu cũ vẫn mở được.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init()
        supply = try c.decodeIfPresent(Int.self, forKey: .supply) ?? supply
        scrap = try c.decodeIfPresent(Int.self, forKey: .scrap) ?? scrap
        badges = try c.decodeIfPresent([Int: Int].self, forKey: .badges) ?? badges
        heroes = try c.decodeIfPresent([Int: Fighter].self, forKey: .heroes) ?? heroes
        leads = try c.decodeIfPresent([Int].self, forKey: .leads) ?? leads
        tiers = try c.decodeIfPresent([Int].self, forKey: .tiers) ?? tiers
        car = try c.decodeIfPresent(Int.self, forKey: .car) ?? car
        parts = try c.decodeIfPresent([Int].self, forKey: .parts) ?? parts
        beaten = try c.decodeIfPresent(Int.self, forKey: .beaten) ?? beaten
        laid = try c.decodeIfPresent([Double].self, forKey: .laid) ?? laid
        clock = try c.decodeIfPresent(Double.self, forKey: .clock) ?? clock
        fights = try c.decodeIfPresent(Int.self, forKey: .fights) ?? fights
        cracks = try c.decodeIfPresent(Int.self, forKey: .cracks) ?? cracks
        // Bản lưu hỏng thì sửa về mức đầu, không để văng
        if leads.count != 3 || Set(leads).count != 3 || !leads.allSatisfy({ (0..<Roster.count).contains($0) }) { leads = [1, 0, 2] }
        if tiers.count != 3 { tiers = [1, 1, 1] }
        if parts.count != 3 { parts = [0, 0, 0] }
        if laid.count != 3 { laid = [0, 0, 0] }
        tiers = tiers.map { min(WarTune.tierMax, max(1, $0)) }; parts = parts.map { min(WarTune.partMax, max(0, $0)) }; laid = laid.map { min(WarTune.men * WarTune.graveLimit * 1.5, max(0, $0)) }
        car = min(WarTune.carMax, max(1, car)); beaten = min(WarTune.camps, max(0, beaten)); cracks = max(0, cracks); supply = max(0, supply); scrap = max(0, scrap)
        for (k, f) in heroes { heroes[k]!.level = min(WarTune.heroMax, max(1, f.level)); heroes[k]!.star = min(5, max(0, f.star)) }
    }

    /// Trại đánh tiếp theo; hạ hết rồi thì đứng ở trại cuối.
    var front: Int { min(beaten, WarTune.camps - 1) }
    var finished: Bool { beaten >= WarTune.camps }
    func hero(_ look: Int) -> Fighter { heroes[look] ?? Fighter(look: look) }
    func lead(_ a: Arm) -> Fighter { hero(leads[a.rawValue]) }

    // MARK: Trại máy

    static func grit(_ camp: Int) -> Double { WarTune.campBase * pow(WarTune.campGrow, Double(camp)) }
    /// Phần trại này yếu đi vì Vết nứt; trại đã hạ thì không có.
    func crack(_ camp: Int) -> Double { camp == beaten ? WarTune.crack * Double(min(WarTune.crackMax, cracks)) : 0 }
    static func guards(_ camp: Int) -> [Arm] { WarTune.guards[camp % WarTune.guards.count] }
    /// Trại nào trong sáu trại máy đứng ở nấc này.
    static func temper(_ camp: Int) -> Temper { [.market, .iron, .light, .rail, .forest, .wind][camp % 6] }

    // MARK: Sức của mình

    var men: Double { WarTune.men * (1 + WarTune.bedGain * Double(parts[CarPart.bed.rawValue])) }
    var pot: Double { 1 + WarTune.potGain * Double(parts[CarPart.pot.rawValue]) }
    var pace: Double { 1 + WarTune.engineGain * Double(parts[CarPart.engine.rawValue]) }
    func kit(_ a: Arm) -> ArmKit {
        ArmKit(ready: (men - laid[a.rawValue]).rounded(), tier: tiers[a.rawValue], car: car, power: WorldRule.might(lead(a)))
    }
    /// Một con số Sức cho người chơi, 1000 là lúc mới bắt đầu. So được với `need`.
    var strength: Int {
        let sum = Arm.allCases.reduce(0.0) { $0 + Self.rate(kit($1)) }
        return Int((1000 * sum / 3 * (1 + WarTune.potWorth * (pot - 1)) * (1 + WarTune.paceWorth * (pace - 1))).rounded())
    }
    /// Sức của trại, cùng thang với `strength`.
    func need(_ camp: Int) -> Int { Int((1000 * Self.grit(camp) * (1 - crack(camp))).rounded()) }
    private static func rate(_ k: ArmKit) -> Double {
        let t = Troop(.pot, 1, tier: k.tier, car: k.car, grit: k.power)
        return (t.attack * t.health / 10).squareRoot() * pow(k.ready / WarTune.men, 0.8)
    }
    func war(_ camp: Int, seed: UInt64) -> SiegeWar {
        SiegeWar(grit: Self.grit(camp) * (1 - crack(camp)), leads: leads, squads: Self.guards(camp), kits: Arm.allCases.map { kit($0) }, pot: pot, pace: pace, seed: seed)
    }

    // MARK: Nâng cấp

    /// Giá: Tiếp Tế cho tướng và lính, Phế Liệu cho xe, Huy Hiệu của chính người đó cho sao.
    func cost(_ i: WarItem) -> Int {
        func grow(_ a: Double, _ g: Double, _ n: Int) -> Int { Int((a * pow(g, Double(n))).rounded()) }
        switch i {
        case .level(let l): return WorldRule.cost(hero(l).level)
        case .star(let l): return WorldRule.starCost[min(4, hero(l).star)]
        case .tier(let a): return grow(WarTune.tierCost, WarTune.tierCostGrow, tiers[a.rawValue] - 1)
        case .car: return grow(WarTune.carCost, WarTune.carCostGrow, car - 1)
        case .part(let p): return grow(WarTune.partCost, WarTune.partCostGrow, parts[p.rawValue])
        }
    }
    /// Vì sao chưa nâng được; nil là nâng được ngay.
    func block(_ i: WarItem) -> WarBlock? {
        switch i {
        case .level(let l): return hero(l).level >= WarTune.heroMax ? .full : supply < cost(i) ? .short : nil
        case .star(let l): return hero(l).star >= 5 ? .full : (badges[l] ?? 0) < cost(i) ? .short : nil
        case .tier(let a): return tiers[a.rawValue] >= WarTune.tierMax ? .full : supply < cost(i) ? .short : nil
        case .car: return car >= WarTune.carMax ? .full : scrap < cost(i) ? .short : nil
        case .part(let p):
            let n = parts[p.rawValue]
            if n >= WarTune.partMax { return .full }
            if car < (n + 1) * WarTune.partStep { return .needCar((n + 1) * WarTune.partStep) }
            return scrap < cost(i) ? .short : nil
        }
    }
    @discardableResult mutating func upgrade(_ i: WarItem) -> Bool {
        guard block(i) == nil else { return false }
        let c = cost(i)
        switch i {
        case .level(let l): supply -= c; var f = hero(l); f.level += 1; heroes[l] = f
        case .star(let l): badges[l]! -= c; var f = hero(l); f.star += 1; heroes[l] = f
        case .tier(let a): supply -= c; tiers[a.rawValue] += 1
        case .car: scrap -= c; car += 1
        case .part(let p): scrap -= c; parts[p.rawValue] += 1
        }
        return true
    }
    /// Mọi món nâng được trong bản thử, theo thứ tự hiện trên màn.
    var items: [WarItem] { leads.flatMap { [.level($0), .star($0)] } + Arm.allCases.map { .tier($0) } + [.car] + CarPart.allCases.map { .part($0) } }

    // MARK: Sau trận

    /// Người nằm Cấp Cứu dậy dần theo giờ thật, kể cả lúc tắt máy.
    mutating func rest(_ now: Double) {
        if clock > 0, now > clock {
            let n = (now - clock) / 60 * WarTune.gravePerMinute
            for i in laid.indices { laid[i] = max(0, laid[i] - n) }
        }
        clock = now
    }
    /// Giá Tiếp Tế để cả Cấp Cứu dậy ngay.
    var mendCost: Int { Int((laid.reduce(0, +) / WarTune.mendPer).rounded(.up)) }
    @discardableResult mutating func mend() -> Bool {
        guard mendCost > 0, supply >= mendCost else { return false }
        supply -= mendCost
        laid = [0, 0, 0]
        return true
    }
    /// Thưởng nếu thắng trại này lúc này, để hiện trước trận.
    func prize(_ camp: Int) -> WarPrize { var p = Self.pay(camp, camp >= beaten ? 1 : WarTune.again); if camp >= beaten { p.badge = Self.badge(camp) }; return p }
    /// Trại cuối cho thêm một Huy Hiệu, vừa đủ để lên ba sao khi hạ hết.
    private static func badge(_ camp: Int) -> Int { WarTune.badge + (camp == WarTune.camps - 1 ? 1 : 0) }
    private static func pay(_ camp: Int, _ part: Double) -> WarPrize {
        WarPrize(supply: Int((WarTune.supplyBase * pow(WarTune.supplyGrow, Double(camp)) * part).rounded()),
                 scrap: Int((WarTune.scrapBase * pow(WarTune.scrapGrow, Double(camp)) * part).rounded()))
    }
    /// Kết trận ở nấc `camp`: nhận thưởng, mở trại kế, đưa thương nặng vào Cấp Cứu.
    @discardableResult mutating func finish(_ w: SiegeWar, camp: Int, now: Double) -> WarPrize {
        rest(now)
        fights += 1
        let won = w.result == true, first = won && camp >= beaten
        let part = first ? 1 : won ? WarTune.again : WarTune.lossLeast + (WarTune.lossMost - WarTune.lossLeast) * (1 - w.hold)
        var p = Self.pay(camp, part)
        if !won, camp >= beaten { cracks += 1 }
        if first { cracks = 0; p.badge = Self.badge(camp); beaten = camp + 1; for l in leads { badges[l, default: 0] += p.badge } }
        supply += p.supply
        scrap += p.scrap
        if camp >= WarTune.gentle {
            for (i, c) in w.convoys.enumerated() { laid[i] = min(men * WarTune.graveLimit, laid[i] + c.grave * WarTune.graveKeep) }
        }
        p.laid = Int(laid.reduce(0, +).rounded())
        return p
    }
}
