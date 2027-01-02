import Foundation

// Doanh trại và đánh căn cứ, bám cơ chế Dark War: nhà chính chặn trần mọi nhà, ba trại lính, luyện và nâng bậc theo đợt có thời gian,
// Trạm Xá, hàng chờ, Phiếu Tăng Tốc, tướng chiến binh. Luật thuần Swift, không vẽ gì ở đây. Số và lý do: tài liệu D22.

/// Ba món của Xe Lửa, mỗi món đổi một cách chơi.
enum CarPart: Int, Codable, CaseIterable { case pot, engine, bed }

/// Nhà trong doanh trại. `hq` là Lửa Trại Trung Tâm, chặn trần mọi nhà khác.
enum House: Int, Codable, CaseIterable {
    case hq, pot, bike, sling, clinic, garage
    var arm: Arm? { (1...3).contains(rawValue) ? Arm(rawValue: rawValue - 1) : nil }
    static func camp(_ a: Arm) -> House { House(rawValue: a.rawValue + 1)! }
}

enum Grade: Int, Codable { case b, a, s }

/// Chín tướng chiến binh: mỗi binh chủng ba người, hạng S, A, B.
struct Champ: Equatable {
    enum Perk { case build, train, heal, yield, loot }
    let id: Int, arm: Arm, grade: Grade, perk: Perk
    static let all: [Champ] = [
        Champ(id: 0, arm: .pot, grade: .s, perk: .train), Champ(id: 1, arm: .pot, grade: .a, perk: .heal), Champ(id: 2, arm: .pot, grade: .b, perk: .build),
        Champ(id: 3, arm: .bike, grade: .s, perk: .loot), Champ(id: 4, arm: .bike, grade: .a, perk: .train), Champ(id: 5, arm: .bike, grade: .b, perk: .yield),
        Champ(id: 6, arm: .sling, grade: .s, perk: .build), Champ(id: 7, arm: .sling, grade: .a, perk: .yield), Champ(id: 8, arm: .sling, grade: .b, perk: .heal),
    ]
    static func squad(_ a: Arm) -> [Champ] { all.filter { $0.arm == a } }
}

/// Một tướng trong tay người chơi: cấp tốn Tiếp Tế, sao và chiêu mộ tốn mảnh của chính người đó.
struct Warrior: Codable, Equatable { var level = 1, star = 0, shards = 0, own = false }

enum Rush: Int, Codable, CaseIterable {
    /// Phiếu dùng cho mọi việc, hoặc chỉ cho một loại việc.
    case any, build, train, heal
}

/// Một việc đang chờ giờ.
struct Job: Codable, Equatable {
    enum Work: Codable, Equatable {
        case build(House)
        case train(Arm, tier: Int, n: Int)
        /// Nâng lính cũ từ bậc này lên bậc kế.
        case promote(Arm, tier: Int, n: Int)
        case heal([[Int]])
    }
    var work: Work
    var start: Double, end: Double
    var helped = false
    var rush: Rush { switch work { case .build: return .build; case .train, .promote: return .train; case .heal: return .heal } }
    func left(_ now: Double) -> Double { max(0, end - now) }
    func part(_ now: Double) -> Double { min(1, max(0, (now - start) / max(1, end - start))) }
}

/// Mọi con số cân bằng để một chỗ.
enum WarTune {
    // Trại máy
    static let camps = 30
    static let campBase = 0.56, campGrow = 1.14
    static let eachBase = 150.0, eachGrow = 1.055
    static let guards: [[Arm]] = [[.sling, .pot, .bike], [.pot, .bike, .sling], [.bike, .sling, .pot], [.sling, .bike, .pot], [.pot, .sling, .bike], [.bike, .pot, .sling]]
    // Thưởng trận thắng đầu; đánh lại và thua thì nhận một phần
    static let supplyBase = 260.0, supplyGrow = 1.15, scrapBase = 170.0, scrapGrow = 1.15
    static let again = 0.6, lossMost = 0.45, lossLeast = 0.1
    // Nhà: 30 cấp như Dark War
    static let houseMax = 30
    static let buildSupply = [110.0, 55, 55, 55, 40, 30], buildScrap = [60.0, 25, 25, 25, 20, 50], buildGrow = 1.24
    /// Giây xây cấp đầu của từng nhà, mỗi cấp lâu hơn 40%.
    static let buildTime = [30.0, 14, 14, 14, 10, 12], timeGrow = 1.4
    // Lính: cứ ba cấp trại lính mở một bậc
    static let tierMax = 10, tierStep = 3
    static let trainCost = 1.0, trainCostGrow = 1.42, trainTime = 2.0, trainTimeGrow = 1.33
    /// Mỗi đợt luyện được bao nhiêu người.
    static let batchBase = 30, batchStep = 10
    static let startMen = 150
    // Chữa thương: một phần giá và giờ luyện; phần tràn sang Cấp Cứu thì gấp đôi
    static let healCost = 0.3, healTime = 0.35
    static let bedBase = 80, bedStep = 28, graceClinic = 3
    /// Sau trận, phần thương nhẹ chưa kịp khỏi phải vào Trạm Xá; thương nặng thì vào hết.
    static let hurtKeep = 0.15
    // Xe
    static let carCost = 30.0, carCostGrow = 1.2
    static let partMax = 10, partStep = 2, partCost = 40.0, partCostGrow = 1.55
    static let potGain = 0.2, engineGain = 0.05, bedGain = 0.03
    static let potWorth = 0.04, paceWorth = 0.1
    // Tướng
    static let heroMax = 60, heroCost = 25.0, heroCostGrow = 1.13
    static let heroBase = [0.03, 0.04, 0.055], levelGain = 1.03, starGain = 1.1
    static let skill = [0.05, 0.1, 0.18], together = 1.15
    static let starCost = [10, 20, 40, 80, 160], unlock = [0, 20, 30]
    /// Tỉ lệ chiêu mộ hạng B, A, S; và số lần quay chắc chắn có mảnh hạng S.
    static let odds = [0.56, 0.32, 0.12], pity = 15, shardPull = 5
    // Sức chở của một đội
    static let carryBase = 200.0, carryHQ = 8.0, carryLevel = 1.0, carryStar = 8.0
    // Kho tự sinh đồ, đầy sau mười giờ
    static let yieldSupply = 40.0, yieldScrap = 24.0, yieldGrow = 1.19, yieldHours = 10.0
    // Tăng tốc
    static let rushSizes = [1, 5, 15, 60]
    /// Đổi Tinh Thạch lấy một phiếu 1 giờ.
    static let hourPrice = 55
    /// Chỉ việc xây được miễn phí phút cuối. Nhờ giúp bớt 5%, việc ngắn thì bớt 10% nhưng không quá một phút.
    static let freeUnder = 60.0, helpMost = 60.0, helpShort = 0.1, helpPart = 0.05
    /// Mỗi ngày chỉ chừng này trận đánh lại trại cũ có phiếu và lượt chiêu mộ.
    static let farm = 9
    static let crack = 0.03, crackMax = 5
}

/// Phần thưởng một trận.
struct WarPrize: Codable, Equatable {
    var supply = 0, scrap = 0, gems = 0, tickets = 0
    /// Phiếu 5 phút dùng cho mọi việc.
    var rush = 0
    /// Tướng tặng khi hạ trại mốc.
    var champ: Int?
    /// Tướng tặng đã có từ trước, nên đổi thành mảnh.
    var spare = false
    /// Vào Trạm Xá và mất hẳn sau trận.
    var laid = 0, lost = 0
}

enum WarItem: Equatable, Hashable { case house(House), level(Int), star(Int), unlock(Int), car, part(CarPart) }

enum WarBlock: Equatable {
    /// Đã cao nhất; thiếu đồ; cần một nhà lên cấp; hàng chờ đang bận; cần xe lên cấp; chưa có tướng này.
    case full, short, need(House, Int), busy, needCar(Int), locked
}

struct WarSave: Codable, Equatable {
    var supply = 300, scrap = 200, gems = 50, tickets = 1
    var houses = [1, 1, 1, 1, 1, 1]
    var champs = Champ.all.map { Warrior(own: $0.grade == .b) }
    /// Lính khỏe và thương binh, theo binh chủng rồi theo bậc.
    var troops = Array(repeating: [WarTune.startMen] + Array(repeating: 0, count: WarTune.tierMax - 1), count: 3)
    var ward = Array(repeating: Array(repeating: 0, count: WarTune.tierMax), count: 3)
    var jobs: [Job] = []
    /// Số đội thợ xây. Đội thứ hai là món bán sau này.
    var builders = 1
    var rush = [[3, 2, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]]
    var car = 1, parts = [0, 0, 0]
    var beaten = 0, fights = 0, wins = 0, cracks = 0
    /// Lần cuối lấy đồ trong kho, và ngày nhận quà gần nhất.
    var gathered = 0.0, gift = 0
    var pulls = 0
    /// Giờ lớn nhất đã thấy, để đồng hồ máy bị vặn lùi không khóa hàng chờ; số trận đánh lại trong ngày.
    var seen = 0.0, farmDay = 0, farmed = 0

    init() {}
    /// Trường nào thiếu thì lấy giá trị đầu, để bản sau thêm trường mà bản lưu cũ vẫn mở được.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init()
        func get<T: Decodable>(_ k: CodingKeys, _ v: T) throws -> T { try c.decodeIfPresent(T.self, forKey: k) ?? v }
        supply = max(0, try get(.supply, supply)); scrap = max(0, try get(.scrap, scrap)); gems = max(0, try get(.gems, gems)); tickets = max(0, try get(.tickets, tickets))
        houses = try get(.houses, houses); champs = try get(.champs, champs); troops = try get(.troops, troops); ward = try get(.ward, ward)
        jobs = try get(.jobs, jobs); builders = min(2, max(1, try get(.builders, builders))); rush = try get(.rush, rush); car = try get(.car, car); parts = try get(.parts, parts)
        beaten = min(WarTune.camps, max(0, try get(.beaten, beaten))); fights = try get(.fights, fights); wins = try get(.wins, wins); cracks = max(0, try get(.cracks, cracks))
        gathered = try get(.gathered, gathered); gift = try get(.gift, gift); pulls = try get(.pulls, pulls)
        seen = try get(.seen, seen); farmDay = try get(.farmDay, farmDay); farmed = try get(.farmed, farmed)
        // Bản lưu hỏng thì sửa về mức đầu, không để văng
        let z = WarSave()
        func grid(_ g: [[Int]], _ rows: Int, _ n: Int) -> Bool { g.count == rows && g.allSatisfy { $0.count == n && $0.allSatisfy { $0 >= 0 } } }
        if houses.count != 6 { houses = z.houses }
        houses = houses.map { min(WarTune.houseMax, max(1, $0)) }
        if champs.count != Champ.all.count { champs = z.champs }
        for i in champs.indices { champs[i].level = min(WarTune.heroMax, max(1, champs[i].level)); champs[i].star = min(5, max(0, champs[i].star)); champs[i].shards = max(0, champs[i].shards); if Champ.all[i].grade == .b { champs[i].own = true } }
        if !grid(troops, 3, WarTune.tierMax) { troops = z.troops }
        if !grid(ward, 3, WarTune.tierMax) { ward = z.ward }
        if !grid(rush, 4, 4) { rush = z.rush }
        if parts.count != 3 { parts = z.parts }
        parts = parts.map { min(WarTune.partMax, max(0, $0)) }
        car = min(WarTune.houseMax, max(1, car))
        jobs = jobs.filter { j in
            switch j.work {
            case .build: return j.end.isFinite
            case .train(_, let t, let n): return (1...WarTune.tierMax).contains(t) && n > 0 && j.end.isFinite
            case .promote(_, let t, let n): return (1..<WarTune.tierMax).contains(t) && n > 0 && j.end.isFinite
            case .heal(let g): return grid(g, 3, WarTune.tierMax) && j.end.isFinite
            }
        }
    }

    // MARK: Nhà

    func level(_ h: House) -> Int { houses[h.rawValue] }
    var hq: Int { level(.hq) }
    /// Bậc lính cao nhất trại này luyện được: cấp 1 bậc 1, cấp 4 bậc 2, … cấp 28 bậc 10.
    func tier(_ a: Arm) -> Int { Self.tier(level(.camp(a))) }
    static func tier(_ level: Int) -> Int { min(WarTune.tierMax, (level - 1) / WarTune.tierStep + 1) }
    func batch(_ a: Arm) -> Int { WarTune.batchBase + WarTune.batchStep * level(.camp(a)) }
    var beds: Int { WarTune.bedBase + WarTune.bedStep * level(.clinic) }
    /// Cấp Cứu nhận phần tràn, bằng nửa Trạm Xá.
    var icu: Int { beds / 2 }
    /// Hai nhà phải theo kịp nhà chính trước khi nhà chính lên tiếp: một trong ba trại lính, và Trạm Xá hoặc Xưởng, thay phiên nhau.
    static func gates(_ hq: Int) -> [House] { hq < 2 ? [] : [[.pot, .sling, .bike][hq % 3], hq % 2 == 0 ? .garage : .clinic] }
    func gate() -> House? { Self.gates(hq).first { level($0) < hq } }

    // MARK: Tướng

    func own(_ i: Int) -> Bool { champs[i].own }
    /// Phần sức một tướng góp cho đội.
    static func worth(_ g: Grade, _ w: Warrior) -> Double { WarTune.heroBase[g.rawValue] * pow(WarTune.levelGain, Double(w.level - 1)) * pow(WarTune.starGain, Double(w.star)) }
    func worth(_ i: Int) -> Double { Self.worth(Champ.all[i].grade, champs[i]) }
    func squad(_ a: Arm) -> [Champ] { Champ.squad(a).filter { own($0.id) } }
    /// Ba tướng cùng binh chủng thì cả đội mạnh thêm 15%, như Dark War.
    func bond(_ a: Arm) -> Bool { squad(a).count == 3 }
    func lead(_ a: Arm) -> Double { (1 + squad(a).reduce(0) { $0 + worth($1.id) }) * (bond(a) ? WarTune.together : 1) }
    /// Lúc bùng lửa, chiêu của tướng làm đòn mạnh thêm chừng này lần.
    func flare(_ a: Arm) -> Double { 1 + squad(a).reduce(0) { $0 + WarTune.skill[$1.grade.rawValue] * (1 + 0.2 * Double(champs[$1.id].star)) } }
    static func perk(_ g: Grade, star: Int) -> Double { [0.05, 0.08, 0.12][g.rawValue] * (1 + 0.3 * Double(star)) }
    func perk(_ p: Champ.Perk) -> Double { Champ.all.filter { $0.perk == p && own($0.id) }.reduce(0) { $0 + Self.perk($1.grade, star: champs[$1.id].star) } }
    var heroCap: Int { min(WarTune.heroMax, 2 * hq) }

    // MARK: Lính và sức đánh

    var carry: Int { Int((WarTune.carryBase + WarTune.carryHQ * Double(hq)).rounded()) }
    func carry(_ a: Arm) -> Int {
        let h = squad(a).reduce(0.0) { $0 + WarTune.carryLevel * Double(champs[$1.id].level) + WarTune.carryStar * Double(champs[$1.id].star) }
        return Int(((Double(carry) + h) * (1 + WarTune.bedGain * Double(parts[CarPart.bed.rawValue]))).rounded())
    }
    func men(_ a: Arm) -> Int { troops[a.rawValue].reduce(0, +) }
    /// Lính lên xe: bậc cao đi trước, theo sức chở.
    func aboard(_ a: Arm) -> [Int] {
        var room = carry(a), out = Array(repeating: 0, count: WarTune.tierMax)
        for t in stride(from: WarTune.tierMax - 1, through: 0, by: -1) where room > 0 { let n = min(room, troops[a.rawValue][t]); out[t] = n; room -= n }
        return out
    }
    func kit(_ a: Arm) -> ArmKit {
        let b = aboard(a), n = b.reduce(0, +)
        let mean = n == 0 ? 1 : b.enumerated().reduce(0.0) { $0 + Double($1.element) * pow(1.08, Double($1.offset)) } / Double(n)
        return ArmKit(ready: Double(n), tier: 1, car: car, power: mean * lead(a), flare: flare(a))
    }
    var pot: Double { 1 + WarTune.potGain * Double(parts[CarPart.pot.rawValue]) }
    var pace: Double { 1 + WarTune.engineGain * Double(parts[CarPart.engine.rawValue]) }
    var canFight: Bool { Arm.allCases.contains { men($0) >= 40 } }
    /// Một con số Sức cho người chơi, so được với `need`.
    var strength: Int {
        let sum = Arm.allCases.reduce(0.0) { s, a in
            let k = kit(a), t = Troop(.pot, 1, car: k.car, grit: k.power)
            return s + (t.attack * t.health / 10).squareRoot() * pow(k.ready / 300, 0.8) * (1 + 0.25 * (k.flare - 1))
        }
        return Int((1000 * sum / 3 * (1 + WarTune.potWorth * (pot - 1)) * (1 + WarTune.paceWorth * (pace - 1))).rounded())
    }

    // MARK: Trại máy

    var front: Int { min(beaten, WarTune.camps - 1) }
    var finished: Bool { beaten >= WarTune.camps }
    static func grit(_ camp: Int) -> Double { WarTune.campBase * pow(WarTune.campGrow, Double(camp)) }
    static func each(_ camp: Int) -> Double { (WarTune.eachBase * pow(WarTune.eachGrow, Double(camp))).rounded() }
    func crack(_ camp: Int) -> Double { camp == beaten ? WarTune.crack * Double(min(WarTune.crackMax, cracks)) : 0 }
    static func guards(_ camp: Int) -> [Arm] { WarTune.guards[camp % WarTune.guards.count] }
    /// Trại nào trong sáu trại máy đứng ở nấc này.
    static func temper(_ camp: Int) -> Temper { [.market, .iron, .light, .rail, .forest, .wind][camp % 6] }
    func need(_ camp: Int) -> Int { Int((1000 * Self.grit(camp) * (1 - crack(camp))).rounded()) }
    func war(_ camp: Int, seed: UInt64) -> SiegeWar {
        let n = Self.each(camp)
        // Trại sau đông người hơn, nên sức mỗi người giảm tương ứng để tổng sức vẫn đúng thang
        return SiegeWar(grit: Self.grit(camp) * (1 - crack(camp)) / pow(n / 250, 0.8), leads: Arm.allCases.map { a in squad(a).max { $0.grade.rawValue < $1.grade.rawValue }!.id }, squads: Self.guards(camp), each: n, kits: Arm.allCases.map { kit($0) }, pot: pot, pace: pace, seed: seed)
    }

    // MARK: Giá, giờ, nâng cấp

    struct Price: Equatable { var supply = 0, scrap = 0, shards = 0 }
    func price(_ i: WarItem) -> Price {
        func grow(_ a: Double, _ g: Double, _ n: Int) -> Int { Int((a * pow(g, Double(n))).rounded()) }
        switch i {
        case .house(let h): return Price(supply: grow(WarTune.buildSupply[h.rawValue], WarTune.buildGrow, level(h) - 1), scrap: grow(WarTune.buildScrap[h.rawValue], WarTune.buildGrow, level(h) - 1))
        case .level(let k): return Price(supply: grow(WarTune.heroCost, WarTune.heroCostGrow, champs[k].level - 1))
        case .star(let k): return Price(shards: WarTune.starCost[min(4, champs[k].star)])
        case .unlock(let k): return Price(shards: WarTune.unlock[Champ.all[k].grade.rawValue])
        case .car: return Price(scrap: grow(WarTune.carCost, WarTune.carCostGrow, car - 1))
        case .part(let p): return Price(scrap: grow(WarTune.partCost, WarTune.partCostGrow, parts[p.rawValue]))
        }
    }
    /// Giây xây cấp kế của một nhà.
    func time(_ h: House) -> Double { (WarTune.buildTime[h.rawValue] * pow(WarTune.timeGrow, Double(level(h) - 1)) / (1 + perk(.build))).rounded() }
    func building(_ h: House) -> Bool { jobs.contains { $0.work == .build(h) } }
    private var builds: Int { jobs.filter { if case .build = $0.work { return true }; return false }.count }
    func job(_ a: Arm) -> Job? { jobs.first { switch $0.work { case .train(let b, _, _), .promote(let b, _, _): return a == b; default: return false } } }
    var healing: Job? { jobs.first { if case .heal = $0.work { return true }; return false } }

    /// Vì sao chưa nâng được; nil là nâng được ngay.
    func block(_ i: WarItem) -> WarBlock? {
        let p = price(i), short = supply < p.supply || scrap < p.scrap
        switch i {
        case .house(let h):
            if level(h) >= WarTune.houseMax { return .full }
            if building(h) { return .busy }
            if h == .hq { if let g = gate() { return .need(g, hq) } } else if level(h) >= hq { return .need(.hq, level(h) + 1) }
            return builds >= builders ? .busy : short ? .short : nil
        case .level(let k):
            if !own(k) { return .locked }
            return champs[k].level >= WarTune.heroMax ? .full : champs[k].level >= heroCap ? .need(.hq, champs[k].level / 2 + 1) : short ? .short : nil
        case .star(let k): return !own(k) ? .locked : champs[k].star >= 5 ? .full : champs[k].shards < p.shards ? .short : nil
        case .unlock(let k): return own(k) ? .full : champs[k].shards < p.shards ? .short : nil
        case .car: return car >= WarTune.houseMax ? .full : car >= level(.garage) ? .need(.garage, car + 1) : short ? .short : nil
        case .part(let q):
            let n = parts[q.rawValue]
            return n >= WarTune.partMax ? .full : car < (n + 1) * WarTune.partStep ? .needCar((n + 1) * WarTune.partStep) : short ? .short : nil
        }
    }
    @discardableResult mutating func upgrade(_ i: WarItem, now: Double) -> Bool {
        guard block(i) == nil else { return false }
        let p = price(i)
        supply -= p.supply; scrap -= p.scrap
        switch i {
        case .house(let h): jobs.append(Job(work: .build(h), start: now, end: now + time(h)))
        case .level(let k): champs[k].level += 1
        case .star(let k): champs[k].shards -= p.shards; champs[k].star += 1
        case .unlock(let k): champs[k].shards -= p.shards; champs[k].own = true
        case .car: car += 1
        case .part(let q): parts[q.rawValue] += 1
        }
        return true
    }
    var items: [WarItem] { House.allCases.map { .house($0) } + Champ.all.flatMap { [.level($0.id), .star($0.id), .unlock($0.id)] } + [.car] + CarPart.allCases.map { .part($0) } }

    // MARK: Luyện lính

    static func cost(_ tier: Int) -> Double { WarTune.trainCost * pow(WarTune.trainCostGrow, Double(tier - 1)) }
    static func seconds(_ tier: Int) -> Double { WarTune.trainTime * pow(WarTune.trainTimeGrow, Double(tier - 1)) }
    private var drill: Double { 1 + perk(.train) }
    func trainPrice(_ tier: Int, _ n: Int) -> Int { Int((Self.cost(tier) * Double(n)).rounded(.up)) }
    func trainTime(_ tier: Int, _ n: Int) -> Double { max(1, (Self.seconds(tier) * Double(n) / drill).rounded()) }
    /// Nâng bậc chỉ trả phần chênh giữa hai bậc.
    func promotePrice(_ tier: Int, _ n: Int) -> Int { Int(((Self.cost(tier + 1) - Self.cost(tier)) * Double(n)).rounded(.up)) }
    func promoteTime(_ tier: Int, _ n: Int) -> Double { max(1, ((Self.seconds(tier + 1) - Self.seconds(tier)) * Double(n) / drill).rounded()) }
    /// Bậc thấp nhất còn lính cũ nâng được; nil là không còn ai.
    func oldest(_ a: Arm) -> Int? { (1..<tier(a)).first { troops[a.rawValue][$0 - 1] > 0 } }

    @discardableResult mutating func train(_ a: Arm, _ n: Int, now: Double) -> Bool {
        let t = tier(a), c = trainPrice(t, n)
        guard n > 0, n <= batch(a), job(a) == nil, supply >= c else { return false }
        supply -= c
        jobs.append(Job(work: .train(a, tier: t, n: n), start: now, end: now + trainTime(t, n)))
        return true
    }
    @discardableResult mutating func promote(_ a: Arm, tier t: Int, _ n: Int, now: Double) -> Bool {
        let c = promotePrice(t, n)
        guard n > 0, n <= batch(a), t >= 1, t < tier(a), troops[a.rawValue][t - 1] >= n, job(a) == nil, supply >= c else { return false }
        supply -= c
        troops[a.rawValue][t - 1] -= n
        jobs.append(Job(work: .promote(a, tier: t, n: n), start: now, end: now + promoteTime(t, n)))
        return true
    }

    // MARK: Trạm Xá

    static func sum(_ g: [[Int]]) -> Int { g.reduce(0) { $0 + $1.reduce(0, +) } }
    /// Thương binh đang nằm chờ, chưa chữa.
    var laid: Int { Self.sum(ward) }
    /// Còn nhận được bao nhiêu thương binh nữa, tính cả Cấp Cứu. Việc đã tới giờ mà chưa chốt thì coi như xong.
    func room(_ now: Double) -> Int {
        var care = 0, n = beds
        for j in jobs {
            if case .heal(let g) = j.work, j.end > now { care = Self.sum(g) }
            if j.work == .build(.clinic), j.end <= now { n += WarTune.bedStep }
        }
        return max(0, n + n / 2 - laid - care)
    }
    /// Ra trận lúc này dễ mất lính hẳn vì Trạm Xá gần đầy.
    func risky(_ now: Double) -> Bool { level(.clinic) >= WarTune.graceClinic && room(now) < carry / 2 }
    /// Chọn tối đa `n` người để chữa, bậc cao trước.
    func pick(_ n: Int) -> [[Int]] {
        var g = ward.map { $0.map { _ in 0 } }, room = n
        for t in stride(from: WarTune.tierMax - 1, through: 0, by: -1) { for a in 0..<3 where room > 0 { let k = min(room, ward[a][t]); g[a][t] = k; room -= k } }
        return g
    }
    /// Phần vượt số giường là nằm Cấp Cứu: chữa đắt và lâu gấp đôi. Tính theo cả số đang nằm lúc bấm chữa.
    private func load(_ g: [[Int]]) -> Double { laid == 0 ? 1 : 1 + Double(max(0, laid - beds)) / Double(laid) }
    func healPrice(_ g: [[Int]]) -> Int { Int((g.reduce(0.0) { $0 + $1.enumerated().reduce(0.0) { $0 + Double($1.element) * Self.cost($1.offset + 1) } } * WarTune.healCost * load(g)).rounded(.up)) }
    func healTime(_ g: [[Int]]) -> Double { max(1, (g.reduce(0.0) { $0 + $1.enumerated().reduce(0.0) { $0 + Double($1.element) * Self.seconds($1.offset + 1) } } * WarTune.healTime * load(g) / (1 + perk(.heal))).rounded()) }
    /// Chữa được nhiều nhất bao nhiêu người với số Tiếp Tế đang có.
    var healable: Int { var lo = 0, hi = laid; while lo < hi { let m = (lo + hi + 1) / 2; if healPrice(pick(m)) <= supply { lo = m } else { hi = m - 1 } }; return lo }
    @discardableResult mutating func heal(_ n: Int, now: Double) -> Bool {
        let g = pick(n), c = healPrice(g)
        guard Self.sum(g) > 0, healing == nil, supply >= c else { return false }
        supply -= c
        for a in 0..<3 { for t in 0..<WarTune.tierMax { ward[a][t] -= g[a][t] } }
        jobs.append(Job(work: .heal(g), start: now, end: now + healTime(g)))
        return true
    }

    // MARK: Hàng chờ và tăng tốc

    /// Việc nào tới giờ thì xong. Trả về những việc vừa xong.
    @discardableResult mutating func settle(_ now: Double, day: Int? = nil) -> [Job] {
        // Đồng hồ máy bị vặn lùi: dời mọi mốc về theo, không ai bị khóa hàng chờ
        if now < seen - 120 {
            let back = seen - now
            gathered = min(now, gathered - back)
            // Kẹp về hôm nay, không trừ bớt: vặn lùi vài phút không được nhận quà thêm lần nữa
            gift = min(gift, day ?? Int(now / 86400)); farmDay = min(farmDay, Int(now / 86400))
            for i in jobs.indices { jobs[i].start -= back; jobs[i].end -= back }
            seen = now
        }
        seen = max(seen, now)
        if gathered == 0 { gathered = now }
        let done = jobs.filter { $0.end <= now }
        guard !done.isEmpty else { return [] }
        jobs.removeAll { $0.end <= now }
        for j in done {
            switch j.work {
            case .build(let h): houses[h.rawValue] = min(WarTune.houseMax, houses[h.rawValue] + 1)
            case .train(let a, let t, let n): troops[a.rawValue][t - 1] += n
            case .promote(let a, let t, let n): troops[a.rawValue][t] += n
            case .heal(let g): for a in 0..<3 { for t in 0..<WarTune.tierMax { troops[a][t] += g[a][t] } }
            }
        }
        return done
    }
    private func index(_ w: Job.Work) -> Int? { jobs.firstIndex { $0.work == w } }
    /// Trại bạn (máy) giúp một tay, mỗi việc một lần.
    @discardableResult mutating func help(_ w: Job.Work) -> Bool {
        guard let i = index(w), !jobs[i].helped else { return false }
        jobs[i].helped = true
        let all = jobs[i].end - jobs[i].start
        jobs[i].end -= max(min(WarTune.helpMost, all * WarTune.helpShort), all * WarTune.helpPart)
        return true
    }
    /// Một viên Tinh Thạch Lửa cho mỗi phút còn lại; việc xây còn dưới một phút thì miễn phí.
    private func free(_ j: Job) -> Double { j.rush == .build ? WarTune.freeUnder : 0 }
    func gemCost(_ j: Job, now: Double) -> Int { let l = j.left(now); return l <= free(j) ? 0 : Int((l / 60).rounded(.up)) }
    @discardableResult mutating func finish(_ w: Job.Work, now: Double) -> Bool {
        guard let i = index(w), case let c = gemCost(jobs[i], now: now), gems >= c else { return false }
        gems -= c
        jobs[i].end = now
        return true
    }
    func tickets(_ k: Rush, _ size: Int) -> Int { rush[k.rawValue][size] }
    @discardableResult mutating func hurry(_ w: Job.Work, _ k: Rush, _ size: Int, _ n: Int = 1) -> Bool {
        guard let i = index(w), n > 0, k == .any || k == jobs[i].rush, rush[k.rawValue][size] >= n else { return false }
        rush[k.rawValue][size] -= n
        jobs[i].end -= Double(n * WarTune.rushSizes[size]) * 60
        return true
    }
    @discardableResult mutating func buyHour() -> Bool { guard gems >= WarTune.hourPrice else { return false }; gems -= WarTune.hourPrice; rush[0][3] += 1; return true }
    /// Chọn phiếu vừa đủ cho một việc: phiếu riêng trước, tờ lớn trước, không phí quá một tờ nhỏ nhất còn lại.
    func plan(_ j: Job, now: Double) -> [(Rush, Int, Int)] {
        let goal = j.left(now) - free(j)
        var left = goal, out: [(Rush, Int, Int)] = []
        var have = rush
        for k in [j.rush, .any] { for s in stride(from: 3, through: 0, by: -1) where left > 0 {
            let n = min(have[k.rawValue][s], Int(left / Double(WarTune.rushSizes[s] * 60)))
            if n > 0 { out.append((k, s, n)); have[k.rawValue][s] -= n; left -= Double(n * WarTune.rushSizes[s] * 60) }
        } }
        // Còn lẻ thì bù một tờ nhỏ nhất đủ phủ
        if left > 0 { search: for s in 0..<4 { for k in [j.rush, .any] where have[k.rawValue][s] > 0 && Double(WarTune.rushSizes[s] * 60) >= left { out.append((k, s, 1)); break search } } }
        // Bỏ bớt tờ đã thành thừa, tờ nhỏ trước
        var sum = out.reduce(0.0) { $0 + Double($1.2 * WarTune.rushSizes[$1.1] * 60) }
        guard sum >= goal else { return out }
        for i in out.indices.sorted(by: { out[$0].1 < out[$1].1 }) { let one = Double(WarTune.rushSizes[out[i].1] * 60); while out[i].2 > 0, sum - one >= goal { out[i].2 -= 1; sum -= one } }
        return out.filter { $0.2 > 0 }
    }

    // MARK: Kho, quà ngày, chiêu mộ

    /// Đồ kho đã sinh ra từ lần lấy trước.
    func stored(_ now: Double) -> (supply: Int, scrap: Int, full: Bool) {
        let h = gathered == 0 ? 0 : min(WarTune.yieldHours, max(0, now - gathered) / 3600), g = pow(WarTune.yieldGrow, Double(hq - 1)) * (1 + perk(.yield))
        return (Int(WarTune.yieldSupply * g * h), Int(WarTune.yieldScrap * g * h), h >= WarTune.yieldHours)
    }
    @discardableResult mutating func gather(_ now: Double) -> Bool {
        let s = stored(now)
        guard s.supply > 0 else { return false }
        supply += s.supply; scrap += s.scrap; gathered = now
        return true
    }
    /// Quà mỗi ngày: Tinh Thạch, phiếu và một lượt chiêu mộ.
    @discardableResult mutating func daily(_ day: Int) -> Bool {
        guard day > gift else { return false }
        gift = day
        gems += 20; tickets += 1; rush[0][1] += 4; rush[0][3] += 1
        return true
    }
    /// Một lượt chiêu mộ. Trả về tướng nhận mảnh.
    mutating func recruit(seed: UInt64) -> Int? {
        guard tickets > 0 else { return nil }
        tickets -= 1
        pulls += 1
        var r = SeededRandom(seed: seed)
        let x = Double.random(in: 0..<1, using: &r)
        let g: Grade = pulls >= WarTune.pity || x < WarTune.odds[2] ? .s : x < WarTune.odds[2] + WarTune.odds[1] ? .a : .b
        if g == .s { pulls = 0 }
        let who = Champ.all.filter { $0.grade == g }.randomElement(using: &r)!.id
        champs[who].shards += WarTune.shardPull
        return who
    }

    // MARK: Sau trận

    /// Trại mốc tặng tướng: 3 Zola, 6 Rune, 9 Kaede, 12 Hạnh.
    static let milestone = [2: 4, 5: 1, 8: 7, 11: 0]
    func prize(_ camp: Int) -> WarPrize { Self.pay(camp, camp >= beaten ? 1 : WarTune.again, first: camp >= beaten, bonus: perk(.loot)) }
    private static func pay(_ camp: Int, _ part: Double, first: Bool, bonus: Double) -> WarPrize {
        var p = WarPrize(supply: Int((WarTune.supplyBase * pow(WarTune.supplyGrow, Double(camp)) * part * (1 + bonus)).rounded()), scrap: Int((WarTune.scrapBase * pow(WarTune.scrapGrow, Double(camp)) * part * (1 + bonus)).rounded()))
        if first { p.gems = 10; p.tickets = 2; p.rush = 3 + camp / 3; p.champ = milestone[camp] }
        return p
    }
    /// Kết trận: nhận thưởng, mở trại kế, đưa thương binh vào Trạm Xá; tràn cả Cấp Cứu thì mất hẳn.
    @discardableResult mutating func finish(_ w: SiegeWar, camp: Int, now: Double, quit: Bool = false) -> WarPrize {
        fights += 1
        let today = Int(now / 86400)
        if farmDay != today { farmDay = today; farmed = 0 }
        let won = w.result == true, first = won && camp >= beaten
        var p = Self.pay(camp, first ? 1 : won ? WarTune.again : WarTune.lossLeast + (WarTune.lossMost - WarTune.lossLeast) * (1 - w.hold), first: first, bonus: perk(.loot))
        // Bỏ trận giữa chừng: thương binh vẫn tính, nhưng không có đồ và không thành Vết nứt
        if quit { p = WarPrize() } else if !won, camp >= beaten { cracks += 1 }
        if won { wins += 1; if !first, farmed < WarTune.farm { farmed += 1; p.rush = 1; if farmed % 3 == 0 { p.tickets = 1 } } }
        if first { cracks = 0; beaten = camp + 1 }
        if let c = p.champ { if own(c) { p.spare = true; champs[c].shards += WarTune.unlock[Champ.all[c].grade.rawValue] } else { champs[c].own = true } }
        supply += p.supply; scrap += p.scrap; gems += p.gems; tickets += p.tickets; rush[0][1] += p.rush
        var room = self.room(now)
        for (i, c) in w.convoys.enumerated() {
            let b = aboard(c.arm), all = b.reduce(0, +)
            var down = min(all, Int((c.grave + c.hurt * WarTune.hurtKeep).rounded()))
            // Chia theo số lính từng bậc đã lên xe; phần lẻ rơi vào bậc thấp trước
            for t in 0..<WarTune.tierMax where b[t] > 0 && down > 0 {
                let rest = b[t...].reduce(0, +), n = min(b[t], Int((Double(down * b[t]) / Double(rest)).rounded(.up)))
                down -= n
                let keep = min(n, room), gone = level(.clinic) < WarTune.graceClinic ? 0 : n - keep
                troops[i][t] -= keep + gone
                ward[i][t] += keep
                room -= keep
                p.laid += keep; p.lost += gone
            }
        }
        return p
    }
}
