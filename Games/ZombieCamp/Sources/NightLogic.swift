import Foundation

// Gác đêm: mỗi lượt một khác nhờ thẻ, thua vẫn tiến bộ nhờ Than hồng. Thuần Swift để mô phỏng.
// Thiết kế GD chốt 31/12/2026; số đã chỉnh sau mô phỏng ghi trong tài liệu dự án.

// MARK: - Thẻ

enum NightCard: String, CaseIterable, Codable {
    case heavy, quick, pierce, crit, wide, echo
    case tower, reload, shot, range, fire, twin
    case wall, mend, guardFire, trap, heart, bond
    case horn, swift, bag, luck, scrap, start

    static let top = 3
    /// Hướng chơi: Minh, Tháp, công trình, đồng đội và đồ đạc.
    var family: Int {
        switch self {
        case .heavy, .quick, .pierce, .crit, .wide, .echo, .swift: return 0
        case .tower, .reload, .shot, .range, .fire, .twin: return 1
        case .wall, .mend, .guardFire, .trap, .heart: return 2
        default: return 3
        }
    }
    func apply(_ m: inout Mods, _ l: Int) {
        let i = min(l, 3) - 1
        guard i >= 0 else { return }
        switch self {
        case .heavy: m.heroDamage += [0.25, 0.5, 0.85][i]
        case .quick: m.heroRate += [0.2, 0.4, 0.65][i]
        case .pierce: m.pierce += i + 1
        case .crit: m.crit += [0.15, 0.28, 0.4][i]
        case .wide: m.heroRange += [0.2, 0.35, 0.5][i]; m.heroDamage += [0.1, 0.2, 0.3][i]
        case .echo: m.echo += [0.2, 0.35, 0.5][i]
        case .tower: m.towerDamage += [0.25, 0.45, 0.7][i]
        case .reload: m.towerRate += [0.18, 0.36, 0.55][i]
        case .shot: m.shotPierce += i + 1; m.towerDamage += [0.08, 0.14, 0.2][i]
        case .range: m.towerRange += [0.12, 0.24, 0.36][i]
        case .fire: m.burn += [0.25, 0.4, 0.6][i]
        case .twin: m.twin += [0.2, 0.35, 0.5][i]
        case .wall: m.fenceHP += [0.35, 0.7, 1.1][i]
        case .mend: m.repair += [0.5, 1, 1.6][i]; m.armor += [0.05, 0.1, 0.15][i]
        case .guardFire: m.fireGuard += [0.2, 0.35, 0.5][i]; m.fireHeal += [0.04, 0.07, 0.1][i]
        case .trap: m.trap += [0.18, 0.28, 0.38][i]
        case .heart: m.heal += [0.25, 0.4, 0.6][i]
        case .bond: m.allyDamage += [0.4, 0.8, 1.3][i]
        case .horn: m.allyCool -= [0.2, 0.35, 0.5][i]; m.allyDamage += [0.15, 0.3, 0.45][i]
        case .swift: m.heroSpeed += [0.2, 0.35, 0.5][i]; m.heroRate += [0.1, 0.2, 0.3][i]
        case .bag: m.dropRate += [0.25, 0.4, 0.6][i]
        case .scrap: m.reward += [0.25, 0.5, 0.8][i]
        case .luck, .start: break
        }
    }
}

/// Có đủ hai thẻ, một thẻ từ cấp 2, thì ra thẻ kết hợp.
enum Combo: String, CaseIterable, Codable {
    case flame, whirl, star, thorn, rain, spin, undying, hoard
    var parts: (NightCard, NightCard) {
        switch self {
        case .flame: return (.tower, .fire)
        case .whirl: return (.heavy, .quick)
        case .star: return (.shot, .range)
        case .thorn: return (.wall, .trap)
        case .rain: return (.reload, .twin)
        case .spin: return (.swift, .wide)
        case .undying: return (.heart, .guardFire)
        case .hoard: return (.luck, .scrap)
        }
    }
    func apply(_ m: inout Mods) {
        switch self {
        case .flame: m.flame = true; m.burn += 0.2
        case .whirl: m.whirl = true
        case .star: m.star = true
        case .thorn: m.thorn = true
        case .rain: m.rain = true
        case .spin: m.spin = true
        case .undying: m.fireHeal += 0.08
        case .hoard: m.reward += 0.4; m.dropRate += 0.1
        }
    }
}

// MARK: - Luật đêm, đổi theo ngày

enum NightLaw: Int, CaseIterable {
    case fog, rush, giants, wood, iron, warm, rage
    func apply(_ m: inout Mods) {
        switch self {
        case .fog: m.towerRange -= 0.12
        case .rush: m.foeSpeed *= 1.15; m.foeHP *= 0.9
        case .giants: m.foeHP *= 1.2; m.foeSpeed *= 0.9
        case .wood, .iron: break
        case .warm: m.fireHeal += 0.03
        case .rage: m.foeDamage *= 1.15
        }
    }
    var ember: Double { self == .rage ? 1.2 : 1 }
}

// MARK: - Cây Lửa

struct TreeNode { let id: Int; let branch: Int; let cost: Int }

enum FireTree {
    /// 5 nhánh (Minh, Tháp, Công trình, Đồng đội, Thu thập), mỗi nhánh mở từ dưới lên. Số trong ngoặc là giá Than hồng.
    static let branches: [[Int]] = [[1, 2, 6, 13, 21], [3, 10, 11, 12, 20], [4, 7, 9, 18, 22], [8, 17, 19, 23], [5, 14, 15, 16]]
    /// Giá theo số nút GD (nút 1 là số 0, miễn phí khi mở Cây Lửa).
    static let cost = [0, 5, 6, 5, 5, 8, 10, 10, 8, 14, 16, 22, 24, 26, 20, 18, 18, 34, 30, 32, 40, 38, 36, 44, 60]
    static func apply(_ own: Set<Int>, _ m: inout Mods) {
        for n in own {
            switch n {
            case 1: m.heroDamage += 0.08
            case 2: m.heroRate += 0.08
            case 3: m.towerDamage += 0.08
            case 5: m.dropRate += 0.05
            case 6: m.heroSpeed += 0.08
            case 7: m.fenceHP += 0.15
            case 8: m.allyDamage += 0.15
            case 9: m.repair += 0.25
            case 11: m.burn += 0.08
            case 13: m.crit += 0.08
            case 17: m.allyCool -= 0.1
            case 18: m.fireHeal += 0.02
            case 21: m.pierce += 1
            case 22: m.armor += 0.1
            default: break
            }
        }
    }
}

// MARK: - Đồng đội

enum AllyBook {
    /// Hồi chiêu, tính bằng giây, theo thứ tự Anton, Nina, Karim, Theo, Sina, Ama, Asha, Arun, Idris, Ewa, Rosa, Mila.
    static let cool = [18.0, 25, 30, 20, 35, 30, 28, 25, 30, 35, 30, 30]
    static let damage = [15.0, 11, 9, 8, 8, 11, 8, 11, 11, 9, 9, 10]
    static let every = [1.3, 1.0, 1.0, 0.65, 0.9, 1.0, 0.9, 1.0, 1.0, 1.0, 1.0, 1.0]
    static func make(_ look: Int, bond: Int) -> Ally {
        let k = look % 12
        return Ally(look: k, pos: Vec(x: 170, y: 730), damage: damage[k] * (bond >= 2 ? 1.1 : 1), interval: every[k],
                    skillEvery: cool[k] * (bond >= 4 ? 0.9 : 1), power: bond >= 3 ? 1.15 : 1)
    }
}

// MARK: - Một lượt Gác đêm

final class NightRun {
    let game: GameLogic
    let law: NightLaw
    /// Bậc đêm: càng cao zombie càng khỏe, Than hồng càng nhiều.
    let tier: Int
    private(set) var cards: [NightCard: Int] = [:]
    private(set) var combos: [Combo] = []
    private(set) var offer: [NightCard] = []
    private(set) var rerolls: Int
    private var four: Bool
    private let own: Set<Int>
    private let dish: Dish?
    private let base: Mods
    private var rng: SeededRandom
    /// Vừa ra thẻ kết hợp nào ở lần chọn cuối.
    private(set) var fresh: Combo?

    init(balance: Balance, law: NightLaw, tier: Int, own: Set<Int>, dish: Dish?, ally: Ally?, flame: Int = 0, seed: UInt64) {
        self.law = law
        self.tier = tier
        self.own = own
        self.dish = dish
        rng = SeededRandom(seed: seed &* 31 &+ 7)
        rerolls = own.contains(12) ? 1 : 0
        four = own.contains(19)
        var m = Mods()
        FireTree.apply(own, &m)
        m.heroDamage += 0.02 * Double(flame); m.towerDamage += 0.02 * Double(flame); m.allyDamage += 0.02 * Double(flame)
        dish?.apply(&m)
        law.apply(&m)
        m.foeHP *= 1 + 0.11 * Double(tier - 1)
        m.foeDamage *= 1 + 0.06 * Double(tier - 1)
        base = m
        game = GameLogic(balance: Self.balance(balance, own: own, law: law, shift: Int(seed % 6)), seed: seed)
        game.apply(m)
        game.setAlly(ally)
        if own.contains(10) { game.grant(.tower, at: 2) }
        if own.contains(20) { game.grant(.tower, at: 3) }
    }

    /// Đợt đã giữ xong.
    var cleared: Int {
        switch game.phase {
        case .wave(let i), .lost(let i): return i
        case .cleared(let i), .draft(let i): return i + 1
        case .rest(let i): return i
        case .won: return game.balance.waves.count
        default: return 0
        }
    }

    static func balance(_ base: Balance, own: Set<Int>, law: NightLaw, shift: Int = 0) -> Balance {
        var b = base
        b.endless = true
        b.pickups = []
        b.clearPause = 1.1
        b.startWood = 90 + (own.contains(15) ? 40 : 0)
        b.startScrap = 60 + (own.contains(16) ? 30 : 0)
        b.waves = (1...120).map { wave($0, shift: shift) }
        let w = law == .wood ? 1.3 : law == .iron ? 0.8 : 1, s = law == .iron ? 1.3 : law == .wood ? 0.8 : 1
        b.rewards = (1...120).map { Balance.Reward(wood: Int(Double(30 + $0) * w), scrap: Int(Double(18 + $0) * s)) }
        if own.contains(4) { b.fireHP *= 1.1 }
        return b
    }

    /// Đợt thứ n: đông dần, loại mới góp mặt dần, trùm mỗi 5 đợt.
    static func wave(_ n: Int, shift: Int = 0) -> Balance.Wave {
        let boss = n % 5 == 0
        var extra: [String: Int] = [:]
        func put(_ k: EnemyKind, _ c: Int) { if c > 0 { extra[k.rawValue] = c } }
        let size = min(26, 4 + (n * 12) / 10) - (boss ? 2 : 0)
        var left = max(2, size)
        // Mỗi đợt có một hai loại làm chủ, để đợt nào nhìn cũng khác
        func take(_ k: EnemyKind, _ share: Double) { let c = min(left, Int((Double(size) * share).rounded())); put(k, c); left -= c }
        let mix = (n * 7 + n / 5 + shift) % 6
        if n >= 2, [0, 3].contains(mix) || boss { take(.blanket, 0.25) }
        if n >= 3, [1, 3].contains(mix) { take(.sneezer, 0.22) }
        if n >= 4, [2, 5].contains(mix) { take(.stilts, 0.28) }
        if n >= 4, [4, 5].contains(mix) || n > 12 { take(.rider, 0.2) }
        let run = n == 1 ? 0 : min(left, Int((Double(left) * (mix == 1 ? 0.6 : 0.35)).rounded()))
        if boss { put(n % 10 == 0 ? .market : .gate, 1 + (n >= 25 ? 1 : 0)) }
        return Balance.Wave(shambler: left - run, runner: run, gap: max(0.55, 1.75 - 0.05 * Double(n)), pair: n % 4 == 3 ? true : nil,
                            group: n % 4 == 1 && n > 4 ? size / 2 : nil, rest: 3.5, extra: extra.isEmpty ? nil : extra, hp: 0.9 * pow(1.07, Double(n - 1)))
    }

    // MARK: Chọn thẻ

    func deal() {
        let n = four && (offer.isEmpty || game.phase == .draft(4)) && game.phase == .draft(4) ? 4 : 3
        var pool = NightCard.allCases.filter { (cards[$0] ?? 0) < NightCard.top && !($0 == .start && cleared > 3) && !([.bond, .horn].contains($0) && game.ally == nil) }
        offer = []
        while offer.count < n, !pool.isEmpty {
            // Thẻ đang có dễ gặp lại hơn một chút, để ghép được mà không chắc chắn
            let w = pool.map { c -> Double in (cards[c] ?? 0) > 0 ? 2.6 : hint(c) != nil ? 2.2 : cards.count >= 6 ? 0.6 : 1 }
            var x = Double.random(in: 0..<w.reduce(0, +), using: &rng), k = 0
            while k < pool.count - 1, x >= w[k] { x -= w[k]; k += 1 }
            offer.append(pool.remove(at: k))
        }
        // Lần nào cũng có ít nhất hai hướng chơi khác nhau để chọn
        if Set(offer.map { $0.family }).count == 1, let other = pool.filter({ $0.family != offer[0].family }).randomElement(using: &rng) { offer[offer.count - 1] = other }
    }
    /// Chỉ cho mô phỏng: có sẵn vài thẻ.
    func cheat(_ list: [NightCard]) {
        for c in list { cards[c, default: 0] += 1 }
        for k in Combo.allCases where ready(k) { combos.append(k) }
        game.apply(mods)
    }
    private func ready(_ k: Combo) -> Bool { let a = cards[k.parts.0] ?? 0, b = cards[k.parts.1] ?? 0; return min(a, b) >= 1 && a + b >= 3 }
    /// Thẻ này còn thiếu một bước nữa là ghép được với thẻ nào.
    func hint(_ c: NightCard) -> Combo? {
        Combo.allCases.first { k in !combos.contains(k) && (k.parts.0 == c || k.parts.1 == c) && (cards[k.parts.0 == c ? k.parts.1 : k.parts.0] ?? 0) > 0 }
    }
    func reroll() { if rerolls > 0 { rerolls -= 1; deal() } }

    func pick(_ c: NightCard) {
        guard offer.contains(c) else { return }
        cards[c, default: 0] += 1
        offer = []
        fresh = nil
        for k in Combo.allCases where !combos.contains(k) && ready(k) {
            combos.append(k)
            fresh = k
        }
        if c == .start { if let s = [2, 3, 0, 1].first(where: { game.buildings[$0]?.alive != true }) { game.grant(s >= 2 ? .tower : .fence, at: s) } else { game.gain(wood: 40, scrap: 30) } }
        game.apply(mods)
        game.endDraft()
    }

    var mods: Mods {
        var m = base
        for (c, l) in cards { c.apply(&m, l) }
        for k in combos { k.apply(&m) }
        // Trần chung để không có lượt nào vượt quá xa
        m.heroRate = min(m.heroRate, 2.2); m.towerRate = min(m.towerRate, 2.2); m.allyCool = max(m.allyCool, 0.45)
        m.fireGuard = min(m.fireGuard, 0.6); m.armor = min(m.armor, 0.5); m.trap = min(m.trap, 0.5)
        return m
    }

    /// Than hồng của lượt: mỗi đợt 1, trùm thêm 5.
    var embers: Int {
        let n = cleared
        guard n > 0 else { return 0 }
        var x = Double(n + n / 5 * 5 + (n > 10 ? (n - 10) / 2 : 0))
        if own.contains(23), n >= 10 { x += 8 }
        x *= 1 + 0.12 * Double(tier - 1)
        x *= law.ember * (own.contains(14) ? 1.1 : 1) * (1 + [0, 0.15, 0.3, 0.5][cards[.luck] ?? 0]) * (combos.contains(.hoard) ? 1.25 : 1)
        return Int(x.rounded()) + (dish == .corn && n >= 5 ? 2 : 0)
    }
}

// MARK: - Món quê

enum Dish: Int, CaseIterable, Codable {
    case comTam, pho, banhMi, plov, mate, soup, riceBall, banana, khobz, sticky, curry, corn
    func apply(_ m: inout Mods) {
        switch self {
        case .comTam: m.heroDamage += 0.12
        case .pho: m.heal += 0.2
        case .banhMi: m.dropRate += 0.1
        case .plov: m.allyDamage += 0.25
        case .mate: m.allyCool -= 0.12
        case .soup: m.buildHP += 0.12
        case .riceBall: m.heroSpeed += 0.15
        case .banana: m.towerRate += 0.1
        case .khobz: m.crit += 0.12
        case .sticky: m.fenceHP += 0.25
        case .curry: m.heroRate += 0.1
        case .corn: break
        }
    }
    /// Người dạy nấu; có người đó trong trại thì mới nấu được. nil là món của Minh.
    var cook: Int? { [nil, nil, nil, 2, 10, 10, 3, 1, 8, 7, 6, 9][rawValue] }
}

// MARK: - Trong trại

struct NightSave: Codable, Equatable {
    var embers = 0
    var tree: [Int] = []
    var best = 0
    var runs = 0
    /// Bậc đêm cao nhất đã mở, và bậc đang chọn.
    var tier = 1
    var pick = 1
    /// Đợt cao nhất ở từng bậc.
    var bests: [Int] = [0]
    var ally: Int?
    var nights: [String: Int] = [:]
    var beaten: [Int] = []
    var foes: [String: Int] = [:]
    var combos: [String] = []
    var cooked: [Int] = []
    var dish: Int?
    var claimed: [String] = []
    var waves = 0
    /// Ngọn lửa: nâng mãi không hết sau khi đã có Cây Lửa.
    var flame: Int?
    /// Số thứ đã nhặt được sau các đêm (công thức thẻ, vật kể chuyện).
    var finds: Int?
    /// Việc trinh sát đã làm hôm nay, để giảm thưởng dần.
    var jobs = 0
    var jobDay = ""
}

extension Camp {
    var night: NightSave { state.night ?? NightSave() }
    var nightOpen: Bool { stagesWon >= 2 }
    /// Mỗi lượt một luật khác, nên đêm nào cũng lạ.
    func law(_ dayNumber: Int) -> NightLaw { night.runs == 0 ? .warm : NightLaw(rawValue: (((dayNumber + night.runs) % 7) + 7) % 7)! }

    /// Mốc đợt của từng người trong trại: những đối thủ thân thiện, không phải người chơi thật.
    static let rivals: [(look: Int, wave: Int, ember: Int)] = [(3, 3, 8), (10, 5, 10), (11, 6, 10), (0, 8, 12), (9, 10, 14), (1, 12, 16), (8, 14, 18), (2, 16, 20), (6, 18, 22), (7, 21, 25), (4, 25, 30), (5, 30, 40)]
    var nextRival: (look: Int, wave: Int, ember: Int)? { Self.rivals.first { !night.beaten.contains($0.look) } }

    func bond(_ p: Person) -> Int {
        let x = (night.nights["\(p.look)"] ?? 0) + heart(p) * 2
        return 1 + [2, 5, 9, 15].filter { x >= $0 }.count
    }

    var nightAlly: Person? { night.ally.flatMap { a in state.people.first { $0.id == a } } }
    /// Sức mạnh của Cây Lửa cũng theo Minh ra ải và việc trinh sát.
    var treeMods: Mods { var m = Mods(); FireTree.apply(Set(night.tree), &m); flameMods(&m); m.dropRate = 0; return m }
    var flame: Int { night.flame ?? 0 }
    var flameCost: Int { 30 + 6 * flame }
    /// Mỗi cấp Ngọn lửa: Minh, Tháp và đồng đội mạnh thêm 2%.
    func flameMods(_ m: inout Mods) { let k = 0.02 * Double(flame); m.heroDamage += k; m.towerDamage += k; m.allyDamage += k }
    @discardableResult
    func feedFlame() -> Bool {
        guard night.tree.count >= 12, night.embers >= flameCost else { return false }
        var n = night
        n.embers -= flameCost
        n.flame = flame + 1
        state.night = n
        return true
    }

    func startNight(law: NightLaw, seed: UInt64) -> NightRun {
        let n = night
        var b = battle(0)
        // Trại và Minh mạnh lên thì gác đêm cũng khỏe hơn
        b.fireHP = base.fireHP * (1 + config.fireStep * Double(max(0, level(.fire) - 1)))
        return NightRun(balance: b, law: law, tier: n.pick, own: Set(n.tree), dish: n.dish.flatMap { Dish(rawValue: $0) },
                        ally: nightAlly.map { AllyBook.make($0.look, bond: bond($0)) }, flame: flame, seed: seed)
    }

    struct NightReport: Equatable { var wave = 0; var embers = 0; var record = false; var rivals: [Int] = []; var tierUp = false; var goods = Goods(); var newCombos: [String] = []; var bondUp = false; var find: Int? }
    @discardableResult
    func finishNight(_ r: NightRun) -> NightReport {
        var n = night, out = NightReport(wave: r.cleared, embers: r.embers)
        while n.bests.count < n.tier { n.bests.append(0) }
        if out.wave > n.best { out.record = n.best > 0; n.best = out.wave; if out.record { out.embers += 3 } }
        n.bests[r.tier - 1] = max(n.bests[r.tier - 1], out.wave)
        for x in Self.rivals where out.wave >= x.wave && !n.beaten.contains(x.look) {
            n.beaten.append(x.look)
            out.rivals.append(x.look)
            out.embers += x.ember
        }
        if out.wave >= 10, r.tier == n.tier, n.tier < 50 { n.tier += 1; n.bests.append(0); out.tierUp = true }
        for (k, c) in r.game.kills { n.foes[k.rawValue, default: 0] += c }
        for c in r.combos where !n.combos.contains(c.rawValue) { n.combos.append(c.rawValue); out.newCombos.append(c.rawValue) }
        if out.wave > 0 {
            out.goods = Goods(wood: 5, iron: 2, food: 3).times(Double(out.wave) * (1 + 0.1 * Double(level(.fire) - 1)))
            n.runs += 1
            n.waves += out.wave
            n.dish = nil
        }
        if let p = nightAlly, out.wave >= 3 {
            let was = bond(p)
            n.nights["\(p.look)", default: 0] += 1
            state.night = n
            out.bondUp = bond(p) > was
        }
        // Ba đêm đầu đêm nào cũng nhặt được một thứ mới, sau đó cách một đêm
        if out.wave >= 2, (n.finds ?? 0) < Self.findCount, n.runs <= 3 || n.runs % 2 == 0 {
            out.find = n.finds ?? 0
            n.finds = (n.finds ?? 0) + 1
        }
        n.embers += out.embers
        state.goods = state.goods + out.goods
        state.xp += out.wave
        state.night = n
        return out
    }

    /// Xen kẽ: vật kể chuyện (số chẵn), công thức thẻ kết hợp (số lẻ).
    static let findCount = 20
    static func recipe(_ find: Int) -> Combo? { find % 2 == 1 && find / 2 < Combo.allCases.count ? Combo.allCases[[1, 4, 2, 0, 3, 5, 6, 7][find / 2]] : nil }
    func knows(_ c: Combo) -> Bool { night.combos.contains(c.rawValue) || (0..<(night.finds ?? 0)).contains { Self.recipe($0) == c } }

    // MARK: Cây Lửa

    func treeState(_ id: Int) -> (own: Bool, open: Bool) {
        let t = night.tree
        if id == 24 { return (t.contains(24), (1...23).allSatisfy { t.contains($0) }) }
        for b in FireTree.branches { if let i = b.firstIndex(of: id) { return (t.contains(id), i == 0 || t.contains(b[i - 1])) } }
        return (false, false)
    }
    @discardableResult
    func buyNode(_ id: Int) -> Bool {
        let s = treeState(id)
        guard !s.own, s.open, night.embers >= FireTree.cost[id] else { return false }
        var n = night
        n.embers -= FireTree.cost[id]
        n.tree.append(id)
        state.night = n
        return true
    }
    var treeDot: Bool { (1...24).contains { let s = treeState($0); return !s.own && s.open && night.embers >= FireTree.cost[$0] } }

    // MARK: Nấu ăn

    var dishFood: Int { 25 + 5 * level(.kitchen) }
    func canCook(_ d: Dish) -> Bool { level(.kitchen) > 0 && (d.cook == nil || state.people.contains { $0.look == d.cook }) }
    @discardableResult
    func cook(_ d: Dish) -> Bool {
        guard canCook(d), night.dish == nil, state.goods.food >= dishFood else { return false }
        state.goods.food -= dishFood
        var n = night
        n.dish = d.rawValue
        if !n.cooked.contains(d.rawValue) { n.cooked.append(d.rawValue) }
        state.night = n
        return true
    }

    // MARK: Trang trí, tự có khi đủ mốc

    static let decorCount = 16
    func hasDecor(_ i: Int) -> Bool {
        let n = night
        switch i {
        case 0: return bookChapter > 0
        case 1: return (state.boardDone ?? 0) >= 3
        case 2: return n.cooked.count >= 3
        case 3: return state.people.contains { $0.look == 1 && bond($0) >= 2 }
        case 4: return stagesWon >= 5
        case 5: return !n.beaten.isEmpty
        case 6: return n.runs >= 1
        case 7: return (state.boardDone ?? 0) >= 12
        case 8: return stagesWon >= 10
        case 9: return talksDone >= 5
        case 10: return (state.radioHeard ?? 0) >= 3
        case 11: return n.cooked.count >= 6
        case 12: return n.runs >= 10
        case 13: return n.combos.count >= 4
        case 14: return state.people.count >= 8
        default: return n.tree.contains(24)
        }
    }
    var decorOwned: Int { (0..<Self.decorCount).filter { hasDecor($0) }.count }

    // MARK: Sổ sưu tập: đủ mốc thì nhận Than hồng

    enum Album: String, CaseIterable { case foes, combos, dishes, decor }
    func albumCount(_ a: Album) -> (Int, Int) {
        switch a {
        case .foes: return (night.foes.count, EnemyKind.allCases.count)
        case .combos: return (night.combos.count, Combo.allCases.count)
        case .dishes: return (night.cooked.count, Dish.allCases.count)
        case .decor: return (decorOwned, Self.decorCount)
        }
    }
    /// Mốc thưởng: nửa bộ và đủ bộ.
    func albumGift(_ a: Album) -> (key: String, ember: Int)? {
        let c = albumCount(a)
        for (i, need) in [(c.1 + 1) / 2, c.1].enumerated() where c.0 >= need && !night.claimed.contains(a.rawValue + "\(i)") { return (a.rawValue + "\(i)", i == 0 ? 15 : 40) }
        return nil
    }
    @discardableResult
    func claimAlbum(_ a: Album) -> Int? {
        guard let g = albumGift(a) else { return nil }
        var n = night
        n.claimed.append(g.key)
        n.embers += g.ember
        state.night = n
        return g.ember
    }

    // MARK: Bảng trinh sát không cạn

    /// Thưởng việc thứ k trong ngày: 5 việc đầu đủ, rồi một nửa, rồi một phần tư.
    var jobShare: Double {
        let k = night.jobDay == state.day ? night.jobs : 0
        return k < 5 ? 1 : k < 10 ? 0.5 : 0.25
    }
    func countJob() {
        var n = night
        if n.jobDay != state.day { n.jobDay = state.day; n.jobs = 0 }
        n.jobs += 1
        state.night = n
    }
}
